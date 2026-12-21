"""Research-only 3CIM 2.0 code-list translation. No source XML or runtime entrypoint."""
import json
from pathlib import Path

ROOT = Path(__file__).parent
COLOURS = {"facadeAppearanceColor", "facadeBaseAppearanceColor",
           "roofAppearanceColor", "windowFrameAppearanceColor"}
FIELDS = {"architecturalStyle", "facadeAppearanceMaterial",
          "facadeBaseAppearanceMaterial", "roofAppearanceMaterial",
          "parametricModuleSequenceType"}


def translate_3cim(fields, *, country, profile="3CIM2.0"):
    """Read normalized source fields, not XML. Input identity/rights/match not validated here."""
    if country != "SE" or profile != "3CIM2.0":
        raise ValueError("unreviewed source scope")
    if type(fields) is not dict or len(fields) > 16:
        raise ValueError("invalid input fields")
    if any(type(k) is not str or len(k) > 64 for k in fields):
        raise ValueError("invalid field label")
    # This file is a checked-in, reviewed-for-preview mapping. Do not load arbitrary codebooks.
    book = json.loads((ROOT / "3cim_codes.json").read_text(encoding="utf-8"))
    if (book["runtime_enabled"] is not False or book["status"] != "research_preview"
            or book["schema_version"] != 1 or set(book["fields"]) != FIELDS):
        raise ValueError("invalid bundled mapping")
    matched, issues = {}, {}
    for key in sorted(fields):
        value = fields[key]
        if key in COLOURS:
            issues[key] = "colour_conversion_not_reviewed"
            continue
        if key not in FIELDS:
            # Unknown input names can be untrusted; do not emit them.
            issues["unsupported_field"] = "ignored"
            continue
        if value is None:
            continue
        item = book["fields"][key]
        if type(value) is not str or len(value) != 5 or value not in item["values"]:
            issues[key] = "unknown_or_invalid_code"
            continue
        _, token = item["values"][value]
        matched[item["output"]] = {"value":token, "basis":"source_code_candidate",
                                   "field":key, "code":value, "code_list_blob":item["blob"]}
    return {"version":1,"status":"research_preview","runtime_enabled":False,
            "country":"SE","hints":matched,"issues":issues}


if __name__ == "__main__":
    # Explicitly synthetic input, demonstrates the actual source codes.
    example = {"facadeAppearanceMaterial":"10000",
               "facadeBaseAppearanceMaterial":"10400",
               "roofAppearanceMaterial":"10100",
               "architecturalStyle":"10200",
               "parametricModuleSequenceType":"10300"}
    print(json.dumps(translate_3cim(example, country="SE"), indent=2))
