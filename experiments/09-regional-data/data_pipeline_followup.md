# From research to a small, safe place profile

Status: 2026-12-21 offline experiment, not a production format or rights approval.
Tracks #120; gate actual runtime changes after #71 and #49, not before the D-008 one-shot baseline. PC is the main platform (D-010); Mobile renderer is the rendering baseline, not an iPad device requirement.

## Design: select, normalize, compile, generate

Research is an authoring input, never a game dependency. Separate four layers:

1. **Research library**: citations, geography, date, limitations, standards and anecdotes, plus quantitative samples. Preserve the full text in this repository; no forums, PDFs, remote URLs, images or large GIS layers at runtime. Normative references tell us how a feature looks *if present*, not where it occurs. Community clues remain hypotheses until independently verified. Statistical stocks never directly become spawn percentages.
2. **Author-side adapters**: pull reviewed, versioned data releases for a bounded place/area; store raw GIS separately and never ship it with the game. Normalize units, coordinate system and height datum; preserve source IDs, licensing/attribution, per-field basis, explicit absence versus missing, and source-area/epoch. GeoPackage or Parquet is fine here when the source provides it. Do not invent a database or require GDAL at runtime.
3. **Compiled place pack**: only approved, typed values and recipe IDs needed by the place, with explicit country/region applicability, selected release and schema version, attribution manifest, generator revision and per-pack hash. Use simple JSON initially, compact field tables for repeated attributes if proved worthwhile; compression for transport, decoded bounded JSON for world build. Stable known IDs, not user-provided filenames or executable fragments. Pin pack bytes with the map/seed for saved photos and sessions; never silently upgrade old worlds. Build-time output is the place's existing map data plus a small scoped augmentation, not an entire European dataset. Never need internet or AI while playing.
4. **Generator**: existing procedural mesh/material/recipe implementations interpret a closed vocabulary of approved descriptors. Art direction owns shape abstraction, palette, render distance, lighting, seasonal state and texture style. An author may choose a recipe and edit allowed parameters through typed controls, not inject GDScript or a PCK. No real texture/model download, no arbitrary custom shader execution. Use existing stable Pick channels where available; add independent purpose keys rather than one RNG stream so adding a bollard rule cannot shift buildings/trees.

Priority for building values: author-confirmed fact or explicit map value; reviewed matched direct source where missing; geographically scoped documented typology for missing values only; written neutral game fallback. Keep each basis separate, flag conflicts rather than overwriting silently. Inferred/ML external attributes are excluded by default. Country boundary resolution should come from map coordinate/author validation; no automatic inheritance across national borders. Unresolved district or era must not become an invented known value. A road-marking rule must not cause a line to appear on every road. Distinguish present, absent and unknown; context such as legally defined built-up area is not inferred solely from houses. Preserve older Swedish maps' explicit legacy behavior rather than exporting Swedish defaults to every country.

## Executable preview and measured sizes

Run `python3 experiments/09-regional-data/profile_pack.py measure` and
`cd experiments/09-regional-data && python3 -m unittest discover`.
The allowlisted SE M1 and NO 1000 preview compiles existing normative references into millimetres, preserving IDs and source pointers. No runtime entry point; all data remains research-only. The reader checks bytes, expected independently trusted digest, strict keys, scope, enum, bounded integers, duplicate keys, depth, version and row identities. Selector requires presence plus exact context, leaves multiple permitted widths unresolved, and returns conflicting explicit map widths as a conflict. It never writes a road or selects installed markings. This is a bounded test, not a generalized security sandbox or a complete profile validation framework.

Measured 2026-12-21, bytes, Python stdlib, gzip separately per corpus file:

| Input | Readable source bytes | Compact JSON | gzip |
|---|---:|---:|---:|
| Four complete research JSON files | 1,497,668 | 1,133,132 | 194,231 |
| Swedish research records + their source references only | — | 114,232 | 23,321 |
| Norwegian research records + their source references only | — | 37,873 | 8,379 |
| Swedish M1 preview (4 scoped rules) | — | 1,089 | 292 |
| Norwegian 1000 preview (2 scoped rules) | — | 562 | 246 |
| Synthetic 10,000 building attribute rows, named keys | — | 1,164,718 | 74,552 |
| Same synthetic rows, one shared field header | — | 374,817 | 74,683 |

The building measurement is deterministic synthetic data (ID, height, floor count, facade material, roof shape, basis), **not actual city coverage**, no geometry, per-field provenance, textures or Godot allocations. Compact rows save raw size (~68%) but actually compress slightly worse; keep readable keys until profiling proves otherwise. On-disk compression is not an in-memory budget. The data catalogue is already tiny: schema/meaning/review and geometry budget matter much more than compression. No custom binary format/SQLite needed now.

## Security and reproducibility beyond the preview

- Keep fetch and import offline from play. Versioned allowlisted source endpoints/adapters, TLS, timeout, response size and record/vertex/ring limits, no arbitrary redirects, no player-supplied URL fetcher. Archive extraction must reject absolute/traversal paths, symlinks, huge decompressed size/count/ratio; prefer no archive. XML/CityGML disable DTD, external entities and networking. Validate finite coordinates, ranges, projection, topology, polygon holes, bounds, height and units.
- Use only a fixed parser and schema; reject unknown keys, duplicate IDs, NaN and infinities, extreme sizes/nesting. Avoid eval/pickle/resource loading from arbitrary paths. In production bound decompression before parsing and bound nesting before allocation as necessary; preview reads only raw bytes. Escape any displayed labels and cap string lengths. Never trust a community pack as code, load arbitrary Godot scenes or run import tools on the game thread.
- Source/field provenance and reuse review at compile time. Public access or a metadata listing is not a reuse licence. Keep licence release/attribution, derived-data obligations and any share-alike requirements attached. Separate files alone do not guarantee ODbL compliance. No third-party street-view imagery, personal records or copyrighted sign artwork imported. Consider source-specific terms before accepting even derived labels. Mark unapproved source candidates as quarantined; no automatic activation.
- Hash pin from a trusted local manifest/reviewed commit, not a digest provided alongside an untrusted file. Hash gives integrity, not authenticity or rights. Validate full pack before usage, write atomically, keep previous usable pack, explicit migration/version pin, no partial apply. Cache by hash+generator version; offline error or unknown schema must fail closed with understandable diagnostics. No network calls from generation, no per-render-frame lookup.
- Inspect provenance and fallback stats: input attributes supplied/matched/rejected/unknown, selected recipes, warnings and exact releases. Test malformed payloads, duplicate fields, explicit none, wrong region/era, map overrides, stable choice under unrelated additions, and licence manifest checks. Preview currently tests a small subset; no external GIS or production importer has been exercised.

## Development gates

1. **P2/#120:** after #71 and #49 baseline, extend this preview to an approved SE/NO road-marking fixture and a small original sign family. Verify applicability and rights, exact generated road appearance, fallback when unknown, same seed repeatability, no regressions in existing Swedish worlds. Only then link the pack from build_world.py and a narrow generator parameter. Baseline still untouched today.
2. **P2 subsequent:** add reviewed regional landscape/settlement/roadside recipes in small vertical slices, not 728 rules at once. Use actual map geometry for roads, fields, waterways and settlements; country/region controls material, shape cues and plausible missing details. One before/after route per slice, including a small settlement and rural road. Do not activate community hypotheses as defaults.
3. **Urban fixture:** extend building metadata descriptor for one Swedish and one contrasting city district, tied to #70. Compare per-building facts versus block typology; check match rates, appearance/stability and PC profiling (#67, #48/#60). See urban_followup.md and microregional_urban_research.md. No global bulk import before proving this.
4. **P4/#119/#121–123:** only once shared descriptors and recipe validation work, expose bounded player authoring controls and allowlisted procedural assets (e.g. bus recipe). No requirement on players to model or use AI.

No production data was enabled, no rights clearance completed, no real geographic geometry downloaded and no Godot generation or PC benchmark performed in this research experiment.
