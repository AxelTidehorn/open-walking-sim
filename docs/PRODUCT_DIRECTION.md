# Product Direction — Current

Status: Accepted (D-006, 2026-12-10; extended by D-009, 2026-12-14; D-011, 2026-12-21)

This document describes the **current product goal** for Somewhere. It is intentionally narrower than the project's long-term possibilities. It should be the first reference when deciding whether a feature belongs in the game right now.

## The game

Somewhere is a walking and photography experience set in believable places built from real geographic data.

The player is not primarily trying to complete missions or optimise a score. The activity is to **be somewhere, notice something, and choose to look at it more closely**. Curiosity is the main motivation; optional goals are on the way (D-009, below), but a player can always play without one.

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

## Where it is heading (D-009, 2026-12-14)

The user has set the direction in issue #72: **journeys, a living calendar, discovery and optional goals**. In #72's order:

1. **Journeys** — choose a place and a date. Every walk starts as a session; the player decides whether to keep it as a journey (where they have been and what they did since it started), and can keep several. The player profile (gallery, field journal, awards, equipment) keeps everything the player has done, apart from journeys and photos. Everything done in a session counts in the profile, even if it is not kept. Instant season, weather and time switches belong to a free mode and the developer, never to a journey; free-mode photos are kept but count towards nothing. First version in build 22 (D-015, Experiment): a walk starts on one of the seasons' own days.
2. **Calendar and weather** — a few evenings that belong to their date (New Year, Walpurgis, Midsummer; D-031, Experiment); seasons that change continuously with date, latitude and height; weather that favours striking but plausible conditions in coherent sequences; no instant weather or season switch inside a journey. First version in build 23 (D-016): the date runs, the nearest of the fixed looks follows it, and the player can rest until dawn, midday, evening or the blue hour. Build 24 (D-017, Experiment): the weather follows a course over days. Build 26 (D-020, Experiment): the looks glide into each other day by day. Build 40 (D-025, Experiment): the air has a temperature, and long highs bring hot dusty days and bitter cold. Build 41 (D-026, Experiment): showers are seen coming and going, with washed air, steaming roads (build 42) and now and then a rainbow after them. Build 43 (D-027): the course is weighted for the light, so merely grey stretches are short.
3. **Discovery and a field journal** — birds, cars, wildlife, natural phenomena and local events, found by being in the right place at the right time. First version in build 25 (D-018, Experiment): a bullfinch in winter, written into the field journal when photographed.
4. **Journey awards** — badges, stamps and pins for real route coverage. First version in build 27 (D-021, Experiment): a cloth badge for walking all of Kungsleden through Sälka, over as many walks as it takes.
5. **Optional activities** — photo bingo, themed series, assignments. First version in build 29 (D-022, Experiment): a photo bingo of nine subjects in the gallery, where the player decides what each picture shows.
6. **Equipment** (Candidate) — new gear opens real photographic possibilities through the camera model. The first piece, a tripod, is there from the start (build 30, D-023).

Each part is a Hypothesis until it is prototyped and played, and #72 is split into focused issues one phase at a time, after the foundation work (prio:P0–P1).

Guardrails: no algorithmic score of a photo's artistic quality; progression is optional and plain exploration must stay enjoyable; no intrusive pop-ups or a map marker for every encounter; no grind, locked classes or forced assignments; existing camera features are not locked behind progression before the equipment design is agreed.

## What is not part of the direction

Do not invent gameplay systems beyond D-009 merely to make Somewhere look more like a conventional game. Still out:
- scoring or ratings of photographs;
- XP, levels or skill trees;
- NPC populations or dialogue systems;
- survival, hunger or resource management;
- narrative progression;
- a competitive leaderboard;
- a generic reward loop that is not tied to real exploration or photography.

Missions, collectibles and achievements are no longer excluded, but only in D-009's form: optional assignments, a field journal, and awards for routes actually walked. As an experiment, the player can hang a keepsake from the car’s rear-view mirror for a discovery or a trail badge (D-035).

## Creator tooling

Creator tooling is separate from gameplay.

It exists to improve and share places, not to give the player a second game mode. The creator layer remains important to the long-term openness of Somewhere, but it should not determine the immediate gameplay scope.

A first map editor exists since 2026-12-22 (D-013, Experiment): from the place picker one can remove a house, change its type, storeys or colour, turn it, choose its front, and set its plot's border, enclosure and opening. Since 2026-12-23 it also changes streets (type, surface with cobbles and setts among them, width, sidewalks, rows of trees, roadside bays, islands to wind between) and car parks, and draws car parks, ground laid with asphalt, gravel, cobbles or setts, foot and cycle ways, checks that the place still holds together, and exports the place's edits as a file. Since 2026-12-25 it also opens somebody else's file, to look at first and then take or not, and houses can be moved new houses and streets drawn, and single trees planted, moved and taken away. Other editing (the ground) is not built.

Build creator functionality when there is a concrete authoring need. Do not treat it as a requirement for the current player loop.

## Locations

Moheda is the main showcase/test location.

Sälka is a useful second place for testing whether the experience and visual direction survive a radically different landscape.

**Growing the world (D-007, 2026-12-12).** Building out more real places to explore is the point of the game. The first road between towns, Moheda–Vrigstad, is 28 km along roads 126 and 30, about 21 minutes: the real road and the real land beside it, 1:1, with four stretches of forest left out where one end looks like the other (D-038). The whole 45 km (D-037) took 35 minutes, which the owner found too long. Since D-038 (2026-12-27) one map of the whole country says where every place lies in the game, with shorter distances between them and all main roads, railways and rivers still joined (Experiment; Moheda–Vrigstad, Vrigstad–Jönköping, another 26 km with the first motorway and the first larger town, Moheda–Växjö, 24 km, Växjö–Kalmar, 44 km with the first town by the sea, Moheda–Värnamo, 37 km past Alvesta, and Värnamo–Jönköping, 40 km up the E4 past Skillingaryd and Vaggeryd, the last of it invented, and Alvesta–Växjö, which makes Värnamo–Växjö 50 km, are built on it, and the last two each close a ring; the map goes on from Småland, ring by ring, small places and larger towns mixed). The fjäll and Kungsleden stay at true scale and are built out in 2.4 km tiles that are loaded as one walks; the first step (Sälka plus one tile north towards Tjäktjapasset) is built. The road Moheda–Vrigstad is an Experiment: it can be driven or walked the whole way, with other cars, trucks and the towns' buses on it, and the paper map has a sheet of its own for it. It has two places to stop at for a walk or a photo (one of them invented), signposts, and lamps where people live. A first drivable car exists since 2026-12-25 (D-035, Experiment): the player's own, to drive about a town or to the next one, park and walk on from. It is a way to get to places to walk and photograph, not a driving game.

**Generated places (D-008, 2026-12-14).** The generator should build a new town from map data alone so well that only about 10–20 % of it needs hand work to feel real. Vrigstad and Jokkmokk (built with no hand edits) are the first test places besides Moheda; the exam is one-shot builds of places no one has tuned for, later also larger towns (needs tiling, not built). Bräcke (Jämtland: hills, a lake, a railway junction) is the first such exam place (2026-12-18): it is built and checked by `tests/test_generator.gd`'s `_clean` (the same pin-free checks as every place), but not tuned against and not in the start menu (`Areas.ALL`, not `ORDER`). Its first one-shot build failed 4 of 13 checks (worst: a footway "tunnel" under nothing dug trenches over half the town, and grass showed through a bridge's road); the fixes are general rules, not Bräcke edits, and it now passes them all. A new exam place is needed for the next round, since Bräcke has now been looked at.

**Current phase: existing places first (D-011, 2026-12-21).** The owner has paused generation of additional locations, including the next D-008 exam (#71), until explicitly released (released 2027-01-01 for Växjö–Kalmar and 2027-01-02 for Moheda–Värnamo and the E4 from there to Stigamo only). The four already playable locations are sufficient; Bräcke remains out of the player menu. Improve reliability, PC performance, a dedicated place picker (#129), existing surroundings and the photography loop. Then prioritise independent journeys (#79) and clock/calendar/weather (#80, #72), followed by discovery and optional activities. A place worth exploring and revisiting voluntarily (~30 minutes of enjoyable play as a qualitative milestone) matters more than a larger catalogue. Regional depth at the existing places (#120) is released since D-012 (2026-12-22), Sweden and the Nordics first; the urban research (#128) stays for later. D-007 and D-008 remain long-term goals.

**Long-term: places built by the people who come from them (D-014, 2026-12-23).** Anyone should be able to point at a place, get a first pass generated, correct it and contribute it; Europe first, the whole world as the hope. This is a direction, not current work: the pause above holds, and no community platform or map service is being built. Three rules hold already: nothing may require a Swedish source, new regional looks are data and not code, and a place must be able to become a package of its own.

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