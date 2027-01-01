# What can be checked without asking a person. Everything else is removed or
# marked for review.

# Lower case without accents, to compare words written by hand.
fold <- local({
  from <- intToUtf8(c(0xe1, 0xe0, 0xe2, 0xe3, 0xe4, 0xe9, 0xe8, 0xea, 0xeb, 0xed, 0xec, 0xee, 0xef, 0xf3, 0xf2,
                      0xf4, 0xf5, 0xf6, 0xfa, 0xf9, 0xfb, 0xfc, 0xf1, 0xe7, 0xb5, 0x3bc))
  function(x) chartr(from, "aaaaaeeeeiiiiooooouuuuncuu", tolower(enc2utf8(x)))
})

# The way in which each code system writes its codes.
code_patterns <- c(
  "http://loinc.org" = "^(?:LP|LA|LL|LG)?[0-9]{1,7}-[0-9]$",
  "http://snomed.info/sct" = "^[1-9][0-9]{5,17}$",
  "http://hl7.org/fhir/sid/icd-9-cm" = "^[EV]?[0-9]{2,3}(?:\\.[0-9]{1,2})?$",
  "http://hl7.org/fhir/sid/cvx" = "^[0-9]{1,3}$",
  "http://hl7.org/fhir/sid/mvx" = "^[A-Z]{2,3}$",
  "http://hl7.org/fhir/sid/ndc" = "^[0-9]{4,5}-[0-9]{3,4}-[0-9]{1,2}$",
  "http://www.nlm.nih.gov/research/umls/rxnorm" = "^[0-9]{1,7}$",
  "http://www.whocc.no/atc" = "^[A-Z](?:[0-9]{2}(?:[A-Z](?:[A-Z](?:[0-9]{2})?)?)?)?$")
icd10_system <- "^http://hl7[.]org/fhir/sid/icd-10(?:-(?:cm|pcs|ca|nl|de|gm|am))?$"
icd10_code <- "^[A-Z][0-9][0-9A-Z](?:\\.?[0-9A-Z]{1,4})?[*+]?$"
snomed_edition <- "^http://snomed[.]info/x?sct/[0-9]{6,18}(?:/version/[0-9]{8})?$"
ucum_system <- "http://unitsofmeasure.org"

pattern_of <- function(system) {
  if (!is.character(system) || length(system) != 1L) return(NULL)
  if (grepl(icd10_system, system, perl = TRUE)) return(icd10_code)
  if (grepl(snomed_edition, system, perl = TRUE)) system <- "http://snomed.info/sct"
  if (system %in% names(code_patterns)) code_patterns[[system]]
}
known_system <- function(x) {
  x %in% c(names(code_lists), ucum_system) || !is.null(pattern_of(x))
}

# The last digit of a SNOMED CT identifier is a Verhoeff check digit.
snomed_digit <- local({
  step <- c(1, 5, 7, 6, 2, 8, 3, 0, 9, 4)
  join <- function(a, b) if (a < 5) (if (b < 5) (a + b) %% 5 else (a + b) %% 5 + 5) else
    (if (b < 5) (a - b) %% 5 + 5 else (a - b) %% 5)
  function(x) {
    sum <- 0
    digits <- rev(as.integer(strsplit(x, "")[[1L]]))
    for (i in seq_along(digits)) {
      d <- digits[i]
      for (k in seq_len((i - 1L) %% 8L)) d <- step[d + 1L]
      sum <- join(sum, d)
    }
    sum == 0
  }
})

# Pieces of UCUM codes and of the usual names of units.
unit_words <- split_codes(paste(
  "g kg hg dag dg cg mg ug mcg ng pg fg t l dl cl ml ul nl pl fl m km dm cm mm um nm pm",
  "mol mmol umol nmol pmol fmol kmol eq meq ueq osm mosm iu ui u mu uu ku miu uiu kat ukat nkat",
  "s ms us ns min h hr hrs d wk mo a yr yrs y j kj cal kcal w kw mw v mv uv ma ohm hz khz mhz",
  "pa kpa hpa mpa mbar bar mmhg hg cmh o cmho n dyn k c f cel degf ph lm lx cd db gy cgy mgy sv msv usv bq",
  "kbq mbq gbq ci mci uci r deg rad sr ppm ppb ppt pct x arb cfu ufc pfu gpl mpl apl tcid eid ccid",
  "meter metre meters metres metro metros gram grams gramo gramos kilogram kilograms kilogramo kilogramos",
  "kilo kilos milligram milligrams miligramo miligramos microgram micrograms microgramo microgramos",
  "centimeter centimeters centimetre centimetres centimetro centimetros millimeter millimeters",
  "milimetro milimetros inch inches in ft foot feet lb lbs pound pounds oz ounce ounces pulgada pulgadas libra libras",
  "liter liters litre litres litro litros milliliter milliliters mililitro mililitros deciliter decilitro cc",
  "celsius fahrenheit kelvin centigrado centigrados degree degrees grado grados",
  "second seconds segundo segundos minute minutes minuto minutos hour hours hora horas day days dia dias",
  "week weeks semana semanas month months mes meses year years ano anos anio anios",
  "beat beats latido latidos lat lpm bpm rpm breath breaths respiracion respiraciones resp",
  "cell cells celula celulas cel rbc wbc copy copies copia copias colony colonies colonia colonias",
  "unit units unidad unidades international internacional internacionales percent porcentaje por per de of the",
  "score puntos punto puntaje point points ratio index indice number numero count recuento times veces",
  "tablet tablets tableta tabletas tab tabs capsule capsules capsula capsulas cap caps drop drops gota gotas",
  "puff puffs inhalacion inhalaciones dose doses dosis ampoule ampolla ampollas vial viales frasco frascos",
  "patch parche parches application aplicacion aplicaciones spray sachet sobre sobres comprimido comprimidos",
  "pack packs cigarette cigarettes cigarrillo cigarrillos drink drinks event events evento eventos",
  "mass fraction creat creatinine creatinina hb hgb hpf lpf campo field iso inr titer titulo sq squared cuadrado",
  "hundred thousand million millions mil millon millones log lg ln kg/m2 body surface area bsa"))

known_unit <- function(x) {
  words <- strsplit(gsub("(?<![0-9])[0-9]{1,4}(?![0-9])", " ", fold(x), perl = TRUE), "[^\\p{L}0-9]+", perl = TRUE)[[1L]]
  all(words[nzchar(words)] %in% unit_words)
}

# Ecuador, because its law and its forms were the first use. Others go in `allow`.
known_states <- c("azuay", "bolivar", "canar", "carchi", "chimborazo", "cotopaxi", "el oro", "esmeraldas",
  "galapagos", "guayas", "imbabura", "loja", "los rios", "manabi", "morona santiago", "napo", "orellana",
  "pastaza", "pichincha", "santa elena", "santo domingo de los tsachilas", "sucumbios", "tungurahua",
  "zamora chinchipe")
known_country <- function(x) x %in% country_codes || fold(x) %in% c("ecuador", "colombia", "peru")

# Does the code of an observation say that its result is an age or a birth date?
about <- function(concept, codes, words) {
  if (!is.list(concept)) return(FALSE)
  coding <- concept[["coding"]]
  if (!is.list(coding)) coding <- list()
  if (!is.null(names(coding))) coding <- list(coding)
  one <- function(x) if (is.character(x) && length(x) == 1L) x else ""
  said <- one(concept[["text"]])
  for (k in coding) if (is.list(k)) {
    if (one(k[["code"]]) %in% codes) return(TRUE)
    said <- c(said, one(k[["display"]]))
  }
  any(grepl(words, fold(said), perl = TRUE))
}
about_age <- function(x) about(x,
  c("30525-0", "21612-7", "29553-5", "21611-9", "30972-4", "35659-2", "39016-1", "63900-5",
    "397669002", "424144002", "445518008"),
  "\\b(?:age|edad|idade)\\b")
about_birth <- function(x) about(x, c("21112-8", "184099003"),
  "\\b(?:birth ?date|date of birth|dob|fecha (?:de )?nac\\w*|data de nascimento|date de naissance)\\b")
