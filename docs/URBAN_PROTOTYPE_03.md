# Urban prototype 03 — facades, mapped ground, real negative control

Follow-up to [prototype 02](URBAN_PROTOTYPE_02.md), still an experiment in PR #205.

## What changed

- An applied, opt-in frontage with at least two observed/experimental storeys and no recorded use, named POI or hand edit can draw a deterministic brick/plaster palette. The existing window, interior and roof machinery is reused. The palette is a visual approximation, never an observed material or a new map tag.
- A small horizontal band on the inspected street face separates the ground floor from the upper storeys. Houses with this treatment use a shallow sill rather than a villa canopy and steps; the normal door clearance metadata is kept. The terrace/villa/carport variants are not chosen for this fallback. A named cafe and a recorded use in the fixture retain their existing facade treatment.
- A complete closed, explicit ground-level pedestrian way or square tagged `surface=asphalt` or `surface=gravel` joins the existing `paving_stones` rule. The normal compact `areas` schema and yard materials are used. Existing yard surfaces are also indexed as street clearance, so placement routines using `in_street` respect them. Surface/footstep query and clearance were checked away from the roads. No blanketing of courtyards or green land, and no new inferred shops.
- The headless comparison report now exposes the facade recipe, street-band count and shallow-entry count for each candidate.

## Results

The same synthetic fixture, Godot 4.8 headless:

| Metric | Legacy | Urban candidate |
| --- | ---: | ---: |
| Buildings | 9 | 9 |
| Private plots | 9 | 1 |
| Instance transforms | 2,385 | 1,402 |
| Static mesh triangles | 20,663 | 20,708 |
| Facades treated | 0 | 8 |
| Street bands / shallow entries | 0 / 0 | 8 / 8 |

Same output footprints, observed wall heights and detached-house plot/height. The serialized complete default fixture output again matched before and after this change (SHA-256 `6440de0588ebf17e334def229f58a1d536d7bd857ffef4d71cb40f17e9ecc05b`). This is not a full-world regression or a GPU benchmark.

**Actual map-data negative control:** the `b` and `r` arrays from the existing repository's `game/data/moheda.json` (blob `b022cbff561836e2a1773739ee20d3aaab86a23c`, 1,642 building rows and 170 road rows) were tested in 16 overlapping 500 m windows around the centre. The classifier found zero candidates and zero groups. This checks specificity on these observations, not rendering or the entire town and not positive detection in a real large city. No source map was changed or checked in a second time.

## Reproduce

From `game/`:

    python3 -m unittest discover -s tests -p test_urban_audit.py
    godot --headless --path . --script tests/test_urban_frontage.gd
    godot --headless --path . --script tests/test_urban_generator.gd
    godot --headless --path . --script tests/test_urban_holdout.gd
    godot --headless --path . --script experiments/urban_compare.gd
    godot --path . experiments/urban_slice.tscn

The holdout accepts `-- --world=/path/to/moheda.json` for a local copy. The test only reads building/road observations. A future mapping update could legitimately trigger the negative-control assertion; inspect those rows instead of blindly changing the test.

## Next gate

The proposed 500 × 500 m Växjö extract was not accessible from the execution environment. Use the existing sample plan and normal data pipeline in prototype 02 once the raw OSM and terrain access are available. Review real street views at eye level, facades, roof transitions, gaps and protected backyards. Only add an inferred narrow pavement strip if it demonstrably joins a mapped pedestrian surface, without covering green/yard/water or blocking a door. Party-wall openings, roof silhouette and courtyard-specific treatment still need real examples; don't infer them from proximity alone. Real renderer/PC performance and the project's Godot 4.5 baseline remain untested. Keep the candidate opt-in.
