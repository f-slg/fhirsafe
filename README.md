# fhirsafe <img src="man/figures/logo.png" align="right" height="120" alt="fhirsafe hexagonal logo" />

**Pseudonymize HL7® FHIR® R4 resources in R before analysing or sharing them.**

[Español](README.es.md) · [Website (Spanish)](https://f-slg.github.io/fhirsafe/)

> **Development version, not on CRAN.** Tested only with fictitious data. The
> output is pseudonymized, **not anonymous**, and does not by itself meet any
> law. Do not use it yet with real records.

## What it does

- **Closed list.** Only listed elements stay. Names, identifiers, telephones,
  addresses, narrative, extensions and anything unexpected are removed and
  reported, without showing values.
- **Links still work.** Ids and references become HMAC-SHA-256 pseudonyms made
  with a secret key.
- **Shorter dates.** Birth dates keep the year; other dates keep year and month.
- **Text.** Removed by default. It can be kept after masking Ecuadorian cédulas,
  RUC numbers, telephones and e-mail addresses.
- **Stops when in doubt**: unsupported resources, `modifierExtension`, invalid
  JSON or an output file that already exists.

## Install

```r
install.packages("remotes")
remotes::install_github("f-slg/fhirsafe")
```

## Example

```r
library(fhirsafe)

key <- safe_key("project.key", create = TRUE)   # keep it apart from the data
input <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")

report <- safe_ndjson(input, "safe.ndjson", key)
report

safe_text("Historia clínica 1710034065, tel. 099 123 4567")
#> "Historia clínica [EC_CI], tel. [PHONE]"
```

`safe_policy()` lists what is kept for Patient, Encounter, Observation,
Condition, Procedure, Immunization, MedicationRequest, AllergyIntolerance,
DiagnosticReport, Practitioner, Organization and Location.

## Limits

- **It does not find names, addresses or dates in text.** With `text = "mask"`,
  a person must review the result.
- Descriptions of codes (`Coding.display`) are kept, masked. If your system
  writes names there, they will stay.
- Rare diagnoses, small places and dates can still single out a person. Risk is
  not measured yet.
- Whoever has the key can check whether a known id is in the data.
- References with a full URL, `urn:uuid` or contained resources are removed.

## Next

Grouping small places with [pobecu](https://github.com/f-slg/pobecu), risk
measurement with [sdcMicro](https://CRAN.R-project.org/package=sdcMicro), and a
draft of the technical protocol. For identity numbers of other Latin American
countries, see [latam-pii](https://github.com/roimerbautista/latam-pii).

Related packages: [fhirbuild](https://github.com/f-slg/fhirbuild),
[fhircore](https://github.com/f-slg/fhircore),
[fhiretl](https://github.com/f-slg/fhiretl),
[fhirviews](https://github.com/f-slg/fhirviews),
[fhircdm](https://github.com/f-slg/fhircdm),
[fhirstack](https://github.com/f-slg/fhirstack).

MIT license. HL7® and FHIR® are registered trademarks of Health Level Seven
International. Their use does not constitute endorsement by HL7.
