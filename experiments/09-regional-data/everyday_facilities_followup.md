# Eighth extraction: everyday facility composition and small civic objects

Status: 2026-12-21, research only. 45 scoped character or technical-reference
records, 62 source references, 19 additional dataset metadata candidates, 14
field/code mappings and 13 aggregate allotment-stock rows. These extend,
rather than replace, the seventh extraction. There are no imported spatial
features, images, individual grave records, actual electrical network
locations or runtime changes. A dataset schema can describe what a supplier
might collect; it is not evidence that every such object is present in any
particular place.

## 1. Better physical context, not just more objects

| Feature family | What we can learn | What we cannot infer |
|---|---|---|
| Play areas | Site extent, category, in some cities individual apparatus type/position | Equipment counts or dimensions from a generic playground polygon |
| Sport | Facility extent, specific pitch or court, activity type, surface data | Markings, goals, lights, fencing or clubhouse just from broad land use |
| Allotments | Area, plot type, cottage/vegetable garden distinction, counts at aggregate scale | Individual hut count, exact parcel size, access from aggregate statistics |
| Cemeteries | Enclosure and subdivision, local planting/path character, memorial types | Religion, specific identities, grave counts or private information from land-use class |
| Waste collection | Small collection point vs larger reception facility, accepted materials, sometimes container location | Actual bin count, body colour, deposit aperture geometry from service location |
| Utility cabinets | Generic visible exterior shape/finish categories in local design studies | Network topology, interiors, service access or actual infrastructure configuration |

The most valuable rule is to separate **site** (land use), **component** (pitch,
garden parcel, play facility), **physical object** (apparatus, bin, hut), and
**access feature** (path or entrance). These are different source observations
and must not automatically generate each other. Preserve source, date,
geometry role, completeness, explicit unknown and conflicting evidence.
Do not place an invented object over a mapped path, inside an unrelated
building or on a private plot. Do not copy data-provider artwork or commercial
models. For cemetery scenery, use generic anonymous stones and planting,
without names or real inscriptions; avoid turning memorials into collectibles.

## 2. Strong actual-data candidates

### Sweden: Topografi 10 (Lantmäteriet)

[2026.05 product documentation](https://geotorget.lantmateriet.se/dokument/projects/topografi-10-nedladdning-vektor/released/2026.05/)
states CC BY 4.0, free data and an order/download process.
[Facility theme](https://geotorget.lantmateriet.se/dokumentation/GEODOK/51/latest/informationsinnehall/tema-anlaeggningsomrade.html)
documents the named layers and the following selection rules:

- `anlaggningsomrade` is a polygon layer; `anlaggningsomradespunkt` is a
  point layer. Different object-type numbers distinguish the two. Neither a
  point nor an area centroid is an entry location. Stated planimetric
  requirements are 5 m for the former and 10 m for the latter; area completeness
  is described as high, point completeness low to medium.
- Type 2833 recreation area, type 2835 sports playing surface; separate
  `andamal` values. Larger sports sites include ancillary land. Individual
  pitches may occur separately. General `Bollplan` does not choose which sport.
- The activity-park category can represent different kinds of play/sport.
  Small private sites and facilities already within another site can be
  omitted. Ordinary park areas are documented but not collected.
- The burial category can include a memorial grove; it does not demonstrate
  there are upright gravestones. Waste facility does **not** include smaller
  recycling stations. Do not interpret absence as non-existence.
- Licence is promising but actual files not obtained; pin release, attribution
  and exact ordering/privacy terms. Point/area duplicate matching is a later
  experiment, not a current heuristic.

### Great Britain: OS Open Greenspace

[Product details](https://docs.os.uk/os-downloads/products/land-and-terrain-portfolio/os-open-greenspace/os-open-greenspace-overview/product-details),
[2023 technical specification](https://www.ordnancesurvey.co.uk/documents/product-support/tech-spec/os-open-greenspace-technical-specification.pdf#page=4),
[OpenData licensing](https://www.ordnancesurvey.co.uk/products/open-data).

This is a rare convenient candidate for actual site polygons AND site-linked
access points (pedestrian, vehicle, or both). The polygons are generalised;
another site may overlap or be nested within a larger park. That overlap is
intentional, so do not sum areas naively or drop children as duplicates.
Site IDs are release-local; do not use them as a permanent procedural seed.
Public-oriented selection means a school-only sports field may be excluded,
as may spectator-focused grounds. Different definitions for religious grounds
and cemeteries. Original GPKG uses British National Grid; tile schema may use
slightly different field labels. OGL stated for the OpenData portfolio; retain
release-specific attribution/terms, rather than assuming the unrelated more
detailed MasterMap Greenspace product is also open. Not Northern Ireland.

### France: BD TOPO + Data ES

[BD TOPO schema v3.5](https://geoservices.ign.fr/sites/default/files/2025-08/DC_BDTOPO_3-5.pdf#page=114),
[detail field p.117](https://geoservices.ign.fr/sites/default/files/2025-08/DC_BDTOPO_3-5.pdf#page=117),
[BD TOPO metadata](https://www.data.gouv.fr/datasets/bd-topo-r).
The topographic sports class is a 3D multipolygon; broad type and optional
detailed type are not interchangeable. A tennis-category polygon may actually
be outdoor padel; a convertible multi-use area may remain multi-sport.
No specific markings can be inferred from the broad type. Stable IDs within
the product, Licence Ouverte 2.0.

[Data ES national sports register](https://www.data.gouv.fr/datasets/data-es-recensement-des-equipements-sportifs-et-lieux-de-pratique-complet-1),
[API](https://www.data.gouv.fr/dataservices/api-data-es),
[method guide §4.4](https://equipements.sports.gouv.fr/pages/guide-methodologique/)
are especially promising: reported 330,000+ facilities/places in metropolitan
and overseas France, daily updates, CSV/JSON/API, Licence Ouverte/Etalab 2.0.
The combined file joins equipment, installation, and sports activities. A
joined row is **not necessarily one unique physical equipment**. Identify the
equipment by its national identifier and preserve the separate installation
and activity relationships. The method records predominant practice-area
material (grass, synthetic grass, sand, clay, asphalt/bitumen, cinder or
stabilized etc.). The evolution-area length and width include associated
clearance margins, so they cannot be used directly for the boundary markings.
For pools the substrate field concerns the bottom; for athletics the track,
not the whole surrounding site. The actual CSV field names, nullable values,
geometry/point roles and join cardinalities still need extraction.

### Finland: LIPAS

[API v2 documentation](https://github.com/lipas-liikuntapaikat/lipas/blob/master/docs/api-v2.md),
[university source and licence](https://www.jyu.fi/en/node/129134/lipas-liikunnan-paikkatietojarjestelma).
CC BY 4.0, cite the university, database and sample date; the provider also
requests acknowledgement of contributors when presenting the material.
Uses stable `lipas-id`, versioned type classification, operational status,
type-dependent properties, and a geometry collection that can include multiple
path segments. 1180 is explicitly documented as disc golf course, not
an entire code list. The newer LOI and Sports Site representations can overlap
historically; an information board is not a full sport facility. A future pilot
should cache a local sample, pin API/version and verify mapped property units.

### Netherlands: optional IMGeo 2.2 classes

[Current catalogue](https://docs.geostandaarden.nl/imgeo/catalogus/imgeo/)
sections 8.18 (containers), 8.24 (cabinets) and 8.34 (street furniture):
fine-grained labels for fixed play apparatus, benches, picnic tables, fountains,
bike racks, postboxes, ordinary litter receptacles, separate waste collection
and fixed collection containers. Separate waste storage can be above/below
ground; a point cannot tell which design exists. The older
[optional extension description](https://www.geonovum.nl/uploads/standards/downloads/IMGeoGegevenscatalogus211.pdf#page=9)
explicitly notes that plus topography is optional. Do not claim that every
Dutch municipality includes these classes or that the PDOK core BGT endpoint
actually distributes them. Inspect service collections and export attributes;
the previously documented CC0 core product does not automatically clear every
municipal extension. For utility scenery retain broad, non-operational exterior
asset type only; no specific infrastructure inventory is needed.

### Diverse geographic coverage

| Country/locality | Candidate | Limits / rights in reviewed metadata |
|---|---|---|
| Norway | [FKB-Arealbruk](https://data.norge.no/en/datasets/c10d0a84-65f1-3183-8c4f-25f1da1f1794/fkb-arealbruk), [SSB methodology](https://www.ssb.no/natur-og-miljo/areal/statistikk/arealbruk-og-arealressurser) | Physical use, not comprehensive; exact distribution terms not established |
| Poland | [BDOT10k](https://www.geoportal.gov.pl/en/data/topographic-objects-database-bdot10k/), [2026 class downloads](https://www.gov.pl/web/gugik/nowy-sposob-udostepniania-danych-bdot10k) | Free for any purpose stated, actual recreation codes and licence/attribution still needed; statistical categories are not BDOT dictionary |
| Czechia | [ZABAGED 2022 object catalogue](https://geoportal.cuzk.cz/Dokumenty/KATALOG_OBJEKTU_ZABAGED_2022.pdf#page=40), [access terms](https://portal.gov.cz/sluzby-vs/poskytnuti-udaju-zakladni-baze-geografickych-dat-cr-zabaged-S2470) | CC BY 4.0 spatial data; historical cemetery class example, verify current schema; centroid or polygon |
| Vienna | [play areas](https://www.data.gv.at/katalog/datasets/bd8b518b-d812-46f9-b367-4c1b660cfc99), [collection points](https://www.data.gv.at/katalog/datasets/8d482810-26da-4bbc-8599-6b1fd1ab8743), [waste reception](https://www.data.gv.at/katalog/datasets/54fc7750-8540-4c22-8d46-9a6a2641c41a) | CC BY 4.0 for play areas/reception; verify specific collection distribution. Separate service types. |
| Madrid | [individual play apparatus](https://datos.gob.es/es/catalogo/l01280796-mobiliario-urbano-juegos-en-areas-infantiles) | Over 9,000 apparatus described by source; CC BY 4.0 2026 CSV, schema changed 2019; actual local count/types not extracted |
| Pamplona | [municipal play areas](https://datos.gob.es/es/catalogo/a15002917-parques-de-juegos-infantiles-ayuntamiento-de-pamplona-iruneko-udala1) | Site data not apparatus inventory; licence not verified |
| Vigo | [green glass receptacles](https://datos.gob.es/en/catalogo/l01360577-situacion-de-los-contenedores-de-recogida-de-reciclaje-de-vidrio-iglu-verde) | Named green igloo category, not all waste; verify distribution terms |
| Biscay | [container locations](https://opendatabizkaia.eus/en/dataset/contenedores) | Limited to specified operator/type/year; terms not extracted |
| Dún Laoghaire-Rathdown | [bring bank locations and materials](https://data.gov.ie/dataset/bring-banks-dlr/resource/b6e0ec93-fcd8-424d-801b-26d7d5bbc544) | 2025 SHP CC BY 4.0; service/material data not exact bin models |
| Monaghan | [county bring bank GeoJSON](https://data.gov.ie/dataset/d83a4b0c-1a75-4291-8c41-d92f9ff64e61/resource/40c01461-2631-4567-9cf8-56f8c95e8341) | WGS84; useful rural sample; terms not verified |
| Sweden | [Sopinfo export](https://sopinfo.se/verktyg/export/) | Aggregator states commercial/personal use; verify upstream rights/provenance, do not treat as primary or cleared |

## 3. Local examples from ordinary settlements

- [Alvesta municipal playground list](https://www.alvesta.se/uppleva-och-gora/idrott-motion-och-friluftsliv/friluftsliv-och-motion/lekplatser/)
  lists four named sites in Moheda, but has no equipment schedule or exact site
  boundary. [Football fields](https://www.alvesta.se/uppleva-och-gora/idrott-motion-och-friluftsliv/friluftsliv-och-motion/fotbollsplaner/)
  (updated March 2024) lists Vegbyplanen under gravel surfaces. Association-run
  facilities are outside that specific bookable list.
- [Sävsjö playground classes](https://savsjo.se/kultur-och-fritid/friluftsliv-och-motion/lekplatser-och-aktivitetsytor.html):
  A category has locally variable size/content, B fewer devices, activity
  surfaces support informal sports. The stated overall 20 playgrounds,
  A/B counts 9 and 12, and detailed location lists do not fully reconcile.
  Do not transcribe those as a complete current census. The
  [2025 phaseout notice](https://www.savsjo.se/nyheter-och-driftmeddelanden/nyheter/2025-06-18-kommunen-minskar-antalet-lekplatser.html)
  names one Vrigstad neighbourhood park and describes gradual removal; do not
  conflate intended change with finished removal. This is a useful original
  example of why source time and operational status matter.
- [Jönköping playground details](https://www.jonkoping.se/fritid-kultur--natur/friluftsliv-natur-och-parker/lekplatser-och-lekparker)
  illustrate different co-located uses in Friaredalen and playground equipment
  in Kålgården; park type and equipment should remain separate.
- Moheda parish [maintenance](https://www.svenskakyrkan.se/mohedapastorat/kyrkogardar)
  documents seasonal flowers, greenery and remembrance lights under care
  arrangements. [Vrigstad parish 2018 magazine](https://www.svenskakyrkan.se/filer/887598/2-2018.pdf?id=2711956#page=10)
  distinguishes collective ash memorial and memorial grove from ordinary
  graves. Neither establishes today's exact paths or specific plot layout.
- [Frinnaryd 2023](https://www.svenskakyrkan.se/filer/561291/Kyrkobeskrivning%20Frinnaryd%202023_PS%20WEB.pdf#page=15)
  and [Kvibille](https://www.svenskakyrkan.se/getinge-oskarstrom/kvibille-kyrkogard):
  different stone/hedge enclosure combinations, mature tree ring, gravel
  circulation and newer memorial forms. [Hildenborough appraisal p.10](https://www.tmbc.gov.uk/downloads/file/1594/hildenborough-conservation-area-appraisal#page=10)
  includes a local stone wall and roofed gate distinct from perimeter vegetation.
  Irish heritage examples [Tullaroan](https://heritageireland.ie/unguided-sites/tullaroan-church/),
  [Annagh](https://heritageireland.ie/unguided-sites/annagh-church/),
  [Kilcash](https://heritageireland.ie/unguided-sites/kilcash-church/) describe
  specific historic churchyard/ruin contexts. Do not generalize to all European
  or national cemeteries.
- [Herttoniemi](https://tpr.hel.fi/TPRalusta/en/notification/info/3315/)
  in Helsinki is described as 7.5 hectares and 182 cottages, partly on a slope.
  This would yield about 412 m² of **gross site area per cottage**, not plot area
  or an exact spacing. [Marjaniemi](https://tpr.hel.fi/TPRalusta/notification/info/3149/)
  (1946) reports 320 cottages; actual layout unknown. [Kivinokka](https://www.hel.fi/en/culture-and-leisure/outdoor-activities-parks-and-nature-destinations/outdoor-recreation-areas/kivinokka-outdoor-recreation-area)
  separates public recreation from private cottage plots.
- [Copenhagen 2021 survey p.42](https://www.kk.dk/sites/default/files/2021-10/18032021_-_bilag_til_klaus_myginds_svar_-_kulturspor_-_kortlaegning_af_kulturhistoriske.pdf#page=42)
  records 20 remaining plots near Kløvermarken, adapted shed/pavilion types,
  variable vegetation and screening fences/hedges up to 3 m in that particular
  case. Not a standard nearby allotment or Danish style.
- [Berlin allotment city description](https://www.berlin.de/gaertnern/vielfalt-der-gaerten/kleingaerten-1518019.php)
  describes commonly 200–400 m² gardens and sometimes cottages/terraces.
  [Aberdeenshire planning advice p.3](https://www.aberdeenshire.gov.uk/acblobstorage/b1c00f59-defc-4c4d-9789-07266815fcdf/pa2023-02---planning-advice---allotments.pdf#page=3)
  gives a typical approximate full plot of 250 m², variable site fit.
  [Polish allotment law, 2021 consolidated edition](https://api.sejm.gov.pl/eli/acts/DU/2021/1073/text.html)
  describes a cottage footprint limit 35 m² and heights 5 m (pitched) / 4 m
  (flat); exceptions for specified terrace space. Historical legal reference
  for visual exploration, not current legal advice, default size or prevalence.
- Utility box exterior design contrasts: [Brent p.57](https://www-prod.brent.gov.uk/media/8403005/brent-placemaking-guide.pdf#page=57)
  favours dark galvanised steel; [Croydon 2019 p.82](https://www.croydon.gov.uk/sites/default/files/Planning/Croydon%20Public%20Realm%20Design%20Guide%202019.pdf#page=86)
  illustrates dark enclosure and suggests ribbed finishes. Dutch
  [design research](https://www.stimuleringsfonds.nl/en/projects/projects-envisioning-an-urban-future-no-longer-driven-by-economic-growth)
  distinguishes integrated and standalone external forms and notes historical
  architectural shells. These are local design references, not actual installed
  inventory or infrastructure operations.
- Waste label colours, not model colours: [Avfall Sverige guide 2023 p.17](https://www.avfallsverige.se/media/21ad300b/handbok-fo-r-avfallsutrymmen.pdf#page=17)
  documents a shared industry signage scheme (garden waste green, food waste
  light green, coloured glass turquoise/green). [Portuguese office example p.6](https://www.sg.pcm.gov.pt/media/14hdk4ph/guia-de-boas-pr%C3%A1ticas-sustentabilidade.pdf#page=6)
  distinguishes paper/card (blue), plastic/metal (yellow), glass (green).
  Do not copy pictograms or infer a whole country's current street-bin inventory
  or exact colour shades. Check current scheme and icon rights before reuse.

## 4. Measured local comparison: Berlin allotment stock

[GRIS table dated 2025-12-31](https://www.berlin.de/sen/uvk/_assets/natur-gruen/stadtgruen/daten-und-fakten/kleingartenbestand_berlin_2025.pdf?ts=1796806758#page=1).
All 12 district rows and the separately published Berlin-wide row are stored
in `allotment_stock_samples`. Original aggregation and units are retained:
sites, parcels, hectares, and the subset of permanent gardens with a fixed
development plan. Zero is explicit, rather than unknown.

| Scope | Sites | Parcels | Gross area, ha |
|---|---:|---:|---:|
| Berlin | 869 | 70,500 | 2,879.9 |
| Pankow | 92 | 10,219 | 478.5 |
| Friedrichshain-Kreuzberg | 4 | 228 | 7.0 |
| Treptow-Köpenick | 147 | 9,050 | 400.5 |

All district counts/areas sum to the separately published city row at the
published precision. The permanent-plan subset (144 sites, 11,615 parcels,
452 ha at city level) is **not** an estimate of all protected allotments.
The aggregate gross area includes paths/common land; dividing gross area by
parcel count gives approx. 408.5 m²/parcel across Berlin, not an observed
individual plot size, parcel spacing or shed density. Zero in Pankow's subset
does not mean zero gardens. Keep all rows as measurement evidence, not
primitive spawn weights.

## 5. Original code-generated geometry families worth testing after the baseline

Illustrative composition only. Use existing primitives, repeatable seeds and
shared materials for the established Somewhere low-poly/dithered style; no
purchased/proprietary designs and no asset imported from the sources. The
proposal is not new accepted architecture:

| Family | Minimal adjustable visual inputs | Efficient distant representation |
|---|---|---|
| Field markings | sport, verified painted surface/extent, line geometry; fallback omit unverified sport lines | flat shared material decal/mesh pattern, no extra collision |
| Goal/hoop | posts and beam/backboard, simple generic frame; only if supported | simplified silhouette; nets omitted at distance |
| Playground apparatus | broad type (swing, slide, climb frame), scale, material and subdued palette | combined simple frames; do not invent type from generic site |
| Allotment | known parcel or site boundary, path, garden rows; optional original shed/greenhouse | repeated volumes and flat bed colour patches |
| Cemetery | boundaries, section paths, vegetation and anonymous generic markers | clustered instancing, distant generic marker silhouettes |
| Recycling | generic container enclosure class and independent sign material/role | shared box/rounded shell silhouette, omit small lettering |
| Utility enclosure | simple anonymous visible shell/finish, no interiors or infrastructure detail | single box or shared instanced mesh |

Two sports geometry references for later controlled visual fixtures:

- [IFAB Law 1](https://www.theifab.com/laws/latest/the-field-of-play/) gives
  standard adult association football length 90–120 m, width 45–90 m
  (length greater than width); international ranges 100–110 m and 64–75 m.
  Goal area depth 5.5 m, penalty area depth 16.5 m, penalty mark 11 m,
  arc radius 9.15 m. These are *playing field/line* dimensions, not gross
  pitch polygon extent. Informal, junior and other sport fields can differ.
- [GAA Rule 1 p.5](https://www.gaa.ie/api/images/image/upload/t_q-best/prd/brrkask6svudmn1i7nyf.pdf#page=5)
  gives a different reference range, 130–145 m by 80–90 m, youth exceptions
  and different transverse markings. This is sport-specific: do not infer
  Gaelic games simply because an Irish open space is long. Verify edition
  and sport before making an exact markings preset.

These dimensional references live in this note instead of forcing a new
sports-specific typed schema into the current road-oriented normative
catalogue. No inferred asset defaults are activated.

### Next data experiment, ordered by usefulness

1. **Small, licence-reviewed local extract.** Try Topografi 10 (development
   place already examined) or a known French sport facility data sample;
   document version/licence, extent and coordinate reference. Use the same
   data twice and require deterministic outputs; unknown attributes must
   remain unknown. Avoid changing the next D-008 one-shot baseline. 
2. Compare geometry semantics and join cardinality: site versus component
   versus point versus entry, overlapping polygon nesting, null vs explicit
   zero, update/status conflicts. For LIPAS and Data ES test one or two
   field families not every sports subtype. No random cross-country fallback.
3. Once baseline/stable-choice prerequisites are accepted, compare one
   existing mesh family and one fixed camera at near, mid and far views.
   Measure draw calls, CPU generation, RAM, frametime, collision counts and
   photo-zoom legibility against baseline. Set thresholds from measured device
   performance, not arbitrary budgets in the research catalogue.
4. Only then derive compact, original game-owned parameters with provenance
   from the evidence that actually improves scenes. Manual creator override
   and the shared game's art style remain the final constraints.

Coverage is uneven, highly dependent on national and municipal source
semantics. No claim is made that every European place is now covered by every
feature family. Research not runtime approval.
