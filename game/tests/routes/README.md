# Walk replays (#63)

Short walks replayed through the game's own input path: `main.gd` feeds each segment to the walker as if keys were held, through the same slope sampling, `Walker.step` and axis-by-axis `world.blocked` as a player; camera keys go through `act()`. Nothing teleports between samples. `route.gd` records the path and reports the first failure: **stuck** (input held, under 0.15 m of progress in a second; a segment with no input is a deliberate stop), **step** (ground height changed more than `expect.max_dy` in one frame), **missed** (a `through` waypoint not reached in order), or **start** (the start is inside something).

## Fixtures

| File | Where | What it checks |
|---|---|---|
| `moheda_kerb_east.json`, `moheda_kerb_west.json` | Storgatan at z 148, x 71 ↔ 88 | Crossing the street and its pavements both ways; raising the camera and going 24 → 135 mm at the kerb |
| `moheda_underpass_west.json`, `moheda_underpass_east.json` | Cycleway tunnel under the railway, x 241 ↔ 196 at z ~273 | Walking through the tunnel both ways (waypoints at its two mouths, 235.5 and 211.0) |
| `salka_seam_north.json`, `salka_seam_south.json` | x 20, z −1170 ↔ −1235 | Crossing the seam between Sälka's tile and the next one (z −1200) both ways, then a slow 10°/s turn (#45, #53) |
| `moheda_into_wall.json` | From Storgatan (83, 148) east into the house at x 91.5 | Deliberately blocked: must report *stuck* in its segment |

A fixture: `name`, `note`, `area`, `hour`, `season`, `cover`, `at` [x, z, heading° (0 north, 90 east)], optional `stance`, `segments` [{`name`, `secs`, `f` (forward −1..1), `s` (right −1..1), `turn` (°/s, clockwise), `keys` (pressed on entering, e.g. `"C"`, `"O"`; `"Lens 135"` picks that focal length in the lens menu `O` opened)}], `through` [[x, z, radius], …] and `expect` {`max_dy`, or `fail` and `seg` for a fixture that must fail}.

## Commands

- Correctness, fixed 1/60 s steps, the same every run: `godot --headless --path game -- --route=res://tests/routes/<file>.json [--trace=<path>]`. Prints one `ROUTE {…}` line (pass, first failure with segment, time, position and heading, largest step, waypoints, frame times by segment, backend and build) and exits 0 if the fixture passed. The whole trace (one row a frame: t, frame ms before clipping, x, z, ground y, heading, segment) and the key events go to `--trace` (default `user://route_<name>.json`). `tests/test_routes.gd` (in `run_all.sh`) runs every fixture twice and checks both runs end in the same place.
- Timing, real frame time: add `--realtime` and run in the Mobile renderer on a display: `godot --path game --rendering-method mobile -- --route=res://tests/routes/<file>.json --realtime`. Headless frame times say nothing about a device's frame cost (#11).

Not yet: running a route on the iPad without command-line arguments (Xogot), more places (Vrigstad bridge, Jokkmokk shop fronts) until these have caught more.

## Found so far

- **Kerbs are not in the walking height** (2026-12-15): crossing Storgatan, the ground under the walker changes by at most 1 mm, though the generator builds 16 cm kerbs (`KERB_H`). `walk_height` adds only bridge decks to the terrain, so the eye does not step up onto a pavement. Not a fault of the route; whether to change it is a separate decision.
