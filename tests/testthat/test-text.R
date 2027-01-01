test_that("cedula check digit, province and third digit are verified", {
  expect_equal(safe_is_cedula(c("1710034065", "171003406-5", "1710034066", "9910034065",
                                "1790034065", "171003406", NA)),
               c(TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE))
})

test_that("identity numbers, telephones and e-mail are masked", {
  expect_equal(safe_text("Historia cl\u00ednica 1710034065"), "Historia cl\u00ednica [EC_CI]")
  expect_equal(safe_text("1710034065 acude por fiebre"), "[EC_CI] acude por fiebre")
  expect_equal(safe_text("C.I. 1710034066 mal digitada"), "C.I. [EC_CI] mal digitada")
  expect_equal(safe_text("RUC 1710034065001"), "RUC [EC_RUC]")
  expect_equal(safe_text("RUC 1790011674001."), "RUC [EC_RUC].")
  for (tel in c("0991234567", "099 123 4567", "+593 99 123 4567", "593991234567",
                "022345678", "(02) 234-5678", "02 234 5678")) {
    expect_equal(safe_text(paste("tel", tel, "casa")), "tel [PHONE] casa", info = tel)
  }
  expect_equal(safe_text("a rosa.e@correo.ejemplo.ec, hoy"), "a [EMAIL], hoy")
})

test_that("ordinary clinical numbers stay", {
  ok <- c("Peso 72.00 kg, PA 120/80", "lote 2400123456", "2026-01-15 10:30", "Glucosa 110 mg/dL",
          "SNOMED 38341003", NA)
  expect_identical(safe_text(ok), ok)
  expect_equal(nrow(safe_detect(ok)), 0L)
})

test_that("findings give positions and never the value", {
  f <- safe_detect(c("nada", "\u00e1\u00e9 1710034065 y 0991234567"))
  expect_equal(f$row, c(2L, 2L))
  expect_equal(f$type, c("EC_CI", "PHONE"))
  expect_equal(f$start, c(4L, 17L))
  expect_equal(f$end, c(13L, 26L))
  expect_named(f, c("row", "type", "start", "end"))
})

test_that("documents of other countries are found by their check digit", {
  # Made-up numbers; validity agrees with python-stdnum 2.
  good <- c(BR_CPF = "111.444.777-35", CL_RUT = "12.345.678-5", AR_CUIT = "20-12345678-6", ES_ID = "12345678Z",
            ES_ID = "X1234567L", GB_NHS = "943 476 5919", MX_CURP = "XEXX010101HNEXXXA4", US_SSN = "219-09-9999",
            FR_NIR = "1 85 05 78 006 084 91")
  for (i in seq_along(good)) {
    expect_equal(safe_text(paste("x", good[[i]], "y")), paste0("x [", names(good)[i], "] y"), info = good[[i]])
  }
  # A wrong digit is masked only after an announcing word.
  expect_equal(safe_text("x 111.444.777-36 y", safe_rules("BR")), "x 111.444.777-36 y")
  expect_equal(safe_text("CPF 111.444.777-36", safe_rules("BR")), "CPF [BR_CPF]")
  # Remainder ten is written 9 in Argentina.
  expect_true(check_cuit("23924340389"))
})

test_that("any country works through words, prefixes, scripts and own rules", {
  expect_equal(safe_text("Passport no. AB1234567", safe_rules(character())), "Passport no. [ID]")
  expect_equal(safe_text("phone 98 7654 3210", safe_rules(character())), "phone [PHONE]")
  expect_equal(safe_text("+91 98765 43210 / +81 90-1234-5678"), "[PHONE] / [PHONE]")
  expect_equal(safe_text("\u0967\u096d\u0967\u0966\u0966\u0969\u096a\u0966\u096c\u096b"), "[EC_CI]")
  own <- safe_rules(extra = list(safe_rule("HOSPITAL_ID", "HX-[0-9]{5}")))
  expect_equal(safe_text("HX-20431 / 1710034065", own), "[HOSPITAL_ID] / [EC_CI]")
  expect_equal(safe_text("1710034065", safe_rules("BR")), "1710034065")
  expect_error(safe_rules("ZZ"), "safe_rule")
  expect_error(safe_rule("X", "a*"), "empty text")
  expect_error(safe_rule("X", "("), "valid regular expression")
  expect_error(safe_rule("minus", "a"), "capital")
})

test_that("capital initials announce the number that follows", {
  expect_equal(safe_text(c("HC 452136", "HC-452136", "HC452136", "MRN 452136", "DNI 45213678",
                           "CI 45213678", "RUT 45213678", "hc 452136")),
               c("HC [ID]", "HC-[ID]", "HC[ID]", "MRN [ID]", "DNI [ID]", "CI [ID]", "RUT [ID]", "hc [ID]"))
  expect_equal(safe_text("Passport AB1234567"), "Passport [ID]")
  same <- c("IC 452136", "PCR 452136", "cell count 250000")
  expect_equal(safe_text(same), same)
})

test_that("short record numbers, hidden e-mail addresses and split numbers are found", {
  expect_equal(safe_text(c("HC 45213", "H.C. 4521", "HC: 45213", "MRN 45213", "historia cl\u00ednica n.\u00ba 45213")),
               c("HC [ID]", "H.C. [ID]", "HC: [ID]", "MRN [ID]", "historia cl\u00ednica n.\u00ba [ID]"))
  expect_equal(safe_text(c("rosa(at)x.ec", "rosa [at] x [dot] ec", "rosa arroba x punto ec", "a rosa.e(arroba)correo.ec hoy")),
               c("[EMAIL]", "[EMAIL]", "[EMAIL]", "a [EMAIL] hoy"))
  expect_equal(safe_text(c("171-003-4065", "17100\n34065", "17100-\r\n34065")), rep("[EC_CI]", 3))
  expect_equal(safe_text(c("x 171003\u200b4065 y", "ro\u00adsa@x.ec", "\u200bhola")), c("x [EC_CI] y", "[EMAIL]", "\u200bhola"))
  same <- c("hc 450000 UFC", "HC 45000 UFC/mL", "HCO3 2400", "HC 12", "HC 24.50", "171-003-4066",
            "reunion at home", "PA 120-80-70", "10\n20\n30")
  expect_equal(safe_text(same), same)
  f <- safe_detect("x 171003\u200b4065 y")
  expect_equal(c(f$start, f$end), c(3L, 13L))
  letters <- safe_rules(extra = list(safe_rule("WARD", "Sala [A-Z]")))
  expect_equal(safe_text("Sala B", letters), "[WARD]")
})
