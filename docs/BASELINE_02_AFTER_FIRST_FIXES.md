# Baseline 02 — Vrigstad and Jokkmokk after the first fixes

Date: 2026-12-14. Status: measurement (Experiment). Same nine viewpoints as [Baseline 01](BASELINE_01_VRIGSTAD_JOKKMOKK.md), same data files, no hand edits. Pictures: `docs/baseline-02/<area>/` (960 px). Moheda and Sälka were not re-rendered; their hashes and all tests (`tests/run_all.sh`) pass.

## What changed since Baseline 01

| # | Miss (Baseline 01) | Now |
|---|---|---|
| 1 | `primary`/`trunk`/`pedestrian` had no road class, 146 script errors per build | **Fixed.** `CLASS_AS` maps them to existing classes before building; 0 errors. Jokkmokk's main street now has plots, fences and sidewalks (`baseline-02/jokkmokk/main_street`) |
| 2 | Churches were two-storey boxes | **Fixed by rule.** A church gets a blank wall band, a gable roof over its footprint and, with no OSM `bell_tower` within 60 m, a square tower with a spire at the west end (`baseline-02/vrigstad/church`). Moheda's klockstapel is kept |
| 3 | Large `building=yes` footprints are grey slabs | **Open.** A footprint-only rule moved Moheda's random stream and gave no visible gain, so it was reverted. The slabs still dominate Vrigstad's `spawn`, `main_street`, `junction` and `shops`. Needs facts about what they really are |
| 4 | Wide asphalt apron at Vrigstad's junction | Not re-checked beyond the picture: still wide (`baseline-02/vrigstad/junction`) |
| 5 | Everything else is lawn | **Partly.** Big buildings now get trees and bushes along their walls, and open ground near buildings gets scattered trees (`_vegetation`, by `_hash`). Visible but small in the views checked (Vrigstad `spawn`); no gardens, yards or paths yet |
| 6 | Landmarks | By design hand work |
| — | Bridges sank below the road, were flat | **Fixed.** Ends are held at the road's level on a 24 m embankment, the deck arches 0.2–0.8 m, edges are 0.9 m deep with a soffit (`Terrain._bridges`, `Generator._deck`). Vrigstad's Jönköpingsvägen bridge: road 4.3 m → deck crest 5.06 m → 4.24 m, was 4.7 → 2.3 → 4.7. Not looked at: Sälka's fjäll bridges, footbridges |
| — | "The road in Vrigstad is too uneven" | **Measured, no fault found** (`tests/road_probe.gd`, `tests/verge_probe.gd`): mean deviation of the centre line from its 12 m average 2.0 cm (Moheda 2.2); the ground beside the road differs by a median 0.13 m (Moheda 0.15). The bridge dip was the likely cause |

## Still wrong in the new sheets
- Jokkmokk `water` still ends at a façade. A line-of-sight rule in `review_views.py` did not change the render (same picture from another position), so the cause is not understood; it was reverted. It is a sheet problem, not a generator miss.
- Sidewalks end abruptly with a kerb block on Vrigstad's `main_street`.
- Grey slabs (#3) and the lawn gap (#5), as above.

## Not measured
Winter and dusk in Jokkmokk; build time and frame cost of the new places (no `bench.sh` budget); iPad; the share of hand work (needs the user's marks on these sheets).

## Next
#3 needs the user to say what Vrigstad's big grey buildings really are (school, flats, barns, workshops); then a rule from footprint, neighbours and land use that does not touch the random stream. Then #5, then winter/dusk Jokkmokk and the bench budgets.
