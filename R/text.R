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

id_word <- paste0("(?i:c[e\u00e9]dula|identificaci[o\u00f3]n|identidad|c\\.? ?i\\.?|documento|",
                  "historia cl[i\u00ed]nica|h\\.? ?c\\.? ?(?:u|l)?\\.?|afiliad[oa]|ruc)")

# Order matters: the longest numbers are masked first.
patterns <- function() list(
  EMAIL = "[[:alnum:]._%+-]+@[[:alnum:]-]+(?:\\.[[:alnum:]-]+)+",
  EC_RUC = "(?<![0-9])[0-9]{10}[ -]?[0-9]{2}[1-9](?![0-9])",
  PHONE = paste0("(?<![0-9+])(?:\\+|00)?593[ .-]?\\(?0?\\)?[ .-]?[2-9](?:[ .-]?[0-9]){7,8}(?![0-9])",
                 "|(?<![0-9])\\(?09\\)?(?:[ .-]?[0-9]){8}(?![0-9])",
                 "|(?<![0-9])\\(?0[2-7]\\)?(?:[ .-]?[0-9]){7}(?![0-9])"),
  EC_CI = "(?<![0-9])[0-9]{9}[ -]?[0-9](?![0-9])"
)

find_text <- function(x) {
  # Matches of one string, as a data frame of type, start and end.
  found <- list()
  work <- x
  for (type in names(patterns())) {
    m <- gregexpr(patterns()[[type]], work, perl = TRUE)[[1L]]
    if (m[1L] < 0L) next
    size <- attr(m, "match.length")
    for (i in seq_along(m)) {
      from <- m[i]
      to <- from + size[i] - 1L
      hit <- substr(work, from, to)
      if (type == "EC_CI" && !safe_is_cedula(hit)) {
        before <- substr(x, max(1L, from - 40L), from - 1L)
        near <- paste0("(?<![[:alpha:]])", id_word, "[^0-9]{0,20}$")
        if (!grepl(near, before, perl = TRUE)) next
      }
      if (type == "EC_RUC" && !grepl("^(0[1-9]|1[0-9]|2[0-4]|30)", hit)) next
      found[[length(found) + 1L]] <- data.frame(type = type, start = from, end = to)
      # Same length, so later positions stay valid.
      substr(work, from, to) <- strrep("#", to - from + 1L)
    }
  }
  if (!length(found)) return(data.frame(type = character(), start = integer(), end = integer()))
  out <- do.call(rbind, found)
  out[order(out$start), , drop = FALSE]
}

#' Find or mask identifying numbers and e-mail addresses in text
#'
#' Looks for Ecuadorian cedulas and RUC numbers, telephone numbers and e-mail
#' addresses. A cedula with a correct check digit is found without any keyword;
#' one with a wrong digit is found only after words such as "cedula" or
#' "historia clinica".
#'
#' **It does not find names, addresses or dates.** Free text needs human review.
#'
#' @param x Character vector.
#' @return `safe_detect()` gives a data frame with the element (`row`), the
#'   `type` and the `start` and `end` positions, never the value. `safe_text()`
#'   gives `x` with each finding replaced by its type, such as `[EC_CI]`.
#' @examples
#' note <- "Historia clinica 1710034065, telefono 099 123 4567"
#' safe_detect(note)
#' safe_text(note)
#' @export
safe_detect <- function(x) {
  if (!is.character(x)) stop("`x` must be character.", call. = FALSE)
  rows <- lapply(seq_along(x), function(i) {
    if (is.na(x[i])) return(NULL)
    f <- find_text(enc2utf8(x[i]))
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
safe_text <- function(x) {
  if (!is.character(x)) stop("`x` must be character.", call. = FALSE)
  vapply(x, function(s) {
    if (is.na(s)) return(NA_character_)
    s <- enc2utf8(s)
    f <- find_text(s)
    for (i in rev(seq_len(nrow(f)))) {
      s <- paste0(substr(s, 1L, f$start[i] - 1L), "[", f$type[i], "]",
                  substr(s, f$end[i] + 1L, nchar(s)))
    }
    s
  }, character(1), USE.NAMES = FALSE)
}
