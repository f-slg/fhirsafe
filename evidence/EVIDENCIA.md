# fhirsafe: evidencia técnica

[Volver al README](../README.es.md) · [English](EVIDENCE.md)

Este documento está en `evidence/` y no en `docs/` porque pkgdown usa `docs/` para
generar la página web, y `.gitignore` excluye esa carpeta.

Revisión descrita: `b85bc2525c72bc9c5100ae36e910baf34332b519` (0.1.0.9000), con el mismo código que `3b96ffb`, publicado en `main`
el 31 de diciembre de 2026. La auditoría se hizo sobre la anterior,
`4be6c083b078629d7af7fabc54b183741c96a78d`.

## Con qué se comparó

- El tamaño de los grupos, el riesgo y la l-diversidad coinciden con
  [sdcMicro](https://CRAN.R-project.org/package=sdcMicro) en 30 tablas al azar. Para métodos
  avanzados, usa sdcMicro. La prueba `tests/testthat/test-risk.R` conserva una tabla fija
  comparada con sdcMicro 5.8.2.
- Los dígitos verificadores de siete países coinciden con
  [python-stdnum](https://pypi.org/project/python-stdnum/).
- Para más documentos de América Latina, mira [latam-pii](https://github.com/roimerbautista/latam-pii).

Estas comparaciones son anteriores a este documento. No se repitieron al escribirlo.

## Auditoría del 31 de diciembre de 2026

Se hizo en local, con datos ficticios, sobre `4be6c08`. Encontró cinco fallos graves y varios
medios y bajos. Los graves y parte de los medios están corregidos en `b85bc25`:

| Fallo en `4be6c08` | En `b85bc25` |
|---|---|
| Fechas en otro formato (`14/03/2026`) salían completas | Se quitan |
| Números tras siglas (`HC 452136`) no se ocultaban | Se ocultan |
| `text = "remove"` dejaba pasar objetos y números en campos de texto | Se quitan |
| Nombres en `gender`, `status`, `lotNumber`, `unit`, `state` o `version` | Se quitan en gran parte; quedan casos en `unit`, `state`, versiones y lotes |
| `safe_suppress()` devolvía todas las columnas | Devuelve `keys` y `keep` |
| Cédulas con decimales, exponente o signo no se marcaban | Se marcan con `review` |
| `yr`, `yrs` y `anios` no contaban como años | Cuentan |
| `cell count 250000` se ocultaba como teléfono | No se oculta |

### Correcciones del 1 de enero de 2027 (`0f70acf`)

Cada fallo que el README declaraba abierto tiene ahora una prueba en `tests/testthat`. Además, en
13 ejemplos oficiales de HL7 R4 y el archivo sintético se escribieron, en cada campo conservado,
nombres, números de documento, edades y una fecha de 1930. Ningún nombre ni documento de 8 cifras
o más salió sin `removed` o `review`. Los números 95 y 97,5 pasan en dosis, frecuencias y
mediciones con su unidad, donde no son edades. La prueba la hizo el mismo equipo que escribió el
código: no es una revisión independiente.

Lo que sigue abierto está en [Fallos conocidos](../README.es.md#fallos-conocidos). La tabla de
arriba se comprobó con las dos revisiones.

Lo que resistió en la auditoría de `4be6c08`. Estas pruebas no se repitieron con `b85bc25`:

| Prueba | Alcance |
|---|---|
| Ningún elemento desconocido, extensión, ni nombre o identificador de primer nivel salió | 12 tipos de recurso |
| `safe_suppress()` cumplió el mínimo por grupo **en las columnas elegidas** | 1.800 tablas al azar |
| `safe_places()` no dejó lugares pequeños expuestos | 4.400 casos |
| Los seudónimos no se repitieron | 300.000 |
| Los mensajes de error probados no mostraron datos | Los mensajes probados |
| Las pruebas del paquete pasaron | Con jsonlite 2.1.0 |

Tiempo observado en la auditoría: unos 2,4 segundos por cada 1.000 recursos pequeños, en un solo
equipo. Al repetirlo con otros procesos en marcha, entre 4 y 6 segundos de procesador, sin diferencia
clara entre las dos revisiones.

## Comprobaciones hechas al escribir el README

Equipo: Ubuntu Linux con R 4.5.2.

- Se reprodujeron con `b85bc25` los fallos que el README declara abiertos.
- Se encontraron casos que la auditoría no recogía: unidades en minúsculas o mayúsculas
  (`JUANA PEREZ`), lotes y versiones con una cifra (`Juana1`) y documentos de 8 cifras o menos en
  campos numéricos.
- Se ejecutaron los ejemplos del README; las salidas publicadas son las obtenidas.
- Se provocaron los errores de la tabla de errores frecuentes.

## Sin comprobar

- El comportamiento con archivos reales grandes. No debe probarse mientras sigan los fallos abiertos.
- Los ejemplos del README en Windows y macOS.
- La vigencia de la norma citada en la lista para Ecuador.
