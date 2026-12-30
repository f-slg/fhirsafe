# Numbers travel as marked strings so that 72.00 is not rewritten as 72.
mark <- "\u0001"

parse_json <- function(txt, where = "The input") {
  bad <- function(...) stop(where, " is not one JSON object.", call. = FALSE)
  txt <- enc2utf8(txt)
  # Validated first: marking must not turn invalid JSON into valid JSON.
  if (!isTRUE(as.vector(jsonlite::validate(txt)))) bad()
  if (grepl("\\\\u0001", txt)) bad()
  num <- "\"(?:[^\"\\\\]|\\\\.)*+\"(*SKIP)(*FAIL)|(-?[0-9]+(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?)"
  txt <- gsub(num, "\"\\\\u0001\\1\"", txt, perl = TRUE)
  # The parser's own message can quote the data, so it is not shown.
  out <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = bad)
  if (!is.list(out) || is.null(names(out))) bad()
  out
}

write_json <- function(x) {
  txt <- as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null"))
  gsub("\"\\\\u0001([-+0-9.eE]+)\"", "\\1", txt)
}

# Element names come from the data too: an unexpected one is not repeated.
shown <- function(name) if (name %in% known) name else "(unknown)"

is_number <- function(x) is.character(x) && length(x) == 1L && startsWith(x, mark)

coarsen_date <- function(x, dates) {
  switch(dates, keep = x, month = substr(x, 1L, 7L), year = substr(x, 1L, 4L))
}

safe_reference <- function(x, key, ctx, path) {
  # Only local references of the form Type/id can be linked again.
  part <- regmatches(x, regexec("^([A-Z][A-Za-z]+)/([A-Za-z0-9.-]{1,64})(/_history/.*)?$", x))[[1L]]
  if (length(part)) return(paste0(part[2L], "/", safe_id(part[2L], part[3L], key)))
  ctx$drop(path)
  NULL
}

clean <- function(x, name, path, key, opt, ctx, parent = "") {
  if (is.null(x)) return(NULL)
  if (is.list(x)) {
    if (is.null(names(x))) {
      out <- lapply(x, clean, name = name, path = path, key = key, opt = opt, ctx = ctx, parent = parent)
      out <- out[!vapply(out, is.null, logical(1))]
      return(if (length(out)) out)
    }
    if ("modifierExtension" %in% names(x)) {
      stop(path, " has a modifierExtension, which can change its meaning. Review it first.", call. = FALSE)
    }
    out <- list()
    for (i in seq_along(x)) {
      child <- names(x)[i]
      at <- paste0(path, ".", shown(child))
      allowed <- if (name == "address") child %in% c("state", "country") else
        if (name == "note") child == "text" else
          child %in% nested && !child %in% c("state", "country")
      if (allowed && child == "display" && "reference" %in% names(x)) allowed <- FALSE
      if (!allowed) {
        ctx$drop(at)
        next
      }
      val <- clean(x[[i]], child, at, key, opt, ctx, parent = name)
      if (!is.null(val)) out[[child]] <- val
    }
    return(if (length(out)) out)
  }
  if (is.logical(x)) return(x)
  if (is_number(x)) {
    # A long whole number can be an identity number typed in the wrong place.
    if (grepl("^.[0-9]{9,}$", x)) ctx$review(path)
    return(x)
  }
  if (!is.character(x) || length(x) != 1L) {
    ctx$drop(path)
    return(NULL)
  }
  if (name == "reference") return(safe_reference(x, key, ctx, path))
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
  as_is <- c("system", "code", "version", "unit")
  if (!name %in% as_is && grepl(date_like, x)) return(coarsen_date(x, opt$dates))
  # Coded values have no spaces; a phrase here is misplaced text.
  phrase <- grepl("[[:space:]]", x) && !name %in% c("unit", "state", "country")
  if (name == "value" || phrase || nchar(x) > 250L) {
    ctx$drop(path)
    return(NULL)
  }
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
  type <- x$resourceType
  if (!is.character(type) || length(type) != 1L || !type %in% names(kept)) {
    stop("Unsupported or missing resourceType. See safe_policy().", call. = FALSE)
  }
  if (any(c("modifierExtension", "implicitRules") %in% names(x))) {
    stop(type, " has a modifierExtension or implicitRules, which can change its meaning. Review it first.",
         call. = FALSE)
  }
  if (anyDuplicated(names(x))) stop(type, " repeats an element.", call. = FALSE)
  out <- list(resourceType = type)
  if (!is.null(x$id)) {
    if (!is.character(x$id) || !grepl("^[A-Za-z0-9.-]{1,64}$", x$id)) {
      stop(type, " has an invalid id.", call. = FALSE)
    }
    out$id <- safe_id(type, x$id, key)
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
#' between resources still work. Birth dates are reduced to the year.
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
#' @param max_age Birth years that give an age above this one are removed,
#'   because few people reach it.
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
  from <- file(input, "r", encoding = "UTF-8")
  to <- file(part, "wb")
  done <- FALSE
  on.exit({
    close(from)
    if (!done) close(to)
    unlink(part)
  })
  ctx <- new_context()
  n <- 0L
  while (length(line <- readLines(from, n = 1L, warn = FALSE))) {
    n <- n + 1L
    if (!nzchar(trimws(line))) next
    res <- tryCatch(write_json(safe_list(parse_json(line, "It"), key, opt, ctx)),
                    error = function(e) stop("Line ", n, ": ", conditionMessage(e), call. = FALSE))
    writeLines(enc2utf8(res), to, sep = "\n", useBytes = TRUE)
  }
  close(to)
  done <- TRUE
  if (!file.rename(part, output)) stop("Could not write `output`.", call. = FALSE)
  invisible(report(ctx, opt, n))
}
