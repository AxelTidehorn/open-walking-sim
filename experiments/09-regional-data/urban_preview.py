"""Bounded offline CityJSON envelope audit. No map matching or runtime activation."""
import argparse
import collections
import hashlib
import json
import math
from pathlib import Path

MAX_BYTES = 8 * 1024 * 1024
MAX_VERTICES = 100_000
MAX_OBJECTS = 2_000
MAX_FACES = 10_000
MAX_RING = 2_048
MAX_REFERENCES = 500_000
# Thresholds for the experimental diagnostic, not building standards.
FLAT_DEGREES = 5.0
HEIGHT_ABS_TOL = 0.5
HEIGHT_REL_TOL = 0.10
METRIC_CRS = {"https://www.opengis.net/def/crs/EPSG/0/7415",
              "https://www.opengis.net/def/crs/EPSG/0/28992"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def numeric(value, low=-1e8, high=1e8):
    require(type(value) in (int, float) and low <= value <= high, "numeric range")
    return float(value)


def integer(value, low, high):
    require(type(value) is int and low <= value <= high, "integer range")
    return value


def list_of(value, limit):
    require(type(value) is list and len(value) <= limit, "list limit/type")
    return value


def read_input(path, expected_sha):
    # Read no more than the maximum, even if a file grows after stat.
    with Path(path).open("rb") as f:
        raw = f.read(MAX_BYTES + 1)
    require(len(raw) <= MAX_BYTES, "input exceeds byte limit")
    require(hashlib.sha256(raw).hexdigest() == expected_sha, "input hash mismatch")
    def unique(pairs):
        obj = {}
        for k, v in pairs:
            require(k not in obj, "duplicate JSON key")
            obj[k] = v
        return obj
    def bad(_):
        raise ValueError("nonfinite JSON constant")
    try:
        # Preflight nesting before recursive JSON parsing, ignoring quoted braces.
        depth, quoted, escaped = 0, False, False
        for c in raw:
            if quoted:
                if escaped:
                    escaped = False
                elif c == 92:
                    escaped = True
                elif c == 34:
                    quoted = False
            elif c == 34:
                quoted = True
            elif c in (91, 123):
                depth += 1
                require(depth <= 32, "input nesting limit")
            elif c in (93, 125):
                depth -= 1
                require(depth >= 0, "input nesting mismatch")
        require(depth == 0 and not quoted, "incomplete JSON")
        return json.loads(raw.decode("utf-8"), object_pairs_hook=unique, parse_constant=bad)
    except RecursionError as exc:
        raise ValueError("input nesting limit") from exc


def decode_vertices(doc):
    trans = doc.get("transform")
    require(type(trans) is dict, "quantized CityJSON transform required")
    s = list_of(trans.get("scale"), 3)
    t = list_of(trans.get("translate"), 3)
    require(len(s) == len(t) == 3, "transform dimension")
    s = [numeric(v, 1e-8, 1000) for v in s]
    t = [numeric(v) for v in t]
    out = []
    for row in list_of(doc.get("vertices"), MAX_VERTICES):
        require(type(row) is list and len(row) == 3, "vertex dimension")
        q = [integer(v, -2**31, 2**31-1) for v in row]
        out.append(tuple(numeric(q[i]*s[i]+t[i]) for i in range(3)))
    return out


def face_slope(points):
    """Newell normal, translated coordinates; reject degenerate/nonplanar face.
    Orientation is irrelevant (absolute vertical component). No solid validation.
    """
    base = points[0]
    local = [tuple(p[i]-base[i] for i in range(3)) for p in points]
    n = [0.0, 0.0, 0.0]
    for a, b in zip(local, local[1:] + local[:1]):
        n[0] += (a[1]-b[1])*(a[2]+b[2])
        n[1] += (a[2]-b[2])*(a[0]+b[0])
        n[2] += (a[0]-b[0])*(a[1]+b[1])
    norm = math.hypot(*n)
    require(norm > 1e-8, "degenerate roof ring")
    require(all(abs(sum(p[i]*n[i] for i in range(3)) / norm) <= 0.02
                for p in local), "nonplanar roof outer ring")
    return math.degrees(math.acos(min(1., abs(n[2]) / norm)))


def faces_with_semantics(geom):
    sem = geom.get("semantics")
    require(type(sem) is dict, "no surface semantics")
    types = list_of(sem.get("surfaces"), MAX_FACES)
    boundaries, values = geom.get("boundaries"), sem.get("values")
    if geom.get("type") == "Solid":
        require(type(boundaries) is list and len(boundaries) == 1
                and type(values) is list and len(values) == 1, "unsupported solid shells")
        boundaries, values = boundaries[0], values[0]
    elif geom.get("type") not in ("MultiSurface", "CompositeSurface"):
        raise ValueError("unsupported geometry type")
    boundaries, values = list_of(boundaries, MAX_FACES), list_of(values, MAX_FACES)
    require(len(boundaries) == len(values), "semantics mismatch")
    for face, index in zip(boundaries, values):
        if index is None:
            yield face, None
        else:
            integer(index, 0, len(types)-1)
            require(type(types[index]) is dict and type(types[index].get("type")) is str,
                    "invalid semantic surface")
            yield face, types[index]["type"]


def audit_building(obj, vertices, budget):
    require(not obj.get("children") and not obj.get("parents"), "unresolved building parts")
    geometries = list_of(obj.get("geometry", []), 16)
    require(all(type(g) is dict for g in geometries), "invalid geometry")
    # Prefer 2.2, otherwise 2.0; multiple geometries at same LoD are ambiguous.
    candidates = [g for g in geometries if str(g.get("lod")) == "2.2"]
    if not candidates:
        candidates = [g for g in geometries if str(g.get("lod")) in ("2", "2.0")]
    require(len(candidates) == 1, "missing or ambiguous LoD2")
    ground, roof, angles = [], [], []
    holes = unknown_faces = 0
    for face, kind in faces_with_semantics(candidates[0]):
        rings = list_of(face, 64)
        require(len(rings) > 0, "empty surface")
        decoded = []
        for ring in rings:
            indexes = list_of(ring, MAX_RING)
            require(len(indexes) >= 3, "short ring")
            budget[0] -= len(indexes)
            require(budget[0] >= 0, "reference budget exceeded")
            for idx in indexes:
                integer(idx, 0, len(vertices)-1)
            require(len(set(indexes)) >= 3, "degenerate ring")
            decoded.append([vertices[idx] for idx in indexes])
        # Do not silently drop holes; we do not create or triangulate a footprint.
        if kind == "GroundSurface":
            holes += len(rings)-1
            ground.extend(p[2] for ring in decoded for p in ring)
        elif kind == "RoofSurface":
            roof.extend(p[2] for ring in decoded for p in ring)
            angles.append(face_slope(decoded[0]))
        elif kind is None:
            unknown_faces += 1
    require(ground and roof, "missing semantic ground or roof")
    require(unknown_faces == 0, "unclassified surfaces")
    lo, hi = min(ground), max(ground)
    roof_lo, roof_hi = min(roof), max(roof)
    require(0 < roof_hi-lo <= 1000 and roof_lo >= lo-0.1, "inconsistent height envelope")
    a = obj.get("attributes", {})
    require(type(a) is dict, "bad attributes")
    # No assumption that these values are observed facts or unit-normalized.
    def opt_num(key, lower, upper):
        v = a.get(key)
        return None if v is None else numeric(v, lower, upper)
    def opt_int(key, lower, upper):
        v = a.get(key)
        return None if v is None else integer(v, lower, upper)
    declared = opt_num("measuredHeight", 0, 10000)
    extent = roof_hi-lo
    difference = None if declared is None else abs(declared-extent)
    flags = []
    if difference is not None and difference > max(HEIGHT_ABS_TOL, HEIGHT_REL_TOL*extent):
        flags.append("declared_height_conflict")
    if hi-lo > 0.1:
        flags.append("ground_not_level")
    source_roof = a.get("roofType")
    if type(source_roof) is not str or source_roof not in (
            "slanted", "horizontal", "multiple horizontal", "unknown"):
        source_roof = None
    slope_hint = "sloping_present" if max(angles) > FLAT_DEGREES else "horizontal_like"
    if ((source_roof == "slanted" and slope_hint == "horizontal_like") or
            (source_roof in ("horizontal", "multiple horizontal") and slope_hint == "sloping_present")):
        flags.append("roof_class_conflict")
    return {
        "geometry_basis": "semantic_lod2_envelope",
        "roof_max_above_ground_min": round(extent, 3),
        "roof_min_above_ground_min": round(roof_lo-lo, 3),
        "ground_span": round(hi-lo, 3),
        "roof_slope_hint": slope_hint,
        "roof_faces": len(angles),
        "ground_surface_holes": holes,
        "declared_height_unverified": declared,
        "height_difference": None if difference is None else round(difference, 3),
        "source_roof_class_unverified": source_roof,
        "source_storeys_unverified": opt_int("storeysAboveGround", 0, 200),
        "source_year_unverified": opt_int("yearOfConstruction", 1, 2100),
        "facade_material": None,
        "facade_colour": None,
        "flags": flags,
    }


def audit(doc):
    require(type(doc) is dict and doc.get("type") == "CityJSON"
            and doc.get("version") in ("1.1", "1.1.0", "2.0"), "unsupported CityJSON")
    # CRS on its own is not proof of epoch, accuracy, horizontal alignment or datum.
    metadata = doc.get("metadata") or {}
    require(type(metadata) is dict, "bad metadata")
    crs = metadata.get("referenceSystem")
    metric = type(crs) is str and crs in METRIC_CRS
    objects = doc.get("CityObjects")
    require(type(objects) is dict and len(objects) <= MAX_OBJECTS, "object limit/type")
    vertices = decode_vertices(doc)
    rows, rejections = [], collections.Counter()
    budget = [MAX_REFERENCES]
    for oid, obj in sorted(objects.items()):
        require(type(oid) is str and 0 < len(oid) <= 256 and type(obj) is dict,
                "invalid object identity")
        if obj.get("type") != "Building":
            rejections["non_building_or_part"] += 1
            continue
        try:
            row = audit_building(obj, vertices, budget)
        except ValueError as exc:
            if budget[0] < 0:
                raise
            rejections[str(exc)] += 1
            continue
        if not metric:
            row["flags"].append("metric_crs_unverified")
        rows.append(dict(id=oid, **row))
    return {"version":1, "status":"research_preview", "runtime_enabled":False,
            "coordinates": "declared_metric_crs" if metric else "units_unverified",
            "rows":rows, "rejections":dict(sorted(rejections.items()))}


def summary(result):
    rows = result["rows"]
    flags = collections.Counter(f for r in rows for f in r["flags"])
    return {"status":result["status"], "runtime_enabled": False,
            "coordinates":result["coordinates"], "audited":len(rows),
            "rejections":result["rejections"], "flags":dict(sorted(flags.items())),
            "field_coverage": {k:sum(r[k] is not None for r in rows)
                               for k in ("declared_height_unverified", "source_roof_class_unverified",
                                         "source_storeys_unverified", "source_year_unverified",
                                         "facade_material", "facade_colour")},
            "roof_slope_hints": dict(collections.Counter(r["roof_slope_hint"] for r in rows)),
            "geometry_height_span_source_units": ([min(r["roof_max_above_ground_min"] for r in rows),
                                                    max(r["roof_max_above_ground_min"] for r in rows)]
                                                   if rows else None),
            "height_difference_span_source_units": (
                [min(r["height_difference"] for r in rows if r["height_difference"] is not None),
                 max(r["height_difference"] for r in rows if r["height_difference"] is not None)]
                if any(r["height_difference"] is not None for r in rows) else None)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--sha256", required=True, help="independently pinned local input digest")
    parser.add_argument("--rows", action="store_true", help="local diagnostic; do not redistribute")
    args = parser.parse_args()
    result = audit(read_input(args.input, args.sha256))
    print(json.dumps(result if args.rows else summary(result), indent=2, allow_nan=False))


if __name__ == "__main__":
    main()
