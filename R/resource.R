# Numbers travel as marked strings so that 72.00 is not rewritten as 72.
mark <- "\u0001"

# Ignore escaped backslashes and complete UTF-16 surrogate pairs. Some
# decoders silently replace lone surrogates. NUL can truncate strings and
# U+0001 belongs to the number marker above.
invalid_escape <- function(txt) {
  if (!grepl("\\u", txt, fixed = TRUE, useBytes = TRUE)) return(FALSE)
  pattern <- paste0(
    "\\\\\\\\(*SKIP)(*FAIL)|",
    "\\\\u[Dd][89AaBb][0-9A-Fa-f]{2}\\\\u[Dd][C-Fc-f][0-9A-Fa-f]{2}(*SKIP)(*FAIL)|",
    "\\\\u(?:000[01]|[Dd][8-9A-Fa-f][0-9A-Fa-f]{2})")
  grepl(pattern, txt, perl = TRUE, useBytes = TRUE)
}

parse_json <- function(txt, where = "The input") {
  bad <- function(...) stop(where, " is not one JSON object.", call. = FALSE)
  txt <- enc2utf8(txt)
  # Validated first: marking must not turn invalid JSON into valid JSON.
  if (invalid_escape(txt) || !isTRUE(as.vector(jsonlite::validate(txt)))) bad()
  num <- "\"(?:[^\"\\\\]|\\\\.)*+\"(*SKIP)(*FAIL)|(-?[0-9]+(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?)"
  txt <- gsub(num, "\"\\\\u0001\\1\"", txt, perl = TRUE)
  # The parser's own message can quote the data, so it is not shown.
  out <- tryCatch(jsonlite::parse_json(txt, simplifyVector = FALSE), error = bad)
  if (!is.list(out) || is.null(names(out))) bad()
  # Test the decoded names, including those written as Unicode escapes.
  check_names <- function(obj) {
    if (anyDuplicated(names(obj))) stop(where, " repeats an element.", call. = FALSE)
    for (child in obj) if (is.list(child)) check_names(child)
  }
  check_names(out)
  out
}

write_json <- function(x) {
  txt <- as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null"))
  gsub("\"\\\\u0001([-+0-9.eE]+)\"", "\\1", txt)
}

# Element names come from the data too: an unexpected one is not repeated.
shown <- function(name) if (name %in% known) name else "(unknown)"

is_number <- function(x) is.character(x) && length(x) == 1L && startsWith(x, mark)

# readLines() can silently return just the prefix before a NUL byte. Inspect
# the raw bytes of one line before decoding it, even across block boundaries.
ndjson_reader <- function(con) {
  block <- raw()
  start <- pos <- 1L
  ends <- integer()
  function(n) {
    parts <- list()
    repeat {
      if (start > length(block)) {
        block <<- readBin(con, "raw", n = 65536L)
        if (!length(block)) {
          if (!length(parts)) return(NULL)
          break
        }
        ends <<- which(block == as.raw(10L))
        pos <<- 1L
        start <<- 1L
      }
      complete <- pos <= length(ends)
      end <- if (complete) ends[[pos]] else length(block)
      parts[[length(parts) + 1L]] <- block[start:end]
      start <<- end + 1L
      if (complete) {
        pos <<- pos + 1L
        break
      }
    }
    bytes <- do.call(c, parts)
    if (any(bytes == as.raw(0L))) stop("Line ", n, " contains a NUL byte.", call. = FALSE)
    line <- rawToChar(bytes)
    if (n == 1L) line <- sub("^\xef\xbb\xbf", "", line, useBytes = TRUE)
    Encoding(line) <- "UTF-8"
    if (!validUTF8(line)) stop("Line ", n, " is not UTF-8.", call. = FALSE)
    line
  }
}

# Units of time in one year: codes of UCUM and the usual words, without accents.
per_year <- c(a = 1, year = 1, years = 1, yr = 1, yrs = 1, y = 1, yo = 1, ano = 1, anos = 1, anio = 1, anios = 1,
              an = 1, ans = 1, mo = 12, month = 12, months = 12, mes = 12, meses = 12,
              wk = 52, week = 52, weeks = 52, semana = 52, semanas = 52,
              d = 365, day = 365, days = 365, dia = 365, dias = 365,
              h = 8760, hour = 8760, hours = 8760, hora = 8760, horas = 8760, min = 525600)

number_in <- function(x) {
  if (!is_number(x)) return(NA_real_)
  suppressWarnings(as.numeric(substr(x, 2L, nchar(x))))
}

# Units of a quantity, as the number of them in one year. NULL: no unit is
# written. NA: the unit is not one of time.
time_unit <- function(x) {
  units <- Filter(function(u) is.character(u) && length(u) == 1L && nzchar(trimws(u)), x[c("code", "unit")])
  if (!length(units)) return(NULL)
  # UCUM symbols are case sensitive. "A" is not the year symbol "a".
  units <- fold(trimws(unlist(units[!vapply(units, identical, NA, "A")])))
  units <- gsub("\\{[^}]*\\}|[./]+", "", units)
  units <- sub("[ _-]*(?:de edad|de vida|old|of age|cumplid[oa]s|completed)$", "", units)
  known <- per_year[units[units %in% names(per_year)]]
  if (length(known)) known[[1L]] else NA_real_
}

# Does this quantity give an age above the limit? `none` and `other` say if the
# number counts as years when there is no unit, or one that is not of time.
too_old <- function(x, max_age, none = TRUE, other = TRUE) {
  if (!is.list(x) || is.null(names(x))) return(FALSE)
  value <- number_in(x[["value"]])
  unit <- time_unit(x)
  if (is.null(unit)) {
    if (!none) return(FALSE)
    unit <- 1
  } else if (is.na(unit)) {
    if (!other) return(FALSE)
    unit <- 1
  }
  years <- value / unit
  above <- identical(x[["comparator"]], ">") || identical(x[["comparator"]], ">=")
  !is.na(years) && (years > max_age || (above && years >= max_age))
}

# Elements that give the age of a person.
hides_age <- function(name, x, opt) {
  max_age <- opt$max_age
  if (name %in% c("onsetAge", "abatementAge", "performedAge")) return(too_old(x, max_age))
  if (name %in% c("onsetRange", "abatementRange", "performedRange")) {
    return(is.list(x) && (too_old(x[["low"]], max_age) || too_old(x[["high"]], max_age)))
  }
  # Ages to which a reference applies: 18 to 120 says nothing, 90 to 120 does.
  if (name == "age") {
    if (!is.list(x)) return(FALSE)
    return(too_old(x[[if (is.null(x[["low"]])) "high" else "low"]], max_age))
  }
  # A result can be a laboratory figure. It is an age when its unit is one of
  # time, or when the code of the observation says so.
  old <- function(q) too_old(q, max_age, none = opt$age, other = FALSE)
  switch(name,
    valueQuantity = old(x),
    valueRange = is.list(x) && (old(x[["low"]]) || old(x[["high"]])),
    valueRatio = is.list(x) && (old(x[["numerator"]]) || old(x[["denominator"]])),
    valueInteger = opt$age && isTRUE(number_in(x) > max_age),
    valueString = opt$birth || (opt$age && is.character(x) && length(x) == 1L && grepl("[0-9]{2}", x)),
    FALSE)
}

coarsen_date <- function(x, dates) {
  switch(dates, keep = x, month = substr(x, 1L, 7L), year = substr(x, 1L, 4L))
}

# Both pseudonymization and risk grouping must agree on a literal's target.
local_reference <- function(x) {
  if (!is.list(x)) return(NULL)
  literal <- x[["reference"]]
  if (!is.character(literal) || length(literal) != 1L) return(NULL)
  pattern <- "^([A-Z][A-Za-z]+)/([A-Za-z0-9.-]{1,64})(/_history/[A-Za-z0-9.-]{1,64})?$"
  part <- regmatches(literal, regexec(pattern, literal))[[1L]]
  if (!length(part) || !part[[2L]] %in% target_types) return(NULL)
  if ("type" %in% names(x)) {
    type <- x[["type"]]
    if (!is.character(type) || length(type) != 1L ||
        !identical(sub("^https?://hl7[.]org/fhir/StructureDefinition/", "", type),
                   part[[2L]])) return(NULL)
  }
  list(type = part[[2L]], id = part[[3L]])
}

# Is this the kind of value that the element can have? Lists without names are
# arrays: each of their values is checked later.
right_shape <- function(x, name) {
  if (is.list(x)) {
    if (is.null(names(x))) return(TRUE)
    # `period`, `category`, `priority`, `severity` and `onset` are objects in some
    # resources and simple values in others.
    simple <- c(setdiff(free_text, "note"), setdiff(date_fields, "onset"),
                setdiff(number_fields, c("value", "period")),
                setdiff(names(closed_codes), c("category", "priority", "severity")),
                "system", "version", "unit", "lotNumber", "state", "country")
    return(!name %in% simple)
  }
  if (is.logical(x)) return(!name %in% c(free_text, date_fields, names(closed_codes)))
  if (is_number(x)) return(name %in% number_fields)
  if (!is.character(x) || length(x) != 1L) return(FALSE)
  if (name %in% free_text) return(TRUE)
  if (name %in% date_fields) return(grepl(date_like, x))
  if (name %in% names(closed_codes)) return(x %in% closed_codes[[name]])
  name %in% c("system", "code", "version", "unit", "lotNumber", "state", "country", "type")
}

# Texts that are neither dates, closed codes nor written notes. Gives "keep",
# "review" (kept, but a person must look at it) or "drop".
judge_text <- function(x, name, opt) {
  x <- enc2utf8(x)
  has <- function(pattern) grepl(pattern, x, perl = TRUE)
  if (nchar(x) > 250L) return("drop")
  # \\p{Z} includes the non-breaking space, which [[:space:]] can miss.
  if (!name %in% c("unit", "state", "country") && has("[\\s\\p{Z}]")) return("drop")
  # An identity number is not accepted even when it is in `allow`.
  number <- nrow(find_text(x, opt$rules)) > 0L
  if (number && name != "code") return("drop")
  allowed <- x %in% opt$allow
  switch(name,
    system = if (!has("^(?i:https?://|urn:)")) "drop" else
      if (allowed || known_system(x)) "keep" else "review",
    # Versions and lots carry some digit and no words. A lot is not a date, and
    # one of only digits can be an identity number.
    version = , lotNumber = if (allowed || has(snomed_edition)) "keep" else
      if (!has("[0-9]") || has("\\p{L}{4}|\\p{Lu}\\p{Ll}{2}") || (name == "lotNumber" && has(written_date))) "drop" else
        if (has("^[0-9]{6,}$") && !(name == "version" && has("^20[0-9]{6}$"))) "review" else "keep",
    unit = judge_unit(x, allowed),
    state = , country = if (nchar(x) > 60L || has("[0-9]{3,}|[,;@]")) "drop" else
      if (allowed || (if (name == "state") fold(x) %in% known_states else known_country(x))) "keep" else "review",
    type = if (x %in% c("allergy", "intolerance", target_types) ||
      has("^https?://hl7[.]org/fhir/StructureDefinition/[A-Za-z]+$")) "keep" else "drop",
    code = judge_code(x, allowed, number, opt),
    "drop")
}

written_date <- "^(?:19|20)[0-9]{2}[-/][0-9]{1,2}(?:[-/][0-9]{1,2})?|^[0-9]{1,2}[-/][0-9]{1,2}[-/](?:19|20)[0-9]{2}"

judge_unit <- function(x, allowed) {
  if (grepl(written_date, x, perl = TRUE)) return("drop")
  if (allowed || known_unit(x)) return("keep")
  # Two capitalised words are a name.
  if (grepl("\\p{Lu}\\p{Ll}+[\\s\\p{Z}]+\\p{Lu}\\p{Ll}+", x, perl = TRUE)) "drop" else "review"
}

judge_code <- function(x, allowed, number, opt) {
  has <- function(pattern) grepl(pattern, x, perl = TRUE)
  if (has(written_date)) return("drop")
  # Outside a Coding, the code is the one of a unit.
  system <- if (opt$within %in% c("coding", "class")) opt$beside[["system"]] else ucum_system
  if (identical(system, ucum_system)) return(if (number) "drop" else judge_unit(x, allowed))
  if (is.character(system) && length(system) == 1L) {
    if (system %in% names(code_lists)) return(if (allowed || x %in% code_lists[[system]]) "keep" else "drop")
    pattern <- pattern_of(system)
    if (!is.null(pattern)) {
      if (!has(pattern)) return(if (allowed && !number) "keep" else "drop")
      # Terminology codes can look like an identity number, so a person decides.
      wrong <- identical(pattern, code_patterns[["http://snomed.info/sct"]]) && !snomed_digit(x)
      return(if (number || wrong) "review" else "keep")
    }
    if (system %in% opt$allow) allowed <- TRUE
  }
  if (number) return("review")
  if (allowed) return("keep")
  # A local code: a name or an identity number can be written here.
  if (has("\\p{Lu}\\p{Ll}{2}")) return("drop")
  if (has("\\p{L}{3}|[0-9]{5}")) "review" else "keep"
}

clean <- function(x, name, path, key, opt, ctx) {
  if (is.null(x)) return(NULL)
  # The code of an observation, or of each component, tells what its result is.
  if (name == "component" && is.list(x) && !is.null(names(x))) {
    opt$age <- about_age(x[["code"]])
    opt$birth <- about_birth(x[["code"]])
  }
  # A birth date written as a result leaves as the one of the patient: the year.
  if (opt$birth && name %in% c("valueDateTime", "valuePeriod")) opt$dates <- "year"
  if (hides_age(name, x, opt)) {
    ctx$drop(path)
    return(NULL)
  }
  # The element decides what may be inside, not the value: an object or a number
  # in the place of a text would otherwise escape the rules for texts.
  if (!right_shape(x, name)) {
    ctx$drop(path)
    return(NULL)
  }
  if (is.list(x)) {
    if (is.null(names(x))) {
      out <- lapply(x, clean, name = name, path = path, key = key, opt = opt, ctx = ctx)
      out <- out[!vapply(out, is.null, logical(1))]
      return(if (length(out)) out)
    }
    if ("modifierExtension" %in% names(x)) {
      stop(path, " has a modifierExtension, which can change its meaning. Review it first.", call. = FALSE)
    }
    link <- if ("reference" %in% names(x)) local_reference(x)
    # What each value has beside it says how to read it.
    opt$within <- name
    opt$beside <- x
    out <- list()
    for (i in seq_along(x)) {
      child <- names(x)[i]
      at <- paste0(path, ".", shown(child))
      allowed <- if (name == "address") child %in% c("state", "country") else
        if (name == "note") child == "text" else
          child %in% nested && !child %in% c("state", "country")
      # A Reference may have only a display or a logical identifier. Its
      # display can be a person's name. Only terminology labels can stay.
      if (child == "display") {
        allowed <- allowed && name %in% c("coding", "class") &&
          !any(c("reference", "identifier") %in% names(x))
      }
      if (child == "reference" && is.null(link)) allowed <- FALSE
      # A type alone cannot point to a resource. Leave non-reference
      # fields such as Encounter.participant.type unchanged.
      if (child == "type" && is.null(link) &&
          (any(c("reference", "identifier", "display") %in% names(x)) ||
             (length(x) == 1L && !is.list(x[[i]])))) allowed <- FALSE
      if (!allowed) {
        ctx$drop(at)
        next
      }
      val <- if (child == "reference") {
        paste0(link$type, "/", safe_id(link$type, link$id, key))
      } else clean(x[[i]], child, at, key, opt, ctx)
      if (!is.null(val)) out[[child]] <- val
    }
    return(if (length(out)) out)
  }
  if (is.logical(x)) return(x)
  if (is_number(x)) {
    # A long whole number can be an identity number typed in the wrong place,
    # also when it is written as 1710034065.0, 1.710034065e9 or with a sign.
    # A count with its unit, such as 250000 per uL, can be a little longer.
    number <- number_in(x)
    bare <- !any(c("unit", "code") %in% names(opt$beside))
    if (!is.na(number)) {
      long <- abs(number) >= (if (bare) 1e5 else 1e6) && number %% 1 == 0
      age <- name %in% c("value", "valueInteger") && number > opt$max_age && number <= 130 &&
        (bare || (opt$age && isTRUE(is.na(time_unit(opt$beside)))))
      if (long || age) ctx$review(path)
    }
    return(x)
  }
  if (!is.character(x) || length(x) != 1L) {
    ctx$drop(path)
    return(NULL)
  }
  if (name %in% free_text) {
    # Also the display of a code: nothing tells a term from a name typed there.
    if (opt$text == "remove" && !(name == "display" && x %in% opt$allow && !nrow(find_text(enc2utf8(x), opt$rules)))) {
      ctx$drop(path)
      return(NULL)
    }
    y <- safe_text(x, opt$rules)
    if (!identical(y, enc2utf8(x))) ctx$mask(path)
    return(y)
  }
  if (name %in% date_fields) {
    # Whoever had something more than `max_age` years ago is older than that.
    if (opt$year - as.integer(substr(x, 1L, 4L)) > opt$max_age) {
      ctx$drop(path)
      return(NULL)
    }
    return(coarsen_date(x, opt$dates))
  }
  if (name %in% names(closed_codes)) return(x)
  verdict <- judge_text(x, name, opt)
  if (verdict == "drop") {
    ctx$drop(path)
    return(NULL)
  }
  if (verdict == "review") ctx$review(path)
  x
}

new_context <- function() {
  removed <- masked <- review <- character()
  list(drop = function(p) removed <<- c(removed, p),
       mask = function(p) masked <<- c(masked, p),
       review = function(p) review <<- c(review, p),
       get = function() list(removed = removed, masked = masked, review = review))
}

safe_list <- function(x, key, opt, ctx) {
  type <- x[["resourceType"]]
  if (!is.character(type) || length(type) != 1L || !type %in% names(kept)) {
    stop("Unsupported or missing resourceType. See safe_policy().", call. = FALSE)
  }
  if (any(c("modifierExtension", "implicitRules") %in% names(x))) {
    stop(type, " has a modifierExtension or implicitRules, which can change its meaning. Review it first.",
         call. = FALSE)
  }
  out <- list(resourceType = type)
  opt$beside <- list()
  opt$within <- ""
  opt$age <- type == "Observation" && about_age(x[["code"]])
  opt$birth <- type == "Observation" && about_birth(x[["code"]])
  # `x$id` would also match `identifier`.
  id <- x[["id"]]
  if (!is.null(id)) {
    if (!is.character(id) || length(id) != 1L || !grepl("^[A-Za-z0-9.-]{1,64}$", id)) {
      stop(type, " has an invalid id.", call. = FALSE)
    }
    out$id <- safe_id(type, id, key)
  }
  for (name in setdiff(names(x), c("resourceType", "id"))) {
    path <- paste0(type, ".", shown(name))
    if (!name %in% kept[[type]]) {
      ctx$drop(path)
      next
    }
    val <- x[[name]]
    if (name == "birthDate") {
      if (is.character(val) && length(val) == 1L && grepl(date_like, val)) {
        year <- substr(val, 1L, 4L)
        if (opt$year - as.integer(year) > opt$max_age) ctx$drop(path) else out$birthDate <- year
      } else {
        ctx$drop(path)
      }
      next
    }
    # `recorded` and similar elements accept partial dates in R4 (dateTime).
    val <- clean(val, name, path, key, opt, ctx)
    if (!is.null(val)) out[[name]] <- val
  }
  out
}

check_options <- function(dates, text, rules, max_age, today, allow) {
  check_rules(rules)
  if (!is.numeric(max_age) || length(max_age) != 1L || is.na(max_age) || max_age < 0) {
    stop("`max_age` must be one number. Use Inf to keep every birth year.", call. = FALSE)
  }
  if (!is.character(allow) || anyNA(allow)) stop("`allow` must be character.", call. = FALSE)
  list(allow = enc2utf8(allow), dates = match.arg(dates, c("month", "year", "keep")),
       text = match.arg(text, c("remove", "mask")),
       rules = rules, max_age = max_age, year = as.integer(format(as.Date(today), "%Y")))
}

#' Pseudonymize FHIR R4 resources
#'
#' `safe_resource()` treats one resource as JSON text. `safe_ndjson()` treats a
#' newline-delimited JSON file, one resource per line, and writes a new file.
#'
#' Only the elements in [safe_policy()] are kept: names, identifiers,
#' telephones, photographs, contacts, narrative, extensions, contained
#' resources and any unknown element are removed. Of an address, only state and
#' country stay (if your country has states with few people, see
#' [safe_places()]). Ids and local references become keyed pseudonyms, so links
#' between resources still work. An explicit `Reference.type` must agree
#' with the local target. A resource name or the corresponding HL7
#' StructureDefinition URL (HTTP or HTTPS) is accepted. A contradictory
#' link and its type are removed. Reference displays are removed even without
#' a literal link. Birth dates are reduced to the year, also when they
#' are the result of an observation, and dates more than `max_age` years old
#' are removed.
#'
#' Values that can be checked are kept: codes of the HL7 lists, codes written
#' as LOINC, SNOMED CT, ICD, ATC, CVX, RxNorm and NDC write them, usual units,
#' country codes and the provinces of Ecuador. A value that cannot be checked
#' (a local code, another `system`, another state or unit) is kept and marked
#' `"review"`, or removed when it looks like a name or a date. Once a person has
#' looked at it, put it in `allow`.
#'
#' Repeated JSON names at any depth, NUL, the reserved U+0001 character,
#' unpaired UTF-16 surrogate escapes and invalid UTF-8 in NDJSON stop
#' processing. An error leaves no partial output file.
#'
#' The result is **pseudonymized, not anonymous**: rare diagnoses, dates and
#' places can still single out a person. Check the risk and the applicable law
#' before sharing it.
#'
#' @param json One resource, as a JSON string.
#' @param input Path of the source NDJSON file.
#' @param output Path of the new file. An existing file is never replaced.
#' @param key A key from [safe_key()].
#' @param dates `"month"` (default) or `"year"` shorten every date; `"keep"`
#'   leaves them as they are.
#' @param text `"remove"` (default) deletes written text, including the display
#'   of each code; `"mask"` keeps it after [safe_text()], which does not find
#'   names.
#' @param rules Rules from [safe_rules()] to find identity numbers.
#' @param max_age Remove birth years and ages above this limit. The result of
#'   an Observation counts as an age when its unit is one of time (years,
#'   months, days...) or when the code of the observation, or of the component,
#'   says that it is an age. Without either, a whole number between the limit
#'   and 130 is kept and marked `"review"`.
#' @param today Date used to work out the age.
#' @param allow Exact values that a person has checked: local codes, `system`,
#'   units, states, countries, versions, lots or displays. A `system` also
#'   accepts its codes. Identity numbers are never accepted.
#' @param shuffle Write the lines in a random order, so that two deliveries
#'   cannot be joined by the position of each line.
#' @return `safe_resource()` gives a JSON string, with the report in the
#'   attribute `"report"`. `safe_ndjson()` gives the report invisibly: a data
#'   frame with the `action`, the element `path` and how many times (`n`).
#'   Reports never contain values. `"review"` marks what was kept and nobody
#'   could check, or looks like an identity number or an age: look at it by hand.
#' @examples
#' key <- safe_key()
#' patient <- '{"resourceType":"Patient","id":"demo-p1","gender":"female",
#'   "name":[{"family":"Ejemplo"}],"birthDate":"1980-05-03"}'
#' safe_resource(patient, key)
#'
#' input <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")
#' output <- tempfile(fileext = ".ndjson")
#' safe_ndjson(input, output, key)
#' readLines(output)
#' unlink(output)
#' @export
safe_resource <- function(json, key, dates = "month", text = "remove",
                          rules = safe_rules(), max_age = 89, today = Sys.Date(),
                          allow = character()) {
  check_key(key)
  opt <- check_options(dates, text, rules, max_age, today, allow)
  if (!is.character(json) || length(json) != 1L || is.na(json)) {
    stop("`json` must be one string.", call. = FALSE)
  }
  ctx <- new_context()
  out <- write_json(safe_list(parse_json(json), key, opt, ctx))
  structure(out, report = report(ctx, opt), class = "safe_json")
}

#' @export
print.safe_json <- function(x, ...) {
  cat(x, "\n", sep = "")
  invisible(x)
}

report <- function(ctx, opt, n = 1L) {
  g <- ctx$get()
  rows <- lapply(names(g), function(a) {
    if (!length(g[[a]])) return(NULL)
    n <- table(g[[a]])
    data.frame(action = a, path = names(n), n = as.integer(n))
  })
  out <- do.call(rbind, rows)
  if (is.null(out)) out <- data.frame(action = character(), path = character(), n = integer())
  attr(out, "settings") <- list(
    resources = n, dates = opt$dates, text = opt$text, max_age = opt$max_age,
    rules = unique(vapply(opt$rules, `[[`, "", "type")),
    version = as.character(utils::packageVersion("fhirsafe")))
  out
}

# Writes the lines of a file again in a random order, one at a time in memory.
# It does not touch the random seed of the session.
shuffle_lines <- function(path, sizes) {
  other <- paste0(path, "-order")
  from <- file(path, "rb")
  to <- file(other, "wb")
  open <- TRUE
  on.exit({
    if (open) {
      close(from)
      close(to)
    }
    unlink(other)
  })
  starts <- cumsum(c(0, sizes))[seq_along(sizes)]
  for (i in order(openssl::rand_num(length(sizes)))) {
    seek(from, starts[i])
    writeBin(readBin(from, "raw", sizes[i]), to)
  }
  close(from)
  close(to)
  open <- FALSE
  if (!file.rename(other, path)) stop("Could not write `output`.", call. = FALSE)
}

# A link fails when `output` exists, so a file made meanwhile by another program
# is not lost. Some file systems have no links: there, look again and rename.
publish <- function(part, output) {
  if (suppressWarnings(file.link(part, output))) return(invisible())
  if (file.exists(output)) stop("`output` already exists; it is not replaced.", call. = FALSE)
  if (!file.rename(part, output)) stop("Could not write `output`.", call. = FALSE)
}

#' @rdname safe_resource
#' @export
safe_ndjson <- function(input, output, key, dates = "month", text = "remove",
                          rules = safe_rules(), max_age = 89, today = Sys.Date(),
                          allow = character(), shuffle = TRUE) {
  check_key(key)
  if (!is.logical(shuffle) || length(shuffle) != 1L || is.na(shuffle)) stop("`shuffle` must be TRUE or FALSE.", call. = FALSE)
  opt <- check_options(dates, text, rules, max_age, today, allow)
  if (!file.exists(input)) stop("`input` does not exist.", call. = FALSE)
  if (file.exists(output)) stop("`output` already exists; it is not replaced.", call. = FALSE)
  part <- tempfile("fhirsafe-", tmpdir = dirname(output))
  from <- file(input, "rb")
  next_line <- ndjson_reader(from)
  to <- file(part, "wb")
  done <- FALSE
  on.exit({
    close(from)
    if (!done) close(to)
    unlink(part)
  })
  ctx <- new_context()
  n <- resources <- 0L
  sizes <- numeric()
  while (!is.null(line <- next_line(n + 1L))) {
    n <- n + 1L
    if (!nzchar(trimws(line))) next
    resources <- resources + 1L
    res <- tryCatch(write_json(safe_list(parse_json(line, "It"), key, opt, ctx)),
                    error = function(e) stop("Line ", n, ": ", conditionMessage(e), call. = FALSE))
    res <- enc2utf8(res)
    sizes[[resources]] <- nchar(res, "bytes") + 1
    writeLines(res, to, sep = "\n", useBytes = TRUE)
  }
  close(to)
  done <- TRUE
  # Two deliveries in the order of the source could be joined line by line.
  if (shuffle && resources > 1L) shuffle_lines(part, sizes)
  publish(part, output)
  invisible(report(ctx, opt, resources))
}
