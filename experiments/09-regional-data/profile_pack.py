"""Offline road-marking reference preview, not a game format or activation path."""
import gzip
import hashlib
import json
import random
from pathlib import Path

ROOT = Path(__file__).parent
LIMIT = 64 * 1024
SPECS = {
    "SE": ("M1", ("built_up", "outside_built_up"), "se_m1"),
    "NO": ("1000", ("speed_le_50_kmh",), "no_1000"),
}
ROLES = ("centre_line", "lane_line")


def encoded(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True,
                      separators=(",", ":"), allow_nan=False).encode("utf-8")


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def keys(obj, names):
    require(type(obj) is dict and set(obj) == set(names.split()), "unexpected fields")


def bounded_int(value, low, high):
    require(type(value) is int and low <= value <= high, "invalid dimension")


def expected(country):
    require(type(country) is str and country in SPECS, "unsupported country")
    code, contexts, prefix = SPECS[country]
    return {f"{prefix}_{role}_{context}": (code, role, context)
            for role in ROLES for context in contexts}


def compile_preview(catalogue, country):
    wanted = expected(country)
    rows = []
    for record in catalogue["records"]:
        rid = record["id"]
        if rid not in wanted:
            continue
        p = record["parameters"]
        require(record["country"] == country and record["region"] is None
                and record["evidence"] == "normative_reference"
                and record["activation"] == "research_only"
                and record["feature"] == "road_marking", "ineligible reference")
        require((p["code"], p["role"], record["context"]) == wanted[rid],
                "reference scope mismatch")
        def mm(m):
            require(type(m) in (float, int) and 0 < m <= 50, "invalid metres")
            result = round(m * 1000)
            require(abs(result - m * 1000) < 1e-6, "fractional millimetres")
            return result
        rows.append(dict(id=rid, code=p["code"], role=p["role"],
                         context=record["context"], shape=p["shape"],
                         colour=p["colour"], dash_mm=mm(p["dash_m"]),
                         gap_mm=mm(p["gap_m"]),
                         widths_mm=sorted(mm(x) for x in p["width_options_m"]),
                         sources=sorted(record["source_ids"])))
    pack = dict(version=1, country=country, status="research_preview",
                runtime_enabled=False, rows=sorted(rows, key=lambda x: x["id"]))
    validate(pack, country)
    return encoded(pack)


def validate(pack, country):
    wanted = expected(country)
    keys(pack, "version country status runtime_enabled rows")
    require(type(pack["version"]) is int and pack["version"] == 1
            and pack["country"] == country and pack["status"] == "research_preview"
            and pack["runtime_enabled"] is False, "wrong pack identity or status")
    require(type(pack["rows"]) is list and len(pack["rows"]) == len(wanted),
            "missing or excessive rows")
    seen = set()
    for r in pack["rows"]:
        keys(r, "id code role context shape colour dash_mm gap_mm widths_mm sources")
        rid = r["id"]
        require(type(rid) is str and rid in wanted and rid not in seen, "wrong row ID")
        seen.add(rid)
        require((r["code"], r["role"], r["context"]) == wanted[rid], "scope mismatch")
        require(r["shape"] == "broken_line", "unknown shape")
        require(r["colour"] == ("yellow" if country == "NO" and
                               r["role"] == "centre_line" else "white"), "wrong colour")
        bounded_int(r["dash_mm"], 1, 20000)
        bounded_int(r["gap_mm"], 1, 20000)
        w = r["widths_mm"]
        require(type(w) is list and 1 <= len(w) <= 8, "wrong widths")
        for x in w:
            bounded_int(x, 10, 500)
        require(w == sorted(set(w)), "duplicate or unordered widths")
        source_ids = {"SE": ["se_tsfs_2010_171", "se_vagmarkesforordning"],
                      "NO": ["no_n302_2025", "no_n302_colour"]}
        require(r["sources"] == sorted(source_ids[country]), "unknown provenance")


def read_preview(raw, trusted_digest, country):
    require(type(raw) is bytes and len(raw) <= LIMIT, "oversized pack")
    require(sha(raw) == trusted_digest, "pack hash mismatch")
    def unique(pairs):
        d = {}
        for k, v in pairs:
            require(k not in d, "duplicate JSON key")
            d[k] = v
        return d
    def reject_constant(_):
        raise ValueError("nonfinite JSON value")
    # Bounded bytes before parsing, shallow structure after parsing. Python's
    # parser may reject deeper data first; translate recursion failure.
    try:
        pack = json.loads(raw.decode("utf-8"), object_pairs_hook=unique,
                          parse_constant=reject_constant)
    except RecursionError as exc:
        raise ValueError("too deeply nested") from exc
    pending = [(pack, 0)]
    while pending:
        obj, depth = pending.pop()
        require(depth <= 6, "too deeply nested")
        if type(obj) is dict:
            pending.extend((v, depth + 1) for v in obj.values())
        elif type(obj) is list:
            pending.extend((v, depth + 1) for v in obj)
    validate(pack, country)
    return pack


def select_preview(pack, country, code, role, context, presence, explicit_width_mm=None):
    """Report a reference only; never infer installation or override map facts."""
    validate(pack, country)
    if presence != "present":
        return None
    for r in pack["rows"]:
        if (r["code"], r["role"], r["context"]) == (code, role, context):
            widths = r["widths_mm"]
            if explicit_width_mm is not None:
                bounded_int(explicit_width_mm, 1, 5000)
                status = "explicit_width" if explicit_width_mm in widths else "width_conflict"
                width = explicit_width_mm
            elif len(widths) == 1:
                width, status = widths[0], "single_reference_width"
            else:
                width, status = None, "width_unresolved"
            return {"reference": dict(r), "width_mm": width, "status": status}
    return None


def measure():
    files = ("catalog.json", "data_samples.json", "landscape_index.json", "road_sign_inventory.json")
    catalogue = json.loads((ROOT / "catalog.json").read_text())
    def sizes(data):
        return {"json_bytes": len(data), "gzip_bytes": len(gzip.compress(data, mtime=0))}
    raw = sum((ROOT / f).stat().st_size for f in files)
    compact = [encoded(json.loads((ROOT / f).read_text())) for f in files]
    report = {"research_disk_bytes": raw,
              "research_compact_bytes": sum(len(x) for x in compact),
              "research_separate_gzip_bytes": sum(sizes(x)["gzip_bytes"] for x in compact)}
    for country in SPECS:
        rows = [r for r in catalogue["records"] if r["country"] == country]
        ids = {i for r in rows for i in r["source_ids"]}
        sources = [s for s in catalogue["sources"] if s["id"] in ids]
        report[country] = {"catalogue_slice": sizes(encoded(dict(records=rows, sources=sources))),
                           "preview": sizes(compile_preview(catalogue, country))}
    # Synthetic attributes only: no footprint, texture, city sample or coverage claim.
    rng = random.Random(42)
    materials = ("brick", "plaster", "stone", "unknown")
    roofs = ("gabled", "hipped", "flat", "unknown")
    rows = []
    for i in range(10000):
        floors = rng.randrange(1, 9)
        rows.append([10000000 + i * 7, floors * 300 + rng.randrange(0, 250),
                     floors, rng.choice(materials), rng.choice(roofs), rng.randrange(3)])
    fields = ("building_id", "height_cm", "floor_count", "facade_material", "roof_shape", "basis")
    report["synthetic_10000_buildings"] = {
        "verbose": sizes(encoded([dict(zip(fields, r)) for r in rows])),
        "column_header_rows": sizes(encoded(dict(fields=fields, rows=rows)))}
    return report


if __name__ == "__main__":
    import sys
    if sys.argv[1:] != ["measure"]:
        raise SystemExit("usage: profile_pack.py measure")
    print(json.dumps(measure(), indent=2))
