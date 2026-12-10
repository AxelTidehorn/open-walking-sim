# Development Prompts

These prompts are intended for Claude and other development/research agents.

They are review prompts from the pre-production phase, designed to make the agent question the project. Since D-005 they are tools for when a review is needed, not steps before building.

Read docs/PRODUCT_DIRECTION.md and docs/WORKFLOW.md first.

These prompts are tools used when a review is actually needed. They must be interpreted against current accepted decisions and current scope; they do not reopen decisions unless the user explicitly asks.

Original order:
1. 01-architecture-review.md
2. 02-engine-evaluation.md
3. 03-world-model-review.md
4. 04-rendering-and-performance-review.md
5. 05-art-direction-review.md
6. 06-pre-production-plan.md

Their "do not write production code" lines apply to the review task itself.

## Documentation contract

If a review changes the understanding of current scope, product intent, non-goals, feature status or architecture, update the relevant documentation in the same change. Use docs/PRODUCT_DIRECTION.md for current scope and docs/DECISIONS.md for accepted changes.

## Documentation contract

If a review changes the understanding of current scope, product intent, non-goals, feature status or architecture, update the relevant documentation in the same change. Use docs/PRODUCT_DIRECTION.md for current scope and docs/DECISIONS.md for accepted changes.
