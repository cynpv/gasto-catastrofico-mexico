*======================================================================
* Gasto catastrófico en salud en México, ENIGH 2016–2024 (Stata 19)
*   1. Construye gasto catastrófico (Xu, 2005) y gasto empobrecedor
*   2. Variables del hogar, afiliación del jefe y tipo de empleo del jefe
*   3. Descriptivos
*   4. Probit con diseño muestral + efectos marginales
*   5. Probit con selección (heckprobit) + efectos marginales condicionales
*   6. Robustez: umbrales 10/25/40 % y gasto empobrecedor
*======================================================================
version 19
clear all
set more off

* Corre este do-file desde la carpeta raíz del repositorio:
*   cd "ruta/a/repositorio_gasto_catastrofico"
cd "datos"
capture mkdir "../gasto_catastrofico_2016_2024/resultados"
capture log close
log using "../gasto_catastrofico_2016_2024/resultados/gasto_catastrofico_stata.log", text replace

* Renombra la primera variable a folioviv (algunos CSV traen BOM)
capture program drop fix_folio
program define fix_folio
    qui ds
    local v1 : word 1 of `r(varlist)'
    if "`v1'" != "folioviv" rename `v1' folioviv
end

*----------------------------------------------------------------------
* 1. Lectura y unión por año
*----------------------------------------------------------------------
foreach y in 2016 2018 2020 2022 2024 {
    di as txt _n "== Procesando ENIGH `y' =="

    * --- Personas: afiliación del jefe, menores de 5, seguridad social de otros
    import delimited using "poblacion_`y'.csv", clear varnames(1) ///
        stringcols(1 2 3 4) encoding("utf-8")
    fix_folio
    foreach v of varlist inst_* edad {
        capture destring `v', replace force
    }
    forvalues k = 1/9 {
        capture confirm variable inst_`k'
        if _rc gen byte i`k' = 0
        else   gen byte i`k' = !missing(inst_`k')
    }
    gen byte pub  = 0
    gen byte priv = 0
    capture destring segpop, replace force
    capture replace pub = 1 if segpop == 1
    capture destring pop_insabi, replace force
    capture replace pub = 1 if pop_insabi == 1
    if `y' == 2024 {
        replace pub  = 1 if i5 | i6       // IMSS-Bienestar, centro de salud público
        replace priv = 1 if i7 | i8       // seguro privado, otra
    }
    else {
        replace pub  = 1 if i5            // IMSS-Prospera / IMSS-Bienestar
        replace priv = 1 if i6            // otro
    }
    gen byte ss = i1 | i2 | i3 | i4
    gen byte afil_jefe = cond(i1, 1, cond(i2 | i3, 2, cond(i4, 3, ///
                         cond(pub, 4, cond(priv, 5, 6)))))
    gen byte jefe = substr(parentesco, 1, 1) == "1"
    gen byte m5 = edad < 5 if !missing(edad)
    gen byte ss_o = ss if !jefe
    bysort folioviv foliohog: egen byte menor5  = max(m5)
    bysort folioviv foliohog: egen byte ss_otro = max(ss_o)
    replace ss_otro = 0 if missing(ss_otro)
    replace menor5  = 0 if missing(menor5)
    keep if jefe
    bysort folioviv foliohog (numren): keep if _n == 1
    keep folioviv foliohog numren afil_jefe menor5 ss_otro
    tempfile pob
    save `pob'

    * --- Trabajo principal del jefe
    import delimited using "trabajos_`y'.csv", clear varnames(1) ///
        stringcols(_all) encoding("utf-8")
    fix_folio
    keep if strtrim(id_trabajo) == "1"
    gen byte empleo = .
    replace empleo = 1 if strtrim(subor) == "1"
    replace empleo = 2 if strtrim(subor) == "2" & strtrim(personal) != "1"
    replace empleo = 3 if strtrim(subor) == "2" & strtrim(personal) == "1"
    keep folioviv foliohog numren empleo
    duplicates drop folioviv foliohog numren, force
    tempfile tra
    save `tra'

    use `pob', clear
    merge 1:1 folioviv foliohog numren using `tra', keep(master match) nogen
    replace empleo = 4 if missing(empleo)          // no trabaja
    save `pob', replace

    * --- Hogares
    import delimited using "concentradohogar_`y'.csv", clear varnames(1) ///
        stringcols(1 2 3 6 7) encoding("utf-8")
    fix_folio
    keep folioviv foliohog ubica_geo tam_loc est_dis upm factor sexo_jefe ///
         edad_jefe educa_jefe tot_integ p65mas ing_cor gasto_mon alimentos ///
         tabaco salud
    merge 1:1 folioviv foliohog using `pob', keep(master match)
    tab _merge
    drop _merge
    gen int anio = `y'
    tempfile h`y'
    save `h`y''
}

use `h2016', clear
foreach y in 2018 2020 2022 2024 {
    append using `h`y''
}

* Hogares sin gasto monetario: no tienen capacidad de pago definida (Xu, 2005)
count if gasto_mon <= 0 | missing(gasto_mon)
drop if gasto_mon <= 0 | missing(gasto_mon)

*----------------------------------------------------------------------
* 2. Capacidad de pago y gasto catastrófico (Xu, 2005)
*----------------------------------------------------------------------
gen double food   = alimentos - tabaco
gen double eqsize = tot_integ^0.56
gen double foodsh = food / gasto_mon if gasto_mon > 0
gen double eqfood = food / eqsize
gen double subs   = .
foreach y in 2016 2018 2020 2022 2024 {
    _pctile foodsh [pw=factor] if anio == `y', p(45 55)
    local p45 = r(r1)
    local p55 = r(r2)
    qui sum eqfood [aw=factor] if anio == `y' & inrange(foodsh, `p45', `p55')
    replace subs = r(mean) * eqsize if anio == `y'
}
gen double ctp = cond(subs <= food, gasto_mon - subs, gasto_mon - food)
foreach u in 10 25 30 40 {
    gen byte gc`u' = (salud / ctp >= `u'/100) if ctp > 0
    replace gc`u' = 0 if ctp <= 0 & salud == 0
    replace gc`u' = 1 if ctp <= 0 & salud > 0
}
gen byte gc        = gc30
gen byte empob     = gasto_mon >= subs & (gasto_mon - salud) < subs
gen byte gasto_pos = salud > 0

*----------------------------------------------------------------------
* 3. Variables explicativas
*----------------------------------------------------------------------
gen double ingpc = ing_cor / tot_integ
gen byte quintil = .
foreach y in 2016 2018 2020 2022 2024 {
    xtile qtmp = ingpc [pw=factor] if anio == `y', nq(5)
    replace quintil = qtmp if anio == `y'
    drop qtmp
}
gen byte adulto_mayor = p65mas > 0
gen byte mujer_jefa   = sexo_jefe == 2
gen byte rural        = tam_loc == 4
gen byte entidad      = real(substr(ubica_geo, 1, 2))
recode educa_jefe (1/3 = 1) (4/6 = 2) (7/8 = 3) (9/11 = 4), gen(escol)
gen byte region = .
replace region = 1 if inlist(entidad, 2, 3, 5, 8, 19, 26, 28)
replace region = 2 if inlist(entidad, 1, 6, 10, 11, 14, 16, 18) | inlist(entidad, 22, 24, 25, 32)
replace region = 3 if inlist(entidad, 9, 13, 15, 17, 21, 29)
replace region = 4 if inlist(entidad, 4, 7, 12, 20, 23, 27, 30, 31)

label define afil 1 "IMSS" 2 "ISSSTE" 3 "Pemex/Defensa/Marina" ///
    4 "Pública sin seg. social" 5 "Privada u otra" 6 "Sin afiliación"
label values afil_jefe afil
label define emp 1 "Subordinado" 2 "Cuenta propia" 3 "Empleador" 4 "No trabaja"
label values empleo emp
label define esc 1 "Básica incompleta" 2 "Básica completa" 3 "Media superior" 4 "Superior"
label values escol esc
label define reg 1 "Norte" 2 "Centro-occidente" 3 "Centro" 4 "Sur-sureste"
label values region reg

* Diseño muestral (UPM y estratos únicos por año)
egen long upm_id = group(anio upm)
egen long est_id = group(anio est_dis)
svyset upm_id [pw=factor], strata(est_id) singleunit(centered)

di as txt _n "Hogares en la base: " _N
misstable summarize gc afil_jefe empleo quintil escol entidad
save "../gasto_catastrofico_2016_2024/resultados/base_gc_stata_2016_2024.dta", replace

*----------------------------------------------------------------------
* 4. Descriptivos
*----------------------------------------------------------------------
preserve
collapse (mean) gc gc10 gc25 gc40 empob gasto_pos [pw=factor], by(anio)
foreach v in gc gc10 gc25 gc40 empob gasto_pos {
    replace `v' = 100 * `v'
}
list, clean noobs
export delimited using "../gasto_catastrofico_2016_2024/resultados/desc_nacional.csv", replace
restore

preserve
collapse (mean) gc [pw=factor], by(anio empleo)
replace gc = 100 * gc
reshape wide gc, i(empleo) j(anio)
list, clean noobs
export delimited using "../gasto_catastrofico_2016_2024/resultados/desc_por_empleo.csv", replace
restore

preserve
collapse (mean) gc [pw=factor], by(anio afil_jefe)
replace gc = 100 * gc
reshape wide gc, i(afil_jefe) j(anio)
list, clean noobs
export delimited using "../gasto_catastrofico_2016_2024/resultados/desc_por_afiliacion.csv", replace
restore

*----------------------------------------------------------------------
* 5. Probit principal (diseño muestral)
*----------------------------------------------------------------------
global X "i.afil_jefe i.empleo i.quintil i.adulto_mayor i.menor5 tot_integ i.mujer_jefa edad_jefe ib4.escol i.rural i.anio"
global DX "afil_jefe empleo quintil adulto_mayor menor5 tot_integ mujer_jefa edad_jefe escol rural anio"

timer on 1
svy: probit gc $X i.entidad
estimates store probit_gc
margins, dydx($DX) saving("../gasto_catastrofico_2016_2024/resultados/ame_probit", replace)
timer off 1
timer list 1

*----------------------------------------------------------------------
* 5b. Interacción año × afiliación: brecha frente al IMSS en cada año
*----------------------------------------------------------------------
svy: probit gc i.afil_jefe##i.anio i.empleo i.quintil i.adulto_mayor i.menor5 ///
    tot_integ i.mujer_jefa edad_jefe ib4.escol i.rural i.entidad
margins anio, dydx(afil_jefe) saving("../gasto_catastrofico_2016_2024/resultados/ame_interaccion", replace)

*----------------------------------------------------------------------
* 6. Probit con selección (heckprobit)
*   Selección: ¿el hogar tuvo gasto de bolsillo en salud?
*   Resultado: dado que gastó, ¿fue catastrófico?
*   Restricción de exclusión: otro integrante (no el jefe) con seguridad social
*   Se usan regiones en lugar de estados para que converja en tiempo razonable.
*----------------------------------------------------------------------
timer on 2
svy: heckprobit gc $X i.region, ///
    select(gasto_pos = $X i.region i.ss_otro) iterate(100)
estimates store heck_gc
* La prueba de rho = 0 es la t de /athrho en la tabla (con svy no hay prueba LR)
margins, dydx(afil_jefe empleo quintil adulto_mayor menor5 rural anio) ///
    predict(pcond) nose saving("../gasto_catastrofico_2016_2024/resultados/ame_heckprobit_pcond", replace)
* nose: con errores estándar linealizados este paso tarda más de 25 minutos
timer off 2
timer list 2

*----------------------------------------------------------------------
* 7. Robustez: umbrales y gasto empobrecedor (probit con diseño)
*----------------------------------------------------------------------
foreach dep in gc10 gc25 gc40 empob {
    di as txt _n "== Robustez: `dep' =="
    qui svy: probit `dep' $X i.entidad
    margins, dydx(afil_jefe empleo) saving("../gasto_catastrofico_2016_2024/resultados/ame_`dep'", replace)
}

*----------------------------------------------------------------------
* 8. Exportar efectos marginales a CSV
*----------------------------------------------------------------------
foreach f in ame_probit ame_interaccion ame_heckprobit_pcond ame_gc10 ame_gc25 ame_gc40 ame_empob {
    use "../gasto_catastrofico_2016_2024/resultados/`f'.dta", clear
    export delimited using "../gasto_catastrofico_2016_2024/resultados/`f'.csv", replace
}

di as res _n "Listo."
log close
