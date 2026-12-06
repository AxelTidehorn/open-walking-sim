# Experiment 04 — Haze look (style of reference 0368)

Status: Experiment. Throwaway; not production code and not an engine choice. Its look is the accepted working visual direction (docs/DECISIONS.md D-002).

Question: can the *drawing style* of IMG_0368 (art/moodboard/REFERENCES.md) carry Moheda in every light, not only at night? The user asked for the style, not the circumstances (night, car, wet road).

## What is taken from 0368

| Trait in 0368 | How 04 does it |
|---|---|
| Muted, harmonious palette with few colours, little dither | Every pixel snaps to a 23–30 colour palette per time of day, built from hand-picked ramps. No dither by default (B adds a light one) |
| Depth from layered haze | Distance fog quantised into 6 flat layers, so distance reads as stage flats. Toward the sun the haze takes the sun's colour |
| Stepped round halos around light | Sun and lamps get round halos drawn over everything when the source is visible; the palette turns the falloff into rings. Distant lamps become soft dots |
| Dusty light cones | Analytic volumetric cones under lamps; sun shafts by marching the shadow map along the view ray, plus screen-space shafts from the sky mask, banded like the palette (iteration 3, strongest at golden hour) |
| Grain (user preference, not in 0368) | Animated film grain at screen resolution, added after the palette snap so pixels stay clean. G: off, light (default), medium |
| Horizontal strokes on sky and ground | Runs of each row shift a pixel left or right, like pushed paint. Clouds are streaked horizontally |
| Pixel texture on every surface | **Iteration 2** (user: "too little detail, hard to see it's the same style"). Surface detail is computed in the lighting pass from world position, per material class: board cladding with plinth, brick courses, plaster stains, roof rows, grass in tufts with flowers, asphalt patches and hairline cracks, gravel speckle, foliage in lit and dark clumps. Each pattern fades out once it is smaller than ~1.5 pixels, so it does not crawl. New geometry: window frames, cross bars and sills, doors, brick chimneys, spruces in five tiers, leafy trees and bushes made of clumps |
| Bright silhouette edges | The top edge of every silhouette against something far away catches the sky colour |
| Reflections smeared vertically | Lamp reflections on asphalt and water as broken vertical streaks (strength per preset) |

## Iteration 4: more controlled (2026-12-06)

The user chose to explore 04 further, but "more controlled, keep it inside the surfaces, it gets a bit too fuzzy". Changes:

- **Strokes stay inside their surface.** A pixel only shifts sideways when the neighbour is the same material at about the same distance (within 3 %). Silhouettes, windows (frames and cross bars now read), corners and eaves stay crisp, and the strokes show only within surfaces.
- **No dither in light.** Sun shafts and the volumetric march use fixed bands instead of Bayer dither.
- **Tighter sun.**
  - The sun halo shrank from 0.3 to 0.2 of screen height, with a hard core.
  - Sky glow and cloud tinting are confined close to the sun.
  - Screen-space shafts only take sky within 0.22 of the sun and fade by 0.6.
  - The volumetric phase is narrower.

## Cars (2026-12-06)

The user asked for a Volvo 240 and something else from the 90s/00s. Three generic low-poly shapes, built from boxes and prisms with no badges: a boxy 80s sedan in the spirit of the 240, a 90s estate and a 00s hatchback. Paint colours are period-typical.

**Iteration 2: closer to the car in 0368** (user: "more detail and more car-like"). Every type is now dressed with the parts that make 0368's sedan read as a car:

- Wheels stand proud of the body inside dark wheel wells, with silver hubcaps.
- Thin pillars, a bright belt line under the glass, drip rails and a side trim strip (the bright outlines in 0368).
- Door seams, door handles, mirrors and number plates.
- A shoulder crease that catches light.
- The sedan gets chrome bumpers, a chrome grille and square lamps in chrome bezels. The estate gets black bumpers and roof rails.

Placement:

- **The 0368 car.** A dark blue sedan stands askew under a street lamp about 16 m ahead of the spawn point, with its tail lamps on at blue hour and night. That lamp is added by hand for this showcase and does not come from the lamp placement rule.
- **Near the spawn point** stands an estate.
- **The others** park at a low random rate along residential, tertiary, living-street and service roads, either kerbside or nose-in on a driveway.
- Cars block walking (a rotated-rectangle test).

Palette changes for the cars:

- The palette grew from 32 to 36 colours.
- Blue hour and night get a car-blue ramp and a red for the tail lamps.
- Night also gets a warm dark grey, so glass and tyres under sodium light do not snap to the red or green ramps.
- Car glass is matt dark rather than the window class. The window class mirrors the horizon colour, and the palette turned that red or green on cars.

**Iteration 3: tail-lamp light.** Lit tail lamps (up to 4, so the showcase car only) are now light sources in the lighting pass. They give a small red halo when visible, a red glow on surfaces close behind the car, and red streaks on wet asphalt and water. This is only active at blue hour and night.

**Sun shafts** were raised a little (about 20 %): golden hour volumetric 0.6 → 0.75 and screen-space 1 → 1.2, midday 0.2 → 0.25 and 0.4 → 0.5.

Limits:

- Headlamps are always off.
- The shapes are hand-built stand-ins, not models.
- Placement ignores real driveways and parking from OSM.
- At night some rear side windows still snap a little red.

## Seasons (2026-12-06)

The user asked for seasons ("a little snow, a little orange autumn, a little brown spring, maybe some in-between states"). Seasons are a second axis, independent of time of day: **Y** cycles through them. All effects are in the lighting pass, per material class, so they stay inside surfaces like the rest of the look.

| Season | What changes |
|---|---|
| Summer | Default look |
| Late summer | Grass yellowing; some foliage turns yellow |
| Autumn | Orange/yellow foliage per clump, ochre grass, slightly wet |
| Late autumn | Brown foliage, crowns half bare, brown grass, wet |
| First snow | Patchy snow, crowns bare, light snowfall |
| Winter | Full snow cover, frozen water, snowfall, thicker haze |
| Snowmelt | Snow patches, brown grass, very wet (more reflections) |
| Spring | Brown grass, mostly bare trees, a hint of new green |
| Early summer | Fresh, lighter green grass and foliage |

How it works:

- **Deciduous foliage gets its own class.** A new material class 12 (leaf) covers leafy crowns, bushes and weeds; spruces stay class 5. Leaf takes the season's two hues, picked per clump. Bare crowns become a dense dark twig texture: the crowns are not thinned, they only change colour.
- **Grass** is tinted toward the season's colour.
- **Snow** settles on up-facing surfaces, with noise-shaped patches when partial:
  - Walls only take it on clearly flat tops.
  - Spruce and leaf get it in clumps.
  - Asphalt gets slush.
  - Water freezes in winter.
- **Snowfall** is three layers of pixel flakes, drawn in screen space after the lighting. It also thickens the haze.
- **Each season adds a few ramps** to the time-of-day palette, so orange leaves and white snow exist after the snap. The palette limit was raised to 48.
- **Wetness adds** to the preset's own wetness.

Limits:

- Falling snow lives in screen space, so it does not move with the camera when you turn. It reads as glued to the view.
- Bare trees keep a full crown shape.
- Snow does not change geometry: no drifts or snow on wires.
- Trees and bushes are the same in every season apart from colour.

## Baseline settings (2026-12-06)

The user chose these settings as the starting point going forward, and the page now opens in them:

- blue hour
- 480 rows
- palette on, dither on, light effects on
- medium grain
- 40 mm
- summer (the default season)

All keys still change them.

## How it differs from 02 and 03

| | 02 film | 03 pixel texture | 04 haze |
|---|---|---|---|
| Where the look comes from | Forward lighting + heavy HDR post | Painted pixel textures and sprites | **Unlit scene; one screen-space lighting pass** |
| Scene materials | Lit, shader detail | Lit, painted atlases | Flat base colour only, plus a material class in alpha (11 classes); texture-like detail is generated in the lighting pass |
| Lighting | three.js lights, HDR | three.js lights, hard shadow map | All in the post pass: normals and positions rebuilt from depth, sky/ground ambient, sun with its own shadow map, up to 24 nearest lamps |
| Colour | Grade + grain | Grade + coarse dither ladder | Hard palette snap per preset |
| Resolution | Full | 180–360 rows | 270, 360 (default) or 480 rows |

## Controls

| Input | Action |
|---|---|
| WASD / arrows | Walk |
| Shift | Run |
| Mouse | Look (click to lock the pointer) |
| T | Time of day: golden hour, midday, overcast, blue hour, night |
| Y | Season: summer, late summer, autumn, late autumn, first snow, winter, snowmelt, spring, early summer |
| P | Internal resolution: 270, 360 or 480 rows |
| K | Palette snap on/off (see what the palette does) |
| B | Light ordered dither before the snap |
| L | Light effects (lamps, halos, cones, shafts, reflections, strokes, rim) on/off |
| Scroll | Focal length: 14, 20, 24, 28, 35, 40, 50 or 85 mm |
| G | Grain: off, light, medium |
| H | Hide HUD |

Run locally: `python3 -m http.server` in this folder, then open http://localhost:8000. `data.json` is a copy of experiment 02's.

## What to judge

1. Does the style hold in daylight, or is it only a night look?
2. Does the palette snap read as "drawn" or as banding?
3. Do the horizontal strokes feel painterly in motion, or like noise? They change when the camera moves.
4. Do haze layers give depth without hiding the place?

## Known limits

- No texture images: all surface detail is procedural in the lighting pass, so patterns are generic (every wooden house has the same boards).
- Normals come from depth, so thin things (wires, weeds) and edges can shade oddly.
- Lamp light is limited to the 24 nearest lamps; farther lamps have no halo, and the set changes as you walk (lights can pop).
- Weeds skip the building test, so a few can poke through walls.
- Verification: still screenshots in headless Chromium with software WebGL only. Motion (stroke flicker, palette flips) and real-GPU frame rate are unchecked. The pass does a lot per pixel (24 lamps, a 14-step shadow march), so check the frame rate.

Data © OpenStreetMap contributors, ODbL.
