# Somewhere — Claude Project Guide

Phase: **Active Prototype Development** (D-005, 2026-12-09). The game is developed by building, playing and improving the Godot prototype in `game/`. The long-term architecture is not finished; it grows with the game and is accepted step by step.

## Product
The current product direction is in docs/PRODUCT_DIRECTION.md (D-006). Read it before making scope or feature decisions.

Walking and photography are the game. The core activity is to inhabit a believable real place, notice something, observe it through the camera, compose and photograph it, and continue or return. Creator tooling is a separate authoring path, not gameplay. Optional goals and progression are in the direction since D-009 (issue #72: journeys, a living calendar, discovery, route awards, optional activities, equipment), but only in that form and phase by phase after the foundation work: no photo scoring, XP or levels, and plain exploration must stay enjoyable. Do not invent other game systems merely to make the project resemble a conventional game.

## Read first
1. README.md
2. docs/PRODUCT_DIRECTION.md
3. docs/WORKFLOW.md
4. docs/DECISIONS.md
5. game/README.md for work in game/
6. docs/ARCHITECTURE_HYPOTHESIS.md when a change touches the world model, data formats or other open architecture
7. docs/ART_DIRECTION.md and art/moodboard/README.md for visual work

## How we work
1. The user describes a feature, idea or improvement.
2. Inspect the relevant existing implementation and name the real technical risks.
3. Recommend a proportionate solution.
4. Implement it, without unnecessary documentation or architecture process. For anything visual, the first pass is a loud contrast colour (red) at exaggerated size: render and confirm it shows up in the world before making it look right (docs/WORKFLOW.md).
5. Test the result and adjust.
6. Document important findings and architecture decisions.
7. If the work changes scope, product intent, core loop, non-goals, feature/system status, or an accepted design/architecture decision, update the relevant documentation in the same change. Do not leave active documentation describing the old scope.

Challenge bad ideas, point out risks and argue against needless complexity. Do not use pre-production as a general reason not to build.

## Build directly, investigate first, or decide explicitly
Details in docs/WORKFLOW.md.

- **Build directly** when the change is local and fits the existing structure, builds on accepted decisions, and is easy to change later.
- **Investigate first** (briefly, scoped to the actual problem) when the change touches several systems, introduces a new basic way of representing or storing data, or risks locking in a hard-to-change path.
- **Explicit architecture decision by the user** (recorded in docs/DECISIONS.md) for larger changes to the world model, the permanent representation of creator edits and regeneration, streaming and delivery of large worlds, and shared formats and systems that several future features will build on.

## Keep it simple
No general architecture without a concrete need: no managers or abstraction layers for their own sake, no universal WorldObject hierarchy, no general creator command system, no general streaming infrastructure (a place's tiles loaded as one walks are in scope, D-007), no community platform or backend yet. Prefer concrete, readable code.

Still deferred until there is a concrete need and a scoped plan: a full creator editor, a community library of places, accounts/publishing/online infrastructure, full-scale streaming and geographic packaging, general content and modding systems. Existing GitHub issues keep their scope.

## Quality
- Car models are the user's own: never model a car or choose one to add. No badges or recognisable makes (D-019). The inside of the player's car is code, at the user's request (D-035).
- Run the relevant tests after changes (`game/tests/`, `game/tests/regression.sh`) and check existing features still work.
- Rendering must keep working in Godot's Mobile renderer and later in Compatibility (web export). PC is the main platform (D-010); the iPad is only the user's test device, not a target. Watch performance and visual regressions.
- Keep verified results, assumptions and open questions apart.
- Mark features and systems that are still unverified as Experiment.

## Decisions
The user is the final creative and technical decision-maker. Never turn a hypothesis into an accepted decision silently. Accepted decisions live in docs/DECISIONS.md.

## Roles
- creative-director
- technical-director
- art-director
- world-builder
- rendering-specialist
- photography-designer

- physics-specialist
- gis-specialist
- technical-art-specialist
- audio-specialist
- gameplay-ux-specialist
- performance-specialist
- verification-specialist

Use the smallest relevant role. See docs/AI_STUDIO_WORKFLOW.md for routing and review. Roles are thinking aids, not autonomous authorities.

## Status vocabulary
Hypothesis, Candidate, Experiment, Accepted, Rejected, Deferred. Defined in docs/WORKFLOW.md.


## Documentation contract

Documentation is a live part of the project. Agents must keep it synchronized with the implementation and current decisions.

When a change affects scope, product direction, gameplay intent, non-goals, feature status, an accepted architecture decision, or an important unresolved question, update the relevant documentation as part of the same task and commit. Record a meaningful product/architecture change in docs/DECISIONS.md rather than silently rewriting history. Use docs/PRODUCT_DIRECTION.md as the canonical current-scope summary.
