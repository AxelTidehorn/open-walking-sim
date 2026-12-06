# Open Walking Sim — Claude Project Guide

This repository is in pre-production. It is intentionally documentation-first.

## Non-negotiable
Do not write production game code until the pre-production gate says the work is ready.

The engine, world model and art direction are hypotheses until explicitly accepted in docs/DECISIONS.md.

## Product
Walking and photography are the game. Creator tooling is a map-authoring tool for map authors and openness, not gameplay. See docs/DECISIONS.md.

## Read first
1. README.md
2. docs/WORKFLOW.md
3. docs/DECISIONS.md
4. docs/ARCHITECTURE_HYPOTHESIS.md
5. docs/ART_DIRECTION.md
6. relevant prompt
7. art/moodboard/README.md for visual work

## Collaboration
Use: Question → Options → Evidence → Recommendation → User decision → Write → Verify.

The user is the final creative decision-maker. Never turn a hypothesis into a decision silently.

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

## Current phase
Pre-production, building to learn. The look (D-002) and engine (D-003, Godot 4) are accepted.

On 2026-12-06 the user chose to shape the style by building: `game/` is a vertical slice with status Experiment, not production. The world model, creator layer, persistence and streaming are still hypotheses. Keep `game/` concrete and simple, and do not build abstractions for them yet.

Rendering must keep working in Godot's Mobile renderer (the user's iPad) and later in Compatibility (web export).
