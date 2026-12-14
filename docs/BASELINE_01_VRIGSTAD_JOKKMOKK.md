# Baseline 01 — Vrigstad and Jokkmokk, generated with no hand edits

Date: 2026-12-14. Status: measurement (Experiment). Not a decision; the goal it serves (a generated place needs only ~10–20 % hand work) is proposed, not yet recorded.

**How it was made.** `python3 tools/build_world.py vrigstad` and `jokkmokk` (one `AREAS` line each: the OSM place node's lat/lon; ~1–2 min each), then `tests/review.sh godot <area> <dir>`: nine standard viewpoints (spawn, main street, junction, church, shops, houses, water, edge, rail), summer, 13:00, Mobile renderer on lavapipe. Generator unchanged from Moheda. Pictures are in `docs/baseline-01/<area>/` (960 px).

**What it is not.** I have no ground truth for either town. "Miss" below means "visibly wrong or generic by what I can see in the picture and the data"; whether a house is really that colour is only for someone who knows the place. The 10–20 % figure cannot be measured until you have looked at these sheets and marked what is wrong.

## Result in one paragraph
Both places build with no crash and look like believable Swedish towns in the accepted look: brick and wooden houses, fences and hedges, street lamps, reeds and reflections on the water, wooden clad blocks in Jokkmokk. What fails is **what OSM does not say** (building kind, landmarks) and **road classes Moheda never had**.

## Misses, by category

| # | Miss | Where | Category | Frequency |
|---|---|---|---|---|
| 1 | The generator has no entry for road classes `primary`, `trunk` and `pedestrian` (`RW` in `generator.gd`; error at `_plot`, generator.gd:1194): 146 script errors per build (120 `primary`, 21 `trunk`, 5 `pedestrian`), so plots and fences along those roads are skipped. Every Swedish town has a through road | Vrigstad, Jokkmokk | Rule (generator) | every build |
| 2 | A church is a generic two-storey box with no tower or steep roof (3 churches in Vrigstad, Jokkmokk's too). Moheda's bell towers come from OSM tower nodes; Vrigstad has none (`towers` is empty) | `church` view, both | Rule: no church shape | 2 of 2 places |
| 3 | Large `building=yes` footprints become flat grey two-storey slabs, and they dominate the street views: 5 of 8 views in Vrigstad (131 of 959 footprints are over 300 m², 14 %, against 10 % in Moheda). They are probably barns, workshops, a school, flats. **Suspected, not verified** against the real town | Vrigstad main street, junction, shops, houses, spawn | Rule: building kind from footprint alone | common |
| 4 | Junction view in Vrigstad stands on a very wide asphalt apron; probably the same missing `primary` width as #1, **not verified** | Vrigstad `junction` | Rule | 1 view |
| 5 | Everything that is not a house, road or tree is plain lawn: no gardens, yards, fields or sidewalks between the rows of Jokkmokk's blocks; the long lawns make streets feel wide and empty (the known gap in game/README) | Jokkmokk main street, shops, junction | Missing feature | most views |
| 6 | No landmark reads as itself (church, shops, the Ájtte museum signs aside): the signs on shop fronts only show in some views | both | Hand work, by design | all places |

Positives worth keeping: water and reflections (Vrigstad `water`), brick terraces with fences, hedges and lamps (`houses`), wooden clad blocks in many colours (Jokkmokk), the railway with its overhead line (Jokkmokk `rail`).

**Review-sheet quality.** 2 of 17 views are poor picks, not generator misses: Jokkmokk `water` ends at a house façade and `edge` stands in an industrial yard. `tools/review_views.py` needs a rule that keeps the camera clear of buildings and prefers the view toward the water.

## Not done / not measured
- No winter, no dusk: Jokkmokk at 66.6° N in winter is the real test of that place and has not been rendered.
- Build time and frame cost of both places (Moheda: ~17–20 s, 1.86 M triangles). `world_hash.gd` ran them in 31 s and 23 s; `tests/bench.sh` has no budget for them.
- No hand-work estimate: see above.
- `tests/run_all.sh` and `tests/regression.sh` were not run after adding the places (nothing in the generator changed; the new places add lines to `Areas.ORDER`, which `world_hash.gd` and the start screen read).

## Next (step 3, as proposed)
Fix by frequency × visibility with general rules only: #1 first (crash class, every town), then #3 (read building kind from shape, size, neighbours and land use) and #2 (a generic church), then rebuild Moheda, Vrigstad and Jokkmokk and compare with `world_hash.gd` and a second review sheet.
