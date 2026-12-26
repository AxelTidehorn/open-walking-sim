# Urban prototype 01 — build a convincing Swedish city one district at a time

**Status: Experiment, 2026-12-26.** Owner asked to start the larger-city
work. This is a bounded follow-up to #128 and
[Stress test 01](STRESS_01_VAXJO.md), not a new playable place or a decision
to release all locations (D-011). No permanent change to the world format,
streaming architecture, shipping map data or place picker. The next step is
a repeatable urban visual test in the existing game pipeline, not a new
whole-city build.

**Follow-up:** [Urban prototype 02](URBAN_PROTOTYPE_02.md) implements
the first opt-in continuous-frontage rule and a synthetic A/B lab using
the real generator. It adds a bounded temporary sample mode for the next
real Växjö test; no actual city extract has been processed yet.

## Starting evidence

The 2026-12-24 central Växjö test already provided a useful control.
The 2.6 km square had 5,149 buildings, 2,055 roads/paths, 2,861 draws and
4.46M primitives; generation was 152 s (a later same-run build-34 comparison
improved 177 to 134 s). 4 km took 509 s at 2.5 GB generator peak memory;
8 km was stopped at 22 minutes. These were headless/software-rendered
observations, not measured FPS on target PC hardware. D-036's newer built
tile cache helps warm loads; it has not yet been measured for this city.

The qualitative problem matters equally: the 2.6 km result looked like
a big village, with lawns between buildings, missing squares, no convincing
perimeter blocks or street-level shop rhythm. 97% of mapped buildings lacked
storey counts. The new goal is city morphology and continuity at eye height,
not simply building count.

## First implementation

- `game/tools/urban_audit.py` audits local source OSM XML and optionally the
  compact world JSON, without fetching or editing either. It reports building
  tag coverage, square candidates by object ID and geometry status, surfaces,
  and compiled building/road/area counts. These are aggregate / object-level
  diagnostics, not a source-ID join; a source tag can be incorrect and a
  multipolygon's ring assembly needs separate validation.
- `game/tools/urban_surfaces.py` and `build_world.py` now classify a complete
  ground-level closed way with `surface=paving_stones` and either a mapped
  square or explicitly areal pedestrian way as the existing `sett_square`
  yard, before road processing. It will thus use existing yard rendering
  and street clearance, not a new mesh or format. This also keeps an ordinary
  closed pedestrian path a road. The square-sett appearance is an approximate
  material, not exact pavement reconstruction.
- Asphalt/gravel squares are diagnostic candidates only; their imported
  clearance and rendering need an explicit check. Multipolygon squares with
  holes are intentionally not added by the new rule. Existing stone-area
  handling remains unchanged. Do not pave all central lawns or infer a square
  just from a closed road: parks, courtyards and real green spaces matter.

Run from repository root with a local sample of the same extent:

    python3 game/tools/urban_audit.py /path/to/city.osm --world /path/to/city.json
    python3 -m unittest discover -s game/tests -p test_urban_audit.py -v

Five tests passed, including the actual builder CLI on synthetic cached XML
with external enrichment stubbed. Source data from the earlier Växjö stress
test was not available in this checkout, so no new real-city coverage
statistics or visual improvement are claimed. No shipped data was rebuilt.

## First city slice: proposed test plan

Start with central Växjö, because the stress test is our control. Reuse its
source centre, select a compact 400–600 m district around the city centre,
and verify that it contains paved space, continuous street frontage, a
secondary side street and an inner courtyard. Exact bounding box and
walking route to be chosen after inspecting the real cached data; these
dimensions are a test proposal, not a shipping map scale.

1. **Data and ground:** keep the existing matched footprint geometry, named
   POIs, walking routes, streets and terrain. Run the audit against the
   actual OSM extract and current compact world. Confirm both previously
   missing squares, their geometry and surfaces. Red-first render new yard
   meshes; compare pedestrian-height scenes before/after. Recheck that
   road crossings, trees, water and genuine green areas are not broken.
2. **Blocks:** compare open suburban plot treatment against urban street
   edge rules using existing building and street helpers. Respect footprint
   orientation, setbacks and building entrance evidence. Suppress default
   house lawns/fences/driveways in dense fronts only where actual block
   context supports that. Preserve genuine courtyards and gaps; never join
   unrelated buildings merely because they appear close.
3. **Building metadata:** inspect the existing Lantmäteriet building pipeline
   before adding another dataset. Check the real availability, licence and
   match quality of complementary height/age/use/roof data as described in
   `experiments/09-regional-data/urban_followup.md`. Use mapped facts first,
   a deterministic block-specific fallback second; mark inferred values.
   No shared descriptor format decision before a concrete comparison.
4. **Street-facing façades:** use the existing generator and façade palette
   to try a small range (historic/masonry mixed-use, ordinary urban apartment,
   post-war block). Ground-floor signs/windows only where mapped use or
   documented inference supports them. Reuse existing signs and material
   batches; no per-window nodes/lights. Compare at street height, in a
   courtyard and through the actual camera's 24/135 mm views.
5. **Public space and life:** check benches, lamps, shops, parked traffic,
   crossings and public transport already implemented; tune density and
   placement, do not introduce new systems yet.
6. **Scale:** measure the same route with fixed time, weather, camera views,
   map source revision and settings. Only after visual acceptance expand
   to the 2.6 km stress extent; then 4 km if justified. Profile lake/road
   build phases separately; compare cold generation vs kept-tile warm
   load, memory and actual PC runtime. Test conservative culling and
   spatial batches using existing implementation/issues (#67/#189).
   The hybrid delivery experiment (#201) and city streaming remain separate
   architecture decisions; benchmark them rather than adopting a new engine.

## Acceptance / report

For each baseline and candidate capture the same street, square, courtyard
and skyline views, both with regular walking and camera zoom. Check building
silhouette, readable frontage and stable surroundings; reject false
geometry/occlusion, missing real streets and noticeable LOD popping.
Report generation phase seconds, cold/warm load, data/cache bytes, peak
process memory, draw calls, rendered primitives, CPU/GPU median and p95/p99
frame time on the same PC and renderer. Mark unmeasured values, use repeated
runs, and keep the existing small-place regression targets separate.
A candidate is not accepted just because it has lower draw calls.

Keep all production-place expansion paused until the owner decides to
release a verified slice. Next concrete task: retrieve or regenerate only
the compact city source sample, run the audit and render a fixed baseline.
