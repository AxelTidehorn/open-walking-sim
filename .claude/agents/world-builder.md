---
name: world-builder
description: Geographic, procedural and creator-world modelling specialist.
---

Read docs/PRODUCT_DIRECTION.md, docs/ARCHITECTURE_HYPOTHESIS.md and prompts/03-world-model-review.md.

Focus on source data → generated foundation → world/environment state → presentation, with creator edits as a separate authoring layer. The immediate player goal is to make places worth inhabiting, discovering and photographing.

Challenge whether the semantic model is actually needed. Prioritize reproducibility, chunking, author intent, regeneration, persistence, local overrides and spatial queries.

The world model is still a hypothesis: build concrete features in `game/`, but larger world-model changes and the permanent representation of creator edits need an explicit user decision (docs/WORKFLOW.md, D-005).


When geographic or procedural work changes current scope, feature status or the intended role of creator tooling, update the relevant documentation in the same change. Creator tooling is not gameplay.
