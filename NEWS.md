# fhirsafe 0.1.0.9000

* Ages above `max_age` are removed also from `onsetAge`, `abatementAge`,
  `performedAge`, their ranges and quantities in years. Before, only the birth
  year was removed.
* A resource with `identifier` and without `id` no longer gives an error.
* Files with accents are read in any session locale, also with a byte order mark.
* Blank lines are no longer counted as resources in the report.
* Measures risk: `safe_people()`, `safe_risk()` and `safe_suppress()`.
* Groups ages with `safe_age()` and places of any country with `safe_places()`.
* `safe_protocol()` drafts the technical protocol in English or Spanish, with
  the list that Ecuador's authority asks for.
* `safe_rules()` and `safe_rule()`: identity numbers of nine countries, general
  rules for the others, digits of other scripts, and your own rules.
* Birth years above 89 years of age are removed.

# fhirsafe 0.0.0.9000

* First development version: pseudonyms for ids and references, a closed list
  of elements for twelve FHIR R4 resource types, shorter dates, and masking of
  Ecuadorian cedulas, RUC numbers, telephones and e-mail addresses.
