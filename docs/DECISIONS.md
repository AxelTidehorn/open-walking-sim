# Architecture Decisions

No major architectural decisions have been accepted yet. Product decisions are recorded below.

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
