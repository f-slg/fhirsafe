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
