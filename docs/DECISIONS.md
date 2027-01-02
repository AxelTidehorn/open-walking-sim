# Architecture Decisions

Product, engine, process and important scope decisions are recorded below. The current product direction is summarized in docs/PRODUCT_DIRECTION.md. The world model and most of the architecture are still open; they are decided step by step as concrete needs arise (D-005).

When a decision is made, record:
- Date
- Decision
- Context
- Alternatives considered
- Evidence
- Consequences
- What remains uncertain

Do not rewrite history to make an old decision look inevitable.

---

## D-001 — Walking and photography are the game; creator tooling is not gameplay

- Date: 2026-12-05
- Status: Accepted
- Decision: The game is walking through and photographing believable places built from real geographic data. Creator tooling is a map-authoring tool for people who enjoy building places and for the project's openness. It is not part of gameplay.
- Context: The initial documents, largely generated in one pass, described creation and exploration as "two equally important halves". That did not reflect the user's intent.
- Alternatives considered: creator and explorer as equal gameplay halves (rejected: not the intent, and the largest scope risk).
- Evidence: user statement.
- Consequences: Gameplay, art and performance priorities follow walking and photography. The creator layer stays in the architecture (author intent separate from the generated foundation, edits that survive regeneration) because map authors and openness depend on it, but it need not be fun as a game mode.
- What remains uncertain: how much creator tooling the first vertical slice needs; what "openness" requires in practice (sharing format, licensing, contribution flow).

---

## D-002 — Visual direction: the haze look of experiment 04

- Date: 2026-12-06
- Status: Accepted (as working direction; the user may revisit it)
- Decision: The visual direction going forward is the look of experiments/04-haze-look, in the style of reference IMG_0368: a hard per-time-of-day palette, depth from flat haze layers, stepped round halos around light, dusty light cones and sun shafts, strokes kept inside surfaces, procedural pixel detail per material, and grain. Its baseline is blue hour, 480 rows, palette on, dither on, light effects on, medium grain, 40 mm.
- Context: Six look experiments (02–07) were built. The user chose to explore 04 further, iterated on it (controlled strokes, cars, seasons) and then chose it as the direction: "until I lose focus and think of something else".
- Alternatives considered: 02 film (too distracting; lens ghosts kept for a possible special mode), 03 pixel texture, 05 hybrid of 03 and 04, 06 flat Hopper, 07 gouache. Not rejected; parked.
- Evidence: user choice after seeing 02–07 side by side, and four iterations on 04. On 2026-12-06 the user confirmed it looks good in motion on their own machine and is "close enough to a vision I want to chase".
- Consequences: Art direction, references and further look work build on 04. docs/ART_DIRECTION.md is rewritten around 04 (2026-12-06). The user wants to shape the style further by building, not by more isolated look tests.
- What remains uncertain:
  - This accepts the look, not the technique. 04's unlit-scene, one-screen-space-lighting-pass method and three.js are still Experiment, not an engine or rendering decision.
  - Frame rate on a real GPU is not measured. Lamp popping at the 24-lamp limit is not judged.
  - Whether the look holds in daylight and across seasons as well as at blue hour.
  - Surface detail is generic procedural pattern; how place-specific detail fits the look is open.

---

## D-003 — Engine: Godot 4

- Date: 2026-12-06
- Status: Accepted
- Decision: Somewhere is built in Godot 4. The Mobile renderer is the baseline: it runs on the user's iPad and on PC. Forward+ is used only where a feature needs it. A web export (Compatibility renderer, WebGL 2) is a requirement, so the game can be shared with friends via a link, probably on itch.io. That work is deferred until the build is further along.
- Context: The look is accepted (D-002), and the user wants to shape it by building. Their work computer cannot run 3D. Their iPad Air (M4) runs 04 well and runs Godot through Xogot, a third-party editor.
- Alternatives considered:
  - Browser/three.js (experiment 04's stack). It can be shared instantly, but it has no editor and no engine lights, and everything would have to be built by hand. Kept as the fallback, not rejected.
  - Unreal. Rejected: its strengths (Nanite, Lumen) do nothing for a low-resolution, post-processed style, and its binary assets hinder AI-assisted work.
- Evidence: experiments/08-godot-haze.
  - It reproduces 04's look in Godot (compare.jpg).
  - The user ran it on the iPad (Xogot, Godot 4.7.2, Mobile renderer): "everything looks good", a stable 60 fps in every season and light.
  - The user finds the workflow (fetch files, open in Xogot, run) smooth enough.
- Consequences:
  - Production work happens in Godot, with text scenes and GDScript.
  - The next step moves the world generator from 04's JavaScript into Godot.
  - Rendering choices must keep working in the Mobile renderer, and in the end in Compatibility.
- What remains uncertain:
  - **Web export.** In Compatibility the post pass reads a near-black scene and wrong distances. A fix is likely, for example reading the scene from its own viewport, but it is not done. If the web build cannot carry the look, this decision is revisited.
  - **The iPad workflow** depends on Xogot, a third-party app. There is no official Godot editor for iPad.
  - **Headroom.** 60 fps is probably the display cap, so the margin above it is unknown. Only a scene of about 1 km² has been tested.
  - **Sun shafts.** Golden-hour sun shafts lack the shadow structure 04 has. Partly closed 2026-12-19 (Experiment): the post pass reads shafts from the depth buffer (game/README.md, Sun shafts from the depth buffer), so only what the frame shows casts them. A depth map of the game's own from the sun gave much the same picture for an extra pass (+254 draws when redrawn) and was not merged.
  - **PC.** The Forward+ path is untested on a real GPU.


---

## D-004 — A second place: the Sälka fjäll tile (Experiment)

- Date: 2026-12-07
- Status: Experiment (not Accepted). The world model stays a hypothesis; this adds one concrete second place, not an abstraction.
- Question: does the look (D-002) carry a landscape that is nothing like Moheda, and what does a "go there" start screen cost?
- What was built: `game/data/salka.json` (OSM and terrain round STF Sälka fjällstuga on Kungsleden, which the user knows well), `FjallGenerator`, a start choice in the menu, and the sun, clock and air clearness following the place (68° N: midnight sun in July, a low sun at noon in January). Rationale and the longer driving-and-hiking idea: issue 1.
- Evidence so far: still pictures in Vulkan (lavapipe) in the Mobile renderer, all seasons; `tests/test_fjall.gd`. Not measured: iPad performance (the tile is ~470 k triangles and builds in ~7 s on a fast PC), Compatibility/web.
- What remains uncertain: whether the heights are good enough (a 30 m surface model, sharpened with procedural crags, not the real shape of the Sälka peaks); the loading time on the iPad; whether summer snow and the far rings read as mountains at the look's resolution.
- Update (same day): the user asked for mapped contours; Lantmäteriet is not reachable from the build machine, so the near grid comes from ArcticDEM (2 m, open) instead of the 30 m Terrarium model. The tile shrank to 2.4 km at 6 m (~590 k triangles, ~12 s build on a fast PC) to keep the triangle count. Boulder fields and loose stones are procedural, placed by noise, slope and altitude; they are not mapped.

---

## D-005 — Process: from pre-production to Active Prototype Development

- Date: 2026-12-09
- Status: Accepted
- Decision: The pre-production study ends as the active development phase. Somewhere moves to **Active Prototype Development**: real game features are built directly in the existing Godot prototype (`game/`) without an architecture study before each one. The architecture grows with the game, and decisions are made when practical experience makes them well-founded. This is not full production, and the long-term architecture is not finished.
- Context: The product idea (D-001), the look (D-002) and the engine (D-003) are accepted. A playable prototype with two places (Moheda; Sälka, D-004) has walking, world generation, photography, weather, seasons, sound, music and traffic, and has been tested on the target platform, the iPad. The linear pre-production workflow required most of the architecture to be decided before features could be built, while several of those decisions need experience from implementation: a catch-22 the user no longer wants the project to be stuck in.
- Alternatives considered: keeping the pre-production gate with experiments per feature (rejected by the user: it holds the game back); full production (not chosen: the architecture is not ready for it).
- Evidence: user decision as project owner, based on the state of the prototype.
- Consequences:
  - New features may be implemented directly in `game/`; a separate experiment per feature is not needed. Temporary solutions and replacing earlier implementations are allowed. Unverified features keep status Experiment.
  - Architecture work is proportionate (docs/WORKFLOW.md): build directly when a change is local, builds on accepted decisions and is easy to change; investigate first when it touches several systems, introduces a new basic data representation or risks lock-in; an explicit, recorded user decision for larger world-model changes, the permanent representation of creator edits and regeneration, streaming and delivery of large worlds, and shared formats several features will build on. Investigation is scoped to the problem at hand.
  - The simplicity principles stay: no general architecture without a need, no managers or abstraction layers for their own sake, no universal WorldObject hierarchy, no general creator command system, no streaming infrastructure, no community platform or backend yet.
  - Still deferred until a concrete need and a scoped plan: a full creator editor, a community library of places, accounts/publishing/online infrastructure, full-scale streaming and geographic packaging, general content and modding systems. Existing GitHub issues keep their scope.
  - Quality stays: relevant tests after changes, Mobile renderer and iPad checks, attention to performance and visual regressions, verified results kept apart from assumptions and open questions.
  - CLAUDE.md, README.md, docs/WORKFLOW.md, docs/AI_STUDIO_WORKFLOW.md, game/README.md, the roles and skills in .claude/ and prompts/README.md are updated to match. D-001 to D-004 are unchanged.
- What remains uncertain: the world model, creator-edit representation, persistence and streaming are still hypotheses and are decided when a concrete need arises. Where the line between "investigate first" and "explicit decision" falls in practice will be learnt case by case.


---

## D-006 — Current product direction: inhabit, discover and photograph real places

- Date: 2026-12-10
- Status: Accepted
- Decision: The current product goal is a walking and photography experience in believable places built from real geographic data. The core activity is walk → notice → position → observe → compose → photograph → continue or return. The camera is a core interaction for observing and capturing the world, not merely a screenshot feature. Traditional game systems such as missions, scoring, collectibles, achievements, XP, skill trees, narrative progression, survival systems and competitive leaderboards are not part of the current scope unless the user explicitly changes the direction.
- Context: D-001 established walking and photography as the game and separated creator tooling from gameplay. The prototype now has a substantial walking and photography implementation, and the next development question is how to make inhabiting, discovering and photographing places more compelling rather than how to add conventional game mechanics.
- Alternatives considered: adding a conventional reward/mission loop to give photography an explicit purpose (deferred: not currently needed); making creator tooling a second gameplay mode (rejected by D-001); treating photography as optional presentation (rejected: it is a core interaction).
- Evidence: current playable prototype, D-001, the implemented photo camera/gallery, and the user's current direction stated on 2026-12-10.
- Consequences: Feature decisions should be judged by whether they improve being there, discovering, photographing or returning to a place. Creator tooling remains separate from gameplay. Issue #1's driving/hiking concept remains exploratory rather than current scope.
- What remains uncertain: the exact balance between spontaneous exploration, photographic challenge and future forms of motivation; no conventional progression system is required while this is explored.
- Documentation: docs/PRODUCT_DIRECTION.md is the canonical current-scope summary. Changes that alter scope or product intent must be recorded in a new decision rather than silently rewriting history.

---

## D-007 — Larger worlds: real places joined by shortened roads; the fjäll at true scale, in tiles

- Date: 2026-12-12
- Status: Accepted (the direction, by the user). The technique is an Experiment, built in steps.
- Decision: Somewhere grows by building out more real places to explore. Between towns, roads are shorter than in reality, as in a truck-driving game: the road and its landmarks should be recognisable, but not every bend is needed. The fjäll and Kungsleden are **not** shortened: they stay at true scale. A long true-scale stretch (Kungsleden from Singi to Tjäktja is ~4 × 22 km round the trail) is too large to build at once, so it is cut into tiles that are loaded as one walks.
- How (Experiment, step 1 built 2026-12-12): a place's tiles are 2.4 km squares on one grid in the place's own projection (`tools/build_world.py <area> --tile=i,j` → `data/<area>_i_j.json`), each built by the place's generator in its own metres and moved into place by `WorldView`. The tiles share one height zero and read the same 6 m medians of Lantmäteriet's 1 m model, with 30 m of data past each edge, so the ground, its colour and the water levels (worked out over whole waterways in the data step) meet at a seam. Each tile draws only its own square and hangs a skirt from its edge. The first far ring is Lantmäteriet's model too (every 30 m), cut per tile square; the pieces under loaded tiles are left out. Height, ground kind, water and collision are asked of the tile one stands on.
- Steps: 1. Sälka plus one tile north towards Tjäktjapasset, both built at the start (done). 2. Load and unload tiles while walking, and measure the hitch, in the container and on the iPad; distant tiles drawn coarse. (Loading and dropping built 2026-12-18, Experiment: a tile within 800 m is built on one background thread and added a few ms a frame, dropped past 1.4 km; game/README.md, Tiles while walking. Not yet measured on a PC; distant tiles drawn coarse not started.) If building in the background stutters, a disk cache of built tiles (still undecided) or building them ahead. 3. The rest of the tiles to Tjäktja and Singi (~1.5 MB of data each).
- Alternatives considered: shortening the fjäll along the trail (rejected by the user); one larger single map without tiles (too large to build at once on the iPad).
- Consequences: streaming of one place's tiles is now in scope (it was a non-goal in D-006's list); continent-scale streaming, packaging and a place library stay deferred. The first shortened road between towns is D-037.
- Shortened roads, investigated 2026-12-26 with a prototype; the road was then built the same day, and replaced by the whole real one later that day (D-037, whose numbers replace these where they differ). The road Moheda-Vrigstad is 45 km (Torpsbruk, road 126, then Rv 30 past Lammhult and Hjälmseryd) and runs north nearly all the way, so whole stretches can be left out and the real 2.6 km squares that remain moved together, without turning any of them: the sun and the compass stay right. Tried in a throwaway copy with one square between the towns (Hjälmseryd, 57.24817, 14.51323), each piece moved in x, z and height so that the road meets: about 5 km in all, some four minutes at 80 km/h.
  - Measured in the container, headless (script time only, no GPU): driving the whole way at 80 km/h, 4 of 32,614 frames took over 16.7 ms, the worst 30 ms. Hjälmseryd was built on the thread in 19 s, Vrigstad in 42 s. With loading from 1000 m Vrigstad was ready only as one reached it, so it has to start earlier. Memory peaked at 2.2 GB with all three pieces in; the first piece is never dropped today.
  - Seen in the Mobile renderer: the road is unbroken over both seams. At Hjälmseryd-Vrigstad only the asphalt's colour changes. At Moheda-Hjälmseryd the lines and a junction do not fit, and the road goes from 6.5 to 8.2 m. The ground beside the road steps by up to 4 m and 9 m within 60 m of it and has to be evened out (`_lift` does this towards the fjäll's far ring).
  - With built tiles kept on disk (D-036, build 65; same container, read on a thread, headless): Hjälmseryd 21.7 s built, 0.65 s read, 34 MB; Vrigstad 40.1 s, 1.3 s and 68 MB; worst frame while reading 7.6 ms. So only the first drive waits for building. A piece's place in the chain has to be added when it is put into the world, not written into the file, so that the same Vrigstad serves both as a start and as the end of a road.
  - For issue #201 (prebuilt tiles and regional packs, a later investigation): a built 2.6 km square takes 34-68 MB, its source data about 0.3 MB gzipped. Of the built file the grass ground's mesh is 29-44 %, all instanced things (trees, plants, props) 13 %. As the files are now it is the ground, not the vegetation, that is worth making on the player's computer or packing tighter. Two squares only, no mountain and no dense town.
  - Not solved: traffic, buses, birds, people and the train belong to the first piece only; saves, the paper map and the place's name know one place; frames and memory on a real computer.
- What remains uncertain: building a tile while walking without a visible hitch (GDScript does not scale across threads in this build, README); the iPad's memory and frame cost with several measured tiles in view (two tiles draw up to ~0.64 M triangles at Sälka's spawn, against ~0.35 M for one).


---

## D-008 — Generated places: a new place should need hand work on only ~10–20 %

- Date: 2026-12-14
- Status: Accepted (the goal, by the user). The method is an Experiment.
- Decision: The generator is judged by how a place it builds from map data alone (OSM, Lantmäteriet's ground model, NMD land cover) looks and feels with no hand edits. The target is that the author then has to fix only about 10–20 % of a town to make it feel real and free of major misses. The last test is to build places the generator was never tuned for in one shot: small ones like Vrigstad and Jokkmokk, and later somewhat larger towns.
- How: (1) a new place is one line in `tools/build_world.py` and `world/areas.gd`; (2) `tests/review.sh` renders the same standard viewpoints in every place (`tools/review_views.py`) and each miss is classed as missing or wrong map data (hand work, by design), a wrong generator rule, or a kind of thing that is missing; (3) rules are fixed by frequency and visibility, in general form only, with no place-specific code in the generator; (4) every benchmark place is rebuilt after a change and checked with `tests/world_hash.gd`, the invariant tests and a new review sheet. Since 2026-12-19 also with the glitch sweep `tests/sweep.gd` (Experiment): it finds z-fighting, ground through surfaces, holes and objects floating or sunk in any place without knowing what to look for, so a new place gets it before its review sheet, and each new kind of fault it finds becomes a general rule fix. Measurements are kept in docs/ (BASELINE_01 onward). Since 2026-12-19 (the user): (5) a new place's bus lines are checked against the real ones: `build_world.py` takes OSM's bus routes and prints where its lines come from, warns when OSM has none, and those are then looked up in the operator's timetable and added by hand (missing map data, like Moheda's 142 and 113); guessed lines are only a stopgap (game/README.md, Regional buses).
- Context: Until now every rule was tuned on Moheda alone, so nothing could show whether the rules generalise. Vrigstad and Jokkmokk, built with no edits, showed it quickly: the generator had no road class for a primary road and gave a church the shape of any building.
- Alternatives considered: tuning further on Moheda only (rejected: it only measures overfitting); hand-building each new place (this is what the 10–20 % is for, but not 100 %).
- Evidence: docs/BASELINE_01_VRIGSTAD_JOKKMOKK.md and docs/BASELINE_02_AFTER_FIRST_FIXES.md.
- Consequences: Vrigstad and Jokkmokk have been seen and tuned on, so they are now development places; the exam needs places nobody has looked at yet (to be named by the user). Hand edits stay out of the generator: their representation (a file of corrections per place that survives regeneration) is an explicit architecture decision and is not made here. Larger towns need tiling and LODs for towns (an extension of D-007): not started.
- What remains uncertain: the 10–20 % cannot be measured without someone who knows the place marking the misses; whether open data (laser, orthophoto, NVDB) can replace the generator's guesses of building height, roof and kind; how large a town the iPad can carry.


---

## D-009 — Direction: journeys, a living calendar, discovery and optional goals (#72)

- Date: 2026-12-14
- Status: Accepted (the direction, by the user). Every part is a Hypothesis or Candidate until it is prototyped and played; the order and the open questions below are not decided.
- Decision: Somewhere is heading towards the design in issue #72: an exploration and photography game in real places where curiosity is the main motivation, with optional goals and lasting progression. A player can always play without a goal, but should never lack one when they want it. The parts, in #72's order: (1) journeys: choose a place and a calendar date, several saved journeys and throwaway sessions, with a player profile (gallery, field journal, awards, equipment) kept apart from journeys and photos; (2) a continuous calendar and seasons from date, latitude and height, and weather that favours striking but plausible conditions in coherent sequences, with no instant weather or season switch inside a journey; (3) a shared discovery system and field journal (birds, cars, wildlife, phenomena, local events); (4) awards for real route coverage (badges, stamps, pins); (5) optional activities such as photo bingo and themed series; (6) equipment that opens real photographic possibilities (Candidate).
- Guardrails (from #72): no algorithmic score of a photo's artistic quality; progression is optional and plain exploration must stay enjoyable; no intrusive achievement pop-ups and no map marker for every encounter; no grind, locked classes or forced assignments; existing camera features are not removed or locked behind progression before the equipment design is agreed; reuse the existing atmosphere, camera, world and save systems; iPad budgets (#18) hold.
- Context: D-006 left "future forms of motivation" open and kept missions, collectibles, achievements and progression out of scope unless the user changed the direction. The user did on 2026-12-14, after an owner discussion recorded in #72. The capture note beside each photo (#40) and returning to a photo's spot (#41) are the first pieces it builds on.
- Alternatives considered: staying with D-006's goal-free scope (the user wants optional goals and progression); a conventional mission and reward loop (rejected: curiosity stays first, rewards follow real exploration and photography).
- Consequences: this extends D-006, it does not replace it: the core loop, the camera as a core interaction and the judging question in docs/PRODUCT_DIRECTION.md stand. The non-goals list there is updated. Foundation work comes first (prio:P0 and P1: device baselines #11, D-008, test safety); #72 is prio:P3 and is split into focused issues phase by phase, starting with journeys and the calendar. The Y key's instant season switch becomes a development and free-mode tool once journeys exist. Photo scoring, XP and levels, NPC dialogue, survival, narrative progression and leaderboards stay out.
- Answered by the user, 2026-12-14 (in #72): the **profile** keeps everything the player has done; a **journey** keeps where the player has been and what they did since it started. Every walk starts as a session, and the player decides whether to keep it as a journey. Instant switches of season (the Y key), weather and time are a development tool and belong to a **free mode**, never to a journey. Everything done in a session or a journey counts in the profile, also when the session is discarded (that only drops its place, time and weather). In free mode photos are kept, but nothing counts towards the field journal or awards.
- What remains uncertain: how a journey's date runs; the time scale of a multi-day hike; how an observation is recognised and what counts as evidence; route definitions and award criteria; the equipment catalogue, the starting camera and whether unlocking uses rewards or something else; whether free mode has all equipment.


---

## D-010 — Platform: PC is the main platform; the iPad is only the user's test device

- Date: 2026-12-16
- Status: Accepted (by the user)
- Decision: The game's main platform is PC. The iPad (and mobile in general) is not a target platform; it is the device the user happens to have at hand. D-003's wording "runs on the user's iPad and on PC" was read as making the iPad a target, which was a misunderstanding. The Mobile renderer stays the baseline renderer (D-003) and web export (Compatibility) stays a later requirement; neither depends on the iPad.
- Context: Asked whether device baselines (#11) were needed, the user said they have noticed no problem on the iPad, will not spend effort on iPad measurement, and that PC would have been a different matter.
- Consequences: Do not build iPad-specific work, device tiers or minimum-device budgets. Optimise what is cheap and does not worsen the look; do not trade visual quality for mobile performance. #11 is deferred; its iPad measurements (and the dependent "guesses" in #45, #14, #19, #16, #12, #13, #46, #67) wait for a PC-based measurement or a reason to measure. `tests/bench.sh` budgets stay as alarms, not device limits.
- What remains uncertain: the actual performance on a typical PC; whether anyone else's hardware will matter once the game is shared (web export).

---

## D-011 — Existing places first; separate place picker (#129)

- Date: 2026-12-21
- Status: Accepted (direction, by the owner); picker implementation is an Experiment until played.
- Decision: Pause new place generation, including additional D-008 one-shot exam places (#71), until the owner explicitly lifts the pause. The four playable places are enough for the current phase; Bräcke remains a regression/held-out place only. The main menu must not grow with the number of places: New walk opens a separate picker using the existing playable-place list, with a preview and explicit confirmation. No world load or save mutation just for browsing. An atlas is a future option, not today's scope.
- Order: stabilise startup, place switching, saves/photos and PC performance (D-010); clean up UI and polish existing locations; independent journeys (#79), then clock/calendar/weather (#80, #72); then discovery, field journal and optional activities. Preserve the summer-to-winter photo milestone (#41, #59). Moheda and Sälka are the contrasting player experience; Vrigstad and Jokkmokk continue to exercise general rules.
- Evidence to seek: people want to spend time (~30 minutes as a qualitative playtest goal) exploring an existing place and voluntarily revisit in different conditions. This is a product review, not a hard timer or an automatic release gate.
- Consequences: D-007 and D-008's long-term goals and the regional/urban research are retained; runtime expansion (#120, #128) is deferred. No new location is added in this phase without owner approval. Do not trade the visual direction away for an iPad-specific target. No new persistence architecture is decided by this picker.
- Changed 2027-01-01: the owner lifts the pause for the road Växjö–Kalmar and Kalmar itself ("Ja, kör på med allt och bygg Växjö–Kalmar", to a question that named the pause). It stands for other new places until the owner says otherwise; Värnamo is suggested next, not decided.
- Changed 2027-01-02: lifted in the same way for the road to Värnamo and Värnamo itself ("Kör på med Värnamo"). It stands for all other new places.

---

## D-012 — Regional depth at the existing places, Sweden and the Nordics first (#120)

- Date: 2026-12-22
- Status: Accepted (direction, by the owner); the implementation is an Experiment.
- Decision: The owner lifts D-011's pause on #120 for the existing places: bring the regional research (`experiments/09-regional-data`) into the generator, Sweden and the Nordics first, and go deep rather than wide. The pause on new places (#71) and on the urban work (#128) stands, so other Nordic regions wait until a place there exists.
- How: the place's coordinates pick its region from `game/data/regions.json` (2026-12-22, Experiment; before that the place named it in `Areas.ALL`); `world/region.gd` reads what is common there and decides the age of each block. It is a default for houses the map only calls "yes": map types, named places and mapped floor counts win. Bräcke has no region, so it stays held out.
- Facts first: what each building is (villa, terrace, flats, outbuilding, industry) comes from Lantmäteriet's Byggnader (CC-BY-4.0) for 91-98 % of the buildings. The owner then approved adding the buildings OSM lacks (726 in Moheda, 237 in Vrigstad, 736 in Jokkmokk, most of them outbuildings) and putting Moheda right: its OSM buildings lay 12.5 m too far west and 3 m too far north, and so did a quarter of its roads. `tools/lm_align.py` moves a road only where the ground model and the true houses say it lies off; the rest, and the railway, stay.
- Corrected 2026-12-28 (build 85, after the owner saw houses on each other and in the road by the shop in Moheda): not all of Moheda lay off. OSM's middle of the village was true, and moving it 12.5 m too put houses into each other and out in Växjövägen. `lm_buildings.py` now tries each neighbourhood where it is and where the shift puts it (`lies_off`), and in a place that lies off it takes Lantmäteriet's outline where OSM's is another one and leaves out houses Lantmäteriet does not know that stand on one it does. Redone for Moheda and the square north of it (mv01). `test_region.gd` fails if houses stand on each other in a place. The square north of Moheda (mv01) was put right 2027-01-01: NVDB's centre lines show that the road past the farms lay 9 m too far west and that `lm_align.py` had wrongly moved Kornvägen and Gamla Notterydsvägen 12 m east. `road_nvdb.py` laid 22 of its 79 roads on NVDB's line; none goes through a building now. Moheda followed the same day (build 94): 19 of its streets, the ones in the villa quarters that ran close to or through houses, lie on NVDB's line, and a works road between two halls that NVDB does not know was drawn by hand; no house was moved. The streets in the middle, where much is set out by hand, are left where they were though some lie a few metres off. The filling station by the bridge (DinX) was put right by hand in `moheda.json`: Lantmäteriet has no roof over pumps, so the tool had moved it against the workshop and the station's point with it. A new `moheda.json` from OSM needs that again (`test_generator.gd` tells). The river lay off too: from Växjövägen's bridge and a kilometre south OSM draws it some 6 m west of the valley in Lantmäteriet's heights, so the game dug it into the station's yard. Its line and shores there are moved to the valley (8 m at the bridge, 6 m down to z = 985, nothing by 1150 and nothing north of the bridge).
- Roads (2026-12-22, Experiment): lines, delineator posts and snow stakes follow Trafikverket's rules and NVDB's traffic counts and posts (game/README.md). Which roads have stakes is a guess.
- Churches (2026-12-22, Experiment): built by type, and free churches look different from the Church of Sweden's; churchyards by a church are walled (game/README.md). Where no source describes the church its type is a guess. Since 2026-12-27 seventeen named churches are drawn after photographs of them, one table row each (`KNOWN`), not one model each. Well-known single buildings of other kinds are drawn one by one from the same date (`world/landmarks.gd`): so far four in Jönköping (Spira, Göta hovrätt, the town hall, Tändsticksmuseet) and three in Växjö (the theatre, the station and town hall, Smålands museum). The next ones, in the small towns too, are a table row each (`world/known_houses.gd`): five houses in Vrigstad, five in Lammhult, the best known in Växjö and Jönköping, and Råslätt's blocks by one function of their own. Since build 82 also Växjö's Arenastaden, Smålandsposten, the post mill, the school in Räppe, Hok's water power station and Jönköpings teater.
- Regional profiles (2026-12-22, Experiment, on the owner's request that the research be systematised and follow the generated place): 26 profiles, 24 without any place built yet, so they draw nothing today. The file format is not an accepted shared format; of `plan` the generator reads where small outhouses stand and what encloses a plot and, for the old houses, storeys and plot size. Streets and house positions stay as mapped, so `layout` only makes works streets alike (2026-12-22, Experiment). Plot sizes come from the research because the real boundaries wait for the legal review below. No source gives fence and hedge shares for Småland or Norrbotten, so they keep a third each.
- Known weakness: the age of a block and the shares of colours and materials are our own guesses; the research names traits but not how common they are. Värnamo's kulturmiljöprogram (read in the original, a neighbouring Småland municipality) confirms Falu red on farmhouses and outbuildings; Nässjö's and the plan for Nyborg in Jokkmokk have only been read as search extracts.
- Open: a few roads in Moheda may still be on the wrong side of that choice (about 60 road samples of 4 m lie under a house, 155 before); land use and tree cover were not moved. Real plot boundaries (Fastighetsindelning) are not used. According to the owner, ordering them needs a legal review (2026-12-22), so they wait until it is clear that lines derived from them may be shipped with the game.

---

## D-013 — Hand-made map corrections: one file of edits per place, and a first map editor for houses

- Date: 2026-12-22
- Status: Accepted (the representation and the scope, by the owner); the implementation is an Experiment.
- Decision: Corrections made by hand are kept in one file per place, apart from the map data, and laid over it before the generator runs, so they survive a new download of the map. The first editor changes houses and their plots: remove a house, change its type, storeys or colour, turn it, choose the wall its door is on, move the plot's corners, choose what encloses it (picket fence, hedge, low hedge, wire fence, nothing) and where one gets in (driveway, gate, none), with undo. The plot part was added by the owner the same day. It is authoring, reached from the place picker, never part of a walk (D-001).
- How: `game/world/edits.gd` (format, reading, saving, applying) and `game/editor.gd` (the screen). The map's buildings have no ids, so an edit finds its house by its middle (within 4 m) and size (within 35 %); one that finds none is reported, not guessed at. What one makes is saved under `user://edits/<place>.json` and read instead of `game/data/edits/<place>.json`, which would ship with the game (none yet).
- Needed first: the generator's random draws now start over at every house, stretch of road and plant (`WorldGenerator.here`). Before, one shed removed in Vrigstad moved about 14,000 of 46,000 walls and fences. This changed the look of every town once (house colours, fences, trees); Sälka is unchanged.
- The editor shows the generator's own plots, doors, fences and driveways: `WorldGenerator.outline` runs the town's rules on a 240 m square round the picked house, in under a second. A plot drawn by hand is used as drawn, neighbours' plots are cut to it, and on a shared line the choice made by hand wins.
- Every house now has a front: its door is on the long wall by the street. Before, a rectangular house had its door on either long side, and a house of any other shape (273 of 513 dwellings in Vrigstad) had none.
- Alternatives considered: editing the map data itself (rejected: a new download would erase the edits); a list of editing commands to replay (rejected: a versioning framework nobody needs yet).
- Consequences: a place is rebuilt when one walks out into it after an edit, not while editing (building a town takes tens of seconds in the container). Moving a place's buildings in the data by more than 4 m loses the edits there, with a warning.
- Extended 2026-12-23 at the owner's request (Experiment) with streets, car parks and foot and cycle ways. A street of the map can be removed, change type or width, and get a sidewalk, a row of trees between it and the carriageway and roadside bays on the right, the left or both sides, or islands of grass within kerbs from either side by turns that the carriageway winds between (as on Villagatan in Moheda, which itself is left as it was). The map's car parks can be reshaped or removed, and car parks, foot and cycle ways drawn. The same file holds them ("roads", "lots", "drawn"); a road is found again by its midpoint and length. Without edits all four places are built exactly as before (`tests/world_hash.gd`).
- Extended 2026-12-24 at the owner's request (Experiment) with stone: a street can be given a surface (asphalt, gravel, rounded cobbles, sawn setts oblong or square) and ground laid with any of the stones can be drawn as an outline. Since build 35 the sidewalks of a street and a drawn foot or cycle way can have stone as well. The words are the map data's own, so a place built from OpenStreetMap gets its mapped cobbles without edits.
- Extended 2026-12-25 at the owner's request (Experiment, build 52): yards of asphalt and of gravel can be drawn as the stone ones, so that a forecourt or a farmyard need not be a car park. An older build of the game cannot read a file that has them.
- Known limits: a choice applies to a whole way of the map, from one of its ends to the other; islands are placed by rule (24 m long, 16 m apart, away from driveways, side streets and bends), not one by one; beside trees or bays the sidewalk stops at the street corner instead of going round it.
- Sharing, first step 2026-12-23 (Experiment): the same small file is what one contributes to the game's world; an approved one is put in `game/data/edits/` and ships with the place, with no server or accounts. `world/place_check.gd` asks whether a place is whole with its edits: errors break it (an edit that finds nothing, a street cut off for cars, a house or plot on a street, something off the map, a place that does not build, a start inside a house), remarks are odd but may be true (a width far from Trafikverket's, a car park through a house, no way in). "Kontrollera" in the editor and `tests/test_shipped_edits.gd`, which CI runs on every file in `data/edits`, use the same check. One's own edits now lie over the ones that ship with a place instead of replacing them: what one has changed, put back or rubbed out stays, the rest follows the place.
- The check knows the map, not the street outside. Whether a contribution is true still takes a source and a person looking at it; that flow (before and after pictures, sources, licence of contributions) is not built or decided.
- "Exportera" in the editor (Experiment) runs the check and then hands out `<place>.json`, exactly as it would lie in `game/data/edits/`: a download on the web, the system's save dialog, or, where there is none (iPad), a folder `exports` beside the game's own files. It holds the place's shipped edits with one's own over them, as of the build it was made in; put in unread, an old one would take away what others have added since, so the difference is read before it is approved. The file names its place since build 60.
- "Importera" (build 60, 2026-12-25, Experiment; the owner asked for the editor and sharing next) opens such a file, or one is dropped on the window. The other's edits are shown on the map and listed first, with what the check finds with them in place, and nothing is saved until one takes them, which is one step to undo. Where both have changed the same house or road one's own stays, unless one chooses the file's. A file of another place, a damaged one and one over 1 MB are refused; edits that find nothing on this map are left out and counted. Merging is by whole houses and roads, not field by field. A file made on an older build can bring back what the place's own edits have changed since. No server or accounts, and where files are exchanged is up to people.
- Houses are moved and drawn (build 61, 2026-12-25, Experiment). An edit says where a house's middle now stands (`to`), or carries the footprint of one the map has not (`new`); everything else about it is changed as for any other house. A moved house keeps its looks, which follow from where it stood on the map, takes its shop's name with it, and what one has set of its plot and way in. A drawn footprint is made right-angled where it was nearly so. The check stops a house on a street or in water and points out one inside another. Not built: changing a drawn footprint afterwards; one draws it anew.
- Streets are drawn (build 62, 2026-12-25, Experiment): one of the editor's road types with a name, and everything one can say of a mapped street. A junction in the map data is a point two ways share exactly, so a drawn street is given a common point with every way it ends on (within 4 m) or crosses when the edits are laid; corners, sidewalks, signs and traffic then follow from the generator's ordinary rules. The map's own data stays as it is. The check stops a street that leads nowhere, or through a house or water, and points out one over a railway or a stream: a drawn street gets no bridge. Not built: moving a mapped street; one removes it and draws another.
- Single trees are planted, moved, changed and taken away (build 63, 2026-12-25, Experiment): `trees` in the edits, each with a place, one of the generator's eight kinds and a size, or `remove` for one of the generator's own standing within a metre of the point. The generator's trees are not in the map data, so the editor grows the same ones for the 200 m it shows, by the same rules. A planted tree goes in first and the others give way to it; it is left out where it would stand in a house, a street, a car or water. If the generator's rules for trees change, a removal may no longer find its tree.
- What remains uncertain: the lie of the ground, which cannot be edited.

---

## D-014 — Long-term direction: people build the places they come from, Europe first, then the world

- Date: 2026-12-23
- Status: Accepted (the direction and the three rules below, by the owner). The architecture is a Hypothesis; nothing of it is built, and it is not work to start on now.
- Decision: In the long run anyone should be able to point at a place, say a small town in Germany, get a first pass generated without fetching data or having accounts with map agencies, correct it in the editor and contribute it to a shared world. Europe first, the whole world as the hope. D-011's pause on new places holds until the owner lifts it, and the community, accounts and online parts stay deferred.
- Rules that hold from now on:
  1. Nothing may require a Swedish source. Lantmäteriet, NVDB and NMD make a place better; without them it must still build from data that covers the world.
  2. New regional looks go in as data (today `game/data/regions.json`), not in code. What is Swedish in the code already is moved when it is worked on, not in a sweep.
  3. A place must be able to become a package of its own: nothing new may tie it to the game's code or to other places. (Today its name and coordinates stand in `world/areas.gd` and `tools/build_world.py`.)
- Hypothesis, the architecture:
  - Data is fetched for one place when it is asked for, not prepared for the whole world: land cover alone is about 120 GB, a place 1-2 MB.
  - A base that covers the world (OpenStreetMap; Copernicus DEM, 30 m; ESA WorldCover, 10 m) with better national sources on top where a country has them.
  - A small map service between the game and the sources takes a coordinate and gives back a finished place file, kept for the next person. It needs map extracts of its own: OpenStreetMap's API is not meant for that many downloads.
  - Regional profiles are contributions too. A good one for the Harz lifts every village there.
  - A place is a package: map data frozen at a version (edits find their house by position, D-013), edits, regional profile, sources and author. The game fetches places as needed instead of shipping them all.
  - Review in steps: pull requests for the first contributions, later the automatic check (`world/place_check.gd`), local reviewers and a mark for draft or reviewed.
- Evidence: a trial outside the repository on 2026-12-23 built Walkenried (Harz, Germany) from OpenStreetMap and the open Terrarium heights alone, with no land cover: about 8 seconds to fetch, 1.4 MB, and the game's generator built it unchanged. Judged from three pictures: streets, houses and church stand as on the map, but it looks like Småland, with Falu red fences. So local character is the largest known gap, not data. One village; WorldCover, Copernicus' own files and other countries are not tried.
- Alternatives considered: preparing the data of the whole world beforehand (rejected: the size, and most of it never visited); contributors running the tools with their own accounts, as today (rejected as a goal: too few could).
- Open: what OpenStreetMap's licence (ODbL) asks of place files, edits and the game, and the terms for contributions, which need legal review before others contribute; uneven data (houses without type or height, 30 m heights that miss banks and small ravines); who runs, pays for and moderates it.
- First trial when the pause is lifted: a proper German regional profile, since that is where the uncertainty is largest.

## D-015 — Walks on disk: a session, journeys and the profile apart (#79)

- Date: 2026-12-23
- Status: Experiment. The behaviour follows D-009 and the plan the owner approved for build 22; the file format is the smallest that carries it, not a settled persistence model.
- Decision: One file per walk, all in one format (`game/journeys.gd`): `{v: 2, id, free, area, player, state, weather, photo}`.
  - The **session** is `user://save.json`: the walk nobody has decided about yet, or a walk in free mode.
  - A **journey** is a session the player kept: the same file, moved to `user://journeys/<id>.json`. Moved, never copied, so an interruption cannot leave two or none. The id is set at the walk's first step and never changes.
  - The **profile** is, so far, the photos and their notes in `user://photos`. Nothing that keeps, discards or deletes a walk touches it. The journal, awards and equipment get their own file there when they exist.
- How older saves load: a save from before build 22 has no `v`, `id`, `free` or `weather`. It loads as an ordinary session at its place and moment, and is written in the new format first when that walk is saved. A new walk moves it to the journeys byte for byte. Damaged files, files from a newer version and files from a place this build lacks are named as such and never rewritten.
- What the player meets: a new walk takes a place, a date (one of the nine seasons' days), a time of day and, if wanted, free mode. Leaving a session asks whether to keep it. A session never decided about (the app was closed) becomes a journey when the next walk begins, rather than being lost. Time, weather and season keys work in free mode only. Going to a photo from another place is a free walk of its own, so the journey stays where it is.
- Progress: each photo's note carries its walk's id and whether it was free. `Journeys.counts()` says which may earn journal or awards later: not free ones, and not photos from before build 22, when anyone could change time and weather. Because the evidence is the photo, saving or resuming a walk repeatedly cannot count anything twice.
- Consequences: the time of day is chosen at the start. In build 22 the night could not be skipped and the date stood still; D-016 changed both. Display settings still follow the walk file, as before.
- Alternatives considered: one file with all journeys (rejected: one interrupted write or damaged byte would risk them all); copying a session into a journey (rejected: two files for one walk after an interruption).
- Open: whether photos from before build 22 should count after all; naming journeys; a record of where the player has been.

## D-016 — The clock keeps its pace, rest skips the wait, the date runs (#80)

- Date: 2026-12-23
- Status: Accepted by the owner as the first version: today's pace (20×, an hour in three real minutes) and rest anywhere, with no tent or cabin needed. How it is built is an Experiment.
- Decision:
  - **Calendar:** at midnight the next day comes (`state.day`, 1..365; 0 means the season's own day, as in every save before build 23). Sun, moon, stars, crops, midges and weather follow the date.
  - **Season:** the look whose own day lies nearest the date (`Atmosphere.season_on`), so it changes overnight nine times a year. Smooth blending between looks is later work.
  - **Rest:** *Vila* in the pause menu goes on to the next dawn, midday, evening (19:00) or blue hour, across midnight if need be. The weather is stepped through that time as in play, not set. Dawn and the blue hour are not offered where the sun does not pass −4.5° that day.
- Not done: #80 asked for two timed runs of a trail (1:4 against another pace) before settling the clock. The owner settled it without them; the comparison is still open if the pace feels wrong on a longer hike.
- Open: whether rest should later need a place; resting several days at once; what resting does to people and cars already in view (they stand where they stood).

## D-017 — Weather as a course of phases over days (#72)

- Date: 2026-12-23
- Status: Experiment. The owner asked for weather that hangs together over days; the phases and their figures are ours and unplayed.
- Decision: the weather is in one of six phases (`Atmosphere.PHASES`): a high, clouds moving in, the front's rain, showers behind it, clearing, or grey and still. Each lasts hours to days and leads to the next by fixed shares. Within a phase the sky and wind keep shifting every 20-65 game minutes as before. The phase, its kind of rain, what is left of it and the time since rain are saved with the walk; older saves start in a phase that looks like their sky.
- Fog forms only in still, open nights between 1 and 8:30, when it has rained within 20 hours or from late August on, and lifts by mid-morning. Light snow from a clear sky still happens now and then in the cold seasons.
- Evidence, 100 simulated days on one July day, before and after: rain that began within three hours of a clear sky went from 53 of 157 to 1 of 81, dry spells from 12 to 24 hours on average, rain from 15 to 16 % of the time, fog in the middle of the day or evening from 79 hours to none. `tests/test_weather.gd` holds these properties.
- Alternatives considered: real recorded weather per place and date (rejected for now: data and sources for something not known to matter); a forecast shown to the player (not asked for).
- Open: whether the phases feel right at 20×, where a day is 72 real minutes; differences between places (one chain serves all).

## D-018 — Discoveries: found by photographing them, kept in the field journal (#72)

- Date: 2026-12-23
- Status: Experiment. The owner chose the first finds and this form for build 25; the hours, thresholds and frequencies are ours and unplayed.
- Decision: a few things are out only at their own time. Photograph one and it is written into the field journal once, with that picture, the place, date and weather. No markers, points, counters or list of what is left; one line on the screen says it is new. The journal (`user://journal.json`) belongs to the player's profile, so it survives a discarded walk. Free mode does not count (`Journeys.counts`).
  - **Bullfinch:** November to mid-March, calm and dry, every morning and every third day after noon too. Before, it sat on the fences all year. The birds come and go only more than 90 m from you, except after a rest.
- What counts as photographed: its middle is inside the frame, it is large enough, and it is not hidden. Whether the picture is sharp, well exposed or good is never judged.
- How hidden is decided: as the shutter opens, a camera of 32 x 32 pixels at the same spot, aimed at the thing, reads the depth of the world as drawn (`shaders/probe.gdshader`). Whatever hides it in the photo hides it here: leaves, fences, houses, hills. It runs only for something not yet found that is inside the frame.
- Alternatives considered: rays against the walking collision (rejected: it knows neither trees, heights nor roofs); collision meshes for the whole world (rejected: heavy, and no truer than the picture).
- Open: whether they are met too often or too seldom; dense fog and darkness do not count as hiding; no species-specific bird calls.
- A vintage car was meant to be the second find. It waits for a model from the owner (D-019).

## D-019 — Car models come from the owner, with no badges or recognisable makes

- Date: 2026-12-23
- Status: Accepted (by the owner)
- Decision: only cars the owner builds and puts in are added to the game. Agents do not model cars or choose which car to add. No badges, and no make may be recognisable.
- Why now: an agent built a vintage car by hand after a real make, unasked, during build 25. It was removed before reaching `main`.
- Specific exception for build 93 (2027-01-01): of six [car studies](MESHY_CARS.md) the owner kept one, svep90, for traffic and parking. The other five are out until they have been worked on. The player keeps the estate90.

## D-020 — The seasons glide into each other (#72)

- Date: 2026-12-23
- Status: Experiment. #72 asks for continuous seasons instead of presets; how it is done is ours.
- Decision: the nine looks stay as they are on their own days. On the days between two of them everything seen is a mix of both (`Atmosphere.season_look`): colour of grass and leaves, how bare the trees are, snow, litter, wet, dust and chimney smoke. The change is slowest near each look's own day and moves one small step every midnight.
- What still turns in one night is the season's name and whether it rains or snows, at the look whose day is nearest (`season_on`).
- Replaces the overnight change of D-016. Crops already followed the date.
- Alternatives considered: figures per day of the year from climate data (rejected for now: the nine looks are tuned by eye, and data would not say how they should look).
- Open: latitude and height within Sweden beyond the fjäll's own dates; the same date in Småland and Norrland still looks alike apart from light and crops.

## D-021 — Trail badges: walk all of a marked trail, once (#72)

- Date: 2026-12-23
- Status: Experiment. The owner agreed to begin with one trail at Sälka and one simple badge; the measures and the badge's look are ours and unplayed.
- Decision: the first trail is Kungsleden through the Sälka place as far as it is built, 5.0 km. It has a mark every 25 m; passing within 15 m of one counts, in either direction, over as many walks as it takes. 95 % of the marks give the badge, so standing at the far end, or going there from a photo, gives only that spot.
- Where it is seen: in the field journal, from the first mark. The badge is a round cloth patch of our own drawing (no real association's mark). Its edge is sewn one stitch for each walked mark, which shows how far you have come and where the gaps are; the picture comes when it is done, with the date and weather. Otherwise one line on the screen, once. Nothing in the world points at it. Build 28: what is walked is also inked on the paper map, in a solid line over the trail's dashes.
- Kept in the profile (`user://trails.json`), apart from the walks: a discarded walk still counts, free mode does not, and a finished trail is never given again.
- Alternatives considered: only the two ends (rejected: #72 asks for real coverage); saving every step of a walk (rejected: large, and nothing else needs it); trails derived from the map data while playing (rejected: the marks must stay the same when the data is fetched again).
- Answered by the owner, 2026-12-23: running counts too, and the walked part shows on the paper map.
- Open: which trails come next. When the place grows north, the trail here stays as it is and a longer one gets its own badge.

## D-022 — Photo bingo: the player decides what the picture shows (#72)

- Date: 2026-12-23
- Status: Experiment. The owner asked for the next build in #72's order; the form, the nine subjects and where it lives are ours and unplayed.
- Decision: one card of nine subjects, some plain (a bridge, a red car) and some open (silence, tracks). The player opens a photo in the gallery, chooses Fotobingo and puts it in a square. The game neither recognises the subject nor judges the picture. A photo sits in one square at a time and can be changed at any time. A full line or card gets one line of text on the page, nothing more: no points, no reward.
- Where: from the gallery only. Nothing in the world, on the HUD or on the start screen asks for it.
- Kept in the profile (`user://bingo.json`). Photos from free mode do not count, as in D-009. A deleted photo leaves its square filled, without the picture.
- Alternatives considered: letting the game check the subject as for the bullfinch (rejected: it could never tell a reflection, backlight or silence, and it would refuse good answers); conditions the photo's note already holds, such as fog or a lens (rejected for now: a checklist of settings, not something to look for).
- Open: whether one card is enough, whether subjects should change with place or season, themed series (photo marathons), and the rare event #72 asks to try beside it.

## D-023 — The tripod is there from the start (#72, #43)

- Date: 2026-12-23
- Status: Accepted by the owner that everyone has the tripod from the beginning; how it works is an Experiment.
- Decision: P in photo mode (or Stativ under Mer) plants the camera. The feet stay, the view still turns and tilts, crouching and lying still set the height. While the shutter is open the camera is locked, so what stands still is sharp and what moves is drawn out. Clock, weather, traffic and shutter time are as without it. It is taken up with P, by lowering the camera or by going to another place, and stays through a pause and a rest, so the same picture can be taken in another light.
- Alternatives considered: earning it with the trail badge at Sälka (rejected by the owner).
- Open: whether any equipment is ever earned; finer steps when placing the camera (#43); shutter times over 4 s.

## D-024 — Long exposures: every frame counts, and car lamps leave trails

- Date: 2026-12-24
- Status: Experiment. The owner asked for the cars' light trails; how strong they are is set by eye in night pictures from Moheda and unplayed.
- Decision: a photo averages every frame while the shutter is open, up to 60 a second (240 in 4 s), instead of 16 spread over it. The lit cars' own lamps are drawn on top as unbroken strokes, front and back, along the way they really went through the picture (`streak`, `shaders/trail.gdshader`), in the colour the picture has there. A lamp hidden by a house or by its own car leaves nothing. As on film a trail is stronger with a wide aperture, a high ISO and a slow car, and does not depend on the shutter time.
- Why strokes: an average alone makes a passing lamp a hundredth of a spot's exposure, so it vanishes. Keeping whatever is bright (tried first) burnt in the whole lit road.
- Works on 8-bit layers, so Compatibility needs nothing of its own.
- Not included: trails from the train, from street lamps in a moving hand, or from the player's own movement; these are averaged as before.

## D-025 — The air has a temperature, and the look follows it

- Date: 2026-12-24
- Status: Experiment. The owner asked to play with the feeling of weather through light temperature and saturation: a warm dusty day, a really cold and biting winter day. Strengths are set by eye in pictures from Moheda and unplayed.
- Decision: heat and hard cold come from the weather's own course (a high that lasts), not from a filter the player picks. Only the ends of the scale change the picture; ordinary days look as before.
- Rejected by the owner: visible breath. Tried and dropped: a strong yellow tint for heat; it looked like sepia, and hot Swedish light is rather bleached and hard.
- Open: how often the extremes should come, sound for them, grass that yellows in a long heat, normals per place.
- Added 2026-12-25 (Experiment, build 55, the owner's yes): cars raise dust on dry gravel roads. At the owner's request in the same build: gravel roads light brown with coarser stones in the middle and along ragged edges, cars in the middle of them, sidewalks of the street's asphalt behind a kerbstone, and grass that grows out of the ground's colour with dead stalks in it.

## D-026 — Showers are seen coming and going

- Date: 2026-12-24
- Status: Experiment. The owner asked to go on heightening the atmosphere after D-025; what to add and how strong is ours, set by eye in pictures from Moheda and unplayed.
- Decision: the drama comes at the edges of the weather, not in more grading of every day: a dark cloud over sunlit ground before a shower, clear washed air and a rainbow after it, patches of dry grass in a long heat. Nothing announces them.
- Build 42 adds steam off warm wet asphalt when the sun comes out (the owner liked the idea). Morning mist was already there and is left as it is.
- The rainbow follows geometry: only opposite the sun, only with sun and rain at once. It is kept faint; the first version looked like a sticker.
- Open: how often it happens in ordinary play. (Thunder: D-028.)

## D-027 — The weather is weighted for the light

- Date: 2026-12-24
- Status: The owner asked for it: weight the weather towards the most beautiful conditions, so that one is not stuck too often in flat light. The weights are ours, an Experiment until played.
- Decision: the weather keeps its course over days (D-017) and never obeys the player; only the durations and odds are tilted, and clouds tend to break when the sun is low. Grey days stay, short, since they have their own mood and make the rest stand out.
- Measured in simulation, not in play: only grey daylight from 29 % to about 8 %; the longest stretch from 18 to about 7 hours of daylight.
- Alternatives considered: steering the weather by what the player does or photographs (rejected: it would feel arranged); removing overcast altogether (rejected: nothing would stand out).
- Open: whether it is now too eventful.

## D-028 — The weather is heard

- Date: 2026-12-24
- Status: Experiment. The owner said yes to sound as the next step in heightening the atmosphere; which sounds, how loud and how often is ours, unheard and unplayed.
- Decision: each weather gets a sound of its own rather than more light effects: distant thunder with sheet lightning in the cloud, drips and a running downpipe after rain, grasshoppers in the warm grass, creaking snow in hard cold, traffic muffled by deep snow. Recordings are CC0, as before.
- Thunder stays in the distance: a glow in the cloud and a rumble after it, never a bolt or a crack that startles. It needs a day warmer than usual, so most showers only rain.
- Not done: bumblebees and crickets by night (no good CC0 recording found where we can reach), lightning while the rain is overhead.

## D-029 — Secrets are never counted

- Date: 2026-12-24
- Status: Experiment. The owner asked for easter eggs and chose the first three: the cat in the window, the lost mitten, the gnome that moves.
- Decision: they reward looking closely and are plausible enough to be doubted. The game never mentions them: no field journal, bingo, message or map mark. Once they can be ticked off they are no longer secrets.
- Build 46 adds the moose in the dawn mist, asked for by the owner. It is met by standing still and lost by coming closer; the long lens is the way to it.
- Talked about, not decided: a figure that only shows in a photograph, the green flash, things tied to dates (Christmas Eve, Lucia, Midsummer).

## D-030 — Christmas lights in winter, house by house

- Date: 2026-12-25
- Status: Experiment (build 47). The owner asked for Christmas lights in winter, indoors and out: some houses with a little, others nothing, and one here and there that has gone all in. Shares, dates and colours are ours, set by eye in pictures from Moheda and unplayed.
- Decision: a household is one choice, so its lights belong together and come up and go down on its own day. Up from late November; the last go at the end of February, longer than tradition (Knut, 13 January), so that the game's own winter day (20 January) still has most of them.
- Build 48 adds the town: a spruce, garlands and stars over the streets with shops, and at home strings in living trees and flares by the door. A garland hangs from a real house where one is tall enough, else from a mast that is there only in the season. Where the centre is comes from how close the shops lie, not from a list of squares.
- Not included: strings in hedges, lights on churches, shops and industry, anything on Christmas Eve itself.

## D-031 — A few evenings belong to the date

- Date: 2026-12-25
- Status: Experiment (build 49). The owner asked for more after the Christmas lights; choosing New Year's fireworks, the Walpurgis bonfire and the maypole is ours, set by eye in pictures from Moheda, unheard and unplayed.
- Decision: some things happen only on their own date, in the living calendar, and are there to come across and photograph. Nothing announces them, counts them or rewards them.
- They stand on open ground the generator finds, the same in every place, not on the town's real spot. Midsummer Eve moves in reality; here it has a fixed date, since the calendar has no weekdays.
- Not included: people round the fire and the pole (the game has no people yet), light from the fireworks on the snow, Lucia, Easter fires, crayfish parties.

## D-032 — Shops and filling stations are lit at night

- Date: 2026-12-25
- Status: Experiment (build 50). The owner asked for lit shop signs with 70s to 00s design, some neon, throwing much and clearly directed coloured light, and for filling stations with lamps, signs, a roof and fuel prices, in different colour temperatures. Film photographs of stations at night, sent by the owner, set the mood; no picture is copied.
- Decision: signs are drawn from strokes in our own lettering. A mapped name is written out and a chain may keep its colour, but no logotype or emblem is drawn (the spirit of D-019).
- Our guesses: which decade a shop has, the light's colour at each station, and the prices (11-12 kronor a litre, as in the 00s).
- Not included: closing times (until build 53, below), and shadows from the signs' light, which passes through walls.
- Added 2026-12-25 (Experiment, build 53, the owner's yes): the game's own car models stand at the pumps now and then, and some shops' signs go out late in the evening while the filling stations burn on.
- Added 2026-12-25 (Experiment, build 54, the owner's yes): filling stations get an asphalt yard with two ways in from the street where there is room, and cars in the traffic drive in, fill up and drive out.

## D-033 — No real shops or chains on the signs

- Date: 2026-12-25
- Status: Accepted by the owner (names by type, a red, a green and a blue chain that always replace the same real one, the same for filling stations). The lettering and the invented names are an Experiment (build 51).
- Decision: a chain has one stand-in with its own name, colour and make of sign in every place (`Signs.CHAINS`). Any other shop is named after what it sells, or by a surname: one that is called after its owner always gets another owner's name, and some of the rest too, so that not everything looks like a chain. Replaces D-032's "a mapped name is written out". Places, railway stations, churches and schools keep their names.
- Real names stay in the map data, where they decide the kind of building, and are written only to the log.
- Neon is as in the municipality's inventory "Neonskyltar i Östersund" (2012): free-standing written letters, mostly red and green; the owner asked for a slanting hand on a curve and the two colours mixed. No sign is copied.
- The typefaces are free (SIL Open Font License, `game/assets/fonts/CREDITS.md`).
- Holds for the hand-drawn landmarks too (build 82, 2026-12-27; build 81 broke it): a firm's name on a house, an arena's sponsor included, gets a stand-in and no emblem. FURA ARENA, SIFFRAN, SPRÅNG & KAST ARENA, TOPPEN, ORTSTIDNINGEN and STADSHOTELL are ours. Public houses (town hall, library, museum, concert hall, theatre) and Munksjötornet, the name of a place, keep theirs. The shapes and colours of the houses are still the real ones. `tests/test_landmarks.gd` reads the signs.
- Not checked: whether any invented name is a registered trademark. They are common words; check before a public release.

## D-034 — Ditches are cut into the ground, in a finer grid where they run

- Date: 2026-12-25
- Status: Experiment (build 56). The owner asked for ditches; their size and where they stop are set by eye in pictures from Moheda.
- Decision: a ditch is part of the ground's one surface, not a mesh laid on it, so that walkers, plants and posts stand in it with no rules of their own. Only the cells it runs through are split finer.
- Rejected: twice as fine a grid along every road and stream (over 3 million more triangles in Moheda), and a separate ribbon over lowered ground (two answers to how high the ground is).
- Build 57 (2026-12-25, Experiment): water stands in them after rain and at snowmelt, drawn by the ground's own shader from a depth its corners carry, so nothing is rebuilt as the weather turns. Rejected: a water strip of its own, which cut straight into the ground and looked pasted on (the owner). At the owner's wish the ditches are also rounder, narrower and closer to the road, with less water, and the asphalt has a real edge with gravel against it.
- Build 58 (2026-12-25, Experiment): ditches also run between the parcels of level fields, on a strip of grass. The parcels are laid out before the ground is shaped for that. The same build rounds off the roads' bends (the owner: "Det är ju zikzak"): the line itself, so everything that follows a road follows the curve.
- Build 59 (2026-12-25, Experiment): a way for the tractor over the field ditches, and bends rounded also where one way ends and the next begins.
- Open: ditches near houses need the drives to be known before the ground is shaped.

## D-035 — One's own car to drive, with an inside built in code

- Date: 2026-12-25
- Status: Experiment. The owner asked for a car to drive, as part of the journeys to discover the world, and suggested building its inside in code. How it is done is ours.
- Decision: the player has a car of their own that stands by a street near the start. One gets in, drives, parks where one likes, gets out and walks on; the walk's file remembers where it stands. It is one of the traffic's cars (`traffic.gd`), moved by the keys instead of by the traffic's rules, so springs, lamps, dust and sound are shared.
- Decision: the inside belongs to the view from the driver's seat only. It is built in code (`world/cabin.gd`) and is there while one sits in it. The bonnet, doors and mirror housings one sees round it are the owner's own model (`estate90`).
- Same day, after the owner had sat in it: it must not feel cramped. From the windows up the model is swapped for slimmer posts and a lighter roof in code while one sits in it (from outside it is untouched), the eyes see a wider angle at the wheel, the mirrors show the road behind, and the panes look and behave like glass. Straight posts under a separate roof read as loose parts, so they are one moulded lining now, kept slim, and the view is 24 mm: wider looked wrong. The glass carries dirt, flies, scratches and stone chips. The owner also asked for more instruments (revs, petrol, an engine lamp that blinks now and then) and accepts that they are for show until the game has something behind them.
- D-019 stands: no car body is modelled in code, and the inside copies no make. Which of the owner's cars the player gets is the owner's to change; another one needs a cabin fitted to its measures.
- Cabin choices (Experiment, build 75). At the owner's request the existing car has two more interiors. The player can choose Original, Norr or Sport independently of the driving model. All three are unbranded interpretations fitted to the same body.
- Visor photo (Experiment). The owner asked to tuck one of their photographs under the sun visor. The player chooses a gallery photo and can swap it or take it down. The print points to the original and the choice belongs to the profile.
- Mirror charms (Experiment, D-009). The owner suggested changing the charm and earning others through achievements. The first set draws on the existing field journal and trail badge. The choice belongs to the profile and can be cleared.
- Driving is a way of getting about, not a game of its own: no damage, fuel, fines or goals.
- Open: roads between towns (D-007), where a car will really be needed; what the mirrors cost and how the driving feels on a real computer.

## D-036 — A built place is kept on disk

- Date: 2026-12-26
- Status: Accepted by the owner (after an investigation with a prototype); the implementation is an Experiment (build 65) until it has run on the owner's PC.
- Decision: after a place is built, the finished tile (meshes already cut for drawing, instances, and what the game asks the ground while you walk) is written to `user://built/` and read back the next time. The place's data and edits stay the only truth: a kept tile can be deleted at any time and is then built again. It is not a format to share or to edit.
- It is rebuilt when the game's version, the place's data or the player's edits change; in development also when the generator's source does. One file per tile, so old ones do not pile up.
- Measured in the development container (editor binary, single runs): Moheda 31.7 s built, 3.3 s read, 68 MB on disk; Sälka's tile 16.4 and 2.0 s, 25 MB. The first picture is the same pixel for pixel.
- Not solved by it: the first visit, and every visit after an edit or a new version, takes as long as before. The same files could be made when the game is exported and shipped with it, which would spare the first wait too, for some 70 MB a town: a later decision.
- Off on the web, where stored files are limited.
- Not measured: a PC, an exported build, the iPad.
- Rejected: building on several threads (slower, README Performance), and keeping only parts such as the terrain (nine tenths of the wait is spread over every phase).

## D-037 — The first road between towns: Moheda–Vrigstad

- Changed 2026-12-27 by D-038: roads between places are to be shortened again, now by one map of the whole country. Built the same day: the road in the game is now four cuts shorter (D-038, "The first road on the map"), and the 18 squares, 45 km and 25 MB below are history.
- Date: 2026-12-26
- Status: Accepted by the owner (build the road, with Hjälmseryd as the one piece between, first without traffic, saves and the map; the road decides over the ground; then, the same day, traffic along the whole road and the paper map). The implementation is an Experiment, not yet driven on a real computer.
- Decision: a road is a chain of real squares, cut where the real road runs nearly the same way, each moved in x, z and height so that the road meets and none of them turned: the sun and the compass stay right. About 5 km stand for 45. Hjälmseryd belongs to the road and is not a place in the menu, so D-011's pause of new places stands.
- Decision (the owner, the same day): the road is what decides, and the ground is cut or filled to it: "Tror vi är för låsta till höjddatan ibland, marken är lätt att fylla ut och jämna till". So the piece between gets an even line for its road from one town's to the other's, instead of following every bump in the measured heights. The steepest stretch goes from 4.7 to 2.3 %, for cuts and banks of about 2 m at most. Applied to the pieces between towns only (`tools/join_road.py`); inside the towns a road is still the measured ground, evened out over 15 m each way. Extending it there changes places already tuned by eye and is a step of its own.
- A piece does not know where in the chain it lies: the chain is one list (`Areas.ROADS`), and a piece's place is added when it is put into the world. The same built file serves whichever town one starts from. The towns' own data is untouched; what must meet is evened out in the piece between, in the data step. This keeps the way open for issue #201 without deciding anything there.
- Rejected: turning the pieces to fit (the light would be wrong), more pieces between (longer drive, more to load, nothing new to see yet), evening the ground out while the game runs (collision, plants and the kept files would each need to know).
- Added the same day: cars and trucks drive the whole road. Each piece's streets are worked out on a thread as it comes in and joined to the others where the road crosses a side (`Traffic._streets`, `_join`). On an open road a car comes from 450-750 m away instead of 70-190, since one sees that far there, and how often follows the road's counted traffic (NVDB). Each piece runs its own bus lines; a bus that comes to a seam goes on along the main road but makes no stops there. The paper map gets each piece as it comes in, also from a thread, and writes the places' names.
- Added the same day, asked for by the owner: places to stop at, lamps, power poles, delineators, signs and a surface that suits the road. The stops are edits that ship with the piece (D-013), no new format; the rest are rules that hold for every place, so the towns' outskirts changed too: country roads (70 km/h or more) lost their sidewalks and most of their lamps, main streets got lamps. What is real and what is guessed is in game/README.md.
- **Changed by the owner the same day, after driving it: the whole real road instead of the shortened one.** "Jag ville kunna ta 126 till 30": Moheda, road 126, road 30, Vrigstad, 45 km with nothing left out ("Hela riktiga vägen"). This replaces the first decision above (5 km for 45, pieces moved together) and the piece at Hjälmseryd with its `tools/join_road.py`. The road is 18 squares of 2.58 km between the towns, side by side, each row moved to follow the road, all but the last in Moheda's projection and height zero, so squares meet point for point and nothing is moved to fit. Why: the shortened road did not go where the real one goes, and the paper map could not show land that was not there.
- **The road decides over the ground, in every place** (the owner, the same day: the road was "en tvättbräda ... inte normaliserad utan bara påklistrad på marken"). Every car road now has an even line of its own, worked out when the place is built (`Terrain._grade`), and the ground is cut or filled to it. This is the step the decision above left for later, and it changes the towns' streets too. The measured heights are untouched in the data. The most a wheel track on roads 126 and 30 leaves a straight line over 10 m is 4 cm (17 cm before at the worst place compared).
- The same for what is laid level (build 85, the owner, 2026-12-28, of the filling station by the river in Moheda: the asphalt nearest the river was not flat): a river's or lake's bank no longer cuts into a car park, an asphalt yard or setts. The ground keeps its measured level there and the bank begins outside the edge, at most 4 m wide (`Terrain.off_paved`). It holds in every place.
- What is drawn is kept near zero (Experiment, the same day): 39 km from the starting place 32-bit numbers step by 4 mm, and the car's dials shook some 7 pixels. Everything drawn moves back in one piece as one drives (`main.gd _near_zero`); the scripts, saves and data go on in the starting place's own metres. Chosen over moving the world's own zero, which every system that remembers a place would have had to follow. What it asks of new shaders and scripts is in game/README.md.
- Cost: 25 MB of map data in the game, and each square is kept on disk once built (D-036), so the whole road fills several hundred MB there.
- Open: people, the train and festivals exist only in the place one started in, and so do the discoveries; a bus line does not know its stops in the next piece; the starting place is never dropped from memory; frames and memory on a real computer.

## D-038 — One map of the country, shrunk between the places; the fjäll and Kungsleden 1:1

- Date: 2026-12-27
- Status: Accepted by the owner as the track to follow ("jag tycker vi kör på en sådan karta som spår"). The technique and all its numbers are an Experiment. The first roads on it, Moheda–Vrigstad, Vrigstad–Jönköping, Moheda–Växjö and Växjö–Kalmar, are built (below).
- Context: the whole real road (D-037) takes 35 minutes from Moheda to Vrigstad, which the owner finds too long, and as many places as possible are to fit. The owner asked for a simplified map of our own, of all of Sweden first, where the roads, rivers and railways hang together, on which the real map data is then laid, without masses of forest and empty land. The first shortened road (D-037's first version) did not go where the real one goes and could not be shown on a map; that must not happen again.
- Decision: a place keeps the land round it (2 km each way for now) at true scale. The fjäll keeps it over whole areas: all of Kungsleden from Abisko to Hemavan with Sarek and Vindelfjällen, and Jämtlandsfjällen. Between them the distances shrink, long ones more than short ones. The map decides where everything lies; every road, railway, river and lake is bent by the same map, so what is joined in reality is joined in the game.
- Decision: the main roads are kept (E roads, and the national and county roads that join the places), small ones only where a place in the fjäll has no other.
- How: `game/tools/sweden_map.py` writes `tools/sweden_map.json`. The real map is a net of triangles that is shrunk without any of them being allowed to fold, places and fjäll moving as whole pieces, none of them turned. The tool stops if a triangle folds, if a 1:1 area is not true to scale, if the roads are not one connected network that reaches every place, or if a road misses its junction. A road is rounded off only as far as it still crosses the same railways and rivers.
- Measured (map only): Moheda-Vrigstad 47 -> 22 km of road (27 since the built road decides there), about 17 minutes at the speeds assumed (E road 100, national 80, county 75, small 65 km/h); Vrigstad-Jönköping 58 -> 23, Växjö-Kalmar 114 -> 42, Göteborg-Stockholm 487 -> 157 km, Malmö-Stockholm 624 -> 213, Moheda-Abisko 1722 -> 690 km (7 h). 69 places and gates, 942 stretches of road, 5,300 km. No two roads cross outside a junction. Kiruna-Abisko does not get shorter (98 -> 104 km), since it runs along the fjäll.
- The map gives positions, not land to walk on: squeezed ground would have slopes and farms no one has seen. Along the roads chosen real pieces are laid 1:1; how they are chosen and joined is below.
- The test seam for road 126 (a hand-made cut, commit `e555240`) is taken out: where to cut is the map's business. 
- **The first road on the map: Moheda–Vrigstad (2026-12-27, Experiment; asked for by the owner, "ta din tid och tänk efter extra hårt för att lösa det").** What was hard was which real pieces to keep and how to join them. The answer:
  - The road is real country 1:1 with four stretches left out, 17 km in all. What is kept is moved whole and never turned, so sun and compass are right, and nothing of it is squeezed. 25.6 km of road between the towns' squares, 28 km from middle to middle, about 21 minutes instead of 35 (reckoned at 80 km/h, not driven). 12 squares instead of 20, 15 MB of map data instead of 25. A walk or car saved on the old road north of the first cut comes back somewhere else on the new one, or at the start.
  - A search picks the cuts (`game/tools/road_plan.py`): it compares the land along the road every 20 m with the land at every place further on, and takes the pairs that look most alike: deep forest on both sides, the same lie of the land, no lake, house or river at the line. It leaves the squares whole and keeps what we want to keep: Torpsbruk, where 126 meets 30, the tarn, Lammhult, Hjälmseryd and its church. Gone are the lake at Tödjestorp with its stop (invented by us) and Gamla Hjälmseryd.
  - At a cut only this is made up: the road and the railway go over into each other in an even bend (radius 350-720 m for the road; the two tightest are where the pieces turn 40 and 50 degrees), what stands beside them goes along, the ground is eased over 300 m each way, a lake cut by the line gets a round shore just before it, and a small road with no partner ends in the forest (`game/tools/road_join.py`). At the third cut the main railway goes on to Nässja a way of its own, drawn by hand between two lakes: its real one lies 1.6 km east there.
  - The map is told where the built towns stand (`BUILT` in `sweden_map.py`) and bends the rest of the country to it. It had said 22 km; the villages kept and the long straights (the owner: "lite mer raksträckor", "allt ska inte sitta ihop för tätt") make it 28.
  - Rejected: three cuts (longer), five squares fewer with Hjälmseryd lost, turning a piece to make the road straight on (the light would be wrong), and squeezing the land by the road.
- Alternatives considered: cutting pieces out of the real road by hand, road by road (nothing ensures that two roads meet at the next place); a smaller scale for everything (towns and fjäll would not be real).
- Uncertain: how hard to shrink (`reach()`; one number); fjäll outside the two areas (southern Lapland, Härjedalen, Dalarna) is shrunk like other land; 2 km may be too little for the big towns; Öland and Gotland have no places yet; a further place moves the others somewhat, so the positions must be locked once a road has been built on them, and before Norden or Europe is added; roads are read from map pictures of 50 m a pixel, so near a place its own exact data takes over.
- **On to Jönköping (2026-12-27, Experiment; the owner: "kör på och fortsätt").** Road 30 and the E4, 26 km from middle to middle, three stretches left out: north of Vrigstad, between Hok and Stigamo, and south of Torsvik. Kept: where road 127 turns off, Svenarum to Hok in one piece, the meeting with the E4 at Stigamo, and Torsvik to town. The map had said 23 km. Jönköping is the first town of a size, built with the same generator: laid ground between the houses in its middle, and storeys guessed from the nearest known where OSM has none.
  - New rules it needed: motorways with two carriageways, and one-way roads in the traffic. Both are Experiments, and the older places' data does not say which streets are one-way.
  - Made up: the E4 from the south bends off to the west at Stigamo, since the land it comes from is not in the game. On the country map the E4 from Värnamo has to come in there when that road is built.
  - Uncertain: how it runs on a real computer. Jönköping has 2.5 times Moheda's triangles.
- **To Växjö (2026-12-27, Experiment).** The rest of the first part: Växjö is the second larger town, 24 km from Moheda by county road 738, road 30 and the motorway 25/27. The road goes east and then south. Only road 30 is long enough to leave anything out of, so there is one cut of 2.9 km and the rest is the real road whole. Cutting the lake at Tunatorp too would make it some 2.5 km shorter; it was kept because it is the only water by road 30.
  - The country map had said 21 km for the stretch and now says 26, since the built road decides.
  - Uncertain: how Växjö runs on a real computer. It has 5,529 buildings against Jönköping's 2,069. Building it takes about as long (109 and 124 s in the cloud container, first time only).
- **To Kalmar (2027-01-01, build 95, Experiment; the owner: "Ja, kör på med allt och bygg Växjö–Kalmar").** Road 25 east, 44 km from middle to middle instead of 110, with five stretches of forest left out, 64 km in all. Kept whole: Hovmantorp, Lessebo, Boda glasbruk, Örsjö, Nybro and Smedby. Gone are Furuby, Eriksmåla, Algutsboda, Trekanten and the country round them (Emmaboda does not lie on the road). 16 squares and a new town by the sea.
  - The road tools cut by lines across a road that runs north. For one that runs east the map is turned a quarter before the cuts and back after them (`turned` in `tools/road_join.py`); nothing in the game is turned.
  - New for a town by the sea: OSM draws the sea only as a coast, so `sea()` in `tools/build_world.py` closes it into water, and the islands (Kvarnholmen, Ängö, Slottsholmen) come from the same line. A house round a yard, which OSM has as a relation, was left out of every place built so far; Kalmar lacked eleven, the castle among them. Found missing for the same reason, and not changed: the main building of the hospital in Växjö.
  - Kalmar slott with its bastions and wall and Kalmar domkyrka are drawn from one aerial photograph each (`landmarks.gd`). Heights, windows and the sides the photographs do not show are guesses. The castle's yard is shut.
  - Drawn by hand: 2 km of railway past the lake by Hovmantorp. Road 31 to Orrefors ends in the forest north of Nybro. On the paper map the country past Växjö lies as it is and is cut from side to side at the joins, since it is moved too far to be pressed together evenly.
  - The owner saw at the first picture that the road did not lie flat, as they had said once before (D-037). The even line held along the road but not across it where two carriageways run side by side. Now they share a level, in every place, Räppe's motorway included, and the test measures across as well. Measured over every square of road 25 it also showed two places where the railway's bridge over a road had become a level crossing with a step (now underpasses, Nybro and Kalmar).
  - Uncertain: how it runs on a real computer, and how the joins look from the car on one.
- **To Värnamo (2027-01-02, build 96, Experiment; the owner: "Kör på med Värnamo").** From Moheda south on road 126 to Alvesta, then west on road 27: 37 km from middle to middle instead of 62, with two stretches left out, 25 km in all. Kept whole: Alvesta, Horda and Bor. Gone are Hjortsberga and Rydaholm. 16 squares and the town by Lagan. Rydaholm can be had back at the price of one more join, a made-up piece of railway and Horda.
  - Åbron, where Storgatan crosses Lagan, is the owner's own model (`art/smaland/bridges/Lagan.glb` on the branch `art/asens-by`), drawn out to the street's real width, two of its five arches repeated since the river is wider than the model. The model of the railway yard's water tower is not used: its own notes say that the tower came down in 2022, and the photograph shows a square tower where the model is round. The owner may want it all the same.
  - Värnamo's station, Alvesta's station and Vandalorum are drawn from one photograph each (`known_houses.gd`), and four churches' shapes are set from photographs (`churches.gd`). Backs and heights are guesses. Alvesta church's free-standing belfry is missing.
  - Made up: the two bends where the road is joined, and the railway's line beside the join south of Moheda. Smaller roads end in the forest at the joins.
  - Found on the way, and mended where they were: a lake that goes on far outside a square was kept whole (Vidöstern, 18 km) and stopped the game for minutes, so lakes are cut 200 m outside; a street under a railway that bends at the tunnel's mouth was taken for a road over itself and dug too deep (Värnamo by 5 m; in Jönköping, Växjö, Kalmar and Nybro too); a piece of road of no length gave the roads beside it no height (one each in Växjö and Nybro); the railway's short tunnel under the E4 was left out as if it were a long one; the paper map's road sheet had lost its woods and lakes since build 95, when the picture outgrew a limit of 1 MB.
  - **The railways whole again (2027-01-02, build 97; the owner: "Fixa järnvägarna").** At the cuts the railways jumped sideways or stopped, on the paper map and in one place in the world. The line from Horda to Alvesta had no track where it has to cross road 25: it is now laid through `vn05`, 3 km in a cutting, with both carriageways on bridges over it. Its course there is made up. On the paper map the squares' own tracks are drawn near the road and the lines of the drawing of Sweden (`tools/sweden_map.json`) further off, joined in even curves, so that the lines meet in Nässjö as they do in reality; what then still ended nowhere is taken away. `tools/rail_links.py` does both. Trees no longer grow on a track laid by hand (also by Lammhult, Hovmantorp and south of Moheda). The wires over the railway go in under a low bridge (by Värnamo they went through two), and a long bridge over a track arches up to 6 m above the rail where 8 % is enough: the 264 m foot bridge at Köpmansgatan in Värnamo lay at 4.2 m. A pole line along a street stops where a bridge is in its way (`vj06`, `vj09`). Left: a 21 m foot bridge in `vj09` at (-715, -386) lies 3.1 m over a track and is too short to arch. The paper map's roads far from ours still end where the country round the road ends.
  - Uncertain: how it runs on a real computer, and how the joins look from the car.
- **Up the E4 to Stigamo (2027-01-02, build 98, Experiment; the owner: "Kör på med fler orter", and of how it should end: "Bygg påhittad e4").** From Värnamo north past Skillingaryd and Vaggeryd, 40 km from Värnamo's middle to Jönköping's, so that the roads now close a ring for the first time: Moheda, Vrigstad, Jönköping, Värnamo. Three stretches of forest, 16.5 km in all, are left out on the way to Vaggeryd. Skillingaryd and Vaggeryd are whole; Hörle and Klevshult are in what is left out (Klevshult would take two more joins with pieces too short between them). 12 squares.
  - **The last 5.7 km are invented, on the owner's word.** The real E4 goes on north from Vaggeryd to Jönköping, where the game has no land; the one built at Stigamo came in from the west with nothing behind it. So the real motorway stops north of Vaggeryd and a made-up one goes east over the real land there, in two bends of 1000 and 1500 m radius with a straight between, on banks and through cuttings, over road 846, the railway and two small roads, and under one that runs on a hill. Six houses stood in its way.
  - The leg ends in land that is already built and may not be moved. It stood 89 m higher there than it should by the real heights, since earlier joins had lifted the one side and sunk the other. The land between rises by that, evenly over 17.5 km, 0.5 % on top of its own slopes. The western arm of the lake at Hok is filled, since the square beside it was built without it, and road 799 and the railway turn 16 degrees in over the side.
  - Drawn from photographs: Skillingaryd's and Vaggeryd's churches (`churches.gd`) and Vaggeryd's station (`known_houses.gd`). Heights, and the sides the photographs do not show, are guesses.
  - Found on the way, and true of every place: a small road on a bridge over a bigger one was pulled down towards the road under it, since the even line took the two to meet there. Eleven bridges already built lay up to 5 m too low at one or both ends (by Räppe, Råslätt, Ljungarum, Stigamo, Smedby and Värnamo, and east of Horda), and so did four on this leg. They now stand on their banks (`UNDER_BY` in `terrain.gd`; `test_grade.gd` holds it there). The other way round, a bridge's bank could lie across the road it goes over: 5 m high by Alvesta (road 27), 3 m in Nybro. It now stops beside that road. A railway beside a road could jump sideways at a join (46 m south of Skillingaryd, found before it was built in).
  - Uncertain: how it runs on a real computer, and how the made-up motorway feels to drive. One edge of the asphalt lies 27 cm low at one spot in the forest (`ve02`). By Råslätt one end of an older bridge still lies 2.4 m low.
- **Alvesta straight on to Växjö, and the order from here (2027-01-02, build 99, Experiment; the owner: go on with the map to one Sweden that hangs together, small places and larger towns mixed, roads of a reasonable length, clean places, "vi utgår från Småland och ser till att allt hänger ihop därifrån").** Road 25/27 between Alvesta and Räppe is built, 8 km and 4 squares, and closes the second ring: Moheda, Alvesta, Växjö. Värnamo-Växjö is now 50 km (some 70 in reality) and no longer goes by Moheda. Alvesta's east side is whole.
  - New: the real country is pressed together by 5 % here, which D-038 had avoided ("nothing of it is squeezed"). The two sides, built for other roads, happened to stand 350 m too near each other; a cut would have put a made-up bend and a seam in the forest for the sake of 350 m. Houses there are 5 % narrower one way, which does not show. Not for more than that: at 10-15 % it would.
  - Order proposed, not decided: (1) the highland ring Vrigstad-Sävsjö-Vetlanda-Eksjö-Nässjö-Jönköping, four places; (2) Värnamo-Ljungby-Alvesta; (3) Kalmar-Oskarshamn and in to Vetlanda or Växjö; then out of Småland, Jönköping-Gränna-Linköping and Jönköping-Borås-Göteborg. Rings first, since each new road then has somewhere to go at both ends.
  - Open, and the owner's to decide before the map leaves Småland: a square is 1.6 MB of JSON in the repository (0.35 MB packed), 127 MB for the 80 there are. Småland is some 200 squares; the whole country's main roads would be over 2,000. That needs a packed format, and most likely the map data outside git.
  - Found on the way, true of every place: a railway cutting's slope took the edge of a street beside it, 1.5 m in Växjö (Teleborgsvägen). It stops at the asphalt now (`shaped` in `terrain.gd`; `test_grade.gd` holds it there).
- The country map's loose ends (2027-01-01): railways and rivers had gaps where the map pictures they are read from break off. `whole()` in `tools/sweden_map.py` closes a gap to the nearest end: the railways went from 11 parts to 2 (4 km of siding left), the rivers from 41 to 32, and a stub of E road near Uppsala that joined nothing is gone. Where a road ran out over a lake, bending it may no longer take it further out. 13 roads still cross more than 400 m of water there, most of them real bridges, banks or roads on the shore.
- Next: not decided. D-011's pause of new places stands for everything D-038 does not name.
- The whole map gone through (2027-01-01, build 94, on the owner's request; Experiment): all 32 built places, their seams and the country map. What was wrong: the generator cut the roadway out of houses also for ways that go *through* a house (OSM's tunnels), and where a yard's road ran into a garage, so about twenty buildings had lost a part or were gone; islands lay under water with their houses standing in the lake, since only a lake's outer shore was read; some houses were drawn twice; roofs on posts were built as closed sheds; a few roads ran to and fro or ended just short of a street. `tools/map_mend.py` and `tools/lake_islands.py` put the data right without moving a house (streets give way), and `test_fit.gd` holds it there: in every place no road takes a piece of a house and no villa stands in water. Every road meets its other half over every seam, and the country map is one net of roads that reaches every place. Left as they are: two glazed walks over streets in Jönköping, which are not built where they cross the street, and Bräcke, the held-out place, which is taken as the map has it.

## D-039 — A town's ground is evened out, and the Kungsleden bridge stays in the fjäll

- Date: 2027-01-01
- Status: the two directions are the owner's ("vi behöver definitivt sänka upplösningen på höjddatan i städer", "plattar till och normaliserar alla vägar och asfalterade ytor"; "i städerna ska de inte få Kungsleden bro, den är bara till för fjällkarta"). The technique and its numbers are an Experiment.
- Context: Jönköping read as lumpy and full of faults. Car roads had an even line already (D-037), but foot and cycle ways, squares, car parks and a city's laid middle lay straight on the 5 m grid of the 1 m ground model. Every OSM `path` on a bridge got the plank or suspension bridge made for Kungsleden, though in Sweden a `path` in town is mostly a foot and cycle way: Munksjöbron had one on each side.
- Decision: among houses the heights are evened out to about a 20 m model when a place is built, and laid ground gets the slope it has as a whole. Steps of more than about 1.5 m (quays, retaining walls) stay. The data files are not changed, and the country and the fjäll keep the measured ground.
- Decision: `_footbridge` is called by `FjallGenerator` only. Elsewhere a walking bridge has the towns' bridge, with a floor of planks and a wooden railing where the map gives no laid surface.
- Decision: Munksjöbron is the owner's own model (`game/assets/bridges`), and so are 28 houses round northern Munksjön (`game/assets/munksjon`), drawn in the game's materials.
- Alternative considered: coarser heights in `data/*.json`. Rejected: it would blur quays and walls and mean fetching every town again.
