---
name: decision-gate
description: Check how much investigation or decision a planned change needs before building it.
user-invocable: true
---

Replaces the pre-production gate (D-005). Read docs/WORKFLOW.md, docs/DECISIONS.md and the code the change touches.

Classify the change as one of:
- Build directly: local, fits the existing structure, builds on accepted decisions, easy to change.
- Investigate first: touches several systems, introduces a new basic way to represent or store data, or risks lock-in. Name the smallest investigation that answers it.
- Explicit architecture decision: larger world-model change, permanent representation of creator edits and regeneration, streaming and delivery of large worlds, or a shared format several features will build on. Name the decision the user must make and the options.

Give the reason in one or two lines. Do not use this to block ordinary features, and do not mark anything Accepted.
