# game/ — Somewhere in Godot 4

Status: Prototype (D-005, Active Prototype Development). Features are built and improved here directly; this is not final production architecture, and code may be replaced as we learn. The look (D-002) and engine (D-003) are accepted. The world model, creator layer, persistence and streaming are not, so this code stays concrete and simple. Individual features and systems that are not yet verified keep status Experiment where they are described (e.g. Sälka, D-004; sound; music). The core walking and photography loop is no longer an experiment; individual camera behaviours can still be experimental.

## What it is

Two places (the start screen asks which): Moheda, a small town in Småland, and Sälka, on the Kungsleden trail in Lapland above the tree line (Experiment, issue 1's "fjälltile"). Moheda generated in Godot from OSM data and a terrain model, drawn in the accepted haze look, walkable on PC and iPad.

## Current product focus

The player-facing target is described in docs/PRODUCT_DIRECTION.md: inhabit a believable place, notice something, observe it, compose a photograph and continue or return. The camera is a core interaction. There is no current requirement for missions, scores, collectibles or progression.

When changing this prototype, prioritise features that improve being there, discovering, photographing or returning. Creator tooling remains separate from gameplay.

| File | Role |
|---|---|
| `data/moheda.json` | 2.6 × 2.6 km of OSM data in local metres, plus a 5 m terrain height grid from Lantmäteriet's 1 m ground model. Built by `tools/build_world.py`. Map data © OpenStreetMap contributors, ODbL; heights: Markhöjdmodell grid 1+ © Lantmäteriet, CC-BY-4.0; plus Naturvårdsverket's land cover (NMD 2023 v2.1, 10 m class codes, CC0; "NMD, Naturvårdsverket") |
| `data/salka.json` | The second place: 2.4 × 2.4 km round STF Sälka fjällstuga on Kungsleden (OSM: 8 buildings, the trail, 3 bridges, lakes and streams) with a 6 m height grid from Lantmäteriet's 1 m ground model (laser, 2020; the median of each cell), plus three height rings (30 m from ArcticDEM, 100 m and 200 m from Terrarium) out to 18 km so the mountains carry on, moved 3.5 m onto Lantmäteriet's datum so the seam meets. Land cover from NMD 2018 (2023 has no data in the mountains yet). Markhöjdmodell © Lantmäteriet, CC-BY-4.0; ArcticDEM © Polar Geospatial Center, CC-BY-4.0; NMD, Naturvårdsverket, CC0. Same builder |
| `tools/lantmateriet.py` | Reads Lantmäteriet's Markhöjdmodell grid 1+ (1 m, bare ground from laser scanning, RH2000) from its cloud-optimised GeoTIFFs on dl1.lantmateriet.se without GDAL (range requests, deflate, float predictor, SWEREF99 TM); needs numpy and a Geotorget login that has ordered the product (in the cloud environment: network secrets for api.lantmateriet.se and dl1.lantmateriet.se). Retries the odd 403 the server gives |
| `tools/arcticdem.py` | Reads ArcticDEM's cloud-optimised GeoTIFF from AWS without GDAL (range requests, TIFF LZW, float predictor, EPSG:3413); needs numpy. `build_world.py` shifts it onto the Terrarium datum by the median difference (36.5 m there: ellipsoidal heights) |
| `tools/build_world.py` | Data step, no dependencies: downloads OSM and terrain tiles, writes `data/<area>.json` (`moheda` or `salka`, the table at the top of the file) |
| `world/areas.gd` | The places you can start in (name, sun latitude/longitude, air clearness, which generator): a table, nothing more |
| `world/fjall_generator.gd` | `FjallGenerator extends WorldGenerator`: Sälka above the tree line. Ground coloured by altitude, slope and wet; crags (ridged noise by altitude) on the tile and on two far rings, summer snow in north-facing hollows and on the heights; STF huts (Falu red, white trim); the trail as a worn path (`_path`: each edge wanders on its own, 0.25-1.1 m from a drifting centre line, ragged, lighter where gravelly, stones trodden into it and rocks at its sides; by noise and `_hash`, so nothing else moves) with footbridges and painted cairns; dwarf birch, willow, boulders; duckboards over wet ground, tents, picnic table and info board at camp sites; rock/scree pattern in the world shader (vertex alpha < 1 on GRASS-class ground). No streets, plots, cars or lamps |
| `world/terrain.gd` | The height grid and its shaping: roads levelled (flat across, the ground averaged over 9 m and then over ±15 m along each way (ends kept, so roads meet at one level), verge blended back), water below its banks, the railway on its own bank, underpasses (flat across the road). Shaped cells get a ~2.5 m grid |
| `world/generator.gd` | Builds the world from that data into plain data (triangle lists, instance lists, lamps, footprints, spawn). It knows nothing about rendering |
| `world/street_props.gd` | Street furniture from boxes and bars (letter box, wheelie bin, bike, bench, bus shelter and sign, P sign, speed signs, flagpole, trampoline, playhouse, garden set, woodpile) and name signs (`name_sign`: a board with text in a 5 × 7 pixel font, ÅÄÖ included), local-space triangle lists per part. Placed by `Generator._props` from its own `prng`, so the main random stream (trees, cars) does not move |
| `world/car_models.gd` | Loads the four cars (sedan, estate, hatchback, coupe) from `assets/<type>.car`: Meshy models split into parts by `tools/bake_car.py`, see `docs/MESHY_CARS.md` |
| `world/mesh_kit.gd` | Primitives: box, prism, cylinder, bar, icosphere |
| `menu.gd` | Start screen, pause menu, photo gallery and export |
| `atmosphere.gd` | `Atmosphere`: sun path, the five looks blended by sun height and cloud cover, seasons, the game clock and the weather. Pushes the result to the shader globals, the post pass and the sun light; knows nothing about lamps, windows, the camera or the HUD |
| `viewfinder.gd` | `Viewfinder`: the eyepiece, focus points and the segmented LCD with the light meter. Draws the shared `photo` and `state` dictionaries |
| `photo_camera.gd` | `PhotoCamera`: the lens, focus-point, aperture, shutter and ISO tables; the exposure and lens effects pushed to the shaders (`apply`), the shutter that averages the frames of an exposure (`expose`) and the hand's drift while it is open |
| `snow.gd` + `shaders/snow.gdshader` | Falling snow: a MultiMesh of opaque flake quads that the shader places in a box round the camera (wrapping as it moves), so houses hide them and they have parallax and size by distance. The post pass hazes and palettises them with the scene. Density comes from the season (`Atmosphere.fall`) |
| `swarm.gd` + `shaders/swarm.gdshader` | Midges and mosquitoes (Experiment): a swarm in some 6 m world cells round the camera, specks darting and bobbing at head height, a few round your head when thick; grey specks that glow warm against the sun. `Swarm.amount`: high summer, still, dry, most at dusk and dawn, by latitude (Sälka full, Moheda mostly near water). `audio.gd` adds a synthesised whine |
| `world_view.gd` | `WorldView`: turns the generator's data into meshes, MultiMesh tiles, lamps and window light, and keeps the lamp and window state the shaders need (nearest lamps, lit windows). The layer between the generator and the scene |
| `main.gd` | App shell: low-res viewport, walking and collision, touch, HUD, saving and showing photos, the save file. Being split into modules; walking and the HUD are next in line |
| `shaders/world.gdshader` | Every surface: material detail, seasons, snow, lighting, glass, wet reflections. Car glass (cls 15) shows a cabin behind the pane: a ray in car space against a few boxes and a wheel ring, seat colour per car from the instance colour, and mirrors the sky by fresnel |
| `shaders/post.gdshader` | The look: strokes, sky, haze layers, halos, lamp cones, snowfall, dither, palette |
| `shaders/grain.gdshader` | Upscale + film grain |
| `tests/test_photo_camera.gd` | Headless checks of lens aperture limits, auto/manual exposure and camera focus bodies |
| `tests/test_generator.gd` | Headless self-check of Moheda |
| `tests/test_fjall.gd` | The same for Sälka, plus the sun at 68° N (midnight sun in July, a low noon sun in January) |
| `tests/test_tiles.gd` | Cutting static meshes into tiles keeps every triangle, in a tile as large as it needs |
| `tests/bench.sh` | Frame cost (`main.gd --bench`): objects, draw calls and triangles per frame in both places, against a budget |


## Headless tests

Run the full non-rendering GDScript test suite from the repository root:

```bash
bash game/tests/run_all.sh
```

The runner imports the project first, then executes each test script. It uses the Godot 4.5.2 version configured in GitHub Actions. Screenshot comparisons in `tests/regression.sh` remain separate because they use a rendering path rather than headless logic tests.

## The data

Rebuild from `game/` (downloads OSM from api.openstreetmap.org and terrain tiles from AWS):

```bash
python3 tools/build_world.py > data/moheda.json
python3 tools/build_world.py salka > data/salka.json
```

What OSM has here, and what the generator does with it (2026-12-06):

| OSM | Used for |
|---|---|
| 916 building footprints; type (church, school, industrial…); `building:levels` (3 buildings) | Houses. A shop or service node inside an untyped building makes it `retail`, `pharmacy` etc., which the size rules read as a big building |
| 166 road runs; class; `surface` (48 ways); 4 bridges, 2 tunnels | Road ribbons; surface decides asphalt or gravel, the class decides where it is missing. Bridges get a straight deck with railings. The two tunnels are underpasses below the railway (Växjövägen and a cycle path), lit by ceiling lamps |
| River, stream; water areas | Water sunk below its banks, with a muddy bed |
| Railway; 2 platforms; 12 signals | Railway on its own bank: ballast, rails, sleepers; raised platforms; signal masts beside the track |
| 12 forests | Only used when there is no land cover: NMD decides where the forest is (below) |
| Land use: industrial, parking, park, grave yard, residential | Gravel and asphalt surfaces; tinted grass. Residential has no effect yet |
| 2 bell towers, 1 chimney (20 m) | Klockstaplar and the heating plant's chimney |
| 20 POIs with their names (shops, station, cinema, pharmacy…; ICA is mapped as its building, so it is a point at the footprint's centre) | Building types, and name signs (Experiment, 2026-12-09): a board with the OSM name in a 5 × 7 pixel font on the wall that faces the nearest street, colour by kind (`SIGN_COLS`). Only for a point inside a building or within 4 m of one (25 m for a filling station); the station gets a board on two posts on each platform. No sign: churches, the parcel locker, and points with no building near (Moheda Bio, Olofs handelsbod, Hembygdsgården). Board colours are generic, not the real ones; signs are not lit at night |

OSM has no farmland, trees, street lamps, fences or hedges here, so fields, gardens and street furniture are still generated by rule: street lamps are galvanised grey, houses get a letter box and wheelie bins at the road and sometimes a bike, some gardens a flagpole, trampoline, playhouse, garden set or woodpile, streets 30 and 50 signs, cable cabinets, through streets get benches, Storgatan one bus stop (invented, not in OSM). Storgatan from the junction at `MAIN_FROM` is its own road class (`storgata`, 7.5 m wide, sidewalks, centre line). Parking bays and parked cars exist only inside OSM `amenity=parking` areas (one, at the north-west edge), never along streets. Everything else is grass.

**Tree kinds.** Spruce, broadleaf, birch and pine (`_kind`, `_birches`, `_pines`). Birch and pine are picked by place (`_hash`), not the random stream, and their meshes have their own generators, so adding them moved nothing else. Birch: slim white trunk with dark bands and a black foot, an open crown of 14 small 20-face clumps (840 vertices, fewer than a broadleaf crown), LEAF so it follows the seasons. Pine: grey-brown foot, orange upper trunk, flat dark cushions over the top half, VEG with the spruce. Moheda: about 4,100 birches, 3,500 broadleaf, 3,400 pines, 9,500 spruce (with the horizon ring).

**Stone walls.** Where an arable field (NMD 3) meets forest, clear-cut or pasture (42xx), outside the village (25 m from any house), a gärdesgård of field stones with smaller ones on top (`_stone_walls`): marching squares on the 10 m grid, corners wobbled by `_hash` so the walls meander, whole fields without and gaps in runs. No random-stream draws, so nothing else moved. Moheda: about 9.5 km, 21,000 stones (20-face), drawn within 320 m. A wall blocks the walker like a fence.

**Trees and houses.** A tree shrinks until its crown keeps out of the houses (10 % may reach in) and its trunk stands outside the inner half of every crown near it, and is not planted if that leaves it under 0.55 of full size (`_plant`, `CROWN_R`). So the trees near houses are small and the big ones stand in the open. The test checks that no crown reaches into a house.

**Land cover.** `build_world.py` reads Naturvårdsverket's national land cover (NMD 2023 v2.1, 10 m) for Moheda. The server has no WCS for it, so it takes a WMS picture at the native 10 m and turns the colours back into class codes by the palette in the product's .qml (the picture's colours are a unit or two off; the nearest within 3 per channel wins, and all of Moheda matched). `Generator.cover_at()` gives the class. The ground takes its colour from it where OSM tints nothing: arable field, clear-cut, forest floor, wetland, bushy ground, heath, grassland. Forest classes plant trees, `TREES_PER_CELL` (0.5) per 10 m cell, with the conifer share of the class (`CONIFER`), pine or spruce by `PINE_OF` (tallskog mostly pine), and the broadleaf part mostly birch (`BIRCH_OF`, 60 % except ädellövskog). That is 3.7 km² of forest against OSM's 12 polygons: about 6,500 spruce (with the horizon ring) and 7,600 broadleaf trees, 8.8 M instance triangles against 5.2 M before (a broadleaf crown is 560). If the iPad struggles, lower `TREES_PER_CELL`.

**Terrain.** Lantmäteriet's Markhöjdmodell grid 1+ (1 m, bare ground from laser scanning, CC-BY-4.0; attribution required: "Markhöjdmodell grid 1+ © Lantmäteriet") on a 5 m grid, each point the median of the 25 one-metre pixels round it (the model has odd pixels tens of metres too low; a mean let one make a 25 m pit). It carries the railway bank, road embankments, the river valley, eskers and the slopes, about 70 m of relief. Until 2026-12-09 this was Tilezen Terrarium on a 10 m grid, from a ~30 m surface model. Generation takes about 8 s in the container and the meshes have about 1.29 M triangles (0.90 M on the old 10 m grid); if the iPad struggles, the grid step in `AREAS` goes back to 10 (rebuild the data, then the test counts). The generator:

- Builds the ground mesh on the height grid. `height(x, z)` interpolates on the same triangles, so everything placed with it meets the ground exactly (the test checks this).
- Lays roads on the ground in pieces of 2.5 m, and areas by clipping them to each ground triangle.
- Puts each house's floor at the highest ground under it, with a foundation down to the lowest. Plinths are now geometry instead of a shader trick at y = 0.
- Stands every tree, car, lamp and pole on the ground. The shaders find a lamp's ground as its height minus 5.95 m, for cones and wet reflections.

`terrain.gd` shapes the ground where the map asks for it, and splits those cells into ~2.5 m cells (`Terrain.F` from the grid step) so the shapes read:

- **Water.** OSM draws waterways downstream, so the water level only falls along the river, sitting 0.5 m below the ground and never undercutting the measured ground by more than 1 m. Under the water and out to one fine-cell diagonal past its drawn edge (~3.5 m, ~4.2 m in the fjäll) the ground lies just under the surface (6 cm), so no ground triangle that reaches the water can rise through it and the edge is the water mesh's own clean line; a 2 m stream narrower than a ground cell no longer breaks up. From there the bank climbs over 4 m to the ground averaged over 4 m, and the levels along the line come from the ground averaged across it, so single bumps and pits of the 1 m model neither poke through nor drop the river. Beside a road or the railway the short bank of old keeps their levels. River areas take the river's level; a lake would take its lowest shore. Trees and bushes keep out of the water.
- **Railway.** The ground along the track averaged over ±76 m becomes the formation, a 5.2 m flat strip with slopes of 1:1.5 out to undisturbed ground, so it runs on a bank or in a cutting. Near each underpass the bank rises 1.2 m above the ground with a 1.5 % gradient either side, and the road dips under it (4.5 % for roads, 10 % for paths) to 3.8 / 2.6 m headroom, flat from 3.5 m before the first track to 3.5 m past the last, so there is headroom under every track (the test checks 2.4 m standing room under each deck). The dip follows the road's own line and, past the tunnel way, the roads that carry on straightest from it, so a ramp can bend. Where the cutting is deeper than 1 m, concrete walls hold it at the road's verge; shallower, grass banks (1:1.5) take over. The ground triangles a wall line crosses are cut along it, the inside piece at road level and the outside at the bank, and the wall fills the step, so there are no gaps or slanted faces; `height()` follows the same cut. The deck spans between the walls.
- **Bridges** run straight between the ground at their two ends. Nothing (lamps, cars, weeds) is placed on them. The walker stands on the deck (`walk_height()`: the higher of ground and deck within the railings), so a bridge cannot be walked under.

**Roads and houses.** Road widths are guesses by class (5.5 m for a residential street), and 61 footprints reached 0.2–2.8 m into them; three were crossed by a road's centre line. The generator now:

- Cuts the carriageway out of any house that a car road's centre line runs into, since one of the two is mapped wrong and walking the roads is the game. A house left with under 40 % of itself goes (one did, on Växjövägen by the railway). The test checks that no metre of a car road's centre line lies in a house.
- Narrows the carriageway on a side where a wall stands closer than its half width.
- Gives sidewalks with kerbs to through roads (tertiary, secondary) where there are houses within ~30 m and room for at least 0.6 m. OSM has no sidewalk tags here, so this is a rule. Sidewalks continue over bridges and through the underpasses.
- **Junctions** (`_junctions`, Experiment). Where car roads share a node, each corner between neighbouring arms (20–150°) gets a fillet of carriageway, radius by the smaller road (`CORNER_R`: 4 m residential, 6 m tertiary, 2 m service). A sidewalk follows the corner round to the side road and ends there in a lowered kerb (a crossing), unless a house stands in the corner; then it ends before it. Driveways (service roads and the plots' driveways) and paths do not break a sidewalk: it runs on across them, lowered to 2 cm above the carriageway with 1.2 m ramps. Any other sidewalk end ramps down. The outside of a bend gets a fan, so joints show no notch; on the inside each sidewalk piece ends on the bisector (a mitre), so it does not run on into the next piece's carriageway. Where the sidewalks round both corners of a side street end in lowered kerbs, a zebra crossing (0.5 m stripes, 2.5 m long) joins them across it (22 in Moheda, paved side streets only). A dead end in the village, where no other way of any kind meets it, gets a round turning space (`TURN_R`: 6.5 m residential), shrunk to clear the houses (14 in Moheda); it counts as street. The corners are kept in `street_area`.
- **Nothing stands in the street.** `in_street(q, m)` is true on a carriageway, a sidewalk (where its road may have one), a path or a junction corner, or within m of them. Lamps, benches, signs and cabinets stand behind the sidewalk (`_verge`); props, trees, bushes, plots and industrial fences are kept out with `in_street`; a lamp nudged out of a hedge never steps onto the sidewalk. The plots' driveways count as street too (`drive_grid`): sidewalks are built after the plots (`_walks`) so their kerbs drop at each driveway, and nothing is planted in a driveway, no weeds grow and no plough ridge lies across one. A driveway must be long enough to cross the sidewalk, and does not start at a lamp or in a junction corner. The test checks that no driveway crosses a full-height kerb. Street lamps keep one rhythm along a street across its OSM ways, step up to 6 m along it to get out of the way, and never stand within 12 m of another. Each street corner has a 10 m sight triangle (`SIGHT`): no hedge, fence, bush or spruce in it. The test checks that no post, prop or plant stands in a street.

**Plots.** OSM has no plots or fences here, so rules make them. Every house (25–300 m²) gets a plot: its footprint grown by 9 m, cut halfway towards each neighbouring building, and clear of road and sidewalk verges. It is enclosed all the way round by a picket fence (white, falu red or grey), a hedge or a row of bushes, with an opening for a driveway (gravel or asphalt) past a gable to the nearest car road, or a gate towards the nearest path. Edges two plots share are drawn once. Industrial buildings get an 8 m yard behind a 2.2 m panel fence.

**Industry.** Buildings typed `industrial` are light blue sheet-metal halls with blank walls; the palette gained a two-tone sheet-metal blue for them. OSM does not type the Storgatan works, so `build_world.py` has a short LOCAL list of what OSM lacks. Industrial land and industrial yards get a 2.2 m panel fence (wires cut out of a quad in `world.gdshader`, an ordered dither where finer than a pixel), open where roads, houses, water or track cross.

**Bridges OSM forgot.** A road crossing the river without a bridge tag (one, by the Storgatan works) gets a 16 m bridge cut out of it in `build_world.py`.

**River and weeds.** The river is a dark brown-blue, with slow drifting patches and lighter ripple lines in the same tone (`world.gdshader`, its own palette ramp, without which lit brown water falls on the grass ramp) and a faint sky reflection of its own. **Mirroring (Experiment):** the post pass mirrors the scene in still water (`mirror()` in `post.gdshader`): `world_view.gd` rasterises the water triangles into a height grid (≤ 2048 cells a side, ~0.4 s at start), a pixel whose world position lies within 6 cm of that height is water, and its view ray, bounced off a slowly rippled surface, is marched through the depth buffer in 24 growing steps (8 in the photo mode's blur samples). What it misses, off screen or into the sky, takes the sky's gradient. Dark water is nearly a mirror (72–98 % by angle), browned a little; frozen and snowed over in deep winter it is not. Only what is on screen can be mirrored: a tree just above the frame has no reflection. Reeds stand in 2–5 m clumps along the river and stream edges, half in the water. Weeds grow in clumps of 3–8 tufts at the road edge every 6–18 m, never on a carriageway and not out on the lawns.

**Sun, clock and weather.** The map has north at −z (`build_world.py`). A game clock runs at 20× (an hour in three real minutes); T jumps an hour. Each season has a date (Sommar 5 July, Vinter 20 January …), and `Atmosphere.sun_pos()` gives the sun's height and compass bearing for that date and local clock time at Moheda (NOAA's approximation, summer time from late March to late October); the test checks the noon sun at midsummer (56.4°) and midwinter (9.6°). The five looks are keyed by the sun's height (night below −12°, blue hour −5°, golden hour 4°, midday from 30°) and blended between: numbers and colours mix, and the palette goes over to the next one in a Bayer dither (`pal2`, `pal_w` in `post.gdshader`). Cloud cover (0–1) drifts toward a new target every 20–70 game minutes, the wind turns with it, and overcast takes over the look as cover passes ~0.6; U sets the weather now. Clouds are one deck 1500 m up, two layers drifting at different speeds so shapes change, drawn in the sky and casting soft shadows on the ground along the real sun direction (`cloud()` in both shaders). Clear mornings get a mist. In photo mode J sets the clock to real time ("TID 1:1" on the LCD) until the camera comes down. Screenshots: `--tod=n` picks a moment of the season's day, or `--hour= --cover= --rate=`.

**Overhead line.** The railway is electrified: a mast with a cantilever every ~55 m, on whichever side is free of another track, a road or an underpass; a messenger wire sagging between masts, the contact wire, droppers every ~5 m.

**Photo mode (C).** The prototype camera is a core feature of the game. Individual camera behaviours remain adjustable/experimental. Raising it to the eye shrinks the picture into a 3:2 eyepiece window with a black surround and a segmented LCD strip under it (seven-segment digits and printed icons, the unlit ones faintly visible): shutter, aperture, ISO, A/M, a light meter from −2 to +2 EV in thirds (arrow beyond), AF or the manual distance, and the lens. Fifteen AF points in a 5 × 3 grid; N or right click steps through them, a tap picks the nearest; the chosen one is lit, red while the shutter is open.

Six lenses: 24, 50 and 135 mm clean; an old yellowed 35 mm (yellow cast, strong fringes, soft corners, purple fringing, haze toward the sun, glow); a 58 mm with swirly cat's-eye bokeh and strong glow wide open; a 100 mm with soap-bubble bokeh (bright rims). Glow, swirl and vignetting fade as you stop down two stops; corner softness partly. Aperture f/1.4–22 (from the lens's widest), shutter 1/4000–4 s, ISO 100–3200, aperture priority (the shutter follows the meter) or manual. Each preset has a scene EV (midday 15, golden hour and overcast 12, blue hour 9, night 4) at which the image is graded as correctly exposed; settings away from it brighten or darken the photo in light before the palette snaps it. Depth of field is the real circle of confusion, f²/(N(S−f))·|D−S|/D on a 24 mm high frame, gathered over a disc in `post.gdshader` (capped at 12 px radius); out-of-focus lamps become bokeh discs. ISO adds sensor noise before the palette. Sun ghosts mirrored through the centre. Distortion, fringes, glow, soft corners and vignetting are in `grain.gdshader`. The shutter averages the frames of the exposure (up to 16), so a slow shutter blurs walking and the hand's drift (~8 mrad/s). Photos are saved at 3× in `user://photos/`, shown for 2 s and kept in the gallery (below).

**Menus and saving.** `menu.gd` draws a start screen (Continue, New walk, Gallery, Quit), a pause menu (Esc or the Menu button: Continue, Save, Gallery, To the start screen) and the gallery over the running world; on the start screen the camera turns slowly at the spawn. `main.gd` owns the one save, `user://save.json`: position, preset and camera settings, written on Save, on leaving for the start screen and when the app goes to the background (iPadOS may end it there). The gallery shows `user://photos` newest first; a photo opens large, with older/newer, Export and Delete (press twice). Export downloads on the web, uses the system's save dialog where Godot has one, else copies to the Pictures folder, or, run from the editor without one (Xogot on the iPad), to `photos/` in the project folder, with a `.gdignore` so the editor does not import them. An exported iOS build has none of these: Export then only says where the photos are; to reach them in the Files app, turn on `user_data/accessible_from_files_app` in the iOS export preset. The game starts at blue hour (D-002): 22:45 on the summer day, the sun about −5°; loading a save keeps its weather.

**Performance.** Instances (trees, bushes, fences, weeds, cars) are drawn as one MultiMesh per 128 m tile and kind, so the camera and the sun's shadow map only draw the tiles they see; before this every kind covered the whole map and all ~10 M instance triangles went into every frame and every shadow pass. The static meshes (ground, houses, roads, wires) are cut the same way (`WorldView._tiles`, 2026-12-12): one mesh per class per tile of 256 m, larger where the triangles are larger (a tile is at least ~16 of them across, so the fjäll's far rings get 512-4096 m tiles and not thousands); before, each class was one mesh over the whole map, and all of the ground went into every frame and the shadow pass wherever you looked. Measured with `tests/bench.sh` (largest of 8 headings at the spawn, midday): Moheda 6.30 M → 3.02 M triangles a frame (shadow pass 2.2 M → 0.3 M) for 1706 → 2063 draw calls; Sälka 1.33 M → 0.35 M triangles for 106 → 298 draw calls. lavapipe's frame time fell about 30 % (Moheda) and 35 % (Sälka); not yet measured on the iPad. The picture is the same: Sälka identical in the Mobile renderer, Moheda's 12 regression views identical but for 0-84 pixels where faces in one plane are now drawn in another order. Bushes are 20-face blobs (80 triangles), picket fences flat boards (34), and the small things stop at a distance: weeds 160 m, pickets and bushes 220 m, hedges 320 m. Only the panel fence's shader variant contains a `discard` (`#define CUTOUT`, made in `main.gd`): a discard in a shader turns off hidden-surface removal on Apple GPUs for everything drawn with it.

**Collision.** Houses (`solids`) and parked cars, benches and the like (`obstacles`, boxes) block the walker, and so does everything in `walls`: lines with a radius for picket and panel fences, hedges and bridge railings, points with a radius for trees (spruce by their low branches), bushes, boulders over 0.6 m, lamps, poles, masts, signs, letter boxes, bins, bikes, garden sets, tents, cairns, bell towers and the chimney. `WorldView` sorts them into 4 m cells, so `blocked()` in `main.gd` only tests the few near the walker. `_clear_ways()` drops any wall within 0.3 m of a road or path centre line, so every way stays walkable (the tests check it); a bush that overhangs a path can be walked through. It is all 2D: nothing can be stepped over, ducked under or climbed. Moving traffic does not block.

**Window light.** At blue hour and night, lit ground-floor windows throw a warm fan of light on the ground in front of them, fading over ~4 m. The 32 nearest to the camera are lit in `world.gdshader`, the way the Mobile lamps are, because the post pass draws over any additive mesh.

**Windows and rooms (Experiment).** Three in four ground-floor windows (by `_hash`) are real holes through the façade: a 15 cm reveal, a floor and a ceiling on the ground floor, and one thing per window: a pot plant on the sill, a sofa, a kitchen table or a bookcase (`_furnish`). Nine in ten of them have side curtains drawn back inside the glass, four in ten of those also a valance (gardinkappa), so you still see in (INTERIOR with alpha .5: folds in the shader). The sun reaches in through the engine's shadow map, so it lays the window and its bars on the floor; the room's ambient is the outdoor one. The room walls are the façade's own back faces: façade quads are wound outward and carry vertex alpha 2 % down, and `world.gdshader` draws their back face in the room colour (an inner lining cost ~150k triangles). Upper floors and the other ground-floor windows have curtains or blinds drawn (glass colour from `CURTAINS`, vertical folds in the shader) and no hole, which keeps the cost at about +450k triangles (2.09M against 1.64M); a lit one glows in its curtain's colour. The glass is a screen-door dither in its own shader variant (`GLASS`, like the fence's `CUTOUT`): a blended pane is lost under the post quad, which draws from a copy of the screen taken before the transparent pass. Straight on you see into the room; toward a grazing angle the sky takes over. The glass casts no shadow.

## Where it came from

The generator is a port of experiment 04's JavaScript generator, with the same rules and random sequence. On 04's data it matched 04's scene exactly (713 lamps, 559 buildings, 123 parked cars). With the larger data set and terrain the world now differs from 04 and 08, and the test pins the new counts: 623 lamps (none where it would stand in a street), 915 buildings. The showcase lamp and lit sedan that 04 put in the first view are gone: they stood in the road.

Generation takes about 2.5 s on this container's CPU (0.6 s on 04's data, 1.5 s before the shaping); the meshes have about 590 000 triangles plus instances, mostly ground, roads and railway. The 1.5 s version ran well on the user's iPad Air M4; this one is untested there.

The rendering is experiment 08's: Mobile renderer by default, with shader lamps. Forward+ uses engine spot lights instead.

## Run

- **PC:** open `game/project.godot` in Godot 4.5+ and press F5.
- **iPad:** open the `game` folder in Xogot.

The controls are as in 04, with touch on tablets: the left half walks, the right half looks, and buttons along the bottom replace the keys.

Self-check:

```bash
godot --headless --path game -s tests/test_generator.gd
```

Screenshot regression, for refactors that must not change what is drawn. It renders 12 views (looks, seasons, photo mode, the pause menu, two real exposures) and requires them to match a baseline byte for byte. Render the baseline first, from the code before the change:

```bash
game/tests/regression.sh godot /tmp/before
game/tests/regression.sh godot /tmp/after /tmp/before
```

It runs through OpenGL (Xvfb when there is no display), so the sky is not drawn; the sun, light, palettes, viewfinder, menus and photos are covered, the Mobile renderer is not.

Frame cost, after a change that adds things to the world or changes how it is drawn:

```bash
game/tests/bench.sh godot
```

It looks round in 8 headings at each place's spawn in the Mobile renderer (on /opt/lavapipe's Vulkan driver in the container) and prints, per heading, the objects, draw calls and triangles of the view and of the sun's shadow, and the render times. The counts are the same on every machine and run, so they are what to compare; it fails when a place goes over its budget in the script (about 25 % over the 2026-12-12 build: an alarm to look and decide, not what the iPad can take, which is still unknown). The milliseconds compare only on one machine; lavapipe draws on the CPU, hundreds of times slower than the iPad. `--bench` also takes `--at=x,z,heading` and the other screenshot arguments. Whether it can be run on the iPad (Xogot passing `--bench`) has not been tried.

## Next

Shape the style by changing rules here, and record what proves right in docs/ART_DIRECTION.md.

Known gaps:

- Generic surface patterns.
- The rail and water shapes are still rules on top of the measured ground; with the 1 m model underneath they may no longer be needed.
- Fields are a ground colour only: no crops, furrows or field edges yet.
- Fixed random seed.
- The web export (Compatibility) does not work yet. See D-003.

- **House variants and details.** About 30 % of the one-storey gabled footprints (60 m² and up) become "mexitegel": yellow brick, brown frames and panels under the windows, a flat roof slab with a brown fascia. They are picked by a hash of the position (`_hash`), not the random stream, and only where the stream already decided on one floor, so nothing else moves. All gabled houses get barge boards and an entrance canopy with steps; a carport sits at one end of a fifth of them and of most mexitegel houses, where there is room.
- **More types, same hash.** Long thin one-floor-or-two footprints (area 110+, length over 2.2 x width) become terraces: one colour per unit, party-wall ribs and a door with a canopy for each. Of the remaining one-storey houses 25 % are brown 70s boxes (stained boards, mono-pitch roof, cream trim) and 20 % of the rest get a gable dormer ("frontespis") on the door side.
- **The older wooden house, same hash.** Gabled board-clad houses that are none of the types above vary by place: horizontal boards on 45 % (10 % of the red ones; vertex alpha .5 on WOOD, the shader draws lapped boards), window frames and door surround in green, blue or brown on 35 % of the non-red ones (`fc.frame`), the roof red tile, black tile or sheet metal in black, red or grey (vertex alpha .5 on ROOF: standing seams), and on 45 % a farstukvist, a small gable roof on the entrance canopy.
- **Snow banks.** `Generator._snowbanks` builds plough ridges along both edges of the streets and round the OSM parking area (class `SNOWBANK`, 16). They are always in the mesh, about 170 000 triangles; `world.gdshader` sinks them under the ground by `g_snow`, so they only show in winter (low at first snow, full in winter).

**Land cover on the fjäll.** Sälka reads NMD too, but 2023 has no data there, so `build_world.py` falls back to NMD 2018 and turns its few open-land classes into 2023 codes (wetland 200, bare ground 411, vegetated open ground 420). `FjallGenerator` takes wet ground from NMD's wetland instead of the noise (the ground colour and the duckboards follow it), boulder fields and bare gravel from 411, snowfields and glaciers from 412/413 where there are any, and scales the scrub by class (`_scrub_share`). The tile's measured 1 m ground keeps its own shapes: `_sharpen()`'s crags now only go on the rings. NMD's separate low mountain birch layer (2018) shows birch forest only down the valleys to the north-east and south-east, out in the rings, which draw no trees; none inside the tile.

**Seasons on the fjäll.** `Atmosphere.day_of()` shifts each season's day by `dn` where the area is a fjäll (autumn about 3 weeks earlier, snow melt about 7 weeks later), and `fgrass/fgm/fsnow` give the heath its own look (red-brown dwarf birch in autumn, more snow in spring). Moheda is unchanged.

**Walking and camera bodies.** `walker.gd` holds the movement (inertia, one speed on the diagonal, slower uphill/backwards/sideways, step sway; Ctrl crouches, Alt lies down; the eye height eases between stances). In photo mode Tab swaps the camera body (`photo.body`): body 1 is manual focus only, with a split-prism screen (the halves of the centre circle slide apart out of focus, a microprism collar shatters the image; drawn in `post.gdshader` and switched off while the shutter is open, so it is not in the photo) and dust and fibres on the finder glass (`viewfinder.gd`). The prism offset is the signed blur scaled up 16×, since the blur itself is only about a pixel at the low render resolution.

**Sound (Experiment).** `audio.gd` synthesises everything in code, no files: wind (noise through one-pole filters; strength from the area and the cloud cover, gusting), running water near water, footsteps by surface (`ground_kind()` in the generators: grass, gravel, boards, snow, rock, road; a crouch is softer, lying is cloth), a few birds by day, the shutter (mirror and curtain, closing click after a slow exposure), a click on the camera's controls and a ratchet while the focus ring turns. `tests/test_audio.gd` checks the samples; how it sounds has not been heard by me. Recorded loops would replace `_wind`, `_water` and `_step_sample` one for one.

**Sound, recordings.** The synthesised wind, water and steps sounded wrong, so `audio.gd` now plays CC0 recordings from OpenGameArt (`assets/audio/`, credits in `CREDITS.md`): two wind loops (a low rumble and an airy layer that only comes up in strong wind), a river loop, step clips per surface, bird clips and a shutter. Only the shutter's closing click and the control ticks are still synthesised. The recordings are generic (a park river, Corsican snow), not Swedish fjäll; better matches would be a later swap of the files.

**Music (Experiment).** `music.gd` makes sparse, generative plink-plonk: plucked notes from a pentatonic scale (minor and slow on the fjäll, major and a little quicker in Moheda), a soft bass now and then, an occasional echo, on its own reverb bus; different every session. The key `.` (or the Musik button) switches it on and off; it ducks in photo mode. Notes are synthesised the first time they are played. I have not heard it.

**Update.** The music now builds a motif that rises to a peak and falls back (settling on the root or fifth), plays it, repeats it varied, answers it higher and takes a breath, over a slow bass and arpeggio (A F C G on the fjäll, C A F G in Moheda); a new motif every eight bars. The trail sounds are dull, heavy-boot clips, with a kicked stone now and then. `cam.far` is 30 000 m on the fjäll (the far rings reach 25 km); Moheda keeps 1 800 m.

Version: `VERSION` in `menu.gd` is shown on the start screen. Bump it with every push to `main`.

Traffic (Moheda only, `traffic.gd`): up to 8 cars drive the OSM car roads on the right, slow for corners, keep their distance, give way at junctions and steer round parked cars. They use the parked cars' models and shaders; at dusk they get lit lamps, a white cone of light ahead (`HP`/`HD` in `world.gdshader`, fed by `WorldView.dyn_beams`). Sound: one 3D player per car (`assets/audio/car.ogg`, CC0 engine + synthesised road noise). Test: `tests/test_traffic.gd`. At a junction a car gives way to one just through it and to one nearer to it from another street. Not built: one-way streets, traffic on the fjäll, driving yourself.
