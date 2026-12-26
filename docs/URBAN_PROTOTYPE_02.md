# Urban prototype 02 — the continuous street front

Status: Experiment, 2026-12-26. Follow-up to [prototype 01](URBAN_PROTOTYPE_01.md)
and #128. This is not a new game location or an accepted urban generation
rule. The normal place picker, world data, default generator behaviour and
saved edits remain unchanged. The source geometry used in the test is
**synthetic**, not Växjö.

## What we built

The normal generator gives small enough untyped/residential buildings a
private plot (fences, driveways, garden props). On a continuous row of
city buildings this produces the wrong public/private-space structure.

`world/urban_frontage.gd` detects a conservative candidate row only in an
explicit local-metre district of at most 650 m:

- Building type must support an urban row; known detached/linked/villa,
  outbuilding and manually edited buildings are excluded. Explicit mapped
  apartments, retail and commercial buildings can contribute evidence.
- A complete footprint of at least 90 m² must have a facade >=6 m nearly
  parallel to a level street segment, 0.25–5.5 m from the carriageway edge,
  with the street on the actual exterior side of the facade.
- At least three nearby facades must line up, with <=2.5 m gaps, <=1.5 m
  frontage step and at least 24 m total facade width. A gap is never filled
  with geometry; the opposite side of the street is a separate group.
- Known floor counts are unchanged. Where the source lacks levels, for
  eligible untyped/residential/apartment rows we try the lower median of
  at least two mapped neighbouring counts (2–6 levels, spread <=2), otherwise
  a deliberately neutral three-floor candidate. No invented floor value is
  written to the source row. Named POI uses keep their legacy treatment.
- Apply only to a fresh generator with `urban_district` set and to footprints
  that remain unchanged by the normal road-clearance pass. The candidate
  uses the existing building meshes and removes the private-house plot
  classification for the affected houses. This also suppresses its
  associated driveway, garden and standalone letterbox generation.

This deliberately does **not** close footprint gaps, pave every lawn,
assign actual roof type or building age, re-create real shopfronts,
or force new windows on party walls. Roof/eave overlaps, urban ground
surfaces, real data coverage and facades are the next visual work.
Fully imported building-use/height provenance still needs the separate
#128 descriptor investigation. The sample rule is not a global classifier:
curved streets, a facade spanning several short road segments, incomplete
edge geometry and uncertain attributes may result in missed candidates.

## A/B lab

Open `res://experiments/urban_slice.tscn` and Run Current Scene, or:

    cd game
    godot --path . res://experiments/urban_slice.tscn

The scene builds the same small synthetic map twice through the actual
WorldGenerator and WorldView. Switch between A (legacy) and B (frontage
candidate) without changing the camera. Street, square, courtyard/park and
overview views, plus 24/135 mm equivalent horizontal field of view, make the
changes repeatable. Red markers show accepted frontier edges visually
(first pass). Fixed illustrative daylight uses the world shader but not the
game's post-processing or actual photo mode. No player controls or full
game loop in this lab; it does not create cache or save files.

## Measured synthetic result

One local Godot 4.8 headless comparison (240 × 240 m terrain, explicitly
selected 180 × 140 m district, invented nine-building map):

| Metric | A: current | B: frontage |
|---|---:|---:|
| Buildings | 9 | 9 |
| Private plots | 9 | 1 |
| Generated instance transforms | 2,385 | 1,402 |
| Static mesh triangle count | 20,663 | 21,085 |
| Wall/collision segments | 1,248 | 1,045 |
| CPU generation (single run, approximate) | 132 ms | 115 ms |

Two independent street-front groups of four buildings, 48 m per side.
Four buildings had observed fixture heights; four unknown counts received
a three-floor experimental value derived from mapped counts 3 and 4.
All nine output footprints and known wall heights were preserved; the
separate mapped villa retained its own plot and height. The complete default
world-output SHA-256 for this exact fixture matched before and after the
generator change. That is not a full Moheda/Sälka regression test.

The static mesh triangle count rose slightly because the candidate draws
more storeys on previously unknown buildings. The dropped instances are
generated transforms, **not** actual draw calls, rendered primitives or a
measured FPS gain. No timing budget can be derived from this tiny sample.

## Real data: repeatable next run

The normal builder now has a temporary Swedish sample mode using the same
source services and projection. It adds no entry to `world/areas.gd`.
The historical stress-test centre is a candidate, not an already checked
district boundary.

From `game/`, inspect the proposed 500 × 500 m bounding box without any
network requests:

    python3 tools/build_world.py --urban-sample=56.8777,14.8091,250 --urban-plan

With the usual Lantmäteriet credentials and external data access:

    python3 tools/build_world.py --urban-sample=56.8777,14.8091,250 /path/to/extent.osm > /tmp/urban-vaxjo.json
    python3 tools/urban_audit.py /path/to/extent.osm --world /tmp/urban-vaxjo.json
    godot --headless --path . --script experiments/urban_compare.gd -- --world=/tmp/urban-vaxjo.json --district=-240,-240,480,480

Omit the cached OSM argument only if the existing OSM API access is usable.
The builder's standard external enrichments still apply; dry-run planning
and argument rejection were tested offline, the external source retrieval
was not. The generic `urban_sample` area name means the region lookup is
currently neutral; it is not a claim that Växjö lacks regional style.

The comparison command rejects samples wider than 650 m and districts
outside the sample. It prints an `URBAN_COMPARE` JSON record with source
row indices, observed/suggested storeys, treatment flags and baseline/
candidate geometry counts. It does not edit map data. Run without arguments
for the synthetic fixture. To decide whether to promote the rule, inspect
the actual street frontages, plazas and courtyards in the real source;
verify roof silhouette, narrow sidewalk/forecourt treatment and camera
views. Measure real Mobile-rendered PC performance only after visual review.

## Checks passed

    godot --headless --path . --script tests/test_urban_frontage.gd
    godot --headless --path . --script tests/test_urban_generator.gd
    godot --headless --path . --script experiments/urban_compare.gd
    godot --headless --path . res://experiments/urban_slice.tscn --quit-after 10

The first test covers continuous and discontinuous rows, split road ways,
bridge/driveway exclusion, opposing sides, known homes and manual edits;
the second exercises the real generator. The local-file comparison mode
and out-of-bounds rejection were checked with a synthetic exported fixture.
The five earlier Python city-audit/import tests and the walking tests
passed again. A real city extract, interactive graphics driver/display
and the project's 4.5 baseline were unavailable. The scene initializes
headless, but red-first visual confirmation, actual Mobile rendering and
the broader full-world regression suite remain open. No city visuals or
performance on actual PC hardware are claimed.
