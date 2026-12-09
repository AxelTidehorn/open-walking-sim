# Somewhere — Claude Project Guide

Phase: **Active Prototype Development** (D-005, 2026-12-09). The game is developed by building, playing and improving the Godot prototype in `game/`. The long-term architecture is not finished; it grows with the game and is accepted step by step.

## Product
Walking and photography are the game. Creator tooling is a map-authoring tool for map authors and openness, not gameplay. See docs/DECISIONS.md.

## Read first
1. README.md
2. docs/WORKFLOW.md
3. docs/DECISIONS.md
4. game/README.md for work in `game/`
5. docs/ARCHITECTURE_HYPOTHESIS.md when a change touches the world model, data formats or other open architecture
6. docs/ART_DIRECTION.md and art/moodboard/README.md for visual work

## How we work
1. The user describes a feature, idea or improvement.
2. Inspect the relevant existing implementation and name the real technical risks.
3. Recommend a proportionate solution.
4. Implement it, without unnecessary documentation or architecture process.
5. Test the result and adjust.
6. Document important findings and architecture decisions.

Challenge bad ideas, point out risks and argue against needless complexity. Do not use pre-production as a general reason not to build.

## Build directly, investigate first, or decide explicitly
Details in docs/WORKFLOW.md.

- **Build directly** when the change is local and fits the existing structure, builds on accepted decisions, and is easy to change later.
- **Investigate first** (briefly, scoped to the actual problem) when the change touches several systems, introduces a new basic way of representing or storing data, or risks locking in a hard-to-change path.
- **Explicit architecture decision by the user** (recorded in docs/DECISIONS.md) for larger changes to the world model, the permanent representation of creator edits and regeneration, streaming and delivery of large worlds, and shared formats and systems that several future features will build on.

## Keep it simple
No general architecture without a concrete need: no managers or abstraction layers for their own sake, no universal WorldObject hierarchy, no general creator command system, no streaming infrastructure, no community platform or backend yet. Prefer concrete, readable code.

Still deferred until there is a concrete need and a scoped plan: a full creator editor, a community library of places, accounts/publishing/online infrastructure, full-scale streaming and geographic packaging, general content and modding systems. Existing GitHub issues keep their scope.

## Quality
- Run the relevant tests after changes (`game/tests/`, `game/tests/regression.sh`) and check existing features still work.
- Rendering must keep working in Godot's Mobile renderer (the user's iPad) and later in Compatibility (web export). Watch performance and visual regressions.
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

Use the smallest relevant role. These roles are thinking aids, not autonomous authorities.

## Status vocabulary
Hypothesis, Candidate, Experiment, Accepted, Rejected, Deferred. Defined in docs/WORKFLOW.md.
