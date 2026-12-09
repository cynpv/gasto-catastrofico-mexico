*======================================================================
* graficas_informe.do  (Stata 17 o posterior)
* Gráficas 1 y 2 del informe. Usa la base que deja
* gasto_catastrofico_stata.do en gasto_catastrofico_2016_2024/resultados/.
* Corre este do-file desde la carpeta raíz del repositorio.
*======================================================================
version 17
clear all
set more off
local res "gasto_catastrofico_2016_2024/resultados"
local azul    "24 54 104"
local celeste "126 166 216"
local terra   "196 90 52"
local gris    "150 150 150"
local nota1 "La línea punteada marca el reemplazo del Seguro Popular por el INSABI (1 de enero de 2020)."
local nota2 "Fuente: ENIGH 2016-2024, con factores de expansión."

use "`res'/base_gc_stata_2016_2024.dta", clear

* Gráfica 1. Incidencia nacional
preserve
collapse (mean) gc [pw=factor], by(anio)
replace gc = 100 * gc
gen etiqueta = string(gc, "%3.1f")
twoway (connected gc anio, lcolor("`azul'") mcolor("`azul'") lwidth(medthick) ///
        msize(large) mlabel(etiqueta) mlabposition(12) mlabcolor(black) mlabsize(medium)), ///
    xline(2019, lpattern(dash) lcolor(gs10)) ///
    xlabel(2016(2)2024) ylabel(0(1)5, angle(0) glcolor(gs15)) ///
    xtitle("") ytitle("Hogares (%)") ///
    title("Gráfica 1. Incidencia de gasto catastrófico, 2016-2024", color("`azul'")) ///
    note("`nota1'" "`nota2'") legend(off) ///
    graphregion(color(white)) plotregion(color(white))
graph export "`res'/grafica1_incidencia.png", replace width(1600)
restore

* Gráfica 2. Por afiliación del jefe
collapse (mean) gc [pw=factor], by(anio afil_jefe)
replace gc = 100 * gc
twoway (connected gc anio if afil_jefe == 1, lcolor("`azul'")    mcolor("`azul'")    lwidth(medthick) msize(large)) ///
       (connected gc anio if afil_jefe == 2, lcolor("`celeste'") mcolor("`celeste'") lwidth(medthick) msize(large)) ///
       (connected gc anio if afil_jefe == 4, lcolor("`terra'")   mcolor("`terra'")   lwidth(medthick) msize(large)) ///
       (connected gc anio if afil_jefe == 6, lcolor("`gris'")    mcolor("`gris'")    lwidth(medthick) msize(large)), ///
    xline(2019, lpattern(dash) lcolor(gs10)) ///
    xlabel(2016(2)2024) ylabel(0(1)6, angle(0) glcolor(gs15)) ///
    xtitle("") ytitle("Hogares con gasto catastrófico (%)") ///
    title("Gráfica 2. Gasto catastrófico según afiliación del jefe", color("`azul'")) ///
    legend(order(1 "IMSS" 2 "ISSSTE" 3 "Pública sin seg. social" 4 "Sin afiliación") rows(1) position(6)) ///
    note("`nota1'" "`nota2'") ///
    graphregion(color(white)) plotregion(color(white))
graph export "`res'/grafica2_afiliacion.png", replace width(1600)

di as res _n "Listo: gráficas en `res'/"
