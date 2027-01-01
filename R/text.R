#' Validate Ecuadorian cedula numbers
#'
#' Checks length, province code, third digit and check digit. It does not say
#' whether the number was issued.
#'
#' @param x Character vector. Spaces, dots and hyphens are ignored.
#' @return Logical vector.
#' @examples
#' safe_is_cedula(c("1710034065", "1710034066"))
#' @export
safe_is_cedula <- function(x) {
  x <- gsub("[ .-]", "", as.character(x))
  ok <- !is.na(x) & grepl("^(0[1-9]|1[0-9]|2[0-4]|30)[0-5][0-9]{7}$", x)
  ok[ok] <- vapply(strsplit(x[ok], ""), function(d) {
    d <- as.integer(d)
    p <- d[1:9] * c(2L, 1L, 2L, 1L, 2L, 1L, 2L, 1L, 2L)
    p <- ifelse(p > 9L, p - 9L, p)
    (10L - sum(p) %% 10L) %% 10L == d[10L]
  }, logical(1))
  ok
}

# Words that announce an identity number, in several languages.
id_word <- paste0("(?i:c[e\u00e9]dula|identificaci[o\u00f3]n|identidad|identit(?:y|\u00e9)|identification|",
                  "national id|id number|c\\.? ?i\\.?|documento?|document|patient (?:id|no\\.?|number)|",
                  "medical record|mrn|passport|pasaporte|passeport|passaporte|",
                  "historia cl[i\u00ed]nica|h\\.? ?c\\.? ?(?:u|l)?\\.?|afiliad[oa]|prontu[a\u00e1]rio|",
                  "dni|nie|rut|run|cpf|curp|cuit|cuil|ruc|ssn|nhs|nir|social security|",
                  "s[e\u00e9]curit[e\u00e9] sociale)")

phone_word <- paste0("(?:t[e\u00e9]l[e\u00e9]?(?:f|ph)on[eo]?|tel|tlf|phone|mobile|mobil|m[o\u00f3]vil|",
                     "celular|cell(?! count)|whatsapp|fax|handy)")
near <- function(words) paste0("(?i)(?<![[:alpha:]])", words, "[^0-9]{0,20}$")

# Words that announce only a medical record, so that a short number is enough.
record_word <- paste0("(?<![[:alpha:]])(?:(?i:historia cl[i\u00ed]nica|medical record|patient (?:id|no\\.?|number)|",
                      "mrn|prontu[a\u00e1]rio)|H\\.? ?C\\.?(?: ?[UL]\\.?)?)")
# A count of colonies or a measure, not a document.
not_measure <- "(?![ ]*(?i:(?:ufc|cfu|mg|ml|mm|kg|colonias)\\b|g/|%))"

# Characters that are not seen and can split a number or a word.
unseen <- intToUtf8(c(0x00AD, 0x061C, 0x180E, 0x200B:0x200F, 0x202A:0x202E, 0x2060:0x2064, 0x2066:0x2069, 0xFEFF), multiple = TRUE)

# Digits of other scripts, wide spaces and special hyphens, one for one.
plain <- local({
  zero <- c(0x0660, 0x06F0, 0x0966, 0x09E6, 0x0E50, 0xFF10)
  from <- c(unlist(lapply(zero, function(z) z + 0:9)), 0x00A0, 0x202F, 0x2010, 0x2011, 0x2013, 0xFF0B, 0xFF20)
  from <- intToUtf8(from)
  to <- paste0(strrep("0123456789", length(zero)), "  ---+@")
  function(x) chartr(from, to, x)
})

weighted <- function(x, w) as.integer(strsplit(substr(x, 1L, length(w)), "")[[1L]]) * w
last <- function(x) substr(x, nchar(x), nchar(x))

check_cpf <- function(x) {
  if (length(unique(strsplit(x, "")[[1L]])) == 1L) return(FALSE)
  a <- (sum(weighted(x, 10:2)) * 10L) %% 11L %% 10L
  b <- (sum(weighted(x, 11:2)) * 10L) %% 11L %% 10L
  paste0(a, b) == substr(x, 10L, 11L)
}
check_rut <- function(x) {
  d <- rev(as.integer(strsplit(substr(x, 1L, nchar(x) - 1L), "")[[1L]]))
  r <- 11L - sum(d * rep_len(2:7, length(d))) %% 11L
  c(as.character(0:9), "K", "0")[r + 1L] == last(x)
}
check_cuit <- function(x) {
  r <- (11L - sum(weighted(x, c(5:2, 7:2))) %% 11L) %% 11L
  min(r, 9L) == last(x)
}
check_es <- function(x) {
  first <- match(substr(x, 1L, 1L), c("X", "Y", "Z"))
  if (!is.na(first)) x <- paste0(first - 1L, substr(x, 2L, 9L))
  letter <- as.integer(substr(x, 1L, 8L)) %% 23L + 1L
  substr("TRWAGMYFPDXBNJZSQVHLCKE", letter, letter) == last(x)
}
check_nhs <- function(x) (11L - sum(weighted(x, 10:2)) %% 11L) %% 11L == last(x)
check_nir <- function(x) {
  # Corsica uses letters: 2A counts as 19 and 2B as 18.
  x <- sub("2A", "19", sub("2B", "18", x))
  body <- as.numeric(substr(x, 1L, 13L))
  97 - body %% 97 == as.numeric(substr(x, 14L, 15L))
}

rule <- function(type, country, pattern, check = NULL, context = "fail") {
  list(type = type, country = country, pattern = pattern, check = check, context = context)
}

# `context` says when a word such as "cedula" or "passport" must come before:
# "never", "fail" (only when the check digit is wrong), "always" or "phone".
# Order matters: the first rule that matches takes the text.
built_in <- function() list(
  rule("EMAIL", "any", "[[:alnum:]._%+-]+@[[:alnum:]-]+(?:\\.[[:alnum:]-]+)+", context = "never"),
  # rosa(at)x.ec, rosa [arroba] x [punto] ec
  rule("EMAIL", "any", paste0("(?i)[[:alnum:]._%+-]+(?:\\s*[(\\[{]\\s*(?:at|arroba|@)\\s*[)\\]}]\\s*|\\s+arroba\\s+)[[:alnum:]-]+",
                              "(?:(?:\\.|\\s*[(\\[{]\\s*(?:dot|punto|ponto|\\.)\\s*[)\\]}]\\s*|\\s+punto\\s+)[[:alnum:]-]+)+"), context = "never"),
  rule("PHONE", "any", "(?<![0-9+])(?:\\+|00)[1-9](?:[ .()-]{0,2}[0-9]){7,14}(?![0-9])", context = "never"),
  rule("FR_NIR", "FR", "(?<![0-9])[1-478] ?[0-9]{2} ?[0-9]{2} ?(?:[0-9]{2}|2[AB]) ?[0-9]{3} ?[0-9]{3} ?[0-9]{2}(?![0-9])", check_nir),
  rule("MX_CURP", "MX", "(?<![[:alnum:]])[A-Z]{4}[0-9]{6}[HMX][A-Z]{5}[A-Z0-9][0-9](?![[:alnum:]])", context = "never"),
  rule("EC_RUC", "EC", "(?<![0-9])(?:0[1-9]|1[0-9]|2[0-4]|30)[0-9]{8}[ -]?[0-9]{2}[1-9](?![0-9])", context = "never"),
  rule("PHONE", "EC", paste0("(?<![0-9])593[ .-]?\\(?0?\\)?[ .-]?[2-9](?:[ .-]?[0-9]){7,8}(?![0-9])",
                             "|(?<![0-9])\\(?09\\)?(?:[ .-]?[0-9]){8}(?![0-9])",
                             "|(?<![0-9])\\(?0[2-7]\\)?(?:[ .-]?[0-9]){7}(?![0-9])"), context = "never"),
  rule("BR_CPF", "BR", "(?<![0-9])[0-9]{3}\\.?[0-9]{3}\\.?[0-9]{3}[- ]?[0-9]{2}(?![0-9])", check_cpf),
  rule("AR_CUIT", "AR", "(?<![0-9])(?:2[03-7]|3[034])[- ]?[0-9]{8}[- ]?[0-9](?![0-9])", check_cuit),
  rule("EC_CI", "EC", "(?<![0-9])[0-9]{9}[ -]?[0-9](?![0-9])", safe_is_cedula),
  # With hyphens in other places or cut at the end of a line.
  rule("EC_CI", "EC", "(?<![0-9-])[0-9](?:(?:-|-?[ ]*\\r?\\n[ ]*)?[0-9]){9}(?![0-9-])", safe_is_cedula),
  rule("GB_NHS", "GB", "(?<![0-9])[0-9]{3}[ -]?[0-9]{3}[ -]?[0-9]{4}(?![0-9])", check_nhs),
  rule("ES_ID", "ES", "(?<![[:alnum:]])(?:[0-9]{8}|[XYZ][ -]?[0-9]{7})[ -]?[TRWAGMYFPDXBNJZSQVHLCKE](?![[:alnum:]])", check_es),
  rule("US_SSN", "US", "(?<![0-9-])(?!000|666|9)[0-9]{3}-(?!00)[0-9]{2}-(?!0000)[0-9]{4}(?![0-9-])", context = "never"),
  rule("CL_RUT", "CL", "(?<![0-9.])[0-9]{1,2}(?:\\.[0-9]{3}){2}-[0-9Kk](?![[:alnum:]])|(?<![0-9])[0-9]{7,8}-[0-9Kk](?![[:alnum:]])", check_rut),
  # Any other country: a local telephone, or a number of six digits or more, after an announcing word.
  rule("PHONE", "any", "(?<![0-9])\\(?[0-9](?:[ .()/-]{0,2}[0-9]){5,13}(?![0-9])", context = "phone"),
  rule("ID", "any", paste0("(?<![[:alnum:]])[A-Z]{0,3}[ -]?[0-9](?:[ .-]?[0-9]){5,17}(?:-?[0-9A-Z])?+(?![[:alnum:]])", not_measure), context = "always"),
  rule("ID", "any", paste0(record_word, "(?:[ ]*(?:n\\.?[ ]*[\u00ba\u00b0]|n\\.|no\\.|nro\\.?|num\\.?|#|:|-))*[ ]*\\K[0-9]{3,5}(?![0-9]|[.,/][0-9])", not_measure), context = "never")
)

#' Rules that find identifying numbers in text
#'
#' `safe_rules()` gives the rules for the countries asked for, together with
#' those that serve anywhere: e-mail addresses, international telephone
#' numbers, and any long number that follows a word such as "passport",
#' "patient id", "historia clinica" or "phone". Those words are looked for in
#' English, Spanish, Portuguese and French; for other languages add a rule. `safe_rule()` makes a rule for a
#' document that is not included.
#'
#' Included documents: Argentina (CUIT/CUIL), Brazil (CPF), Chile (RUT),
#' Ecuador (cedula, RUC, local telephones), France (NIR), Mexico (CURP), Spain
#' (DNI/NIE), United Kingdom (NHS number) and United States (SSN).
#'
#' @param countries Two-letter country codes, `"all"` or `character()` for only
#'   the rules that serve anywhere.
#' @param extra A list of rules made with `safe_rule()`. They are tried first.
#' @param type Name shown in place of the number, in capital letters.
#' @param pattern Regular expression (Perl style).
#' @param check Optional function that receives the match without spaces, dots
#'   or hyphens, and returns `TRUE` when its check digit is right. When it is
#'   wrong, the number is masked only after an announcing word.
#' @return A `safe_rules` object, or one rule.
#' @examples
#' safe_rules("BR")
#' safe_text("CPF 111.444.777-35", safe_rules("BR"))
#'
#' # A hospital number such as HX-20431
#' own <- safe_rule("HOSPITAL_ID", "HX-[0-9]{5}")
#' safe_text("Record HX-20431", safe_rules(extra = list(own)))
#' @export
safe_rules <- function(countries = "all", extra = list()) {
  all <- built_in()
  known <- setdiff(unique(vapply(all, `[[`, "", "country")), "any")
  if (!is.character(countries) || anyNA(countries)) stop("`countries` must be character.", call. = FALSE)
  if (identical(countries, "all")) countries <- known
  countries <- toupper(countries)
  new <- setdiff(countries, known)
  if (length(new)) {
    stop("No rules for: ", paste(new, collapse = ", "), ". Included: ", paste(sort(known), collapse = ", "),
         ". Use safe_rule() to add one.", call. = FALSE)
  }
  ok <- is.list(extra) && all(vapply(extra, function(r) inherits(r, "safe_rule"), logical(1)))
  if (!ok) stop("`extra` must be a list of rules made with safe_rule().", call. = FALSE)
  keep <- vapply(all, function(r) r$country %in% c("any", countries), logical(1))
  structure(c(lapply(extra, unclass), all[keep]), class = "safe_rules")
}

#' @rdname safe_rules
#' @export
safe_rule <- function(type, pattern, check = NULL) {
  if (!is.character(type) || length(type) != 1L || !grepl("^[A-Z][A-Z0-9_]*$", type)) {
    stop("`type` must be one name in capital letters, digits and _.", call. = FALSE)
  }
  valid <- is.character(pattern) && length(pattern) == 1L && !is.na(pattern) && nzchar(pattern) &&
    !inherits(try(suppressWarnings(regexpr(pattern, "", perl = TRUE)), silent = TRUE), "try-error")
  if (!valid || regexpr(pattern, "", perl = TRUE) > 0L) {
    stop("`pattern` must be one valid regular expression that does not match empty text.", call. = FALSE)
  }
  if (!is.null(check) && !is.function(check)) stop("`check` must be a function.", call. = FALSE)
  structure(rule(type, "own", pattern, check, if (is.null(check)) "never" else "fail"), class = "safe_rule")
}

#' @export
print.safe_rules <- function(x, ...) {
  cat("<safe_rules: ", paste(unique(vapply(x, `[[`, "", "type")), collapse = ", "), ">\n", sep = "")
  invisible(x)
}

check_rules <- function(rules) {
  if (!inherits(rules, "safe_rules")) stop("`rules` must come from safe_rules().", call. = FALSE)
}

find_text <- function(x, rules) {
  # Matches of one string, as a data frame of type, start and end.
  found <- list()
  # Look without the characters that are not seen; the positions are those of `x`.
  place <- NULL
  if (!all(charToRaw(x) < as.raw(128L))) {
    letters <- strsplit(x, "", fixed = TRUE)[[1L]]
    place <- which(!letters %in% unseen)
    if (length(place) == length(letters)) place <- NULL else x <- paste(letters[place], collapse = "")
  }
  x <- work <- plain(x)
  # Without digits there is no number to find, and every rule looks for one,
  # except those for e-mail addresses and the ones made by the user.
  if (!grepl("[0-9]", x)) rules <- Filter(function(r) r$type == "EMAIL" || r$country == "own", rules)
  near_id <- near(id_word)
  near_phone <- near(phone_word)
  for (r in rules) {
    m <- gregexpr(r$pattern, work, perl = TRUE)[[1L]]
    if (m[1L] < 0L) next
    size <- attr(m, "match.length")
    for (i in seq_along(m)) {
      from <- m[i]
      to <- from + size[i] - 1L
      if (r$context != "never") {
        sure <- r$context == "fail" && isTRUE(r$check(toupper(gsub("[ .\r\n-]", "", substr(work, from, to)))))
        words <- if (r$context == "phone") near_phone else near_id
        # In "HC 452136" the letters are the announcing word, not a part of the
        # number as in "AB1234567".
        letters <- regmatches(substr(work, from, to),
                              regexpr("^[A-Z]+[ -]?", substr(work, from, to), perl = TRUE))
        if (length(letters) && grepl(words, letters, perl = TRUE)) {
          from <- from + nchar(letters)
          sure <- TRUE
        }
        if (!sure && !grepl(words, substr(x, max(1L, from - 45L), from - 1L), perl = TRUE)) next
      }
      found[[length(found) + 1L]] <- data.frame(type = r$type, start = from, end = to)
      # Same length, so later positions stay valid.
      substr(work, from, to) <- strrep("#", to - from + 1L)
    }
  }
  if (!length(found)) return(data.frame(type = character(), start = integer(), end = integer()))
  out <- do.call(rbind, found)
  if (!is.null(place)) {
    out$start <- place[out$start]
    out$end <- place[out$end]
  }
  out[order(out$start), , drop = FALSE]
}

#' Find or mask identifying numbers and e-mail addresses in text
#'
#' Looks for e-mail addresses, telephone numbers and the identity documents in
#' [safe_rules()]. A number with a correct check digit is found without any
#' announcing word; one with a wrong digit, only after a word such as "cedula",
#' "passport" or "patient id".
#'
#' **It does not find names, addresses or dates.** Free text needs human review.
#'
#' @param x Character vector.
#' @param rules Rules from [safe_rules()]. By default, those of every country
#'   included.
#' @return `safe_detect()` gives a data frame with the element (`row`), the
#'   `type` and the `start` and `end` positions, never the value. `safe_text()`
#'   gives `x` with each finding replaced by its type, such as `[EC_CI]`.
#' @examples
#' note <- "Historia clinica 1710034065, telefono +593 99 123 4567"
#' safe_detect(note)
#' safe_text(note)
#' safe_text("Passport no. AB1234567")
#' @export
safe_detect <- function(x, rules = safe_rules()) {
  if (!is.character(x)) stop("`x` must be character.", call. = FALSE)
  check_rules(rules)
  rows <- lapply(seq_along(x), function(i) {
    if (is.na(x[i])) return(NULL)
    f <- find_text(enc2utf8(x[i]), rules)
    if (nrow(f)) cbind(row = i, f)
  })
  out <- do.call(rbind, rows)
  if (is.null(out)) {
    out <- data.frame(row = integer(), type = character(), start = integer(), end = integer())
  }
  rownames(out) <- NULL
  out
}

#' @rdname safe_detect
#' @export
safe_text <- function(x, rules = safe_rules()) {
  if (!is.character(x)) stop("`x` must be character.", call. = FALSE)
  check_rules(rules)
  vapply(x, function(s) {
    if (is.na(s)) return(NA_character_)
    s <- enc2utf8(s)
    f <- find_text(s, rules)
    for (i in rev(seq_len(nrow(f)))) {
      s <- paste0(substr(s, 1L, f$start[i] - 1L), "[", f$type[i], "]",
                  substr(s, f$end[i] + 1L, nchar(s)))
    }
    s
  }, character(1), USE.NAMES = FALSE)
}
