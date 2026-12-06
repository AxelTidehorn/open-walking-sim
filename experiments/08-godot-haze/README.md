# Experiment 08 — Godot test: the haze look in an engine

Status: Experiment. Throwaway; not production code. It is the engine test for the accepted look (docs/DECISIONS.md D-002), not an engine decision.

Question: can Godot carry experiment 04's look, and is it a platform worth building on? Pass means three things, judged by the user on their own machine:

1. The look is recognisably 04.
2. The frame rate holds.
3. The iteration loop (pull, open, run) is acceptable.

## How it is built

The scene is 04's own Moheda: `tools/export_scene.mjs` runs 04's generator code unchanged in Node and writes `scene.json` + `scene.bin.gz`. The comparison is therefore the renderer, not the content.

| Part | 04 (three.js) | 08 (Godot 4.5, Forward+) |
|---|---|---|
| Surfaces | Unlit G-buffer; detail, seasons and snow in the post pass | `world.gdshader`: the same detail, seasons and snow in each surface's own fragment shader |
| Sun and shadow | Own shadow map, sampled in the post pass | Engine `DirectionalLight3D` with engine shadows, through a custom `light()` |
| Lamp light on surfaces | 24 nearest lamps in the post pass | Engine `SpotLight3D` for all 713 lamps (clustered, faded beyond 140 m): no 24-lamp limit and no popping |
| Material class for the post pass | Alpha of the G-buffer | Written to `ROUGHNESS`, read from Godot's normal-roughness buffer |
| Strokes, sky, reflections, rim, haze layers, halos, lamp cones, snowfall, dither, palette | Post pass | `post.gdshader`: a full-screen quad, ported nearly line for line |
| Low resolution, grain | Render target + blit | `SubViewport` at 270/360/480 rows, nearest upscale, `grain.gdshader` on top |

Colour math stays in 04's space (sRGB numbers); the post pass linearises its output so Godot's sRGB output restores it, and light colours are handed over pre-converted for the same reason.

## Result so far (2026-12-06)

`compare.jpg`: Godot on the left, 04 on the right, at blue hour, golden hour, winter and midday, from the same spawn point. The look carries over closely. Differences:

- **Golden-hour sun shafts.** 04 marches its own shadow map for volumetric shafts. A Godot post pass cannot read the engine's shadow map, so 08 keeps the glow toward the sun but not the shadow structure. Godot's own volumetric fog was tried and rejected: it washed the whole image brown-green.
  - Upgrade path: a `CompositorEffect` that marches the shadow map.
- **Lamp pools** come from Godot's spot falloff instead of 04's formula. They are tuned by eye (`g_lamp`, spot angle and range) and are slightly different in shape.
- **Clouds** drift with time, so stills never match exactly.

Found on the way:

- Godot 4.5 stores `ROUGHNESS` unpacked in the normal-roughness buffer. Older documentation describes a packed format.

## Street lamps: high-pressure sodium (2026-12-06)

The user wanted the street lighting to look like high-pressure sodium. 04 keeps its cream lamps; only 08 changed:

- **Colour.** Lamp light is amber, about 2000 K (`LAMP_COL` 1, .6, .26; was 1, .84, .58). This applies to surfaces, cones, halos and wet reflections.
- **Poor colour rendering.** Under a sodium lamp, 75 % of a surface's colour turns into plain brightness (in `light()` of `world.gdshader`). Blue cars and green grass go brown and orange. The red tail lamps keep their colour.
- **Cones** swallow some of the blue behind them, so they stay orange instead of snapping to khaki over the night haze.
- **The lamp itself** burns paler than its light.
- **Palette.** Blue hour and night get a sodium ramp. The palette limit rose from 48 to 64 colours, so seasons with extra ramps still fit.

## Not verified

- **Frame rate.** It was only rendered with software Vulkan (lavapipe) in a headless container, at about 1 fps. Real-GPU performance with 713 spot lights, the post pass and the shadow map is the open question for criterion 2. The HUD shows fps.
- **Motion.** Stroke behaviour, palette flips and lamp fading were not seen moving.
- **Editor.** The project was never opened in the Godot editor, only run from the command line.

## Run

Install Godot 4.5 (standard build). Then either:

- Open `project.godot` in Godot and press F5, or
- Run `godot --path experiments/08-godot-haze`.

Same controls as 04:

| Input | Action |
|---|---|
| WASD / arrows | Walk |
| Shift | Run |
| Click | Capture the mouse; Esc releases it |
| Mouse | Look |
| T | Time of day |
| Y | Season |
| P | Resolution: 270, 360 or 480 rows |
| K | Palette on/off |
| B | Dither on/off |
| L | Light effects on/off |
| G | Grain |
| Scroll | Focal length |
| H | HUD |

Starts in 04's baseline: blue hour, 480 rows, palette, dither, medium grain, 40 mm.

Screenshot mode for verification:

```bash
godot --path . -- --shot=/abs/out.png --tod=0 --season=5 --frames=10 --grain=0
```

`--debug=1` shows material classes.

To regenerate the scene after changing 04's generator: `cd tools && npm install && node export_scene.mjs`.

## Limits

- The scene is exported from 04's JS generator. That is a shortcut for a fair comparison; a real build generates in-engine or in a pipeline step.
- Collision is 04's point-in-polygon test, not Godot physics.
- 04's known limits still apply: generic procedural patterns, and weeds that skip the building test.

Data © OpenStreetMap contributors, ODbL.
