#' Secret key for pseudonyms
#'
#' Reads a key file, or creates it with 32 random bytes when it does not exist.
#' The same key always gives the same pseudonyms; anyone holding it can test
#' guesses about an identity, so store it apart from the data and never share
#' or publish it.
#'
#' @param file Path of the key file. With `NULL`, a key that lives only in this
#'   session.
#' @param create Create the file when it does not exist. An existing file is
#'   never overwritten. There is a warning when other accounts can use it.
#' @return A `safe_key` object. Printing it does not show the key.
#' @examples
#' key <- safe_key()
#' key
#' @export
safe_key <- function(file = NULL, create = FALSE) {
  if (is.null(file)) return(new_key(openssl::rand_bytes(32L)))
  if (!is.character(file) || length(file) != 1L || is.na(file) || !nzchar(file)) {
    stop("`file` must be one path.", call. = FALSE)
  }
  if (file.exists(file)) {
    # In Windows the mode does not tell who can read the file.
    if (.Platform$OS.type == "unix" && bitwAnd(as.integer(file.mode(file)), strtoi("077", 8L)) > 0L) {
      warning("Other accounts can read or change the key file. Use Sys.chmod(file, \"600\").", call. = FALSE)
    }
    hex <- trimws(readLines(file, n = 1L, warn = FALSE))
    if (length(hex) != 1L || !grepl("^[0-9a-f]{64}$", hex)) {
      stop("The key file does not contain a fhirsafe key.", call. = FALSE)
    }
    at <- seq(1L, 63L, 2L)
    return(new_key(as.raw(strtoi(substring(hex, at, at + 1L), 16L))))
  }
  if (!isTRUE(create)) {
    stop("The key file does not exist. Use create = TRUE to make a new key.", call. = FALSE)
  }
  bytes <- openssl::rand_bytes(32L)
  old <- Sys.umask("077")
  on.exit(Sys.umask(old))
  writeLines(paste(as.character(bytes), collapse = ""), file)
  new_key(bytes)
}

new_key <- function(bytes) structure(list(bytes = bytes), class = "safe_key")

#' @export
print.safe_key <- function(x, ...) {
  cat("<safe_key: 32 secret bytes, not shown>\n")
  invisible(x)
}

#' @export
format.safe_key <- function(x, ...) "<safe_key>"

check_key <- function(key) {
  if (!inherits(key, "safe_key") || !is.raw(key$bytes) || length(key$bytes) != 32L) {
    stop("`key` must come from safe_key().", call. = FALSE)
  }
}

#' Keyed pseudonym of a resource identity
#'
#' HMAC-SHA-256 of the resource type and id, shortened to 40 hexadecimal
#' characters. It is a valid FHIR id.
#'
#' @param type Resource type, such as `"Patient"`.
#' @param id Character vector of ids.
#' @param key A key from [safe_key()].
#' @return Character vector of pseudonyms.
#' @examples
#' key <- safe_key()
#' safe_id("Patient", c("demo-p1", "demo-p2"), key)
#' @export
safe_id <- function(type, id, key) {
  check_key(key)
  if (!is.character(type) || length(type) != 1L || is.na(type) ||
      !is.character(id) || anyNA(id)) {
    stop("`type` and `id` must be character, without missing values.", call. = FALSE)
  }
  if (!length(id)) return(character())
  substr(as.character(openssl::sha256(paste0(type, "/", id), key = key$bytes)), 1L, 40L)
}
