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

test_that("ages above the limit are removed wherever they are written", {
  age <- function(el, x, type = "Condition", ...) {
    json <- sprintf('{"resourceType":"%s","id":"a","%s":%s}', type, el, x)
    back(safe_resource(json, key, ...))[[el]]
  }
  for (el in c("onsetAge", "abatementAge")) {
    expect_null(age(el, '{"value":97,"unit":"years","code":"a"}'))
    expect_null(age(el, '{"value":97}'))
    expect_null(age(el, '{"value":1164,"code":"mo"}'))
    expect_null(age(el, '{"value":89,"comparator":">","code":"a"}'))
    expect_equal(age(el, '{"value":89,"code":"a"}')$value, 89L)
    expect_equal(age(el, '{"value":120,"code":"d"}')$value, 120L)
  }
  expect_null(age("performedAge", '{"value":97,"code":"a"}', "Procedure"))
  expect_null(age("onsetRange", '{"low":{"value":85,"code":"a"},"high":{"value":95,"code":"a"}}'))
  expect_equal(age("onsetRange", '{"low":{"value":5},"high":{"value":9}}')$high$value, 9L)
  expect_null(age("valueQuantity", '{"value":97,"unit":"years"}', "Observation"))
  expect_equal(age("valueQuantity", '{"value":97,"unit":"kg"}', "Observation")$value, 97L)
  expect_equal(age("onsetAge", '{"value":97,"code":"a"}', max_age = Inf)$value, 97L)
  r <- safe_resource('{"resourceType":"Condition","onsetAge":{"value":97,"code":"a"}}', key)
  expect_equal(attr(r, "report")$path, "Condition.onsetAge")
})

test_that("a resource without id is accepted although it has an identifier", {
  r <- back(safe_resource('{"resourceType":"Patient","identifier":[{"value":"1"}],"gender":"male"}', key))
  expect_equal(r, list(resourceType = "Patient", gender = "male"))
})

test_that("only explicit years trigger age removal from observation ranges", {
  range <- function(bounds, ...) {
    j <- sprintf('{"resourceType":"Observation","valueRange":{%s}}', bounds)
    back(safe_resource(j, key, ...))$valueRange
  }
  expect_null(range('"low":{"value":94,"code":"a"}'))
  expect_null(range('"low":{"value":80,"unit":"year"},"high":{"value":91,"unit":"years"}'))
  expect_null(range('"high":{"value":90,"unit":"a\\u00f1os"}'))
  expect_equal(range('"high":{"value":89,"code":"a"}')$high$value, 89L)
  expect_equal(range('"high":{"value":99,"code":"a"}', max_age = Inf)$high$value, 99L)
  for (bound in c('"high":{"value":96}', '"high":{"value":96,"code":"A"}',
                  '"high":{"value":96,"unit":"mg/dL"}', '"high":{"value":96,"code":"kg"}')) {
    expect_equal(range(bound)$high$value, 96L)
  }
  j <- paste0('{"resourceType":"Observation","component":[',
              '{"valueRange":{"high":{"value":92,"code":"a"}}},',
              '{"valueRange":{"high":{"value":98.00,"unit":"mg/dL"}}}]}')
  result <- safe_resource(j, key)
  expect_identical(attr(result, "report")$path, "Observation.component.valueRange")
  expect_length(back(result)$component, 1L)
  expect_match(result, '"value":98.00', fixed = TRUE)
})

test_that("a local link requires agreement with its declared target type", {
  subject <- function(fields) {
    j <- sprintf('{"resourceType":"Observation","subject":{%s}}', fields)
    back(safe_resource(j, key))$subject
  }
  for (type in c("Patient", "http://hl7.org/fhir/StructureDefinition/Patient",
                 "https://hl7.org/fhir/StructureDefinition/Patient")) {
    link <- subject(sprintf('"reference":"Patient/p/_history/2","type":"%s"', type))
    expect_identical(link$type, type)
    expect_equal(link$reference, paste0("Patient/", safe_id("Patient", "p", key)))
  }
  for (bad in c('"Device"', '"https://hl7.org/fhir/StructureDefinition/Device"',
                '"http://hl7xorg/fhir/StructureDefinition/Patient"', 'null', '1', '["Patient"]')) {
    expect_null(subject(sprintf('"type":%s,"reference":"Patient/p"', bad)))
  }
  expect_null(subject('"display":"Demo","type":"Patient"'))
  expect_null(subject('"type":"Patient"'))
  expect_null(subject('"type":"Patient","identifier":{"value":"DEMO"}'))
  expect_null(subject('"type":"Patient","reference":"https://example.invalid/Patient/p"'))
  j <- paste0('{"resourceType":"Encounter","participant":[{"type":[{"coding":[{"code":"REF"}]}],',
              '"individual":{"reference":"Practitioner/p","type":"Patient"}}]}')
  result <- safe_resource(j, key)
  person <- back(result)$participant[[1]]
  expect_null(person$individual)
  expect_identical(person$type[[1]]$coding[[1]]$code, "REF")
  expect_setequal(attr(result, "report")$path,
                  c("Encounter.participant.individual.reference", "Encounter.participant.individual.type"))
})

test_that("Unicode escapes preserve complete pairs and reject isolated halves", {
  note <- function(s) sprintf('{"resourceType":"Observation","valueString":"%s"}', s)
  for (bad in c("\\uD800", "\\udfff", "\\ud800\\u0041", "\\uDC00\\uD800",
                "\\ud800\\\\uDC00", "\\uD83D\\uDE00\\uD800", "\\u0001", "\\u0000")) {
    expect_error(safe_resource(note(bad), key, text = "mask"), "JSON")
  }
  expect_error(safe_resource('{"resourceType":"Patient","\\udfff":1}', key), "JSON")
  pair <- safe_resource(note("\\uD83d\\ude00"), key, text = "mask")
  expect_identical(back(pair)$valueString, intToUtf8(0x1f600))
  literal <- safe_resource(note("\\\\uD800 \\\\u0001"), key, text = "mask")
  expect_identical(back(literal)$valueString, "\\uD800 \\u0001")

  input <- tempfile()
  output <- tempfile()
  on.exit(unlink(c(input, output)))
  writeLines(c('{"resourceType":"Patient","id":"p"}', note("private\\uD800")), input)
  for (read in list(function() safe_ndjson(input, output, key), function() safe_people(input))) {
    err <- tryCatch(read(), error = conditionMessage)
    expect_match(err, "Line 2")
    expect_no_match(err, "private")
  }
  expect_false(file.exists(output))
})

test_that("files are read in any locale, with a byte order mark and blank lines", {
  input <- tempfile()
  output <- tempfile()
  old <- Sys.getlocale("LC_CTYPE")
  on.exit({
    Sys.setlocale("LC_CTYPE", old)
    unlink(c(input, output))
  })
  line <- '{"resourceType":"Condition","code":{"coding":[{"code":"J18","display":"Neumon\u00eda"}]}}'
  writeBin(c(as.raw(c(0xef, 0xbb, 0xbf)), charToRaw(enc2utf8(line)), charToRaw("\n\n\n"),
             charToRaw('{"resourceType":"Patient","id":"p"}\n')), input)
  Sys.setlocale("LC_CTYPE", "C")
  rep <- safe_ndjson(input, output, key)
  people <- safe_people(output)
  Sys.setlocale("LC_CTYPE", old)
  expect_equal(attr(rep, "settings")$resources, 2L)
  expect_equal(nrow(people), 1L)
  out <- readLines(output, encoding = "UTF-8")
  expect_equal(back(out[1])$code$coding[[1]]$display, "Neumon\u00eda")
  writeBin(c(charToRaw('{"resourceType":"Patient","id":"'), as.raw(0xf1), charToRaw('"}\n')), input)
  expect_error(safe_ndjson(input, tempfile(), key), "Line 1 is not UTF-8")
})

test_that("display-only and logical references cannot carry names into the output", {
  j <- paste0('{"resourceType":"Observation","subject":{"display":"Nombre Ficticio"},',
              '"performer":[{"identifier":{"value":"DEMO"},"display":"Nombre Ficticio"},',
              '{"reference":"Practitioner/p","display":"Nombre Ficticio"}]}')
  for (mode in c("remove", "mask")) {
    r <- safe_resource(j, key, text = mode)
    expect_no_match(r, "Nombre Ficticio")
    expect_null(back(r)$subject)
    expect_equal(back(r)$performer, list(list(reference = paste0("Practitioner/", safe_id("Practitioner", "p", key)))))
    report <- attr(r, "report")
    expect_equal(report$n[report$path == "Observation.performer.display"], 2L)
    expect_true("Observation.subject.display" %in% report$path)
  }
  code <- '{"resourceType":"Encounter","class":{"code":"AMB","display":"Ambulatory"}}'
  expect_equal(back(safe_resource(code, key))$class$display, "Ambulatory")
})

test_that("malformed references cannot silently become local links", {
  for (bad in c('"Patient/p/_history/"', '"Patient/p/_history/v/extra"',
                '"Patient/p/_history/1?x"', '"Patient/p/_history/a#b"',
                paste0('"Patient/p/_history/', strrep("x", 65), '"'), 'true', '12345',
                '["Patient/p"]', '{"code":"ABC"}')) {
    j <- sprintf('{"resourceType":"Observation","subject":{"reference":%s}}', bad)
    out <- safe_resource(j, key)
    expect_null(back(out)$subject, info = bad)
    expect_equal(attr(out, "report")$path, "Observation.subject.reference")
  }
})

test_that("ambiguous or truncated identifiers fail before linking or writing", {
  expect_error(safe_resource('{"resourceTypeSuffix":"Patient","id":"p"}', key), "resourceType")
  dup <- paste0('{"resourceType":"Observation","performer":[{"reference":"Practitioner/A",',
                '"ref\\u0065rence":"Practitioner/B"}]}')
  expect_error(safe_resource(dup, key), "repeats")
  expect_error(safe_resource('{"resourceType":"Patient","id":"p\\u0000suffix"}', key), "JSON")
  expect_error(safe_resource('{"resourceType":"Patient","id":"p","i\\u0000d":"x"}', key), "JSON")
  # In an ordinary string the escaped backslash is literal.
  literal <- '{"resourceType":"Observation","valueString":"\\\\u0000"}'
  expect_equal(back(safe_resource(literal, key, text = "mask"))$valueString, "\\u0000")

  dir <- tempfile()
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  input <- file.path(dir, "in.ndjson")
  output <- file.path(dir, "out.ndjson")
  one <- '{"resourceType":"Patient","id":"p"}'
  for (bad in list(charToRaw(dup), c(charToRaw(one), as.raw(0L), charToRaw("secret")))) {
    writeBin(c(charToRaw(paste0(one, "\n")), bad), input)
    for (read in list(function() safe_ndjson(input, output, key), function() safe_people(input))) {
      err <- tryCatch(read(), error = conditionMessage)
      expect_match(err, "Line 2")
      expect_no_match(err, "secret|Practitioner")
    }
    expect_equal(list.files(dir), "in.ndjson")
  }
})

test_that("NDJSON handles split UTF-8, long lines, CRLF and missing final newline", {
  input <- tempfile()
  output <- tempfile()
  on.exit(unlink(c(input, output)))
  head <- '{"resourceType":"Patient","id":"p","name":[{"family":"'
  first <- paste0(head, strrep("A", 65535L - nchar(head)), "\u00e1", strrep("B", 70000L), '"}]}')
  last <- '{"resourceType":"Patient","id":"q"}'
  writeBin(charToRaw(enc2utf8(paste(first, "", last, sep = "\r\n"))), input)
  out <- safe_ndjson(input, output, key)
  expect_identical(attr(out, "settings")$resources, 2L)
  expect_identical(nrow(safe_people(output)), 2L)
})

test_that("a date in another format does not leave with its day", {
  for (bad in c("14/03/2026", "20260314", "2026-3-14", "March 14", "14-03-2026")) {
    for (el in c("effectiveDateTime", "valueDateTime")) {
      r <- safe_resource(sprintf('{"resourceType":"Observation","%s":"%s"}', el, bad), key)
      expect_equal(back(r), list(resourceType = "Observation"), info = paste(el, bad))
      expect_equal(attr(r, "report")$path, paste0("Observation.", el))
    }
    r <- safe_resource(sprintf('{"resourceType":"Encounter","period":{"start":"%s"}}', bad), key, dates = "keep")
    expect_null(back(r)$period)
  }
})

test_that("names do not pass as codes, lots, versions, units or places", {
  gone <- c(
    '"gender":"JuanaPerez"' = "Patient", '"gender":"Juana\\u00a0Perez"' = "Patient",
    '"gender":991234567' = "Patient", '"active":"JuanaPerez"' = "Patient",
    '"address":[{"state":"Calle Juana 1234"}]' = "Patient",
    '"status":"JuanaPerez"' = "Observation", '"lotNumber":"JuanaPerez"' = "Immunization",
    '"valueQuantity":{"unit":"Juana Perez"}' = "Observation",
    '"code":{"coding":[{"version":"JuanaPerez"}]}' = "Observation",
    '"code":{"coding":[{"system":"JuanaPerez"}]}' = "Observation",
    '"subject":{"reference":"JuanaPerez/1"}' = "Observation",
    '"dosageInstruction":[{"timing":{"repeat":{"dayOfWeek":["JuanaPerez"]}}}]' = "MedicationRequest")
  for (i in seq_along(gone)) {
    r <- safe_resource(sprintf('{"resourceType":"%s",%s}', gone[[i]], names(gone)[i]), key)
    expect_no_match(r, "Juana|991234567", info = names(gone)[i])
    expect_equal(attr(r, "report")$action, "removed", info = names(gone)[i])
  }
  expect_equal(back(safe_resource('{"resourceType":"Immunization","lotNumber":"AB-1234"}', key))$lotNumber, "AB-1234")
  r <- safe_resource('{"resourceType":"Observation","valueQuantity":{"value":1,"unit":"JuanaPerez"}}', key)
  expect_equal(attr(r, "report")$action, "review")
})

test_that("removed text does not return inside another type of value", {
  for (el in c('"conclusion":{"unit":"Juana Perez, cancer"}', '"conclusion":["Juana Perez"]', '"conclusion":123456')) {
    r <- safe_resource(sprintf('{"resourceType":"DiagnosticReport",%s}', el), key)
    expect_equal(back(r), list(resourceType = "DiagnosticReport"), info = el)
    expect_gt(nrow(attr(r, "report")), 0L)
  }
  for (el in c('"note":[{"text":{"text":123456}}]', '"note":[{"text":123456}]', '"note":[123456]',
               '"valueString":1710034065', '"valueString":{"value":1710034065}', '"valueString":true')) {
    for (text in c("remove", "mask")) {
      r <- safe_resource(sprintf('{"resourceType":"Observation",%s}', el), key, text = text)
      expect_equal(back(r), list(resourceType = "Observation"), info = el)
    }
  }
})

test_that("identity numbers are reviewed however the number is written", {
  for (n in c("1710034065", "1710034065.0", "1.710034065e9", "-1710034065", "912345675")) {
    r <- safe_resource(sprintf('{"resourceType":"Observation","valueQuantity":{"value":%s}}', n), key)
    expect_equal(attr(r, "report")$action, "review", info = n)
  }
  for (unit in c("yr", "yrs", "anios")) {
    r <- safe_resource(sprintf('{"resourceType":"Observation","valueQuantity":{"value":97,"unit":"%s"}}', unit), key)
    expect_equal(back(r), list(resourceType = "Observation"), info = unit)
  }
})
