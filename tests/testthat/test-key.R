test_that("pseudonyms are stable for a key, differ by type and by key", {
  a <- safe_key()
  b <- safe_key()
  ids <- c("demo-1", "demo-2")
  expect_identical(safe_id("Patient", ids, a), safe_id("Patient", ids, a))
  expect_length(unique(c(safe_id("Patient", ids, a), safe_id("Encounter", ids, a),
                         safe_id("Patient", ids, b))), 6L)
  expect_match(safe_id("Patient", ids, a), "^[0-9a-f]{40}$")
  expect_length(safe_id("Patient", character(), a), 0L)
})

test_that("the pseudonym is HMAC-SHA-256 of type and id", {
  f <- tempfile()
  on.exit(unlink(f))
  writeLines(strrep("0b", 32), f)
  Sys.chmod(f, "600")
  # Reference value computed independently with Python's hmac module.
  expect_equal(safe_id("Patient", "demo-p1", safe_key(f)), "4d440928d8f852ee053977785caa889077f271d1")
})

test_that("a key file is created once, reused and never overwritten or shown", {
  f <- tempfile()
  on.exit(unlink(f))
  expect_error(safe_key(f), "does not exist")
  k <- safe_key(f, create = TRUE)
  before <- readLines(f)
  expect_identical(safe_key(f, create = TRUE), k)
  expect_identical(readLines(f), before)
  if (.Platform$OS.type == "unix") expect_equal(format(file.mode(f)), "600")
  expect_false(grepl(substr(before, 1, 8), paste(capture.output(print(k)), collapse = "")))
  writeLines("clave facil", f)
  expect_error(safe_key(f), "does not contain")
  expect_error(safe_id("Patient", "x", "clave"), "safe_key")
})

test_that("a key that other accounts can read gives a warning", {
  skip_on_os("windows")
  f <- tempfile()
  on.exit(unlink(f))
  safe_key(f, create = TRUE)
  expect_no_warning(safe_key(f))
  Sys.chmod(f, "644", use_umask = FALSE)
  expect_warning(safe_key(f), "Other accounts")
})
