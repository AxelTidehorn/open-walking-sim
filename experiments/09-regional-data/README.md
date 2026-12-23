# Regional data and place character — research experiment

Status: **Experiment, not accepted architecture** (2026-12-21).
Tracks [#120](https://github.com/AxelTidehorn/open-walking-sim/issues/120);
background: [road-sign research](https://github.com/AxelTidehorn/open-walking-sim/issues/120#issuecomment-7893124088)
and [place-character research](https://github.com/AxelTidehorn/open-walking-sim/issues/120#issuecomment-7893294134).

## What this proves

We can collect visual place knowledge in text and retrieve it locally without
calling an AI, loading images or launching Godot. The expanded catalogue contains:

- `road_sign_inventory.json`: source leads for 51 European country/territory
  candidates, including the candidate road-sign package's reported metadata.
  The reported 13,826 records and 13,541 vector entries include aliases; no
  vectors have been imported, and the counts are not independently validated.
- `catalog.json`: 857 source references and 817 small, independently written
  factual or candidate records across all 51 inventory jurisdiction keys. Of the
  817, 120 are scoped reference geometry or standards, 610 are documented landscape or heritage
  observations and 87 are community hypotheses (not verified prevalence).
  Many more entries in the source registry are leads, not extracted data.
- `landscape_index.json`: 159 Natural England National Character Area IDs
  and 45 NIBIO Norwegian landscape-region IDs (204 names and identifiers,
  **not** geometries or complete landscape profiles). Additional collection
  leads: German BfN (858 landscapes), Spanish national atlas (1,263 units
  in the 2014 inventory) and Scottish NatureScot (390 character types, not
  390 spatial polygons). These three collections are not imported.
- `data_samples.json`: 33 scoped reported street-tree distributions (Stockholm,
  Berlin's seven Charlottenburg-Wilmersdorf subdistricts, Vienna overall and 23
  municipal districts, plus Vienna citywide age groups), 20 crop classification
  validation scores for two years, 21 scoped road-length samples, 59 building-stock statistical slices, 49 building-detail dimensional references, 48 source-code mapping examples (country-specific or explicitly Europe-wide), 110 service-access distance distributions, 22 built-land area samples, 22 activity-area rows and one national area-type distribution, 13 allotment-stock statistical rows, three nautical-tourism capacity samples, 21 national fishing fleet profile samples, four inland waterway length samples, eight inland vessel stock slices, and 158 dataset
  metadata leads. No raw
  GIS layers or production spawn weights have been imported.
- `rural_farm_followup.md` and `rural_rail_followup.md`: 21 farm/field-edge observations and 13 railway-environment observations, with distinct dataset and rights leads. The exact region strings are research labels, not geographic polygon IDs.
- `nordic_places_followup.md`: local differences between Nordic areas, works communities, station towns and small towns with their history; 49 records, and counted facade colours and roofs for seven Bohuslän settlements. What the game can use of it is in `game/data/regions.json`, checked against this catalogue by `test_regions.py`.
- `european_architecture_followup.md`: what the catalogue holds on regional architecture per country, the gaps, and 40 records for Spanish Galicia, Mazowsze (counted from 87 survey catalogues), Germany, Austria, Switzerland, northern Italy, Croatia and Bulgaria. Not used by the game.
- `rural_services_followup.md`: service shapes, counts, access statistics and the distinction between premises and service functions.
- `industrial_fringe_followup.md`, `settlement_edge_followup.md` and `road_edge_followup.md`: 68 scoped references for industrial/parking, housing plots and roadside transitions; spatial metadata, code semantics and measured regional aggregates. Planning proposals and observed character are distinct; exact geometry still needs a licensed fixture.
- `everyday_facilities_followup.md`: 45 scoped references on play areas, sport, allotments, burial grounds, recycling and generic visible utility enclosures; 14 code mappings, 19 dataset leads and Berlin 2025 allotment aggregates. Distinguishes site, component and individual objects; excludes actual utility locations and real inscriptions.
- `outdoor_waterfront_followup.md`: 39 scoped references on small harbours, bathing sites, campgrounds, trails, shelters and road rest areas; eight code mappings, 20 dataset leads and Croatian yacht-tourism capacity samples. Separates site geometry, components, coverage, season and physical route identity.
- `canal_coastal_followup.md`: 42 additional scoped observations/hypotheses on canals, locks, ferries and fishing settlements; 69 source references, 22 metadata leads, three field mappings, 21 national fishing fleet chart samples, and 12 Polish inland waterway/vessel stock rows. Keeps chart denominators unresolved, and local building heritage distinct from modern occurrence.
- `building_detail_followup.md`: 58 new scoped references and observations on roof forms, eaves, rainwater fittings, plinths, walls and plot boundaries; 25 typed dimensional references, 12 stock slices, 13 metadata leads and six field mappings. Keeps measurements, design guidance, capture thresholds and synthetic dataset geometry distinct.
- `microregional_urban_research.md`: 28 further records, 33 source references, 24 dimensional samples, 14 dataset leads and a Paris age distribution; city building data, regional architecture and provenance.
- `data_pipeline_followup.md`, `profile_pack.py`, `test_profile_pack.py`: measured compact SE/NO offline preview, validation and implementation gates; no runtime activation.
- `urban_followup.md`: dense-city experiment based on current PC target and existing renderer/streaming, following issue dependencies.
- `urban_fixture_followup.md`: real Malmö CC0 CityGML test archive, 512 derived research-only envelope descriptors (105,821 bytes JSON / 16,903 gzip), source manifest and actual field coverage; five-building Dutch local audit, external reuse licence unresolved.
- `malmo_preview.py`, `malmo_envelopes_preview.json`, `urban_preview.py`, `3cim_codes.json`, `appearance_preview.py` and tests: bounded input, stable output, 28 actual Swedish appearance code values mapped to proposed hints. No game changes or direct map matches.
- `lookup.py` and `test_lookup.py`: a standard-library Python lookup and
  integrity checks. Both work offline.

No runtime integration, new place generation, bulk external dataset shipping,
asset artwork, permanent format or conversion to production profiles is included. The pinned small Malmö archive was downloaded and processed locally; only its derived research envelope descriptors are included. The Dutch example was locally analyzed, not redistributed.
In particular, this must not tune the next D-008 one-shot place (#71) before its
baseline. Bräcke has already been examined; see PRODUCT_DIRECTION.md.

## Try it

From the repository root, with Python 3:

```sh
python3 experiments/09-regional-data/lookup.py validate
(cd experiments/09-regional-data && python3 -m unittest discover)
python3 experiments/09-regional-data/profile_pack.py measure
python3 experiments/09-regional-data/appearance_preview.py
python3 experiments/09-regional-data/lookup.py lookup --country SE --feature road_marking
python3 experiments/09-regional-data/lookup.py lookup --country GB --region great_britain --feature direction_sign
python3 experiments/09-regional-data/lookup.py lookup --country SE --region smaland --feature landscape
python3 experiments/09-regional-data/lookup.py lookup --country PL --feature utility_pole --evidence community_hypothesis
python3 experiments/09-regional-data/lookup.py lookup --country FI --feature delineator --evidence normative_reference
python3 experiments/09-regional-data/lookup.py lookup --country SE --region siljan
python3 experiments/09-regional-data/lookup.py landscapes --country NO
python3 experiments/09-regional-data/lookup.py lookup --country FI --region helsinki --feature building
python3 experiments/09-regional-data/lookup.py samples --country DE
python3 experiments/09-regional-data/lookup.py lookup --country SE --region moheda
python3 experiments/09-regional-data/lookup.py lookup --country SE --feature roadside_object
python3 experiments/09-regional-data/lookup.py lookup --country NO --feature road_geometry
python3 experiments/09-regional-data/lookup.py samples --country LV
python3 experiments/09-regional-data/lookup.py samples --country DK
python3 experiments/09-regional-data/lookup.py samples --country IE
python3 experiments/09-regional-data/lookup.py lookup --country SE --region bromolla --feature building
python3 experiments/09-regional-data/lookup.py lookup --country FI --feature roadside_object
python3 experiments/09-regional-data/lookup.py lookup --country SE --region moheda --feature sports_facility
python3 experiments/09-regional-data/lookup.py lookup --country SE --region vrigstad --feature playground
python3 experiments/09-regional-data/lookup.py samples --country DE
python3 experiments/09-regional-data/lookup.py lookup --country SE --region vrigstad --feature bathing_place
python3 experiments/09-regional-data/lookup.py samples --country HR
python3 experiments/09-regional-data/lookup.py lookup --country NL --feature waterway_structure
python3 experiments/09-regional-data/lookup.py lookup --country RO --region danube_delta
python3 experiments/09-regional-data/lookup.py samples --country PL
python3 experiments/09-regional-data/lookup.py lookup --country PL --region klodzko --feature building_detail
python3 experiments/09-regional-data/lookup.py samples --country RO
python3 experiments/09-regional-data/lookup.py samples --country PT
python3 experiments/09-regional-data/lookup.py samples --country CH
python3 experiments/09-regional-data/lookup.py samples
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

## Second extraction: new feature families and source quality

- Finnish K1/K2/K4/K6 variants; Norwegian N302 2025 longitudinal markings;
  Austrian §5, Croatian H03 subtypes, Polish P-1a/b, French T modulation,
  British lane lines and Irish RRM examples. The catalogue distinguishes
  minimum widths, alternatives, continuous lines and widths not extracted.
  French modulation references are not complete draw specifications.
- Finland I12 left/right roadside posts and selected warning sign geometry.
  Vehicle plate colours, reflector shapes, guardrail and utility pole traits
  from player guides are kept separate as candidate observations.
- Regional character beyond the road: Öland row villages, Siljan courtyard
  farms, Norman hedgerows, Dutch polders and South Limburg farm forms,
  Crete Senesi, Galician granaries, Alentejo montado, Murgia dei Trulli,
  plus named examples in Malta, Cyprus, Bosnia, Montenegro, North Macedonia,
  Moldova, Andorra, Luxembourg, Liechtenstein and San Marino.
- A Danish historical annex (2510/2021) is retained as a **source lead only**.
  The base 426/2023 order has later amendments, including 1154/2026; the
  current dimensional annex still needs extraction. Do not silently use the
  old values as today's specification.

The index has only factual area identifiers. Neither it nor the local lookup
selects the correct geographic area from coordinates (a later GIS experiment
must establish that link). Existing and new sources still require verification
of reuse terms before any bulk import or redistribution.

## Third extraction: urban layers, common objects and measured vegetation

The new records add the remaining nine inventory jurisdiction keys (AM, AZ, BY,
GE, KZ, MC, RU, VA, XK), primarily through strictly scoped historic places.
This is jurisdiction **coverage of at least one observation**, not complete
country profiles. Several cases are geographic edge cases of the Europe
inventory. A church, tower house, or named historic street does not describe
ordinary modern houses in that country.

Cities are deliberately divided by era and locality. Helsinki's municipal
history, for example, describes 1920–40 continuous street walls and courtyards,
1950s housing shaped by terrain and yards, and 1960–70 industrialized concrete
construction. The Helsinki labels do not imply that another Finnish city
shares the same architecture. Other new examples cover Stockholm, Oslo, York,
Paris, Lyon, Amsterdam, Berlin, Vienna, Barcelona, Lisbon, Brussels, Warsaw,
Prague, Tallinn and Vilnius as named local observations only.

Municipal public-space guides give real parameter inputs, including approximate
Helsinki rack interval (1 m), Berlin rack spacing (1.2–1.5 m), Göteborg's 2014
bin opening guidance (about 0.8 m) and the historical Barcelona accessibility
guide's seat and bin opening ranges (0.40–0.45 m and 0.70–0.90 m respectively).
Recommendations are not installed measurements. Historical publications are
not asserted to be current rules. Colours are reference material descriptions,
not direct shader values. Don't reproduce proprietary products, logos or CAD.

Measured vegetation is separate from documented and community observations:

| Example | Reported or derived share | Population |
|---|---:|---|
| Stockholm lime | 31% reported | Street trees, 2024 report |
| Berlin Charlottenburg lime | 5,233 / 10,729 (48.8%) | Street tree register, Dec 2024 |
| Berlin Halensee lime | 577 / 891 (64.8%) | Same register, other subdistrict |
| Vienna maple | 25,506 / 99,382 (25.7%) | Municipal street trees, 2023 |

Totals and categories are preserved; top-group selection and residual are
explicit. The Vienna age distribution contains an unknown age bucket, and
its source estimates older ages via trunk girth. These are aggregate samples,
not planting prescriptions, global prevalence or placements. For a known
mapped tree, actual information is preferable to a sampled district share.
The Copernicus crop validation scores are class F1, not probabilities that
crops occur in a particular place. Use local map evidence and an explicitly
unknown class; never sample crop type from F1. The dataset leads include
EUBUCCO/schema, TABULA, CLMS layers, municipal tree inventories, municipal
furniture data and Swedish forest layers. No release or licence has been
approved for game distribution.

The next research pass should expand modern everyday housing and neighborhood
typologies, paving, boundaries, roof materials and roadside objects rather than
overrepresent preserved monuments. The existing community source leads remain
hypotheses; prioritize contradictory or discriminating comparisons and official
checks over duplicating more country tips.

## Fourth extraction: small settlements, roads and the edges between them

This pass adds 76 scoped records, 68 source references, 21 road-length
samples and 11 dataset leads. Municipal plans are particularly valuable:
Moheda's 2014 plan describes road origins, a railway barrier, central housing,
1960s–70s detached houses and different agricultural/woodland edges. Vrigstad's
local plan identifies its historic parish core, river and market space.
Bräcke, Jokkmokk and provincial Nordic examples are kept separate; none of
these sources is a complete map or a portrait of present-day conditions.
Other named cases cover Britain, continental Europe and the Baltics, including
street villages, village greens, farmyards, clustered hamlets, dispersed farms,
ridge settlements, ditches, hedges, walls and driveway/plot relationships.
The qualitative records express form and adjacency, never occurrence weights.

Road geometry is now a separate feature family. A total road width, paved width,
lane width and carriageway width are distinct; a passing place widens a local
segment, not the entire road. Examples:

| Scope | Extracted dimensions | Reference basis |
|---|---|---|
| SE forest road class 3 | min. 4 m carriageway; 5% crossfall; nominal passing interval 500 m, closer case 200 m | Undated forest road guide; verify current edition |
| NO Hø1 single-lane, low AADT | 4 m road; passing bay 6 m wide, 50 m long incl. transitions | N100, 2019; 2026 edition is a separate lead |
| FI gravel road | 5.75–6.25 m illustrated total width; ditch 0.4–0.6 m | 2014 example; 2025 maintenance crossfall 3–5% separately |
| Highland single-track access | 3.3 m carriageway; intervisible passing places max. 150 m | 2013 development guide, not all Scotland |
| CH subsidized main farm access | 3.0–3.6 m carriageway | BLW 2023 circular, table 4 |

Snow stakes differ in colour, reflector size, placement, seasonal context and
spacing. Swedish SBV 2026 records paired orange/red posts, white 0.2 m
reflectors and max. 60 m spacing; Norway's 2014 R610 has plastic/bamboo
alternatives and a 0.1 m reflector. These are maintenance references rather
than observations of installed stakes. French junction markers, German
delineator spacing, British hazard markers and Swedish PostNord mailbox
guidance are separately scoped. The latter is a service-provider reference,
not a law. No road or mesh was generated from these records.

Aggregate road statistics (distinct from the tree-count samples):

| Population | Gravel length / reported total | Share |
|---|---:|---:|
| Latvia state local roads, 2024 | 9,246 / 12,660 km | 73.0% |
| Latvia state regional roads, 2024 | 696 / 5,485 km | 12.7% |
| Latvia state main roads, 2024 | 0 / 1,660 km | 0% |
| Finland highways excluding Åland, 2025 | 27,387 / 77,828 km | 35.2% |

The Finnish published surface groups have a 147 km arithmetic discrepancy
against the reported 2025 total; the sample explicitly preserves that residual,
not a presumed surface class. Estonian daily-traffic bands describe **gravel
road length conditional on already being gravel**, not gravel probability given
traffic. Latvian quality-group lengths are not visible pothole frequencies.
Sweden's approximate 18,500 km gravel figure has no exact denominator in its
source; the sample leaves it null. British classification data retain original
rounded miles. The samples are for research only and are not spawn weights.

Actual linked road/settlement data is worth piloting before deriving defaults:
Swedish NVDB width/surface/manager/traffic/context, Norwegian NVDB equipment,
Finnish Digiroad pavement and lighting, French IGN BD TOPO road classification,
Dutch WKD segment width, OS Open Roads, SCB small-locality and locality polygons,
GHSL settlement classes and the Swedish building/forest road metadata. Different
width definitions and explicit unknowns must survive import. SCB locality
polygons are statistical, not legal built-up areas or sidewalk extents.

For a future rural pilot, compare already-supported generated features along
a mapped route from settlement centre through its edge to open land/forest.
First classify road function, actual surface, width, mapped features and
settlement context independently. Prefer explicit mapped attributes, then
verified local data; consider narrow, conditional fallback only for missing
information. Reuse shared procedural parts (e.g. post, reflector, pole, drain,
fence, driveway) within the existing art style. Test road continuity,
intersections, season, plot access and repeated-object cost; do not extend
scope to actual dense-city architecture until the existing baseline and
development gates are satisfied. Current standards, dataset coverage/licences
and geometry-to-game mappings still need further verification.

## Fifth extraction: everyday buildings, road surfaces and local transport

Ordinary postwar housing matters just as much as historical monuments.
The catalogue adds scoped architectural descriptions for 19 countries,
including Bromölla's 1940s–80s house families, local Jönköping catalogue
houses, Finland's reconstruction housing and low-rise suburban forms,
Norwegian window rhythm, Danish parcelhuse, Dutch postwar open blocks,
Hungarian square hipped-roof houses, and different rural/industrial settlements
in Ireland, Lithuania, Estonia, Romania and elsewhere. Treat these as
combinations of roof, massing, facade, plinth, window rhythm, ancillary
structures and plot layout rather than unique authored meshes.

New building-related evidence has different statistical populations:

| Source / context | Reported observation | What it is NOT |
|---|---|---|
| CSO Ireland, 2022, cities | 10.5% detached homes | Physical detached-building share |
| CSO Ireland, highly rural/remote | 80.1% detached homes | National house probability |
| Lithuania census, 2021, rural | 78.8% one-apartment houses | Footprint share |
| Denmark, 2025 | 205.2 million m² of roof-covered area reported as fibre cement including asbestos | House count or identified individual roof |
| Denmark, 2025 | 108.9 million m² agricultural operating-building floor area | Agricultural building count |

CSO has independent type and construction-period tables for six urban/rural
area types plus national totals. The Swedish SCB stock table is counts of
*dwellings*, not individual buildings. Denmark's 11 annual roof-area samples
and 17 building-use floor-area slices preserve original units, selected
categories and rounding residuals. The Lithuanian figures preserve the stated
category only; the remainder is not a classified type. None are spawn
weights, and independent marginal tables cannot be multiplied to obtain a
joint house-age/type distribution.

The Danish BBR schema provides material, age and use fields at building
level, including supplemental wall and roof material fields. The 3DBAG
schema documents roof classification, height percentiles, roof face
direction/angle, quality and floor estimates (up to five estimated floors).
BDNB fiscal material attributes belong to building groups rather than
individual footprints. The three compact field-mapping examples preserve
unmapped, missing, explicitly absent and “other” semantics; a 3DBAG slanted
roof is not necessarily a gable, and “no points” does not mean a flat roof.
Licence, actual data access, version, coverage and matching remain open.
No register extracts or geometry have been downloaded.

For smaller roads, distinguish bituminous surface dressing from unbound
gravel; use historical Swedish Y1B/Y1G/Y2/SPY terms as reference only,
Finnish pavement and patch families, Norwegian damage orientations, and
British/Irish dressing descriptions. These are condition/maintenance clues,
not national road textures. Map evidence, road class and actual repair/season
context must precede any procedural choice.

Scoped bus-stop guidance shows reusable components: shelter, sign pole,
hardstanding, boarding kerb and lay-by. Finland's archived 2002 guidance
provides shelter minima (2 m length, 1 m depth, 2.15 m height),
with 3 m and 1.5 m preferred interior length/depth. Norway, Denmark,
Gloucestershire, Edinburgh and Ireland supply separate context-specific
examples. National/aggregated stop data leads for Sweden, Norway,
Great Britain and France can help place actual stops; a stop area or scheduled
service does not demonstrate shelter presence. Overture Places is a source lead
for actual named services, not store branding, logos or a visual asset library.

Future investigation: local materials joined to building footprints in an
already-examined development settlement; sample one small area with licence
clearance; compare known, missing and contradictory attributes. Then check
which parameters the existing renderer actually supports. Keep details
as part of existing procedural mesh families, with no automatic new geometry
budget. Do not lift the baseline gate or encode subjective guesses as measured
rates.

## Eighth extraction: informal recreation and everyday places

The candidate sources now include national recreation-specific datasets
(Data ES, LIPAS, OS Open Greenspace and Topografi 10) and several municipal
individual-object datasets. Selected code mappings in IMGeo 2.2 are optional
plus-level classes, not guaranteed core topography. The 2025 Berlin allotment
stock table includes all 12 districts and independently published city total:
869 sites, 70,500 parcels, 2,879.9 gross hectares. The reported permanent-plan
subset is a separate measure; zero in a subset is not a missing value. Overall
area divided by plot count does not give measured parcel geometry.

Moheda's documented gravel pitch and Sävsjö's phased-out playground programme
are useful source-specific examples. See the follow-up for limitations,
competition geometry reference sizes, and potential original code-generated
mesh families. Nothing modifies the next one-shot baseline; no engine budget
is assumed until measured.

## How to add research

1. Add the source with its URL, type, scope, checked date and edition/locator.
   The inventory is separate: source leads may require a current technical annex
   or actual dataset sample; a package's code licence does not clear its artwork.
2. Record an independent concise observation with a stable ID, country,
   optional regional scope, context, feature, evidence level, parameters, source
   references and limitations. Use SI units for dimensions. For a normative
   reference preserve the distinction between prescription and recommendation,
   exceptions and current edition. Don't copy article passages or imagery.
3. Use `normative_reference` for documented authority geometry/colour
   parameters (or explicitly identified mailbox service-provider guidance);
   distinguish historical, maintenance, funding, regulatory and other bases.
   Use `documented_character` for professional landscape assessments
   or scoped cultural heritage descriptions, research reports and categorical authority guidance for buildings, road surfaces, shopfronts, service context railway visual features, industrial/parking sites, residential fringes, road edges, play areas, sport, allotments, cemeteries, generic public utility enclosures and waste stations, and `community_hypothesis` for
   community observations. The latter two have
   categorical traits, **not numeric occurrence rates**. For actual reported
   aggregates use `data_samples.json`: keep population, time, source, denominator
   (if known), original grouping, unknowns, and explicitly aggregated remainder.
4. Every record remains `activation: research_only` until a later, separately
   reviewed build-time pilot. For research leads, `reuse: reference_only` means
   no redistribution clearance is asserted. Check terms, attribution, licence,
   exact edition and coverage before any extraction/distribution. Treat mapped
   absence and missing attributes separately.
5. Run the validate and test commands above. Passing validation means structurally consistent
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
