*==============================================================================
* ROBUSTEZ DE LA EXTENSIÓN CAUSAL (v3: ENIGH 2008-2024) - Cerecero-García et al. (2026)
* Cynthia Pimentel Vázquez - MAPP, CIDE
*   Modelo lineal de probabilidad (MLP) del estudio de eventos, 2008-2024 (base 2018):
*   (a) wild cluster bootstrap restringido (pesos de Webb, 9 999 repeticiones)
*       por haber solo 32 entidades;
*   (b) control IMSS-Bienestar x 2024 (adhesión estatal a la federalización);
*   (c) placebo con hogares con sólo seguridad social;
*   (d) quitar una entidad a la vez;
*   (e) controles municipales (rezago, % sin derechohabiencia, densidad de recursos)
*       y rezago social de 2015 x año (tendencias diferenciadas por pobreza).
*   Requiere: base_cerecero_hogares_v3.dta (de replica_cerecero_2026_v3.do)
*             y boottest (ssc install boottest).
*==============================================================================
clear all
set more off
capture which boottest
if _rc ssc install boottest, replace
* cd a la carpeta replica_cerecero_2026 del repositorio antes de correr
capture log close
log using "robustez_cerecero_2026_v3.log", replace text

import delimited using "datos/exposiciones_estado.csv", clear
keep estado sp2018 covid_exc imssb
tempfile EXPO
save `EXPO'
use "base_cerecero_hogares_v3.dta", clear
merge m:1 estado using `EXPO', keep(match) nogenerate
keep if seguro <= 4
quietly summarize sp2018
gen double spz = (sp2018 - r(mean))/r(sd)
quietly summarize covid_exc
gen double covz = (covid_exc - r(mean))/r(sd)
foreach t in 2008 2010 2012 2014 2016 2020 2022 2024 {
    gen double sp_`t'  = spz *(anio == `t')
    gen double cov_`t' = covz*(anio == `t')
}
gen double imssb_2024 = imssb*(anio == 2024)
gen double CHEpp = 100*CHE      // puntos porcentuales
global EV ""
foreach p in sp cov {
    foreach t in 2008 2010 2012 2014 2016 2020 2022 2024 {
        global EV "$EV `p'_`t'"
        if "`p'" == "sp" gen double irsT_`t' = irs2015*(anio == `t')   // rezago 2015 x año
    }
}
global PRE_SP  "sp_2008 sp_2010 sp_2012 sp_2014 sp_2016"
global PRE_COV "cov_2008 cov_2010 cov_2012 cov_2014 cov_2016"
global X  "mujer_j edad_jefe i.educ i.empleo i.ecivil p05 p65 i.clase_hog i.ses_q rural"

* (a) Modelo base con wild cluster bootstrap
regress CHEpp $EV i.anio $X i.estado [pw=factor], vce(cluster estado)
foreach v of global EV {
    boottest `v', weighttype(webb) reps(9999) seed(1) nograph
}
test $PRE_SP     // tendencias previas conjuntas, exposición al SP
test $PRE_COV    // tendencias previas conjuntas, exposición a COVID
* (e1) Controles municipales
regress CHEpp $EV irs psd dens i.anio $X i.estado [pw=factor], vce(cluster estado)
boottest sp_2020, weighttype(webb) reps(9999) seed(1) nograph
boottest cov_2020, weighttype(webb) reps(9999) seed(1) nograph
test $PRE_SP
test $PRE_COV
* (e2) Controles municipales + rezago social 2015 x año
regress CHEpp $EV irs psd dens irsT_* i.anio $X i.estado [pw=factor], vce(cluster estado)
boottest sp_2020, weighttype(webb) reps(9999) seed(1) nograph
boottest cov_2020, weighttype(webb) reps(9999) seed(1) nograph
test $PRE_SP
test $PRE_COV
* (b) Control IMSS-Bienestar x 2024
regress CHEpp $EV imssb_2024 i.anio $X i.estado [pw=factor], vce(cluster estado)
boottest sp_2024, weighttype(webb) reps(9999) seed(1) nograph
boottest cov_2024, weighttype(webb) reps(9999) seed(1) nograph
* (c) Placebo: hogares con sólo seguridad social
regress CHEpp $EV i.anio $X i.estado if seguro == 3 [pw=factor], vce(cluster estado)
foreach v of global EV {
    boottest `v', weighttype(webb) reps(9999) seed(1) nograph
}
* (d) Quitar una entidad a la vez
tempname L
postfile `L' int sin str10 termino double(b se) using "robustez_loo_v3.dta", replace
forvalues s = 1/32 {
    quietly regress CHEpp $EV i.anio $X i.estado if estado != `s' [pw=factor], vce(cluster estado)
    foreach v of global EV {
        post `L' (`s') ("`v'") (_b[`v']) (_se[`v'])
    }
}
postclose `L'
use "robustez_loo_v3.dta", clear
gen t = b/se
table termino, statistic(min b) statistic(max b) statistic(min t) statistic(max t) nformat(%6.3f)
log close
