#' One row per person from a protected file
#'
#' Reads the output of [safe_ndjson()] and gathers what could single out each
#' patient: sex, birth year, state, whether they died, month of the first event
#' and diagnosis codes.
#'
#' @param file Path of a protected NDJSON file.
#' @return Data frame with one row per Patient resource. `diagnoses` joins the
#'   distinct codes of the Condition resources, in order.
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
  people <- events <- codes <- list()
  con <- file(file, "r", encoding = "UTF-8")
  on.exit(close(con))
  n <- 0L
  while (length(line <- readLines(con, n = 1L, warn = FALSE))) {
    n <- n + 1L
    if (!nzchar(trimws(line))) next
    r <- parse_json(line, paste("Line", n))
    if (identical(r$resourceType, "Patient")) {
      if (is.null(r$id)) stop("Line ", n, ": a Patient has no id.", call. = FALSE)
      dead <- !is.null(r$deceasedDateTime) || isTRUE(r$deceasedBoolean)
      people[[length(people) + 1L]] <- data.frame(
        patient = paste0("Patient/", r$id), gender = one(r$gender),
        birth_year = suppressWarnings(as.integer(substr(one(r$birthDate), 1L, 4L))),
        state = if (length(r$address)) one(r$address[[1L]]$state) else NA_character_, deceased = dead)
      next
    }
    who <- one(if (is.null(r$subject)) r$patient$reference else r$subject$reference)
    if (is.na(who)) next
    dates <- unlist(r[grepl("DateTime$|Period$|^period$|^recordedDate$|^authoredOn$", names(r))], use.names = FALSE)
    if (length(dates)) events[[length(events) + 1L]] <- c(who, substr(min(dates), 1L, 7L))
    if (identical(r$resourceType, "Condition")) {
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

check_table <- function(data, keys, k) {
  if (!is.data.frame(data) || !nrow(data)) stop("`data` must be a data frame with rows.", call. = FALSE)
  if (!is.character(keys) || !length(keys) || anyDuplicated(keys) || !all(keys %in% names(data))) {
    stop("`keys` must name columns of `data`.", call. = FALSE)
  }
  if (!is.numeric(k) || length(k) != 1L || is.na(k) || k < 2 || k %% 1 != 0) {
    stop("`k` must be one whole number, 2 or more.", call. = FALSE)
  }
}

# Number of the group of each row. A missing value counts as one more value.
classes <- function(data, keys) {
  id <- rep(1L, nrow(data))
  for (key in keys) {
    v <- as.character(data[[key]])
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
#' @param data Data frame with **one row per person**.
#' @param keys Names of the columns that an outsider could know.
#' @param k Smallest group accepted.
#' @param sensitive Names of columns that must not be inferred, such as a
#'   diagnosis. When everybody in a group has the same value, belonging to the
#'   group reveals it.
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
safe_risk <- function(data, keys, k = 5, sensitive = NULL) {
  check_table(data, keys, k)
  if (!is.null(sensitive) && (!all(sensitive %in% names(data)) || any(sensitive %in% keys))) {
    stop("`sensitive` must name columns of `data` that are not in `keys`.", call. = FALSE)
  }
  id <- classes(data, keys)
  size <- tabulate(id)
  each <- size[id]
  hidden <- lapply(sensitive, function(s) {
    v <- as.character(data[[s]])
    distinct <- as.vector(tapply(v, id, function(x) length(unique(x))))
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
#' @return `data` without the people left out, with the attribute `"suppressed"`:
#'   how many values were emptied in each key and how many people were left out.
#'   Every group formed by `keys` has `k` people or more; no rows are returned
#'   when that is impossible.
#' @examples
#' people <- data.frame(sex = rep(c("F", "M"), c(6, 5)),
#'                      age = c(rep("30-39", 5), "90+", rep("40-49", 5)))
#' safe_suppress(people, c("sex", "age"), k = 5)
#' @export
safe_suppress <- function(data, keys, k = 5) {
  check_table(data, keys, k)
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
  keep <- rep(TRUE, nrow(data))
  # Leaving people out never makes another group smaller, so once is enough.
  low <- small(data)
  keep[low] <- FALSE
  data <- data[keep, , drop = FALSE]
  emptied <- vapply(keys, function(x) sum(is.na(data[[x]]) & !is.na(before[[x]][keep])), numeric(1))
  attr(data, "suppressed") <- list(values = emptied, people = sum(!keep))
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
