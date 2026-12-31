# fhirsafe: technical evidence

[Back to the README](../README.md) · [Español](EVIDENCIA.md)

This document is in `evidence/` and not in `docs/` because pkgdown uses `docs/` to
generate the website, and `.gitignore` excludes that folder.

Revision described: `4be6c083b078629d7af7fabc54b183741c96a78d` (0.1.0.9000).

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

It was made locally, with fictitious data. It found five serious failures and several medium and
low ones, described in [Known failures](../README.md#known-failures). None of them is corrected in
this revision.

What held up:

| Test | Scope |
|---|---|
| No unknown element, extension, or top-level name or identifier came out | 12 resource types |
| `safe_suppress()` met the minimum group size **in the chosen columns** | 1,800 random tables |
| `safe_places()` left no small places exposed | 4,400 cases |
| Pseudonyms did not repeat | 300,000 |
| The error messages tested showed no data | The messages tested |
| The package's own tests passed | With jsonlite 2.1.0 |

Observed time: about 2.4 seconds per 1,000 small resources, on a single computer.

## Checks made while writing the README

Computer: Ubuntu Linux with R 4.5.2.

- The serious failures, the medium ones and three of the four low ones were reproduced. The time was not measured again.
- The README examples were run; the published outputs are the ones obtained.
- The errors in the common errors table were provoked.

## Not checked

- Behaviour with large real files. It must not be tested while the serious failures remain.
- The README examples on Windows and macOS.
- Whether the rule cited in the Ecuador list is still in force.
