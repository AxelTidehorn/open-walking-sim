# Somewhere

_Working title. The repository is still called open-walking-sim._

A walking and photography game set in procedurally generated real places.

<p align="center"><img src="art/promo/poster.png" width="380" alt="Poster"> <img src="art/promo/trailer.gif" width="480" alt="Trailer"></p>

Trailer as video: [art/promo/trailer.mp4](art/promo/trailer.mp4). Everything is rendered from the game itself (Experiment build, 2026-12-07).

> **Project status: Active Prototype Development** (docs/DECISIONS.md D-005). The current product direction is defined in docs/PRODUCT_DIRECTION.md (D-006). The game is developed in the Godot prototype in game/ by building, playing and improving it.
>
> The long-term architecture is not final: the world model, creator layer, persistence and streaming are still open and are decided step by step when there is a concrete need (docs/WORKFLOW.md).

## The idea

**The game is walking and photography.** Be somewhere, notice something, look at it more closely and use the camera to compose and capture it. Real geographic data, time, weather, seasons and environmental response make the place worth exploring.

**Creator tooling is not gameplay.** It is a map-authoring tool for people who enjoy building places, and part of the project's openness: anyone should be able to refine a generated place with objects, vegetation, decals, graffiti, street furniture and structures, and share it.

The goal is not photorealism. It is **believability through structure, detail, atmosphere, scale, lighting, material variation and environmental response**.

The current core loop is **walk → notice → position → observe → compose → photograph → continue or return**. Optional goals and progression (journeys, a living calendar, a field journal, route awards, equipment) are the direction since D-009 (#72), built phase by phase; photo scoring, XP and conventional reward loops stay out.

Moheda is the main showcase/test location. Sälka is a secondary prototype location used to test whether the experience carries to a radically different landscape.

## Core principles

1. World data is separate from rendered scenes.
2. Procedural generation is deterministic.
3. Creator changes are a separate layer over the generated foundation.
4. Semantic world objects matter more than individual meshes.
5. Art direction is controlled by the project, not by individual creators.
6. Detail should be generated intelligently and concentrated where the player can perceive it.
7. Simulation should produce coherent consequences across the world.
8. Photography is a first-class feature, not a screenshot button.
9. Walking and photography are the game. Creator tooling serves map authors and openness, not gameplay.
10. The player should be rewarded by discovering and observing the world, not by an imposed score loop.
11. Prefer deep, simple modules over a large framework of shallow managers.
12. Do not solve future problems before they are real.
13. No engine or platform decision is final until it has been evaluated against actual requirements.

## Current status

The implementation target is Godot 4 (D-003); game/ holds the active prototype.

The repository started documentation-first (research, architectural alternatives, art direction). Since D-005, features are built directly in `game/` and architecture is decided in proportion to the change.

See docs/PRODUCT_DIRECTION.md for current product scope, docs/ for the working design and prompts/ for instructions intended for Claude and other development/research agents.

The Swedish worldbuilding handbook starts with [how a place grows](docs/VARLDSBYGGE.md). [Part two](docs/PLACERINGSREGLER.md) covers placement, measurements and review examples. Both are design proposals. Part one is inspiration and review support, not a backlog.

## Important

The architecture document is a **hypothesis designed to be challenged**.

Do not interpret a proposal as an accepted implementation decision unless it is explicitly marked as accepted.

## AI-assisted development workflow

This project uses a lightweight, role-based AI studio workflow inspired by Claude Code Game Studios, but intentionally kept small. See docs/AI_STUDIO_WORKFLOW.md and the .claude/ roles and skills.

The roles do not make decisions or invent architecture by themselves. The project is user-directed.
