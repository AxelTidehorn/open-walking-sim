# Outdoor recreation, waterfront and small stopping places — follow-up 9

2026-12-21 · research experiment only · [#120](https://github.com/AxelTidehorn/open-walking-sim/issues/120)

This pass adds 38 sourced references, 39 scoped descriptions, 20 dataset metadata
candidates, eight field mappings and three published aggregate capacity rows. It
extends the small-settlement and rural-road work towards lakes, coast and trails,
not towards a new runtime or accepted data contract. No GIS geometry or imagery
was downloaded, no data licence cleared for distribution, no model rendered.

## 1. Data contracts: what a point or line actually means

| Source | Useful signal | Important failure mode |
|---|---|---|
| [Naturvårdsverket, v2.10, §§1.1–1.6, 2.1](https://geodata.naturvardsverket.se/nedladdning/friluftsliv/Leder_och_friluftsanordningar_beskrivning_av_oppna_data.pdf) | Separate amenities, route segments, publication approval and geometry quality. CC0 stated in the product specification. | Protected areas plus state mountain routes are the documented target population; incomplete even there. A non-published area contains no released data. Published does not establish a complete inventory. |
| [NV download directory](https://geodata.naturvardsverket.se/nedladdning/friluftsliv/) | GeoJSON/WFS and separate public-status layer; use a clipped fixture in future. | Full national files are not needed in a game session. The state-route layer is a subset, not more paths. |
| [Lantmäteriet hydrography](https://geotorget.lantmateriet.se/dokumentation/GEODOK/51/latest/informationsinnehall/tema-hydrografi.html) | Hydroanläggningslinje distinguishes jetty (1902), quay (1905), breakwater (1907), fender (1901), guide structure (1906). | The line can represent a centre or edge. Outside NSL, small jetties can be omitted (20 m threshold, shore-parallel omission); NSL 10 m threshold and parallel inclusion. It does not mean every remaining shore is undeveloped. |
| [Lantmäteriet facility area](https://geotorget.lantmateriet.se/dokumentation/GEODOK/51/latest/informationsinnehall/tema-anlaeggningsomrade.html) | Purpose domain distinguishes marina/guest marina/other harbour, serviced beach. | Ställplats appears in code definition but is not collected. A facility anchor is not the perimeter. |
| [HaV bathing API](https://www.havochvatten.se/data-kartor-och-rapporter/data-och-statistik/data-och-apier/api-badplatser-och-badvatten.html) | Registered site identity, sampling coordinates and classification. | Covers EU sites and additional voluntary registrations; point may be sampling location. Agreement is linked but not cleared. |
| [Trafikverket rest areas](https://www.trafikverket.se/resa-och-trafik/vag/Rastplatser/) / [NVDB product spec, 2020](https://bransch.trafikverket.se/TrvSeFiler/Dataproduktspecifikationer/V%C3%A4gdataprodukter/DPS_L-R/1050rastplats.pdf) | Facility point linked to road, equipment, separate records for opposite sides; public map lists toilet, info, seating/table and bins. | Map scope only. Never infer service complex from generic parking geometry. Check active release before implementation. |
| [Kartverket Turrutebasen WFS](https://data.norge.no/nb/data-services/23121ee5-e389-3069-8021-d3eca08070e9/turrutebasen-wfs) / [revision](https://www.geonorge.no/Geodataarbeid/standardisering/slik-jobber-vi-med-standardisering/prosjekter-og-horinger/tur-og-friluftsruter-1.0/) | Route activity types and adaptation measures; physical tracks underlying route geometry. | A track and pedestrian/cycle/ski route over it are not separate physical meshes. Metadata indicates noConditionsApply; verify underlying data terms. |
| [Norwegian outdoor accessibility spec](https://register.geonorge.no/data/documents/Produktspesifikasjoner_Tilgjengelighet%20-%20friluft_v1_produktspesifikasjon-tilgjengelighetfriluftsomrader-1_0_.pdf) | 2017 descriptions distinguish lines, points and polygons for paths, ramps, fishing access, rest sites and accessible facilities. | Historic schema only, no live availability established. |
| [Finland Excursionmap](https://www.metsa.fi/en/lands-and-waters/state-owned-areas/excursionmap-fi/) | State trails and facilities plus LIPAS municipal data. | LIPAS can appear twice when joining sources; preserve upstream lineage. |
| [GeoDanmark GeoFA](https://www.geodanmark.dk/home/vejledninger/geofa/hent-geofa/) / [spec §5.2.7.3.2](https://www.geodanmark.dk/wp-content/uploads/2019/10/SPEC-GeoFA-specifikation-2.5.1.pdf#page=68) | Facility codes and download paths. Selected 1–13 values recorded. | Code is domain-specific; filename/revision header differ; confirm live export and rights. |
| [swissTLM3D v2.4](https://www.swisstopo.admin.ch/en/landscape-model-swisstlm3d) / [OGD downloads](https://ogd.swisstopo.admin.ch/ch.swisstopo.swisstlm3d) | Switzerland and Liechtenstein vector landscape model, including hiking-track source family. | Do not infer Swiss law/style in Liechtenstein. Actual class fields and licence not yet audited. |
| [Cerema French maritime leisure ports](https://www.data.gouv.fr/datasets/ports-de-plaisance-metropole-et-outre-mer) | Maritime leisure port layer, shapefile, including mainland/Corsica and overseas. | Portal says licence unspecified: block actual import. Not inland marina coverage. |
| [Antibes port inventory](https://www.data.gouv.fr/datasets/ports-dantibes-juan-les-pins) | Location and reported mooring-ring count, local CSV, Open Licence 2.0 listed. | Local, 2023. Rings not automatically equivalent to individual navigable berths. |
| [Euskadi marina data](https://datos.gob.es/es/catalogo/a16003011-puertos-deportivos-y-clubs-nauticos-de-euskadi) | Regional metadata describes pontoons, facilities, berths; CC BY 4.0 listed. | Actual distributions/schema not checked; not all Spain. |
| [Île-de-France classified campsites](https://www.data.gouv.fr/datasets/carte-des-campings-classes) | Historic geocoded registered/classified sites; Open Licence 2.0 listed. | June 2017, not a current inventory; category amenities do not reveal actual geometry. |
| [EEA bathing-water database](https://www.eea.europa.eu/en/datahub/datahubitem-view/c3858959-90da-4c1b-b9ca-492db0e514df) / [2025 report](https://www.eea.europa.eu/en/analysis/publications/european-bathing-water-quality-in-2025) | Monitored locations, inland/coastal category, annual data 1990–2025. | Monitoring is not a map of all accessible shores, beach type, water colour or current safety. Verify exact distribution rights. |

Early priority: NV protected-area dataset because it combines explicit coverage,
typed physical amenities, route types and stated CC0 terms; clip to a small
licensed research fixture and validate IDs, CRS and geometry quality rather than
assuming a national comprehensive inventory. Keep original IDs and distinguish
upstream source from aggregator. The source describes coordinate quality bands
from up to 20 m through above 200 m and unknown (not metre-exact certainty).
Allow an uncertain fixture to remain a site anchor rather than snapping a bench
onto a cliff or into a lake.

### Code semantics especially worth preserving

- NV type and subtype: a `Rastplats` with subtype `Bänkbord` is a picnic
  component, NOT an NVDB road rest-area site. `Dass` and `Toalett` are distinct;
  so are `Raststuga`, `Vindskydd`, `Övernattningsstuga`.
- NV route table 6 includes walking, unmarked, interpretive, lit exercise,
  cycling and riding on bare ground; ski/groomed ski/snowmobile/winter on
  snow; boat, canoe, rowing crossing and snorkel on water. Table 4 uses
  different prose labels for route categories; inspect actual file values.
- The NV marking field is text, not a universal numeric style code. State
  trail is a responsibility grouping. Persist real geometry once, route
  overlays many-to-one.
- Denmark domain 5106 includes code 7 for fixed shelter, 4 dry toilet, 5
  compost/separation toilet, 11 picnic table and 13 canoe day rest. A Danish
  shelter definition describes low timber construction, open long side,
  raised floor around half a metre and a broad eave. Treat this as reference
  geometry rather than a universal requirement.
- Swiss trail-guide categories described by [Schweizer Wanderwege](https://www.schweizer-wanderwege.ch/de/wissen/signalisation/der-wegweiser-erklaert):
  yellow ordinary, white/red/white mountain, white/blue/white alpine. Real signs
  may have destination/time/elevation fields and intermediate painted marks.
  Original graphical construction only; no source illustration imported.
- French [FFRandonnée](https://bretagne.ffrandonnee.fr/balisage/) specifically
  asserts prior permission for reproduction of its routes and marks. Do not
  turn its route identifiers/marks into a reusable copied texture library;
  keep text on rights and generic unbranded marking supports in research.
- [French ICTAAL](https://dtrf.cerema.fr/pdf/pj/Dtrf/0008/Dtrf-0008477/DT9041.pdf?openerPage=resultats&qid=sdx_q0#page=43)
  distinguishes rest and service by permanent fuel provision. [GB CD169
  historic revision](https://nsip-documents.planninginspectorate.gov.uk/published-documents/TR010056-001694-Bruce%20Fowler%20on%20behald%20of%20Mr%20and%20Mrs%20Field%20-%20CD%20169%20revision%201.0.1%20The%20design%20of%20lay-bys%20-web.pdf#page=11)
  likewise separates ordinary lay-bys from motorway stopping facilities.
  No current standards compliance claimed.

## 2. Small-place examples (not regional averages)

| Place | Documented signals | Interpretation for a procedural fixture |
|---|---|---|
| Sjöanäs near Moheda, Furen | [Alvesta bathing list](https://www.alvesta.se/uppleva-och-gora/idrott-motion-och-friluftsliv/friluftsliv-och-motion/badplatser/): gravel approach past cabin area, jetty, forested lake edge. | Use gravel access, finite opening in forest, simple waterside object; not a broad resort beach. |
| Kojtet, Vislanda | Same source: former gravel extraction site with sandy shore and jetty. | Distinct human-modified basin; avoid treating all ponds as beaches. |
| Los, Hjortsberga | Same source: caption notes sandy shore and two jetties, including a metal railed one. | Different visually from a single plain timber jetty. |
| Lidnäs | [Municipality](https://www.alvesta.se/bygga-bo-och-miljo/bostader-och-boendemiljo/tomter/lidnas/): small lakeside settlement, sand at bathing place on Stråken. | Keep site label local, not Moheda-centre terrain. |
| Slättsjöbadet, Vrigstad | [Municipality](https://savsjo.se/turism/nyhetsarkiv/nyheter/se-och-gora/2019-04-23-slattsjobadet-vrigstad.html): grass, swim jetties, diving tower, changing cabin, shower, dry toilet, volleyball. | A modest activity cluster supported by actual source; not an invented waterfront promenade. |
| Hagens Camping, Vrigstad outskirts | [Municipality](https://savsjo.se/turism/nyhetsarkiv/nyheter/boende/2019-04-12-hagens-camping.html): four cabins, tent and powered pitches, fishing ponds. | A dispersed small campground, not a city holiday complex. No pitch count or plan inferred. |
| Sälka | [STF](https://www.swedishtouristassociation.com/facilities/stf-salka-mountain-cabin/): three guest cabins, separate host operation, sauna. | Distinguish structures, keep operator information scoped; do not modify the existing test or baseline. |
| Badjelánnda | [Laponia](https://laponia.nu/foreskrifter-qr/): seasonal bridges put in and removed around bare-ground season, timing varies. | A true seasonal object state is different from winter material substitution. This is not a live crossing status. |
| Pyhtää, Finland | [Metsähallitus Moronvuori](https://www.luontoon.fi/en/trails/moronvuori-hill-trail-pyhtaa-169569-en): mixed forest access/path, day hut, fire site, dry toilet. | Functional group, not mandatory at all Finnish trailheads. |
| Martimoaapa, Finland | [Metsähallitus](https://www.luontoon.fi/en/trails/martimoaapa-vaelluspolku-simo-10782-en): 8.5 km duckboard out of 12.7 km trail, red paint in woodland. | Boardwalk only where route/terrain supports it, not every marsh crossing. |
| Malin Mor and Malin Beg, Donegal | [Heritage Council 2006](https://www.heritagecouncil.ie/content/files/audit_maritime_collections_2006_709kb.pdf#page=63): steep small-harbour slipways and fishing gear. | Distinguish working fishing harbour from recreational marina; historical reference only. |

State mountain trail guidance in Sweden (2019): red cross posts on winter
routes; orange band for routes shared with summer use; summer-only routes
use orange-painted stones/cairns or bands on posts/trees rather than red
crosses. This is a distinction between managed route categories, NOT
a general Swedish hiking colour or a wayfinding service. [Source pp. 26–27](https://www.naturvardsverket.se/contentassets/e67d2008b79a4716a26a983ca46b5bcf/vagledning-forvaltning-statliga-ledsystemet-fjallen.pdf).

Finnish [hut guide](https://www.luontoon.fi/en/activities/hiking-and-outdoor-recreation/tips/visitor-guidelines/huts):
day, open overnight, shared reservable and rental hut are different operations.
Do not collapse into one fully serviced cabin type.

## 3. Real counts: capacity is not population in the scene

Croatian Bureau of Statistics [TUR-2025-2-1, 30 April 2026](https://podaci.dzs.hr/2025/en/97070),
Table 1 and methodology. The 2025 commercial nautical tourism survey covers 216
reporting facilities: 86 marinas including 21 dry/land marinas, 71 anchorages,
16 mooring-service facility units, and 43 boat storages. The normalized exclusive
split is 65 water marinas + 21 land marinas + the remaining categories (65 derived).

| vessel-length capacity class | 31 Aug 2024 | 31 Aug 2025 |
|---|---:|---:|
| under 6 m | 800 | 813 |
| 6–8 m | 1,623 | 1,308 |
| 8–10 m | 2,270 | 2,186 |
| 10–12 m | 5,151 | 4,899 |
| 12–15 m | 5,657 | 5,583 |
| 15–20 m | 2,586 | 3,016 |
| over 20 m | 986 | 1,045 |
| total | 19,073 | 18,850 |

The counts are capacities for vessel-length classes, not observed boat sizes or
actual occupancy. The survey excludes fishing, sports, industrial and other
special-purpose harbours. Mooring-service facility category is not one physical
berth. No division by coastline length, local asset count or fishing vessel
default. Days-based occupancy cannot be converted into a scene count. Denmark
[LYST2](https://www.statistikbanken.dk/statbank5a/SelectVarVal/Define.asp?Maintable=LYST2&PLanguage=1)
measures nights, not boat stock; no table cells imported.

## 4. Proposed original procedural recipes (NOT researched measurements)

Treat the following as design hypotheses for later asset grammar experiments.
The world generator should not run an AI or call external APIs. It can pass a
small, validated manifest of explicit site/route context and source lineage to
a shared set of original blocky code-built asset families. Use the existing
Somewhere palette, silhouette language, lighting and dithering; not map-symbol
art or photographic texture reproductions.

| Family | Parameterization to test | Fallback when unknown |
|---|---|---|
| Jetty/pier/quay | Polyline, measurement position, supported width, deck type, shore attachment, posts/railings, freeboard; breakwater has separate footprint/rock or concrete family. | Keep unknown width as unknown; use modest schematic representation only after explicit placement review. No pier attached to dry ground or blocked shoreline. |
| Boat | Original low-poly hull stations, beam/length relationship, cabin profile, outboard or sail rig as selected variant, shared materials; near/far simplified silhouette. | Omit if no documented site/berth, or use explicit synthetic scenario without claiming exact vessels. |
| Small bathing site | Site anchor, actual shore form, grass/sand/rock if confirmed, component slots for changing cabin, jetty, seating, lifebuoy, washroom. | Leave unspecified components absent from the reconstruction rather than invent a resort. |
| Trail | Reuse existing physical path; route overlay, seasonal class, confirmed marking support, boardwalk span, bridge and stile as separate objects. | Keep existing path mesh and leave marker colour/spacing uncommitted. No interpolation across water. |
| Outdoor shelter | Common roof/wall/floor grammar, open-sided vs closed, simple bänkbord and fire-ring variants; distinguish day and overnight role. | No campsite or hut added just from trail proximity. |
| Campground | Known site boundary, access loop, pitch count only if known, cabin/service anchors, shared utility objects. | Site marker or bounded generic fixture, not a grid of guessed pitches. |
| Road rest area | Access road and parking polygon where known; building shell and table/bin group; group side-of-road correctly. | Generic parking only unless documented rest-area category. |
| Waterfront photography | Long coherent silhouettes, asymmetric but source-scoped clusters, no real brand logos or signage artwork. | Preserve quiet unbuilt waterfront sections. |

### Invariants, ambiguity and performance

1. **Physical object vs reference**: explicit component IDs win; evidence source
   and route identity do not imply extra geometry. Snap only after shore/road
   connectivity and elevation tests; preserve positional uncertainty.
2. **Site vs component**: facility category, extent, equipment, and quantity
   separate. A point is not a polygon or a license to fill a neighbourhood.
3. **Season vs status**: seasonal bridge/route state, scene weather and site
   service operation distinct. Never claim real-world open/closed/safe status.
4. **No negative inference from missing data**: coverage mask and cartographic
   selection determine whether an absence says anything. Uncertain positions
   cannot receive accurate individual mesh placement.
5. **No new numeric performance budget**: first measure existing engine baseline
   and target hardware. Candidates: chunk-level culling, instanced posts/tables
   and repeated hulls, simplified distant silhouettes, one shoreline geometry
   per physical segment, shadow/animation budget near player; keep collider and
   navigation detail only where needed. Large marina should not create a
   separately animated object for every berth. Do not claim engine speedup.
6. **Verification fixtures later**: one source-supported small Småland lake,
   one Vrigstad campsite, one Finnish wetland route, one marine fishing vs
   leisure scene, one dense harbour stress fixture, one seasonal crossing and
   one unavailable-publication area. Assert semantic distinctions before
   screenshot and frame-time checks. Compare at same camera/settings on
   target hardware. These are proposals; this pass has not generated a world.

## 5. Priority and open gaps

First: offline research catalogue and rights review; choose a tiny CC0
Naturvårdsverket fixture and separately audit CRS, source IDs, actual attributes
and published coverage. Then reconcile hydrography and existing OSM place
backbone with explicit component-level evidence; defer asset expansion until the
existing baseline and recipe dependency gates (#71, #49) allow it. Only then
prototype common original families and a measured harbour stress scene.
No issue milestone or product roadmap was changed.

Next focused source pass: Baltic small fishing villages, Dutch canal edges and
locks, Atlantic tidal shore construction, Iceland/Ireland rural waterside
facilities, southern and eastern European campground/lay-by inventories,
country-specific trail marking domains, Alps cross-border differences, dunes and
cliff access, river ferries and inland marina examples. Better local descriptions
and licensing checks are needed outside the Nordic countries and western-Europe
examples above. This is not complete coverage of every European jurisdiction.
