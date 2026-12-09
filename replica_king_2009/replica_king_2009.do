*==============================================================================
* RÉPLICA: King et al. (2009). "Public policy for the poor? A randomised
* assessment of the Mexican universal health insurance programme".
* The Lancet 373(9673): 1447-54.
*
* Cynthia Pimentel Vázquez - CIDE Región Centro
* Datos: Harvard Dataverse, doi:10.7910/DVN/P6NC0M
*        ALL.dta (encuestas 2005 y 2006) y clustmatchlist.dta (pares)
*
* QUÉ HACE ESTE DO-FILE (y qué muestra en pantalla mientras corre)
*   Paso 1. Datos: cuántos conglomerados, pares y hogares hay por grupo.
*   Paso 2. Construye el gasto catastrófico con la definición de los autores.
*   Paso 3. Cuadro A: balance en la línea base (¿funcionó el azar?).
*   Paso 4. Cuadro B y Gráfica 1: afiliación al Seguro Popular (primera etapa).
*   Paso 5. Cuadro 1 y Gráficas 2-3: efecto en gasto catastrófico (ITT, CACE).
*   Paso 6. Gráfica 4: el efecto par por par.
*   Paso 7. Gráfica 5: antes (2005) y después (2006).
*   Paso 8. Cuadro 2 y Gráfica 6: gasto de bolsillo por rubro.
*   Paso 9. Documento Word con todos los cuadros y gráficas.
*
* Después de cada resultado aparece un bloque "INTERPRETACIÓN" que se escribe
* con los números de esta corrida.
*==============================================================================

clear all
set more off
set linesize 120
version 15
set scheme s2color
graph set window fontface "Arial"

* --- Carpeta de trabajo (se prueba en ambas computadoras) --------------------
capture cd "C:\Users\USER\Desktop\Tercer semestre\Microeconometría\Articulo"
capture cd "C:\Users\cynth\OneDrive\Escritorio\Tercer semestre\2. Temas selectos de microeconometria\Articulo"
global DATA "dataverse_files"
capture mkdir "graficas"

capture log close
capture log using "replica_king_2009.log", replace text
if _rc capture log using "replica_king_2009_b.log", replace text

* Colores de las gráficas
global CCTRL "gs10"
global CTRAT "navy"
global CART  "cranberry"

* Programa auxiliar para encabezados en pantalla
capture program drop titulo
program define titulo
    display _n as text "{hline 78}"
    display as result "  `0'"
    display as text "{hline 78}"
end

*==============================================================================
* PASO 1. DATOS Y DISEÑO
*==============================================================================
titulo PASO 1. Datos y diseño del experimento

use "$DATA/clustmatchlist.dta", clear
keep cluster clust_match
tempfile pares
save `pares'

use "$DATA/ALL.dta", clear
merge m:1 cluster using `pares', keep(match) nogenerate
label var clust_match "Par emparejado (1-50)"
label define trat 0 "Control" 1 "Tratamiento"
label values treatment trat

* Códigos de "no sabe" -> perdido
foreach v of varlist P03D* {
    capture confirm numeric variable `v'
    if !_rc quietly replace `v' = . if inlist(`v', 9998, 9999, 99998, 99999, 999998, 999999)
}

display as text _n "Hogares por grupo (encuesta de 2005):"
tabulate treatment
display as text _n "Conglomerados por estado y grupo:"
preserve
quietly bysort cluster: keep if _n == 1
tabulate entidad treatment
quietly count
local nclus = r(N)
restore
quietly levelsof clust_match
local npares : word count `r(levels)'
quietly count
local nhog = r(N)
quietly count if !missing(in_sp_T2)
local nhog2 = r(N)

display as result _n "INTERPRETACIÓN:"
display as text "  El experimento tiene `nclus' conglomerados de salud agrupados en `npares' pares."
display as text "  En cada par, uno fue asignado al azar al tratamiento (promoción del"
display as text "  Seguro Popular y mejora de unidades) y el otro quedó como control."
display as text "  Se encuestaron `nhog' hogares en 2005 y se volvió a entrevistar a `nhog2' en 2006."
display as text "  Como el azar se aplica DENTRO de cada par, todas las comparaciones se"
display as text "  hacen entre conglomerados del mismo par."

*==============================================================================
* PASO 2. GASTO CATASTRÓFICO (definición de los autores: cata4.30)
*   - Gasto total anual        = P03D02 (total del último mes) x 12
*   - Gasto de bolsillo anual  = P03D11 (salud, último mes) x 12
*   - Subsistencia (Xu, OMS): gasto en alimentos por adulto equivalente
*     (hhsize^0.56) de los hogares entre los percentiles 45 y 55 de la
*     proporción del gasto en alimentos
*   - Capacidad de pago = gasto - subsistencia (o gasto - alimentos si la
*     subsistencia supera lo que el hogar gasta en alimentos); mínimo 0
*   - Catastrófico: gasto de bolsillo / capacidad de pago >= 0.30
*   Fuente: Eval/postprocess06.R del código de réplica de los autores.
*==============================================================================
titulo PASO 2. Construcción del gasto catastrófico

capture program drop construye
program define construye
    args t hh
    gen double exp`t'  = P03D02`t'*12
    gen double oop`t'  = P03D11`t'*12
    gen double food`t' = P03D03`t'*12
    gen double eq`t'   = `hh'^0.56
    gen double ff`t'   = food`t'/exp`t' if exp`t' > 0 & !missing(exp`t', food`t')
    * percentiles 45 y 55 al estilo de R (tipo 7), como en el código original
    tempvar orden
    gen long `orden' = _n
    sort ff`t'
    quietly count if !missing(ff`t')
    local n = r(N)
    foreach p in 45 55 {
        local h  = (`n'-1)*`p'/100 + 1
        local lo = floor(`h')
        local q`p' = ff`t'[`lo'] + (`h'-`lo')*(ff`t'[`lo'+1] - ff`t'[`lo'])
    }
    sort `orden'
    gen double _fe`t' = food`t'/eq`t' if ff`t' > `q45' & ff`t' < `q55' & !missing(ff`t')
    quietly summarize _fe`t'
    gen double subs`t' = r(mean)*eq`t'
    gen double ctp`t' = exp`t' - subs`t'
    quietly replace ctp`t' = exp`t' - food`t' if subs`t' > food`t' & !missing(food`t')
    quietly replace ctp`t' = 0 if ctp`t' < 0
    gen double hfc`t' = oop`t'/ctp`t'
    quietly replace hfc`t' = 0 if ctp`t' == 0 & !missing(oop`t')
    quietly replace hfc`t' = 1 if hfc`t' > 1 & !missing(hfc`t')
    gen byte che`t' = hfc`t' >= 0.30 if !missing(hfc`t')
    drop _fe`t'
    label var che`t' "Gasto catastrófico (>=30% capacidad de pago)"
end

construye ""    hhsize
construye "_T2" hhsize_T2

gen byte pobre = assets < 0.5 if !missing(assets)
gen byte jefa  = hhsex == 0   if !missing(hhsex)
label var pobre "Hogar de activos bajos (<5 de 9 bienes)"
label var jefa  "Jefa de hogar"

display as text _n "Proporción de hogares con gasto catastrófico:"
tabstat che che_T2, by(treatment) statistics(mean n) format(%6.3f) nototal

quietly summarize che
local m05 = r(mean)*100
quietly summarize che_T2
local m06 = r(mean)*100
display as result _n "INTERPRETACIÓN:"
display as text "  En 2005, " %4.1f `m05' "% de los hogares tuvo gasto catastrófico; en 2006, " %4.1f `m06' "%."
display as text "  Es decir, alrededor de 1 de cada " %2.0f 100/`m06' " hogares gastó en salud al menos"
display as text "  30% de lo que le quedaba después de cubrir su alimentación básica."
display as text "  Estos son promedios simples; el efecto del programa se estima en el Paso 5."

*==============================================================================
* ESTIMADOR DE PARES EMPAREJADOS (Imai, King y Nall 2009)
*   ITT = promedio ponderado (por tamaño del par) de la diferencia
*         control - tratamiento dentro de cada par.
*   Positivo = el grupo tratado tiene MENOS del resultado.
*   r(ctrl) media del control, r(trat) media del tratado, r(itt), r(se)
*==============================================================================
capture program drop ittpar
program define ittpar, rclass
    syntax varname [if]
    preserve
    marksample touse
    quietly keep if `touse'
    quietly collapse (mean) y = `varlist' (count) n = `varlist', by(clust_match treatment)
    quietly reshape wide y n, i(clust_match) j(treatment)
    quietly drop if missing(y0) | missing(y1)
    quietly gen double w    = n0 + n1
    quietly gen double diff = y0 - y1
    quietly summarize w
    local W = r(sum)
    local k = r(N)
    quietly gen double wd  = w*diff
    quietly summarize wd
    local est = r(sum)/`W'
    quietly gen double wy0 = w*y0
    quietly summarize wy0
    local ctrl = r(sum)/`W'
    quietly gen double wy1 = w*y1
    quietly summarize wy1
    local trat = r(sum)/`W'
    quietly gen double wn  = w/`W'*`k'
    quietly gen double dev = (wn*diff - `est')^2
    quietly summarize dev
    local var = `k'/((`k'-1)*`k'^2)*r(sum)
    restore
    return scalar ctrl = `ctrl'
    return scalar trat = `trat'
    return scalar itt  = `est'
    return scalar se   = sqrt(`var')
    return scalar k    = `k'
end

*==============================================================================
* PASO 3. CUADRO A: BALANCE EN LA LÍNEA BASE (2005)
*   Si el azar funcionó, los grupos deben ser parecidos ANTES del tratamiento.
*==============================================================================
titulo PASO 3. Cuadro A - Balance en la línea base (2005)

gen byte rural = urbrur == 1
label var che      "Gasto catastrófico (proporción)"
label var oop      "Gasto de bolsillo en salud (pesos al año)"
label var exp      "Gasto total del hogar (pesos al año)"
label var hhsize   "Integrantes del hogar"
label var hhage    "Edad del jefe"
label var hheduc   "Escolaridad del jefe (nivel)"
label var jefa     "Jefa de hogar"
label var assets   "Índice de activos (0-1)"
label var pobre    "Activos bajos"
label var rural    "Rural"
label var healthins "Algún seguro de salud"
label var in_sp    "Afiliado al Seguro Popular"

tempname BA
postfile `BA' str45 variable ctrl trat dif ee t using "cuadroA_balance.dta", replace
local nsig = 0
local nvar = 0
foreach v in che oop exp hhsize hhage hheduc jefa assets pobre rural healthins in_sp {
    local lab : variable label `v'
    ittpar `v'
    local tt = r(itt)/r(se)
    post `BA' ("`lab'") (r(ctrl)) (r(trat)) (-r(itt)) (r(se)) (-`tt')
    local ++nvar
    if abs(`tt') > 1.96 & !missing(`tt') {
        local ++nsig
        local siglist "`siglist' `v'"
    }
}
postclose `BA'

preserve
use "cuadroA_balance.dta", clear
format ctrl trat dif ee t %9.3f
display as text _n "Cuadro A. Medias en 2005 y diferencia tratamiento - control (pares)"
list variable ctrl trat dif ee t, noobs sep(0) abbreviate(20)
export delimited using "cuadroA_balance.csv", replace
restore

ittpar che
local bal = -r(itt)*100
local bal_se = r(se)*100
display as result _n "INTERPRETACIÓN:"
display as text "  En 2005, la diferencia en gasto catastrófico entre tratamiento y control fue"
display as text "  de " %5.2f `bal' " puntos (EE " %4.2f `bal_se' "): prácticamente cero. Antes del programa"
display as text "  los dos grupos tenían el mismo nivel del resultado que nos interesa."
display as text "  De `nvar' características revisadas, `nsig' difieren de forma significativa (|t|>1.96):`siglist'."
preserve
use "cuadroA_balance.dta", clear
quietly summarize ctrl if variable == "Afiliado al Seguro Popular"
local sp_c = r(mean)*100
quietly summarize trat if variable == "Afiliado al Seguro Popular"
local sp_t = r(mean)*100
restore
display as text "  Con 12 comparaciones, esperaríamos ~1 significativa sólo por azar."
display as text "  Las características del hogar (tamaño, edad, escolaridad, activos, gasto)"
display as text "  están balanceadas. Rural es idéntico porque cada par se formó con"
display as text "  conglomerados del mismo tipo (su diferencia es 0 por diseño)."
display as text "  La excepción es la afiliación: en 2005 ya estaba afiliado el " %4.1f `sp_t' "% de los"
display as text "  tratados contra " %4.1f `sp_c' "% del control (y por eso también 'algún seguro')."
display as text "  Posiblemente la afiliación ya había comenzado en algunos conglomerados"
display as text "  tratados cuando se levantó la encuesta. Lo importante para el resultado es"
display as text "  que el gasto catastrófico SÍ estaba balanceado en 2005."

*==============================================================================
* PASO 4. CUADRO B Y GRÁFICA 1: AFILIACIÓN (PRIMERA ETAPA)
*   El tratamiento era una INVITACIÓN a afiliarse; no todos aceptaron.
*==============================================================================
titulo PASO 4. Cuadro B - Afiliación al Seguro Popular (primera etapa)

tempname AF
postfile `AF' str20 grupo ctrl05 trat05 ctrl06 trat06 using "cuadroB_afiliacion.dta", replace
foreach g in todos pobre nopobre jefa {
    if "`g'" == "todos"   local cond "if 1"
    if "`g'" == "pobre"   local cond "if pobre == 1"
    if "`g'" == "nopobre" local cond "if pobre == 0"
    if "`g'" == "jefa"    local cond "if jefa == 1"
    ittpar in_sp `cond'
    local c5 = r(ctrl)*100
    local t5 = r(trat)*100
    ittpar in_sp_T2 `cond'
    post `AF' ("`g'") (`c5') (`t5') (r(ctrl)*100) (r(trat)*100)
}
postclose `AF'

preserve
use "cuadroB_afiliacion.dta", clear
format ctrl05 trat05 ctrl06 trat06 %6.1f
display as text _n "Cuadro B. Hogares afiliados al Seguro Popular (%)"
list, noobs sep(0)
export delimited using "cuadroB_afiliacion.csv", replace
local a_c = ctrl06[1]
local a_t = trat06[1]
local a_cp = ctrl06[2]
local a_tp = trat06[2]
local a_cr = ctrl06[3]
local a_tr = trat06[3]

* Gráfica 1
gen orden = _n
label define gr 1 "Todos" 2 "Activos bajos" 3 "Activos altos" 4 "Jefa de hogar"
label values orden gr
graph bar ctrl06 trat06, over(orden) ///
    bar(1, color($CCTRL)) bar(2, color($CTRAT)) ///
    blabel(bar, format(%4.0f) size(small)) ///
    legend(order(1 "Control" 2 "Tratamiento") rows(1) position(6)) ///
    ytitle("% de hogares afiliados (2006)") ylabel(0(20)80, angle(0)) ///
    title("Gráfica 1. Afiliación al Seguro Popular en 2006", size(medium)) ///
    note("Promedios ponderados por tamaño del par." "Fuente: King et al. (2009), datos de réplica.", size(small)) ///
    graphregion(color(white)) name(g1, replace)
graph export "graficas/g1_afiliacion.png", replace width(1600)
restore

display as result _n "INTERPRETACIÓN:"
display as text "  En 2006 se afilió el " %4.1f `a_t' "% de los hogares tratados frente a " %4.1f `a_c' "% del control."
display as text "  La invitación aumentó la afiliación en " %4.1f `a_t'-`a_c' " puntos: el tratamiento SÍ cambió"
display as text "  quién tenía seguro (primera etapa fuerte). Pero más de la mitad de los"
display as text "  tratados no se afilió, por eso distinguimos:"
display as text "   - ITT: efecto de ser INVITADO (incluye a quienes no se afiliaron)."
display as text "   - CACE: efecto en quienes se afiliaron PORQUE fueron invitados."
display as text "  La respuesta fue mayor en hogares de activos bajos (" %4.1f `a_tp' "% vs " %4.1f `a_cp' "%)"
display as text "  que en los de activos altos (" %4.1f `a_tr' "% vs " %4.1f `a_cr' "%), porque el programa"
display as text "  estaba dirigido a hogares sin seguridad social y de menores ingresos."

*==============================================================================
* PASO 5. CUADRO 1 Y GRÁFICAS 2-3: EFECTO EN GASTO CATASTRÓFICO
*==============================================================================
titulo PASO 5. Cuadro 1 - Efecto en gasto catastrófico (2006)

tempname R
postfile `R' str20 grupo ctrl trat itt se lo hi cace takeup_c takeup_t ols ols_se n ///
    using "resultados_king_cuadro1.dta", replace

foreach g in todos pobre nopobre jefa {
    if "`g'" == "todos"   local cond "if 1"
    if "`g'" == "pobre"   local cond "if pobre == 1"
    if "`g'" == "nopobre" local cond "if pobre == 0"
    if "`g'" == "jefa"    local cond "if jefa == 1"

    ittpar che_T2 `cond'
    local c  = r(ctrl)*100
    local tr = r(trat)*100
    local i  = r(itt)*100
    local s  = r(se)*100
    ittpar in_sp_T2 `cond'
    local tc = r(ctrl)*100
    local tt = r(trat)*100
    local cace = `i'/(`tt' - `tc')*100

    quietly regress che_T2 treatment i.clust_match `cond', vce(cluster cluster)
    local b  = -_b[treatment]*100
    local bs = _se[treatment]*100
    local nn = e(N)

    post `R' ("`g'") (`c') (`tr') (`i') (`s') (`i'-1.96*`s') (`i'+1.96*`s') (`cace') ///
        (`tc') (`tt') (`b') (`bs') (`nn')
}
postclose `R'

preserve
use "resultados_king_cuadro1.dta", clear
gen articulo_itt  = cond(grupo=="todos",1.9, cond(grupo=="pobre",3.0, cond(grupo=="nopobre",0.9,1.4)))
gen articulo_cace = cond(grupo=="todos",5.2, cond(grupo=="pobre",6.5, cond(grupo=="nopobre",3.0,3.8)))
gen articulo_ctrl = cond(grupo=="todos",8.4, cond(grupo=="pobre",9.9, cond(grupo=="nopobre",7.1,8.5)))
format ctrl trat itt se lo hi cace takeup_c takeup_t ols ols_se articulo* %6.2f
display as text _n "Cuadro 1. Reducción en gasto catastrófico (puntos porcentuales)"
display as text "  ctrl/trat: % con gasto catastrófico; itt y cace: control - tratamiento"
list grupo ctrl trat itt se lo hi articulo_itt cace articulo_cace, noobs sep(0)
display as text _n "Robustez: MCO con efectos fijos de par, errores agrupados por conglomerado"
list grupo itt ols ols_se n, noobs sep(0)
export delimited using "resultados_king_cuadro1.csv", replace
save "resultados_king_cuadro1.dta", replace

* Guardar números para la interpretación
forvalues r = 1/4 {
    local G`r'   = grupo[`r']
    local C`r'   = ctrl[`r']
    local I`r'   = itt[`r']
    local S`r'   = se[`r']
    local L`r'   = lo[`r']
    local H`r'   = hi[`r']
    local K`r'   = cace[`r']
    local O`r'   = ols[`r']
}

* Gráfica 2: ITT con intervalo de 95% y el valor del artículo
gen pos = 5 - _n
label define pos 4 "Todos" 3 "Activos bajos" 2 "Activos altos" 1 "Jefa de hogar"
label values pos pos
twoway (rcap lo hi pos, horizontal lcolor($CTRAT)) ///
       (scatter pos itt, msymbol(O) mcolor($CTRAT) msize(medlarge)) ///
       (scatter pos articulo_itt, msymbol(X) mcolor($CART) msize(large)), ///
    xline(0, lpattern(dash) lcolor(gs8)) ///
    ylabel(1/4, valuelabel angle(0) noticks) yscale(range(0.5 4.5)) ytitle("") ///
    xtitle("Reducción en gasto catastrófico (puntos porcentuales)") xlabel(-2(1)6, format(%2.0f)) ///
    legend(order(2 "Réplica (IC 95%)" 3 "King et al. (2009)") rows(1) position(6)) ///
    title("Gráfica 2. Efecto de la invitación al Seguro Popular (ITT)", size(medium)) ///
    note("Estimador de pares emparejados (Imai, King y Nall 2009)." "A la derecha de 0 = menos gasto catastrófico en el grupo tratado.", size(small)) ///
    graphregion(color(white)) name(g2, replace)
graph export "graficas/g2_itt_grupos.png", replace width(1600)

* Gráfica 3: tasa de gasto catastrófico por grupo y brazo
graph bar ctrl trat, over(pos, descending) ///
    bar(1, color($CCTRL)) bar(2, color($CTRAT)) ///
    blabel(bar, format(%4.1f) size(small)) ///
    legend(order(1 "Control" 2 "Tratamiento") rows(1) position(6)) ///
    ytitle("% de hogares con gasto catastrófico (2006)") ylabel(0(3)12, angle(0)) ///
    title("Gráfica 3. Gasto catastrófico en 2006 por grupo", size(medium)) ///
    note("Promedios ponderados por tamaño del par.") ///
    graphregion(color(white)) name(g3, replace)
graph export "graficas/g3_che_grupos.png", replace width(1600)
restore

display as result _n "INTERPRETACIÓN (Cuadro 1, Gráficas 2 y 3):"
display as text "  TODOS LOS HOGARES. En el control, " %4.1f `C1' "% tuvo gasto catastrófico. Ser invitado"
display as text "  al Seguro Popular lo redujo en " %4.2f `I1' " puntos (IC 95%: " %4.2f `L1' " a " %4.2f `H1' "),"
display as text "  una caída de " %3.0f 100*`I1'/`C1' "% respecto al control. El artículo reporta 1.9 puntos."
if `L1' > 0 display as text "  El intervalo no incluye el cero: el efecto es estadísticamente significativo."
else        display as text "  El intervalo incluye el cero: el efecto no es significativo al 5%."
display as text "  Entre quienes se afiliaron por la invitación (CACE) la reducción es de " %4.2f `K1' " puntos."
display as text ""
display as text "  ACTIVOS BAJOS (más pobres): reducción de " %4.2f `I2' " puntos (IC: " %4.2f `L2' " a " %4.2f `H2' ")"
display as text "  sobre una base de " %4.1f `C2' "%; CACE = " %4.2f `K2' ". Artículo: 3.0 y 6.5."
display as text "  ACTIVOS ALTOS: reducción de " %4.2f `I3' " puntos (IC: " %4.2f `L3' " a " %4.2f `H3' ")."
if `L3' <= 0 display as text "  En estos hogares el efecto NO es significativo, igual que en el artículo."
display as text "  JEFA DE HOGAR: reducción de " %4.2f `I4' " puntos (IC: " %4.2f `L4' " a " %4.2f `H4' ")."
display as text ""
display as text "  CONCLUSIÓN: el Seguro Popular protegió sobre todo a los hogares pobres, que"
display as text "  son los más expuestos al gasto catastrófico y los que más se afiliaron."
display as text "  La regresión con efectos fijos de par da " %4.2f `O1' " puntos para todos, casi lo"
display as text "  mismo que el estimador de pares: el resultado no depende del método."
display as text "  Diferencias con el artículo: los autores imputaron datos faltantes (Amelia);"
display as text "  aquí se usan casos completos."

*==============================================================================
* PASO 6. GRÁFICA 4: EL EFECTO PAR POR PAR
*==============================================================================
titulo PASO 6. Gráfica 4 - Diferencias dentro de cada par

preserve
keep if !missing(che_T2)
collapse (mean) y = che_T2 (count) n = che_T2, by(clust_match treatment)
reshape wide y n, i(clust_match) j(treatment)
drop if missing(y0) | missing(y1)
gen dif = (y0 - y1)*100
gen w = n0 + n1
summarize dif [aw = w]
local media = r(mean)
quietly count if dif > 0
local npos = r(N)
quietly count
local ntot = r(N)
sort dif
gen rango = _n
twoway (bar dif rango, color($CTRAT) barwidth(0.7)), ///
    yline(0, lcolor(gs6)) yline(`media', lpattern(dash) lcolor($CART)) ///
    ytitle("Control - tratamiento (puntos porcentuales)") ///
    xtitle("Pares ordenados de menor a mayor diferencia") xlabel(none) ///
    title("Gráfica 4. Diferencia en gasto catastrófico en cada par", size(medium)) ///
    ylabel(-20(10)20, angle(0)) ///
    note("Línea punteada: promedio ponderado por tamaño del par (= ITT)." "Barra arriba de 0: el conglomerado tratado tuvo menos gasto catastrófico que su control.", size(small)) ///
    graphregion(color(white)) name(g4, replace)
graph export "graficas/g4_pares.png", replace width(1600)
restore

display as result _n "INTERPRETACIÓN:"
display as text "  Cada barra es un par. En `npos' de `ntot' pares el conglomerado tratado tuvo"
display as text "  MENOS gasto catastrófico que su control. El promedio ponderado de estas"
display as text "  diferencias (" %4.2f `media' " puntos) es exactamente el ITT del Cuadro 1."
display as text "  La variación entre pares es grande: por eso el error estándar se calcula"
display as text "  con la dispersión de estas 50 diferencias, no con el número de hogares."

*==============================================================================
* PASO 7. GRÁFICA 5: ANTES (2005) Y DESPUÉS (2006)
*==============================================================================
titulo PASO 7. Gráfica 5 - Antes y después

ittpar che
local c05 = r(ctrl)*100
local t05 = r(trat)*100
ittpar che_T2
local c06 = r(ctrl)*100
local t06 = r(trat)*100
local dd  = (`c06'-`c05') - (`t06'-`t05')

preserve
clear
set obs 4
gen anio  = cond(_n <= 2, 2005, 2006)
gen grupo = mod(_n - 1, 2)
gen y = .
replace y = `c05' in 1
replace y = `t05' in 2
replace y = `c06' in 3
replace y = `t06' in 4
twoway (connected y anio if grupo == 0, color($CCTRL) msymbol(O) lwidth(medthick)) ///
       (connected y anio if grupo == 1, color($CTRAT) msymbol(D) lwidth(medthick)), ///
    xlabel(2005 "Línea base (2005)" 2006 "Seguimiento (2006)") xscale(range(2004.7 2006.3)) ///
    ylabel(, angle(0) format(%3.0f)) ytitle("% de hogares con gasto catastrófico") xtitle("") ///
    legend(order(1 "Control" 2 "Tratamiento") rows(1) position(6)) ///
    title("Gráfica 5. Gasto catastrófico antes y después del tratamiento", size(medium)) ///
    note("Promedios ponderados por tamaño del par.") ///
    graphregion(color(white)) name(g5, replace)
graph export "graficas/g5_antes_despues.png", replace width(1600)
restore

display as result _n "INTERPRETACIÓN:"
display as text "  En 2005 ambos grupos partían casi del mismo nivel (control " %4.1f `c05' "%, tratamiento " %4.1f `t05' "%)."
display as text "  En 2006 el control subió a " %4.1f `c06' "% y el tratamiento quedó en " %4.1f `t06' "%."
display as text "  El gasto catastrófico aumentó en general, pero menos donde llegó el programa."
display as text "  La diferencia en diferencias es " %4.2f `dd' " puntos, muy parecida al ITT: como el"
display as text "  azar equilibró la línea base, comparar sólo 2006 basta."

*==============================================================================
* PASO 8. CUADRO 2 Y GRÁFICA 6: GASTO DE BOLSILLO POR RUBRO (pesos al año)
*==============================================================================
titulo PASO 8. Cuadro 2 - Gasto de bolsillo por rubro

gen double gtot_T2 = P03D11_T2*12
gen double g15_T2  = P03D15_T2*4
gen double g16_T2  = P03D16_T2*4
gen double g19_T2  = P03D19_T2*4/eq_T2
gen double g20_T2  = P03D20_T2*4
label var gtot_T2 "Gasto de bolsillo en salud"
label var g15_T2  "Hospitalización"
label var g16_T2  "Atención ambulatoria"
label var g19_T2  "Medicinas (por adulto equivalente)"
label var g20_T2  "Aparatos (lentes, prótesis)"

tempname GA
postfile `GA' str40 rubro ctrl_t itt_t se_t ctrl_p itt_p se_p ///
    using "resultados_king_cuadro2.dta", replace
foreach v in gtot_T2 g15_T2 g16_T2 g19_T2 g20_T2 {
    local lab : variable label `v'
    ittpar `v'
    local a = r(ctrl)
    local b = r(itt)
    local c = r(se)
    ittpar `v' if pobre == 1
    post `GA' ("`lab'") (`a') (`b') (`c') (r(ctrl)) (r(itt)) (r(se))
}
postclose `GA'

preserve
use "resultados_king_cuadro2.dta", clear
gen art_t = cond(_n==1,258.0, cond(_n==2,96.9, cond(_n==3,116.7, cond(_n==4,20.0,-8.8))))
gen art_p = cond(_n==1,425.6, cond(_n==2,188.2, cond(_n==3,176.7, cond(_n==4,17.8,-0.2))))
format ctrl_t itt_t se_t ctrl_p itt_p se_p art_t art_p %8.1f
display as text _n "Cuadro 2. Reducción en gasto de bolsillo (pesos al año, control - tratamiento)"
list rubro ctrl_t itt_t se_t art_t ctrl_p itt_p se_p art_p, noobs sep(0) abbreviate(12)
export delimited using "resultados_king_cuadro2.csv", replace
forvalues r = 1/5 {
    local R`r' = rubro[`r']
    local T`r' = itt_t[`r']
    local P`r' = itt_p[`r']
    local SP`r' = se_p[`r']
    local ST`r' = se_t[`r']
}
gen lo_p = itt_p - 1.96*se_p
gen hi_p = itt_p + 1.96*se_p
gen pos = 6 - _n
label define rub 5 "Total" 4 "Hospitalización" 3 "Ambulatoria" 2 "Medicinas" 1 "Aparatos"
label values pos rub
twoway (rcap lo_p hi_p pos, horizontal lcolor($CTRAT)) ///
       (scatter pos itt_p, msymbol(O) mcolor($CTRAT) msize(medlarge)) ///
       (scatter pos art_p, msymbol(X) mcolor($CART) msize(large)), ///
    xline(0, lpattern(dash) lcolor(gs8)) ///
    ylabel(1/5, valuelabel angle(0) noticks) yscale(range(0.5 5.5)) ytitle("") ///
    xtitle("Reducción en gasto de bolsillo (pesos al año)") ///
    legend(order(2 "Réplica (IC 95%)" 3 "King et al. (2009)") rows(1) position(6)) ///
    title("Gráfica 6. Efecto en gasto de bolsillo, hogares de activos bajos", size(medium)) ///
    note("ITT de pares emparejados." "A la derecha de 0 = el grupo tratado gastó menos.", size(small)) ///
    graphregion(color(white)) name(g6, replace)
graph export "graficas/g6_gasto_rubros.png", replace width(1600)
restore

display as result _n "INTERPRETACIÓN:"
display as text "  En los hogares de activos bajos, la invitación redujo el gasto de bolsillo"
display as text "  total en " %5.0f `P1' " pesos al año (EE " %4.0f `SP1' "); el artículo reporta 425.6."
display as text "  La reducción viene de hospitalización (" %4.0f `P2' " pesos) y atención ambulatoria"
display as text "  (" %4.0f `P3' " pesos): los servicios que el Seguro Popular cubría directamente."
display as text "  En medicinas (" %4.0f `P4' ") y aparatos (" %4.0f `P5' ") no hay efecto claro:"
display as text "  el programa no redujo lo que los hogares pagaban por medicamentos, quizá"
display as text "  porque las unidades no siempre los tenían disponibles."
display as text "  Para todos los hogares la reducción total es de " %5.0f `T1' " pesos (EE " %4.0f `ST1' "),"
display as text "  menos precisa, como en el artículo (258, no significativa)."

*==============================================================================
* PASO 9. DOCUMENTO WORD CON CUADROS Y GRÁFICAS
*==============================================================================
titulo PASO 9. Documento Word

putdocx clear
putdocx begin, font("Arial", 10)
putdocx paragraph, style(Title)
putdocx text ("Réplica de King et al. (2009): Seguro Popular y gasto catastrófico")
putdocx paragraph
putdocx text ("Cynthia Pimentel Vázquez. Experimento aleatorio por conglomerados en 50 pares. ITT: estimador de pares emparejados (Imai, King y Nall 2009). CACE: ITT dividido entre el efecto en afiliación. Valores en puntos porcentuales; positivo = menos gasto catastrófico en el grupo tratado.")

putdocx paragraph, style(Heading2)
putdocx text ("Cuadro A. Balance en la línea base (2005)")
use "cuadroA_balance.dta", clear
format ctrl trat dif ee t %9.3f
putdocx table tA = data(variable ctrl trat dif ee t), varnames
putdocx table tA(1,1) = ("Variable")
putdocx table tA(1,2) = ("Control")
putdocx table tA(1,3) = ("Tratamiento")
putdocx table tA(1,4) = ("Diferencia")
putdocx table tA(1,5) = ("EE")
putdocx table tA(1,6) = ("t")

putdocx paragraph, style(Heading2)
putdocx text ("Cuadro B. Afiliación al Seguro Popular (%)")
use "cuadroB_afiliacion.dta", clear
format ctrl05 trat05 ctrl06 trat06 %6.1f
putdocx table tB = data(grupo ctrl05 trat05 ctrl06 trat06), varnames
putdocx table tB(1,1) = ("Grupo")
putdocx table tB(1,2) = ("Control 2005")
putdocx table tB(1,3) = ("Tratamiento 2005")
putdocx table tB(1,4) = ("Control 2006")
putdocx table tB(1,5) = ("Tratamiento 2006")
putdocx paragraph
putdocx image "graficas/g1_afiliacion.png", width(6)

putdocx paragraph, style(Heading2)
putdocx text ("Cuadro 1. Efecto en gasto catastrófico (2006)")
use "resultados_king_cuadro1.dta", clear
format ctrl itt se articulo_itt cace articulo_cace ols ols_se %6.2f
format n %9.0fc
putdocx table t1 = data(grupo ctrl itt se articulo_itt cace articulo_cace ols ols_se n), varnames
putdocx table t1(1,1)  = ("Grupo")
putdocx table t1(1,2)  = ("Control (%)")
putdocx table t1(1,3)  = ("ITT")
putdocx table t1(1,4)  = ("EE")
putdocx table t1(1,5)  = ("ITT artículo")
putdocx table t1(1,6)  = ("CACE")
putdocx table t1(1,7)  = ("CACE artículo")
putdocx table t1(1,8)  = ("MCO")
putdocx table t1(1,9)  = ("EE MCO")
putdocx table t1(1,10) = ("N")
putdocx paragraph
putdocx image "graficas/g2_itt_grupos.png", width(6)
putdocx paragraph
putdocx image "graficas/g3_che_grupos.png", width(6)
putdocx paragraph
putdocx image "graficas/g4_pares.png", width(6)
putdocx paragraph
putdocx image "graficas/g5_antes_despues.png", width(6)

putdocx paragraph, style(Heading2)
putdocx text ("Cuadro 2. Efecto en gasto de bolsillo (pesos al año)")
use "resultados_king_cuadro2.dta", clear
format ctrl_t itt_t se_t ctrl_p itt_p se_p %8.1f
putdocx table t2 = data(rubro ctrl_t itt_t se_t ctrl_p itt_p se_p), varnames
putdocx table t2(1,1) = ("Rubro")
putdocx table t2(1,2) = ("Control (todos)")
putdocx table t2(1,3) = ("ITT (todos)")
putdocx table t2(1,4) = ("EE")
putdocx table t2(1,5) = ("Control (activos bajos)")
putdocx table t2(1,6) = ("ITT (activos bajos)")
putdocx table t2(1,7) = ("EE")
putdocx paragraph
putdocx image "graficas/g6_gasto_rubros.png", width(6)
putdocx save "cuadros_king_2009.docx", replace

display as result _n "Listo. Archivos generados en: `c(pwd)'"
display as text "  cuadroA_balance.csv, cuadroB_afiliacion.csv,"
display as text "  resultados_king_cuadro1.csv, resultados_king_cuadro2.csv,"
display as text "  graficas/g1 ... g6 (.png), cuadros_king_2009.docx, replica_king_2009.log"

capture log close
