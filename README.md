# Open Walking Sim

A procedural world-building and photography sandbox built around real places.

> **Project status: pre-production / architecture exploration.**
>
> Nothing in the current architecture is considered final. No production code should be written until the architecture, engine choice, world model, rendering strategy, art direction, and development workflow have been reviewed.

## The idea

Open Walking Sim combines two equally important experiences:

- **Create:** start from a real-world place generated from geographic data, then art-direct it with objects, vegetation, decals, graffiti, street furniture, structures, and other details.
- **Explore:** walk through the resulting world, experience time, weather, seasons and environmental simulation, and use a physically-inspired photographic camera.

The goal is not photorealism. It is **believability through structure, detail, atmosphere, scale, lighting, material variation and environmental response**.

Moheda, Sweden is intended as the first showcase location, but Moheda is a test case rather than the product.

## Core principles

1. World data is separate from rendered scenes.
2. Procedural generation is deterministic.
3. Creator changes are a separate layer over the generated foundation.
4. Semantic world objects matter more than individual meshes.
5. Art direction is controlled by the project, not by individual creators.
6. Detail should be generated intelligently and concentrated where the player can perceive it.
7. Simulation should produce coherent consequences across the world.
8. Photography is a first-class feature, not a screenshot button.
9. Creating a world should be as enjoyable as exploring it.
10. Prefer deep, simple modules over a large framework of shallow managers.
11. Do not solve future problems before they are real.
12. No engine or platform decision is final until it has been evaluated against actual requirements.

## Current status

There is currently no implementation target.

This repository intentionally starts with documentation, research, architectural alternatives, art direction and pre-production review.

See docs/ for the working design and prompts/ for instructions intended for Claude and other development/research agents.

## Important

The architecture document is a **hypothesis designed to be challenged**.

Do not interpret a proposal as an accepted implementation decision unless it is explicitly marked as accepted.
## AI-assisted development workflow

This project uses a lightweight, role-based AI studio workflow inspired by Claude Code Game Studios, but intentionally adapted to the project's pre-production needs. See docs/AI_STUDIO_WORKFLOW.md and the .claude/ roles and skills.

The framework does not select an engine, invent production architecture, or authorize implementation by itself. The project remains documentation-first and user-directed.
