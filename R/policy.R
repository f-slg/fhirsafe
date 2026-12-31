# Elements kept at the top level of each supported R4 resource type.
kept <- list(
  Patient = "active gender birthDate deceasedBoolean deceasedDateTime address maritalStatus generalPractitioner managingOrganization",
  Encounter = "status class type serviceType priority subject basedOn participant period length reasonCode reasonReference diagnosis hospitalization location serviceProvider partOf",
  Observation = "status basedOn partOf category code subject focus encounter effectiveDateTime effectivePeriod performer valueQuantity valueCodeableConcept valueString valueBoolean valueInteger valueRange valueRatio valueDateTime valuePeriod dataAbsentReason interpretation bodySite method specimen referenceRange hasMember derivedFrom component note",
  Condition = "clinicalStatus verificationStatus category severity code bodySite subject encounter onsetDateTime onsetAge onsetPeriod onsetRange abatementDateTime abatementAge abatementPeriod abatementRange recordedDate recorder asserter stage evidence note",
  Procedure = "status statusReason basedOn partOf category code subject encounter performedDateTime performedPeriod performedAge performedRange performer location reasonCode reasonReference bodySite outcome report complication usedCode note",
  Immunization = "status statusReason vaccineCode patient encounter occurrenceDateTime recorded primarySource reportOrigin location manufacturer lotNumber expirationDate site route doseQuantity performer reasonCode reasonReference isSubpotent protocolApplied note",
  MedicationRequest = "status statusReason intent category priority doNotPerform medicationCodeableConcept medicationReference subject encounter authoredOn requester performer reasonCode reasonReference basedOn courseOfTherapyType dosageInstruction dispenseRequest substitution note",
  AllergyIntolerance = "clinicalStatus verificationStatus type category criticality code patient encounter onsetDateTime onsetAge onsetPeriod onsetRange recordedDate recorder asserter lastOccurrence reaction note",
  DiagnosticReport = "basedOn status category code subject encounter effectiveDateTime effectivePeriod performer resultsInterpreter specimen result conclusion conclusionCode",
  Practitioner = "active",
  Organization = "active type partOf",
  Location = "status mode type physicalType address managingOrganization partOf"
)
kept <- lapply(kept, function(x) strsplit(x, " ", fixed = TRUE)[[1L]])

# Elements allowed inside the ones above. Anything else is removed.
nested <- strsplit(paste(
  "coding system version code display userSelected text",
  "value comparator unit low high numerator denominator start end reference type",
  "individual period condition use rank admitSource reAdmission dischargeDisposition destination origin",
  "location status physicalType function actor onBehalfOf summary assessment detail",
  "valueQuantity valueCodeableConcept valueString valueBoolean valueInteger valueRange valueRatio",
  "valueDateTime valuePeriod dataAbsentReason interpretation referenceRange appliesTo age",
  "substance manifestation onset severity exposureRoute description",
  "targetDisease doseNumberPositiveInt seriesDosesPositiveInt doseNumberString seriesDosesString",
  "sequence timing repeat boundsDuration boundsPeriod boundsRange count countMax duration durationMax durationUnit",
  "frequency frequencyMax periodMax periodUnit dayOfWeek when offset asNeededBoolean asNeededCodeableConcept",
  "site route method doseAndRate doseRange doseQuantity rateRatio rateRange rateQuantity",
  "maxDosePerPeriod maxDosePerAdministration maxDosePerLifetime",
  "initialFill quantity dispenseInterval validityPeriod numberOfRepeatsAllowed expectedSupplyDuration performer",
  "allowedBoolean allowedCodeableConcept reason state country"
), " ", fixed = TRUE)[[1L]]

free_text <- c("text", "description", "valueString", "conclusion", "note", "display",
               "doseNumberString", "seriesDosesString")

# Elements whose value must be a date. Anything else written there is removed:
# "14/03/2026" would otherwise leave with its day.
date_fields <- c("start", "end", "authoredOn", "recorded", "recordedDate", "expirationDate",
                 "lastOccurrence", "onset", "deceasedDateTime", "effectiveDateTime",
                 "valueDateTime", "onsetDateTime", "abatementDateTime", "performedDateTime",
                 "occurrenceDateTime")

number_fields <- c("value", "valueInteger", "doseNumberPositiveInt", "seriesDosesPositiveInt",
                   "rank", "sequence", "count", "countMax", "duration", "durationMax",
                   "frequency", "frequencyMax", "period", "periodMax", "offset",
                   "numberOfRepeatsAllowed")

# Elements with a required list of codes in R4. A name typed there is not a code.
split_codes <- function(x) strsplit(x, " ", fixed = TRUE)[[1L]]
closed_codes <- list(
  gender = split_codes("male female other unknown"),
  status = split_codes(paste(
    "planned arrived triaged in-progress onleave finished cancelled entered-in-error unknown",
    "registered preliminary final amended corrected appended partial preparation not-done on-hold",
    "stopped completed active draft suspended inactive reserved")),
  mode = split_codes("instance kind"),
  intent = split_codes(paste("proposal plan order original-order reflex-order filler-order",
                             "instance-order option")),
  priority = split_codes("routine urgent asap stat"),
  category = split_codes("food medication environment biologic"),
  criticality = split_codes("low high unable-to-assess"),
  severity = split_codes("mild moderate severe"),
  comparator = c("<", "<=", ">=", ">", "ad"),
  dayOfWeek = split_codes("mon tue wed thu fri sat sun"),
  periodUnit = split_codes("s min h d wk mo a"),
  durationUnit = split_codes("s min h d wk mo a"),
  when = split_codes(paste("MORN MORN.early MORN.late NOON AFT AFT.early AFT.late EVE EVE.early",
                           "EVE.late NIGHT PHS HS WAKE C CM CD CV AC ACM ACD ACV PC PCM PCD PCV")))

# Resource types that the kept references can point to.
target_types <- split_codes(paste(
  "Account AllergyIntolerance Appointment BodyStructure CarePlan CareTeam ClinicalImpression",
  "Condition Coverage Device DeviceMetric DeviceRequest DeviceUseStatement DiagnosticReport",
  "DocumentReference Encounter EpisodeOfCare FamilyMemberHistory Goal Group HealthcareService",
  "ImagingStudy Immunization ImmunizationRecommendation Location Media Medication",
  "MedicationAdministration MedicationDispense MedicationRequest MedicationStatement",
  "MolecularSequence NutritionOrder Observation Organization Patient Practitioner",
  "PractitionerRole Procedure QuestionnaireResponse RelatedPerson RiskAssessment",
  "ServiceRequest Specimen Substance"))

date_like <- paste0("^[0-9]{4}(-[0-9]{2}(-[0-9]{2}(T[0-9]{2}:[0-9]{2}(:[0-9]{2}(\\.[0-9]+)?)?",
                    "(Z|[+-][0-9]{2}:[0-9]{2})?)?)?)?$")

# Names that may appear in a report.
known <- unique(c(unlist(kept, use.names = FALSE), nested, "resourceType", "id", "meta",
  "implicitRules", "language", "text", "contained", "extension", "modifierExtension",
  "identifier", "name", "telecom", "photo", "contact", "communication", "link",
  "multipleBirthBoolean", "multipleBirthInteger", "line", "city", "district", "postalCode",
  "issued", "display", "presentedForm", "media", "device", "deviceRequest", "qualification",
  "alias", "endpoint", "position", "instantiatesCanonical", "instantiatesUri", "authorReference",
  "authorString", "time", "patientInstruction", "additionalInstruction", "occurrenceString",
  "onsetString", "abatementString", "performedString"))

#' Elements that are kept
#'
#' @return Data frame with one row for each `resource` type and `element` kept.
#'   Every other element is removed, and other resource types are refused.
#' @examples
#' subset(safe_policy(), resource == "Patient")
#' @export
safe_policy <- function() {
  data.frame(resource = rep(names(kept), lengths(kept)), element = unlist(kept, use.names = FALSE))
}
