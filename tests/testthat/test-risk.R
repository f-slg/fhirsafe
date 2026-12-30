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
