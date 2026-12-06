# Experiment 05 — Hybrid look (03 base + 04 atmosphere)

Status: Experiment. Throwaway; not production code and not an engine choice.

Question: does the painted pixel world of experiment 03 get the depth and evening light it lacks if it borrows the atmosphere of experiment 04?

The user asked for "a new in-between with what you think fits best" (2026-12-06). My recommendation was 03 as the base, plus 04's haze layers and lamp halos with reflections. This is that, plus grain (a standing user preference).

## What comes from where

| From 03 (kept as is) | From 04 (ported into 03's post pass) |
|---|---|
| Painted pixel textures: facades, roofs, grass, asphalt | Haze in 6 flat layers from depth, tinted toward the sun; replaces 03's three.js fog on meshes and sprites |
| Hand-painted tree, bush and grass sprites | Stepped round lamp halos drawn over everything when the head is visible; distant lamps become dots. They replace 03's halo sprites |
| Dithered sky bands, pixel sun, sun rays and glare (L) | Lamp reflections as broken vertical streaks on asphalt (wet per preset: overcast .12, blue hour .3, night .35) and water |
| Per-preset grading and the coarse dither ladder | Film grain at screen resolution after the ladder (G: off, light, medium) |
| Lamp cones and pools as sprites | |

Road and water tag themselves through alpha (material opacity .4 and .6), so the post pass knows where to draw reflections.

## Controls

As experiment 03, plus G for grain. T time of day, P resolution, C grading, L sun rays and glare, scroll focal length, H hide HUD.

## What to judge

1. Does the haze give 03 depth without making it milky?
2. Do the lamp halos and reflections lift blue hour and night the way 04 did?
3. Is the grain on top of pixels pleasant or messy?

## Known limits

- Only the 24 nearest lamps get halos and reflections; lamps can pop as you walk.
- The near lamp pool sprite from 03 is still a flat three-ring disc, and it looks odd up close.
- Verification: still screenshots in headless Chromium with software WebGL only. Motion and real-GPU frame rate are unchecked. The post pass now runs per screen pixel and loops over 24 lamps twice, so check the frame rate.

Data © OpenStreetMap contributors, ODbL.
