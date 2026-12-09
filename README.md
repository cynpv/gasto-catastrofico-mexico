# Gasto catastrófico en salud en México: datos y código

Cynthia Pimentel Vázquez · Temas selectos de microeconometría (Dr. Alfonso Miranda)
Maestría en Administración y Políticas Públicas, CIDE Región Centro · Diciembre de 2026

Este repositorio reúne las bases de datos y el código, todo en Stata, de tres trabajos de la materia:

| Carpeta | Trabajo | Do-file principal |
| --- | --- | --- |
| `gasto_catastrofico_2016_2024/` | Determinantes del gasto catastrófico, ENIGH 2016–2024 (probit con diseño muestral y heckprobit) | `gasto_catastrofico_stata.do` |
| `replica_cerecero_2026/` | Réplica y extensión de Cerecero-García et al. (2026), ENIGH 2008–2024 | `replica_cerecero_2026_v3.do` |
| `replica_king_2009/` | Réplica de King et al. (2009) y probit con variable instrumental | `replica_king_2009.do`, `modelo_ivprobit_king.do` |

## Datos

**Primero descomprime las bases.** Por su tamaño, las tablas de `datos/` están comprimidas en `datos_comprimidos/` (tres archivos .zip). Desde la carpeta raíz del repositorio corre una vez:
```stata
do "datos_comprimidos/00_descomprimir_datos.do"
```
o descomprime los tres .zip a mano dentro de una carpeta `datos/`.


**`datos/`** (compartida por los dos primeros trabajos)

- `concentradohogar_AAAA.csv`, `poblacion_AAAA.csv`, `extra_AAAA.csv`: tablas de la ENIGH (INEGI) armonizadas para 2008–2024, con las variables que usan los do-files.
- `trabajos_AAAA.csv` (2016–2024): trabajo principal de cada integrante, extraído de los microdatos de la ENIGH; los folios se completaron a 10 dígitos.
- `contexto_municipal.csv`: índice de rezago social (CONEVAL) y recursos de salud (DGIS) por municipio y año.
- `exposiciones_estado.csv`: afiliación estatal al Seguro Popular en 2018, exceso de mortalidad por COVID-19 y adhesión a IMSS-Bienestar.

**`replica_king_2009/dataverse_files/`**: datos públicos de réplica de King et al. (2009), Harvard Dataverse. `ALL.zip` contiene `ALL.dta`; **hay que descomprimirlo** en la misma carpeta antes de correr los do-files.

Fuentes: INEGI, *Encuesta Nacional de Ingresos y Gastos de los Hogares* (microdatos de libre uso); CONEVAL; Secretaría de Salud (DGIS); King, G. et al. (2009), *Replication data for: Public policy for the poor?*, Harvard Dataverse.

## Cómo correr el código (Stata 17 o posterior)

1. **Gasto catastrófico 2016–2024.** En Stata, cambia el directorio a la raíz del repositorio y corre:
   ```stata
   cd "C:/ruta/a/repositorio_gasto_catastrofico"
   do "gasto_catastrofico_2016_2024/gasto_catastrofico_stata.do"
   do "gasto_catastrofico_2016_2024/graficas_informe.do"
   ```
   El primero tarda unos 20 minutos; los resultados y las gráficas se guardan en `gasto_catastrofico_2016_2024/resultados/`. El informe final está en `gasto_catastrofico_2016_2024/Informe_final_gasto_catastrofico_Cynthia_Pimentel.docx`.

   Opcional: `00_extraer_trabajos.do` reconstruye `datos/trabajos_AAAA.csv` a partir de los .zip de microdatos del INEGI (no incluidos por su tamaño).

2. **Réplica de Cerecero.** Cambia el directorio a `replica_cerecero_2026/` y corre `replica_cerecero_2026_v3.do` y después `robustez_cerecero_2026_v3.do`. Las bases se leen de `../datos`.

3. **Réplica de King.** Descomprime `dataverse_files/ALL.zip`, cambia el directorio a `replica_king_2009/` y corre `replica_king_2009.do` y después `modelo_ivprobit_king.do`.

Cada carpeta incluye en `resultados/` los cuadros que produjo la última corrida, para comparar.
