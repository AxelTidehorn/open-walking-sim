# Experiment 01 — What does OSM give us for Moheda?

Status: Experiment (completed 2026-12-05). Throwaway; not production code.

Question: how much of a place comes from OpenStreetMap, and how much must be generated or authored?

## Method

- **Centre:** ~500 × 500 m around the Moheda place node (57.0044, 14.5728): church, station, river, supermarket, residential streets.
- **Wide:** ~1.6 × 1.4 km around it, to check that the centre is representative.
- Data from the OSM API `map` call on 2026-12-05; analysed with `audit.py` (no dependencies).

```
curl "https://api.openstreetmap.org/api/0.6/map?bbox=14.56868,57.00211,14.57694,57.00661" -o center.osm
python3 audit.py center.osm 57.00211 14.56868 57.00661 14.57694 moheda-center.svg
curl "https://api.openstreetmap.org/api/0.6/map?bbox=14.5600,56.9980,14.5860,57.0110" -o wide.osm
python3 audit.py wide.osm 56.9980 14.5600 57.0110 14.5860 moheda-wide.svg
```

Raw `.osm` files are not committed; rerun the commands. Overpass mirrors were down or unreachable at the time.

![Moheda centre](moheda-center.svg)

## Findings

| | Centre | Wide |
|---|---|---|
| Buildings | 86 | 698 |
| `building=yes` (no type) | 85 | 687 |
| Levels / height / roof shape / material / colour | 0 / 0 / 0 / 0 / 0 | 2 / 0 / 0 / 0 / 0 |
| Median footprint | 161 m² | 118 m² |
| Median vertices per footprint | 4 | 4 |
| Road ways | 30 | 119 |
| …with surface / maxspeed / sidewalk / lit / width | 7 / 7 / 0 / 0 / 0 | 32 / 45 / 0 / 1 / 0 |
| Tagged point features | 13 | 43 |
| Trees, lamps, benches, signs, fences, hedges, bins | 0 | 0 |

- **Buildings are flat footprints only.** Nearly all are plain rectangles (median 4 vertices). Most were traced in May 2023 in TomTom-organised changesets from Maxar imagery (`#tomtom`). There is no height, roof or material data.
- **The road network is good.** The hierarchy (tertiary / residential / unclassified / footway / path) and names on about half the ways are usable. There is almost nothing about cross-section: no sidewalks, width, lanes or lighting. One street is spelled two ways (`Torpbruksvägen` / `Torpsbruksvägen`).
- **Land use is sparse.** There are a few residential and industrial areas, some forest, the river (Lekarydsån) and the railway. There are no gardens, lawns, hedges or field boundaries.
- **POIs:** station, church, graveyard, supermarket, bakery, restaurant, fuel, school and a handful of others. Good anchors for landmarks.
- **Street-level detail is absent.** There is no street furniture, vegetation or signage at all.

## Conclusions

1. **OSM gives *where*, not *what it looks like*.** Layout, road hierarchy, building positions, river, railway and landmarks come from data. Almost everything in ART_DIRECTION's "sense of place" list (building patterns, street furniture, signage, fences, clutter, vegetation, wear) does not.
2. **Generation rules and authored variation are the core of the project, not polish.** This confirms Architecture Review 01 §12 ("where does authored visual variation enter the pipeline?") as a central architecture question. Experiment B (procedural place believability) should come next.
3. **Building height and roof form must be inferred.** There are two candidates:
   - Rules: footprint size + building type + local style. A ~120 m² detached house in Småland is very likely 1–1.5 storeys with a pitched roof.
   - Laser data: if Lantmäteriet's point cloud is openly available, it could give real heights, roof forms and tree positions.

   The answer changes how much the generator must guess.
4. **Street cross-sections must be derived from road class.** For example: a village tertiary road gets curbs, a sidewalk and lamps at regular spacing, while a residential gravel road gets none. These are art-direction rules, not data.
5. **Data quality is part of openness.** Footprints are simplified and tags are missing. Map authors fixing data upstream in OSM would improve every world built from it. That is a natural bridge between the creator tool and the project's openness, worth keeping in mind; it is not a decision.

## Supplementary data sources (to verify before relying on them)

| Source | What it adds | Licence / access | Verified? |
|---|---|---|---|
| Lantmäteriet terrain model, 1 m grid | Terrain | CC0, per Lantmäteriet's open-data statement | Licence statement found; access path (Geotorget account?) not checked |
| Lantmäteriet building polygons (open since Feb 2025) | Better footprints + building type | OSM wiki says CC BY 4.0; Lantmäteriet's general statement says CC0. **Conflict.** OSM import is blocked pending licence permission | Partly (OSM wiki only; Lantmäteriet pages returned 404) |
| Lantmäteriet laser point cloud | Heights, roof forms, trees | Claimed open in a forum post | **Not verified** |
| Naturvårdsverket NMD land cover | Vegetation/land cover classes | Believed open | **Not verified** (from memory) |

## Licensing implications (not legal advice)

- OSM is ODbL. A world database derived from OSM that is shared publicly is likely subject to share-alike. Rendered images and photographs need attribution. This affects the world/sharing format and should be settled before sharing exists.
- Mixing in CC BY 4.0 data adds attribution requirements; CC0 data adds none.

## Open questions for the user

- Is laser data openly downloadable, and is a Geotorget account acceptable? (Needs a check on Lantmäteriet's site.)
- Is "inferred by rules" an acceptable starting point for building height and roof form, with laser data as a later upgrade?

## Sources

- OSM data: © OpenStreetMap contributors, ODbL, via api.openstreetmap.org
- [Lantmäteriet — elevation model download](https://lantmateriet.se/en/geodata/geodata-products/product-list/elevation-model-download)
- [Lantmäteriet — open data](https://lantmateriet.se/en/geodata/our-products/open-data)
- [OSM wiki — Sweden Building Import](https://wiki.openstreetmap.org/wiki/Import/Catalogue/Sweden_Building_Import) (revision of 11 April 2026)
- [OSM community — Freemap.eu high-resolution hillshading in Sweden](https://community.openstreetmap.org/t/freemap-eu-har-just-nu-hogupplost-hojdskuggning-i-sverige/144014)
