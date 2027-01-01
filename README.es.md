# fhirsafe <img src="man/figures/logo.png" align="right" height="120" alt="Logotipo hexagonal de fhirsafe" />

**Seudonimiza recursos HL7® FHIR® R4 en R, mide a quién se podría reconocer todavía y ayuda a documentarlo.**

[English](README.md) · [Página web](https://f-slg.github.io/fhirsafe/) · [Seguridad](SECURITY.md) · [Novedades](https://github.com/f-slg/fhirsafe/blob/main/NEWS.md) · [Evidencia técnica](https://github.com/f-slg/fhirsafe/blob/main/evidence/EVIDENCIA.md)

> **No uses este paquete con datos reales.** Es la versión de desarrollo
> 0.1.0.9000, no está en CRAN y solo se ha probado con datos ficticios. Una
> auditoría encontró fallos graves, ya corregidos, pero **nadie independiente
> lo ha revisado y quedan casos en los que un dato sale sin aviso**. Lee
> [Fallos conocidos](#fallos-conocidos) y [qué revisión instalar](#instalación).
> El resultado está seudonimizado, **no es anónimo**, y por sí solo no cumple ninguna ley.

## Índice

- [Qué problema resuelve](#qué-problema-resuelve)
- [Fallos conocidos](#fallos-conocidos)
- [Cómo revisar el resultado a mano](#cómo-revisar-el-resultado-a-mano)
- [Conceptos mínimos](#conceptos-mínimos)
- [Instalación](#instalación)
- [Primeros pasos](#primeros-pasos)
- [Recorrido completo](#recorrido-completo)
- [Referencia de funciones](#referencia-de-funciones)
- [Cómo encaja en la familia de paquetes](#cómo-encaja-en-la-familia-de-paquetes)
- [Formatos de entrada y salida](#formatos-de-entrada-y-salida)
- [Errores frecuentes](#errores-frecuentes)
- [Preguntas frecuentes](#preguntas-frecuentes)
- [Seguridad, privacidad y límites](#seguridad-privacidad-y-límites)
- [Estado y evidencia](#estado-y-evidencia)
- [Desarrollo, citas y licencia](#desarrollo-citas-y-licencia)

## Qué problema resuelve

Imagina que un hospital tiene un archivo con pacientes, diagnósticos y
mediciones. Alguien quiere contar cuántas personas tienen diabetes por edad y
provincia. Para eso no hacen falta los nombres, las cédulas ni los teléfonos.

fhirsafe ayuda en tres pasos:

1. **Quitar y cambiar.** Conserva solo los campos de una lista cerrada, cambia
   cada identidad por un código hecho con una clave secreta y acorta las fechas.
2. **Medir.** Cuenta cuántas personas quedan solas, o casi solas, al combinar
   datos como sexo, edad y provincia.
3. **Documentar.** Escribe un borrador de protocolo con lo que se hizo, el
   riesgo medido y las preguntas que debe responder una persona.

| Úsalo para | No lo uses para |
|---|---|
| Aprender y enseñar seudonimización con datos ficticios | Datos reales de pacientes, por ahora |
| Probar un flujo de trabajo FHIR antes de tener datos | Afirmar que unos datos son anónimos |
| Medir k-anonimato en una tabla con una fila por persona | Sustituir la revisión humana o legal |
| Preparar un borrador de protocolo técnico | Buscar nombres, direcciones o fechas dentro de un texto |

## Fallos conocidos

Ya están corregidos los fallos de la auditoría del 31 de diciembre de 2026 y los que esta
sección listaba hasta el 1 de enero de 2027: nombres en códigos, unidades, lugares y
catálogos; edades en meses o sin unidad; fechas de nacimiento escritas como resultado, y
números partidos. El detalle está en
[NEWS.md](https://github.com/f-slg/fhirsafe/blob/main/NEWS.md).

Aun así, **fhirsafe todavía no debe usarse con datos reales**: solo se ha probado con datos
ficticios y nadie independiente lo ha revisado. Un informe limpio no demuestra que el archivo
esté limpio.

### Qué hace con lo que no puede comprobar

| Dónde | Qué pasa |
|---|---|
| Código de una lista de HL7, o escrito como en LOINC, SNOMED CT, CIE, ATC, CVX, RxNorm o NDC | Se conserva; si no está en la lista o no tiene esa forma, se quita |
| Código local, otro catálogo (`system`), otra unidad, provincia o país | Se conserva y se marca `review`, o se quita si parece un nombre o una fecha |
| Descripción de un código (`display`) | Se quita. Con `text = "mask"` se conserva, sin buscar nombres |
| Edad mayor de 89, en años, meses, semanas o días | Se quita |
| Número entero de 90 a 130 sin unidad | Se conserva y se marca `review` |
| Número entero de 6 cifras o más (7 si lleva unidad) | Se conserva y se marca `review` |
| Fecha de hace más de 89 años | Se quita |

Cuando una persona haya mirado un valor marcado, puede aceptarlo con `allow`; por ejemplo,
`allow = c("http://hospital.example/laboratorio", "Baviera")`.

Compruébalo tú con estos recursos ficticios:

```r
library(fhirsafe)

carpeta <- tempfile("fhirsafe-")      # carpeta temporal para las pruebas
dir.create(carpeta)
clave <- safe_key()                   # clave que solo dura esta sesión

malos <- c(
  '{"resourceType":"Patient","id":"m1","address":[{"state":"Juana Perez"}]}',
  '{"resourceType":"Condition","id":"m2","code":{"coding":[{"code":"E11","display":"Juana Perez"}]}}',
  '{"resourceType":"Condition","id":"m3","onsetDateTime":"1930-05-03"}',
  '{"resourceType":"Observation","id":"m4","valueQuantity":{"value":1710034065.0}}',
  '{"resourceType":"Observation","id":"m5","valueQuantity":{"value":7,"unit":"JUANA PEREZ"}}',
  '{"resourceType":"Observation","id":"m6","valueInteger":95}',
  '{"resourceType":"Observation","id":"m7","effectiveDateTime":"14/03/2026"}')
entrada_mala <- file.path(carpeta, "malos.ndjson")
salida_mala <- file.path(carpeta, "malos-salida.ndjson")
writeLines(malos, entrada_mala)

informe_malo <- safe_ndjson(entrada_mala, salida_mala, clave, shuffle = FALSE)  # en orden, para que este ejemplo salga siempre igual
informe_malo
#>    action                            path n
#> 1 removed   Condition.code.coding.display 1
#> 2 removed         Condition.onsetDateTime 1
#> 3 removed   Observation.effectiveDateTime 1
#> 4  review        Observation.valueInteger 1
#> 5  review  Observation.valueQuantity.unit 1
#> 6  review Observation.valueQuantity.value 1
#> 7  review           Patient.address.state 1
cat(gsub('"id":"[0-9a-f]+"', '"id":"..."', readLines(salida_mala)), sep = "\n")
#> {"resourceType":"Patient","id":"...","address":[{"state":"Juana Perez"}]}
#> {"resourceType":"Condition","id":"...","code":{"coding":[{"code":"E11"}]}}
#> {"resourceType":"Condition","id":"..."}
#> {"resourceType":"Observation","id":"...","valueQuantity":{"value":1710034065.0}}
#> {"resourceType":"Observation","id":"...","valueQuantity":{"value":7,"unit":"JUANA PEREZ"}}
#> {"resourceType":"Observation","id":"...","valueInteger":95}
#> {"resourceType":"Observation","id":"..."}
```

Todo lo dudoso se quitó o quedó marcado. Lo marcado **sigue en el archivo**: el nombre en
`state` y el de `unit` salen igual si nadie mira el informe.

### Datos que aún pueden salir sin aviso

| Dónde | Ejemplo |
|---|---|
| Nombres, direcciones y fechas dentro de un texto, con `text = "mask"` | `Juana Perez nació el 14/03/1950` |
| Número de 5 cifras o menos en un campo numérico (6 si lleva unidad) | `45213` en `valueQuantity` |
| Número de documento con la misma forma que un código del catálogo declarado | `4521367` como código de RxNorm |
| Código local de una o dos letras, o de 4 cifras o menos | `JP`, `4521` |
| Lote o versión con cifras y hasta 3 letras seguidas | `ANA1` |
| Mes de nacimiento escrito como resultado sin un código que lo diga, o como inicio de una enfermedad | `onsetDateTime`: `1990-05-03` queda en `1990-05` |
| Datos correctos que señalan a alguien por ser raros | Un diagnóstico poco frecuente en un cantón pequeño |

### Otros

- `safe_risk()` mide solo las columnas que eliges. Lo que dejes fuera no cuenta.
- `safe_text()` no ve las historias clínicas de 1 o 2 cifras ni los documentos cortos sin una palabra que los anuncie.
- En Windows no se comprueba quién puede leer el archivo de la clave.
- Es lento con archivos grandes: cerca de 3 segundos por cada 1.000 recursos pequeños en un solo equipo.

## Cómo revisar el resultado a mano

Esta función lista los valores distintos que quedaron en cada campo del archivo.
Úsala siempre después de `safe_ndjson()` y antes de borrar los archivos de prueba. Lo que imprime puede ser sensible: no
lo pegues en correos ni en incidencias públicas.

```r
valores <- function(archivo) {
  recorrer <- function(x, ruta) {
    if (!is.list(x)) return(data.frame(ruta = ruta, valor = as.character(x)))
    sub <- if (is.null(names(x))) rep("", length(x)) else paste0(".", names(x))
    do.call(rbind, Map(function(v, s) recorrer(v, paste0(ruta, s)), x, sub))
  }
  filas <- lapply(readLines(archivo, encoding = "UTF-8"), function(linea) {
    r <- jsonlite::parse_json(linea)
    recorrer(r[setdiff(names(r), c("resourceType", "id"))], r$resourceType)
  })
  todo <- unique(do.call(rbind, unname(filas)))
  rownames(todo) <- NULL
  todo
}

v <- valores(salida_mala)
v
#>                              ruta       valor
#> 1           Patient.address.state Juana Perez
#> 2      Condition.code.coding.code         E11
#> 3 Observation.valueQuantity.value  1710034065
#> 4 Observation.valueQuantity.value           7
#> 5  Observation.valueQuantity.unit JUANA PEREZ
#> 6        Observation.valueInteger          95
```

Después, busca lo sospechoso en cuatro pasadas:

```r
# 1. Números de 5 cifras o más y fechas completas
numero <- grepl("[0-9]{5,}", v$valor)
fecha <- grepl("[0-9]{1,4}[/.-][0-9]{1,2}[/.-][0-9]{1,4}", v$valor)
v[numero | fecha, ]
#>                              ruta      valor
#> 3 Observation.valueQuantity.value 1710034065

# 2. Campos donde puede haber un nombre: léelos uno por uno
v[grepl("[.](display|code|system|version|unit|lotNumber|state|country)$", v$ruta), ]
#>                             ruta       valor
#> 1          Patient.address.state Juana Perez
#> 2     Condition.code.coding.code         E11
#> 5 Observation.valueQuantity.unit JUANA PEREZ

# 3. Números que podrían ser una edad mayor de 89
n <- suppressWarnings(as.numeric(v$valor))
v[!is.na(n) & n >= 90 & n <= 125, ]
#>                       ruta valor
#> 6 Observation.valueInteger    95

# 4. Fechas de hace más de 89 años
anio <- suppressWarnings(as.integer(sub("^([0-9]{4})-.*", "\\1", v$valor)))
v[grepl("^[0-9]{4}-", v$valor) & anio < 2026 - 89, ]
#> [1] ruta  valor
#> <0 rows> (or 0-length row.names)
```

La tercera pasada no ve las edades en meses: mira también las unidades de la segunda.
Un peso de 95 kg aparecerá en la tercera y un código SNOMED CT en la primera; no son errores.

Revisa además todo lo que el informe marque con `review`:

```r
subset(informe_malo, action == "review")
#>   action                            path n
#> 4 review        Observation.valueInteger 1
#> 5 review  Observation.valueQuantity.unit 1
#> 6 review Observation.valueQuantity.value 1
#> 7 review           Patient.address.state 1
```

Estas búsquedas son una ayuda, no una garantía. Lee la lista completa de valores
antes de decidir.

## Conceptos mínimos

| Término | Qué significa aquí |
|---|---|
| **FHIR R4** | Norma de HL7 para intercambiar datos de salud. R4 es una de sus versiones |
| **Recurso** | Una ficha en formato JSON: un paciente (`Patient`), una consulta (`Encounter`), una medición (`Observation`) |
| **Referencia** | El enlace entre fichas, como `"reference":"Patient/demo-p1"` |
| **NDJSON** | Archivo de texto con un recurso JSON completo en cada línea |
| **Código (`Coding`)** | Un valor de un catálogo, como `E11` de CIE-10, con su `system`, `code` y `display` |
| **Seudónimo** | Un código que sustituye a la identidad. La misma identidad y la misma clave dan siempre el mismo código |
| **HMAC-SHA-256** | El cálculo que genera el seudónimo a partir de la clave secreta |
| **Dato anónimo** | Uno que ya no permite reconocer a nadie. **fhirsafe no lo garantiza** |
| **Cuasi-identificador (`keys`)** | Un dato que solo no identifica, pero combinado sí: sexo, edad, provincia |
| **k-anonimato** | Cada combinación de esos datos la comparten al menos *k* personas |
| **l-diversidad** | Dentro de cada grupo hay varios valores del dato sensible. Si todos comparten el diagnóstico, saber el grupo lo revela |
| **Supresión** | Vaciar valores o retirar personas para que no queden grupos pequeños |

## Instalación

Necesitas **R 4.1.0 o posterior**. Dependencias: `jsonlite`, `openssl` y `utils`
(esta última viene con R). `testthat` solo hace falta para las pruebas.

Instala la revisión que describe este documento. `remotes` instala también las dependencias:

```r
install.packages("remotes")   # una sola vez
remotes::install_github("f-slg/fhirsafe@0f70acf07b8b5b339ef5dae9ef6f74fb99f8705a", upgrade = "never")
```

> **No instales revisiones anteriores al 1 de enero de 2027**, como `4be6c08` o
> `3b96ffb7`: dejan salir nombres y edades sin aviso.

| Sistema | Qué puede hacer falta |
|---|---|
| **Windows y macOS** | CRAN suele ofrecer `jsonlite` y `openssl` ya compilados. fhirsafe no tiene código por compilar |
| **Linux** | Si `openssl` se compila en tu equipo, instala antes la biblioteca de desarrollo: `libssl-dev` en Debian y Ubuntu, `openssl-devel` en Fedora |

Comprueba que quedó bien:

```r
packageVersion("fhirsafe")
#> [1] '0.1.0.9000'
safe_text("Escribe a persona@example.org")
#> [1] "Escribe a [EMAIL]"
```

Si ves la versión y `[EMAIL]`, la instalación funciona. El número 0.1.0.9000 es el mismo
antes y después de los arreglos. Para saber si los tienes, comprueba que existe el argumento `keep`:

```r
"keep" %in% names(formals(safe_suppress))
#> [1] TRUE
```

Si sale `FALSE`, tienes una revisión anterior, con los fallos graves.

## Primeros pasos

Protege un solo recurso. Todo es ficticio:

```r
paciente <- '{"resourceType":"Patient","id":"demo-p1","gender":"female",
  "name":[{"family":"Ejemplo"}],"birthDate":"1980-05-03",
  "address":[{"line":["Calle Ficticia 123"],"city":"Quito","state":"Pichincha"}]}'

protegido <- safe_resource(paciente, clave)
protegido
#> {"resourceType":"Patient","id":"5bf8e84d5ff30de9942da1774d14bdfc7f1d5fe7","gender":"female","birthDate":"1980","address":[{"state":"Pichincha"}]}
```

Qué cambió:

- `id` es ahora un código de 40 caracteres. El tuyo será distinto, porque la clave es distinta.
- Del nacimiento queda solo el año.
- El nombre, la calle y la ciudad ya no están.

El informe dice qué se quitó y nunca muestra los valores:

```r
attr(protegido, "report")
#>    action                 path n
#> 1 removed Patient.address.city 1
#> 2 removed Patient.address.line 1
#> 3 removed         Patient.name 1
```

El informe **no** cuenta las fechas acortadas ni las identidades cambiadas.

## Recorrido completo

El caso: una tabla para estudiar diagnósticos por sexo, grupo de edad y
provincia, con al menos 5 personas en cada grupo.

### Paso 1. Crear datos ficticios

Son 36 pacientes inventados y sus diagnósticos. Una persona nació en 1931.

```r
n <- 36
sexo <- rep(c("female", "male"), length.out = n)
nacimiento <- rep(c(1987, 1977, 1957), each = 12) + rep(0:11 %% 10, 3)
nacimiento[36] <- 1931
provincia <- rep("Pichincha", n)
provincia[c(1, 3, 5, 18)] <- "Guayas"

pacientes <- sprintf(paste0(
  '{"resourceType":"Patient","id":"demo-%02d",',
  '"identifier":[{"value":"HX-%05d"}],"name":[{"family":"Ficticia"}],',
  '"gender":"%s","birthDate":"%d-03-15","address":[{"state":"%s"}]}'),
  1:n, 1:n, sexo, as.integer(nacimiento), provincia)

diagnostico <- function(persona, codigo) sprintf(paste0(
  '{"resourceType":"Condition","id":"c-%02d-%s","subject":{"reference":"Patient/demo-%02d"},',
  '"code":{"coding":[{"system":"http://hl7.org/fhir/sid/icd-10","code":"%s"}]},',
  '"recordedDate":"2026-02-10"}'), persona, codigo, persona, codigo)

codigo <- rep(c("E11", "I10", "J45"), length.out = n)
mayores <- which(sexo == "female" & nacimiento < 1970 & codigo != "I10")
condiciones <- c(diagnostico(1:n, codigo), diagnostico(mayores, "I10"))

entrada <- file.path(carpeta, "entrada.ndjson")
writeLines(c(pacientes, condiciones), entrada)
length(readLines(entrada))
#> [1] 76
```

### Paso 2. Crear la clave y proteger el archivo

```r
clave <- safe_key(file.path(carpeta, "proyecto.key"), create = TRUE)
clave
#> <safe_key: 32 secret bytes, not shown>

protegido <- file.path(carpeta, "protegido.ndjson")
informe <- safe_ndjson(entrada, protegido, clave, today = as.Date("2026-12-31"), shuffle = FALSE)
informe
#>    action               path  n
#> 1 removed  Patient.birthDate  1
#> 2 removed Patient.identifier 36
#> 3 removed       Patient.name 36
```

En tu proyecto, guarda la clave fuera de la carpeta de los datos. Aquí es
temporal y se borra al final. El informe dice que se quitaron 36 identificadores,
36 nombres y un año de nacimiento, el de la persona de 95 años.

### Paso 3. Revisar los valores que quedaron

```r
v <- valores(protegido)
v <- v[!grepl("subject", v$ruta), ]      # los enlaces ya son seudónimos
subset(v, ruta != "Patient.birthDate")
#>                            ruta                          valor
#> 1                Patient.gender                         female
#> 3         Patient.address.state                         Guayas
#> 4                Patient.gender                           male
#> 6         Patient.address.state                      Pichincha
#> 36 Condition.code.coding.system http://hl7.org/fhir/sid/icd-10
#> 37   Condition.code.coding.code                            E11
#> 38       Condition.recordedDate                        2026-02
#> 40   Condition.code.coding.code                            I10
#> 42   Condition.code.coding.code                            J45
```

Aquí solo hay sexo, provincia, códigos y un mes. Si ves algo que no esperabas,
detente y corrige el origen.

### Paso 4. Una fila por persona

```r
personas <- safe_people(protegido)
personas$edad <- safe_age(personas$birth_year, year = 2026)
head(personas[-1], 4)
#>   gender birth_year     state deceased country deceased_month marital_status organization
#> 1 female       1987    Guayas    FALSE    <NA>           <NA>           <NA>         <NA>
#> 2   male       1988 Pichincha    FALSE    <NA>           <NA>           <NA>         <NA>
#> 3 female       1989    Guayas    FALSE    <NA>           <NA>           <NA>         <NA>
#> 4   male       1990 Pichincha    FALSE    <NA>           <NA>           <NA>         <NA>
#>   practitioner first_month diagnoses  edad
#> 1         <NA>     2026-02       E11 30-39
#> 2         <NA>     2026-02       I10 30-39
#> 3         <NA>     2026-02       J45 30-39
#> 4         <NA>     2026-02       E11 30-39
```

`personas` es una tabla de trabajo. Contiene seudónimos y años de nacimiento:
**no la compartas**.

### Paso 5. Medir el riesgo antes de proteger la tabla

```r
claves <- c("gender", "edad", "state")   # lo que alguien de fuera podría saber
safe_risk(personas, claves, k = 5, sensitive = "diagnoses")
#> Re-identification risk by gender + edad + state
#>   People:          36 in 9 groups
#>   Smallest group:  1 (highest risk 100.0%)
#>   Average risk:    25.0%
#>   Alone:           2 (5.6%)
#>   Below k = 5:     8 (22.2%)
#>   diagnoses: revealed for 8 people
#> Some groups are too small: group values or use safe_suppress().
```

Hay tres formas de leerlo:

- **Alone**: personas únicas en su grupo. Son las más fáciles de reconocer.
- **Below k**: personas en grupos de menos de 5.
- **revealed**: personas cuyo diagnóstico se sabría solo por conocer su grupo, también cuando
  todo el grupo comparte un código aunque los demás sean distintos.

### Paso 6. Suprimir y dejar solo las columnas necesarias

`safe_suppress()` devuelve solo las columnas de `keys` y las que nombres en `keep`. Avisa
de las que deja fuera:

```r
tabla <- safe_suppress(personas, claves, k = 5, keep = "diagnoses")
#> Columns left out: patient, birth_year, deceased, country, deceased_month, marital_status, organization, practitioner, first_month. Name them in `keep` only if nobody outside could know them.
names(tabla)
#> [1] "gender"    "state"     "diagnoses" "edad"
attr(tabla, "suppressed")
#> $values
#> gender   edad  state
#>      0      0      6
#>
#> $people
#> [1] 2
#>
#> $columns
#> [1] "patient"        "birth_year"     "deceased"       "country"        "deceased_month"
#> [6] "marital_status" "organization"   "practitioner"   "first_month"
#>
```

Se vació la provincia de 6 personas y 2 quedaron fuera. Estaban solas en su grupo.
El seudónimo, el año de nacimiento y otras columnas no salieron.

`keep` **no protege** lo que nombras: `diagnoses` pasa tal cual.

### Paso 7. Medir otra vez, sobre lo que vas a compartir

```r
riesgo <- safe_risk(tabla, claves, k = 5, sensitive = "diagnoses")
riesgo
#> Re-identification risk by gender + edad + state
#>   People:          34 in 6 groups
#>   Smallest group:  5 (highest risk 20.0%)
#>   Average risk:    17.6%
#>   Alone:           0 (0.0%)
#>   Below k = 5:     0 (0.0%)
#>   diagnoses: revealed for 6 people
#> Every group has k people or more for these keys.
```

Todos los grupos tienen 5 personas o más **para esas tres columnas**. Mira ahora
qué pasa si alguien conoce también el diagnóstico, que está en la tabla:

```r
safe_risk(tabla, names(tabla), k = 5)
#> Re-identification risk by gender + state + diagnoses + edad
#>   People:          34 in 18 groups
#>   Smallest group:  1 (highest risk 100.0%)
#>   Average risk:    52.9%
#>   Alone:           2 (5.9%)
#>   Below k = 5:     34 (100.0%)
#> Some groups are too small: group values or use safe_suppress().
```

El riesgo vuelve a subir. Por eso importa pensar qué puede saber cada
destinatario y no confiar en un único número.

Este es el error que debes evitar. Si pones `birth_year` en `keep`, las claves cumplen,
pero la tabla no protege:

```r
mala <- safe_suppress(personas, claves, k = 5, keep = "birth_year")   # NO hagas esto
#> Columns left out: patient, deceased, country, deceased_month, marital_status, organization, practitioner, first_month, diagnoses. Name them in `keep` only if nobody outside could know them.
safe_risk(mala, claves, k = 5)$smallest                 # parece correcto
#> [1] 5
safe_risk(mala, names(mala), k = 5)$alone               # personas que quedan solas
#> [1] 24
```

### Paso 8. Revisar los diagnósticos por grupo

`safe_risk()` dijo `revealed for 6 people`. Así puedes ver en qué grupo y con qué código:

```r
grupo <- do.call(paste, c(tabla[claves], sep = " | "))
comunes <- tapply(tabla$diagnoses, grupo, function(x) {
  paste(Reduce(intersect, strsplit(x[!is.na(x)], " ")), collapse = " ")
})
comunes[nzchar(comunes)]
#> female | 60-69 | Pichincha 
#>                      "I10"
```

Todas las mujeres de 60 a 69 años con diagnóstico registrado tienen `I10`. Saber
que alguien está en ese grupo revela su hipertensión. Tendrías que unir grupos,
quitar ese código o no compartir la columna. Aquí quitamos la columna:

```r
final <- safe_suppress(personas, claves, k = 5)   # sin keep
#> Columns left out: patient, birth_year, deceased, country, deceased_month, marital_status, organization, practitioner, first_month, diagnoses. Name them in `keep` only if nobody outside could know them.
final <- final[sample(nrow(final)), ]             # cambia el orden original
rownames(final) <- NULL                           # quita el número de fila original
attr(final, "suppressed") <- NULL
riesgo_final <- safe_risk(final, names(final), k = 5)   # todas sus columnas
riesgo_final
#> Re-identification risk by gender + state + edad
#>   People:          34 in 6 groups
#>   Smallest group:  5 (highest risk 20.0%)
#>   Average risk:    17.6%
#>   Alone:           0 (0.0%)
#>   Below k = 5:     0 (0.0%)
#> Every group has k people or more for these keys.
```

El riesgo de `final` está medido sobre todas las columnas que se comparten. El orden
de las filas es al azar, así que tu archivo saldrá en otro orden.

### Paso 9. Escribir el borrador del protocolo

```r
protocolo <- file.path(carpeta, "protocolo.md")
safe_protocol(protocolo, informe, riesgo_final, lang = "es", country = "EC")
lineas <- readLines(protocolo, encoding = "UTF-8")
cat(lineas[grepl("^#|^- (k|Personas|Grupo)", lineas)], sep = "\n")
#> # Protocolo técnico de protección de datos (borrador)
#> ## 1. Finalidad y responsables
#> ## 2. Técnicas aplicadas
#> ## 3. Elementos cambiados o quitados
#> ## 4. Riesgo de reidentificación
#> - k: 5
#> - Personas: 34
#> - Grupos: 6
#> - Grupo más pequeño: 5
#> - Personas solas en su grupo: 0
#> - Personas en grupos menores que k: 0
#> ## 5. Decisión y seguimiento
#> ## Anexo: Ecuador
```

El documento tiene varios `[POR COMPLETAR]`. Los debe responder una persona responsable.

### Paso 10. Guardar y limpiar

```r
write.csv(final, file.path(carpeta, "tabla.csv"), row.names = FALSE, na = "")
head(readLines(file.path(carpeta, "tabla.csv")), 3)
#> [1] "\"gender\",\"state\",\"edad\""    "\"female\",,\"30-39\""
#> [3] "\"male\",\"Pichincha\",\"30-39\""
unlink(carpeta, recursive = TRUE)                 # borra también la clave de prueba
```

## Referencia de funciones

El paquete exporta 16 funciones.

| Función | Para qué sirve |
|---|---|
| [`safe_resource()`](#safe_resource-y-safe_ndjson) | Protege un recurso escrito como texto JSON |
| [`safe_ndjson()`](#safe_resource-y-safe_ndjson) | Protege un archivo NDJSON y crea otro |
| [`safe_policy()`](#safe_policy) | Muestra los campos que se conservan |
| [`safe_key()`](#safe_key-y-safe_id) | Crea o lee la clave secreta |
| [`safe_id()`](#safe_key-y-safe_id) | Calcula el seudónimo de una identidad |
| [`safe_text()`](#safe_text-y-safe_detect) | Oculta números de identidad, teléfonos y correos en un texto |
| [`safe_detect()`](#safe_text-y-safe_detect) | Dice dónde están, sin ocultarlos ni mostrarlos |
| [`safe_rules()`](#safe_rules-y-safe_rule) | Elige las reglas de búsqueda por país |
| [`safe_rule()`](#safe_rules-y-safe_rule) | Crea una regla propia |
| [`safe_is_cedula()`](#safe_is_cedula) | Comprueba el dígito verificador de una cédula ecuatoriana |
| [`safe_people()`](#safe_people) | Resume el archivo protegido en una fila por paciente |
| [`safe_age()`](#safe_age) | Convierte años de nacimiento en grupos de edad |
| [`safe_places()`](#safe_places) | Une lugares con poca población |
| [`safe_risk()`](#safe_risk) | Mide el riesgo de reconocer a alguien |
| [`safe_suppress()`](#safe_suppress) | Vacía combinaciones raras |
| [`safe_protocol()`](#safe_protocol) | Escribe el borrador del protocolo |

### safe_resource() y safe_ndjson()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `json` (`safe_resource`) | Un recurso como una sola cadena JSON | Obligatorio |
| `input`, `output` (`safe_ndjson`) | Ruta del archivo de entrada y del nuevo. Nunca reemplaza uno que ya existía al empezar | Obligatorios |
| `key` | Una clave de `safe_key()` | Obligatorio |
| `dates` | `"month"` deja año y mes; `"year"`, solo el año; `"keep"`, la fecha completa | `"month"` |
| `text` | `"remove"` quita los textos; `"mask"` los conserva después de `safe_text()` | `"remove"` |
| `rules` | Reglas de `safe_rules()` | Todas las incluidas |
| `max_age` | Quita años de nacimiento y edades por encima de este número. `Inf` los conserva | `89` |
| `today` | Fecha con la que se calcula la edad | Hoy |
| `allow` | Valores exactos que una persona ya comprobó: códigos locales, catálogos, unidades, provincias... Nunca acepta un número de identidad | Ninguno |
| `shuffle` (`safe_ndjson`) | `TRUE` escribe las líneas en un orden al azar; `FALSE`, en el de la entrada | `TRUE` |

`birthDate` queda siempre en el año, incluso con `dates = "keep"`. Con `text = "remove"`
se quitan notas, conclusiones, `valueString`, el `text` de los códigos y su descripción
`Coding.display`.

**Devuelve:** `safe_resource()`, una cadena JSON con el informe en el atributo
`"report"`. `safe_ndjson()`, el informe de forma invisible. El informe es una tabla:

| Columna | Contenido |
|---|---|
| `action` | `removed` (quitado), `masked` (ocultado) o `review` (conservado, pero alguien debe mirarlo) |
| `path` | El campo, como `Patient.name`. Un nombre de campo desconocido aparece como `(unknown)` |
| `n` | Cuántas veces ocurrió |

```r
clave <- safe_key()
nota <- '{"resourceType":"Observation","id":"o1","status":"final",
  "effectiveDateTime":"2026-01-15T10:05:00-05:00",
  "valueQuantity":{"value":72.00,"unit":"kg"},
  "note":[{"text":"Historia clínica 1710034065. Llamar al 099 123 4567."}]}'
con_texto <- safe_resource(nota, clave, dates = "year", text = "mask")
con_texto
#> {"resourceType":"Observation","id":"9966eb60d9f12d8eddac1ec2e9a8f945df334bea","status":"final","effectiveDateTime":"2026","valueQuantity":{"value":72.00,"unit":"kg"},"note":[{"text":"Historia clínica [EC_CI]. Llamar al [PHONE]."}]}
attr(con_texto, "report")
#>   action                  path n
#> 1 masked Observation.note.text 1
```

`72.00` conserva sus decimales. El texto quedó con los números ocultos, pero un
nombre dentro de esa nota **no** se habría detectado.

Cada campo admite solo el tipo de valor que le corresponde. Se quita, y consta en el informe,
una fecha sin formato FHIR, un `gender` o `status` que no sea un código de R4, un `system` que no
empiece por `http://`, `https://` o `urn:`, una versión o un lote sin ninguna cifra, y un
objeto o un número en lugar de un texto.

El proceso se detiene, sin dejar un archivo a medias, si encuentra un tipo de
recurso no admitido, `modifierExtension`, `implicitRules`, JSON dañado o con
nombres repetidos, un `id` no válido o texto que no es UTF-8.

### safe_policy()

No tiene argumentos. Devuelve una tabla con `resource` y `element`: los campos de
primer nivel que se conservan en cada uno de los 12 tipos admitidos.

```r
politica <- safe_policy()
unique(politica$resource)
#>  [1] "Patient"            "Encounter"          "Observation"        "Condition"
#>  [5] "Procedure"          "Immunization"       "MedicationRequest"  "AllergyIntolerance"
#>  [9] "DiagnosticReport"   "Practitioner"       "Organization"       "Location"
subset(politica, resource == "Patient", select = element, drop = TRUE)
#> [1] "active"               "gender"               "birthDate"            "deceasedBoolean"
#> [5] "deceasedDateTime"     "address"              "maritalStatus"        "generalPractitioner"
#> [9] "managingOrganization"
```

Cualquier otro campo se quita y cualquier otro tipo de recurso provoca un error.
De `address` solo quedan `state` y `country`.

### safe_key() y safe_id()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `file` (`safe_key`) | Ruta del archivo de la clave. `NULL` crea una clave que solo vive en la sesión | `NULL` |
| `create` (`safe_key`) | `TRUE` crea el archivo si no existe. Nunca sobrescribe | `FALSE` |
| `type` (`safe_id`) | Tipo de recurso, como `"Patient"` | Obligatorio |
| `id` (`safe_id`) | Vector de identificadores | Obligatorio |
| `key` (`safe_id`) | Clave de `safe_key()` | Obligatorio |

`safe_key()` devuelve la clave; al imprimirla no se muestra. `safe_id()` devuelve
códigos de 40 caracteres hexadecimales.

```r
a <- safe_id("Patient", c("demo-1", "demo-2"), clave)
nchar(a)
#> [1] 40 40
identical(a[1], safe_id("Patient", "demo-1", clave))     # misma clave, mismo código
#> [1] TRUE
a[1] == safe_id("Encounter", "demo-1", clave)            # el tipo también cuenta
#> [1] FALSE
a[1] == safe_id("Patient", "demo-1", safe_key())         # otra clave, otro código
#> [1] FALSE
```

Usa la misma clave para que dos entregas se puedan unir y una clave nueva para que no.
En Linux y macOS el archivo se crea con permiso solo para tu cuenta. En Windows,
revisa los permisos de la carpeta.

### safe_text() y safe_detect()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `x` | Vector de textos. `NA` se respeta | Obligatorio |
| `rules` | Reglas de `safe_rules()` | Todas las incluidas |

`safe_text()` devuelve los textos con cada hallazgo cambiado por su tipo.
`safe_detect()` devuelve una tabla con la fila, el tipo y la posición, nunca el valor.

```r
frase <- "Historia clínica 1710034065, tel. 099 123 4567"
safe_text(frase)
#> [1] "Historia clínica [EC_CI], tel. [PHONE]"
safe_detect(frase)
#>   row  type start end
#> 1   1 EC_CI    18  27
#> 2   1 PHONE    35  46
safe_text("Juana Perez nació el 14/03/1950 en la calle 10")   # nada de esto se oculta
#> [1] "Juana Perez nació el 14/03/1950 en la calle 10"
```

### safe_rules() y safe_rule()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `countries` | Códigos de dos letras, `"all"` o `character()` para solo las reglas generales | `"all"` |
| `extra` | Lista de reglas de `safe_rule()`. Se prueban primero | `list()` |
| `type` (`safe_rule`) | Nombre en mayúsculas que reemplaza al número | Obligatorio |
| `pattern` (`safe_rule`) | Expresión regular de estilo Perl | Obligatorio |
| `check` (`safe_rule`) | Función que recibe el número sin espacios, puntos ni guiones y devuelve `TRUE` si es válido | `NULL` |

| País | Documento |
|---|---|
| Argentina `AR` | CUIT/CUIL |
| Brasil `BR` | CPF |
| Chile `CL` | RUT |
| Ecuador `EC` | Cédula, RUC y teléfonos locales |
| España `ES` | DNI/NIE |
| Estados Unidos `US` | SSN |
| Francia `FR` | NIR |
| México `MX` | CURP |
| Reino Unido `GB` | Número NHS |

En cualquier país se buscan también correos, teléfonos internacionales y números de seis
cifras o más después de palabras como «pasaporte», «historia clínica» o «patient id», en
español, inglés, portugués y francés. También después de siglas como `HC`, `MRN` o `DNI`.

```r
safe_rules("BR")
#> <safe_rules: EMAIL, PHONE, BR_CPF, ID>
hospital <- safe_rule("HOSPITAL_ID", "HX-[0-9]{5}")
safe_text("Ficha HX-20431", safe_rules(extra = list(hospital)))
#> [1] "Ficha [HOSPITAL_ID]"
```

Una regla propia se prueba antes que las incluidas, así que puedes darle tu propio nombre:

```r
safe_text(c("HC 452136", "HC 45213"))
#> [1] "HC [ID]" "HC [ID]"
cortas <- safe_rule("DOC", "\\b(HC|MRN)[ :.-]*[0-9]{3,5}\\b")
safe_text(c("HC 452136", "HC 45213"), safe_rules(extra = list(cortas)))
#> [1] "HC [ID]" "[DOC]"
```

### safe_is_cedula()

Recibe un vector `x` e ignora espacios, puntos y guiones. Devuelve `TRUE` o
`FALSE`. No dice si la cédula fue emitida.

```r
safe_is_cedula(c("1710034065", "1710034066"))
#> [1]  TRUE FALSE
```

### safe_people()

Recibe `file`, la ruta de un archivo creado con `safe_ndjson()`. Devuelve una fila por `Patient`:

| Columna | Contenido |
|---|---|
| `patient` | Referencia seudónima. No la compartas |
| `gender`, `birth_year`, `state` | Sexo administrativo, año de nacimiento y provincias de todas las direcciones |
| `deceased`, `deceased_month` | `TRUE` si consta un fallecimiento, y su mes |
| `country`, `marital_status` | Países de las direcciones y estado civil |
| `organization`, `practitioner` | Referencias seudónimas de la organización y de los profesionales |
| `first_month` | Mes del primer evento, o solo el año si no hay más precisión |
| `diagnoses` | Códigos distintos de `Condition`, ordenados y separados por espacios |

`first_month` usa las fechas de los eventos. Si una observación de enero de 2026
tiene como **resultado** una fecha de mayo de 1980, cuenta enero de 2026.
Si un campo tiene varios valores, van unidos con ` | `.

### safe_age()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `birth_year` | Años de nacimiento | Obligatorio |
| `year` | Año en el que se cuenta la edad | Obligatorio |
| `width` | Años de cada grupo | `10` |
| `top` | Desde esta edad van todas juntas. Debe ser múltiplo de `width` | `90` |

Devuelve un factor ordenado. Un nacimiento posterior a `year` da `NA`.

```r
safe_age(c(1931, 1980, 2020, NA), year = 2026)
#> [1] 90+   40-49 0-9   <NA>
#> Levels: 0-9 < 10-19 < 20-29 < 30-39 < 40-49 < 50-59 < 60-69 < 70-79 < 80-89 < 90+
```

### safe_places()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `places` | Tabla con una fila por lugar y una columna por nivel, del más pequeño al más grande | Obligatorio |
| `population` | Población de cada lugar | Obligatorio |
| `min` | Población mínima para publicar un lugar | `20000` |

El valor 20.000 es el que usa el método Safe Harbor de HIPAA, en Estados Unidos, para
zonas postales. Comprueba cuál se aplica en tu caso. Devuelve `place` y `level`.

```r
lugares <- data.frame(pueblo = c("A", "B", "C", "D"),
                      region = c("Norte", "Norte", "Norte", "Sur"))
safe_places(lugares, c(90000, 30000, 4000, 50000))
#>   place  level
#> 1     A pueblo
#> 2 Norte region
#> 3 Norte region
#> 4     D pueblo
```

C tiene 4.000 habitantes y se publica como «Norte». B la acompaña: si B
apareciera sola, se podría deducir C por descarte. Para Ecuador puedes tomar
divisiones y población de [pobecu](https://github.com/f-slg/pobecu).

### safe_risk()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `data` | Tabla con **una fila por persona** | Obligatorio |
| `keys` | Columnas que alguien de fuera podría conocer | Obligatorio |
| `k` | Tamaño mínimo aceptable de un grupo; entero de 2 o más | `5` |
| `sensitive` | Columnas que no se deben poder deducir. No pueden estar en `keys` | `NULL` |

Devuelve un objeto `safe_risk`:

| Elemento | Significado |
|---|---|
| `people`, `groups` | Personas y grupos |
| `smallest` | Tamaño del grupo más pequeño |
| `alone`, `below_k` | Personas solas y personas en grupos menores que `k` |
| `highest_risk` | 1 / grupo más pequeño |
| `average_risk` | Grupos / personas |
| `sensitive` | Por columna, el menor número de valores distintos en un grupo (`fewest_values`) y las personas reveladas (`people_revealed`) |
| `group_size` | Tamaño del grupo de cada fila |

```r
gente <- data.frame(sexo = c("F", "F", "F", "M", "M"),
                    edad = c("30-39", "30-39", "30-39", "40-49", "90+"),
                    enfermedad = c("A", "B", "A", "C", "C"))
r <- safe_risk(gente, c("sexo", "edad"), k = 3, sensitive = "enfermedad")
r
#> Re-identification risk by sexo + edad
#>   People:          5 in 3 groups
#>   Smallest group:  1 (highest risk 100.0%)
#>   Average risk:    60.0%
#>   Alone:           2 (40.0%)
#>   Below k = 3:     2 (40.0%)
#>   enfermedad: revealed for 2 people
#> Some groups are too small: group values or use safe_suppress().
r$sensitive
#>       column fewest_values people_revealed
#> 1 enfermedad             1               2
r$group_size
#> [1] 3 3 3 1 1
```

En `keys`, un valor ausente (`NA`) cuenta como un valor más. En `sensitive`, no. `multiple` nombra las columnas
sensibles con varios códigos separados por espacios; por defecto, `diagnoses`.

### safe_suppress()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `data` | Tabla con **una fila por persona** | Obligatorio |
| `keys` | Columnas que alguien de fuera podría conocer. Son las que se protegen | Obligatorio |
| `k` | Tamaño mínimo de un grupo; entero de 2 o más | `5` |
| `keep` | Otras columnas que quieres conservar. **No se protegen ni se miden** | `NULL` |

Vacía los `keys` de las personas en grupos pequeños, empezando por **el último**. Pon al final la
columna que menos necesites. Quien siga en un grupo pequeño se retira.

Devuelve solo las columnas de `keys` y `keep`. Si quedan otras fuera, lo dice con un mensaje.
El atributo `"suppressed"` tiene tres partes:

| Elemento | Contenido |
|---|---|
| `values` | Cuántos valores se vaciaron en cada columna de `keys` |
| `people` | Cuántas personas se retiraron |
| `columns` | Qué columnas quedaron fuera |

```r
gente <- data.frame(sexo = rep(c("F", "M"), c(6, 5)),
                    edad = c(rep("30-39", 5), "90+", rep("40-49", 5)),
                    nacimiento = c(1987:1991, 1931, 1977:1981))
menos <- safe_suppress(gente, c("sexo", "edad"), k = 5)
#> Columns left out: nacimiento. Name them in `keep` only if nobody outside could know them.
nrow(menos)
#> [1] 10
names(menos)
#> [1] "sexo" "edad"
attr(menos, "suppressed")$people
#> [1] 1
attr(menos, "suppressed")$columns
#> [1] "nacimiento"
```

Si ningún grupo puede llegar a `k`, devuelve cero filas. `safe_risk()` da error con
una tabla vacía, así que comprueba antes `nrow()`.

### safe_protocol()

| Argumento | Qué acepta | Por defecto |
|---|---|---|
| `file` | Ruta del documento nuevo. No debe existir | Obligatorio |
| `report` | El informe de `safe_ndjson()` | Obligatorio |
| `risk` | Un resultado de `safe_risk()`, **medido sobre lo que vas a compartir** | Obligatorio |
| `lang` | `"en"` o `"es"` | `"en"` |
| `country` | `"EC"` añade una lista para Ecuador, o `NULL` | `NULL` |

Devuelve la ruta de forma invisible. La lista de Ecuador cita la Resolución
SPDP-SPD-2026-0055-R, leída el 29 de diciembre de 2026. Confirma el texto vigente
con una persona abogada. El resto del documento es general.

## Cómo encaja en la familia de paquetes

```mermaid
flowchart LR
    A["Archivo NDJSON"] --> B["safe_ndjson"]
    K["Clave secreta"] --> B
    B --> C["NDJSON seudonimizado"]
    B --> I["Informe"]
    C --> D["Revision humana"]
    D --> P["safe_people y safe_age"]
    P --> E["Elegir columnas"]
    E --> S["safe_suppress"]
    S --> R["safe_risk"]
    R --> T["Tabla para compartir"]
    I --> Q["safe_protocol"]
    R --> Q
```

| Paquete | Qué hace |
|---|---|
| [fhircore](https://github.com/f-slg/fhircore) | Versiones de FHIR, identidades y referencias |
| [fhirbuild](https://github.com/f-slg/fhirbuild) | Construye recursos FHIR a partir de tablas |
| [fhirviews](https://github.com/f-slg/fhirviews) | Convierte recursos FHIR en tablas |
| [fhiretl](https://github.com/f-slg/fhiretl) | Carga esas tablas en SQLite |
| **fhirsafe** | Seudonimiza y mide el riesgo antes del uso secundario |
| [fhircdm](https://github.com/f-slg/fhircdm) | Vistas previas de modelos de datos comunes, como OMOP |
| [fhirstack](https://github.com/f-slg/fhirstack) | Diagnostica las versiones y prueba los siete juntos |

fhirsafe no depende de los otros seis paquetes.

## Formatos de entrada y salida

**Entrada:** NDJSON en UTF-8, un recurso por línea. El paquete trae un ejemplo:

```r
ejemplo <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")
cat(substr(readLines(ejemplo, encoding = "UTF-8")[2], 1, 230), "\n")
#> {"resourceType":"Encounter","id":"demo-e1","status":"finished","class":{"system":"http://terminology.hl7.org/CodeSystem/v3-ActCode","code":"AMB"},"subject":{"reference":"Patient/demo-p1","display":"Persona Ejemplo"},"period":{"sta
```

**Salida:** otro NDJSON con los campos permitidos, aquí en el mismo orden de líneas (por defecto, al azar):

```r
salida <- tempfile(fileext = ".ndjson")
informe <- safe_ndjson(ejemplo, salida, clave, shuffle = FALSE)
cat(readLines(salida)[2], "\n")
#> {"resourceType":"Encounter","id":"bbbcce1275bab56445abbc7ad068ffab55f62bb5","status":"finished","class":{"system":"http://terminology.hl7.org/CodeSystem/v3-ActCode","code":"AMB"},"subject":{"reference":"Patient/d100add0fcc2549413209edd52077d4009912667"},"period":{"start":"2026-01","end":"2026-01"}}
informe
#>    action                            path n
#> 1 removed       Encounter.subject.display 1
#> 2 removed Observation.code.coding.display 1
#> 3 removed           Observation.note.text 1
#> 4 removed            Patient.address.city 1
#> 5 removed            Patient.address.line 1
#> 6 removed              Patient.identifier 1
#> 7 removed                    Patient.name 1
#> 8 removed                 Patient.telecom 1
unlink(salida)
```

El nombre que estaba en `subject.display` desapareció y la consulta sigue
enlazada con su paciente mediante el seudónimo.

**Otros resultados:** tablas de R (`data.frame`), un protocolo en Markdown y un archivo de
clave con una línea de 64 caracteres hexadecimales. Trata la clave como una contraseña.

## Errores frecuentes

Los mensajes están en inglés, tal como salen en R.

| Mensaje | Causa | Solución |
|---|---|---|
| `The key file does not exist. Use create = TRUE to make a new key.` | La ruta no existe | Revisa la ruta. Usa `create = TRUE` solo la primera vez: una clave nueva da otros seudónimos |
| `The key file does not contain a fhirsafe key.` | El archivo es otro o está dañado | Recupera la copia de la clave |
| `` `key` must come from safe_key(). `` | Pasaste un texto como clave | Usa `safe_key()` |
| `` `output` already exists; it is not replaced. `` | El archivo de salida ya existe | Elige otro nombre o borra el anterior tú |
| `Line 2: Unsupported or missing resourceType. See safe_policy().` | La línea 2 tiene un tipo no admitido, como `Bundle` o `Device` | Separa los recursos de un `Bundle`, uno por línea, y retira los tipos no admitidos |
| `The input is not one JSON object.` | JSON incompleto, una lista o caracteres no permitidos | Valida el JSON en el origen |
| `The input repeats an element.` | Un mismo nombre aparece dos veces en un objeto | Corrige el origen: no se sabe cuál es el válido |
| `Patient has an invalid id.` | El `id` tiene espacios u otros caracteres no permitidos, o pasa de 64 | Corrige el `id` y sus referencias |
| `Patient has a modifierExtension or implicitRules, which can change its meaning. Review it first.` | Esos campos pueden cambiar el sentido del recurso | Que una persona lo revise y lo resuelva en el origen |
| `Line 1 is not UTF-8.` | El archivo usa otra codificación, como Latin-1 | Conviértelo a UTF-8 |
| `The file has no Patient resources.` | `safe_people()` no encontró pacientes | Incluye los `Patient` en el mismo archivo |
| `A Patient appears more than once.` | Hay pacientes repetidos | Deja un recurso por paciente |
| `` `keys` must name columns of `data` unambiguously. `` | Una columna no existe, o su nombre está repetido | Compara con `names(data)` |
| `` `keep` must name columns of `data` unambiguously. `` | Una columna de `keep` no existe o está repetida | Compara con `names(data)` |
| `` Columns left out: birth_year. Name them in `keep` only if nobody outside could know them. `` | Es un aviso, no un error: `safe_suppress()` dejó columnas fuera | Normalmente no hagas nada. Usa `keep` solo si la columna hace falta y nadie de fuera puede conocerla |
| `` `data` must be a data frame with rows. `` | La tabla está vacía, por ejemplo tras una supresión | Comprueba `nrow()`; agrupa más o baja el detalle |
| `No rules for: PE. Included: AR, BR, CL, EC, ES, FR, GB, MX, US. Use safe_rule() to add one.` | No hay reglas para ese país | Crea la tuya con `safe_rule()` |
| `` `top` must be a multiple of `width`. `` | Por ejemplo, `width = 7` con `top = 90` | Usa valores compatibles, como 5 y 90 |
| `` `report` must come from safe_ndjson(). `` | Pasaste otra tabla | Guarda el resultado: `informe <- safe_ndjson(...)` |

## Preguntas frecuentes

**¿El resultado es anónimo?** No. Está seudonimizado. Un diagnóstico raro, una
fecha o un lugar pequeño pueden bastar para reconocer a alguien.

**¿Puedo compartir el archivo NDJSON protegido?** `safe_suppress()` protege las
columnas elegidas de una tabla, no ese archivo. Su riesgo hay que valorarlo aparte.
En esta versión, no lo uses con datos reales.

**`safe_suppress()` ya no devuelve el diagnóstico. ¿Por qué?** Porque solo devuelve `keys`. Pídelo con
`keep = "diagnoses"` y revisa después si el grupo lo revela.

**¿Puedo poner el año de nacimiento en `keep`?** Mejor no. Junto a un grupo de edad ya protegido puede dejar
sola a cada persona.

**El informe salió vacío. ¿Está todo bien?** No necesariamente. Varios fallos no
dejan aviso. [Revisa los valores a mano](#cómo-revisar-el-resultado-a-mano).

**¿Qué pasa si pierdo la clave?** No podrás generar los mismos seudónimos. Las entregas
nuevas no se podrán unir con las anteriores.

**¿Se puede recuperar la identidad a partir del código?** El código no se invierte,
pero quien tenga la clave puede calcular el seudónimo de una identidad conocida y buscarlo.

**¿Qué valor de `k` elijo?** El paquete no lo decide. `5` es solo el valor por defecto. Depende
del riesgo, del destinatario y de las normas que se apliquen. Justifícalo en el protocolo.

**¿Mi país no está en la lista?** Casi todo funciona igual. Añade el documento de identidad con `safe_rule()`.

**¿Envía datos a internet?** No. Trabaja con archivos locales y no contacta con ningún servidor.

**¿Sirve para R5 o para FHIR en XML?** No. Solo R4 en JSON.

## Seguridad, privacidad y límites

- **Sin datos reales** mientras no haya una revisión independiente. Lee los [fallos conocidos](#fallos-conocidos).
- **No encuentra nombres, direcciones ni fechas dentro de un texto.** Con
  `text = "mask"`, una persona debe leer el resultado.
- La descripción de los códigos (`Coding.display`) se quita. Con `text = "mask"` se conserva con los números que reconoce
  `safe_text()` ocultos: si tu sistema escribe nombres ahí, se quedarán. La de las referencias se quita siempre.
- El riesgo se mide solo con los datos que eliges y supone que el atacante sabe
  que la persona está ahí. Olvidar uno da una falsa tranquilidad. No cubre
  textos, cruces con otras fuentes ni entregas repetidas.
- Una provincia o región entera puede tener poca gente.
- Quien tenga la clave puede comprobar si una identidad conocida está en los datos.
- Se quitan las referencias con dirección web completa, con `urn:uuid` o hacia recursos
  contenidos. También las que declaran un tipo distinto del recurso al que apuntan.
- No valida que los recursos cumplan FHIR ni que tengan sentido clínico.
- No sustituye la asesoría legal ni la decisión de un comité.

Para informar de una vulnerabilidad, sigue [SECURITY.md](SECURITY.md). Usa solo datos ficticios.

## Estado y evidencia

| | |
|---|---|
| Versión | 0.1.0.9000, en desarrollo (código del commit `0f70acf`) |
| CRAN | No está |
| Uso con datos reales | No recomendado |
| Pruebas | `testthat`, con datos ficticios |
| Comparaciones | sdcMicro (riesgo) y python-stdnum (dígitos verificadores) |

El detalle está en [evidence/EVIDENCIA.md](https://github.com/f-slg/fhirsafe/blob/main/evidence/EVIDENCIA.md): comparaciones,
resumen de la auditoría y qué falta por comprobar. Los cambios están en [NEWS.md](https://github.com/f-slg/fhirsafe/blob/main/NEWS.md).

## Desarrollo, citas y licencia

Clona el repositorio y, desde la carpeta que lo contiene, ejecuta:

```sh
R CMD build fhirsafe
R CMD check --no-manual fhirsafe_0.1.0.9000.tar.gz
```

Para contribuir, abre una [incidencia](https://github.com/f-slg/fhirsafe/issues) con un
ejemplo mínimo y ficticio. Una corrección debe traer una prueba que falle antes y pase
después. Nunca publiques registros, claves ni credenciales.

Para citarlo, usa `citation("fhirsafe")` e indica el commit y el año. Autor: Ronald Fabricio
Salas Guerrero · [ORCID](https://orcid.org/0000-0001-5077-1522).

Licencia MIT. HL7® y FHIR® son marcas registradas de Health Level Seven
International. Su uso no constituye respaldo de HL7.
