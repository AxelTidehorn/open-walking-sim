# Regional data and place character — first research experiment

Status: **Experiment, not accepted architecture** (2026-12-20).
Tracks [#120](https://github.com/AxelTidehorn/open-walking-sim/issues/120);
background: [road-sign research](https://github.com/AxelTidehorn/open-walking-sim/issues/120#issuecomment-7893124088)
and [place-character research](https://github.com/AxelTidehorn/open-walking-sim/issues/120#issuecomment-7893294134).

## What this proves

We can collect visual place knowledge in text and retrieve it locally without
calling an AI, loading images or launching Godot. This first catalogue contains:

- `road_sign_inventory.json`: source leads for 51 European country/territory
  candidates, including the candidate road-sign package's reported metadata.
  The reported 13,826 records and 13,541 vector entries include aliases; no
  vectors have been imported, and the counts are not independently validated.
- `catalog.json`: 87 source references and 60 small, independently written
  factual or candidate records covering 32 countries. Of the 60, 14 are
  scoped normative references, five are professional landscape-character
  observations and 41 are community hypotheses (not verified prevalence).
  Many more entries in the source registry are leads, not extracted data.
- `lookup.py` and `test_lookup.py`: a standard-library Python lookup and
  integrity checks. Both work offline.

No runtime integration, new place generation, external dataset download,
asset artwork, permanent format or conversion to production profiles is included.
In particular, this must not tune the next D-008 one-shot place (#71) before its
baseline. Bräcke has already been examined; see PRODUCT_DIRECTION.md.

## Try it

From the repository root, with Python 3:

```sh
python3 experiments/09-regional-data/lookup.py validate
python3 experiments/09-regional-data/test_lookup.py
python3 experiments/09-regional-data/lookup.py lookup --country SE --feature road_marking
python3 experiments/09-regional-data/lookup.py lookup --country GB --region great_britain --feature direction_sign
python3 experiments/09-regional-data/lookup.py lookup --country SE --region smaland --feature landscape
python3 experiments/09-regional-data/lookup.py lookup --country PL --feature utility_pole --evidence community_hypothesis
```

The output includes the actual research records, limitations and linked source
metadata. With no region filter, ALL recorded regions for the country are
listed; that does not make them nationally applicable. Region keys are manually
named research scopes, not boundaries or a geocoder. With an explicit region,
results are restricted to that region label and country-wide leads. Country
codes are search keys, not territorial claims. Unknown codes return no records;
there is no hidden Swedish default or cross-border inheritance.

## A concrete difference we can already represent

| Marking | Dash (m) | Gap (m) | Supported widths (m) | Context |
|---|---:|---:|---|---|
| SE M1 centre line | 3 | 3 | 0.10, 0.15, 0.20 | Built-up area; gap ratio guidance |
| SE M1 centre line | 3 | 9 | 0.10, 0.15, 0.20 | Outside built-up area; gap ratio guidance |
| SE M2 broken edge line | 1 | 2 | 0.10, 0.15, 0.20, 0.30 | Applicable edge markings only |
| GB 1008 | 2 | 4 | 0.10, 0.15 | Single carriageway, generally <=40 mph |
| GB 1008.1 | 3 | 6 | 0.10, 0.15 | Single carriageway, generally >40 mph |

Sources: [TSFS 2010:171, chapter 2](https://www.transportstyrelsen.se/TSFS/TSFS%202010_171.pdf),
[Transportstyrelsen M2](https://www.transportstyrelsen.se/sv/vagtrafik/trafikregler-och-vagmarken/vagmarken/vagmarkeringar/kantlinje/),
[DfT Traffic Signs Manual chapter 5, §2.2, figure 2-1 and table 2-1](https://assets.publishing.service.gov.uk/media/5c4ace6ded915d38a0611abc/traffic-signs-manual-chapter-05.pdf).
The Great Britain example is intentionally **not** a Northern Ireland profile.
The British recommendation has additional conditions (including observed speed
and carriageway width); the Swedish context is legally defined, not inferred
from neighbouring building density. This table is about visual parameters for
a game, not a road-design specification. Explicit map evidence still determines
whether there is a marking. No arbitrary choice among widths is made.

The other examples are semantic road-direction sign colour roles, and qualitative
observations such as local limestone masonry/field walls in the Cotswolds or
historic building patterns in the Sillon de Bretagne. These are not universal
British or French defaults.

## How to add research

1. Add the source with its URL, type, scope, checked date and edition/locator.
   The inventory is separate: source leads may require a current technical annex
   or actual dataset sample; a package's code licence does not clear its artwork.
2. Record an independent concise observation with a stable ID, country,
   optional regional scope, context, feature, evidence level, parameters, source
   references and limitations. Use SI units for dimensions. For a normative
   reference preserve the distinction between prescription and recommendation,
   exceptions and current edition. Don't copy article passages or imagery.
3. Use `normative_reference` only for documented authority geometry/colour
   parameters; use `documented_character` for professional landscape assessments
   and `community_hypothesis` for community observations. The latter two have
   categorical traits, **not numeric occurrence rates**.
4. Every record remains `activation: research_only` until a later, separately
   reviewed build-time pilot. For research leads, `reuse: reference_only` means
   no redistribution clearance is asserted. Check terms, attribution, licence,
   exact edition and coverage before any extraction/distribution. Treat mapped
   absence and missing attributes separately.
5. Run both commands above. Passing validation means structurally consistent
   evidence, not that every observation is empirically validated.

## Next small extraction, without a new engine architecture

After the next untouched exam and the relevant baseline/stable-choice work:

- Pick two physical features already generated. Road-marking dash/gap is a useful
  comparison, but first inspect the actual road renderer and select an existing
  road with mapped lane/marking context. Compare Sweden against a GB reference
  scene; use exact numeric geometry and keep placement logic unchanged.
- In parallel with the baseline, obtain a small licence-reviewed
  [Copernicus woody-feature](https://land.copernicus.eu/en/products/high-resolution-layer-small-landscape-features)
  or [crop-type](https://land.copernicus.eu/en/products/high-resolution-layer-croplands)
  sample around a **development** place (Moheda or Vrigstad). Record year, extent,
  resolution and coordinate system, and compare to existing NMD/OSM. Extract one
  meaningful input (hedge lines or crop mix), not all of Europe. LUCAS observations
  can provide an independent reference, but not exact positions of every object.
- Inspect `game/tools/build_world.py` for build-time packaging, existing
  `game/world/local_choice.gd` for per-feature stable choice, and
  `game/world/generator.gd`, `game/world/street_props.gd` and
  `game/world/crops.gd` for actual consumers. The experimental lookup is only a
  source/evidence tool, not a resolver for those systems.
- Derive the smallest validated region/profile input from the concrete consumer
  only after its experiment. Known local facts and author intent take precedence;
  the palette, geometry budget and art direction remain in the game. Compare
  identical camera/weather screenshots and unrelated feature manifests.

No new accepted design decision, runtime scope, roadmap priority or generator
behavior changes here. This source catalogue can grow without touching
`game/`.
