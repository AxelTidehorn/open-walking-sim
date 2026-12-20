# Dense cities: deferred experiment notes

Status: follow-up proposal only, not a design decision or measured budget.
Keep the regional research track moving. The initial data work remains #120
(P2 after #71 and #49); compatible later work sits in #70 (façades), #67
(dense-street occlusion) and #11 (device budgets). No new engine subsystem,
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
are not a universal budget for a city or a device FPS promise. Reuse #11's
device baselines (mobile renderer, reduced internal viewport variants and
M4 iPad/weaker target as available) and #67's controlled dense-street setup.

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
   visibility/culling and memory separately. Avoid new streaming or full
   building interiors unless the bounded experiment demonstrates a need.
5. Introduce a performance budget from the measured bottleneck and target
   devices/quality tiers. Gate the proposed details on comparable screenshots,
   repeated frame timings and memory. No numerical city-wide target is set yet.

This is not a request to implement all of the above at once. Finish the data
catalogue and existing baseline/stable-choice work first, then compare the
smallest useful urban façade/visibility experiment under existing issues.
