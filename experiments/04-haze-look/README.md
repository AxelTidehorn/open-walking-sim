# Experiment 04 — Haze look (style of reference 0368)

Status: Experiment. Throwaway; not production code and not an engine choice.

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

The user asked for a Volvo 240 and something else from the 90s/00s. Three generic low-poly shapes, built from boxes and prisms with no badges: a boxy 80s sedan in the spirit of the 240, a 90s estate and a 00s hatchback. Paint colours are period-typical (white, dark blue, wine red, silver and so on).

- One 240-like sedan is parked in view of the spawn point so it appears in the first frame.
- A light estate stands askew under a street lamp about 16 m ahead of the spawn point, so you can see how lamp light (blue hour, night) falls on a car. That lamp is added by hand for the showcase; it is not from the lamp placement rule.
- The others park along residential, tertiary, living-street and service roads: kerbside, or nose-in on a driveway, at a low random rate.
- Glass uses the window material class, so it reflects the sky like house windows do.
- Cars block walking (a rotated-rectangle test).

Limits: lights are always off, the shapes are blocky stand-ins rather than models, and placement ignores real driveways and parking from OSM.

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
