*======================================================================
* 00_extraer_trabajos.do  (Stata 17 o posterior)
* Extrae la tabla "trabajos" de los archivos .zip de microdatos de la
* ENIGH 2016-2024 (INEGI) y la guarda como datos/trabajos_AAAA.csv,
* con folios de vivienda de 10 dígitos y número de renglón de 2 dígitos.
*
* Sólo hace falta si quieres reconstruir trabajos_AAAA.csv: el
* repositorio ya los incluye. Los .zip se descargan de
* https://www.inegi.org.mx/programas/enigh/nc/2024/#microdatos
* (y /2022/, /2020/, /2018/, /2016/) y se guardan en datos/.
*
* Corre este do-file desde la carpeta raíz del repositorio.
*======================================================================
version 17
clear all
set more off
cd "datos"

local z2016 "conjunto_de_datos_enigh2016_nueva_serie_csv.zip"
local z2018 "conjunto_de_datos_enigh_2018_ns_csv.zip"
local z2020 "conjunto_de_datos_enigh_ns_2020_csv.zip"
local z2022 "conjunto_de_datos_enigh_ns_2022_csv.zip"
local z2024 "conjunto_de_datos_enigh2024_ns_csv.zip"

local c2016 "conjunto_de_datos_trabajos_enigh_2016_ns/conjunto_de_datos/conjunto_de_datos_trabajos_enigh_2016_ns.csv"
local c2018 "conjunto_de_datos_trabajos_enigh_2018_ns/conjunto_de_datos/conjunto_de_datos_trabajos_enigh_2018_ns.csv"
local c2020 "conjunto_de_datos_trabajos_enigh_2020_ns/conjunto_de_datos/conjunto_de_datos_trabajos_enigh_2020_ns.csv"
local c2022 "conjunto_de_datos_trabajos_enigh2022_ns/conjunto_de_datos/conjunto_de_datos_trabajos_enigh2022_ns.csv"
local c2024 "conjunto_de_datos_trabajos_enigh2024_ns/conjunto_de_datos/conjunto_de_datos_trabajos_enigh2024_ns.csv"

foreach y in 2016 2018 2020 2022 2024 {
    di as txt _n "== Trabajos `y' =="
    * Se descomprime en la carpeta temporal de Stata: las rutas dentro de
    * OneDrive pueden rebasar el límite de longitud de Windows
    local base "`c(pwd)'"
    local tmp  "`c(tmpdir)'/enigh_trab_`y'"
    capture mkdir "`tmp'"
    cd "`tmp'"
    unzipfile "`base'/`z`y''", replace
    import delimited using "`c`y''", clear varnames(1) stringcols(_all) encoding("utf-8")
    cd "`base'"
    shell rmdir /s /q "`tmp'"

    * Algunos archivos traen BOM en el primer nombre de variable
    qui ds
    local v1 : word 1 of `r(varlist)'
    if "`v1'" != "folioviv" rename `v1' folioviv

    keep folioviv foliohog numren id_trabajo subor indep personal
    foreach v of varlist _all {
        replace `v' = strtrim(`v')
    }
    * 2016 y 2018 vienen sin ceros a la izquierda
    replace folioviv = substr("0000000000" + folioviv, -10, .)
    replace numren   = substr("00" + numren, -2, .)

    export delimited using "trabajos_`y'.csv", replace
}
di as res _n "Listo: datos/trabajos_2016.csv ... trabajos_2024.csv"
