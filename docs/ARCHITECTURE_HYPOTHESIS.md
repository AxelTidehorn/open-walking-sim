# Architecture Hypothesis v0.1

Status: Hypothesis

This is the first architecture hypothesis. It is deliberately written to be challenged. NOTHING HERE IS LOCKED.

## Product model

Open Walking Sim is a walking and photography game set in places built from real geographic data. Presentation, detail, simulation and authored content create the experience.

- Game: walk, observe, experience time/weather/seasons, and use a detailed photographic camera. (Accepted, see docs/DECISIONS.md.)
- Creator tooling: a map-authoring tool, not gameplay. It lets people who enjoy building places refine generated structure with objects, vegetation, decals, graffiti, street furniture, structures and local overrides, and share the result. It exists for map authors and the project's openness.

## Core pipeline

Real-world data
-> World Foundation
-> Deterministic Procedural Generation
-> Creator Layer + World Simulation
-> Presentation
-> Walking / Weather / Photography

The key separation is: WORLD DATA IS NOT THE RENDERED SCENE.

## World layers

### Source
- location
- OSM-derived data
- elevation / terrain data
- geographic metadata

### Generated
- terrain
- roads
- sidewalks
- buildings
- vegetation
- infrastructure
- semantic world objects

### Creator
- placed objects
- removed objects
- replacements
- local overrides
- decals
- graffiti
- vegetation changes
- authored structures

### World state
- time
- season
- weather
- precipitation
- wind
- temperature
- wetness
- snow / ice coverage

The exact serialization format is undecided.

## Deterministic generation

For a fixed source dataset, seed and generator version, the foundation should be reproducible.

This matters for debugging, sharing, creator edits, testing and regeneration.

Generator migration strategy is undecided.

## Creator layer

Creator changes should preferably be stored as author intent rather than destructive edits to generated content.

Examples:
- place bench
- remove generated tree
- replace facade variant
- add graffiti
- change local vegetation

This should enable undo/redo, persistence, sharing and regeneration.

The exact command model is undecided.

## Semantic world model

Prefer semantic concepts over raw meshes:
- Building
- Road
- Sidewalk
- Tree
- VegetationField
- Fence
- LampPost
- BusStop
- WaterBody
- Forest
- Field

The renderer should be free to represent these efficiently.

## Detail strategy

Aim for high perceived detail, not maximum geometry everywhere.

Far: terrain, silhouettes, major structures, vegetation masses.
Medium: buildings, roads, trees, fences, street furniture.
Near: windows, doors, gutters, small vegetation, decals, dirt, surface variation.
Immediate: grass, contact detail, player interaction.

The target is a world that feels richer than the amount of authored geometry required.

## Vegetation

Treat vegetation primarily as fields, distributions and efficient populations rather than thousands of gameplay objects.

Grass should not become a collection of ordinary entities.

Implementation is undecided.

## Simulation

Prefer world-level environmental state.

weather -> wind field -> grass / trees / particles / atmosphere

temperature -> snow / ice -> ground appearance / surface properties / movement

Avoid scattering unrelated environmental logic through every affected object.

## Player

Movement should query environmental conditions such as:
- asphalt
- wet asphalt
- gravel
- grass
- mud
- snow
- ice
- wood
- water

Winter slipperiness should emerge from environmental state, not a special winter mode.

## Photography

First-class system.

Optics:
- focal length
- aperture
- lens characteristics
- distortion
- vignetting
- flare
- chromatic aberration

Exposure:
- ISO
- shutter speed
- aperture

Focus:
- focus distance
- depth of field

The goal is meaningful photographic consequences, not scientific simulation.

## Engine / platform

Do not lock to browser-first development yet.

Candidate directions:
- Godot
- Unreal Engine
- browser/WebGPU stack

Native-capable rendering is currently a hypothesis because of ambitions around vegetation, streaming, physics, environmental simulation, post-processing, photography and creator tooling.

The world format should not unnecessarily depend on a particular engine.

AI-assisted development is an engine criterion: text-based, diffable scenes and scripts can be read and changed by agents; binary assets (e.g. Unreal Blueprints / .uasset) largely cannot.

No engine has been selected. Unreal is deprioritised for the accepted look (D-002): its strengths do not serve a low-resolution, post-pass style, and its binary assets hurt AI-assisted work. The current test is experiments/08-godot-haze (Godot 4.5 carrying 04's look); browser/three.js remains the fallback.

## Candidate deep modules

Candidate modules:
- World
- WorldGenerator
- WorldEditor
- WorldStreamer
- Environment
- Player
- Camera

These are architectural candidates, not required classes. A better seam should replace them.

## Early non-goals

Do not build merely because they might be useful later:
- multiplayer
- accounts
- economy
- achievements
- procedural NPC populations
- complex AI
- full mod scripting
- online discovery
- custom user shaders/code
- massive asset libraries
- proprietary engine

## First vertical slice hypothesis

A small Moheda area, not the whole town:
- roughly 500 x 500 m
- real road layout
- limited buildings
- basic terrain and vegetation
- street furniture
- walking
- time of day
- small weather set
- wind
- creator placement
- persistence
- basic photographic camera

Success means:
1. recognizably grounded in a real place
2. believable at human scale
3. small details have large visual impact
4. walking and photography are enjoyable
5. a map author can refine the place without writing code, and the edits survive regeneration
6. architecture leaves room for much higher fidelity

## Core quality test

Can a small number of procedural rules and authored details produce a world that feels much richer than the amount of content actually created?

That is the project's main leverage point.

## VJR relationship

VJR is a source of lessons, not a specification.

Potential lessons:
- OSM world structure
- procedural roads/buildings
- deterministic generation
- efficient detail
- strong art direction

Open Walking Sim differs because the player is on foot, details are inspected at human scale, photography is central, environmental simulation matters more, creator authoring is first-class, and close-range believability matters.

Do not copy VJR merely because a solution already exists there.

## Decisions required before production code

1. Engine / rendering stack
2. Coordinate and spatial representation
3. World data model
4. Streaming strategy
5. Procedural generation pipeline
6. Creator edit representation
7. Asset/material pipeline
8. Vegetation representation
9. Environmental simulation
10. Photography/render pipeline
11. Persistence/world serialization
12. Art direction (look accepted as working direction, D-002; see docs/ART_DIRECTION.md)
13. Development/testing strategy
14. Source data and licensing (OSM is ODbL; elevation source and its terms not yet chosen). Licensing constrains world serialization and sharing. See experiments/01-osm-audit: OSM gives layout but no building heights, roofs, vegetation or street furniture.
15. Where authored visual variation enters the procedural pipeline (raised in Architecture Review 01).
16. Interiors: at minimum, visible and photographable through windows (fake interiors, e.g. interior mapping); enterable buildings are a later, hand-authored option. See art/moodboard/SYNTHESIS_01.md.

Status words are defined in docs/WORKFLOW.md. Never describe a hypothesis as a decision.
