# fhirsafe <img src="man/figures/logo.png" align="right" height="120" alt="Logotipo hexagonal de fhirsafe" />

**Protege los datos personales de recursos HL7® FHIR® R4 en R antes de analizarlos o compartirlos.**

[English](README.md) · [Página web](https://f-slg.github.io/fhirsafe/)

> **Versión en desarrollo; no está en CRAN.** Se ha probado solo con datos
> ficticios. El resultado queda seudonimizado, **no anónimo**, y por sí solo no
> cumple ninguna ley. No lo uses todavía con registros reales.

## Qué hace

- **Lista cerrada.** Solo se queda lo que está en la lista. Nombres,
  identificadores, teléfonos, direcciones, textos, extensiones y cualquier
  campo inesperado se quitan, y un informe lo cuenta sin mostrar los valores.
- **Los enlaces siguen funcionando.** Cada identidad se cambia por un código
  hecho con una clave secreta (HMAC-SHA-256).
- **Fechas más cortas.** Del nacimiento queda el año; de las demás, año y mes.
- **Notas escritas.** Se quitan. Si las necesitas, puedes conservarlas con las
  cédulas, los RUC, los teléfonos y los correos ocultos.
- **Se detiene ante la duda:** recursos no admitidos, `modifierExtension`, JSON
  dañado o un archivo de salida que ya existe.

## Instalación

```r
install.packages("remotes")
remotes::install_github("f-slg/fhirsafe")
```

## Ejemplo

```r
library(fhirsafe)

clave <- safe_key("proyecto.key", create = TRUE)   # guárdala lejos de los datos
entrada <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")

informe <- safe_ndjson(entrada, "protegido.ndjson", clave)
informe

safe_text("Historia clínica 1710034065, tel. 099 123 4567")
#> "Historia clínica [EC_CI], tel. [PHONE]"
```

`safe_policy()` muestra qué se conserva de cada uno de los doce tipos de recurso
admitidos: pacientes, atenciones, observaciones, diagnósticos, procedimientos,
vacunas, recetas, alergias, informes, profesionales, organizaciones y lugares.

## Límites

- **No encuentra nombres, direcciones ni fechas dentro de un texto.** Con
  `text = "mask"`, una persona debe revisar el resultado.
- La descripción de los códigos (`Coding.display`) se conserva, con los números
  ocultos. Si tu sistema escribe nombres ahí, se quedarán.
- Un diagnóstico raro, un lugar pequeño o una fecha todavía pueden señalar a una
  persona. Ese riesgo aún no se mide.
- Quien tenga la clave puede comprobar si una identidad conocida está en los datos.
- Las referencias con dirección web completa, `urn:uuid` o recursos contenidos
  se quitan.

## Lo que sigue

Agrupar lugares pequeños con [pobecu](https://github.com/f-slg/pobecu), medir el
riesgo con [sdcMicro](https://CRAN.R-project.org/package=sdcMicro) y preparar un
borrador del protocolo técnico. Para documentos de otros países de América
Latina, mira [latam-pii](https://github.com/roimerbautista/latam-pii).

Otros paquetes de la familia: [fhirbuild](https://github.com/f-slg/fhirbuild),
[fhircore](https://github.com/f-slg/fhircore),
[fhiretl](https://github.com/f-slg/fhiretl),
[fhirviews](https://github.com/f-slg/fhirviews),
[fhircdm](https://github.com/f-slg/fhircdm) y
[fhirstack](https://github.com/f-slg/fhirstack).

Licencia MIT. HL7® y FHIR® son marcas registradas de Health Level Seven
International. Su uso no constituye respaldo de HL7.
