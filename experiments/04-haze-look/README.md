# Experiment 04 — Haze look (style of reference 0368)

Status: Experiment. Throwaway; not production code and not an engine choice.

Question: can the *drawing style* of IMG_0368 (art/moodboard/REFERENCES.md) carry Moheda in every light, not only at night? The user asked for the style, not the circumstances (night, car, wet road).

## What is taken from 0368

| Trait in 0368 | How 04 does it |
|---|---|
| Muted, harmonious palette with few colours, little dither | Every pixel snaps to a 23–30 colour palette per time of day, built from hand-picked ramps. No dither by default (B adds a light one) |
| Depth from layered haze | Distance fog quantised into 6 flat layers, so distance reads as stage flats. Toward the sun the haze takes the sun's colour |
| Stepped round halos around light | Sun and lamps get round halos drawn over everything when the source is visible; the palette turns the falloff into rings. Distant lamps become soft dots |
| Dusty light cones | Analytic volumetric cones under lamps; sun shafts by marching the shadow map along the view ray |
| Horizontal strokes on sky and ground | Runs of each row shift a pixel left or right, like pushed paint. Clouds are streaked horizontally |
| Bright silhouette edges | The top edge of every silhouette against something far away catches the sky colour |
| Reflections smeared vertically | Lamp reflections on asphalt and water as broken vertical streaks (strength per preset) |

## How it differs from 02 and 03

| | 02 film | 03 pixel texture | 04 haze |
|---|---|---|---|
| Where the look comes from | Forward lighting + heavy HDR post | Painted pixel textures and sprites | **Unlit scene; one screen-space lighting pass** |
| Scene materials | Lit, shader detail | Lit, painted atlases | Flat base colour only, plus a material code in alpha (window, road, water, other) |
| Lighting | three.js lights, HDR | three.js lights, hard shadow map | All in the post pass: normals and positions rebuilt from depth, sky/ground ambient, sun with its own shadow map, up to 24 nearest lamps |
| Colour | Grade + grain | Grade + coarse dither ladder | Hard palette snap per preset |
| Resolution | Full | 180–360 rows | 200, 270 (default) or 360 rows |

## Controls

| Input | Action |
|---|---|
| WASD / arrows | Walk |
| Shift | Run |
| Mouse | Look (click to lock the pointer) |
| T | Time of day: golden hour, midday, overcast, blue hour, night |
| P | Internal resolution: 200, 270 or 360 rows |
| K | Palette snap on/off (see what the palette does) |
| B | Light ordered dither before the snap |
| L | Light effects (lamps, halos, cones, shafts, reflections, strokes, rim) on/off |
| Scroll | Focal length: 14, 20, 24, 28, 35, 40, 50 or 85 mm |
| H | Hide HUD |

Run locally: `python3 -m http.server` in this folder, then open http://localhost:8000. `data.json` is a copy of experiment 02's.

## What to judge

1. Does the style hold in daylight, or is it only a night look?
2. Does the palette snap read as "drawn" or as banding?
3. Do the horizontal strokes feel painterly in motion, or like noise? They change when the camera moves.
4. Do haze layers give depth without hiding the place?

## Known limits

- No textures at all: facades are flat colour with window quads. Detail comes only from light, haze and strokes.
- Normals come from depth, so thin things (wires, weeds) and edges can shade oddly.
- Lamp light is limited to the 24 nearest lamps; farther lamps have no halo, and the set changes as you walk (lights can pop).
- Weeds skip the building test, so a few can poke through walls.
- Verification: still screenshots in headless Chromium with software WebGL only. Motion (stroke flicker, palette flips) and real-GPU frame rate are unchecked. The pass does a lot per pixel (24 lamps, a 14-step shadow march), so check the frame rate.

Data © OpenStreetMap contributors, ODbL.
