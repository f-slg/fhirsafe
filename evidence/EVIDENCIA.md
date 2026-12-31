# fhirsafe: evidencia técnica

[Volver al README](../README.es.md) · [English](EVIDENCE.md)

Este documento está en `evidence/` y no en `docs/` porque pkgdown usa `docs/` para
generar la página web, y `.gitignore` excluye esa carpeta.

Revisión descrita: `4be6c083b078629d7af7fabc54b183741c96a78d` (0.1.0.9000).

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

Se hizo en local, con datos ficticios. Encontró cinco fallos graves y varios medios y bajos,
descritos en [Fallos conocidos](../README.es.md#fallos-conocidos). Ninguno está corregido en
esta revisión.

Lo que resistió:

| Prueba | Alcance |
|---|---|
| Ningún elemento desconocido, extensión, ni nombre o identificador de primer nivel salió | 12 tipos de recurso |
| `safe_suppress()` cumplió el mínimo por grupo **en las columnas elegidas** | 1.800 tablas al azar |
| `safe_places()` no dejó lugares pequeños expuestos | 4.400 casos |
| Los seudónimos no se repitieron | 300.000 |
| Los mensajes de error probados no mostraron datos | Los mensajes probados |
| Las pruebas del paquete pasaron | Con jsonlite 2.1.0 |

Tiempo observado: unos 2,4 segundos por cada 1.000 recursos pequeños, en un solo equipo.

## Comprobaciones hechas al escribir el README

Equipo: Ubuntu Linux con R 4.5.2.

- Se reprodujeron los fallos graves, los medios y tres de los cuatro bajos. El tiempo no se volvió a medir.
- Se ejecutaron los ejemplos del README; las salidas publicadas son las obtenidas.
- Se provocaron los errores de la tabla de errores frecuentes.

## Sin comprobar

- El comportamiento con archivos reales grandes. No debe probarse mientras sigan los fallos graves.
- Los ejemplos del README en Windows y macOS.
- La vigencia de la norma citada en la lista para Ecuador.
