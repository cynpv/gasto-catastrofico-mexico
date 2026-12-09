*======================================================================
* 00_descomprimir_datos.do  (Stata 17 o posterior)
* Descomprime las bases en la carpeta datos/ del repositorio.
* Córrelo una vez, desde la carpeta raíz del repositorio:
*   cd "C:/ruta/a/gasto-catastrofico-mexico"
*   do "datos_comprimidos/00_descomprimir_datos.do"
*======================================================================
capture mkdir "datos"
cd "datos"
foreach z in datos_1_concentradohogar_trabajos datos_2_poblacion datos_3_extra_contexto {
    unzipfile "../datos_comprimidos/`z'.zip", replace
}
cd ".."
di as res "Listo: bases descomprimidas en datos/"
