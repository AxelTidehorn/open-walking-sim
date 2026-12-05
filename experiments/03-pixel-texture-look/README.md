# Experiment 03 — Pixel-texture look

Status: Experiment. Throwaway; not production code and not an engine choice.

Question: what does a *game-style* reading of the references look like, as opposed to experiment 02's film reading? The references are the P3 images in art/moodboard/REFERENCES.md (0369, 0373, 0374, 0375, 0377): 3D scenes where everything reads as pixel art.

The user asked for this as a separate build, "built in a completely different way", not as more options on experiment 02.

## How it differs from experiment 02

| | 02 film look | 03 pixel-texture look |
|---|---|---|
| Where detail comes from | Geometry and shaders, then heavy post-processing (HDR bloom, rays, lens artefacts, grain) | **Pixel-art textures painted at runtime**, pixel by pixel, with small palettes and ordered dither |
| Facades | Vertex colours, trim geometry, a board shader | A painted atlas per facade: one 3 m bay × one storey per slot, with windows (frame, cross bar, glint, sill, curtains), doors, plinth and boards/brick/plaster. Lit windows come from an emissive atlas |
| Vegetation | Merged 3D blob trees and instanced 3D grass | **Hand-painted sprites**: spruce, birch, leafy tree, bush, grass and flower. They are cylindrical billboards, and in the shadow pass they turn to face the sun, so they still cast tree-shaped shadows |
| Sky | Smooth gradient and fbm clouds | Seven dithered bands, three-tone clouds, a hard pixel sun with a dithered rim, single-pixel stars |
| Light | HDR bloom, god rays, lens ghosts | No bloom. Lamp halos, light cones and pools are pixel sprites. Hard shadows (BasicShadowMap). **Sun rays and glare** in the low-res post pass: the depth buffer gives a sky mask, which is radially marched towards the sun so houses and trees cut the shafts. Glare rings and a veil scale with how much of the sun is visible. All of it is quantised to dithered bands like the sky. Strength is per preset (golden hour strongest, none at blue hour or night) |
| Resolution | Full resolution | ~240 rows (P: 180/240/300/360), nearest upscale |
| Post | Grading, dither, grain, light FX | The same per-preset grading, then a coarse dithered ladder that keeps light gradients pixel-clean |

Kept from 02: the OSM data and rules (data.json is a copy), times of day, grading values, focal-length steps and spawn facing the golden-hour sun.

## Controls

| Input | Action |
|---|---|
| WASD / arrows | Walk |
| Shift | Run |
| Mouse | Look (click to lock the pointer) |
| T | Cycle time of day |
| P | Internal resolution: 180, 240, 300 or 360 rows |
| C | Grading on/off |
| L | Sun rays and glare on/off |
| Scroll | Focal length: 14, 20, 24, 28, 35, 40, 50 or 85 mm |
| H | Hide HUD |

Run locally: `python3 -m http.server` in this folder, then open http://localhost:8000.

## What to judge

1. Does it read as *a game you want to walk in* rather than as a filter on 3D?
2. Does pixel crawl in motion bother you? Hard shadows and 240 rows will shimmer when turning.
3. Which carries Moheda better: painted facades (03) or modelled detail (02)?

## Known limits

- **Texture lighting:** textures have a fixed upper-left light painted in, which does not follow the sun.
- **Sprites:** they receive no shadows. Distant forest fades out in fog.
- **Facade bays:** stretched to fit the wall length. Windows are not aligned between floors on irregular footprints.
- **Verification:** only still screenshots in headless Chromium with software WebGL. Motion and frame rate on a real GPU have not been checked.

Data © OpenStreetMap contributors, ODbL.
