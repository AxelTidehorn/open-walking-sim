# Building detail, roof character and property boundaries — research round 11

Status: 2026-12-21, research only. Continues #120 in the isolated catalogue experiment.
No new generation rules, accepted building grammar, runtime assets or real-world
construction advice. Do not tune the pending #71 baseline (or change #49 dependencies).
All source references, precise scopes, candidate traits, dataset semantics, limitations
and values are in the JSON files; source reuse is reference-only.

## 1. Microregional house morphology beats a national house preset

The Lower Silesian landscape audit is an especially promising collection: inventory
cards identify priority landscapes and building archetypes, with descriptions of
footprints, facades, roof forms, materials and surroundings. These are identified
traditional typologies, not an exhaustive building census.

| Landscape card | Scoped archetype | Long/short plan ratio | Roof pitch |
|---|---|---:|---:|
| 02-332.52-06 (Kłodzko) | BMG_1_dd_WKD; elongated single-storey house | 2–2.5 | approximately 45° |
| 02-332.36-28 (Jelenia Góra) | two-storey extended-roof dwelling/farm | 2–3 | approximately 45° |
| 02-318.33-22 (Milicz/Barycz) | BM_1_dd_CK; brick dwelling | 1.5–2 | approximately 45° |

Sources: `r11_pl_klodzko`, `r11_pl_jelenia`, `r11_pl_milicz` in the catalogue.
The first two share mountain-area details but not identical floor count or footprint;
the third includes masonry ornament and a low base. Roof materials, frame/stone
treatments, window arrangements, plinths and fence traits are qualitative
candidate traits, not unmeasured frequencies. No invented tolerance for “about 45°”.
Further extraction should target more identified audit cards and other voivodeships,
then compare them with present-day ordinary buildings outside priority landscapes.

## 2. Small details can be rendered with a shared grammar

- Teleorman Plain, Romania: the traditional dwelling description places roof slopes
  around 20–30° and eave projections around 0.6 m. The sub-Carpathian Dâmbovița
  design guide recommends eaves of 0.8–1.2 m and gable-end projections of
  0.15–0.4 m depending on material. These are separate axes and distinct evidence
  bases. Bucovina guidance also describes rain chains and restrained rainwater fittings.
- Åsnes/Finnskogen, Norway: a planning appendix recommends 22–27° roofs,
  eaves over 0.45 m and a visible foundation no higher than 0.6 m relative to
  original terrain. Gausdal cabin guidance has a 15–35° general range with
  exceptions and a nominal 1.2 m fence. Neither is a national building default.
- Upham, England: local village guidance includes plain bargeboards (maximum
  150 mm), cast-iron rainwater goods and roof pitches not exceeding 45°.
  Selborne's traditional scale references eaves 4–4.75 m high and roof spans
  6–6.5 m. Marton's wall copings and local stonework warrant separate boundary traits.
- French Provence's génoise eaves, Bavaria's small/flush eaves, Castril's plinths,
  Algarve chimneys and parapets, Swedish and Finnish roof replacement guidance,
  Hungarian village forms and numerous other scoped examples are in the catalogue.
  Modern replacement materials and conservation advice do not establish which
  detail actually exists on a mapped building.

Typed measurements live in `building_detail_samples`. Each retains the country,
region key, archetype, quantity, unit, relation, basis, source IDs, activation
and limitations. Distinguish approximate values, closed ranges and one-sided
reference limits. A guidance range is not a measured distribution.

## 3. Material data: a useful prior only after denominators and scopes are resolved

Denmark's BBR register differentiates primary and supplementary roof/exterior
material fields. Public Statistics Denmark tables can supply stock aggregates.
A 2026 roof-area series totals 628.8 million m². That is not a house count.
A March 2023 working paper separately reports material counts for a national
detached-house comparison stock (1,125,207 houses; tables 3.5 and 3.6).
The table's exact extraction date is not confirmed, although its total matches
the paper's 2021 national count.

| Reported primary roof covering | Detached houses |
|---|---:|
| Fibre cement (category also includes asbestos-containing material) | 484,936 |
| Clay tile | 278,646 |
| Concrete tile | 217,381 |
| Thatch | 19,485 |

The same stock has 1,016,053 houses in the registered masonry-unit exterior
material category. This does not resolve exposed brick versus render or façade
colour. Fibre-cement classification does not establish asbestos presence, profile
or weathering appearance. Denmark also reports 52,509 thatched buildings across
all building types in 2026: 17,338 in Region Syddanmark and 2,810 in Region
Nordjylland; the other regions combined (32,361) is derived from the total.
This is the distribution of thatched stock, not thatch prevalence by region.

Portugal's INE/LNEC 2013 report uses 2011 census categories for classical buildings.
The counts sum to 3,544,389: 3,299,939 pitched roofs with clay/concrete tiles,
65,129 pitched roofs with other coverings, 105,563 flat terrace roofs, and
73,758 mixed pitched/terrace roofs. Exact counts and changes also permit a
separate historical 2001 sample. The official download was unavailable in the
research session; an accessible reproduction of the primary report was checked
by matching category counts, narrative percentages and absolute changes. A
secondary university chart swaps two category labels; it is not used as authority
for this roof table.

| 2011 region | Pitched clay/concrete tile | Flat terrace | Mixed |
|---|---:|---:|---:|
| National (rounded) | 93.1% | 3.0% | 2.1% |
| Algarve | 70.2% | 14.4% | 13.4% |
| Madeira | 79.9% | 9.4% | 9.1% |
| Grande Lisboa | 90.4% | not extracted | not extracted |
| Grande Porto | 89.1% | not extracted | not extracted |

These figures do not describe the 2026 stock or modern regional boundaries.
The census groups clay and concrete together and may impute missing data.
The region-specific excerpts are deliberately partial, with residual shares
not invented as named categories. Structure, covering and visible exterior
finish are separate marginal tables; no joint distribution was extracted.
See `r11_pt_ine_book_mirror`, `r11_pt_ine_book_info`, `r11_pt_census_method`,
`r11_pt_census_manual`, `r11_dk_report`, `r11_dk_tables`, and `r11_dk_dst_2026`.

## 4. Geometry and mapping selection are different from physical character

- Swiss swisstopo's swissBUILDINGS3D 3.0 beta represents roof surfaces independently.
  Its described precision is on the order of 30–50 cm; some small dormers and
  annexes are omitted. The 0.20 m downward roof extrusion is synthetic geometry
  for building solids, **not** a measured roof thickness. The 2026 EGID coverage
  note names 22 cantons and Liechtenstein, not the entire country. Preserve the
  edition and coverage limits. Germany's ALKIS LoD2 roof-form codes are another
  useful lead; unknown roof form does not mean flat.
- The Dutch BGT boundary-object collection includes a 10 m minimum fence length
  **and** 1 m minimum height, with openings below 1 m omitted under its
  collection rules; passages can be integrated. This is a mapping threshold,
  not a design recommendation. Do not reconstruct a continuous barrier across
  an actual entrance simply because the data has no gap.
- French BD TOPO object definitions and cutoffs also constrain capture.
  Absence from a map is not absence in the physical world. Latvia lists
  CC BY 4.0 building datasets, and Estonia offers building geometry/metadata;
  a material attribute was not independently confirmed for these leads.
  No actual address-level or person-level data is imported.

The numeric rows explicitly distinguish `mapping_selection` and
`dataset_modeling` from the heritage/design rows. Six additional field-code
mappings retain code meaning without silently equating “other”, “unknown”
and “none”. No dataset or image is copied; evaluate source-specific rights
before redistribution.

## 5. Proposed later code experiment (not a committed world-generation design)

Separate observable components from evidence selection and the game's own art direction:

- Building volume and roof topology: footprint axes, storeys, ridge orientation,
  roof pitch, eave projection and gable-verge projection. The same geometry
  builder should support many scoped variants, not country-specific meshes.
- Eave/fascia layer: optional soffit, exposed rafter ends, simple cornice courses,
  gable bargeboard and flashing expressed as reusable profile strips.
- Rainwater layer: segmented gutters, corners and end caps, downpipes along
  suitable façade segments, connected to a plausible roof drainage edge and
  ending at a wall base/outlet. Don't invent a network of underground drains.
  When the evidence is absent, allow omission rather than mandatory decoration.
- Façade finish independent of structural material; material texture
  and trim as palette-controlled choices. Plinth is a terrain-aware seam/volume
  with different height and material where appropriate.
- Boundary layer: explicit walls, hedge, rail, fence, post, coping and gate types.
  Avoid assuming a parcel boundary is a physical wall. Gates/openings must
  remain separate from barrier segments, with continuity and pathway tests.

Performance is particularly important for larger cities: use shared meshes and
materials, batch/instance repeated parts, avoid individual meshes for every roof
tile, approximate dense patterns using palette-compatible material shading,
and use near-view geometry only where silhouette or photo relevance justifies
it. Preserve deterministic identity across streaming/LOD. Benchmark draw calls,
visible triangles, material switches, memory and frame times at walking/photo
distances and compare images against the game's art style. No numeric
performance budget is established here; establish it from the baseline and
target hardware before accepting rules. Start with rural villages and a dense
street fixture rather than one arbitrary national city preset.

## 6. Next research

Prioritize more Polish landscape-audit cards; Romanian OAR regional guides and
Hungarian settlement image/architecture handbooks offer additional promising
microregional material. Then contrast ordinary modern housing, rural fringe
and denser city districts. Research coverage remains uneven across the 51
inventory jurisdictions; records established for one historic district cannot
substitute for a complete national or contemporary building profile.
