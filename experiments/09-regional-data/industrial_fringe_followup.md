# Industrial fringe, car parks and land-use context

Round 7, research only, 2026-12-21. Companion to `settlement_edge_followup.md`
and `road_edge_followup.md`. This is not a new game architecture or an accepted
world-building rule. In particular, planning guidance is an example of a desired
design; it does not demonstrate that a site was built as specified. Older,
unimproved and altered sites should not be erased by guidance.

## Source-scoped examples collected

28 independently paraphrased references are in the catalogue as
`r7_fringe_1`–`r7_fringe_28`. Municipal design vocabulary includes large simple
hall blocks, attached administrative wings, public-facing office frontage,
service yards, separate entrances and parking, planted borders, rough grass
fringes, drive access, fences, storage and grade changes. Contrast references:

- [South Pennines landscape study](https://burnley.gov.uk/wp-content/uploads/2022/02/South-Pennines-Wind-Energy-Landscape-Study-Final.pdf#page=96): stone/brick mill fabric versus later large-material commercial and logistics sheds.
- [Sömmerda development concept](https://www.soemmerda.de/fileadmin/user_upload/wohnen/SEK/Staedtebauliches_Gesamtkonzept/Die_Gewerbestandorte.pdf#page=1): existing unarticulated halls against fields contrasted with proposed vegetated edges.
- [Weimarer Land field inventory, Heusdorf](https://weimarerland.de/datei/anzeigen/id/10668%2C31/gewerberflaechenentwicklungskonzept_wl_teil1_klein.pdf#page=48): elongated warehouses beside unmaintained grass and open landscape; a specific documented site, not a reconstruction target.
- [Saône-et-Loire landscape atlas](https://www.atlas-paysages.saone-et-loire.developpement-durable.gouv.fr/les-enjeux-paysagers-lies-a-l-urbanisme-a114.html): regional observations of business strips at high-traffic approaches, near intersections and outside settlements.
- [Elspeet 2023 design plan](https://www.nunspeet.nl/fileadmin/Nunspeet_documenten/Producten/Ondernemen/Bedrijvenkavels_Elspeet/1.8_Beeldkwaliteitsplan_2023.pdf#page=31) allows front car parking; [Borsele 2013](https://www.borsele.nl/sites/borsele/files/2021-11/Beeldkwaliteitsnota%20januari%202013.pdf#page=242) prefers side/rear. Both are local.
- [Vara](https://vara.se/download/18.5248df2a19d42e5f7082bdcc/1778831696492/Gestaltningsprogram.pdf#page=20) specifies permeable parking surface and planted divisions in its plan; [Hollola](https://hollola.cloudnc.fi/download/Rakennustapaohjeet_2322023/a3d54c5a-07dd-4946-a671-969f2097ce16/94933#page=3) calls for asphalt in its applicable project. This is contrast between local documents, not Finnish/Swedish national policy.

## Actual data, scope and semantic distinctions

| Source | What can be known | What cannot be inferred |
|---|---|---|
| [Copernicus Urban Atlas 2021](https://land.copernicus.eu/en/products/urban-atlas?tab=land_coverland_use) | 790 functional urban areas with >50,000 inhabitants; broad land-use/cover polygons, 0.25 ha urban / 1 ha rural mapping minima; documented class codes. | Not all small towns or every garden or car park. 12100 combines industrial, commercial, public, private and military uses; do not generate a material or business from this alone. 91000/92000 are no data, not vacant land. |
| [Copernicus IMD 2024](https://land.copernicus.eu/en/products/high-resolution-layer-imperviousness/imperviousness-density-2024), [IBU 2024](https://land.copernicus.eu/en/products/high-resolution-layer-imperviousness/impervious-built-up-2024) | 10m and 100m sealing density and built-up presence/share; 10m confidence layers. | A 10m pixel is not a polygon edge or paving class; do not subtract a binary built-up class from a continuous percent layer as though both are equivalent area measurements. Product page lists validation pending. |
| [Eurostat GISCO DEGURBA](https://ec.europa.eu/eurostat/web/gisco/geodata/population-distribution/degree-urbanisation) | 2021 1km grid with more detailed settlement classes, including villages and dispersed/mostly uninhabited cells. | Not parcel layout or material; accept GISCO download conditions before any sample. |
| [IGN OCS GE NG](https://geoservices.ign.fr/sites/default/files/2025-10/DC_OCSGE_NG.pdf) | Separate physical cover (`CODE_CS`) from use (`CODE_US`), reference year and topology. Built, other sealed, mineral cover; secondary production, tertiary production, residential/mixed, logistics, transition, abandoned, no use or unknown. | Cannot treat secondary production as visible condition, or unknown use as abandoned. Older editions group several uses, and some NG polygons retain the mixed class. |
| [Cerema FUSAC](https://www.data.gouv.fr/datasets/fusac-base-nationale-des-fonciers-a-usage-dactivites) | Economic site, terrain and establishment layers, separately defined; Licence Ouverte 2.0 metadata. | No vacancy or agricultural activity in current version. Industry plot is not building; establishment is not necessarily a separate structure. |
| [BKG LBM-DE2021](https://gdz.bkg.bund.de/index.php/default/open-data/digitales-landbedeckungsmodell-deutschland-stand-2021-lbm-de.html) | Land-use/cover 1ha minimum, CC BY 4.0 with required source/modification notice, national context beyond FUA coverage. | Not individual road edges, gardens, parking bays or façade geometry. |
| [RDW parking area](https://opendata.rdw.nl/en/Parkeren/Open-Data-Parkeren-GEBIED/adw6-9hsg), [geometry](https://opendata.rdw.nl/Parkeren/Open-Data-Parkeren-GEOMETRIE-GEBIED/nsk3-v9n7), [locations](https://opendata.rdw.nl/Parkeren/Open-Data-Parkeren-GPS-CO-RDINATEN-PARKEERLOCATIE/k3dr-ge3w) | CC0 metadata; area identifiers, date validity, geometry and location roles. | Regulated parking area may be a broad zone. Point may be entrance, exit or payment location; no guarantee individual spaces or paving. |
| [French BNLS](https://www.data.gouv.fr/datasets/base-nationale-des-lieux-de-stationnement) | Negative source lead. | Marked obsolete/unmaintained. Do not use for current parking inventory; review current local datasets. |

Copernicus attribution, modification notice and source/version tracking are
required. Public data metadata does not automatically clear every actual
delivery format or third-party source. No raw layer has been imported.

## Swedish context: actual published aggregates

Three separate research-only sample structures preserve official 2020 tables:

- 22 rows from [SCB built and associated land by county and country](https://www.scb.se/hitta-statistik/statistik-efter-amne/boende-bebyggelse-och-mark/markanvandning/markanvandningen-i-sverige/pong/tabell-och-diagram/bebyggd-mark-och-tillhorande-mark-2020/), ten land-use categories, whole hectares including associated land and published total. The national row reports 1,282,628 ha, of which manufacturing land is 61,033 ha and commerce/business land 24,393 ha. Whole-hectare rounding means a few rows differ by one hectare from the sum of components; keep the difference, do not silently rebalance.
- 21 county rows from [SCB activity areas per county](https://www.scb.se/hitta-statistik/statistik-efter-amne/boende-bebyggelse-och-mark/bebyggelseomraden/verksamhetsomraden-och-handelsomraden/pong/tabell-och-diagram/verksamhetsomraden-i-sverige-2020-per-lan/) plus the [published national count/area](https://statistikdatabasen2.scb.se/sv/table/TAB5863): 3,743 areas, 121,989 hectares. County workplace and employee counts are as published; exact national employment count not extracted, so null, not zero.
- [SCB area types and definition](https://www.scb.se/hitta-statistik/statistik-efter-amne/boende-bebyggelse-och-mark/bebyggelseomraden/verksamhetsomraden-och-handelsomraden/pong/statistiknyhet/verksamhetsomraden-2020/): 3,333 of the 3,743 activity areas belong to the combined industry, retail, business-park, utility and logistics type. The other four types are separate. A statistical activity area must be >=3 ha and can include multiple establishments. The separately defined retail polygons may overlap; never add them as disjoint area coverage.

**Source: SCB.** The above are national or regional aggregates, not counts of
building shells, shopfronts, pavement, cars, workers placed in the game or
spawn weights. They are useful for later assessment, not for individual location
seeding.

## Proposed experiment following existing baseline gates

Start from an existing development place and check the actual generator. Use
one bounded, licence-reviewed local extract (e.g. Sweden SCB zone or NL BGT
physical topography) and reconcile against OSM. Define separate geometry and
evidence for:
- zone (industrial/commercial/residential/green, known unknowns);
- individual building footprint, occupied shell and optional active frontage;
- functional subareas: car park, driveway, freight/service yard, bare or rough
  idle land, vegetation and drainage;
- actual boundary/entrance and public route continuity (not ownership inference).

Use generic blocky silhouettes and reusable materials, not photo-derived
replicas. Render distant building mass and parking/fence/ditch strips with
simple batches; near photo-mode views may justify office-window strips,
loading doors, roof lamps, palette variation, kerbs, worn grass edges and
visible grates. A road has a connected cross-section and interruptions; an
area label cannot prove surface material or a particular prop exists. Prefer
explicit spatial facts to fallback, and keep source identity/year/quality
separate. Measure mesh/memory, draw calls, frame time, and close-vs-distant
photographic appearance before setting any numeric budget. No new runtime
integration or actual performance test was run in this pass.
