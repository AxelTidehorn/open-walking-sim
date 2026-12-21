# Round 10 — canals, small fishing settlements, ferry landings and inland navigation

Research for #120, 2026-12-21. No generator changes, no GIS features or third-party artwork imported. This pass adds 42 scoped research records (39 documented and three community hypotheses), 69 source references, 22 dataset leads, three selected source-domain mappings, 21 national EUMOFA fleet chart samples, four Polish inland waterway length rows and eight inland vessel-stock rows. All remain reference-only. Current geometry, licences, documented feature coverage and exact schema version must be checked before activation.

## Start with the shared data model, not a national canal texture

The EU [high-value dataset implementing regulation, annex 6](https://eur-lex.europa.eu/eli/reg_impl/2023/138/oj/eng/pdf#page=32) identifies inland waterway features including banks at reference water levels, shore constructions, outline of locks and dams, port/transshipment locations, navigational aids and fairways. The inland-waterway provision depends on RIS scope; it is not every European country or every drainage ditch. It specifies machine-readable distribution and open licensing conditions for covered releases; that does not automatically clear every provider's external layer or chart image.

- Use a source-versioned location ID such as [RIS Index](https://ris.cesni.eu/docs/RIS_Index_Encoding_Guide/2019_12_24_RIS_Index_Encoding_Guide_v3p0%20rev.1.pdf#page=7) as a join key, not as the physical geometry itself.
- [viadonau's international directory](https://www.viadonau.org/en/economy/services-transport-planning/maps) points to multiple national chart services. The Austrian 2025 catalogue and 2019 berth atlas have different data vintages; chart-derived documents are not independent validation. Bulgarian and Romanian inland-ENC releases have individual sector dates.
- Wallonia bank LiDAR and bathymetry metadata are promising for measured cross sections. Neither was downloaded. Bathymetric depths must not be used as absolute terrain heights without reconciled horizontal/vertical reference systems.
- In the Netherlands, [Rijkswaterstaat FIS](https://www.rijkswaterstaat.nl/water/scheepvaart/scheepvaartverkeersbegeleiding/river-information-services/fairway-information-service) and IMGeo handle different roles. Fairway clearance/lock dimensions are not outlines of every surrounding object. Bridge clearance is relative to water conditions, not deck elevation.
- [Waterways Ireland canal polygons](https://data.gov.ie/en_GB/dataset/waterways-ireland-canal-polygons) have a CC BY 4.0 listing; availability of vector download remains unverified. Operator territory is not countrywide. The Canal & River Trust network map is England/Wales infrastructure, not all Britain, and is only a dataset-discovery lead.

## Code-built waterways: proposed authoring primitives (not source claims)

| Feature semantics | Original asset family | Geometry dependency / fail-safe |
| --- | --- | --- |
| River/canal reach | ribbon or polygon water surface with per-reach material | water extent, datum and connectivity; centerline alone cannot determine bank |
| Canal bank or tidal mudflat | separate sloped shore strips | source extent and reference level; no implied sandy/rocky material |
| Quay wall | extruded section along waterside line plus top cap | explicitly hard edge; if height/material unknown, generic reviewed fallback |
| Navigation lock | two approaches, chamber, gates, side-wall sections | verify functional navigation chamber and water levels; do not make chamber for every sluice |
| Weir or barrier | separate cross-water structure | no automatic navigable route or walkable deck |
| Fixed landing / floating pontoon | distinct static or water-relative plank/deck primitives | source class and elevation; absence of fixed landing record does not disprove floating facility |
| Remming / guide / mooring post | repeat modular beams/posts or isolated component | line vs point and one physical ID; not every line implies fixed spacing |
| Towpath | independent pedestrian edge alongside works | no path implied purely by water access |
| Ferry landing | approach ramp, landing, moving linkspan, vessel | link mode independent of physical surfaces; route not walkable except controlled boarding |
| Fishing boat | parameterised hull, deck, wheelhouse optional, deck gear attachments | explicit archetype and verified dimensions; do not infer hull type from length or primary gear alone |

IMGeo explicitly separates fixed non-floating landings from floating craft infrastructure and distinguishes weirs from moveable barriers. Optional water fitting classes (waiting/mooring structure, guide, debris interception, navigation mark, mooring post, water-height mark) are not guaranteed complete. BGT quay hierarchy can suppress secondary railings; absence is unknown. The source values and scoped examples are extracted into JSON rather than geometry or copyrighted illustrative artwork.

Proposed layer ordering: water surface extent -> bank/quay seam -> civil works footprint -> independent access route -> components -> optional scenery. Shared source IDs need deduplication against OSM/official maps. A lock must support distinct water elevations on either side, not a continuous sloped ribbon over the gates. Dynamic water level can be a visual parameter per reach (session-state candidate), not a globally changing datum. For game tests, make a small synthetic fixture first and verify seam correctness; leave real geometry import until rights and roles are established.

## Smaller settlements: keep the local grain

| Place / source family | Documented candidate traits | Scope restraint |
| --- | --- | --- |
| Giethoorn, Netherlands | individual listed farm with thatched hipped roof/shutters; church/pastory facing water and grass parcel | do not nationalise tourist village; Amsterdam's concentric canals/gabled ensembles are a separate urban case |
| Grand Canal / other Irish waterways | historical lockhouses, some classically proportioned two-storey forms and adaptive reuse | lockhouse is not automatically occupied or in operation |
| Lower Maunsell, England | historic lock ensemble with timber gates, brick bridge, grassy verge/path | individual inventory record, not today's complete canal |
| Tynningö, Sweden | project example of concrete ferry landing and adjustable bridge; distinct archipelago jetty | construction proposal/reference; not every ferry landing, no exact current model |
| Altja, Estonia | single-street historic fishing settlement; restored farms and rebuilt net sheds | reconstructed heritage is not ongoing fishing |
| Pape Ķoņi, Latvia | narrow strip between coastal lake and Baltic; fishing heritage | one settlement, not coastline-wide |
| Lithuanian Curonian Spit and Nida | dunes, forest, historic wooden houses and resort conversion; museum house blue timber/white frames and example boat in yard | exhibit is not live harbour; do not make museum colours nationwide |
| Kuźnica, Poland | peninsula, marine side versus sheltered bay, rail/dune strips, historical working harbour | historic album, no present geometry assumed |
| Danube Delta, Romania | short facade to access route, flood-aware raised siting, annex organisation, clay/timber/reed and long-side porches | [regional architects' guide](https://oar.archi/wp-content/uploads/2021/02/ghid_de_arhitectura_zona_deltei_dunarii_pdf_1510846597-1.pdf), historic reference and design guidance rather than census |
| Klima, Milos, Greece | two-level historic seaside building with boat storage sea-facing below living space | one archive description, not every Cycladic village |
| Costa Nova, Portugal | historic fishermen's structures, originally raised to avoid sand accumulation; coloured wooden panels and stripes in later use | specific coastal heritage and tourism history |

Source records with exact URLs are linked by the local lookup. These are building/parcel relations and geometry candidates, not photogrammetric replicas. A shared stylised material library and component vocabulary should combine with local evidence to choose roofs, porch placement, windows, shutters, storage openings, substrate and building-to-water relation. Prefer massing and silhouette over fine detail; player edits use constrained parameter ranges later reviewed per archetype. None of the extracted qualitative traits establishes prevalence or dimensional tolerances.

Community observations (Netherlands ditch density regional contrast, Giethoorn exceptional appearance, Estonia coastal quietness) are hypotheses only. Compare against source geometry, season and representative samples. Do not treat travel discussions as statistical data or copy photographs.

## Fishing fleet — actual reported charts, unknown chart year

The European Commission's [vessel register](https://vessel-register.oceans-and-fisheries.ec.europa.eu/) and [Eurostat fleet metadata](https://ec.europa.eu/eurostat/cache/metadata/EN/fish_fleet_esms.htm) are useful aggregate leads. No vessel IDs, names, registrations or individual photographs collected. The 21 EUMOFA national country profiles supply reported percentage distributions across four length groups. Fifteen also have extracted reported gear distributions. Source labels preserved, including the awkward >40 m label; don't resolve exact 40 m from the chart label independently.

| Country | Reported 0–11 m share | Source context |
| --- | ---: | --- |
| Estonia | 98.68805% | national profile chart |
| Finland | 98.28125% | national profile chart |
| Bulgaria | 95.09476% | national profile chart |
| Greece | 93.59937% | national profile chart |
| Sweden | 91.1958% | national profile chart |
| Portugal | 90.14229% | national profile chart |
| Netherlands | 45.89309% | national profile chart |

The percentages and separately published profile stock totals are distinct. For instance Lithuania's reported stock headline is 105 but chart percentages such as 82.72727 do not fit integer counts at that denominator; Belgium's 61 headline also does not fit its 43.33333% group. Poland, Sweden and others can likewise disagree. The precise chart observation year and denominator are deliberately null/unknown, and no fabricated counts or cross-tabulation is produced. Slovenia's stock headline year is 2024, others 2025; those years are not assigned to charts. Gear null means not extracted (six countries), not absent. These distributions are national fleet composition, not boats berthed at a particular port, visible fishing activity, dimensional hull recipes or joint distributions of length/gear. Retain the source category boundaries and query real local mapping.

The major-port EEA 2020 layer is biased towards larger ports (including a >100 registered-fishing-vessel selection criterion); Croatia's >15 m landing-place register similarly excludes smaller vessel classes. Neither establishes absence of a local small harbour. Estonia's State Port Register has administrative categories and technical/service information; a small-craft classification is not a fishing-activity flag or a count of boats.

## Polish inland navigation: measured stock and waterway types

[Statistics Poland 2022–2023, tables 1–2 and 4](https://stat.gov.pl/download/gfx/portalinformacyjny/en/defaultaktualnosci/3323/2/6/1/inland_waterways_transport_pl_2022_2023.pdf#page=43) reports 3,767.4 km of navigable inland waterway in 2023:
- 2,522.2 km navigable rivers, 254.8 km navigable lakes, 334.7 km canals, 655.7 km canalised river sections.
- 3,549.2 km exploited waterways, a distinct subset. Table 2 also supplies each component, plus navigability class totals (Ia, Ib, II, III, IV, Va, Vb).
- 2023 vessel stock: tugs 30, pushers 111, barges 250, passenger vessels 109. The reported construction-period distribution is retained for these types in both 2022 and 2023. Printed dashes are kept as null, not filled by guesswork. Table 4's barge totals are not the sum of the two Table 5 subtypes; don't reconcile by inventing missing vessels.

Useful for generic era variations and deciding which shape families to research next, not depicting present-day paint wear or counting vehicles in a particular scene. Vessel stock age does not establish wear, cabin architecture or exact dimensions.

## Verification and performance work to park for the appropriate implementation issue

1. Obtain one rights-reviewed small rural canal / lock fixture, one fishing harbour and one road ferry connection; explicitly test no-collision/no-pavement across route lines and unknown attributes.
2. Build procedural test assets with separate surface/material, dimensions and attachment slots. Shared hull and quay components can be instanced, but moving parts must keep stable identity and bounds.
3. At walking-camera distance and with the game's photographic zoom, compare silhouette and component visibility across source-specific scenes. Use small and dense scene variants. Measure frame time (CPU/GPU), draw calls, triangle count, visibility, memory and load time *before* selecting budgets. Do not sacrifice visible near foreground detail for unmeasured savings.
4. Distinguish dynamic boats and static dock objects; separate individual geometry from repeated segments. Avoid raster tile seams, overlapping bank and water surfaces, duplicate posts across tile boundaries and flicker between near/far representations.
5. Tests in this experiment validate local text schema, units, scope and lookup; no route, rendering, Godot or performance tests claimed. Baseline #71/#49 and existing issue dependencies unchanged.

Useful next research: regional roof coverings and drainage, downpipes, wall edge treatments and street-side boundary details; then modest historic main-street versus village/industrial-edge variants. Collect standards, aggregate material statistics, local architecture catalogues and rights metadata before converting into any generator defaults.
