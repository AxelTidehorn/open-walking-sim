# Product Direction — Current

Status: Accepted (D-006, 2026-12-10)

This document describes the **current product goal** for Somewhere. It is intentionally narrower than the project's long-term possibilities. It should be the first reference when deciding whether a feature belongs in the game right now.

## The game

Somewhere is a walking and photography experience set in believable places built from real geographic data.

The player is not primarily trying to complete missions or optimise a score. The activity is to **be somewhere, notice something, and choose to look at it more closely**.

The core loop is:

**walk → notice → approach / position → observe → compose → photograph → continue or return**

Walking gets the player through the place. Photography gives the player a reason to slow down, look carefully and make choices about what they see.

## What the camera is for

The camera is a **core interaction**, not a screenshot button and not merely a visual filter.

The player should be able to:
- notice a potentially interesting view;
- move closer or farther away;
- choose a perspective and focal length;
- choose what to focus on;
- work with available light, time and weather;
- wait for a better moment;
- take a photograph and keep it as a personal record of the place.

The game does not need to score the photograph for the act of finding, composing and capturing it to be meaningful.

A good photography feature therefore makes the player more attentive to the world rather than adding camera complexity for its own sake.

## What makes a place worth exploring

A place should give the player reasons to look around without requiring explicit quest content.

Important sources of interest are:
- believable everyday details;
- distinctive local structure and geography;
- changing light;
- weather and seasons;
- atmosphere and sound;
- things that become interesting when seen from the right position;
- contrasts between ordinary and visually striking moments.

The aim is not to make every corner spectacular. Ordinary places should sometimes become worth photographing because of **where, when and how the player sees them**.

## Current development priority

For the current prototype, prioritise features that improve one or more of these:

1. **Being there** — movement, scale, atmosphere, sound and environmental response make the place pleasant and believable to inhabit.
2. **Discovering** — the world gives the player reasons to wander, notice and investigate.
3. **Photographing** — the camera makes observation and composition interesting and gives the player meaningful photographic choices.
4. **Returning** — different light, weather, seasons or viewpoints can make a familiar place worth seeing again.

A feature does not need to serve all four. It should have a clear relationship to at least one.

## What is not required right now

Do not invent additional gameplay systems merely to make Somewhere look more like a conventional game.

The current scope does **not** require:
- missions or quests;
- scoring or ratings of photographs;
- collectibles;
- achievements;
- XP, levels or skill trees;
- NPC populations or dialogue systems;
- survival, hunger or resource management;
- narrative progression;
- a competitive leaderboard;
- a generic reward loop.

These are not forbidden forever. They are simply not part of the current goal unless the user explicitly changes the direction.

## Creator tooling

Creator tooling is separate from gameplay.

It exists to improve and share places, not to give the player a second game mode. The creator layer remains important to the long-term openness of Somewhere, but it should not determine the immediate gameplay scope.

Build creator functionality when there is a concrete authoring need. Do not treat it as a requirement for the current player loop.

## Locations

Moheda is the main showcase/test location.

Sälka is a useful second place for testing whether the experience and visual direction survive a radically different landscape.

**Growing the world (D-007, 2026-12-12).** Building out more real places to explore is the point of the game. Between towns, roads are shorter than in reality, as in a truck-driving game: the road and its landmarks recognisable, not every bend. The fjäll and Kungsleden stay at true scale and are built out in 2.4 km tiles that are loaded as one walks; the first step (Sälka plus one tile north towards Tjäktjapasset) is built. Shortened roads between towns and driving are not built yet; the driving part of issue #1 is still exploratory.

**Generated places (D-008, 2026-12-14).** The generator should build a new town from map data alone so well that only about 10–20 % of it needs hand work to feel real. Vrigstad and Jokkmokk (built with no hand edits) are the first test places besides Moheda; the exam is one-shot builds of places no one has tuned for, later also larger towns (needs tiling, not built).

## How to judge a proposed feature

Prefer a simple question:

> Does this help the player inhabit, discover or photograph a believable place?

If yes, build or investigate it in proportion to the technical risk.

If it does not, ask why it belongs in Somewhere before building it.

Do not reject a useful feature merely because it lacks a traditional game mechanic. Do not accept a feature merely because it is technically impressive.

## Relationship to architecture

This document defines product direction, not implementation architecture.

The current architecture remains deliberately open where the project has not learned enough to make a durable decision. Do not invent systems, abstractions or infrastructure just to support hypothetical future scope.

When a concrete feature reveals an architectural need, investigate that need and record any accepted decision separately in docs/DECISIONS.md.

## Documentation rule

The current product direction is part of the project's working contract.

If implementation, research, testing or user feedback changes the **scope, product goal, core loop, non-goals, feature status, or an accepted design/architecture decision**, update the relevant documentation in the **same change**.

Do not leave the repository describing an older scope after the code has moved on.

If the change is important enough to alter project direction, record it as a new decision in docs/DECISIONS.md rather than silently rewriting history.

Historical experiment notes may remain historical; they should not be treated as the current direction.