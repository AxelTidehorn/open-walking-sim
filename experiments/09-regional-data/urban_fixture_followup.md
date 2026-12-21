# Actual building-data fixtures and appearance code lists

2026-12-21. Research only; #128 depends on #71/#49 and a narrow approved #120 fixture. No game files changed and no new place generated. No AI/API calls needed by either local importer. PC remains target. This round validates actual data and an import seam, not a city renderer.

## 1. Swedish proof: 3CIM 2.0 Malmö

The [3CIM 2.0 repository](https://github.com/3CIM/3CIM2.0) is published under CC0-1.0 by the Stockholm/Göteborg/Malmö/Lund University project. [Project report and links](https://www.smartbuilt.se/aktuellt/nyheter/2025/en-tvilling-som-loser-samhallsutmaningar-resultat-fran-3cim/); data described in [Olsson et al., 2025](https://www.mdpi.com/2220-9964/14/9/328). The repository readme states that its public contents are CC0. Test files are not assumed to be complete current coverage of any city. The public [Malmö test archive](https://github.com/3CIM/3CIM2.0/blob/main/testdata/Malmo_testdata_IJGI_2025.zip) was actually downloaded, checked against the Git tree blob, and processed locally.

| Pinned source | Value |
|---|---|
| Git blob SHA-1 | ebd458b2c680b017ccff838079b590ee7cbd928e |
| File SHA-256 | 9888dc51aadf45b96ff43c505bb198abfa24a81d64658507039725671846d155 |
| Raw ZIP | 7,127,888 bytes |
| Single CityGML member | 50,679,407 bytes |
| Horizontal CRS/dimension declared | EPSG:3008 / 3D tuple |
| Vertical reference | not independently verified; no absolute elevation imported |
| Licence | CC0-1.0 (repository/public files); keep attribution anyway |

Actual CityGML feature counts:

| Class | Count | Interpretation |
|---|---:|---|
| Building | 517 | 513 existing and 4 planned |
| PlantCover | 2309 | area objects, not individual plants |
| SolitaryVegetationObject | 1948 | mapped individual vegetation objects |
| LandCover | 1505 | cover objects, not plots or buildings |
| Road | 789 | road feature objects, not 789 distinct named streets |
| LandCoverClosureSurface | 517 | model closure objects, not additional buildings |
| CityFurniture | 68 | object count, not verified furniture-type distribution |
| WaterBody | 21 | mapped objects |

513 existing buildings have a declared LoD3 solid; 4 planned buildings have a declared LoD2 solid. Existing semantic surfaces: 10,744 WallSurface, 6,282 RoofSurface, 513 GroundSurface. No typed Window/Door objects found in these buildings. LoD3 label alone does not establish explicit window/door geometry. The published file's 3CIM appearance code fields and colour fields are **all absent** (0 of 513 populated). Thus the schema offers the fields, but the test dataset cannot provide actual cladding or colour for each building. Don't invent them.

`malmo_preview.py` extracts envelope descriptors from explicit semantic roof/ground surfaces, never from linked solid triangles. It excludes planned and unknown-status buildings, and rejects one existing building with a missing LoD3 roof surface rather than silently computing a lower envelope. Result: 512 derived buildings; roof top minus minimum ground Z ranges 1.576–47.394 in source coordinate Z units (EPSG:3008 is horizontal metre CRS; vertical datum and units not independently confirmed). 417 have at least one roof polygon above an experimental 5-degree slope threshold; 88 are horizontal-like, 7 unknown because nine polygons were degenerate/nonplanar for this classifier. This is not a classification of gable/hipped roofs or verified eave heights. Low roof surface is not necessarily eave; roof top is not necessarily longest ridge. No existing ground hole was found in the processed semantic surfaces (not proof that there are no courtyards).

Outputs:
- `malmo_envelopes_preview.json`: actual derived CC0 data, stable source GML IDs, relative Z descriptors and coarse roof-slope hint only; no coordinates, actual meshes, personal data, colours or fabricated fields. No game map IDs or actual footprints joined. Manifest includes digest, release link/date, licence, source CRS and uncertainty. All rows research-only, not production-approved.
- Full descriptor pack **105,821 bytes**, or **16,903 bytes gzip** (Python stdlib, mtime=0) compared to 7,127,888 bytes original ZIP. Reduction is intentional loss of geometry/semantics, not lossless compression. It covers only a tiny component of this archive, not all urban objects.
- Byte-identical output on repeat run, checked by cmp. Source archive retained outside the repository. No online fetch code or automatic archive loading at runtime.

Reproduce by independently obtaining the exact pinned archive, then:
```sh
cd experiments/09-regional-data
python3 malmo_preview.py /path/to/Malmo_testdata_IJGI_2025.zip --output /tmp/malmo-preview.json
cmp malmo_envelopes_preview.json /tmp/malmo-preview.json
python3 -m unittest discover
```
Output refuses overwrite. ZIP bytes checked before opening; one exact regular member, constrained compressed size, decompressed size and ratio. No path extraction/symlinks. UTF-8 only; forbid DTD and entities before parsing, no schema fetch, XInclude or XLink follow; depth, object, ring, coordinate and total reference limits; known CRS and dimensions. This is a fixed-archive research reader, not an unrestricted production importer. It has not been fuzzed or validated as a complete XML geometry validator. No area/centroid matching, projection or triangulation attempted.

## 2. Swedish visual code-list compiler

3CIM publishes building appearance fields on BuildingPart in its [CityGML ADE schema](https://github.com/3CIM/3CIM2.0/blob/main/CityGML-3CIM.xsd), and five [official code-list dictionaries](https://github.com/3CIM/3CIM2.0/tree/main/kodlistor/Building). The values are surprisingly close to Somewheres planned data-driven recipe design. `3cim_codes.json` contains 28 independently mapped source values, pinning each original blob and the schema blob. These are allowed source values, not sampled prevalence:

- Facade and facade base separately: brick, stucco, wood, metal, concrete. Do not equate stucco with every type of plaster.
- Roof: sheet metal, unspecified roof tiles, shingle, green roof, bitumen. Tile material is not distinguished by the code.
- Architectural style: contemporary, classicism, functionalism, traditional, glass facade, ribbon windows. The last two are envelope cues, not eras; do not infer a year.
- Parametric module sequence type: warehouse, skyscraper, service building, residential with/without shop, office with/without shop. These are recipe candidates, not an instruction to place a shop where data is missing.
- Schema includes facade, base, roof and window-frame colour; no conversion/palette matching implemented until an actual representation and coverage are checked.

`appearance_preview.py` turns exactly the five normalized source fields into candidate tokens with per-field source code and SHA. Same code number can mean different things in each dictionary, so it must be scoped by field. Unknowns (including missing and unsupported colour) do not turn into facts, wrong country/release rejected. The demonstration uses **synthetic input codes from the real dictionaries**. No actual Malmö building receives these materials: the acquired dataset has none of the nine appearance fields populated. No exact colours or assets imported; palette and recipe generation remain in game's code.

## 3. Second source and a real semantic conflict

The [Özge Tufan thesis](https://3d.bk.tudelft.nl/ken/files/22_ozge.pdf), TU Delft, and [public research example](https://github.com/ozgetufan/cjenergy/blob/master/data/input_data_5_bdg.json) describe five sample buildings in Rijssen-Holten (NL). Actual input was fetched using GitHub, 96-ish KiB, SHA-256 61b4907bfb622c577f43d19a75b7755f7ec398baf04916fa93f16c40516dc4bb, Git blob 5e61d87be4c7395e5c9ef18cec86524ca9e3de99. This is **not** a direct 3DBAG extract; its exact reuse license and CRS metadata were not verified. No raw file or row-level derived data in this repository; aggregate diagnostic only. Direct 3DBAG API request timed out. [Official API](https://docs.3dbag.nl/en/delivery/webservices/) and [licence](https://docs.3dbag.nl/en/copyright/) state CC BY 4.0 for their own data (required credit © 3DBAG by tudelft3d and 3DGI), which cannot automatically be applied to this third-party example.

`urban_preview.py` checks a pinned, bounded CityJSON 1.1/2.0 input, supports explicit semantics and a narrow MultiSurface/CompositeSurface or single-shell Solid path; rejects ambiguous parts or geometry rather than guess. Geometry extents, slope, reported height, reported floor/year/roof category and confidence flags stay separate. No topology/solids validation or geometry join, no reconstruction, no source metadata inferred.

On actual five objects: 5/5 parse; 5/5 lack verifiable metric CRS; 5/5 have a source measuredHeight that differs from roof maximum minus ground minimum using this diagnostic tolerance (0.5 or 10% of extent, whichever larger). Geometric Z extents 2.605–9.080 in source units, difference 14.373–15.738. This may indicate mismatch in elevation semantics, dataset version, definition or data quality, not proof which value is correct; even thesis table calls the source field height. Four sloping-present and one horizontal-like roof. Floor/year/roof class reported for all five; facade colours and material absent. **Do not overwrite map height** from conflicting or unlocated data.

3DBAG native semantics underscore the issue: current [field definitions](https://docs.3dbag.nl/en/schema/attributes/) specify roof elevation over NAP for b3_h_max (etc.) and ground elevation b3_h_maaiveld; subtract only when compatible epoch/datum/units. slanted indicates at least one sloping surface, not gable. b3_bouwlagen is an estimate, not surveyed floor count; quality indicator, point-cloud coverage and reconstruction fallback must accompany each use. Never silently alias older names to current ones.

## 4. Further lead: Estonia, including small places

[Estonian Geo3D](https://geoportaal.maaruum.ee/eng/spatial-data/geo3d/3d-data-p836.html) has nationwide LoD1 and LoD2 building datasets from laser scanning and topographic footprints with building types and linked national registry IDs. [Download page](https://geoportaal.maaruum.ee/eng/spatial-data/geo3d/download-3d-data-p837.html) lists 856,360 building objects, with countrywide CityGML 321.4 MB and municipal slices such as Keila 1.4 MB/3,140 objects (reported metadata, not our measurements). Source requires origin and extraction date under its open-data terms; verify exact terms before import. Some LoD1 models use highest roof elevation for flat top, not actual flat roofs. The [ADS interface manual](https://geoportaal.maaamet.ee/docs/aadress/ADS_interfacing_manual.pdf) differentiates rounded eave height hooneKorgusR derived relative to terrain. This is valuable for both Tallinn and small towns. No downloaded records or activation. No personal/address records required.

## 5. Next integration slice

Keep issue #128 after existing gates. Use Malmö descriptors as first technical test, but require a bounded map sample with licence-manifest and stable crosswalk (IDs in different datasets aren't interchangeable); alignment requires confirmed horizontal axis order/transform, vertical datum/units and epoch. Preserve footprint vs roofprint, courtyard holes and building parts, exclude planned. Measure explicit match rate/ambiguity and do not silently use nearest neighbour. Use only a source field that corresponds to a verified map object; conflicting explicit map facts stay authoritative until reviewed. The actual pack just proves we can extract a compact, reproducible representation from raw source data. Shape details such as roof silhouette, openings/trims and palette require renderer integration and screenshot comparisons; no game performance claims. Use existing batching and PC profiling, not an independent city renderer.
