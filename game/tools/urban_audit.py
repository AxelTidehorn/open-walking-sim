"""Offline inspection of an OSM XML city sample; never downloads or alters data.

Counts are tagged OSM objects, not unique buildings or invented building facts.
Optional world JSON reports what the current compact build actually contains,
without assuming a one-to-one match between the source and output.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import xml.etree.ElementTree as ET
from urban_surfaces import mapped_pedestrian_yard

BUILDING_TAGS = ("building:levels", "height", "roof:shape", "building:material",
                 "start_date", "building:use")
OLD_STONES = {"sett", "cobblestone", "unhewn_cobblestone"}
# Candidate mapping only; current generator already has these yard materials.
CANDIDATE_SURFACES = {"sett": "sett", "cobblestone": "cobble",
                      "unhewn_cobblestone": "cobble",
                      "asphalt": "asphalt", "paving_stones": "sett_square",
                      "gravel": "gravel"}


def tags(element):
    return {t.attrib["k"]: t.attrib["v"] for t in element.findall("tag")}


def known(value):
    return bool(value and value.strip().lower() not in ("unknown", "yes", "no", "0"))


def audit_osm(root):
    building_counts = Counter()
    types = Counter()
    tags_present = Counter()
    tags_known = Counter()
    squares = []
    building_shapes = Counter()
    node_ids = {n.get("id") for n in root.iter("node")}
    ways = {w.get("id"): w for w in root.iter("way")}
    for element in root:
        t = tags(element)
        kind = element.tag
        if kind in ("way", "relation") and t.get("building") not in (None, "no"):
            building_counts[kind] += 1
            types[t["building"]] += 1
            if kind == "relation":
                if any(m.get("role") == "inner" for m in element.findall("member")):
                    building_shapes["relation_with_inner_ring"] += 1
                elif t.get("type") == "multipolygon": building_shapes["relation_outer_only_needs_check"] += 1
                else: building_shapes["other_building_relation"] += 1
            else:
                refs = [nd.get("ref") for nd in element.findall("nd")]
                building_shapes["closed_way" if len(refs)>=4 and refs[0]==refs[-1] and all(ref in node_ids for ref in refs) else "open_or_incomplete_way"] += 1
            for key in BUILDING_TAGS:
                if key in t:
                    tags_present[key] += 1
                    if known(t[key]):
                        tags_known[key] += 1
        # A square node is a location, not a polygon. Closed pedestrian paths
        # alone are not area evidence. Explicit area=no takes precedence.
        if not (t.get("place") == "square" or
                (t.get("highway") == "pedestrian" and t.get("area") == "yes")):
            continue
        surface = t.get("surface", "")
        if kind == "way":
            refs = [nd.get("ref") for nd in element.findall("nd")]
            complete = len(refs) >= 4 and refs[0] == refs[-1] and all(r in node_ids for r in refs)
            shape = "closed_way" if complete else "open_or_incomplete_way"
        elif kind == "relation" and t.get("type") == "multipolygon":
            # Inspect separately: the current importer ignores inner rings.
            # Do not claim a polygon is valid without assembling its rings.
            shape = "multipolygon_needs_ring_check"
            if any(m.get("role") == "inner" for m in element.findall("member")):
                shape = "multipolygon_with_holes"
            if any(m.get("type") == "way" and m.get("ref") not in ways
                   for m in element.findall("member")):
                shape = "multipolygon_missing_members"
        else:
            shape = "point_or_other"
        candidate = None
        if shape == "closed_way" and t.get("area") != "no" and t.get("building") in (None, "no"):
            candidate = CANDIDATE_SURFACES.get(surface)
            if surface in ("paving_stones", "asphalt", "gravel"):
                candidate = mapped_pedestrian_yard(t, refs, node_ids)
        old_match = (surface in OLD_STONES and ("building" not in t)
                     and (t.get("area") == "yes" or t.get("place") == "square"))
        squares.append({"object": f"{kind}/{element.get('id')}", "name": t.get("name", ""),
                        "surface": surface or None, "geometry": shape,
                        "area_tag": t.get("area"), "old_stone_rule_matches": old_match,
                        "candidate_yard": candidate,
                        "paver_import_rule_matches": bool(candidate == "sett_square"),
                        "pedestrian_yard_import_rule_matches": bool(candidate in ("sett_square", "asphalt", "gravel"))})
    total = sum(building_counts.values())
    return {
        "building_objects": total,
        "building_objects_by_type": dict(building_counts),
        "building_kinds": dict(types),
        "building_shape_counts": dict(building_shapes),
        "building_tag_coverage": {
            key: {"present": tags_present[key], "non_placeholder": tags_known[key],
                  "percent_non_placeholder": round(100 * tags_known[key] / total, 1) if total else None}
            for key in BUILDING_TAGS
        },
        "square_objects": sorted(squares, key=lambda square: square["object"]),
        "square_count": len(squares),
        "new_closed_way_yard_candidates": sum(
            bool(s["candidate_yard"] and not s["old_stone_rule_matches"]) for s in squares),
        "notes": [
            "Counts are source objects, not deduplicated buildings; tag presence is not validation.",
            "Temporary urban builds import strictly validated single outer rings; courtyard holes and unsupported topology are reported, not filled.",
            "Explicit, complete ground-level pedestrian ways with paving stones, asphalt or gravel use the new import rule.",
            "Paving stones mapped to sett_square is a visual approximation, not a source fact.",
            "The old stone rule is a tag check only; it does not prove that the generator rendered a square."
        ],
    }


def audit_world(world):
    # Existing compact format: b = [kind, points, levels], areas = [kind, points, ...].
    buildings = world["b"]
    known_levels = sum(isinstance(b[2], (int, float)) and b[2] > 0 for b in buildings)
    result = {
        "building_rows": len(buildings),
        "rows_with_positive_levels": known_levels,
        "percent_with_positive_levels": round(100 * known_levels / len(buildings), 1) if buildings else None,
        "road_rows": len(world["r"]),
        "area_kinds": dict(Counter(a[0] for a in world["areas"])),
        "water_polygons": len(world["water"]),
        "note": "World row counts may include merged, clipped, inferred or manually corrected data. No one-to-one mapping is implied."
    }
    if "urban_sample" in world: result["urban_sample"] = world["urban_sample"]
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("osm", type=Path, help="Local OSM XML sample, same extent as optional world")
    parser.add_argument("--world", type=Path, help="Optional compact world JSON from the existing builder")
    args = parser.parse_args()
    if args.osm.stat().st_size > 32*1024*1024:
        parser.error("Use a bounded OSM extract (max 32 MiB).")
    raw = args.osm.read_bytes()
    if b"\x00" in raw or b"<!DOCTYPE" in raw.upper() or b"<!ENTITY" in raw.upper():
        parser.error("Expected plain UTF-8 OSM XML without DTD/entities.")
    try:
        raw.decode("utf-8-sig")
        root = ET.fromstring(raw)
    except (UnicodeDecodeError, ET.ParseError) as exc:
        parser.error(f"Invalid OSM XML: {exc}")
    if root.tag != "osm":
        parser.error("Expected an OSM XML extract.")
    report = {"osm": audit_osm(root)}
    if args.world:
        report["world"] = audit_world(json.loads(args.world.read_text(encoding="utf-8")))
    print(json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
