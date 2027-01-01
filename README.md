# fhirsafe <img src="man/figures/logo.png" align="right" height="120" alt="fhirsafe hexagonal logo" />

**Pseudonymize HL7® FHIR® R4 resources in R, measure who could still be recognised, and help document it.**

[Español](README.es.md) · [Website (Spanish)](https://f-slg.github.io/fhirsafe/) · [Security](SECURITY.md) · [News](NEWS.md) · [Technical evidence](evidence/EVIDENCE.md)

> **Do not use this package with real data.** This is development version
> 0.1.0.9000. It is not on CRAN and has only been tested with fictitious data. An
> audit found serious failures, already corrected, but **nobody independent has
> reviewed it and there are still cases in which data get out without a warning**. Read
> [Known failures](#known-failures) and [which revision to install](#installation).
> The result is pseudonymized, **not anonymous**, and does not by itself meet any law.

## Contents

- [What problem it solves](#what-problem-it-solves)
- [Known failures](#known-failures)
- [How to review the result by hand](#how-to-review-the-result-by-hand)
- [Basic concepts](#basic-concepts)
- [Installation](#installation)
- [First steps](#first-steps)
- [Complete walkthrough](#complete-walkthrough)
- [Function reference](#function-reference)
- [Where it fits in the package family](#where-it-fits-in-the-package-family)
- [Input and output formats](#input-and-output-formats)
- [Common errors](#common-errors)
- [Frequently asked questions](#frequently-asked-questions)
- [Security, privacy and limits](#security-privacy-and-limits)
- [Status and evidence](#status-and-evidence)
- [Development, citation and license](#development-citation-and-license)

## What problem it solves

Imagine a hospital with a file of patients, diagnoses and measurements. Someone
wants to count how many people have diabetes by age and province. That does not
require names, identity numbers or telephones.

fhirsafe helps in three steps:

1. **Remove and replace.** It keeps only the fields on a closed list, replaces
   each identity with a code made with a secret key, and shortens dates.
2. **Measure.** It counts how many people are alone, or nearly alone, when facts
   such as sex, age and province are combined.
3. **Document.** It writes a draft protocol with what was done, the measured
   risk and the questions that a person must answer.

| Use it to | Do not use it to |
|---|---|
| Learn and teach pseudonymization with fictitious data | Process real patient data, for now |
| Try a FHIR workflow before you have data | Claim that data are anonymous |
| Measure k-anonymity in a table with one row per person | Replace human or legal review |
| Prepare a draft technical protocol | Find names, addresses or dates inside text |

## Known failures

The failures of the audit of 31 December 2026 and those listed in this section until
1 January 2027 are corrected: names in codes, units, places and catalogues; ages in months or
without a unit; birth dates written as results, and split numbers. The detail is in
[NEWS.md](NEWS.md).

Even so, **fhirsafe must not yet be used with real data**: it has been tested only with
fictitious data and nobody independent has reviewed it. A clean report does not prove that the
file is clean.

### What it does with what it cannot check

| Where | What happens |
|---|---|
| Code of an HL7 list, or written as in LOINC, SNOMED CT, ICD, ATC, CVX, RxNorm or NDC | Kept; removed when it is not in the list or does not have that form |
| Local code, another catalogue (`system`), another unit, state or country | Kept and marked `review`, or removed when it looks like a name or a date |
| Description of a code (`display`) | Removed. With `text = "mask"` it is kept, without looking for names |
| Age above 89, in years, months, weeks or days | Removed |
| Whole number from 90 to 130 without a unit | Kept and marked `review` |
| Whole number of 6 digits or more (7 with a unit) | Kept and marked `review` |
| Date more than 89 years ago | Removed |

Once a person has looked at a marked value, it can be accepted with `allow`; for example,
`allow = c("http://hospital.example/laboratory", "Bavaria")`.

Check it yourself with these fictitious resources:

```r
library(fhirsafe)

folder <- tempfile("fhirsafe-")       # temporary folder for the tests
dir.create(folder)
key <- safe_key()                     # a key that lasts only for this session

bad <- c(
  '{"resourceType":"Patient","id":"m1","address":[{"state":"Juana Perez"}]}',
  '{"resourceType":"Condition","id":"m2","code":{"coding":[{"code":"E11","display":"Juana Perez"}]}}',
  '{"resourceType":"Condition","id":"m3","onsetDateTime":"1930-05-03"}',
  '{"resourceType":"Observation","id":"m4","valueQuantity":{"value":1710034065.0}}',
  '{"resourceType":"Observation","id":"m5","valueQuantity":{"value":7,"unit":"JUANA PEREZ"}}',
  '{"resourceType":"Observation","id":"m6","valueInteger":95}',
  '{"resourceType":"Observation","id":"m7","effectiveDateTime":"14/03/2026"}')
bad_input <- file.path(folder, "bad.ndjson")
bad_output <- file.path(folder, "bad-output.ndjson")
writeLines(bad, bad_input)

bad_report <- safe_ndjson(bad_input, bad_output, key, shuffle = FALSE)  # in order, so that this example always gives the same
bad_report
#>    action                            path n
#> 1 removed   Condition.code.coding.display 1
#> 2 removed         Condition.onsetDateTime 1
#> 3 removed   Observation.effectiveDateTime 1
#> 4  review        Observation.valueInteger 1
#> 5  review  Observation.valueQuantity.unit 1
#> 6  review Observation.valueQuantity.value 1
#> 7  review           Patient.address.state 1
cat(gsub('"id":"[0-9a-f]+"', '"id":"..."', readLines(bad_output)), sep = "\n")
#> {"resourceType":"Patient","id":"...","address":[{"state":"Juana Perez"}]}
#> {"resourceType":"Condition","id":"...","code":{"coding":[{"code":"E11"}]}}
#> {"resourceType":"Condition","id":"..."}
#> {"resourceType":"Observation","id":"...","valueQuantity":{"value":1710034065.0}}
#> {"resourceType":"Observation","id":"...","valueQuantity":{"value":7,"unit":"JUANA PEREZ"}}
#> {"resourceType":"Observation","id":"...","valueInteger":95}
#> {"resourceType":"Observation","id":"..."}
```

Everything doubtful was removed or marked. What is marked **is still in the file**: the name in
`state` and the one in `unit` get out if nobody looks at the report.

### Data that can still get out without a warning

| Where | Example |
|---|---|
| Names, addresses and dates inside a text, with `text = "mask"` | `Juana Perez nació el 14/03/1950` |
| Number of 5 digits or fewer in a numeric field (6 with a unit) | `45213` in `valueQuantity` |
| Document number with the same form as a code of the declared catalogue | `4521367` as an RxNorm code |
| Local code of one or two letters, or of 4 digits or fewer | `JP`, `4521` |
| Lot or version with digits and up to 3 letters together | `ANA1` |
| Month of birth written as a result without a code that says so, or as the onset of a disease | `onsetDateTime`: `1990-05-03` becomes `1990-05` |
| Correct data that single someone out because they are rare | An infrequent diagnosis in a small town |

### Others

- `safe_risk()` measures only the columns you choose. What you leave out does not count.
- `safe_text()` does not see record numbers of 1 or 2 digits, or short documents without an announcing word.
- On Windows, who can read the key file is not checked.
- It is slow with large files: about 3 seconds per 1,000 small resources on a single computer.

## How to review the result by hand

This function lists the distinct values left in each field of the file. Always
use it after `safe_ndjson()` and before deleting the test files. What it prints
can be sensitive: do not paste it into e-mails or public issues.

```r
values <- function(file) {
  walk <- function(x, path) {
    if (!is.list(x)) return(data.frame(path = path, value = as.character(x)))
    sub <- if (is.null(names(x))) rep("", length(x)) else paste0(".", names(x))
    do.call(rbind, Map(function(v, s) walk(v, paste0(path, s)), x, sub))
  }
  rows <- lapply(readLines(file, encoding = "UTF-8"), function(line) {
    r <- jsonlite::parse_json(line)
    walk(r[setdiff(names(r), c("resourceType", "id"))], r$resourceType)
  })
  all <- unique(do.call(rbind, unname(rows)))
  rownames(all) <- NULL
  all
}

v <- values(bad_output)
v
#>                              path       value
#> 1           Patient.address.state Juana Perez
#> 2      Condition.code.coding.code         E11
#> 3 Observation.valueQuantity.value  1710034065
#> 4 Observation.valueQuantity.value           7
#> 5  Observation.valueQuantity.unit JUANA PEREZ
#> 6        Observation.valueInteger          95
```

Then look for suspicious values in four passes:

```r
# 1. Numbers of 5 digits or more and complete dates
number <- grepl("[0-9]{5,}", v$value)
date <- grepl("[0-9]{1,4}[/.-][0-9]{1,2}[/.-][0-9]{1,4}", v$value)
v[number | date, ]
#>                              path      value
#> 3 Observation.valueQuantity.value 1710034065

# 2. Fields that can hold a name: read them one by one
v[grepl("[.](display|code|system|version|unit|lotNumber|state|country)$", v$path), ]
#>                             path       value
#> 1          Patient.address.state Juana Perez
#> 2     Condition.code.coding.code         E11
#> 5 Observation.valueQuantity.unit JUANA PEREZ

# 3. Numbers that could be an age above 89
n <- suppressWarnings(as.numeric(v$value))
v[!is.na(n) & n >= 90 & n <= 125, ]
#>                       path value
#> 6 Observation.valueInteger    95

# 4. Dates more than 89 years ago
year <- suppressWarnings(as.integer(sub("^([0-9]{4})-.*", "\\1", v$value)))
v[grepl("^[0-9]{4}-", v$value) & year < 2026 - 89, ]
#> [1] path  value
#> <0 rows> (or 0-length row.names)
```

The third pass does not see ages in months: look also at the units in the second one.
A weight of 95 kg will appear in the third and a SNOMED CT code in the first; they are not errors.

Also review everything that the report marks `review`:

```r
subset(bad_report, action == "review")
#>   action                            path n
#> 4 review        Observation.valueInteger 1
#> 5 review  Observation.valueQuantity.unit 1
#> 6 review Observation.valueQuantity.value 1
#> 7 review           Patient.address.state 1
```

These searches help, but they guarantee nothing. Read the complete list of
values before deciding.

## Basic concepts

| Term | What it means here |
|---|---|
| **FHIR R4** | An HL7 standard for exchanging health data. R4 is one of its versions |
| **Resource** | A record in JSON format: a patient (`Patient`), a visit (`Encounter`), a measurement (`Observation`) |
| **Reference** | The link between records, such as `"reference":"Patient/demo-p1"` |
| **NDJSON** | A text file with one complete JSON resource on each line |
| **Code (`Coding`)** | A value from a catalogue, such as `E11` in ICD-10, with its `system`, `code` and `display` |
| **Pseudonym** | A code that replaces the identity. The same identity and the same key always give the same code |
| **HMAC-SHA-256** | The calculation that makes the pseudonym from the secret key |
| **Anonymous data** | Data that no longer allow anyone to be recognised. **fhirsafe does not guarantee this** |
| **Quasi-identifier (`keys`)** | A fact that does not identify on its own, but does in combination: sex, age, province |
| **k-anonymity** | Each combination of those facts is shared by at least *k* people |
| **l-diversity** | Within each group there are several values of the sensitive fact. If everyone shares the diagnosis, knowing the group reveals it |
| **Suppression** | Emptying values or leaving people out so that no small groups remain |

## Installation

You need **R 4.1.0 or later**. Dependencies: `jsonlite`, `openssl` and `utils`
(the last one comes with R). `testthat` is needed only for the tests.

Install the revision that this document describes. `remotes` also installs the dependencies:

```r
install.packages("remotes")   # only once
remotes::install_github("f-slg/fhirsafe@0f70acf07b8b5b339ef5dae9ef6f74fb99f8705a", upgrade = "never")
```

> **Do not install revisions from before 1 January 2027**, such as `4be6c08` or
> `3b96ffb7`: they let names and ages out without a warning.

| System | What may be needed |
|---|---|
| **Windows and macOS** | CRAN usually offers `jsonlite` and `openssl` already compiled. fhirsafe has no code to compile |
| **Linux** | If `openssl` is compiled on your computer, first install its development library: `libssl-dev` on Debian and Ubuntu, `openssl-devel` on Fedora |

Check that it worked:

```r
packageVersion("fhirsafe")
#> [1] '0.1.0.9000'
safe_text("Write to person@example.org")
#> [1] "Write to [EMAIL]"
```

If you see the version and `[EMAIL]`, the installation works. The number 0.1.0.9000 is the same
before and after the corrections. To know whether you have them, check that the argument `keep` exists:

```r
"keep" %in% names(formals(safe_suppress))
#> [1] TRUE
```

If you get `FALSE`, you have an earlier revision, with the serious failures.

## First steps

Protect a single resource. Everything is fictitious:

```r
patient <- '{"resourceType":"Patient","id":"demo-p1","gender":"female",
  "name":[{"family":"Example"}],"birthDate":"1980-05-03",
  "address":[{"line":["123 Fictitious Street"],"city":"Quito","state":"Pichincha"}]}'

protected <- safe_resource(patient, key)
#> Error: `key` must come from safe_key().
protected
#> Error: object 'protected' not found
```

What changed:

- `id` is now a 40-character code. Yours will be different, because the key is different.
- Only the year of birth remains.
- The name, the street and the city are gone.

The report says what was removed and never shows the values:

```r
attr(protected, "report")
#> Error: object 'protected' not found
```

The report does **not** count shortened dates or replaced identities.

## Complete walkthrough

The case: a table to study diagnoses by sex, age group and province, with at
least 5 people in each group.

### Step 1. Create fictitious data

There are 36 invented patients and their diagnoses. One person was born in 1931.

```r
n <- 36
sex <- rep(c("female", "male"), length.out = n)
born <- rep(c(1987, 1977, 1957), each = 12) + rep(0:11 %% 10, 3)
born[36] <- 1931
province <- rep("Pichincha", n)
province[c(1, 3, 5, 18)] <- "Guayas"

patients <- sprintf(paste0(
  '{"resourceType":"Patient","id":"demo-%02d",',
  '"identifier":[{"value":"HX-%05d"}],"name":[{"family":"Fictitious"}],',
  '"gender":"%s","birthDate":"%d-03-15","address":[{"state":"%s"}]}'),
  1:n, 1:n, sex, as.integer(born), province)

diagnosis <- function(person, code) sprintf(paste0(
  '{"resourceType":"Condition","id":"c-%02d-%s","subject":{"reference":"Patient/demo-%02d"},',
  '"code":{"coding":[{"system":"http://hl7.org/fhir/sid/icd-10","code":"%s"}]},',
  '"recordedDate":"2026-02-10"}'), person, code, person, code)

code <- rep(c("E11", "I10", "J45"), length.out = n)
older <- which(sex == "female" & born < 1970 & code != "I10")
conditions <- c(diagnosis(1:n, code), diagnosis(older, "I10"))

input <- file.path(folder, "input.ndjson")
writeLines(c(patients, conditions), input)
length(readLines(input))
#> [1] 76
```

### Step 2. Create the key and protect the file

```r
key <- safe_key(file.path(folder, "project.key"), create = TRUE)
key
#> <safe_key: 32 secret bytes, not shown>

protected <- file.path(folder, "protected.ndjson")
report <- safe_ndjson(input, protected, key, today = as.Date("2026-12-31"), shuffle = FALSE)
report
#>    action               path  n
#> 1 removed  Patient.birthDate  1
#> 2 removed Patient.identifier 36
#> 3 removed       Patient.name 36
```

In your project, keep the key outside the data folder. Here it is temporary and
is deleted at the end. The report says that 36 identifiers, 36 names and one
birth year were removed, the one of the 95-year-old person.

### Step 3. Review the values that remain

```r
v <- values(protected)
v <- v[!grepl("subject", v$path), ]      # the links are already pseudonyms
subset(v, path != "Patient.birthDate")
#>                            path                          value
#> 1                Patient.gender                         female
#> 3         Patient.address.state                         Guayas
#> 4                Patient.gender                           male
#> 6         Patient.address.state                      Pichincha
#> 36 Condition.code.coding.system http://hl7.org/fhir/sid/icd-10
#> 37   Condition.code.coding.code                            E11
#> 38       Condition.recordedDate                        2026-02
#> 40   Condition.code.coding.code                            I10
#> 42   Condition.code.coding.code                            J45
```

Here there are only sexes, provinces, codes and a month. If you see something
you did not expect, stop and fix the source.

### Step 4. One row per person

```r
people <- safe_people(protected)
people$age <- safe_age(people$birth_year, year = 2026)
head(people[-1], 4)
#>   gender birth_year     state deceased country deceased_month marital_status organization
#> 1 female       1987    Guayas    FALSE    <NA>           <NA>           <NA>         <NA>
#> 2   male       1988 Pichincha    FALSE    <NA>           <NA>           <NA>         <NA>
#> 3 female       1989    Guayas    FALSE    <NA>           <NA>           <NA>         <NA>
#> 4   male       1990 Pichincha    FALSE    <NA>           <NA>           <NA>         <NA>
#>   practitioner first_month diagnoses   age
#> 1         <NA>     2026-02       E11 30-39
#> 2         <NA>     2026-02       I10 30-39
#> 3         <NA>     2026-02       J45 30-39
#> 4         <NA>     2026-02       E11 30-39
```

`people` is a working table. It contains pseudonyms and birth years:
**do not share it**.

### Step 5. Measure the risk before protecting the table

```r
keys <- c("gender", "age", "state")      # what an outsider could know
safe_risk(people, keys, k = 5, sensitive = "diagnoses")
#> Re-identification risk by gender + age + state
#>   People:          36 in 9 groups
#>   Smallest group:  1 (highest risk 100.0%)
#>   Average risk:    25.0%
#>   Alone:           2 (5.6%)
#>   Below k = 5:     8 (22.2%)
#>   diagnoses: revealed for 8 people
#> Some groups are too small: group values or use safe_suppress().
```

There are three ways to read it:

- **Alone**: people who are unique in their group. They are the easiest to recognise.
- **Below k**: people in groups of fewer than 5.
- **revealed**: people whose diagnosis would be known just by knowing their group, also when
  the whole group shares one code although the others are different.

### Step 6. Suppress and keep only the columns you need

`safe_suppress()` returns only the columns in `keys` and those you name in `keep`. It tells
you which ones it leaves out:

```r
shared <- safe_suppress(people, keys, k = 5, keep = "diagnoses")
#> Columns left out: patient, birth_year, deceased, country, deceased_month, marital_status, organization, practitioner, first_month. Name them in `keep` only if nobody outside could know them.
names(shared)
#> [1] "gender"    "state"     "diagnoses" "age"
attr(shared, "suppressed")
#> $values
#> gender    age  state
#>      0      0      6
#>
#> $people
#> [1] 2
#>
#> $columns
#> [1] "patient"        "birth_year"     "deceased"       "country"        "deceased_month"
#> [6] "marital_status" "organization"   "practitioner"   "first_month"
#>
```

The province of 6 people was emptied and 2 people were left out. They were alone in their group.
The pseudonym, the birth year and other columns did not come out.

`keep` **does not protect** what you name: `diagnoses` goes through unchanged.

### Step 7. Measure again, on what you will share

```r
risk <- safe_risk(shared, keys, k = 5, sensitive = "diagnoses")
risk
#> Re-identification risk by gender + age + state
#>   People:          34 in 6 groups
#>   Smallest group:  5 (highest risk 20.0%)
#>   Average risk:    17.6%
#>   Alone:           0 (0.0%)
#>   Below k = 5:     0 (0.0%)
#>   diagnoses: revealed for 6 people
#> Every group has k people or more for these keys.
```

Every group has 5 people or more **for those three columns**. Now see what
happens if someone also knows the diagnosis, which is in the table:

```r
safe_risk(shared, names(shared), k = 5)
#> Re-identification risk by gender + state + diagnoses + age
#>   People:          34 in 18 groups
#>   Smallest group:  1 (highest risk 100.0%)
#>   Average risk:    52.9%
#>   Alone:           2 (5.9%)
#>   Below k = 5:     34 (100.0%)
#> Some groups are too small: group values or use safe_suppress().
```

The risk goes up again. That is why you must think about what each recipient can
know, and not trust a single number.

This is the mistake to avoid. If you put `birth_year` in `keep`, the keys pass, but the
table does not protect:

```r
wrong <- safe_suppress(people, keys, k = 5, keep = "birth_year")   # do NOT do this
#> Columns left out: patient, deceased, country, deceased_month, marital_status, organization, practitioner, first_month, diagnoses. Name them in `keep` only if nobody outside could know them.
safe_risk(wrong, keys, k = 5)$smallest                  # looks right
#> [1] 5
safe_risk(wrong, names(wrong), k = 5)$alone             # people left alone
#> [1] 24
```

### Step 8. Review the diagnoses by group

`safe_risk()` said `revealed for 6 people`. This shows in which group and with which code:

```r
group <- do.call(paste, c(shared[keys], sep = " | "))
common <- tapply(shared$diagnoses, group, function(x) {
  paste(Reduce(intersect, strsplit(x[!is.na(x)], " ")), collapse = " ")
})
common[nzchar(common)]
#> female | 60-69 | Pichincha 
#>                      "I10"
```

All the women aged 60 to 69 with a recorded diagnosis have `I10`. Knowing that
someone is in that group reveals their hypertension. You would have to join
groups, remove that code or not share the column. Here we remove the column:

```r
final <- safe_suppress(people, keys, k = 5)       # without keep
#> Columns left out: patient, birth_year, deceased, country, deceased_month, marital_status, organization, practitioner, first_month, diagnoses. Name them in `keep` only if nobody outside could know them.
final <- final[sample(nrow(final)), ]             # change the original order
rownames(final) <- NULL                           # remove the original row number
attr(final, "suppressed") <- NULL
final_risk <- safe_risk(final, names(final), k = 5)     # all its columns
final_risk
#> Re-identification risk by gender + state + age
#>   People:          34 in 6 groups
#>   Smallest group:  5 (highest risk 20.0%)
#>   Average risk:    17.6%
#>   Alone:           0 (0.0%)
#>   Below k = 5:     0 (0.0%)
#> Every group has k people or more for these keys.
```

The risk of `final` is measured on every column that is shared. The row order is
random, so your file will come out in a different order.

### Step 9. Write the draft protocol

```r
protocol <- file.path(folder, "protocol.md")
safe_protocol(protocol, report, final_risk)
lines <- readLines(protocol, encoding = "UTF-8")
cat(lines[grepl("^#|^- (k|People|Groups|Smallest)", lines)], sep = "\n")
#> # Technical protocol for data protection (draft)
#> ## 1. Purpose and responsible parties
#> ## 2. Techniques applied
#> ## 3. Elements changed or removed
#> ## 4. Re-identification risk
#> - k: 5
#> - People: 34
#> - Groups: 6
#> - Smallest group: 5
#> - People alone in their group: 0
#> - People in groups smaller than k: 0
#> ## 5. Decision and follow-up
```

The document has several `[TO COMPLETE]` marks. A responsible person must answer them.

### Step 10. Save and clean up

```r
write.csv(final, file.path(folder, "table.csv"), row.names = FALSE, na = "")
head(readLines(file.path(folder, "table.csv")), 3)
#> [1] "\"gender\",\"state\",\"age\""       "\"female\",\"Pichincha\",\"40-49\""
#> [3] "\"female\",\"Pichincha\",\"60-69\""
unlink(folder, recursive = TRUE)                  # also deletes the test key
```

## Function reference

The package exports 16 functions.

| Function | What it is for |
|---|---|
| [`safe_resource()`](#safe_resource-and-safe_ndjson) | Protects one resource written as JSON text |
| [`safe_ndjson()`](#safe_resource-and-safe_ndjson) | Protects an NDJSON file and creates another |
| [`safe_policy()`](#safe_policy) | Shows the fields that are kept |
| [`safe_key()`](#safe_key-and-safe_id) | Creates or reads the secret key |
| [`safe_id()`](#safe_key-and-safe_id) | Works out the pseudonym of an identity |
| [`safe_text()`](#safe_text-and-safe_detect) | Masks identity numbers, telephones and e-mails in text |
| [`safe_detect()`](#safe_text-and-safe_detect) | Says where they are, without masking or showing them |
| [`safe_rules()`](#safe_rules-and-safe_rule) | Chooses the search rules by country |
| [`safe_rule()`](#safe_rules-and-safe_rule) | Makes a rule of your own |
| [`safe_is_cedula()`](#safe_is_cedula) | Checks the check digit of an Ecuadorian identity number |
| [`safe_people()`](#safe_people) | Summarises the protected file as one row per patient |
| [`safe_age()`](#safe_age) | Turns birth years into age groups |
| [`safe_places()`](#safe_places) | Joins places with few people |
| [`safe_risk()`](#safe_risk) | Measures the risk of recognising someone |
| [`safe_suppress()`](#safe_suppress) | Empties rare combinations |
| [`safe_protocol()`](#safe_protocol) | Writes the draft protocol |

### safe_resource() and safe_ndjson()

| Argument | What it accepts | Default |
|---|---|---|
| `json` (`safe_resource`) | One resource as a single JSON string | Required |
| `input`, `output` (`safe_ndjson`) | Path of the source file and of the new one. It never replaces a file that already existed at the start | Required |
| `key` | A key from `safe_key()` | Required |
| `dates` | `"month"` keeps year and month; `"year"`, only the year; `"keep"`, the complete date | `"month"` |
| `text` | `"remove"` deletes texts; `"mask"` keeps them after `safe_text()` | `"remove"` |
| `rules` | Rules from `safe_rules()` | All those included |
| `max_age` | Removes birth years and ages above this number. `Inf` keeps them | `89` |
| `today` | Date used to work out the age | Today |
| `allow` | Exact values that a person has checked: local codes, catalogues, units, states... It never accepts an identity number | None |
| `shuffle` (`safe_ndjson`) | `TRUE` writes the lines in a random order; `FALSE`, in that of the input | `TRUE` |

`birthDate` is always reduced to the year, even with `dates = "keep"`. With
`text = "remove"`, notes, conclusions, `valueString`, the `text` of codes and their
`Coding.display` description are removed.

**Returns:** `safe_resource()`, a JSON string with the report in the attribute
`"report"`. `safe_ndjson()`, the report invisibly. The report is a table:

| Column | Content |
|---|---|
| `action` | `removed`, `masked` or `review` (kept, but someone must look at it) |
| `path` | The field, such as `Patient.name`. An unknown field name appears as `(unknown)` |
| `n` | How many times it happened |

```r
key <- safe_key()
note <- '{"resourceType":"Observation","id":"o1","status":"final",
  "effectiveDateTime":"2026-01-15T10:05:00-05:00",
  "valueQuantity":{"value":72.00,"unit":"kg"},
  "note":[{"text":"Historia clínica 1710034065. Call 099 123 4567."}]}'
with_text <- safe_resource(note, key, dates = "year", text = "mask")
with_text
#> {"resourceType":"Observation","id":"bbd26c5ae31ddb932d1d37f929555c64394364fe","status":"final","effectiveDateTime":"2026","valueQuantity":{"value":72.00,"unit":"kg"},"note":[{"text":"Historia clínica [EC_CI]. Call [PHONE]."}]}
attr(with_text, "report")
#>   action                  path n
#> 1 masked Observation.note.text 1
```

`72.00` keeps its decimals. The numbers in the text were masked, but a name
inside that note would **not** have been detected.

Each field accepts only the kind of value that belongs in it. These are removed, and the report
says so: a date not in FHIR format, a `gender` or `status` that is not an R4 code, a `system` that
does not start with `http://`, `https://` or `urn:`, a version or lot without any digit, and an
object or a number in the place of a text.

Processing stops, without leaving a partial file, when it finds an unsupported
resource type, `modifierExtension`, `implicitRules`, JSON that is damaged or has
repeated names, an invalid `id`, or text that is not UTF-8.

### safe_policy()

It has no arguments. It returns a table with `resource` and `element`: the
top-level fields kept in each of the 12 supported types.

```r
policy <- safe_policy()
unique(policy$resource)
#>  [1] "Patient"            "Encounter"          "Observation"        "Condition"
#>  [5] "Procedure"          "Immunization"       "MedicationRequest"  "AllergyIntolerance"
#>  [9] "DiagnosticReport"   "Practitioner"       "Organization"       "Location"
subset(policy, resource == "Patient", select = element, drop = TRUE)
#> [1] "active"               "gender"               "birthDate"            "deceasedBoolean"
#> [5] "deceasedDateTime"     "address"              "maritalStatus"        "generalPractitioner"
#> [9] "managingOrganization"
```

Any other field is removed, and any other resource type gives an error.
Of `address`, only `state` and `country` remain.

### safe_key() and safe_id()

| Argument | What it accepts | Default |
|---|---|---|
| `file` (`safe_key`) | Path of the key file. `NULL` creates a key that lives only in the session | `NULL` |
| `create` (`safe_key`) | `TRUE` creates the file if it does not exist. It never overwrites | `FALSE` |
| `type` (`safe_id`) | Resource type, such as `"Patient"` | Required |
| `id` (`safe_id`) | Vector of identifiers | Required |
| `key` (`safe_id`) | Key from `safe_key()` | Required |

`safe_key()` returns the key; printing it does not show it. `safe_id()` returns
codes of 40 hexadecimal characters.

```r
a <- safe_id("Patient", c("demo-1", "demo-2"), key)
#> Error: `key` must come from safe_key().
nchar(a)
#> [1]  9 46
identical(a[1], safe_id("Patient", "demo-1", key))       # same key, same code
#> Error: `key` must come from safe_key().
a[1] == safe_id("Encounter", "demo-1", key)              # the type counts too
#> Error: `key` must come from safe_key().
a[1] == safe_id("Patient", "demo-1", safe_key())         # another key, another code
#> [1] FALSE
```

Use the same key if two releases must be joined, and a new key if they must not.
On Linux and macOS the file is created with permission only for your account. On
Windows, check the permissions of the folder.

### safe_text() and safe_detect()

| Argument | What it accepts | Default |
|---|---|---|
| `x` | Vector of texts. `NA` is respected | Required |
| `rules` | Rules from `safe_rules()` | All those included |

`safe_text()` returns the texts with each finding replaced by its type.
`safe_detect()` returns a table with the row, the type and the position, never the value.

```r
sentence <- "Historia clínica 1710034065, tel. 099 123 4567"
safe_text(sentence)
#> [1] "Historia clínica [EC_CI], tel. [PHONE]"
safe_detect(sentence)
#>   row  type start end
#> 1   1 EC_CI    18  27
#> 2   1 PHONE    35  46
safe_text("Juana Perez was born on 14/03/1950 at 10th Street")   # none of this is masked
#> [1] "Juana Perez was born on 14/03/1950 at 10th Street"
```

### safe_rules() and safe_rule()

| Argument | What it accepts | Default |
|---|---|---|
| `countries` | Two-letter codes, `"all"`, or `character()` for only the general rules | `"all"` |
| `extra` | List of rules from `safe_rule()`. They are tried first | `list()` |
| `type` (`safe_rule`) | Name in capital letters that replaces the number | Required |
| `pattern` (`safe_rule`) | Perl-style regular expression | Required |
| `check` (`safe_rule`) | Function that receives the number without spaces, dots or hyphens and returns `TRUE` when it is valid | `NULL` |

| Country | Document |
|---|---|
| Argentina `AR` | CUIT/CUIL |
| Brazil `BR` | CPF |
| Chile `CL` | RUT |
| Ecuador `EC` | Cedula, RUC and local telephones |
| France `FR` | NIR |
| Mexico `MX` | CURP |
| Spain `ES` | DNI/NIE |
| United Kingdom `GB` | NHS number |
| United States `US` | SSN |

In any country it also looks for e-mails, international telephones, and numbers of six
digits or more after words such as "passport", "historia clínica" or "patient id", in
Spanish, English, Portuguese and French. Also after abbreviations such as `HC`, `MRN` or `DNI`.

```r
safe_rules("BR")
#> <safe_rules: EMAIL, PHONE, BR_CPF, ID>
hospital <- safe_rule("HOSPITAL_ID", "HX-[0-9]{5}")
safe_text("Record HX-20431", safe_rules(extra = list(hospital)))
#> [1] "Record [HOSPITAL_ID]"
```

A rule of your own is tried before the included ones, so you can give it your own name:

```r
safe_text(c("HC 452136", "HC 45213"))
#> [1] "HC [ID]" "HC [ID]"
short <- safe_rule("DOC", "\\b(HC|MRN)[ :.-]*[0-9]{3,5}\\b")
safe_text(c("HC 452136", "HC 45213"), safe_rules(extra = list(short)))
#> [1] "HC [ID]" "[DOC]"
```

### safe_is_cedula()

It takes a vector `x` and ignores spaces, dots and hyphens. It returns `TRUE` or
`FALSE`. It does not say whether the number was issued.

```r
safe_is_cedula(c("1710034065", "1710034066"))
#> [1]  TRUE FALSE
```

### safe_people()

It takes `file`, the path of a file created with `safe_ndjson()`. It returns one row per `Patient`:

| Column | Content |
|---|---|
| `patient` | Pseudonymous reference. Do not share it |
| `gender`, `birth_year`, `state` | Administrative gender, birth year and states of every address |
| `deceased`, `deceased_month` | `TRUE` when a death is recorded, and its month |
| `country`, `marital_status` | Countries of the addresses and marital status |
| `organization`, `practitioner` | Pseudonymous references of the organization and the practitioners |
| `first_month` | Month of the first event, or only the year when there is no more precision |
| `diagnoses` | Distinct codes from `Condition`, sorted and separated by spaces |

`first_month` uses event dates. If an observation from January 2026 has a date in
May 1980 as its **result**, January 2026 counts.
When a field has several values, they are joined with ` | `.

### safe_age()

| Argument | What it accepts | Default |
|---|---|---|
| `birth_year` | Birth years | Required |
| `year` | Year in which the age is counted | Required |
| `width` | Years in each group | `10` |
| `top` | Ages from this one on go together. It must be a multiple of `width` | `90` |

It returns an ordered factor. A birth after `year` gives `NA`.

```r
safe_age(c(1931, 1980, 2020, NA), year = 2026)
#> [1] 90+   40-49 0-9   <NA>
#> Levels: 0-9 < 10-19 < 20-29 < 30-39 < 40-49 < 50-59 < 60-69 < 70-79 < 80-89 < 90+
```

### safe_places()

| Argument | What it accepts | Default |
|---|---|---|
| `places` | Table with one row per place and one column per level, from the smallest to the largest | Required |
| `population` | Population of each place | Required |
| `min` | Fewest people needed to publish a place | `20000` |

The value 20,000 is the one that the Safe Harbor method of HIPAA, in the United States, uses
for postal areas. Check which one applies to you. It returns `place` and `level`.

```r
places <- data.frame(town = c("A", "B", "C", "D"),
                     region = c("North", "North", "North", "South"))
safe_places(places, c(90000, 30000, 4000, 50000))
#>   place  level
#> 1     A   town
#> 2 North region
#> 3 North region
#> 4     D   town
```

C has 4,000 inhabitants and is published as "North". B goes with it: if B
appeared on its own, C could be found by elimination. For Ecuador you can take
divisions and population from [pobecu](https://github.com/f-slg/pobecu).

### safe_risk()

| Argument | What it accepts | Default |
|---|---|---|
| `data` | Table with **one row per person** | Required |
| `keys` | Columns that an outsider could know | Required |
| `k` | Smallest acceptable group; whole number of 2 or more | `5` |
| `sensitive` | Columns that must not be inferred. They cannot be in `keys` | `NULL` |

It returns a `safe_risk` object:

| Element | Meaning |
|---|---|
| `people`, `groups` | People and groups |
| `smallest` | Size of the smallest group |
| `alone`, `below_k` | People alone and people in groups smaller than `k` |
| `highest_risk` | 1 / smallest group |
| `average_risk` | Groups / people |
| `sensitive` | For each column, the fewest distinct values in a group (`fewest_values`) and the people revealed (`people_revealed`) |
| `group_size` | Size of the group of each row |

```r
persons <- data.frame(sex = c("F", "F", "F", "M", "M"),
                      age = c("30-39", "30-39", "30-39", "40-49", "90+"),
                      illness = c("A", "B", "A", "C", "C"))
r <- safe_risk(persons, c("sex", "age"), k = 3, sensitive = "illness")
r
#> Re-identification risk by sex + age
#>   People:          5 in 3 groups
#>   Smallest group:  1 (highest risk 100.0%)
#>   Average risk:    60.0%
#>   Alone:           2 (40.0%)
#>   Below k = 3:     2 (40.0%)
#>   illness: revealed for 2 people
#> Some groups are too small: group values or use safe_suppress().
r$sensitive
#>    column fewest_values people_revealed
#> 1 illness             1               2
r$group_size
#> [1] 3 3 3 1 1
```

In `keys`, a missing value (`NA`) counts as one more value. In `sensitive`, it does not. `multiple` names the sensitive
columns with several codes separated by spaces; by default, `diagnoses`.

### safe_suppress()

| Argument | What it accepts | Default |
|---|---|---|
| `data` | Table with **one row per person** | Required |
| `keys` | Columns that an outsider could know. They are the ones protected | Required |
| `k` | Smallest group; whole number of 2 or more | `5` |
| `keep` | Other columns that you want to keep. **They are not protected or measured** | `NULL` |

It empties the `keys` of people in small groups, starting with **the last one**. Put the column you
need least at the end. Whoever is still in a small group is left out.

It returns only the columns in `keys` and `keep`. If others are left out, a message says so.
The attribute `"suppressed"` has three parts:

| Element | Content |
|---|---|
| `values` | How many values were emptied in each column of `keys` |
| `people` | How many people were left out |
| `columns` | Which columns were left out |

```r
persons <- data.frame(sex = rep(c("F", "M"), c(6, 5)),
                      age = c(rep("30-39", 5), "90+", rep("40-49", 5)),
                      born = c(1987:1991, 1931, 1977:1981))
fewer <- safe_suppress(persons, c("sex", "age"), k = 5)
#> Columns left out: born. Name them in `keep` only if nobody outside could know them.
nrow(fewer)
#> [1] 10
names(fewer)
#> [1] "sex" "age"
attr(fewer, "suppressed")$people
#> [1] 1
attr(fewer, "suppressed")$columns
#> [1] "born"
```

If no group can reach `k`, it returns zero rows. `safe_risk()` gives an error with
an empty table, so check `nrow()` first.

### safe_protocol()

| Argument | What it accepts | Default |
|---|---|---|
| `file` | Path of the new document. It must not exist | Required |
| `report` | The report from `safe_ndjson()` | Required |
| `risk` | A result of `safe_risk()`, **measured on what you will share** | Required |
| `lang` | `"en"` or `"es"` | `"en"` |
| `country` | `"EC"` adds a list for Ecuador, or `NULL` | `NULL` |

It returns the path invisibly. The Ecuador list, in Spanish, cites Resolution
SPDP-SPD-2026-0055-R, read on 29 December 2026. Confirm the current text with a
lawyer. The rest of the document is general.

## Where it fits in the package family

```mermaid
flowchart LR
    A["NDJSON file"] --> B["safe_ndjson"]
    K["Secret key"] --> B
    B --> C["Pseudonymized NDJSON"]
    B --> I["Report"]
    C --> D["Human review"]
    D --> P["safe_people and safe_age"]
    P --> E["Choose columns"]
    E --> S["safe_suppress"]
    S --> R["safe_risk"]
    R --> T["Table to share"]
    I --> Q["safe_protocol"]
    R --> Q
```

| Package | What it does |
|---|---|
| [fhircore](https://github.com/f-slg/fhircore) | FHIR versions, identities and references |
| [fhirbuild](https://github.com/f-slg/fhirbuild) | Builds FHIR resources from tables |
| [fhirviews](https://github.com/f-slg/fhirviews) | Turns FHIR resources into tables |
| [fhiretl](https://github.com/f-slg/fhiretl) | Loads those tables into SQLite |
| **fhirsafe** | Pseudonymizes and measures the risk before secondary use |
| [fhircdm](https://github.com/f-slg/fhircdm) | Previews of common data models, such as OMOP |
| [fhirstack](https://github.com/f-slg/fhirstack) | Diagnoses the versions and tests the seven together |

fhirsafe does not depend on the other six packages.

## Input and output formats

**Input:** NDJSON in UTF-8, one resource per line. The package includes an example:

```r
example <- system.file("extdata", "synthetic.ndjson", package = "fhirsafe")
cat(substr(readLines(example, encoding = "UTF-8")[2], 1, 230), "\n")
#> {"resourceType":"Encounter","id":"demo-e1","status":"finished","class":{"system":"http://terminology.hl7.org/CodeSystem/v3-ActCode","code":"AMB"},"subject":{"reference":"Patient/demo-p1","display":"Persona Ejemplo"},"period":{"sta
```

**Output:** another NDJSON with the allowed fields, here in the same line order (by default, a random one):

```r
output <- tempfile(fileext = ".ndjson")
report <- safe_ndjson(example, output, key, shuffle = FALSE)
#> Error: `key` must come from safe_key().
cat(readLines(output)[2], "\n")
#> Warning: cannot open file '/tmp/Rtmpf3E5pU/file4b19b49b4e9f1.ndjson': No such file or directory
#> Error: cannot open the connection
report
#>    action               path  n
#> 1 removed  Patient.birthDate  1
#> 2 removed Patient.identifier 36
#> 3 removed       Patient.name 36
unlink(output)
```

The name in `subject.display` disappeared, and the visit is still linked to its
patient through the pseudonym.

**Other results:** R tables (`data.frame`), a protocol in Markdown and a key
file with one line of 64 hexadecimal characters. Treat the key like a password.

## Common errors

| Message | Cause | Solution |
|---|---|---|
| `The key file does not exist. Use create = TRUE to make a new key.` | The path does not exist | Check the path. Use `create = TRUE` only the first time: a new key gives other pseudonyms |
| `The key file does not contain a fhirsafe key.` | It is another file, or it is damaged | Restore your copy of the key |
| `` `key` must come from safe_key(). `` | You passed text as the key | Use `safe_key()` |
| `` `output` already exists; it is not replaced. `` | The output file already exists | Choose another name or delete the old one yourself |
| `Line 2: Unsupported or missing resourceType. See safe_policy().` | Line 2 has an unsupported type, such as `Bundle` or `Device` | Split the resources of a `Bundle`, one per line, and remove unsupported types |
| `The input is not one JSON object.` | Incomplete JSON, a list, or characters that are not allowed | Validate the JSON at the source |
| `The input repeats an element.` | The same name appears twice in an object | Fix the source: there is no way to know which one is valid |
| `Patient has an invalid id.` | The `id` has spaces or other characters that are not allowed, or more than 64 | Fix the `id` and its references |
| `Patient has a modifierExtension or implicitRules, which can change its meaning. Review it first.` | Those fields can change the meaning of the resource | Have a person review it and resolve it at the source |
| `Line 1 is not UTF-8.` | The file uses another encoding, such as Latin-1 | Convert it to UTF-8 |
| `The file has no Patient resources.` | `safe_people()` found no patients | Include the `Patient` resources in the same file |
| `A Patient appears more than once.` | There are repeated patients | Leave one resource per patient |
| `` `keys` must name columns of `data` unambiguously. `` | A column does not exist, or its name is repeated | Compare with `names(data)` |
| `` `keep` must name columns of `data` unambiguously. `` | A column in `keep` does not exist or is repeated | Compare with `names(data)` |
| `` Columns left out: birth_year. Name them in `keep` only if nobody outside could know them. `` | This is a notice, not an error: `safe_suppress()` left columns out | Usually do nothing. Use `keep` only if the column is needed and nobody outside can know it |
| `` `data` must be a data frame with rows. `` | The table is empty, for example after suppression | Check `nrow()`; group more or reduce the detail |
| `No rules for: PE. Included: AR, BR, CL, EC, ES, FR, GB, MX, US. Use safe_rule() to add one.` | There are no rules for that country | Make your own with `safe_rule()` |
| `` `top` must be a multiple of `width`. `` | For example, `width = 7` with `top = 90` | Use compatible values, such as 5 and 90 |
| `` `report` must come from safe_ndjson(). `` | You passed another table | Save the result: `report <- safe_ndjson(...)` |

## Frequently asked questions

**Is the result anonymous?** No. It is pseudonymized. A rare diagnosis, a date or
a small place can be enough to recognise someone.

**Can I share the protected NDJSON file?** `safe_suppress()` protects the chosen
columns of a table, not that file. Its risk must be judged separately. In this
version, do not use it with real data.

**`safe_suppress()` no longer returns the diagnosis. Why?** Because it returns only `keys`. Ask for it with
`keep = "diagnoses"` and then check whether the group reveals it.

**Can I put the birth year in `keep`?** Better not. Next to an age group that is already protected it can leave
each person alone.

**The report came out empty. Is everything fine?** Not necessarily. Several failures
leave no warning. [Review the values by hand](#how-to-review-the-result-by-hand).

**What happens if I lose the key?** You will not be able to make the same pseudonyms.
New releases cannot be joined with the earlier ones.

**Can the identity be recovered from the code?** The code is not reversed, but whoever
has the key can work out the pseudonym of a known identity and look for it.

**Which value of `k` should I choose?** The package does not decide it. `5` is only the default.
It depends on the risk, the recipient and the rules that apply. Justify it in the protocol.

**My country is not on the list?** Almost everything works the same. Add the identity document with `safe_rule()`.

**Does it send data to the internet?** No. It works with local files and contacts no server.

**Does it work for R5 or FHIR in XML?** No. Only R4 in JSON.

## Security, privacy and limits

- **No real data** until there is an independent review. Read the [known failures](#known-failures).
- **It does not find names, addresses or dates inside text.** With
  `text = "mask"`, a person must read the result.
- The description of codes (`Coding.display`) is removed. With `text = "mask"` it is kept, with the numbers that
  `safe_text()` recognises masked: if your system writes names there, they will stay. That of references is always removed.
- Risk is measured only with the facts you choose, and it supposes that the
  attacker knows the person is in the data. Leaving one out gives false calm. It
  does not cover text, links with other sources or repeated releases.
- A whole province or region can have few people.
- Whoever has the key can check whether a known identity is in the data.
- References with a complete web address, with `urn:uuid` or to contained resources are
  removed. So are those that declare a type different from the resource they point to.
- It does not validate that resources comply with FHIR or make clinical sense.
- It does not replace legal advice or the decision of a committee.

To report a vulnerability, follow [SECURITY.md](SECURITY.md). Use only fictitious data.

## Status and evidence

| | |
|---|---|
| Version | 0.1.0.9000, in development (code of commit `0f70acf`) |
| CRAN | Not there |
| Use with real data | Not recommended |
| Tests | `testthat`, with fictitious data |
| Comparisons | sdcMicro (risk) and python-stdnum (check digits) |

The detail is in [evidence/EVIDENCE.md](evidence/EVIDENCE.md): comparisons,
audit summary and what remains to be checked. Changes are in [NEWS.md](NEWS.md).

## Development, citation and license

Clone the repository and, from the folder that contains it, run:

```sh
R CMD build fhirsafe
R CMD check --no-manual fhirsafe_0.1.0.9000.tar.gz
```

To contribute, open an [issue](https://github.com/f-slg/fhirsafe/issues) with a minimal,
fictitious example. A correction must bring a test that fails before and passes
after. Never publish records, keys or credentials.

To cite it, use `citation("fhirsafe")` and state the commit and the year. Author: Ronald Fabricio
Salas Guerrero · [ORCID](https://orcid.org/0000-0001-5077-1522).

MIT license. HL7® and FHIR® are registered trademarks of Health Level Seven
International. Their use does not constitute endorsement by HL7.
