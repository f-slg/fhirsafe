# fhirsafe <img src="man/figures/logo.png" align="right" height="120" alt="fhirsafe hexagonal logo" />

**Pseudonymize HL7® FHIR® R4 resources in R, measure who could still be recognised, and document it. For any country.**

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
- **Shorter dates.** Birth dates keep the year, and nothing above 89 years of
  age; other dates keep year and month.
- **Text.** Removed by default. It can be kept after masking e-mail addresses,
  telephones and identity numbers.
- **Measured risk.** How many people are alone in their group, k-anonymity,
  l-diversity, and suppression until every group has k people.
- **Draft protocol** in English or Spanish, with the settings, the risk and the
  questions that a person must answer.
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

people <- safe_people("safe.ndjson")            # one row per patient
people$age <- safe_age(people$birth_year, year = 2026)
keys <- c("gender", "age", "state")             # what an outsider could know
safe_risk(people, keys, k = 5, sensitive = "diagnoses")

shared <- safe_suppress(people, keys, k = 5)    # hides rare combinations
risk <- safe_risk(shared, keys)
safe_protocol("protocol.md", report, risk)
```

With so few fictitious patients, `safe_suppress()` leaves nobody and the last
two lines stop: use a file with more people.

## Any country

| | |
|---|---|
| Works anywhere | Closed list, pseudonyms, dates, ages, risk, protocol, e-mail, international telephones, and numbers after words such as "passport" or "patient id" (English, Spanish, Portuguese, French) |
| Identity numbers included | Argentina, Brazil, Chile, Ecuador, France, Mexico, Spain, United Kingdom, United States |
| Your own document | `safe_rules(extra = list(safe_rule("HOSPITAL_ID", "HX-[0-9]{5}")))` |
| Small places | `safe_places()` takes the divisions and population of any country; for Ecuador they come from [pobecu](https://github.com/f-slg/pobecu) |
| Legal list in the protocol | Ecuador only. The rest of the document is general |

`safe_policy()` lists what is kept for Patient, Encounter, Observation,
Condition, Procedure, Immunization, MedicationRequest, AllergyIntolerance,
DiagnosticReport, Practitioner, Organization and Location.

## Limits

- **It does not find names, addresses or dates in text.** With `text = "mask"`,
  a person must review the result.
- Descriptions of codes (`Coding.display`) are kept, masked. If your system
  writes names there, they will stay.
- Risk is measured only for the facts you choose, supposing the attacker knows
  the person is in the data. Leaving one out gives false calm. It does not cover
  text, links with other data or repeated releases.
- `safe_suppress()` protects the table it returns, **not the NDJSON file**. To
  share the resources themselves, their remaining risk must be judged apart.
- A state or region can itself have few people in some countries.
- Whoever has the key can check whether a known id is in the data.
- References with a full URL, `urn:uuid` or contained resources are removed.

## Checked against

Group sizes, risk and l-diversity agree with
[sdcMicro](https://CRAN.R-project.org/package=sdcMicro) on 30 random tables;
use sdcMicro for advanced methods. Check digits of seven countries agree with
[python-stdnum](https://pypi.org/project/python-stdnum/). For more Latin
American documents, see [latam-pii](https://github.com/roimerbautista/latam-pii).

Related packages: [fhirbuild](https://github.com/f-slg/fhirbuild),
[fhircore](https://github.com/f-slg/fhircore),
[fhiretl](https://github.com/f-slg/fhiretl),
[fhirviews](https://github.com/f-slg/fhirviews),
[fhircdm](https://github.com/f-slg/fhircdm),
[fhirstack](https://github.com/f-slg/fhirstack).

MIT license. HL7® and FHIR® are registered trademarks of Health Level Seven
International. Their use does not constitute endorsement by HL7.
