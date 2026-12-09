*==============================================================================
* MODELO ADICIONAL A LA RÉPLICA DE King et al. (2009)
* Probit con variable instrumental (ivprobit) para el gasto catastrófico
*
* Cynthia Pimentel Vázquez - CIDE Región Centro
* Datos: Harvard Dataverse, doi:10.7910/DVN/P6NC0M
*
* Pasos 1 y 2: los mismos de replica_king_2009.do (datos y gasto catastrófico).
* Paso 10: el modelo nuevo, con cuadro, gráfica e interpretación.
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
capture log using "modelo_ivprobit_king.log", replace text
if _rc capture log using "modelo_ivprobit_king_b.log", replace text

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
* PASO 10. MODELO ADICIONAL: PROBIT CON VARIABLE INSTRUMENTAL (ivprobit)
*
*   Pregunta: ¿cuánto reduce ESTAR AFILIADO al Seguro Popular la probabilidad
*   de tener gasto catastrófico?
*
*   Problema: la afiliación es una decisión del hogar (endógena). Los hogares
*   que se afilian pueden ser distintos (más enfermos, más pobres).
*   Solución: usar la asignación aleatoria (treatment) como INSTRUMENTO.
*     - Relevante: la invitación aumentó mucho la afiliación (Paso 4).
*     - Exógena: se asignó por sorteo dentro de cada par.
*     - Exclusión: la invitación solo afecta el gasto a través de la afiliación.
*
*   Por qué probit: el resultado es binario (1 = gasto catastrófico). El CACE
*   del Paso 5 es lineal; aquí se reestima con un modelo no lineal.
*
*   Modelos (todos con efectos fijos de par y errores agrupados por conglomerado):
*     (1) Probit ingenuo: afiliación como si fuera exógena (sesgado).
*     (2) Probit de forma reducida: efecto de la INVITACIÓN (ITT).
*     (3) MC2E lineal: efecto de la afiliación (equivale al CACE).
*     (4) ivprobit (máxima verosimilitud): modelo principal.
*     (5) Probit bivariado recursivo (biprobit): robustez, porque la
*         afiliación también es binaria.
*   Controles de línea base (2005): gasto catastrófico, activos bajos,
*   tamaño del hogar, edad y escolaridad del jefe.
*==============================================================================
titulo PASO 10. Modelo adicional - Probit con variable instrumental

gen byte afiliado = in_sp_T2
label var afiliado "Afiliado al Seguro Popular (2006)"
label var treatment "Asignado al tratamiento (instrumento)"
global X "che pobre hhsize hhage hheduc"

* Muestra común para todos los modelos
gen byte muestra = !missing(che_T2, afiliado, treatment, che, pobre, hhsize, hhage, hheduc)
quietly count if muestra
local N = r(N)
quietly summarize che_T2 if muestra & treatment == 0
local base = r(mean)*100
display as text _n "Hogares en la muestra común: " as result %9.0fc `N'
display as text "Gasto catastrófico en el grupo control (2006): " as result %4.1f `base' "%"

tempname P
postfile `P' str40 modelo efecto ee lo hi using "resultados_ivprobit.dta", replace

* --- (1) Probit ingenuo ---------------------------------------------------
display as text _n "{bf:(1) Probit ingenuo: afiliación tratada como exógena}"
probit che_T2 afiliado $X i.clust_match if muestra, vce(cluster cluster) nolog
quietly margins, at(afiliado=(0 1)) predict(pr) post
lincom _b[2._at] - _b[1._at]
local e1 = -r(estimate)*100
local s1 = r(se)*100
post `P' ("(1) Probit ingenuo") (`e1') (`s1') (`e1'-1.96*`s1') (`e1'+1.96*`s1')

* --- (2) Probit de forma reducida (ITT) -----------------------------------
display as text _n "{bf:(2) Probit de forma reducida: efecto de la invitación}"
probit che_T2 treatment $X i.clust_match if muestra, vce(cluster cluster) nolog
quietly margins, at(treatment=(0 1)) predict(pr) post
lincom _b[2._at] - _b[1._at]
local e2 = -r(estimate)*100
local s2 = r(se)*100
post `P' ("(2) Probit forma reducida (ITT)") (`e2') (`s2') (`e2'-1.96*`s2') (`e2'+1.96*`s2')

* --- Primera etapa: fuerza del instrumento --------------------------------
display as text _n "{bf:Primera etapa: afiliación sobre la asignación aleatoria}"
regress afiliado treatment $X i.clust_match if muestra, vce(cluster cluster)
local fs_b = _b[treatment]*100
quietly test treatment
local F = r(F)
display as result _n "Estadístico F del instrumento: " %8.1f `F'

* --- (3) MC2E lineal ------------------------------------------------------
display as text _n "{bf:(3) MC2E lineal (equivale al CACE)}"
ivregress 2sls che_T2 (afiliado = treatment) $X i.clust_match if muestra, vce(cluster cluster)
local e3 = -_b[afiliado]*100
local s3 = _se[afiliado]*100
post `P' ("(3) MC2E lineal") (`e3') (`s3') (`e3'-1.96*`s3') (`e3'+1.96*`s3')

* --- (4) ivprobit: modelo principal --------------------------------------
display as text _n "{bf:(4) ivprobit por máxima verosimilitud (modelo principal)}"
ivprobit che_T2 (afiliado = treatment) $X i.clust_match if muestra, vce(cluster cluster) nolog
local chi_ex = e(chi2_exog)
local p_ex   = e(p_exog)
local coef4  = _b[che_T2:afiliado]
* Efecto marginal promedio con la función estructural: Phi(x*b) con afiliado = 0 y 1
* (los coeficientes del ivprobit son los de la ecuación estructural)
quietly margins, at(afiliado=(0 1)) expression(normal(predict(xb))) post
lincom _b[2._at] - _b[1._at]
local e4 = -r(estimate)*100
local s4 = r(se)*100
post `P' ("(4) ivprobit (principal)") (`e4') (`s4') (`e4'-1.96*`s4') (`e4'+1.96*`s4')

* --- (5) Probit bivariado recursivo (robustez) ----------------------------
display as text _n "{bf:(5) Probit bivariado recursivo (robustez)}"
local ok5 = 0
capture noisily biprobit (che_T2 = afiliado $X i.clust_match) ///
    (afiliado = treatment $X i.clust_match) if muestra, vce(cluster cluster) nolog difficult iterate(200)
if !_rc & e(converged) == 1 {
    local rho5 = e(rho)
    capture noisily margins, at(afiliado=(0 1)) predict(pmarg1) post
    if !_rc {
        lincom _b[2._at] - _b[1._at]
        local e5 = -r(estimate)*100
        local s5 = r(se)*100
        post `P' ("(5) Probit bivariado (robustez)") (`e5') (`s5') (`e5'-1.96*`s5') (`e5'+1.96*`s5')
        local ok5 = 1
    }
}
if !`ok5' display as error "  El probit bivariado no convergió; se omite del cuadro."
postclose `P'

* --- Cuadro 3 -------------------------------------------------------------
preserve
use "resultados_ivprobit.dta", clear
format efecto ee lo hi %6.2f
display as text _n "Cuadro 3. Reducción en la probabilidad de gasto catastrófico (puntos porcentuales)"
display as text "  Positivo = menos gasto catastrófico. Efectos marginales promedio."
list modelo efecto ee lo hi, noobs sep(0) abbreviate(20)
export delimited using "resultados_ivprobit.csv", replace

* Gráfica 7
gen pos = _N + 1 - _n
forvalues r = 1/`=_N' {
    local lab`r' = modelo[`r']
}
local yl ""
forvalues r = 1/`=_N' {
    local p = _N + 1 - `r'
    local yl `"`yl' `p' "`lab`r''""'
}
twoway (rcap lo hi pos, horizontal lcolor($CTRAT)) ///
       (scatter pos efecto, msymbol(O) mcolor($CTRAT) msize(medlarge)), ///
    xline(0, lpattern(dash) lcolor(gs8)) ///
    ylabel(`yl', angle(0) noticks labsize(small)) yscale(range(0.5 `=_N+0.5')) ytitle("") ///
    xtitle("Reducción en gasto catastrófico (puntos porcentuales)") xlabel(0(2)8, format(%2.0f)) ///
    legend(off) ///
    title("Gráfica 7. Efecto de estar afiliado al Seguro Popular", size(medium)) ///
    note("Efectos marginales promedio con IC 95%." "Errores agrupados por conglomerado." "A la derecha de 0 = menos gasto catastrófico.", size(small)) ///
    graphregion(color(white)) name(g7, replace)
graph export "graficas/g7_ivprobit.png", replace width(1600)
restore

* --- Interpretación -------------------------------------------------------
display as result _n "INTERPRETACIÓN:"
display as text "  Primera etapa: la invitación aumentó la afiliación en " %4.1f `fs_b' " puntos."
display as text "  El estadístico F del instrumento es " %6.1f `F' "; muy por encima de 10, así que"
display as text "  el instrumento es fuerte y no hay problema de instrumento débil."
display as text ""
display as text "  (1) El probit ingenuo da una reducción de " %5.2f `e1' " puntos. No es causal:"
display as text "      compara hogares que decidieron afiliarse con los que no."
display as text "  (2) La invitación (ITT) redujo el gasto catastrófico en " %5.2f `e2' " puntos."
display as text "  (3) Con MC2E lineal, estar afiliado lo reduce en " %5.2f `e3' " puntos (EE " %4.2f `s3' ")."
display as text "  (4) Con ivprobit, el efecto de estar afiliado es " %5.2f `e4' " puntos (EE " %4.2f `s4' "),"
display as text "      sobre una base de " %4.1f `base' "% en el grupo control."
if `ok5' display as text "  (5) El probit bivariado da " %5.2f `e5' " puntos (EE " %4.2f `s5' "), rho = " %5.2f `rho5' "."
display as text ""
display as text "  Prueba de exogeneidad (Wald) del ivprobit: chi2 = " %5.2f `chi_ex' ", p = " %5.3f `p_ex' "."
if `p_ex' < 0.05 {
    display as text "  Se rechaza que la afiliación sea exógena: el probit ingenuo está sesgado"
    display as text "  y se necesita el instrumento."
}
else {
    display as text "  No se rechaza que la afiliación sea exógena al 5%; aun así, el ivprobit"
    display as text "  es el estimador seguro porque la afiliación es una decisión del hogar."
}
display as text "  Si los modelos (3), (4) y (5) dan efectos parecidos, el resultado de la"
display as text "  réplica no depende de usar un modelo lineal para un resultado binario."

* --- Word -----------------------------------------------------------------
putdocx clear
putdocx begin, font("Arial", 10)
putdocx paragraph, style(Heading2)
putdocx text ("Cuadro 3. Efecto de la afiliación al Seguro Popular en gasto catastrófico")
putdocx paragraph
local sN  = strtrim(string(`N', "%9.0fc"))
local sF  = strtrim(string(`F', "%6.1f"))
local sCh = strtrim(string(`chi_ex', "%5.2f"))
local sP  = strtrim(string(`p_ex', "%5.3f"))
putdocx text ("Reducción en puntos porcentuales (efectos marginales promedio). Instrumento: asignación aleatoria. Efectos fijos de par y errores agrupados por conglomerado. N = `sN' hogares. F de primera etapa = `sF'. Prueba de exogeneidad (Wald): chi2 = `sCh', p = `sP'.")
use "resultados_ivprobit.dta", clear
format efecto ee lo hi %6.2f
putdocx table t3 = data(modelo efecto ee lo hi), varnames
putdocx table t3(1,1) = ("Modelo")
putdocx table t3(1,2) = ("Reducción")
putdocx table t3(1,3) = ("EE")
putdocx table t3(1,4) = ("IC 95% inf.")
putdocx table t3(1,5) = ("IC 95% sup.")
putdocx paragraph
putdocx image "graficas/g7_ivprobit.png", width(6)
putdocx save "cuadro_ivprobit_king.docx", replace

display as result _n "Listo: resultados_ivprobit.csv, graficas/g7_ivprobit.png, cuadro_ivprobit_king.docx"
capture log close
