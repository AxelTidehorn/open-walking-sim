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
| Lamp light on surfaces | 24 nearest lamps in the post pass | Forward+: engine `SpotLight3D` for all 713 lamps (clustered, faded beyond 140 m), with no 24-lamp limit. Mobile: 04's model for the 24 nearest lamps in `world.gdshader`, because Mobile allows only 8 spot lights per object and roads and ground are single large objects |
| Glass sky-mirror, wet reflections | Post pass, by material class | `world.gdshader`, where the material is known. The post pass reads only colour and depth, so it runs in every renderer |
| Strokes, sky, rim, haze layers, halos, lamp cones, snowfall, dither, palette | Post pass | `post.gdshader`: a full-screen quad, ported nearly line for line |
| Low resolution, grain | Render target + blit | `SubViewport` at 270/360/480 rows, nearest upscale, `grain.gdshader` on top |

Colour math stays in 04's space (sRGB numbers); the post pass linearises its output so Godot's sRGB output restores it, and light colours are handed over pre-converted for the same reason.

## Result so far (2026-12-06)

`compare.jpg`: Godot on the left, 04 on the right, at blue hour, golden hour, winter and midday, from the same spawn point. The look carries over closely. Differences:

- **Golden-hour sun shafts.** 04 marches its own shadow map for volumetric shafts. A Godot post pass cannot read the engine's shadow map, so 08 keeps the glow toward the sun but not the shadow structure. Godot's own volumetric fog was tried and rejected: it washed the whole image brown-green.
  - Upgrade path: a `CompositorEffect` that marches the shadow map.
- **Lamp pools** come from Godot's spot falloff instead of 04's formula. They are tuned by eye (`g_lamp`, spot angle and range) and are slightly different in shape.
- **Clouds** drift with time, so stills never match exactly.

## Renderers and iPad (2026-12-06)

The user's work computer cannot run 3D; their iPad Air (M4) runs 04 well. On the iPad, Xogot (a third-party Godot editor) runs Godot 4.7.2 with the **Mobile** renderer. The first version failed there because it read the material class from the normal-roughness buffer, which only Forward+ has.

The project now picks its path from the renderer at start:

| | Forward+ (PC) | Mobile (iPad) |
|---|---|---|
| Lamps | Engine spot lights | Shader lamps, 24 nearest, as in 04 |
| Everything else | Same | Same |

Both paths were checked here with the same views: they look nearly identical.

Strokes now stay inside surfaces by comparing colour and distance with the neighbour, not material class.

Touch controls (as in 04): drag on the left half to walk, drag on the right half to look. On a touchscreen, buttons along the bottom replace the keys: time, season, light, palette, grain, resolution, focal length and HUD.

## Street lamps: high-pressure sodium (2026-12-06)

The user wanted the street lighting to look like high-pressure sodium. 04 keeps its cream lamps; only 08 changed:

- **Colour.** Lamp light is amber, about 2000 K (`LAMP_COL` 1, .6, .26; was 1, .84, .58). This applies to surfaces, cones, halos and wet reflections.
- **Poor colour rendering.** Under a sodium lamp, 75 % of a surface's colour turns into plain brightness (in `light()` of `world.gdshader`). Blue cars and green grass go brown and orange. The red tail lamps keep their colour.
- **Cones** swallow some of the blue behind them, so they stay orange instead of snapping to khaki over the night haze.
- **The lamp itself** burns paler than its light.
- **Palette.** Blue hour and night get a sodium ramp. The palette limit rose from 48 to 64 colours, so seasons with extra ramps still fit.

## User test on iPad (2026-12-06)

The user ran it in Xogot on an iPad Air (M4), Mobile renderer:

- **Look.** "Everything looks good."
- **Frame rate.** A stable 60 fps throughout, in every season and light.
  - 60 is probably the display's vsync cap, so the headroom above it is unknown.

## Not verified

- **Frame rate.** It was only rendered with software Vulkan (lavapipe) in a headless container, at about 1 fps. Real-GPU performance with 713 spot lights, the post pass and the shadow map is the open question for criterion 2. The HUD shows fps.
- **Motion.** Stroke behaviour, palette flips and lamp fading were not seen moving.
- **Editor.** The project was never opened in the Godot editor here, only run from the command line. The user opened it in Xogot on iPad (Godot 4.7.2); the scene ran at 60 fps there before the post-pass fix.
- **Touch controls.** Not tested: there is no touchscreen in this container.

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
