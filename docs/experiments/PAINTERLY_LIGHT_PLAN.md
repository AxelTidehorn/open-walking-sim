# Painterly light and colour — isolated experiment plan

Status: **Candidate / planned experiments**, not accepted art direction or production implementation.
Date: 2026-12-28. Inspiration: warm near-monochromatic forest-and-lake painting shared by the user; investigate principles, do not copy the artwork.

## Goal
Find out whether stronger *light-driven material colour replacement*, painterly distance simplification, and selective surface-bound pigment variation improve Somewhere's existing drawn look and photographic discovery loop. Keep the currently accepted look (D-002), gameplay, world generation, and game files untouched until explicit user review.

## Isolation contract
- All prototypes live under `experiments/09-painterly-light/` (or later numbered experiment if 09 is occupied); no edits to `game/`, `docs/ART_DIRECTION.md`, `docs/DECISIONS.md`, production shader imports, presets, or project settings.
- Keep the plan and standalone prototypes on the default branch (`main`), in isolated `docs/experiments/` and `experiments/` paths. No branch switching is required. Review changes by file diff; do not touch production `game/` files.
- Read production shaders only as references. If source must be copied into an experiment, label snapshot commit, preserve licensing and isolate its resources. Never share writable assets with production.
- No changes to the accepted look, gameplay or photo camera without a separate explicit decision and review. Merging *documentation-only* is allowed; merging an experiment folder is not adoption.
- Use `docs/WORKFLOW.md` status vocabulary. Record observations and negative results, not just successful images.

## Existing foundations
- `docs/ART_DIRECTION.md`: accepted limited authored palettes, layered haze, strokes within surfaces, strong sun, photographable ordinary places.
- `art/moodboard/SYNTHESIS_02.md`: experiments 02–07 and user feedback. Experiment 07 found screen-fixed brushwork objectionable; surface-anchored dabs have known seams and motion/performance unknowns.
- `experiments/08-godot-haze/README.md`: Godot rendering split; `world.gdshader` handles surface light and `post.gdshader` screen/depth atmosphere. Mobile/Compatibility matter.
- `game/shaders/world.gdshader` and `game/shaders/post.gdshader` are read-only references for this work.
- Existing sodium-lamp colour-rendering behaviour in 08 is a useful *analogy*, not evidence that daylight pigment replacement already works.

## Fixed comparison protocol
Use one fixed exported Moheda scene, identical camera, geometry, sun position, season, resolution and weather across variants. Capture at least: sun-facing street with red/white houses, treeline and water, distant buildings, blue hour with lamps, overcast, snow and rainy road. Add a city scene only when a repeatable scene exists. Keep baseline screenshots and metadata (commit, renderer, GPU, resolution, settings). Compare stills **and moving camera**, including thin geometry, material seams, palette transitions, signs, windows, skin/characters if present, water, reflective roads and photo viewfinder.

Measure GPU/frame time on a real device, not only software rendering. Report absolute frame time and deltas with same camera path; avoid speculative fixed FPS promises. Test Mobile first and Compatibility when available. Run relevant screenshot/regression tests against production baseline, and confirm `game/` is unchanged.

## Work packages (separate issues)
1. **Baseline harness**: isolated Godot scene and deterministic captures, existing look reproduced, performance baseline, no production dependency.
2. **Light-driven pigment replacement**: material-local warm/cool shadow/light ramps, parameter `pigment_strength`, optional material retention and exposure-aware transition. Use exaggerated debug red first. Test daylight and overcast. Prefer material stage over global post pass for actual illumination response. Avoid multiplying sRGB as if linear; document colour space.
3. **Painterly distance/contrast**: compare current stepped haze against colour convergence, value compression, selective detail fading. Respect silhouette and depth boundaries, sky, transparent objects and reflective water. Do not equate painterly haze with uniform fog.
4. **Palette and material cohesion**: compare authored palette baseline to per-weather accent/ramp changes; avoid a global orange overlay, preserve signage/semantic colours and transitions without flicker.
5. **Optional brushwork**: only after 2–4; compare no strokes, current surface strokes, world-anchored coarse/fine pigment and very limited edge pooling. Reuse 07 lessons, assess tile artefacts, seams, pixel crawl, GPU cost. Drop if gains are weak.
6. **Synthesis and user decision**: side-by-side contact sheets and short motion clips, quantitative timings, issues found, subjective trade-offs, and recommendation: reject / iterate / propose separate adoption decision.

## Comparison matrix
A: unchanged accepted baseline.
B: pigment only.
C: painterly atmosphere only.
D: pigment + atmosphere.
E: D + selective palette adjustment.
F: E + optional surface brushwork (only if justified).
All changes must be switchable *inside experiment only* and must not silently enter production settings.

## Evaluation
- Does sunlit scenery feel painted by light rather than filtered orange?
- Are recognizable materials, buildings, signs, shadows and navigation legible?
- Is overcast attractive without false golden-hour colour?
- Are sky, reflections and photo capture coherent?
- Does the look remain stable when walking/driving and across palette/time transitions?
- Is GPU cost proportionate to visual benefit on Mobile?
- Does it encourage noticing and photographing compositions, not merely maximize saturation?

## Stop/go
After B–D, show matched stills and moving clips to user before E/F. Stop any variant that causes temporal shimmer, severe loss of place identity or unacceptable measured cost. Only after explicit user approval propose changes to `game/` and an update to D-002/art direction; this plan grants no such approval.

## Related
`docs/ART_DIRECTION.md`, `docs/WORKFLOW.md`, `art/moodboard/SYNTHESIS_02.md`, `experiments/07-gouache-look/README.md`, `experiments/08-godot-haze/README.md`; performance issue #12.
