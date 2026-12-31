# fhirsafe <img src="man/figures/logo.png" align="right" height="120" alt="Logotipo hexagonal de fhirsafe" />

**Protege los datos personales de recursos HL7® FHIR® R4 en R, mide a quién se podría reconocer todavía y lo deja documentado. Para cualquier país.**

[English](README.md) · [Página web](https://f-slg.github.io/fhirsafe/)

> **Versión en desarrollo; no está en CRAN.** Se ha probado solo con datos
> ficticios. El resultado queda seudonimizado, **no anónimo**, y por sí solo no
> cumple ninguna ley. No lo uses todavía con registros reales.

## Qué hace

- **Lista cerrada.** Solo se queda lo que está en la lista. Nombres,
  identificadores, teléfonos, direcciones, textos, extensiones y cualquier
  campo inesperado se quitan, y un informe lo cuenta sin mostrar los valores.
- **Enlaces locales.** Cada identidad se cambia por un código generado con
  una clave secreta. Se retiran los enlaces cuyo tipo declarado contradice
  el recurso de destino.
- **Fechas más cortas.** Del nacimiento queda el año y de las demás fechas,
  el año y el mes. Por defecto se retiran los años de nacimiento que implican
  edades mayores de 89 y los rangos de observaciones con algún extremo que
  supere ese límite en años explícitos.
- **Notas escritas.** Se quitan. Si las necesitas, puedes conservarlas con los
  correos, los teléfonos y los números de identidad ocultos.
- **Mide el riesgo.** Cuenta cuántas personas quedan solas en su grupo
  (k-anonimato y l-diversidad) y oculta combinaciones raras hasta que cada grupo
  tenga k personas.
- **Borrador del protocolo técnico** en español o inglés, con lo que se hizo, el
  riesgo medido y las preguntas que debe responder una persona.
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

personas <- safe_people("protegido.ndjson")     # una fila por paciente
personas$edad <- safe_age(personas$birth_year, year = 2026)
claves <- c("gender", "edad", "state")          # lo que alguien de fuera podría saber
riesgo <- safe_risk(personas, claves, k = 5, sensitive = "diagnoses")
safe_protocol("protocolo.md", informe, riesgo, lang = "es", country = "EC")

tabla <- safe_suppress(personas, claves, k = 5) # oculta combinaciones raras
if (nrow(tabla)) safe_risk(tabla, claves, k = 5)
```

El protocolo documenta el riesgo antes de la supresión. El ejemplo contiene
un solo paciente, así que `tabla` queda vacía al exigir `k = 5`.

`safe_people()` calcula `first_month` a partir de las fechas de los eventos.
Si una observación de enero de 2026 tiene como resultado una fecha de mayo
de 1980, el mes de la observación sigue siendo enero de 2026. Si solo se
conserva el año, el resultado mantiene esa precisión.

## Para cualquier país

| | |
|---|---|
| Sirve en todas partes | Lista cerrada, códigos de identidad, fechas, edades, riesgo, protocolo, correos, teléfonos internacionales y números que siguen a palabras como «pasaporte» o «historia clínica» (español, inglés, portugués y francés) |
| Documentos incluidos | Argentina, Brasil, Chile, Ecuador, España, Estados Unidos, Francia, México y Reino Unido |
| Tu propio documento | `safe_rules(extra = list(safe_rule("HOSPITAL_ID", "HX-[0-9]{5}")))` |
| Lugares pequeños | `safe_places()` recibe las divisiones y la población de cualquier país; las de Ecuador salen de [pobecu](https://github.com/f-slg/pobecu) |
| Lista legal en el protocolo | Solo Ecuador (Resolución SPDP-SPD-2026-0055-R). El resto del documento es general |

`safe_policy()` muestra qué se conserva de cada uno de los doce tipos de recurso
admitidos: pacientes, atenciones, observaciones, diagnósticos, procedimientos,
vacunas, recetas, alergias, informes, profesionales, organizaciones y lugares.

## Límites

- **No encuentra nombres, direcciones ni fechas dentro de un texto.** Con
  `text = "mask"`, una persona debe revisar el resultado.
- Se retira la descripción de las referencias (`Reference.display`) aunque
  falte el enlace. Se conserva la descripción de los códigos (`Coding.display`)
  con los números ocultos. Si tu sistema escribe nombres ahí, se quedarán.
- El riesgo se mide solo con los datos que tú eliges, suponiendo que el atacante
  sabe que la persona está ahí. Olvidar uno da una falsa tranquilidad. No cubre
  textos, cruces con otras fuentes ni entregas repetidas.
- `safe_suppress()` protege la tabla que devuelve, **no el archivo NDJSON**. Para
  compartir los recursos hay que valorar aparte el riesgo que queda.
- En algunos países, una región entera puede tener poca gente.
- Quien tenga la clave puede comprobar si una identidad conocida está en los datos.
- Las referencias con dirección web completa, `urn:uuid` o recursos contenidos
  se quitan.

## Con qué se comparó

El tamaño de los grupos, el riesgo y la l-diversidad coinciden con
[sdcMicro](https://CRAN.R-project.org/package=sdcMicro) en 30 tablas al azar;
para métodos avanzados, usa sdcMicro. Los dígitos verificadores de siete países
coinciden con [python-stdnum](https://pypi.org/project/python-stdnum/). Para más
documentos de América Latina, mira
[latam-pii](https://github.com/roimerbautista/latam-pii).

Otros paquetes de la familia: [fhirbuild](https://github.com/f-slg/fhirbuild),
[fhircore](https://github.com/f-slg/fhircore),
[fhiretl](https://github.com/f-slg/fhiretl),
[fhirviews](https://github.com/f-slg/fhirviews),
[fhircdm](https://github.com/f-slg/fhircdm) y
[fhirstack](https://github.com/f-slg/fhirstack).

Licencia MIT. HL7® y FHIR® son marcas registradas de Health Level Seven
International. Su uso no constituye respaldo de HL7.
