protocol_text <- list(
  en = list(
    title = "Technical protocol for data protection (draft)",
    warning = c("Draft made with the fhirsafe R package. It is not legal advice and does not certify that the data",
                "are anonymous. A responsible person must complete, review and sign it."),
    todo = "[TO COMPLETE]", yes = "yes", no = "**no**", none = "none",
    s1 = "Purpose and responsible parties",
    q1 = c("Institution responsible for the data", "Other institutions taking part", "Purpose", "Legal basis",
           "Source of the data and proof that they were obtained lawfully", "Data protection officer",
           "Who will receive the result and under which conditions"),
    s2 = "Techniques applied", n = "Resources processed", version = "fhirsafe version", dates = "Dates",
    month = "year and month", year = "year only", keep = "complete (higher risk)", text = "Free text",
    remove = "removed", mask = "kept with identity numbers masked (names are not detected: human review needed)",
    age = "Birth years removed for ages above", rules = "Numbers searched for",
    ids = "Identities: pseudonyms made with HMAC-SHA-256 and a secret key. Where the key is kept, who can use it and when it is destroyed",
    s3 = "Elements changed or removed", h3 = c("Action", "Element", "Times"),
    acts = c(removed = "removed", review = "to review", masked = "masked", shortened = "shortened"),
    s4 = "Re-identification risk", keys = "Facts an outsider could know",
    people = "People", groups = "Groups", small = "Smallest group", alone = "People alone in their group",
    below = "People in groups smaller than k", high = "Highest risk", mean = "Average risk",
    reach = "Every group reaches k", hidden = "People whose value of `%s` would be revealed by belonging to a group",
    scope = c("Measured on the facts listed above, supposing that the attacker knows the person is in the data.",
              "It does not cover other facts, free text, links with other data or repeated releases."),
    s5 = "Decision and follow-up",
    q5 = c("Why these facts and this k were chosen", "Remaining risk and why it is acceptable",
           "Security measures and access control", "Date of the next risk review",
           "What will be done if someone can be identified", "Reviewed by, position and date"),
    kind = "Are the data pseudonymized (still personal data) or considered anonymous, and why?"),
  es = list(
    title = "Protocolo t\u00e9cnico de protecci\u00f3n de datos (borrador)",
    warning = c("Borrador hecho con el paquete de R fhirsafe. No es asesor\u00eda legal ni certifica que los datos sean",
                "an\u00f3nimos. Una persona responsable debe completarlo, revisarlo y firmarlo."),
    todo = "[POR COMPLETAR]", yes = "s\u00ed", no = "**no**", none = "ninguno",
    s1 = "Finalidad y responsables",
    q1 = c("Instituci\u00f3n responsable de los datos", "Otras instituciones que participan", "Finalidad",
           "Base legal", "Origen de los datos y constancia de que se obtuvieron leg\u00edtimamente",
           "Delegado o delegada de protecci\u00f3n de datos", "Qui\u00e9n recibir\u00e1 el resultado y en qu\u00e9 condiciones"),
    s2 = "T\u00e9cnicas aplicadas", n = "Recursos procesados", version = "Versi\u00f3n de fhirsafe", dates = "Fechas",
    month = "a\u00f1o y mes", year = "solo el a\u00f1o", keep = "completas (mayor riesgo)", text = "Textos libres",
    remove = "quitados",
    mask = "conservados con los n\u00fameros de identidad ocultos (no se detectan nombres: requiere revisi\u00f3n humana)",
    age = "A\u00f1o de nacimiento quitado a edades mayores de", rules = "N\u00fameros buscados",
    ids = "Identidades: seud\u00f3nimos hechos con HMAC-SHA-256 y una clave secreta. D\u00f3nde se guarda la clave, qui\u00e9n puede usarla y cu\u00e1ndo se destruye",
    s3 = "Elementos cambiados o quitados", h3 = c("Acci\u00f3n", "Elemento", "Veces"),
    acts = c(removed = "quitado", review = "por revisar", masked = "ocultado", shortened = "acortado"),
    s4 = "Riesgo de reidentificaci\u00f3n", keys = "Datos que alguien de fuera podr\u00eda conocer",
    people = "Personas", groups = "Grupos", small = "Grupo m\u00e1s peque\u00f1o", alone = "Personas solas en su grupo",
    below = "Personas en grupos menores que k", high = "Riesgo m\u00e1s alto", mean = "Riesgo promedio",
    reach = "Todos los grupos llegan a k",
    hidden = "Personas cuyo valor de `%s` quedar\u00eda revelado por pertenecer a un grupo",
    scope = c("Medido con los datos indicados arriba, suponiendo que el atacante sabe que la persona est\u00e1 en el conjunto.",
              "No cubre otros datos, textos libres, cruces con otras fuentes ni entregas repetidas."),
    s5 = "Decisi\u00f3n y seguimiento",
    q5 = c("Por qu\u00e9 se eligieron esos datos y ese k", "Riesgo que queda y por qu\u00e9 es aceptable",
           "Medidas de seguridad y control de acceso", "Fecha de la pr\u00f3xima evaluaci\u00f3n del riesgo",
           "Qu\u00e9 se har\u00e1 si alguien puede ser identificado", "Revisado por, cargo y fecha"),
    kind = "\u00bfLos datos est\u00e1n seudonimizados (siguen siendo personales) o se consideran an\u00f3nimos, y por qu\u00e9?"))

# Country lists. Each one says when it was checked, because rules change.
annexes <- list(EC = c(
  "## Anexo: Ecuador", "",
  paste("Resoluci\u00f3n SPDP-SPD-2026-0055-R, art. 32 a 36, le\u00edda el 29 de diciembre de 2026.",
        "Confirma el texto vigente con una persona abogada."), "",
  paste("- [ ]", c(
    "Protocolo validado por la unidad o responsable de seguridad de la informaci\u00f3n y protecci\u00f3n de datos (art. 32.4).",
    "Riesgo evaluado otra vez al menos cada a\u00f1o, si cambia la finalidad o si aparecen nuevas t\u00e9cnicas de reidentificaci\u00f3n (art. 32.5).",
    "Compromiso de dejar de tratar los datos como an\u00f3nimos si la evaluaci\u00f3n muestra un riesgo real (art. 32.6).",
    "Informe previo favorable de la Autoridad Sanitaria Nacional (art. 33.3 y 34.4).",
    "Solicitud en el SISPDP con firma electr\u00f3nica, con las entidades que participan (art. 34 y 34.1).",
    "Declaraci\u00f3n responsable sobre el origen leg\u00edtimo de los datos (art. 34.2).",
    "Categor\u00edas de datos de salud, finalidad y volumen estimado (art. 34.3, 34.5 y 34.6).",
    "Este protocolo t\u00e9cnico (art. 34.7).",
    "Conjunto de datos sint\u00e9ticos que muestre los m\u00e9todos usados (art. 34.8).",
    "Autorizaci\u00f3n previa de la SPDP antes de tratar los datos como anonimizados (art. 33)."))))

#' Draft of the technical protocol
#'
#' Writes a Markdown document with the settings used, what was changed, the
#' measured risk and the questions that a person must answer. The body serves
#' in any country. For Ecuador it adds, in Spanish, the list of what the data
#' protection authority asks for.
#'
#' It is a draft to help the people responsible. It is not legal advice.
#'
#' @param file Path of the new document. It must not exist.
#' @param report Report returned by [safe_ndjson()].
#' @param risk Result of [safe_risk()], measured on the data to be shared.
#' @param lang `"en"` or `"es"`.
#' @param country Two-letter code of a country with its own list (now only
#'   `"EC"`), or `NULL`.
#' @return The path, invisibly.
#' @examples
#' input <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")
#' safe <- tempfile(fileext = ".ndjson")
#' report <- safe_ndjson(input, safe, safe_key())
#' risk <- safe_risk(safe_people(safe), c("gender", "birth_year"))
#' draft <- tempfile(fileext = ".md")
#' safe_protocol(draft, report, risk)
#' cat(head(readLines(draft), 12), sep = "\n")
#' unlink(c(safe, draft))
#' @export
safe_protocol <- function(file, report, risk, lang = c("en", "es"), country = NULL) {
  t <- protocol_text[[match.arg(lang)]]
  s <- attr(report, "settings")
  if (is.null(s)) stop("`report` must come from safe_ndjson().", call. = FALSE)
  if (!inherits(risk, "safe_risk")) stop("`risk` must come from safe_risk().", call. = FALSE)
  if (!is.null(country) && !(is.character(country) && length(country) == 1L && country %in% names(annexes))) {
    stop("No list for that country. Included: ", paste(names(annexes), collapse = ", "), ".", call. = FALSE)
  }
  if (file.exists(file)) stop("`file` already exists.", call. = FALSE)
  ask <- function(x) paste0("- **", x, ":** ", t$todo)
  say <- function(x, y) paste0("- ", x, ": ", y)
  row <- function(...) paste0("| ", paste(..., sep = " | "), " |")
  act <- ifelse(report$action %in% names(t$acts), t$acts[report$action], report$action)
  hidden <- risk$sensitive
  out <- c(
    paste("#", t$title), "", paste(">", t$warning), "",
    paste("## 1.", t$s1), "", ask(t$q1), "",
    paste("## 2.", t$s2), "",
    say(t$version, s$version), say(t$n, s$resources), say(t$dates, t[[s$dates]]), say(t$text, t[[s$text]]),
    say(t$age, s$max_age), say(t$rules, paste(s$rules, collapse = ", ")), ask(t$ids), "",
    paste("## 3.", t$s3), "",
    if (nrow(report)) c(row(t$h3[1L], t$h3[2L], t$h3[3L]), "|---|---|---:|", row(act, report$path, report$n)) else t$none,
    "", paste("## 4.", t$s4), "",
    say(t$keys, paste0("`", risk$keys, "`", collapse = ", ")), say("k", risk$k), say(t$people, risk$people),
    say(t$groups, risk$groups), say(t$small, risk$smallest), say(t$alone, risk$alone), say(t$below, risk$below_k),
    say(t$high, percent(risk$highest_risk)), say(t$mean, percent(risk$average_risk)),
    say(t$reach, if (risk$smallest >= risk$k) t$yes else t$no),
    if (NROW(hidden)) say(sprintf(t$hidden, hidden$column), hidden$people_revealed),
    "", t$scope, "", paste("## 5.", t$s5), "", paste0("- **", t$kind, "** ", t$todo), ask(t$q5),
    if (!is.null(country)) c("", annexes[[country]]))
  con <- file(file, "w", encoding = "UTF-8")
  on.exit(close(con))
  writeLines(enc2utf8(out), con)
  invisible(file)
}
