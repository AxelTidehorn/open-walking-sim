# Architecture Hypothesis v0.2

Status: Hypothesis

This document describes the current architectural hypothesis. It is deliberately open and should be challenged by the working prototype. Accepted decisions live in docs/DECISIONS.md; current product scope lives in docs/PRODUCT_DIRECTION.md.

## Product model

Somewhere is a walking and photography experience set in believable places built from real geographic data.

The player-facing experience is:

**walk → notice → position → observe → compose → photograph → continue or return**

The camera is a first-class interaction because it turns looking at the world into an activity. The game does not currently require missions, scoring, collectibles or another external reward structure to make photography meaningful.

Creator tooling is a separate authoring path for improving and sharing places. It is not a second gameplay mode.

## Core pipeline

Real-world data
-> normalized world foundation
-> deterministic procedural generation
-> world/environment state
-> engine presentation
-> walking / observation / photography

Creator edits sit beside the generated foundation as author intent and are applied when creator functionality actually needs them. They are not part of the player loop.

The key separation remains: WORLD DATA IS NOT THE RENDERED SCENE.

## World layers

### Source
- location
- OSM-derived data
- elevation / terrain data
- geographic metadata

### Generated foundation
- terrain
- roads
- sidewalks
- buildings
- vegetation
- infrastructure
- semantic world information where it is useful

### Creator layer
- placed objects
- removed objects
- replacements
- local overrides
- decals
- graffiti
- vegetation changes
- authored structures

The creator representation remains undecided. Do not build a general editor or command framework until a concrete authoring need justifies it.

### World / environmental state
- time
- season
- weather
- precipitation
- wind
- temperature
- wetness
- snow / ice coverage

The exact serialization and dependency structure remain undecided.

## Deterministic generation

For a fixed source dataset, seed and generator version, the foundation should be reproducible. This matters for debugging, testing, future creator edits and sharing.

Do not solve generator migration/versioning until a concrete need appears.

## Semantic world model

Use semantic concepts where they help the generator and world-authoring work:
- Building
- Road
- Sidewalk
- Tree / vegetation population
- Fence
- LampPost
- BusStop
- WaterBody
- Forest
- Field

These are domain vocabulary, not a required universal class hierarchy.

## Detail strategy

Aim for high perceived detail, not maximum geometry everywhere.

Far: terrain, silhouettes, major structures, vegetation masses.
Medium: buildings, roads, trees, fences, street furniture.
Near: windows, doors, gutters, small vegetation, decals, dirt, surface variation.
Immediate: contact detail, player-scale cues and details worth photographing.

The important test is whether detail makes a real place more believable and more interesting to observe.

## Vegetation

Treat vegetation primarily as fields, distributions and efficient populations rather than thousands of gameplay objects. Implementation remains open.

## Environmental response

Prefer world-level environmental state with concrete consequences:

weather -> wind / grass / trees / particles / atmosphere

temperature -> snow / ice -> ground appearance / surface properties / movement

Do not build a general simulation framework. Add a dependency when a visible or player-facing consequence is actually valuable.

## Player and movement

Walking should make the world readable at human scale. Surface conditions may affect movement when there is a clear experiential payoff, but simulation is subordinate to the walking and photography experience.

The movement model remains concrete and changeable during prototype work.

## Photography

Photography is a core system, not a screenshot filter.

Relevant dimensions include:
- focal length
- perspective and composition
- aperture
- shutter speed
- ISO
- exposure
- focus distance
- depth of field
- lens character
- distortion
- flare
- chromatic aberration
- motion during exposure

The goal is believable photographic consequences that make observation and composition interesting. Scientific completeness is not a goal.

## Engine / platform

Godot 4 is accepted (D-003), with Mobile as the baseline renderer and web export still a later requirement. Do not reopen engine selection unless the user asks or a concrete requirement shows that the accepted decision no longer works.

## Early non-goals

Do not build merely because they might be useful later:
- missions / quest framework
- scoring / photo ratings
- collectibles / achievements
- XP / skill trees / progression systems
- multiplayer
- accounts / economy
- procedural NPC populations or dialogue systems
- survival/resource management
- full mod scripting
- online discovery
- custom user shaders/code
- massive asset libraries
- generic creator command frameworks
- general streaming infrastructure (loading one place's tiles as one walks is in scope: D-007)
- community platform or backend

Of issue #1's driving + hiking direction, one's own car within a town is built as an Experiment (D-035). Roads between towns are not.

## Current prototype focus

The current prototype is not trying to prove a future production architecture. It is trying to answer a simpler product question:

**Is it compelling to inhabit a believable real place, discover something worth looking at, and use a camera to observe and capture it?**

Prioritise experiments and features that improve:
1. being there;
2. discovering;
3. photographing;
4. returning.

A feature does not need to provide conventional game progression. It does need a clear relationship to the player experience described in docs/PRODUCT_DIRECTION.md.

## Core quality test

Can the world make an ordinary real place interesting to explore and photograph without requiring a constant stream of explicit objectives?

That is the current product leverage point.

## VJR relationship

VJR is a source of technical and geographic lessons, not a specification. It is especially useful for OSM processing, deterministic generation and efficient detail. Somewhere differs because it is experienced on foot at human scale and photography is central.

Do not copy VJR merely because a solution already exists there.

## Open architecture decisions

Since D-005 these are not gates before building. Each is decided when a concrete need makes it real, in proportion to the change (docs/WORKFLOW.md):

1. Coordinate and spatial representation
2. World data model
3. Streaming strategy (first answer for one place's tiles: D-007)
4. Procedural generation pipeline
5. Creator edit representation
6. Asset/material pipeline
7. Vegetation representation
8. Environmental simulation
9. Photography/render pipeline
10. Persistence/world serialization
11. Source data and licensing
12. Where authored visual variation enters the procedural pipeline
13. Interiors and what is merely visible versus enterable

Accepted decisions already include Godot 4 (D-003), the visual direction (D-002), and the current product/process direction (D-006).

Status words are defined in docs/WORKFLOW.md. Never describe a hypothesis as a decision.
