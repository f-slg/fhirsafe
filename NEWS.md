# fhirsafe 0.1.0.9000

* Fixes from an audit made with fictitious data. In these cases something left
  without any notice:
    * A value that is not a FHIR date is removed from the date elements.
      `14/03/2026` or `20260314` used to leave with the day.
    * Coded elements (`gender`, `status`, `dayOfWeek`...) accept only the codes
      of R4. Lots and versions need a digit, systems must be a URI and
      references must point to a known resource type.
    * An object or a number in the place of a text is removed. `text = "remove"`
      let it pass.
    * `safe_text()` finds numbers after capital initials: `HC 452136`,
      `DNI 45213678`. `cell count` no longer announces a telephone.
    * `safe_suppress()` returns only the `keys` and the columns named in the new
      argument `keep`. A birth year next to a protected age group undid the protection.
    * Whole numbers of nine digits or more are marked for review also with
      decimals, exponent or sign, and `yr`, `yrs` and `anios` count as years.
* Remove an Observation `valueRange` when an endpoint in years exceeds
  `max_age`, including component ranges. Preserve ranges in other units.
  Recognize Spanish year labels and distinguish UCUM `a` from `A`.
* Remove local links with a conflicting `Reference.type`. `safe_people()`
  checks the same rule before associating an event with a patient.
* Compute `first_month` from event dates, including the last occurrence of
  an allergy. Dates and periods recorded as observation results are excluded.
* Reject unpaired surrogate escapes before JSON decoding. Keep complete
  pairs and literal backslashes, and reserve U+0001 for decimal handling.
* Remove reference displays even when the reference has only a display or
  an identifier. Malformed history links and non-string references are removed.
* Refuse duplicate JSON names at any depth, NULs in JSON or NDJSON, and
  partial matches of the resource type. This prevents truncated or ambiguous
  identifiers from linking records. Both file readers check UTF-8.
* Measure risk and suppress groups using the original values. Distinct
  numbers that print alike no longer count as a single value. Ambiguous
  column names and matrix, list or raw columns are refused.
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
