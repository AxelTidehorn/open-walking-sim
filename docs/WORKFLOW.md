# Pre-Production Workflow

STATUS: PROPOSED

This project is intentionally documentation-first.

## Phase 0 — Understand

Before implementation:
- inspect this repository
- inspect relevant VJR code and design decisions
- identify reusable lessons
- identify assumptions
- identify unknowns

No implementation should happen merely because a proposal exists in docs.

## Phase 1 — Challenge the architecture

Use Claude and specialist game-development skills to:
- identify hidden assumptions
- find bottlenecks
- propose alternatives
- compare engines
- challenge the world model
- challenge the creator layer
- challenge streaming and vegetation
- challenge photography
- identify premature abstractions

The goal is a better architecture, not agreement.

## Phase 2 — Visual research

Use art/moodboard/ for:
- photographs
- screenshots
- film stills
- architecture
- Swedish towns and villages
- roads and infrastructure
- vegetation
- weather
- fog
- snow
- rain
- lighting
- color
- camera references
- relevant games

Each reference should ideally have a short note explaining what is useful and what should not be copied.

## Phase 3 — Architecture decision

After research, produce:
- engine decision
- world model decision
- generation strategy
- creator model
- streaming approach
- rendering approach
- asset strategy
- photography strategy

Record accepted and rejected alternatives.

Only then should production implementation begin.

## Phase 4 — Technical experiments

Build small throwaway experiments for:
- procedural building generation
- vegetation rendering
- terrain streaming
- browser/native comparison
- camera simulation
- wet surfaces
- wind
- snow/ice
- creator persistence

Experiments are allowed to be ugly. Their purpose is to answer questions.

Do not prematurely convert experiments into production architecture.

## Phase 5 — Vertical slice

Build a small section of Moheda.

The slice must prove the complete experience rather than maximize content.

## Phase 6 — Expand

Only after the vertical slice is convincing:
- improve generation
- improve detail
- improve authoring
- improve simulation
- improve photography
- expand Moheda
- test another location

The second location is important because it tests whether the framework is genuinely reusable.

## Rule

When a major architectural decision is made, update the relevant document.

Use:
- Hypothesis
- Candidate
- Experiment
- Accepted
- Rejected
- Deferred

Do not silently turn an experiment into an architectural rule.
