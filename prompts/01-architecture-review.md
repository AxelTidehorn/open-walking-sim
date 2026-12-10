# Prompt: Architecture Review

Read:
- README.md
- docs/PRODUCT_DIRECTION.md
- docs/ARCHITECTURE_HYPOTHESIS.md
- docs/ART_DIRECTION.md
- docs/WORKFLOW.md
- docs/DECISIONS.md
- all relevant material in art/moodboard/

Do NOT write production code.

Do NOT assume the architecture hypothesis is correct.

Try to break it.

Evaluate:
1. current product boundaries against docs/PRODUCT_DIRECTION.md
2. world representation
3. deterministic generation
4. creator layer
5. semantic world model
6. streaming
7. vegetation
8. environmental simulation
9. player movement
10. photography
11. persistence
12. engine/platform assumptions
13. performance risks
14. tooling risks
15. AI-agent maintainability

For each major issue:
- explain why it matters
- estimate cost of changing it later
- propose alternatives
- state what evidence would resolve uncertainty

Explicitly identify:
- decisions that must be made now
- whether any proposed architecture is being driven by future scope rather than the current walking/photography goal
- decisions that should remain open
- abstractions that should be deleted
- experiments needed before architecture is accepted

End with a revised architecture hypothesis, clearly labelled as another hypothesis.

If the review changes current scope, non-goals or accepted direction, update the relevant documentation in the same change rather than leaving the repository stale.

No implementation.
