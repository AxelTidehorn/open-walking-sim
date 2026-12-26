# Dense cities: deferred experiment notes

Historical status (2026-12-21): follow-up proposal only, not a design decision or measured budget.

Update 2026-12-26: the owner asked to start the bounded city experiment.
See [Urban prototype 01](../../docs/URBAN_PROTOTYPE_01.md) for its active
scope, tests and next steps, and [Stress test 01](../../docs/STRESS_01_VAXJO.md)
for later measured evidence. The following notes remain the historical
research proposal; no production-place expansion or streaming decision
has been accepted.
Keep the regional research track moving. The initial data work remains #120
(P2 after #71 and #49); compatible later work sits in #70 (façades), #67
(dense-street occlusion) and #48/#60 (streaming and memory). No new engine subsystem,
priority or production change is proposed by this note.

## Fidelity: map facts first, typology second

- Preserve actual footprint, entrance where mapped, height, levels, roof type
  and building use where known; inspect the current generator before adding any
  fallback. EUBUCCO may complement OSM with height and age where available.
  Its sources, conventions and licences vary; evaluate a single bounded sample
  and match geometries before merging. Don't invent an age from missing data.
- Scale from country and local climate to district/block, then known era and
  building use. A Paris perimeter block, Helsinki free-standing 1950s slab,
  industrial shed and suburban detached house must not share one window grid.
  Distinguish street-facing ground floors, setbacks/courtyards and rear sides.
- Candidate procedural façade grammar (not fixed schema): plinth/storefront
  entry; floor rhythm; window row/bay grouping; major projections (balconies,
  bay windows, cornice); roof silhouette. Constrain palette and form through
  existing art direction. Add replacement materials/details without replacing
  known footprints. Never generate every block the same just to reduce draw
  calls, or claim the generated appearance is a real-building reconstruction.
- Use only original generic recipes; municipal drawings, building-stock
  examples and public space guidelines are measurements/context, not permission
  to reproduce existing models or proprietary artwork.
- Start with one compact dense district and two contrasting blocks. Compare
  references at walking-height, pavement-to-façade, courtyard, skyline, and
  camera focal length. Record unknowns, missing metadata and visible errors.

## Performance: measure before setting limits

The existing Sälka-specific software-rendered primitive/draw call limits (#45)
are not a universal budget for a city or a device FPS promise. D-010 selects PC as primary; iPad is an optional test platform, not the city budget. Reuse the Mobile renderer, current 480p presentation and #67's controlled dense-street setup; use representative PC hardware. #11 is an older device-oriented issue, not an adopted constraint.

1. Establish repeatable baseline, fixed route/cameras/time/weather, scene seed,
   simulation state and resolution. Record CPU/GPU frame-time medians and p95,
   spikes, draw calls, rendered primitives, memory, load and generation time.
   Keep build-time work separate from runtime; report unavailable metrics.
2. Compare the same block with (a) current façade, (b) batched material/atlas
   cues and relief limited to major shape changes, (c) near-camera geometric
   detail plus coarse distant material-based detail, keeping the exterior
   silhouette stable. Avoid one node, draw call or real light per window.
   Reuse existing spatial mesh batches where possible; evaluate finer
   batch granularity only against actual draw/occlusion tradeoffs.
3. Examine screen/projected size, not only walking distance: the photography
   system's 24 and 135 mm views and prone/low camera matter. Preserve visible
   silhouette and patterns without obvious popping or disappearing windows.
   Test occlusion conservatively with opaque building cores (#67); no false
   occlusion through openings, at pedestrian height or when zoomed.
4. Measure geometry, material/shader, shadow, objects/instance count,
   visibility/culling and memory separately. Reuse current WorldView 256m static mesh cells, 128m instance cells and nearby geometry handling. Sälka already has experimental offline tile streaming, background build and 3ms paced attachment; its 800/1400m load/drop distances are not universal city settings. Extend existing #48/#60 only if the experiment demonstrates a need; no full building interiors.
5. Introduce a performance budget from the measured bottleneck and target
   devices/quality tiers. Gate the proposed details on comparable screenshots,
   repeated frame timings and memory. No numerical city-wide target is set yet.

This is not a request to implement all of the above at once. Finish the data
catalogue and existing baseline/stable-choice work first, then compare the
smallest useful urban façade/visibility experiment under existing issues.

## Current main integration seam (inspected 2026-12-21)

`game/tools/build_world.py` emits building rows of kind, planar points and
building:levels (or zero). Supplementary height, roof, material, and original
stable source ID are not yet retained by this compact building path.
`game/world/generator.gd` has Swedish facade palette weights (FAC), a nominal
floor height (FH) and existing facade/archetype helpers. `game/world_view.gd`
reads world JSON and batches meshes. Existing #70 work is partly present in
main; build on it rather than add another facade system. Add a versioned optional
descriptor or side table keyed by stable building ID; old worlds must still
parse and regenerate as before. `Pick` already exists; #49 is not globally
complete. No production changes in this branch.

Compare original facade vs descriptors vs near relief and far material cues.
Use shared materials/windows, no per-window nodes/lights. Honor D-002's
pixel-scale detail fade and the camera's zoom; retain roof silhouette, window
rhythm and street-facing ground floors, with consistent tile seams. Tile
geometry build/collision and visual LOD independent; avoid storing full city
in resident memory and measure peak during tile transitions. Use existing cell
batches, test conservative occlusion only via #67. Record cold/warm map load,
CPU/GPU p95/p99, rendered triangles/draws/shadows, peak memory and visible
artifacts for a fixed route and time/weather. Current bench thresholds are
regression alarms for Moheda/Sälka, not city hardware caps. No city sample has
yet been generated or timed. See microregional_urban_research.md for concrete
sources, data_pipeline_followup.md for proposed profile compilation.
