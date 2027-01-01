# Dates that describe an event in each supported resource. An observation
# result can itself be a date or period unrelated to the event's timing.
event_fields <- list(
  Patient = "deceasedDateTime",
  Encounter = "period",
  Observation = c("effectiveDateTime", "effectivePeriod"),
  DiagnosticReport = c("effectiveDateTime", "effectivePeriod"),
  Condition = c("onsetDateTime", "onsetPeriod", "abatementDateTime", "abatementPeriod", "recordedDate"),
  Procedure = c("performedDateTime", "performedPeriod"),
  Immunization = "occurrenceDateTime",
  MedicationRequest = "authoredOn",
  AllergyIntolerance = c("onsetDateTime", "onsetPeriod", "recordedDate", "lastOccurrence")
)

event_month <- function(resource) {
  type <- resource[["resourceType"]]
  if (!is.character(type) || length(type) != 1L) return(NULL)
  month <- function(x) {
    if (is.character(x) && length(x) == 1L && grepl(date_like, x)) substr(x, 1L, 7L)
  }
  fields <- intersect(event_fields[[type]], names(resource))
  dates <- unlist(lapply(fields, function(field) {
    x <- resource[[field]]
    if (field == "period" || endsWith(field, "Period")) {
      if (is.list(x)) c(month(x[["start"]]), month(x[["end"]]))
    } else month(x)
  }), use.names = FALSE)
  if (length(dates)) min(dates)
}

#' One row per person from a protected file
#'
#' Reads the output of [safe_ndjson()] and gathers what could single out each
#' patient: sex, birth year, states and countries of every address, whether and
#' when they died, marital status, organization, practitioners, month of the
#' first event and diagnosis codes. Several values are joined with ` | `.
#'
#' @param file Path of a protected NDJSON file.
#' @return Data frame with one row per Patient resource. `diagnoses` joins the
#'   distinct codes of the Condition resources, in order. `first_month`
#'   gives the earliest retained event month, the year alone when that is
#'   the available precision, or `NA` when no event date is available.
#'
#' @details A local link must point to a Patient and agree with any declared
#'   type. Dates come from encounter periods, observation and report
#'   effective dates or periods, condition onset, abatement and recording,
#'   procedure dates or periods, immunization occurrence, prescription
#'   authorship and allergy onset, recording or last occurrence. A date or
#'   period stored as the result of an observation is excluded.
#' @examples
#' input <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")
#' output <- tempfile(fileext = ".ndjson")
#' safe_ndjson(input, output, safe_key())
#' safe_people(output)[-1]
#' unlink(output)
#' @export
safe_people <- function(file) {
  if (!file.exists(file)) stop("`file` does not exist.", call. = FALSE)
  one <- function(x) if (is.null(x)) NA_character_ else as.character(x)
  # Everything that the file says of a person, not only the first value.
  join <- function(x) {
    x <- sort(unique(as.character(unlist(x))), method = "radix")
    if (length(x)) paste(x, collapse = " | ") else NA_character_
  }
  places <- function(r, field) join(lapply(r[["address"]], function(a) a[[field]]))
  codes_of <- function(concepts) join(lapply(concepts, function(x) lapply(x[["coding"]], function(k) k[["code"]])))
  links <- function(x) join(lapply(x, function(l) {
    to <- local_reference(l)
    if (!is.null(to)) paste0(to$type, "/", to$id)
  }))
  people <- events <- codes <- list()
  con <- file(file, "rb")
  on.exit(close(con))
  next_line <- ndjson_reader(con)
  n <- 0L
  while (!is.null(line <- next_line(n + 1L))) {
    n <- n + 1L
    if (!nzchar(trimws(line))) next
    r <- parse_json(line, paste("Line", n))
    if (identical(r[["resourceType"]], "Patient")) {
      if (is.null(r[["id"]])) stop("Line ", n, ": a Patient has no id.", call. = FALSE)
      dead <- !is.null(r$deceasedDateTime) || isTRUE(r$deceasedBoolean)
      people[[length(people) + 1L]] <- data.frame(
        patient = paste0("Patient/", r[["id"]]), gender = one(r$gender),
        birth_year = suppressWarnings(as.integer(substr(one(r$birthDate), 1L, 4L))),
        state = places(r, "state"), deceased = dead, country = places(r, "country"),
        deceased_month = one(event_month(list(resourceType = "Patient", deceasedDateTime = r[["deceasedDateTime"]]))),
        marital_status = codes_of(list(r[["maritalStatus"]])),
        organization = links(list(r[["managingOrganization"]])),
        practitioner = links(r[["generalPractitioner"]]))
      next
    }
    target <- if (is.null(r[["subject"]])) r[["patient"]] else r[["subject"]]
    link <- local_reference(target)
    if (is.null(link) || link$type != "Patient") next
    who <- paste0("Patient/", link$id)
    month <- event_month(r)
    if (length(month)) events[[length(events) + 1L]] <- c(who, month)
    if (identical(r[["resourceType"]], "Condition")) {
      for (k in r$code$coding) if (!is.null(k$code)) codes[[length(codes) + 1L]] <- c(who, k$code)
    }
  }
  if (!length(people)) stop("The file has no Patient resources.", call. = FALSE)
  out <- do.call(rbind, people)
  if (anyDuplicated(out$patient)) stop("A Patient appears more than once.", call. = FALSE)
  gather <- function(pairs, f) {
    if (!length(pairs)) return(rep(NA_character_, nrow(out)))
    m <- do.call(rbind, pairs)
    unname(tapply(m[, 2L], factor(m[, 1L], levels = out$patient), f))
  }
  out$first_month <- as.character(gather(events, min))
  out$diagnoses <- as.character(gather(codes, function(x) paste(sort(unique(x)), collapse = " ")))
  out
}

check_columns <- function(data, columns, arg) {
  duplicate <- names(data)[duplicated(names(data))]
  if (!is.character(columns) || !length(columns) || anyNA(columns) || any(!nzchar(columns)) ||
      anyDuplicated(columns) || !all(columns %in% names(data)) || any(columns %in% duplicate)) {
    stop("`", arg, "` must name columns of `data` unambiguously.", call. = FALSE)
  }
  for (column in columns) {
    v <- data[[column]]
    if (!is.atomic(v) || is.raw(v) || !is.null(dim(v)) || length(v) != nrow(data)) {
      stop("Each column in `", arg, "` must contain one comparable value per person.", call. = FALSE)
    }
  }
}

check_table <- function(data, keys, k) {
  if (!is.data.frame(data) || !nrow(data)) stop("`data` must be a data frame with rows.", call. = FALSE)
  check_columns(data, keys, "keys")
  if (!is.numeric(k) || length(k) != 1L || !is.finite(k) || k < 2 || k %% 1 != 0) {
    stop("`k` must be one whole number, 2 or more.", call. = FALSE)
  }
}

# Number of the group of each row. A missing value counts as one more value.
classes <- function(data, keys) {
  id <- rep(1L, nrow(data))
  for (key in keys) {
    # Formatting a numeric column as text can make distinct people look alike.
    v <- data[[key]]
    v <- match(v, unique(v))
    pair <- (id - 1) * max(v) + v
    id <- match(pair, unique(pair))
  }
  id
}

#' Measure the risk of re-identification
#'
#' Groups the people who share the same `keys` (quasi-identifiers, such as sex,
#' age group and place). Someone alone in a group can be recognised by whoever
#' knows those facts. The highest risk is 1 / smallest group; the average risk
#' is groups / people.
#'
#' It supposes that the attacker knows the person is in the data (the
#' "prosecutor" view), the most careful one. It measures only the `keys` you
#' choose: leaving out something the attacker may know gives false calm. It
#' does not cover free text, links with other data or repeated releases.
#'
#' @param data Data frame with **one row per person**. Each selected column
#'   must have a unique name and one comparable value per row. Use vectors
#'   such as character, numeric, factor or Date. List, matrix and raw columns
#'   are unsupported. Numeric values are compared without formatting them.
#' @param keys Names of the columns that an outsider could know.
#' @param k Smallest group accepted.
#' @param sensitive Names of columns that must not be inferred, such as a
#'   diagnosis. When everybody in a group has the same value, belonging to the
#'   group reveals it. Missing values do not count as a different one.
#' @param multiple Columns of `sensitive` with several codes separated by
#'   spaces, as `diagnoses` of [safe_people()]. One code shared by the whole
#'   group is also revealed, although the other codes are different.
#' @return A `safe_risk` object: a list with `people`, `groups`, `smallest`,
#'   `alone`, `below_k`, `highest_risk`, `average_risk`, `sensitive` (a data
#'   frame) and `group_size`, the size of the group of each row.
#' @references Sweeney L (2002). \doi{10.1142/S0218488502001648}.
#'   Machanavajjhala A et al. (2007). \doi{10.1145/1217299.1217302}.
#' @examples
#' people <- data.frame(sex = c("F", "F", "F", "M", "M"),
#'                      age = c("30-39", "30-39", "30-39", "40-49", "90+"),
#'                      illness = c("A", "B", "A", "C", "C"))
#' safe_risk(people, c("sex", "age"), k = 3, sensitive = "illness")
#' @export
safe_risk <- function(data, keys, k = 5, sensitive = NULL, multiple = intersect("diagnoses", sensitive)) {
  check_table(data, keys, k)
  if (length(sensitive)) check_columns(data, sensitive, "sensitive")
  if (any(sensitive %in% keys)) {
    stop("`sensitive` must name columns of `data` that are not in `keys`.", call. = FALSE)
  }
  if (length(setdiff(multiple, sensitive)) && !missing(multiple)) {
    stop("`multiple` must name columns in `sensitive`.", call. = FALSE)
  }
  id <- classes(data, keys)
  size <- tabulate(id)
  each <- size[id]
  hidden <- lapply(sensitive, function(s) {
    v <- data[[s]]
    # A missing value is not another diagnosis: whoever belongs to a group
    # with B20, B20 and a missing value has B20 or nothing known.
    distinct <- as.vector(tapply(v, id, function(x) max(1L, length(unique(x[!is.na(x)])))))
    if (s %in% multiple) {
      shared <- as.vector(tapply(as.character(v), id, function(x) {
        x <- lapply(strsplit(x[!is.na(x)], " ", fixed = TRUE), unique)
        length(x) > 0L && any(table(unlist(x)) == length(x))
      }))
      distinct[shared] <- 1L
    }
    data.frame(column = s, fewest_values = min(distinct), people_revealed = sum(distinct[id] == 1L))
  })
  structure(list(
    keys = keys, k = k, people = nrow(data), groups = length(size), smallest = min(size),
    alone = sum(each == 1L), below_k = sum(each < k), highest_risk = 1 / min(size),
    average_risk = length(size) / nrow(data), sensitive = do.call(rbind, hidden), group_size = each),
    class = "safe_risk")
}

percent <- function(x) paste0(format(round(100 * x, 1), nsmall = 1, trim = TRUE), "%")

#' @export
print.safe_risk <- function(x, ...) {
  cat("Re-identification risk by ", paste(x$keys, collapse = " + "), "\n",
      "  People:          ", x$people, " in ", x$groups, " groups\n",
      "  Smallest group:  ", x$smallest, " (highest risk ", percent(x$highest_risk), ")\n",
      "  Average risk:    ", percent(x$average_risk), "\n",
      "  Alone:           ", x$alone, " (", percent(x$alone / x$people), ")\n",
      "  Below k = ", x$k, ":     ", x$below_k, " (", percent(x$below_k / x$people), ")\n", sep = "")
  for (i in seq_len(NROW(x$sensitive))) {
    cat("  ", x$sensitive$column[i], ": revealed for ", x$sensitive$people_revealed[i], " people\n", sep = "")
  }
  cat(if (x$smallest >= x$k) "Every group has k people or more for these keys.\n" else
    "Some groups are too small: group values or use safe_suppress().\n")
  invisible(x)
}

#' Hide rare combinations until every group has k people
#'
#' For people in groups smaller than `k`, empties the `keys` one by one,
#' starting with the last, which should be the least useful for the analysis.
#' Whoever is still in a small group at the end is left out.
#'
#' @inheritParams safe_risk
#' @param keep Names of other columns to return, such as a diagnosis. The
#'   columns that are neither in `keys` nor in `keep` are left out, with a
#'   message: a birth year next to a protected age group would undo the
#'   protection. The columns in `keep` are **not** protected or measured.
#' @return The `keys` and `keep` columns of `data` without the people left out,
#'   with the attribute `"suppressed"`: how many `values` were emptied in each
#'   key, how many `people` were left out and which `columns` were left out.
#'   Every group formed by `keys` has `k` people or more; no rows are returned
#'   when that is impossible.
#' @examples
#' people <- data.frame(sex = rep(c("F", "M"), c(6, 5)),
#'                      age = c(rep("30-39", 5), "90+", rep("40-49", 5)))
#' safe_suppress(people, c("sex", "age"), k = 5)
#' @export
safe_suppress <- function(data, keys, k = 5, keep = NULL) {
  check_table(data, keys, k)
  if (length(keep)) check_columns(data, keep, "keep")
  other <- setdiff(names(data), c(keys, keep))
  if (length(other)) {
    message("Columns left out: ", paste(other, collapse = ", "),
            ". Name them in `keep` only if nobody outside could know them.")
  }
  data <- data[names(data) %in% c(keys, keep)]
  small <- function(d) {
    id <- classes(d, keys)
    tabulate(id)[id] < k
  }
  before <- data
  for (key in rev(keys)) {
    low <- small(data)
    if (!any(low)) break
    data[[key]][low] <- NA
  }
  stays <- rep(TRUE, nrow(data))
  # Leaving people out never makes another group smaller, so once is enough.
  low <- small(data)
  stays[low] <- FALSE
  data <- data[stays, , drop = FALSE]
  emptied <- vapply(keys, function(x) sum(is.na(data[[x]]) & !is.na(before[[x]][stays])), numeric(1))
  attr(data, "suppressed") <- list(values = emptied, people = sum(!stays), columns = other)
  data
}

#' Age groups
#'
#' @param birth_year Birth years.
#' @param year Year in which the age is counted.
#' @param width Years in each group.
#' @param top Ages from this one on go together.
#' @return Ordered factor, such as `30-39` and `90+`. Ages below zero give `NA`.
#' @examples
#' safe_age(c(1931, 1980, 2020, NA), year = 2026)
#' @export
safe_age <- function(birth_year, year, width = 10, top = 90) {
  if (!is.numeric(width) || width < 1 || top %% width != 0) {
    stop("`top` must be a multiple of `width`.", call. = FALSE)
  }
  age <- year - as.integer(birth_year)
  age[!is.na(age) & age < 0] <- NA
  from <- seq(0, top, by = width)
  names <- if (width == 1) as.character(from) else paste0(from, "-", from + width - 1)
  names[length(names)] <- paste0(top, "+")
  factor(names[pmin(age %/% width, top / width) + 1], levels = names, ordered = TRUE)
}

#' Join places with few people
#'
#' Gives each small place the name of the area that contains it. It also joins
#' neighbours when needed, so that nobody can find the small place by comparing
#' the area with the places published on their own. It works with the divisions
#' of any country.
#'
#' @param places Data frame with one row per place and one column per level,
#'   from the smallest to the largest: for example parish, canton, province.
#' @param population People living in each place.
#' @param min Fewest people in a published place. The default, 20000, is the
#'   one used for postal areas by the Safe Harbor method of HIPAA in the
#'   United States. Check what applies to you.
#' @return Data frame with the `place` to publish and its `level`. Both are `NA`
#'   when not even the largest area has enough people.
#' @examples
#' places <- data.frame(town = c("A", "B", "C", "D"),
#'                      region = c("North", "North", "North", "South"))
#' safe_places(places, c(90000, 30000, 4000, 50000))
#' @export
safe_places <- function(places, population, min = 20000) {
  if (!is.data.frame(places) || !nrow(places) || !ncol(places) || anyNA(places)) {
    stop("`places` must be a data frame without missing values.", call. = FALSE)
  }
  if (!is.numeric(population) || length(population) != nrow(places) || anyNA(population) || any(population < 0)) {
    stop("`population` must have one number for each place.", call. = FALSE)
  }
  levels <- ncol(places)
  # The same name in two regions is two places.
  path <- lapply(seq_len(levels), function(i) classes(places, names(places)[i:levels]))
  if (anyDuplicated(path[[1L]])) stop("A place appears more than once in `places`.", call. = FALSE)
  at <- rep(1L, nrow(places))
  for (l in seq_len(levels)[-1L]) {
    for (area in split(seq_len(nrow(places)), path[[l]])) {
      child <- path[[l - 1L]][area]
      total <- tapply(population[area], child, sum)
      own <- tapply(ifelse(at[area] == l - 1L, population[area], 0), child, sum)
      here <- tapply(at[area] == l - 1L, child, any)
      up <- names(total)[here & own < min]
      if (!length(up)) next
      rest <- setdiff(names(sort(total)), up)
      while (sum(total[up]) < min && length(rest)) {
        up <- c(up, rest[1L])
        rest <- rest[-1L]
      }
      at[area[as.character(child) %in% up]] <- l
    }
  }
  # A single hidden area could be found by elimination, so it needs company too.
  area <- path[[levels]]
  total <- tapply(population, area, sum)
  own <- tapply(ifelse(at == levels, population, 0), area, sum)
  up <- names(own)[tapply(at == levels, area, any) & own < min]
  rest <- setdiff(names(sort(total)), up)
  while (length(up) && sum(total[up]) < min && length(rest)) {
    up <- c(up, rest[1L])
    rest <- rest[-1L]
  }
  hide <- area %in% up
  out <- data.frame(place = vapply(seq_along(at), function(i) as.character(places[[at[i]]][i]), ""),
                    level = names(places)[at])
  out[hide, ] <- NA
  out
}
