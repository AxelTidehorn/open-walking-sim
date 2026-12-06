# Experiment 06 — Flat Hopper look

Status: Experiment. Throwaway; not production code and not an engine choice.

Question: does the second reference family from art/moodboard/SYNTHESIS_01.md ("flat shapes + hard light": 0366, 0371, 0372, 0376), which 02–05 never tested on its own, carry Moheda? It is also the direction closest to the user's keyword Edward Hopper.

## How it is built

- **Rendering:** ordinary forward rendering at full resolution with MSAA. No pixelation, no dither, no bloom, no post pass, so no pixel crawl.
- **Shading:** three-step toon ramp (MeshToonMaterial): faces away from the sun get sky light only, grazing faces a mid tone, lit faces full sun. Shadows are sharp (4096 shadow map, PCF, snapped to texels).
- **Colour:** the shadow colour is the sky (hemisphere) colour per preset, so warm sun meets blue shadow. Surfaces are flat vertex colours, with no textures.
- **Sky:** a painted gradient with flat two-tone clouds with crisp edges, a flat sun disc with one ring, and stars at night.
- **Evening light:** the 10 nearest street lamps are point lights, so lamps lay light fields on walls and ground. Windows are flat warm or flat dark glass.
- **Paper:** a static paper grain as a CSS multiply layer (K). It is static, so it never shimmers.
- **Geometry:** reused from experiment 04: OSM buildings with windows, frames, cross bars, sills, doors and chimneys; clustered trees; lamps, poles and wires.

Presets: Sunday morning (default, after Hopper's "Early Sunday Morning"), golden hour, midday, overcast, blue hour, night.

## Controls

WASD/arrows walk, Shift run, mouse look, T time of day, K paper, scroll focal length (default 24 mm), H hide HUD.

## What to judge

1. Does it read as a painting or as a cheap mobile game? This style lives or dies on colour choices.
2. Is it calm enough to walk in, and still rich enough to photograph?
3. Do you miss the pixel texture of 03–05, or is the clean image a relief?

## Known limits

- Colours are first guesses; no per-house character beyond colour and the window rhythm.
- Lamp light fields come from smooth point-light falloff, so they are not as crisp as the sun.
- Verification: still screenshots in headless Chromium with software WebGL only. Motion and real-GPU frame rate are unchecked (the 4096 shadow map and 10 point lights are the cost).

Data © OpenStreetMap contributors, ODbL.
