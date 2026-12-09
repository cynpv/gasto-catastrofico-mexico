*==============================================================================
* exclusion_y_grafica1_v3.do  (Stata 17 o posterior)
* Atiende dos comentarios del profesor sobre la réplica de Cerecero (v3):
*   1. Prueba conjunta de las variables de exclusión del heckprobit
*      (fuerza de la identificación), modelo de gasto catastrófico 2016-2022.
*   2. Gráfica 1 con el eje "Porcentaje del total de hogares".
* Corre desde la carpeta Replica_Cerecero_2026 (usa base_cerecero_hogares_v3.dta).
*==============================================================================
version 17
clear all
set more off
set linesize 120
capture log close
log using "exclusion_y_grafica1_v3.log", replace text
global GRAF "graficas"
global C1 "24 54 104"
global C2 "196 90 52"
global C3 "94 140 97"
global C4 "150 150 150"

* Requiere base_cerecero_hogares_v3.dta, que genera replica_cerecero_2026_v3.do
use "base_cerecero_hogares_v3.dta", clear

*--- 2. Gráfica 1 -------------------------------------------------------------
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
graph export "$GRAF/v4_g1_cobertura.png", replace width(1600)
restore

*--- 1. Prueba conjunta de exclusión ------------------------------------------
keep if seguro <= 4      // como en el análisis principal: sin hogares con seguro privado
global XO "mujer_j edad_jefe i.educ i.empleo i.ecivil p05 p65 i.clase_hog i.ses_q rural"
global XS "mujer_j edad_jefe i.educ i.ecivil p05 p65 depr w1054 AE progsoc i.ses_q"

heckprobit CHE i.seguro##i.anio $XO i.estado if inrange(anio, 2016, 2022) [pw=factor], ///
    select(HEpos = i.seguro##i.anio $XS irs psd dens i.estado) vce(cluster upm_id) nolog

di as res _n "Siete variables de exclusión (sólo en la selección):"
test [HEpos]depr [HEpos]w1054 [HEpos]AE [HEpos]progsoc [HEpos]irs [HEpos]psd [HEpos]dens
di as res "  F aproximada = chi2/7 = " %8.2f r(chi2)/7

di as res _n "Sin las dos más discutibles (adultos equivalentes y programas sociales):"
test [HEpos]depr [HEpos]w1054 [HEpos]irs [HEpos]psd [HEpos]dens
di as res "  F aproximada = chi2/5 = " %8.2f r(chi2)/5

di as res _n "Sólo las tres municipales (oferta y rezago):"
test [HEpos]irs [HEpos]psd [HEpos]dens
di as res "  F aproximada = chi2/3 = " %8.2f r(chi2)/3

log close
