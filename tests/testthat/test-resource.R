key <- safe_key()
back <- function(x) jsonlite::fromJSON(x, simplifyVector = FALSE)

test_that("the synthetic file keeps its links and loses its identities", {
  input <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")
  for (text in c("remove", "mask")) {
    out <- tempfile()
    rep <- safe_ndjson(input, out, key, text = text)
    lines <- readLines(out, encoding = "UTF-8")
    unlink(out)
    all <- paste(lines, collapse = " ")
    for (secret in c("1710034065", "Ejemplo", "Persona", "0991234567", "099 123", "Ficticia",
                     "Quito", "demo-", "1980-05", "2026-01-15")) {
      expect_false(grepl(secret, all, fixed = TRUE), info = secret)
      expect_false(grepl(secret, paste(unlist(rep), collapse = " "), fixed = TRUE), info = secret)
    }
    x <- lapply(lines, back)
    expect_equal(x[[3]]$subject$reference, paste0("Patient/", x[[1]]$id))
    expect_equal(x[[3]]$encounter$reference, paste0("Encounter/", x[[2]]$id))
    expect_match(lines[3], '"value":72.00', fixed = TRUE)
    expect_equal(x[[1]]$birthDate, "1980")
    expect_equal(x[[1]]$address[[1]], list(state = "Pichincha", country = "EC"))
  }
})

test_that("a phrase placed in any element does not survive", {
  secret <- "Zoila Secreta"
  for (type in unique(safe_policy()$resource)) {
    for (el in c(safe_policy()$element[safe_policy()$resource == type], "text", "contained",
                 "identifier", "name", "meta", "_birthDate", "extension", "inventado", secret)) {
      for (val in list(secret, list(secret), list(list(text = secret, value = secret, code = secret,
             display = secret, system = secret, family = secret, inventado = secret,
             reference = secret, start = secret, identifier = list(value = secret))))) {
        r <- list(resourceType = type, id = "a")
        r[[el]] <- val
        json <- as.character(jsonlite::toJSON(r, auto_unbox = TRUE))
        res <- safe_resource(json, key)
        # A Coding display is terminology and is kept; it is tested below.
        flat <- gsub(paste0('"display":"', secret, '"'), "", res, fixed = TRUE)
        expect_false(grepl("Secreta", flat), info = paste(type, el))
        expect_false(any(grepl("Secreta", attr(res, "report")$path)), info = paste(type, el))
      }
    }
  }
})

test_that("displays are kept for codes, masked, and removed for references", {
  r <- safe_resource('{"resourceType":"Condition","code":{"coding":[{"code":"A90","display":"Dengue 1710034065"}]},"subject":{"reference":"Patient/1","display":"Zoila"}}', key)
  expect_equal(back(r)$code$coding[[1]]$display, "Dengue [EC_CI]")
  expect_null(back(r)$subject$display)
})

test_that("numbers keep their written form", {
  for (n in c("72.00", "0.10", "-3", "1.50e-3", "12345678901234567.120")) {
    r <- safe_resource(sprintf('{"resourceType":"Observation","valueQuantity":{"value":%s,"unit":"1 2.0"}}', n), key)
    expect_match(r, paste0('"value":', n, ","), fixed = TRUE)
    expect_match(r, '"unit":"1 2.0"', fixed = TRUE)
  }
})

test_that("dates are shortened, versions and codes are not", {
  j <- '{"resourceType":"Observation","effectiveDateTime":"2026-01-15T10:05:00-05:00","code":{"coding":[{"version":"2026-01-15","code":"8480-6"}]}}'
  expect_equal(back(safe_resource(j, key))$effectiveDateTime, "2026-01")
  expect_equal(back(safe_resource(j, key, dates = "year"))$effectiveDateTime, "2026")
  expect_equal(back(safe_resource(j, key, dates = "keep"))$effectiveDateTime, "2026-01-15T10:05:00-05:00")
  expect_equal(back(safe_resource(j, key))$code$coding[[1]]$version, "2026-01-15")
  expect_equal(back(safe_resource('{"resourceType":"Patient","birthDate":"1980-05-03"}', key, dates = "keep"))$birthDate, "1980")
})

test_that("identity numbers in coded places are removed or marked for review", {
  r <- safe_resource('{"resourceType":"Observation","valueInteger":1710034065,"code":{"coding":[{"system":"urn:x:1710034065","code":"1710034065"}]}}', key)
  rep <- attr(r, "report")
  expect_setequal(rep$path[rep$action == "review"], c("Observation.valueInteger", "Observation.code.coding.code"))
  expect_equal(rep$path[rep$action == "removed"], "Observation.code.coding.system")
})

test_that("only local references are linked again", {
  ref <- function(x) back(safe_resource(sprintf('{"resourceType":"Observation","status":"final","subject":{"reference":"%s"}}', x), key))$subject$reference
  expect_equal(ref("Patient/p/_history/2"), ref("Patient/p"))
  expect_equal(ref("Patient/p"), paste0("Patient/", safe_id("Patient", "p", key)))
  for (x in c("https://hospital.example/fhir/Patient/p", "urn:uuid:1-2", "#p", "Patient?identifier=1710034065")) {
    expect_null(ref(x), info = x)
  }
})

test_that("doubtful input stops without quoting the data", {
  expect_error(safe_resource('{"resourceType":"Patient","modifierExtension":[]}', key), "modifierExtension")
  expect_error(safe_resource('{"resourceType":"Observation","component":[{"modifierExtension":[{}]}]}', key), "modifierExtension")
  expect_error(safe_resource('{"resourceType":"Bundle"}', key), "Unsupported")
  expect_error(safe_resource('{"resourceType":"Patient","gender":"male","gender":"female"}', key), "repeats")
  for (bad in c('{"resourceType":"Patient","name":"Zoila"', "[1]", "1", "", '{"a":01}', '{"resourceType":"Patient","gender":"\\u00011"}')) {
    e <- tryCatch(safe_resource(bad, key), error = conditionMessage)
    expect_type(e, "character")
    expect_false(inherits(e, "safe_json"))
    expect_false(grepl("Zoila", e))
  }
})

test_that("a failing file leaves no output and an existing file is not replaced", {
  dir <- tempfile()
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  input <- file.path(dir, "in.ndjson")
  output <- file.path(dir, "out.ndjson")
  writeLines(c('{"resourceType":"Patient","id":"1"}', '{"name":"Zoila"'), input)
  e <- tryCatch(safe_ndjson(input, output, key), error = conditionMessage)
  expect_match(e, "Line 2")
  expect_false(grepl("Zoila", e))
  expect_equal(list.files(dir), "in.ndjson")
  writeLines("previo", output)
  expect_error(safe_ndjson(input, output, key), "already exists")
  expect_equal(readLines(output), "previo")
})
