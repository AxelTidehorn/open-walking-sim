---
name: next-step
description: Identify the single highest-value next step.
user-invocable: true
---

Read README.md, docs/PRODUCT_DIRECTION.md, docs/WORKFLOW.md, docs/DECISIONS.md and docs/ARCHITECTURE_HYPOTHESIS.md.

Return:
1. current phase;
2. current product direction and established decisions;
3. most important unresolved product or technical question;
4. smallest useful next action;
5. what should not be done yet.

Judge the next step against docs/PRODUCT_DIRECTION.md. Do not invent conventional gameplay systems merely because they are familiar.

If the next step changes scope, product intent, feature status or an accepted decision, update the relevant documentation in the same change.

Building a feature in `game/` is a valid next step (D-005). If the step needs an explicit architecture decision (docs/WORKFLOW.md), say so and make the decision the step.
