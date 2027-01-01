"""Writes R/codes.R from the R4 definitions and ISO 3166-1.
Usage: python3 data-raw/codes.py FOLDER iso_3166-1.json > R/codes.R
FOLDER has valuesets.json and v3-codesystems.json from https://hl7.org/fhir/R4/
"""
import json, sys, textwrap
WANT = """condition-clinical condition-ver-status condition-category observation-category
allergyintolerance-clinical allergyintolerance-verification v3-MaritalStatus data-absent-reason
v3-ObservationInterpretation v3-ActCode v3-ParticipationType diagnosis-role location-physical-type
organization-type medicationrequest-category medicationrequest-course-of-therapy v3-NullFlavor
referencerange-meaning dose-rate-type discharge-disposition admit-source v3-ActPriority
v3-RouteOfAdministration v3-ActSite v3-substanceAdminSubstitution v3-ActReason v3-orderableDrugForm""".split()
def walk(items):
    for x in items:
        yield x
        yield from walk(x.get("concept", []))
def block(text, pad):
    return ",\n".join(f'{pad}"{t}"' for t in textwrap.wrap(text, 82, break_on_hyphens=False))
found = {}
for name in ("valuesets", "v3-codesystems"):
    for e in json.load(open(f"{sys.argv[1]}/{name}.json"))["entry"]:
        r = e["resource"]
        if r["resourceType"] != "CodeSystem" or r["url"].split("/")[-1] not in WANT: continue
        items = r.get("concept", [])
        if r["id"] == "v3-ActCode":  # only the classes of encounter
            def sub(x): return [p["valueCode"] for p in x.get("property", []) if p["code"] == "subsumedBy"]
            items = [x for x in walk(items) if x["code"] == "_ActEncounterCode" or "_ActEncounterCode" in sub(x)]
        found[r["url"]] = sorted({x["code"] for x in walk(items) if not x["code"].startswith("_")})
missing = [w for w in WANT if not any(u.endswith("/" + w) for u in found)]
assert not missing, missing
iso = json.load(open(sys.argv[2]))["3166-1"]
print("# Made by data-raw/codes.py from the definitions of FHIR R4 4.0.1 and ISO 3166-1. Do not edit.")
print("code_lists <- lapply(list(")
print(",\n".join(f'  "{u}" = c(\n{block(" ".join(c), "    ")})' for u, c in sorted(found.items())))
print("), function(x) unlist(strsplit(x, \" \", fixed = TRUE)))\n")
codes = sorted({x[k] for x in iso for k in ("alpha_2", "alpha_3")})
print(f'country_codes <- unlist(strsplit(c(\n{block(" ".join(codes), "  ")}), " ", fixed = TRUE))')
