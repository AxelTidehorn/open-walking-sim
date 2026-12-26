"""Small experiment: import explicitly mapped, closed paver squares.

No new world schema. Existing generator's square-sett yard is a visual
approximation, not a claim about the actual geometry of the individual stones.
"""


def mapped_paver_square(tags, refs, nodes):
    """Return existing yard kind only for a complete, ground-level OSM way."""
    if tags.get("surface") != "paving_stones":
        return None
    if not (tags.get("place") == "square" or
            (tags.get("highway") == "pedestrian" and tags.get("area") == "yes")):
        return None
    if (tags.get("area") == "no" or "building" in tags or
            tags.get("bridge") not in (None, "no") or
            tags.get("tunnel") not in (None, "no") or
            tags.get("layer", "0") != "0" or
            tags.get("natural") == "water" or "waterway" in tags):
        return None
    if len(refs) < 4 or refs[0] != refs[-1] or len(set(refs)) < 3 or not all(r in nodes for r in refs):
        return None
    return "sett_square"
