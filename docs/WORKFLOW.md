# Workflow — Active Prototype Development

Status: Accepted (D-005, 2026-12-09)

Current product scope: docs/PRODUCT_DIRECTION.md (D-006).

Somewhere is developed by building, playing and improving the Godot prototype in `game/`. Architecture grows with the game: decisions are made when practical experience makes them well-founded, and accepted one at a time in docs/DECISIONS.md.

This replaces the linear pre-production workflow (understand → challenge → visual research → experiments → full architecture decision → vertical slice → expand). That process produced the product idea (D-001), the look (D-002) and the engine (D-003), but it required most of the architecture to be decided before features could be built, while several of those decisions need experience from implementation. See D-005.

## The loop

1. **Describe.** The user names a feature, idea or improvement.
2. **Inspect.** Read the relevant existing implementation; identify real technical risks.
3. **Recommend.** Propose a proportionate solution. Challenge bad ideas and needless complexity.
4. **Build.** Implement it in `game/`, in the existing structure where it fits.
   - **Red first pass for anything visual.** The first version of a new visual thing (an effect, object, particle, decal, shader branch) is drawn in a flat, loud contrast colour (red, or blue/magenta against red surroundings), at an exaggerated size, in a place the camera sees. Render it and confirm it is there, the right shape and in the right place before any real colour, lighting or tuning. Only then make it look right, and remove the debug colour. Reason: the post pass, palette quantisation, transparent-pass invisibility and class-specific vertex code all hide things silently; "invisible" must be told apart from "wrong" early. Check the red by looking at the picture, not by testing pixel values (quantisation turns red into dark red).
5. **Test and play.** Run the tests, check the Mobile renderer, use the result; adjust.
6. **Record.** Document important findings and decisions; nothing more.

If the work changes current scope, product intent, core loop, non-goals, feature/system status, or an accepted design/architecture decision, update the relevant documentation in the same change. Do not leave active documentation describing the old scope.

Repeat. A working prototype is a tool for better decisions, not a promise that all code is kept: temporary solutions, replacing earlier implementations and trying ideas in the game are allowed.

## How much investigation a change needs

**Build directly** when the change:
- is local and fits the existing structure;
- builds on accepted decisions;
- is easy to change if we learn something new.

**Investigate first** when the change:
- touches several parts of the system;
- introduces a new basic way of representing or storing data;
- risks locking us into a hard-to-change technical path.

Investigation means reading the code, a short comparison or a small throwaway test, scoped to the problem at hand. Then build.

**Explicit architecture decision** (recommendation → user decision → recorded in docs/DECISIONS.md) for:
- larger changes to the world model;
- the permanent representation of creator edits and regeneration;
- streaming and delivery of large geographic worlds;
- shared formats and systems that several future features will build on.

Even then, decide only what the current problem needs. Do not try to finish the whole Somewhere architecture at once.

## Not before there is a need

- General architecture without a concrete need, managers and abstraction layers, a universal WorldObject hierarchy, a general creator command system, general streaming infrastructure (one place's tiles: D-007).
- Deferred until a concrete need and a scoped plan: a full creator editor and advanced editing, a community library of places, accounts/publishing/online infrastructure, full-scale streaming and geographic packaging, general systems for future content and mods.

Existing GitHub issues keep their scope and status.

## Quality

- Run the relevant tests after a change (`game/tests/`, `game/tests/regression.sh`); check existing features do not break.
- Check the Mobile renderer (the iPad is only a test device, D-010); later Compatibility (web export, D-003).
- Watch performance and visual regressions: `game/tests/bench.sh` counts what a frame draws and fails over budget (game/README.md).
- Keep verified results, assumptions and open questions apart.
- Document important technical findings in the relevant README or doc; decisions in docs/DECISIONS.md.

## Throwaway experiments

`experiments/` is still the place for a question that is better answered outside the game (a look test, an engine or data-source comparison). Experiments are allowed to be ugly; their purpose is to answer questions. Most new work goes straight into `game/`.

## Documentation contract

Documentation is part of the implementation. A meaningful change to product scope, gameplay intent, non-goals, feature status, or architecture must update the relevant documentation in the same change.

Use docs/PRODUCT_DIRECTION.md for current product scope and docs/DECISIONS.md for accepted decisions. Historical experiment notes may remain historical, but they must not be used as current instructions.

## Rule

When a decision is made, record it in docs/DECISIONS.md and update the relevant document. Do not silently turn an experiment into an architectural rule.

## Status vocabulary

This is the single definition; other documents refer here.

- Hypothesis: a proposal written to be challenged.
- Candidate: the current preferred option, not yet accepted.
- Experiment: built or to be built to learn; not yet verified or decided. In `game/`, marks features and systems that are not yet verified.
- Accepted: decided by the user and recorded in docs/DECISIONS.md.
- Rejected: considered and turned down, with the reason recorded.
- Deferred: deliberately left open until it becomes a real problem.

Project phase (not a status word): Active Prototype Development, D-005. `game/` as a whole has status Prototype; see game/README.md.
