# Urban prototype 05 — offline OSM preview and source topology

This is an experimental import path for PR #205, not a new shipping location.
The real Växjö data has not been available in the development environment.

## From a local OSM extract to the lab

From `game/` (no Lantmäteriet credentials required for preview):

    python3 tools/build_world.py --urban-sample=56.8777,14.8091,250 --urban-plan
    python3 tools/build_world.py --urban-sample=56.8777,14.8091,250 --urban-preview /path/vaxjo.osm > /tmp/urban-vaxjo-preview.json
    python3 tools/urban_audit.py /path/vaxjo.osm --world /tmp/urban-vaxjo-preview.json
    godot --headless --path . --script experiments/urban_compare.gd -- --world=/tmp/urban-vaxjo-preview.json --district=-240,-240,480,480
    godot --path . experiments/urban_slice.tscn -- --world=/tmp/urban-vaxjo-preview.json --district=-240,-240,480,480

The plan emits an exact source URL for a 500 × 500 m rectangle. Download
the OSM XML once and keep it outside committed game data. For a preview,
the build requires a local file; it does not fetch OSM or Swedish enrichment data.
Use the normal enriched build later when access is available (omit
`--urban-preview`). Do not install preview output as a playable location.

The preview uses a **flat synthetic elevation grid** and no land-cover data,
Lantmäteriet buildings or NVDB enrichment. Street widths, architecture and
props still use the existing generator's approximations. It does not evaluate
real slopes, visual accuracy or frame rates. The lab labels the placeholder
terrain and reports the source hash, requested/declared bounds, terrain and
enrichment mode; bounds coverage is not proof of mapping completeness.

## OSM shape handling

- Building ways and supported simple multipolygon relations are validated
  before import. Join fragments by actual node IDs, including reversed
  fragments, without coordinate snapping. Building type and explicit integer
  levels are carried into the existing compact building rows.
- A tagged building/area relation owns its same-feature outer member
  outlines, including when rejected, to avoid duplicate buildings or
  accidentally filling a courtyard. Independently mapped inner buildings
  are not suppressed.
- Review unsupported hole-bearing, disconnected, branching, missing-node,
  self-intersecting or too-complex shapes using the bounded rejection report.
  Courtyard geometry and disjoint relation outers are **not rendered**; the
  compact row currently holds one ring. No fabricated geometry to repair them.
  Some polygons crossing the viewport with no vertex inside are still missed.
- Complete mapped pedestrian surface relations can use the existing yard
  classes. Other source attributes (roof, material, year, exact facade
  details) are audited, not magically recovered.
- These checks apply only to temporary urban samples. Existing shipping
  imports are unchanged. In the enriched path, the report describes OSM
  import before enrichment.

## Verified here (synthetic only)

Nine Python tests passed, including legacy audit tests and actual offline
builds with network and external enrichment imports explicitly blocked.
The new fixture contains reversed multipolygon fragments, a same-feature
outer duplicate, two hole-bearing relations, invalid/missing building or
road geometry, a valid paved square, an independently tagged inner building,
and invalid-source/CLI negative controls.

Godot 4.8 headless generated both A/B variants and loaded the visual lab
with the same exported synthetic 500 m world. Four building rows, one road
and one area were imported; A/B preserved four footprints and reported
32,491 static triangles and 2,420 instance transforms per variant. No
candidate frontage was applied in this fixture; this is an integration
test, not evidence for the urban facade treatment. No rendered image or
Godot 4.5 / Mobile performance measurement was obtained.

## Next gate

Obtain the real Växjö rectangle and run the same audit and lab. Inspect how
many actual buildings/squares are missing (including hole-bearing relations)
before choosing whether to extend the format with polygon holes. Compare
street-level photo compositions on the same cameras, and later repeat with
real elevations, measured widths and reliable building attributes. Keep
the normal place selector/shipping content untouched until this passes.
