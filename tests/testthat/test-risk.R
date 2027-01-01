test_that("risk figures match sdcMicro 5.8.2 on a fixed table", {
  # freqCalc() gives fk 3,3,3,1,1; ldiversity() gives 2,2,2,1,1.
  d <- data.frame(sex = c("F", "F", "F", "M", "M"), age = c(1, 1, 1, 2, 3), ill = c("A", "B", "A", "C", "C"))
  r <- safe_risk(d, c("sex", "age"), k = 3, sensitive = "ill")
  expect_equal(r$group_size, c(3, 3, 3, 1, 1))
  expect_equal(c(r$people, r$groups, r$smallest, r$alone, r$below_k), c(5, 3, 1, 2, 2))
  expect_equal(c(r$highest_risk, r$average_risk), c(1, 0.6))
  expect_equal(r$sensitive, data.frame(column = "ill", fewest_values = 1L, people_revealed = 2L))
  expect_output(print(r), "too small")
  expect_error(safe_risk(d, "nada"), "must name columns")
  expect_error(safe_risk(d, "sex", k = 1), "whole number")
  expect_error(safe_risk(d, "sex", sensitive = "sex"), "not in `keys`")
})

test_that("a missing value is one more value and column joins are not confused", {
  d <- data.frame(a = c("1 1", "1", NA, NA), b = c("1", "1 1", "x", "x"))
  expect_equal(safe_risk(d, c("a", "b"), 2)$group_size, c(1, 1, 2, 2))
})

test_that("risk and suppression distinguish numbers that print alike", {
  d <- data.frame(x = c(1e15, 1e15 + 1), same = "A")
  r <- safe_risk(d, "x", k = 2)
  expect_identical(r$group_size, c(1L, 1L))
  expect_equal(r$highest_risk, 1)
  expect_true(all(is.na(safe_suppress(d, "x", k = 2)$x)))
  r <- safe_risk(d, "same", k = 2, sensitive = "x")
  expect_equal(r$sensitive$fewest_values, 2)
  expect_equal(r$sensitive$people_revealed, 0)
  d$x <- as.Date("2026-01-01") + 0:1
  expect_identical(safe_risk(d, "x", k = 2)$group_size, c(1L, 1L))
  expect_equal(safe_risk(d, "same", k = 2, sensitive = "x")$sensitive$fewest_values, 2)
})

test_that("ambiguous and non-scalar columns cannot distort risk or suppression", {
  d <- data.frame(x = c("A", "A"), x = c("A", "B"), y = 1:2, check.names = FALSE)
  expect_error(safe_risk(d, "x"), "unambiguously")
  expect_error(safe_suppress(d, "x"), "unambiguously")
  expect_error(safe_risk(d, "y", sensitive = "x"), "unambiguously")
  d <- data.frame(x = 1:2)
  for (bad in list(matrix(1:4, nrow = 2), list("a", "b"), as.raw(1:2))) {
    d$y <- bad
    expect_error(safe_risk(d, "y"), "one comparable value")
    expect_error(safe_suppress(d, "y"), "one comparable value")
    expect_error(safe_risk(d, "x", sensitive = "y"), "one comparable value")
  }
  expect_error(safe_risk(d, "x", k = Inf), "whole number")
})

test_that("suppression always reaches k", {
  set.seed(1)
  for (i in 1:20) {
    n <- sample(c(3, 30, 300), 1)
    d <- data.frame(id = seq_len(n), s = sample(c("F", "M"), n, TRUE), a = factor(sample(9, n, TRUE)),
                    p = sample(letters, n, TRUE))
    out <- safe_suppress(d, c("s", "a", "p"), 5)
    info <- attr(out, "suppressed")
    expect_equal(nrow(out) + info$people, n)
    if (nrow(out)) expect_gte(safe_risk(out, c("s", "a", "p"), 5)$smallest, 5)
    # What was not emptied is unchanged.
    for (v in c("s", "a", "p")) {
      now <- as.character(out[[v]])
      expect_true(all(is.na(now) | now == as.character(d[[v]][out$id])))
      expect_equal(sum(is.na(now)), info$values[[v]])
    }
  }
})

test_that("ages are grouped", {
  expect_equal(as.character(safe_age(c(1931, 1936, 1937, 1980, 2026, 2027, NA), 2026)),
               c("90+", "90+", "80-89", "40-49", "0-9", NA, NA))
  expect_error(safe_age(1980, 2026, width = 7), "multiple")
})

test_that("small places join others and cannot be found by difference", {
  p <- data.frame(town = c("A", "B", "C", "D"), region = c("N", "N", "N", "S"))
  z <- safe_places(p, c(90000, 30000, 4000, 50000))
  expect_equal(z$place, c("A", "N", "N", "D"))
  expect_equal(z$level, c("town", "region", "region", "town"))
  # One small region cannot stay alone as the only one missing.
  z <- safe_places(data.frame(region = c("X", "Y", "Z")), c(100, 30000, 90000))
  expect_equal(z$place, c(NA, NA, "Z"))
  # The same name in two regions is two places.
  z <- safe_places(data.frame(town = c("A", "A"), region = c("N", "S")), c(50000, 50000))
  expect_equal(z$place, c("A", "A"))
  set.seed(2)
  for (i in 1:20) {
    p <- data.frame(t = 1:120, m = rep(1:24, each = 5), r = rep(1:4, each = 30))
    n <- round(exp(rnorm(120, 9, 1.5)))
    z <- safe_places(p, n)
    if (sum(n) >= 20000) expect_gte(min(tapply(n, paste(z$level, z$place), sum)), 20000)
  }
  expect_error(safe_places(p, 1), "one number")
})

test_that("very old birth years are removed and reported", {
  j <- function(y) safe_resource(sprintf('{"resourceType":"Patient","birthDate":"%s"}', y), safe_key(), today = "2026-06-01")
  expect_match(j("1937-05-03"), "1937")
  old <- j("1936-05-03")
  expect_no_match(old, "1936")
  expect_equal(attr(old, "report")$path[attr(old, "report")$action == "removed"], "Patient.birthDate")
})

test_that("a protected file gives one row per person and a protocol", {
  input <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")
  dir <- tempfile()
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  safe <- file.path(dir, "safe.ndjson")
  report <- safe_ndjson(input, safe, safe_key())
  people <- safe_people(safe)
  expect_equal(nrow(people), 1L)
  expect_equal(people$birth_year, 1980L)
  expect_equal(people$state, "Pichincha")
  expect_equal(people$first_month, "2026-01")
  risk <- safe_risk(people, c("gender", "birth_year"), sensitive = "diagnoses")
  for (lang in c("en", "es")) {
    f <- file.path(dir, paste0(lang, ".md"))
    safe_protocol(f, report, risk, lang)
    x <- readLines(f, encoding = "UTF-8")
    expect_true(any(grepl("100.0%", x, fixed = TRUE)))
    expect_true(any(grepl("HMAC-SHA-256", x)))
    expect_false(any(grepl("Ecuador|NULL|NA$", x)))
    expect_error(safe_protocol(f, report, risk, lang), "already exists")
  }
  ec <- file.path(dir, "ec.md")
  safe_protocol(ec, report, risk, "es", "EC")
  expect_equal(sum(grepl("^- \\[ \\]", readLines(ec))), 10L)
  expect_error(safe_protocol(tempfile(), report, risk, country = "XX"), "No list")
  expect_error(safe_people(input), NA)
})

test_that("first_month uses event fields and excludes dates that are results", {
  input <- tempfile()
  output <- tempfile()
  on.exit(unlink(c(input, output)))
  patients <- sprintf('{"resourceType":"Patient","id":"p%d"}', 1:6)
  records <- c(
    '{"resourceType":"Observation","subject":{"reference":"Patient/p1"},"effectiveDateTime":"2026-01-18","valueDateTime":"1980-05-03"}',
    '{"resourceType":"Observation","subject":{"reference":"Patient/p2"},"valuePeriod":{"start":"1970-01-01"}}',
    '{"resourceType":"AllergyIntolerance","patient":{"reference":"Patient/p3"},"lastOccurrence":"2024-09-08","recordedDate":"2025-01"}',
    '{"resourceType":"Encounter","subject":{"reference":"Patient/p4"},"period":{"start":"2025-06","end":"2025-07"}}',
    '{"resourceType":"Procedure","subject":{"reference":"Patient/p4"},"performedPeriod":{"start":"2025-03"}}',
    '{"resourceType":"Observation","subject":{"reference":"Patient/p5"},"effectivePeriod":{"end":"2024"}}',
    '{"resourceType":"Condition","subject":{"reference":"Patient/p6","type":"Device"},"onsetDateTime":"2025-06","code":{"coding":[{"code":"DEMO"}]}}')
  writeLines(c(patients, records), input)
  expected <- c("2026-01", NA_character_, "2024-09", "2025-03", "2024", NA_character_)
  # The reader checks the typed link independently, including external edits.
  expect_identical(safe_people(input)$first_month, expected)
  expect_true(is.na(safe_people(input)$diagnoses[6L]))
  safe_ndjson(input, output, safe_key(), shuffle = FALSE)
  expect_identical(safe_people(output)$first_month, expected)
  unlink(output)
  safe_ndjson(input, output, safe_key(), dates = "year", shuffle = FALSE)
  expect_identical(safe_people(output)$first_month, substr(expected, 1L, 4L))
})

test_that("suppression does not return columns that would undo it", {
  d <- data.frame(id = 1:10, sex = "F", birth_year = 1940:1949, age = "80-89", dx = "A")
  expect_message(out <- safe_suppress(d, c("sex", "age"), 5), "id, birth_year, dx")
  expect_named(out, c("sex", "age"))
  expect_equal(attr(out, "suppressed")$columns, c("id", "birth_year", "dx"))
  expect_message(out <- safe_suppress(d, c("sex", "age"), 5, keep = "dx"), "id, birth_year")
  expect_named(out, c("sex", "age", "dx"))
  expect_no_message(safe_suppress(d[c("sex", "age")], c("sex", "age"), 5))
  expect_error(safe_suppress(d, "sex", 5, keep = "other"), "keep")
})

test_that("a missing or an additional diagnosis does not hide what the group shares", {
  risk <- function(x, column = "diagnoses", ...) {
    d <- stats::setNames(data.frame("F", x), c("sex", column))
    safe_risk(d, "sex", 2, sensitive = column, ...)$sensitive$people_revealed
  }
  expect_equal(risk(c("B20", "B20", "B20", NA)), 4)
  expect_equal(risk(c("B20 E11", "B20 I10", "B20")), 3)
  expect_equal(risk(c("B20 E11", "I10", "B20")), 0)
  expect_equal(risk(c("type 1", "type 2"), "illness"), 0)
  expect_equal(risk(c("type 1", "type 2"), "illness", multiple = "illness"), 2)
  expect_error(risk("A", multiple = "other"), "multiple")
})

test_that("one row per person gathers everything that the file says", {
  f <- tempfile()
  on.exit(unlink(f))
  writeLines(paste0('{"resourceType":"Patient","id":"a","address":[{"state":"Loja","country":"EC"},{"state":"Azuay"}],',
    '"maritalStatus":{"coding":[{"code":"M"}]},"deceasedDateTime":"2026-02",',
    '"managingOrganization":{"reference":"Organization/o"},"generalPractitioner":[{"reference":"Practitioner/p"}]}'), f)
  p <- safe_people(f)
  expect_equal(p$state, "Azuay | Loja")
  expect_equal(c(p$country, p$deceased_month, p$marital_status), c("EC", "2026-02", "M"))
  expect_equal(c(p$organization, p$practitioner), c("Organization/o", "Practitioner/p"))
  writeLines('{"resourceType":"Patient","id":"a"}', f)
  p <- safe_people(f)
  expect_true(all(is.na(p[c("state", "country", "deceased_month", "marital_status", "organization", "practitioner")])))
})
