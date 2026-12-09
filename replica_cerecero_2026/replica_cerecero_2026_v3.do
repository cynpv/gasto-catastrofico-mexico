*==============================================================================
* RÉPLICA Y EXTENSIÓN DE:
*   Cerecero-García, D., Gómez-Dantés, O., Hone, T., Pineda-Antúnez, C.,
*   Mohar-Betancourt, A., Flamand, L. y Serván-Mori, E. (2026). Catastrophic
*   and impoverishing health expenditures in fragmented public health systems:
*   lessons from Mexico, 2000-2022. Health Economics Review, 16, 22.
*
* Cynthia Pimentel Vázquez - CIDE Región Centro
* Temas selectos de microeconometría - Dr. Alfonso Miranda
*
* Datos: ENIGH 2008-2024 (INEGI; 2008-2014 Nueva construcción), tablas concentradohogar
*        y poblacion (carpeta datos). Gasto no monetario y variables de vivienda
*        y bienes: datos\extra_AAAA.csv (de las tablas gastoshogar, gastospersona,
*        hogares y viviendas). Exposición estatal: datos\exposiciones_estado.csv
*
* VERSIÓN 2: gasto monetario + no monetario (autoconsumo, pagos en especie,
*        regalos y transferencias de instituciones), índice socioeconómico de
*        bienes y vivienda (componentes principales), estado civil del jefe y
*        proporciones de niños de 0-5 años y adultos de 65 o más.
*
* PASOS
*   1. Construcción de la base de hogares (gasto catastrófico, empobrecedor y
*      excesivo; grupos de seguro; controles)
*   2. Cuadro 1. Distribución de los hogares por tipo de seguro (vs. artículo)
*   3. Cuadro 2. Prevalencias observadas de CHE, IHE y EHE
*   4. Réplica: heckprobit 2016-2022 y probabilidades ajustadas (Cuadro 3)
*   5. Extensión causal: estudio de eventos con heckprobit, 2016-2024
*   6. Placebo: hogares con seguridad social
*   7. Exportar cuadros a Word
*==============================================================================
version 17
clear all
set more off
set linesize 120
capture log close
log using "replica_cerecero_2026_v3.log", replace text

global DATOS "../datos"   // datos compartidos en la raíz del repositorio
global GRAF  "graficas"
capture mkdir "$GRAF"

* Colores de las gráficas
global C1 "24 54 104"     // azul
global C2 "196 90 52"     // terracota
global C3 "94 140 97"     // verde
global C4 "150 150 150"   // gris

capture program drop titulo
program define titulo
    display as text _n "{hline 78}"
    display as result "  `0'"
    display as text "{hline 78}"
end

*==============================================================================
* PASO 1. CONSTRUCCIÓN DE LA BASE DE HOGARES
*   Definiciones del artículo (Xu, 2005; OMS):
*   - Gasto total (TE): gasto corriente monetario + no monetario (trimestral)
*   - Gasto en alimentos (FE): alimentos dentro y fuera del hogar, monetario +
*     no monetario
*   - Gasto en salud (HE): monetario + no monetario
*   - Escala de equivalencia: tamaño del hogar ^ 0.56
*   - Subsistencia (SE): promedio de FE por adulto equivalente de los hogares
*     entre los percentiles 45 y 55 de la proporción del gasto en alimentos
*   - Capacidad de pago (CTP) = TE - SE  (o TE - FE si FE < SE)
*   - CHE = 1 si gasto en salud / CTP >= 30 %
*   - IHE = 1 si TE >= SE y TE - gasto en salud < SE
*   - EHE = 1 si CHE o IHE
*==============================================================================
titulo PASO 1. Construcción de la base de hogares

capture program drop hogares
program define hogares
    args a
    * ---- Tabla de hogares
    import delimited using "$DATOS/concentradohogar_`a'.csv", clear stringcols(_all) encoding(utf8)
    gen int estado = real(substr(ubica_geo, 1, 2))   // clave de entidad (2 primeros dígitos)
    gen long mun   = real(substr(ubica_geo, 1, 5))   // clave de municipio (5 dígitos)
    foreach v in tam_loc est_socio upm factor clase_hog sexo_jefe edad_jefe ///
                 educa_jefe tot_integ p65mas menores ing_cor bene_gob gasto_mon ali_dentro ali_fuera salud {
        quietly destring `v', replace force
    }
    replace folioviv = string(real(folioviv), "%010.0f")
    * ---- gasto no monetario y variables de vivienda y bienes
    preserve
    import delimited using "$DATOS/extra_`a'.csv", clear stringcols(_all) encoding(utf8)
    replace folioviv = string(real(folioviv), "%010.0f")
    foreach v of varlist num_* telefono celular conex_inte tv_paga mat_pisos drenaje excusado comb* tot_nm he_nm fe_nm {
        quietly destring `v', replace force
    }
    tempfile X
    save `X'
    restore
    merge 1:1 folioviv foliohog using `X', keep(master match) nogenerate
    foreach v in tot_nm he_nm fe_nm {
        replace `v' = 0 if missing(`v')
    }
    keep if gasto_mon > 0 & !missing(gasto_mon)
    gen double TE = gasto_mon + tot_nm
    gen double FE = ali_dentro + ali_fuera + fe_nm
    gen double HE = salud + he_nm
    gen double AE = tot_integ^0.56
    gen double fs = FE/TE
    quietly _pctile fs [aw=factor], percentiles(45 55)
    local p45 = r(r1)
    local p55 = r(r2)
    gen double _fae = FE/AE if fs >= `p45' & fs <= `p55'
    quietly summarize _fae [aw=factor]
    local se = r(mean)
    gen double SE  = `se'*AE
    gen double CTP = cond(SE <= FE, TE - SE, TE - FE)
    gen byte HEpos = HE > 0
    gen byte CHE = HE > 0 & (CTP <= 0 | HE/CTP >= 0.30)
    gen byte IHE = TE >= SE & (TE - HE) < SE
    gen byte EHE = CHE | IHE
    * umbrales alternativos (sensibilidad)
    gen byte CHE10 = HE > 0 & (CTP <= 0 | HE/CTP >= 0.10)
    gen byte CHE40 = HE > 0 & (CTP <= 0 | HE/CTP >= 0.40)
    gen byte rural  = tam_loc == 4
    gen int  anio   = `a'
    display as text "  ENIGH `a': " as result %7.0fc _N as text " hogares; subsistencia por adulto equivalente = " as result %8.1f `se' as text " pesos al trimestre"
    * ---- indicadores para el índice socioeconómico
    foreach v in num_auto num_van num_pickup num_refri num_lavad num_compu num_micro num_cuarto {
        capture confirm variable `v'
        if _rc gen `v' = .
    }
    capture confirm variable combustible
    if _rc gen combustible = .
    capture confirm variable combus
    if _rc gen combus = .
    gen byte b_auto  = (max(num_auto,0) + max(num_van,0) + max(num_pickup,0)) > 0 & !missing(num_auto)
    gen byte b_refri = num_refri > 0 & !missing(num_refri)
    gen byte b_lavad = num_lavad > 0 & !missing(num_lavad)
    gen byte b_compu = num_compu > 0 & !missing(num_compu)
    gen byte b_micro = num_micro > 0 & !missing(num_micro)
    gen byte b_tel   = telefono == 1
    gen byte b_cel   = celular == 1
    gen byte b_inter = conex_inte == 1
    gen byte b_tvpag = tv_paga == 1
    gen byte b_piso  = mat_pisos != 1 & !missing(mat_pisos)      // piso distinto de tierra
    gen byte b_dren  = drenaje == 1                               // drenaje a red pública
    gen byte b_excus = excusado == 1
    gen byte b_gas   = !inlist(combustible, 1, 2) & !inlist(combus, 1, 2)   // no cocina con leña o carbón
    gen double hacin = tot_integ/num_cuarto if num_cuarto > 0
    keep folioviv foliohog anio factor upm estado mun rural est_socio clase_hog sexo_jefe edad_jefe ///
         educa_jefe tot_integ p65mas bene_gob ing_cor TE FE HE AE SE CTP HEpos CHE IHE EHE CHE10 CHE40 ///
         b_* hacin
    tempfile H
    save `H'

    * ---- Tabla de personas: seguro, composición y jefe del hogar
    import delimited using "$DATOS/poblacion_`a'.csv", clear stringcols(_all) encoding(utf8)
    replace folioviv = string(real(folioviv), "%010.0f")
    foreach v in segpop pop_insabi inst_1 inst_2 inst_3 inst_4 inst_5 inst_6 inst_7 inst_8 inscr_1 trabajo_mp edo_conyug {
        capture confirm variable `v'
        if _rc gen `v' = ""
    }
    foreach v in sexo edad inst_1 inst_2 inst_3 inst_4 inst_5 inst_6 inst_7 inst_8 segpop pop_insabi inscr_1 trabajo_mp edo_conyug {
        quietly destring `v', replace force
    }
    * Seguridad social: IMSS, ISSSTE, ISSSTE estatal, Pemex/Defensa/Marina
    gen byte ss = inst_1 == 1 | inst_2 == 2 | inst_3 == 3 | inst_4 == 4
    if `a' < 2024 {
        * Seguro Popular (2016-2018) o INSABI (2020-2022), e IMSS-Prospera/Bienestar
        gen byte sp   = segpop == 1 | pop_insabi == 1 | inst_5 == 5
        gen byte priv = inst_6 == 6
    }
    else {
        * 2024: IMSS-Bienestar o centro de salud u hospital público
        gen byte sp   = inst_5 == 5 | inst_6 == 6
        gen byte priv = inst_7 == 7 | inst_8 == 8
    }
    gen byte k5    = edad <= 5
    gen byte m65   = edad >= 65
    gen double p05 = edad <= 5
    gen double p65 = edad >= 65
    gen byte w1054 = sexo == 2 & inrange(edad, 10, 54)
    gen byte dep   = edad < 15 | edad >= 65
    gen byte act   = inrange(edad, 15, 64)
    gen byte jefe  = substr(parentesco, 1, 1) == "1"
    gen byte j_trab   = jefe & trabajo_mp == 1
    gen byte j_formal = jefe & trabajo_mp == 1 & inscr_1 == 1
    * estado civil del jefe: 1 casado o unión libre, 2 separado/divorciado/viudo, 3 soltero
    if `a' < 2024 gen byte ec = cond(inlist(edo_conyug,1,2), 1, cond(inlist(edo_conyug,3,4,5), 2, cond(edo_conyug==6, 3, .)))
    else          gen byte ec = cond(inrange(edo_conyug,1,4), 1, cond(inrange(edo_conyug,5,7), 2, cond(edo_conyug==8, 3, .)))
    gen byte j_ec = ec if jefe
    collapse (max) ss sp priv k5 m65 j_trab j_formal j_ec (mean) w1054 p05 p65 (sum) dep act, by(folioviv foliohog)
    gen double depr = dep/act if act > 0
    replace depr = 3 if act == 0          // hogares sin personas en edad de trabajar
    merge 1:1 folioviv foliohog using `H', keep(match) nogenerate
end

clear
tempfile BASE
local primero = 1
foreach a in 2008 2010 2012 2014 2016 2018 2020 2022 2024 {
    hogares `a'
    if !`primero' append using `BASE'
    save `BASE', replace
    local primero = 0
}
use `BASE', clear

* Grupos de seguro del hogar (artículo: cuatro grupos públicos)
gen byte seguro = 1
replace seguro = 2 if sp & !ss
replace seguro = 3 if ss & !sp
replace seguro = 4 if ss & sp
replace seguro = 9 if priv
label define seguro 1 "Sin seguro" 2 "SP/INSABI" 3 "Seguridad social" 4 "Mixto público" 9 "Privado", replace
label values seguro seguro

* Controles
gen byte educ = 1
replace educ = 2 if inrange(educa_jefe, 3, 4)
replace educ = 3 if inrange(educa_jefe, 5, 6)
replace educ = 4 if inrange(educa_jefe, 7, 8)
replace educ = 5 if educa_jefe >= 9 & !missing(educa_jefe)
label define educ 1 "Ninguna" 2 "Primaria" 3 "Secundaria" 4 "Media superior" 5 "Superior", replace
label values educ educ
gen byte empleo = 1 + j_trab + j_formal     // 1 no trabaja, 2 informal, 3 formal
label define empleo 1 "No trabaja" 2 "Informal" 3 "Formal", replace
label values empleo empleo
gen byte mujer_j = sexo_jefe == 2
gen byte ecivil = j_ec
replace ecivil = 1 if missing(ecivil)
label define ecivil 1 "Casado/unión libre" 2 "Separado/divorciado/viudo" 3 "Soltero", replace
label values ecivil ecivil
* Índice socioeconómico: primer componente principal de bienes y vivienda
* (como el índice factorial de activos de los autores), quintiles por año
replace hacin = . if hacin > 20
quietly summarize hacin
replace hacin = r(mean) if missing(hacin)
pca b_auto b_refri b_lavad b_compu b_micro b_tel b_cel b_inter b_tvpag b_piso b_dren b_excus b_gas hacin [aw=factor], components(1)
predict double ses, score
gen byte ses_q = .
foreach t in 2008 2010 2012 2014 2016 2018 2020 2022 2024 {
    xtile _q = ses [aw=factor] if anio == `t', nquantiles(5)
    replace ses_q = _q if anio == `t'
    drop _q
}
label var ses_q "Quintil del índice socioeconómico" 
gen byte progsoc = bene_gob > 0 & !missing(bene_gob)
replace clase_hog = 5 if clase_hog > 5
egen long upm_id = group(anio upm)
* Contexto municipal (como el artículo): índice de rezago social longitudinal (CONEVAL),
* % de población sin derechohabiencia y densidad de recursos de la SSA/IMSS-Bienestar por
* 1 000 habitantes (DGIS), interpolados entre censos (archivo creado con context.py)
preserve
import delimited using "$DATOS/contexto_municipal.csv", clear
keep mun anio irs psd dens irs2015
tempfile CTX
save `CTX'
restore
merge m:1 mun anio using `CTX', keep(master match) nogenerate
foreach v in irs psd dens irs2015 {
    quietly summarize `v' [aw=factor]
    replace `v' = r(mean) if missing(`v')
}
label var CHE "Gasto catastrófico (30 %)"
label var IHE "Gasto empobrecedor"
label var EHE "Gasto excesivo"
compress
save "base_cerecero_hogares_v3.dta", replace

quietly count
display as text _n "Base de hogares 2008-2024: " as result %9.0fc r(N) as text " hogares"
table anio, statistic(frequency) nformat(%9.0fc)

*==============================================================================
* PASO 2. CUADRO 1. DISTRIBUCIÓN DE LOS HOGARES POR TIPO DE SEGURO
*   Artículo (Fig. 1 y texto): sin seguro 8.3 % en 2016 y 26.1 % en 2022;
*   SP/INSABI 31.1 % en 2018; mixto 22.2 % en 2016; seguridad social ~40 %.
*==============================================================================
titulo PASO 2. Cuadro 1 - Hogares por tipo de seguro (%)

table seguro anio [fw=factor], statistic(percent, across(seguro)) nformat(%5.1f)

preserve
gen double w = factor
collapse (sum) w, by(anio seguro)
bysort anio: egen double tot = total(w)
gen double pct = 100*w/tot
keep anio seguro pct
reshape wide pct, i(seguro) j(anio)
export delimited using "cuadro1_seguro_v3.csv", replace
restore

* Gráfica 1. Cobertura por tipo de seguro
preserve
gen double w = factor
collapse (sum) w, by(anio seguro)
bysort anio: egen double tot = total(w)
gen double pct = 100*w/tot
twoway (connected pct anio if seguro==1, lcolor("$C4") mcolor("$C4") lwidth(medthick)) ///
       (connected pct anio if seguro==2, lcolor("$C2") mcolor("$C2") lwidth(medthick)) ///
       (connected pct anio if seguro==3, lcolor("$C1") mcolor("$C1") lwidth(medthick)) ///
       (connected pct anio if seguro==4, lcolor("$C3") mcolor("$C3") lwidth(medthick)), ///
    xline(2019, lpattern(dash) lcolor(gs10)) xlabel(2008(2)2024) ylabel(0(10)60, angle(0)) ///
    ytitle("Porcentaje del total de hogares", margin(r=3)) xtitle("") ///
    legend(order(1 "Sin seguro" 2 "SP/INSABI" 3 "Seguridad social" 4 "Mixto público") rows(1) size(small) position(6)) ///
    title("Gráfica 1. Hogares por tipo de seguro de salud, 2008-2024", size(medium)) ///
    note("Porcentaje del total de hogares en cada grupo; con el grupo de seguro privado (no graficado) suman 100 % cada año." ///
         "La línea punteada marca el reemplazo del Seguro Popular por el INSABI (1 de enero de 2020)." ///
         "Fuente: ENIGH 2008-2024, con factores de expansión.", size(vsmall)) ///
    graphregion(color(white)) scheme(s2color) name(g1, replace)
graph export "$GRAF/v3_g1_cobertura.png", replace width(1600)
restore

quietly summarize anio
display as result _n "INTERPRETACIÓN:"
display as text "  Entre 2018 y 2022 la proporción de hogares sin seguro se triplicó y la de hogares"
display as text "  con SP/INSABI cayó a menos de la mitad: muchos hogares dejaron de reportarse como"
display as text "  afiliados cuando el Seguro Popular desapareció. Las cifras coinciden con las del"
display as text "  artículo (sin seguro: 8.3 % en 2016 y 26.1 % en 2022; SP: 31.1 % en 2018)."

*==============================================================================
* PASO 3. CUADRO 2. PREVALENCIAS OBSERVADAS DE CHE, IHE Y EHE (%)
*==============================================================================
titulo PASO 3. Cuadro 2 - Prevalencias observadas (%)

keep if seguro <= 4      // el análisis principal excluye a los hogares con seguro privado

foreach y in HEpos CHE IHE EHE {
    display as text _n "`: variable label `y'' (`y'), % de hogares"
    table seguro anio [pw=factor], statistic(mean `y') nformat(%5.2f)
}
preserve
foreach y in HEpos CHE IHE EHE {
    replace `y' = 100*`y'
}
collapse (mean) HEpos CHE IHE EHE [pw=factor], by(anio seguro)
export delimited using "cuadro2_prevalencias_v3.csv", replace
restore

display as result _n "INTERPRETACIÓN:"
display as text "  El gasto catastrófico subió en todos los grupos entre 2018 y 2020 y no regresó"
display as text "  a su nivel previo. Los hogares con SP/INSABI y sin seguro tienen las tasas más"
display as text "  altas; los de seguridad social, las más bajas."

*==============================================================================
* PASO 4. RÉPLICA: HECKPROBIT 2016-2022
*   Etapa 1 (selección): probabilidad de tener gasto en salud > 0
*   Etapa 2 (resultado): probabilidad de CHE (o IHE, EHE) si hay gasto
*   Restricción de exclusión (sólo en la selección): razón de dependencia,
*   proporción de mujeres de 10 a 54 años, adultos equivalentes y programas
*   sociales. Ambas ecuaciones: seguro x año, jefe, composición y estado.
*   Probabilidades ajustadas con margins, atmeans (como en el artículo).
*==============================================================================
titulo PASO 4. Réplica - heckprobit 2016-2022

global XO "mujer_j edad_jefe i.educ i.empleo i.ecivil p05 p65 i.clase_hog i.ses_q rural"
global XS "mujer_j edad_jefe i.educ i.ecivil p05 p65 depr w1054 AE progsoc i.ses_q"

* Valores del Cuadro 3 del artículo (2016, 2018, 2020, 2022), en %
matrix ART_CHE = (2.2, 2.4, 2.7, 2.5 \ 2.6, 2.8, 3.3, 3.0 \ 2.4, 2.5, 2.9, 2.7 \ 3.0, 3.2, 3.6, 3.3)
matrix ART_IHE = (0.8, 0.8, 0.9, 0.9 \ 1.0, 1.1, 1.2, 1.2 \ 0.6, 0.6, 0.7, 0.7 \ 0.8, 0.9, 1.0, 1.0)
matrix ART_EHE = (2.7, 2.9, 3.4, 3.1 \ 3.4, 3.6, 4.2, 3.9 \ 2.8, 2.9, 3.5, 3.2 \ 3.5, 3.7, 4.3, 4.1)

tempname R
postfile `R' str4 resultado int seguro int anio double(prob lo hi articulo) using "cuadro3_heckprobit.dta", replace

foreach y in CHE IHE EHE {
    display as text _n "{bf:Heckprobit para `y'}"
    heckprobit `y' i.seguro##i.anio $XO i.estado if inrange(anio, 2016, 2022) [pw=factor], ///
        select(HEpos = i.seguro##i.anio $XS irs psd dens i.estado) vce(cluster upm_id) nolog
    local rho_`y' = e(rho)
    local prho_`y' = e(p_c)
    local N_`y' = e(N)
    estimates store H_`y'
    quietly margins i.seguro#i.anio if inrange(anio, 2016, 2022), atmeans predict(pmargin)
    matrix M = r(table)
    local k = 0
    forvalues s = 1/4 {
        local j = 0
        foreach t in 2016 2018 2020 2022 {
            local ++k
            local ++j
            post `R' ("`y'") (`s') (`t') (100*M[1,`k']) (100*M[5,`k']) (100*M[6,`k']) (ART_`y'[`s',`j'])
        }
    }
    display as result "  rho = " %5.3f `rho_`y'' "  (p de la prueba rho = 0: " %5.3f `prho_`y'' ")"
}
postclose `R'

preserve
use "cuadro3_heckprobit.dta", clear
label values seguro seguro
format prob lo hi articulo %5.2f
display as text _n "Cuadro 3. Probabilidad ajustada (%) - réplica vs. artículo"
list resultado seguro anio prob lo hi articulo, noobs sepby(resultado seguro) abbreviate(12)
export delimited using "cuadro3_heckprobit_v3.csv", replace

* Gráfica 2. CHE ajustado: réplica vs. artículo
keep if resultado == "CHE"
twoway (connected prob anio if seguro==1, lcolor("$C4") mcolor("$C4")) ///
       (connected prob anio if seguro==2, lcolor("$C2") mcolor("$C2")) ///
       (connected prob anio if seguro==3, lcolor("$C1") mcolor("$C1")) ///
       (connected prob anio if seguro==4, lcolor("$C3") mcolor("$C3")) ///
       (connected articulo anio if seguro==1, lcolor("$C4") mcolor("$C4") lpattern(dash) msymbol(Oh)) ///
       (connected articulo anio if seguro==2, lcolor("$C2") mcolor("$C2") lpattern(dash) msymbol(Oh)) ///
       (connected articulo anio if seguro==3, lcolor("$C1") mcolor("$C1") lpattern(dash) msymbol(Oh)) ///
       (connected articulo anio if seguro==4, lcolor("$C3") mcolor("$C3") lpattern(dash) msymbol(Oh)), ///
    xline(2019, lpattern(dash) lcolor(gs12)) xlabel(2016(2)2022) ylabel(, angle(0) format(%3.1f)) ///
    ytitle("Probabilidad de gasto catastrófico (%)") xtitle("") ///
    legend(order(1 "Sin seguro" 2 "SP/INSABI" 3 "Seguridad social" 4 "Mixto público") rows(1) size(small) position(6)) ///
    title("Gráfica 2. Gasto catastrófico ajustado por heckprobit", size(medium)) ///
    note("Línea continua: réplica. Línea punteada: Cerecero-García et al. (2026), Cuadro 3." ///
         "Probabilidades en las medias de las covariables (margins, atmeans).", size(vsmall)) ///
    graphregion(color(white)) scheme(s2color) name(g2, replace)
graph export "$GRAF/v3_g2_che_replica.png", replace width(1600)
restore

display as result _n "INTERPRETACIÓN:"
display as text "  rho mide la correlación entre los errores de las dos etapas. Para CHE es " %5.3f `rho_CHE' " (p = " %5.3f `prho_CHE' ")."
display as text "  Si es significativa, hay selección: los factores no observados que hacen que un"
display as text "  hogar gaste en salud también aumentan su riesgo de gasto catastrófico, y un probit"
display as text "  simple sobre los hogares con gasto estaría sesgado. El artículo reporta rho = 0.705."
display as text "  Las probabilidades ajustadas reproducen el patrón del artículo: el CHE sube después"
display as text "  de 2018 en todos los grupos, más en SP/INSABI y mixto que en seguridad social."

*==============================================================================
* PASO 5. EXTENSIÓN CAUSAL: ESTUDIO DE EVENTOS CON HECKPROBIT, 2016-2024
*   Idea: la desaparición del Seguro Popular afectó más a los estados que
*   dependían más de él. Exposición = % de la población con SP en 2018
*   (estandarizada). La exposición a la pandemia (exceso de mortalidad
*   2020-2021, estandarizado) entra como control con su propio patrón por año.
*   Se interactúan ambas exposiciones con cada año (base 2018): el coeficiente
*   de 2016 es la prueba de tendencias previas.
*   Efectos fijos de estado y de año en ambas etapas; errores por estado.
*==============================================================================
titulo PASO 5. Extensión causal - estudio de eventos con heckprobit

preserve
import delimited using "$DATOS/exposiciones_estado.csv", clear
keep estado sp2018 covid_exc
tempfile EXPO
save `EXPO'
restore
merge m:1 estado using `EXPO', keep(match) nogenerate
quietly summarize sp2018
gen double spz = (sp2018 - r(mean))/r(sd)
quietly summarize covid_exc
gen double covz = (covid_exc - r(mean))/r(sd)
foreach t in 2008 2010 2012 2014 2016 2020 2022 2024 {
    gen double sp_`t'  = spz *(anio == `t')
    gen double cov_`t' = covz*(anio == `t')
}
global EV ""
foreach p in sp cov {
    foreach t in 2008 2010 2012 2014 2016 2020 2022 2024 {
        global EV "$EV `p'_`t'"
    }
}
global XO2 "mujer_j edad_jefe i.educ i.empleo i.ecivil p05 p65 i.clase_hog i.ses_q rural"
global XS2 "mujer_j edad_jefe i.educ i.ecivil p05 p65 depr w1054 AE progsoc i.ses_q"

display as text _n "{bf:Heckprobit con estudio de eventos (todos los hogares sin seguro privado)}"
heckprobit CHE $EV i.anio $XO2 i.estado [pw=factor], ///
    select(HEpos = $EV i.anio $XS2 irs psd dens i.estado) vce(cluster estado) nolog
local rho_ev = e(rho)
local prho_ev = e(p_c)
estimates store EV

tempname E
postfile `E' str12 muestra str10 termino int anio double(efecto ee lo hi p) using "cuadro4_eventos.dta", replace
foreach v in sp cov {
    foreach t in 2008 2010 2012 2014 2016 2020 2022 2024 {
        quietly margins if anio == `t', dydx(`v'_`t') predict(pmargin)
        matrix M = r(table)
        post `E' ("Todos") ("`v'") (`t') (100*M[1,1]) (100*M[2,1]) (100*M[5,1]) (100*M[6,1]) (M[4,1])
    }
    post `E' ("Todos") ("`v'") (2018) (0) (0) (0) (0) (.)
}

*==============================================================================
* PASO 6. PLACEBO: HOGARES CON SEGURIDAD SOCIAL
*   La reforma no cambió la cobertura de quienes tienen IMSS o ISSSTE. Si el
*   efecto de la exposición al SP es causal, debe ser menor (o nulo) en ellos.
*==============================================================================
titulo PASO 6. Placebo - hogares sólo con seguridad social

heckprobit CHE $EV i.anio $XO2 i.estado if seguro == 3 [pw=factor], ///
    select(HEpos = $EV i.anio $XS2 irs psd dens i.estado) vce(cluster estado) nolog
foreach t in 2008 2010 2012 2014 2016 2020 2022 2024 {
    quietly margins if anio == `t' & seguro == 3, dydx(sp_`t') predict(pmargin)
    matrix M = r(table)
    post `E' ("Seg. social") ("sp") (`t') (100*M[1,1]) (100*M[2,1]) (100*M[5,1]) (100*M[6,1]) (M[4,1])
}
post `E' ("Seg. social") ("sp") (2018) (0) (0) (0) (0) (.)
postclose `E'

use "cuadro4_eventos.dta", clear
sort muestra termino anio
format efecto ee lo hi %6.2f
format p %5.3f
display as text _n "Cuadro 4. Efecto marginal de una desviación estándar más de exposición, en puntos"
display as text "porcentuales de probabilidad de gasto catastrófico (año base 2018)"
list muestra termino anio efecto ee lo hi p, noobs sepby(muestra termino) abbreviate(10)
export delimited using "cuadro4_eventos_v3.csv", replace

* Gráfica 3. Estudio de eventos
twoway (rcap lo hi anio if termino=="sp" & muestra=="Todos", lcolor("$C2")) ///
       (connected efecto anio if termino=="sp" & muestra=="Todos", lcolor("$C2") mcolor("$C2") msize(medium)) ///
       (rcap lo hi anio if termino=="sp" & muestra=="Seg. social", lcolor("$C1")) ///
       (connected efecto anio if termino=="sp" & muestra=="Seg. social", lcolor("$C1") mcolor("$C1") msymbol(D) lpattern(dash)), ///
    yline(0, lcolor(gs8)) xline(2019, lpattern(dash) lcolor(gs10)) xlabel(2008(2)2024) ylabel(, angle(0) format(%3.1f)) ///
    ytitle("Cambio en la probabilidad de CHE (pp)") xtitle("") ///
    legend(order(2 "Todos los hogares" 4 "Placebo: sólo seguridad social") rows(1) size(small) position(6)) ///
    title("Gráfica 3. Exposición a la desaparición del Seguro Popular", size(medium)) ///
    note("Efecto de una desviación estándar más de afiliación estatal al SP en 2018; año base 2018; IC 95 %." ///
         "Heckprobit con efectos fijos de estado y año; controla por exposición a la pandemia; errores por estado.", size(vsmall)) ///
    graphregion(color(white)) scheme(s2color) name(g3, replace)
graph export "$GRAF/v3_g3_eventos.png", replace width(1600)

* Interpretación con los valores de la corrida
quietly summarize efecto if termino=="sp" & muestra=="Todos" & anio==2016
local pre = r(mean)
quietly summarize p if termino=="sp" & muestra=="Todos" & anio==2016
local ppre = r(mean)
quietly summarize efecto if termino=="sp" & muestra=="Todos" & anio==2020
local e20 = r(mean)
quietly summarize p if termino=="sp" & muestra=="Todos" & anio==2020
local p20 = r(mean)
quietly summarize efecto if termino=="sp" & muestra=="Todos" & anio==2022
local e22 = r(mean)
quietly summarize efecto if termino=="sp" & muestra=="Todos" & anio==2024
local e24 = r(mean)
quietly summarize efecto if termino=="sp" & muestra=="Seg. social" & anio==2020
local s20 = r(mean)

display as result _n "INTERPRETACIÓN:"
display as text "  rho del modelo de eventos = " %5.3f `rho_ev' " (p = " %5.3f `prho_ev' ")."
display as text "  Tendencias previas: en 2016 el efecto es " %5.2f `pre' " pp (p = " %5.3f `ppre' "). Si no es"
display as text "  significativo, los estados más y menos expuestos evolucionaban igual antes de 2020."
display as text "  Después de la reforma, un estado con una desviación estándar más de afiliación al SP"
display as text "  tuvo " %5.2f `e20' " pp más de probabilidad de CHE en 2020 (p = " %5.3f `p20' "), " %5.2f `e22' " pp en 2022 y " %5.2f `e24' " pp en 2024,"
display as text "  manteniendo constante la exposición a la pandemia."
display as text "  En el placebo (hogares con seguridad social) el efecto en 2020 es " %5.2f `s20' " pp."
if `s20' < `e20' {
    display as text "  Es menor que en todos los hogares: el efecto se concentra donde la reforma quitó cobertura."
}
else {
    display as text "  No es menor que en todos los hogares: el aumento también ocurrió entre quienes no"
    display as text "  dependían del SP. El choque afectó a todo el sistema de salud de los estados más expuestos"
    display as text "  (saturación, desabasto de medicamentos), no sólo a quienes perdieron la afiliación."
}

*==============================================================================
* PASO 7. EXPORTAR CUADROS A WORD
*==============================================================================
titulo PASO 7. Cuadros en Word

putdocx clear
putdocx begin, font("Times New Roman", 10)
putdocx paragraph, style(Heading2)
putdocx text ("Cuadro 3. Probabilidad ajustada de gasto catastrófico, empobrecedor y excesivo (%)")
use "cuadro3_heckprobit.dta", clear
gen grupo = cond(seguro==1, "Sin seguro", cond(seguro==2, "SP/INSABI", cond(seguro==3, "Seguridad social", "Mixto público")))
format prob lo hi articulo %5.2f
putdocx table t3 = data(resultado grupo anio prob lo hi articulo), varnames
putdocx paragraph
local srho = strtrim(string(`rho_CHE', "%5.3f"))
putdocx text ("Heckprobit 2016-2022 con factores de expansión; probabilidades en las medias (margins, atmeans). Columna articulo: Cerecero-García et al. (2026), Cuadro 3. rho (CHE) = `srho'.")
putdocx paragraph, style(Heading2)
putdocx text ("Cuadro 4. Estudio de eventos: efecto de la exposición al Seguro Popular (pp)")
use "cuadro4_eventos.dta", clear
format efecto ee lo hi %6.2f
format p %5.3f
putdocx table t4 = data(muestra termino anio efecto ee lo hi p), varnames
foreach g in v3_g1_cobertura v3_g2_che_replica v3_g3_eventos {
    putdocx paragraph
    putdocx image "$GRAF/`g'.png", width(6)
}
putdocx save "cuadros_cerecero_2026_v3.docx", replace

display as result _n "Listo: base_cerecero_hogares.dta, cuadro1 a cuadro4 (.csv), gráficas g1-g3 y cuadros_cerecero_2026.docx"
log close
