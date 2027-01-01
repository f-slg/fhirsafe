# fhirsafe: technical evidence

[Back to the README](../README.md) · [Español](EVIDENCIA.md)

This document is in `evidence/` and not in `docs/` because pkgdown uses `docs/` to
generate the website, and `.gitignore` excludes that folder.

Revision described: `b85bc2525c72bc9c5100ae36e910baf34332b519` (0.1.0.9000), with the same code as `3b96ffb`, published on `main`
on 31 December 2026. The audit was made on the previous one,
`4be6c083b078629d7af7fabc54b183741c96a78d`.

## Checked against

- Group sizes, risk and l-diversity agree with
  [sdcMicro](https://CRAN.R-project.org/package=sdcMicro) on 30 random tables. For advanced
  methods, use sdcMicro. The test `tests/testthat/test-risk.R` keeps a fixed table compared
  with sdcMicro 5.8.2.
- Check digits of seven countries agree with
  [python-stdnum](https://pypi.org/project/python-stdnum/).
- For more Latin American documents, see [latam-pii](https://github.com/roimerbautista/latam-pii).

These comparisons are earlier than this document. They were not repeated while writing it.

## Audit of 31 December 2026

It was made locally, with fictitious data, on `4be6c08`. It found five serious failures and several
medium and low ones. The serious ones and some of the medium ones are corrected in `b85bc25`:

| Failure in `4be6c08` | In `b85bc25` |
|---|---|
| Dates in another format (`14/03/2026`) came out complete | Removed |
| Numbers after abbreviations (`HC 452136`) were not masked | Masked |
| `text = "remove"` let objects and numbers through in text fields | Removed |
| Names in `gender`, `status`, `lotNumber`, `unit`, `state` or `version` | Mostly removed; cases remain in `unit`, `state`, versions and lots |
| `safe_suppress()` returned every column | It returns `keys` and `keep` |
| Identity numbers with decimals, exponent or sign were not marked | Marked `review` |
| `yr`, `yrs` and `anios` did not count as years | They count |
| `cell count 250000` was masked as a telephone | Not masked |

### Corrections of 1 January 2027 (`0f70acf`)

Each failure that the README declared open now has a test in `tests/testthat`. Besides, in 13
official HL7 R4 examples and the synthetic file, names, document numbers, ages and a date of 1930
were written in every kept field. No name or document of 8 digits or more came out without
`removed` or `review`. The numbers 95 and 97.5 pass in doses, frequencies and measurements with
their unit, where they are not ages. The test was made by the same team that wrote the code: it
is not an independent review.

What is still open is in [Known failures](../README.md#known-failures). The table above was
checked with both revisions.

What held up in the audit of `4be6c08`. These tests were not repeated with `b85bc25`:

| Test | Scope |
|---|---|
| No unknown element, extension, or top-level name or identifier came out | 12 resource types |
| `safe_suppress()` met the minimum group size **in the chosen columns** | 1,800 random tables |
| `safe_places()` left no small places exposed | 4,400 cases |
| Pseudonyms did not repeat | 300,000 |
| The error messages tested showed no data | The messages tested |
| The package's own tests passed | With jsonlite 2.1.0 |

Time observed in the audit: about 2.4 seconds per 1,000 small resources, on a single computer. When
repeated with other processes running, between 4 and 6 seconds of processor time, with no clear
difference between the two revisions.

## Checks made while writing the README

Computer: Ubuntu Linux with R 4.5.2.

- The failures that the README declares open were reproduced with `b85bc25`.
- Cases that the audit had not recorded were found: units in lower case or capitals (`JUANA PEREZ`),
  lots and versions with a digit (`Juana1`), and documents of 8 digits or fewer in numeric fields.
- The README examples were run; the published outputs are the ones obtained.
- The errors in the common errors table were provoked.

## Not checked

- Behaviour with large real files. It must not be tested while the open failures remain.
- The README examples on Windows and macOS.
- Whether the rule cited in the Ecuador list is still in force.
