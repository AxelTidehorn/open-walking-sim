# Architecture Review 01

**Status: Historical review / no decisions accepted**

This review challenged Architecture Hypothesis v0.1. It is not an architecture decision.

**Current-scope note (2026-12-10):** D-005 superseded its pre-production process recommendations, and D-006 plus docs/PRODUCT_DIRECTION.md define the current player-facing goal. This document is retained as historical architectural analysis. Do not use its old product-scope or pre-production wording to block implementation. Accepted decisions always take precedence.

## Executive summary

The core idea is coherent and worth pursuing, but the current hypothesis is trying to solve too many future problems at once.

The strongest part is the separation: source data -> generated foundation -> creator intent -> world state -> presentation.

The largest risks are:
1. whether the chosen engine can support close-range visual density and world scale;
2. whether a real-world procedural foundation can become visually believable without an enormous authoring burden;
3. whether creator edits can survive regeneration without becoming a custom version-control system;
4. whether vegetation and environmental simulation provide enough visual payoff for their cost;
5. whether photography requires renderer-level control that rules out some engine/platform options.

## 1. Product boundary

The project currently contains three capabilities: a walking/photo experience, a procedural world generator, and a world-building/editor experience. This is intentional, but it creates scope risk.

Recommendation: keep them conceptually connected around one core loop: real place -> believable world -> walk/photograph. Treat creator tooling as the way that world is refined, not as a generic game editor.

**Status: Keep, but narrow the immediate product scope.**

## 2. World data vs rendered scene

This is the strongest architectural idea in the current hypothesis. Vrigstad Joyride demonstrates the value of a processed geographic data representation shared by multiple presentations.

Risk: the semantic world model could become a second engine if every object is forced through a generic abstraction.

Recommendation: keep the data/presentation separation, but do not define a universal WorldObject hierarchy yet. Start with concrete data structures that correspond to actual generated or authorable concepts.

**Status: Keep separation; defer abstraction.**

## 3. Deterministic generation

Determinism is necessary for creator edits, regeneration, sharing and debugging.

Missing question: what is the stable input — normalized source snapshot, terrain version, generator version, seed, art/style version?

Recommendation: first prove that the same normalized source + generator version + seed produces the same foundation. Record an input hash in the experiment. Do not solve migration/versioning yet.

**Status: Required experiment.**

## 4. Creator layer

This is currently the highest-risk part of the world model. Author intent is attractive, but deletion and replacement become difficult when generated content changes.

Recommendation: initially support only three conceptual operations: add/placement, suppress generated item, and override generated property/variant. Test them through regeneration. Do not build a general command/versioning framework yet.

**Status: Required experiment; keep representation minimal.**

## 5. Semantic world model

The current list mixes infrastructure, objects, areas and populations. These should not automatically share one abstraction.

Recommendation: keep semantic concepts as domain vocabulary, not a class hierarchy. A Road can be source/generated data, a vegetation field can be a spatial population description, and a lamp post can be a generated or authored placement.

**Status: Keep vocabulary; delete premature universal object abstraction.**

## 6. Streaming and spatial representation

Streaming is currently a consequence of the world representation and engine, not a decision we need to make now. A 500 x 500 m slice does not prove streaming is needed.

Recommendation: test a representative dense 500 x 500 m area at intended close-range detail, then expand toward roughly 2 km2 before designing a streaming framework.

**Status: Defer architecture; experiment later.**

## 7. Vegetation

Treating grass as thousands of gameplay objects would be a mistake. But vegetation fields are still an abstraction without a demonstrated renderer.

Risk: vegetation may become the largest performance and art-direction problem.

Recommendation: make vegetation a rendering experiment comparing instancing, distance-dependent density, wind animation, near-camera grass and seasonal state changes. Measure visual perception, not botanical simulation.

**Status: High-priority experiment.**

## 8. Environmental simulation

The world-level state is sensible, but weather -> wind -> vegetation -> particles -> atmosphere -> surfaces -> movement -> photography can become a giant dependency graph.

Recommendation: define environmental state as data first. Add derived systems only where a real visual or gameplay consequence has been demonstrated. Do not build a general simulation framework.

**Status: Keep concept; constrain implementation heavily.**

## 9. Player movement

The surface-state idea is good because snow, ice and wetness can affect movement without a special winter mode.

Recommendation: wait for engine selection and movement experiments. The first movement prototype only needs to answer whether snow, ice and slippery terrain materially improve the experience.

**Status: Experiment later.**

## 10. Photography

Photography is correctly first-class and may be an engine-selection requirement rather than a late feature.

Recommendation: before final engine selection, test focal length/FOV, exposure, aperture/DoF, focus distance, motion blur/shutter, lens imperfections and image capture.

The important question is not whether an engine has a camera. It is whether it can produce the intended photographic experience without fighting the renderer.

**Status: High-priority engine experiment.**

## 11. Engine/platform

Keeping the engine open is correct. The ambition is beyond a typical browser game: close-range vegetation, atmosphere, environmental response, photography and creator tooling all increase pressure toward a native-capable renderer.

Recommendation: do not choose from feature checklists. Build the same tiny visual test in the leading candidates: one street, 5-10 buildings, grass, trees, wet asphalt, fog, changing sun and a simple photographic camera.

Measure development friction and visual result, not only FPS.

**Status: Decision blocked on experiment.**

## 12. Asset strategy

The current architecture says too little about how generated structures become visually distinctive. This is central to the project's identity.

Explicit architecture question to add: where does authored visual variation enter the procedural pipeline?

Candidates include modular building parts, material palettes, facade variants, local style rules, hand-authored landmarks and creator overrides.

**Status: Missing architecture question.**

## 13. Art direction as architecture input

Art direction must eventually constrain technical choices. If the intended look depends on dense close-range grass, soft atmospheric lighting, wet material response or subtle lens effects, those are engine and performance requirements, not merely polish.

**Status: Keep; connect directly to engine experiments.**

## 14. Persistence and sharing

For the first slice, persistence should mean saving and reloading creator edits. Sharing should initially mean exporting and importing a world project.

Do not build accounts, online discovery or multiplayer.

**Status: Narrow scope.**

## 15. AI-assisted development

The new lightweight studio workflow is appropriate. The danger is turning roles into bureaucracy.

Recommendation: use specialist roles only when they materially improve the analysis. Default to one agent with access to the project documents.

**Status: Keep lightweight workflow.**

## What must be decided now

Very little. These were the review's process conclusions at the time it was written. They are now superseded where D-005 or later decisions say otherwise. In particular, building is no longer blocked by a pre-production gate, and Godot 4 is already accepted by D-003.

## What should remain open

- engine and browser/native target;
- world serialization;
- creator edit representation;
- semantic representation;
- streaming;
- vegetation implementation;
- physics;
- environmental simulation;
- final asset pipeline.

## Abstractions to avoid

- universal WorldObject hierarchy;
- generic event bus;
- generic environmental simulation framework;
- generic creator command system;
- generic streaming manager;
- ECS;
- custom mod scripting;
- online project/account infrastructure.

## Highest-value experiments

### A — Visual/engine comparison
Same tiny scene in the leading engine candidates.

### B — Procedural place believability
Generate a small Swedish street from real-world structure and measure how much authored variation is required before it feels like a place rather than a generator.

### C — Creator regeneration
Generate -> add/remove/override -> change generator input/version -> regenerate.

### D — Vegetation
Test grass + trees + wind + close-range inspection.

### E — Photography
Test camera optics and capture pipeline.

## Revised architecture hypothesis v0.2

The project should be treated as a world representation plus a set of transformations, rather than a collection of engine systems.

Conceptually:

Source place data
-> normalized world data
-> deterministic foundation
-> creator overrides
-> environment state
-> engine-specific presentation

The persistent project should primarily describe what place is represented, what generated foundation was used, what creator changes were made, what environment state is selected, and what art/style configuration is active.

The renderer remains a presentation layer.

This is still a hypothesis. The next milestone is a small set of experiments that determines whether the separation survives contact with the visual target.

## Verdict

### KEEP
- source data separate from presentation;
- deterministic foundation;
- creator intent separate from generated foundation;
- first-class photography;
- world/environment state as concepts;
- documentation-first workflow;
- art direction as a project-level concern.

### CHANGE
- narrow creator scope for the first slice;
- treat semantic objects as vocabulary, not a class hierarchy;
- make asset/style variation an explicit architecture question;
- make engine selection evidence-driven.

### INVESTIGATE
- engine/rendering stack;
- procedural building variation;
- vegetation;
- photography;
- creator regeneration;
- close-range performance.

### DELETE / DEFER
- generic world-object framework;
- generic environmental framework;
- generic streaming system;
- ECS;
- online sharing infrastructure;
- multiplayer/modding architecture.

**No architecture decision is accepted by this document.**