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

# Units of time in one year. Codes of UCUM and the usual words.
per_year <- c(a = 1, year = 1, years = 1, yr = 1, yrs = 1, y = 1, anio = 1, anios = 1, mo = 12, month = 12, months = 12, wk = 52, week = 52,
              weeks = 52, d = 365, day = 365, days = 365, h = 8760, min = 525600)

# Does this quantity give an age above the limit? Without a known unit, years
# are supposed, unless `sure` asks for an explicit unit of years.
too_old <- function(x, max_age, sure = FALSE) {
  if (!is.list(x) || is.null(names(x)) || !is.character(x[["value"]]) || length(x[["value"]]) != 1L) return(FALSE)
  value <- suppressWarnings(as.numeric(sub(mark, "", x[["value"]], fixed = TRUE)))
  units <- unlist(lapply(x[c("code", "unit")], function(u) {
    # UCUM symbols are case sensitive. "A" is not the year symbol "a".
    if (!is.character(u) || length(u) != 1L || identical(u, "A")) return(NULL)
    u <- tolower(u)
    if (u %in% c("a\u00f1o", "a\u00f1os")) "a" else u
  }))
  known <- per_year[units[units %in% names(per_year)]]
  if (sure && !(length(known) && known[[1L]] == 1)) return(FALSE)
  years <- value / if (length(known)) known[[1L]] else 1
  above <- identical(x[["comparator"]], ">") || identical(x[["comparator"]], ">=")
  !is.na(years) && (years > max_age || (above && years >= max_age))
}

# Elements that give the age of a person.
hides_age <- function(name, x, max_age) {
  if (name %in% c("onsetAge", "abatementAge", "performedAge")) return(too_old(x, max_age))
  if (name %in% c("onsetRange", "abatementRange", "performedRange", "valueRange")) {
    # A measurement range can be a laboratory result. Require an explicit
    # unit of years on the endpoint that would trigger age suppression.
    sure <- name == "valueRange"
    return(is.list(x) && (too_old(x[["low"]], max_age, sure) ||
                            too_old(x[["high"]], max_age, sure)))
  }
  name == "valueQuantity" && too_old(x, max_age, sure = TRUE)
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

# Texts that are neither dates, closed codes nor written notes.
right_text <- function(x, name) {
  x <- enc2utf8(x)
  has <- function(pattern) grepl(pattern, x, perl = TRUE)
  # \\p{Z} includes the non-breaking space, which [[:space:]] can miss.
  if (!name %in% c("unit", "state", "country") && has("[\\s\\p{Z}]")) return(FALSE)
  switch(name,
    system = has("^(?i:https?://|urn:)"),
    # Versions and lots always carry some digit; a name does not.
    version = , lotNumber = has("[0-9]"),
    # Two capitalised words are a name, except for temperature scales.
    unit = !has("\\p{Lu}\\p{Ll}+[\\s\\p{Z}]+(?!Celsius|Fahrenheit|Kelvin)\\p{Lu}\\p{Ll}+"),
    # A street or a telephone, not the name of a state.
    state = , country = nchar(x) <= 60L && !has("[0-9]{3,}|[,;@]"),
    type = x %in% c("allergy", "intolerance", target_types) ||
      has("^https?://hl7[.]org/fhir/StructureDefinition/[A-Za-z]+$"),
    code = TRUE,
    FALSE)
}

clean <- function(x, name, path, key, opt, ctx) {
  if (is.null(x)) return(NULL)
  if (hides_age(name, x, opt$max_age)) {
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
    out <- list()
    for (i in seq_along(x)) {
      child <- names(x)[i]
      at <- paste0(path, ".", shown(child))
      allowed <- if (name == "address") child %in% c("state", "country") else
        if (name == "note") child == "text" else
          child %in% nested && !child %in% c("state", "country")
      # A Reference may have only a display or a logical identifier. Its
      # display can be a person's name. Keep only terminology labels.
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
    number <- suppressWarnings(as.numeric(substr(x, 2L, nchar(x))))
    if (!is.na(number) && abs(number) >= 1e8 && number %% 1 == 0) ctx$review(path)
    return(x)
  }
  if (!is.character(x) || length(x) != 1L) {
    ctx$drop(path)
    return(NULL)
  }
  if (name %in% free_text) {
    # Terminology displays are kept, masked. Written text only when asked for.
    if (name != "display" && opt$text == "remove") {
      ctx$drop(path)
      return(NULL)
    }
    y <- safe_text(x, opt$rules)
    if (!identical(y, enc2utf8(x))) ctx$mask(path)
    return(y)
  }
  if (name %in% date_fields) return(coarsen_date(x, opt$dates))
  if (name %in% names(closed_codes)) return(x)
  if (nchar(x) > 250L || !right_text(x, name)) {
    ctx$drop(path)
    return(NULL)
  }
  if (name == "unit" && grepl("\\p{Lu}\\p{Ll}{3,}", enc2utf8(x), perl = TRUE)) ctx$review(path)
  if (name == "code" && grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}", x)) ctx$review(path)
  if (nrow(find_text(enc2utf8(x), opt$rules))) {
    if (name == "code") {
      # Terminology codes can look like a cedula, so a person decides.
      ctx$review(path)
      return(x)
    }
    ctx$drop(path)
    return(NULL)
  }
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

check_options <- function(dates, text, rules, max_age, today) {
  check_rules(rules)
  if (!is.numeric(max_age) || length(max_age) != 1L || is.na(max_age) || max_age < 0) {
    stop("`max_age` must be one number. Use Inf to keep every birth year.", call. = FALSE)
  }
  list(dates = match.arg(dates, c("month", "year", "keep")),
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
#' a literal link. Terminology displays in `coding` and `Encounter.class`
#' are masked and kept. Birth dates are reduced to the year.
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
#' @param text `"remove"` (default) deletes written text; `"mask"` keeps it
#'   after [safe_text()], which does not find names.
#' @param rules Rules from [safe_rules()] to find identity numbers.
#' @param max_age Remove birth years and ages above this limit. For
#'   Observation `valueQuantity` and `valueRange`, including components,
#'   this applies to values explicitly expressed in years. Either endpoint
#'   above the limit in years removes the whole range. A laboratory range
#'   in other units is retained.
#' @param today Date used to work out the age.
#' @return `safe_resource()` gives a JSON string, with the report in the
#'   attribute `"report"`. `safe_ndjson()` gives the report invisibly: a data
#'   frame with the `action`, the element `path` and how many times (`n`).
#'   Reports never contain values. `"review"` marks kept codes and long whole
#'   numbers that look like an identity number: check them by hand.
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
                          rules = safe_rules(), max_age = 89, today = Sys.Date()) {
  check_key(key)
  opt <- check_options(dates, text, rules, max_age, today)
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

#' @rdname safe_resource
#' @export
safe_ndjson <- function(input, output, key, dates = "month", text = "remove",
                          rules = safe_rules(), max_age = 89, today = Sys.Date()) {
  check_key(key)
  opt <- check_options(dates, text, rules, max_age, today)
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
  while (!is.null(line <- next_line(n + 1L))) {
    n <- n + 1L
    if (!nzchar(trimws(line))) next
    resources <- resources + 1L
    res <- tryCatch(write_json(safe_list(parse_json(line, "It"), key, opt, ctx)),
                    error = function(e) stop("Line ", n, ": ", conditionMessage(e), call. = FALSE))
    writeLines(enc2utf8(res), to, sep = "\n", useBytes = TRUE)
  }
  close(to)
  done <- TRUE
  if (!file.rename(part, output)) stop("Could not write `output`.", call. = FALSE)
  invisible(report(ctx, opt, resources))
}
