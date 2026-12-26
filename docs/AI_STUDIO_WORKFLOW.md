# AI Studio Workflow

Status: Candidate

This is a deliberately small adaptation of Claude Code Game Studios for Somewhere. The upstream project provides role-based agents, phase-aware workflows, checkpoints, review gates and extensive automation. It currently has 49 agents, 75 skills and 15 hooks, but its own README notes that the engine route and deep system-design workflow have not received the same external validation as its initial prototyping workflow.

We should borrow the useful process ideas without importing the entire framework.

## Adopt
1. Named specialist roles.
2. Phase-aware next steps.
3. Explicit checkpoints and decisions.
4. Review in proportion to the change (docs/WORKFLOW.md).
5. Evidence over confidence.
6. User remains creative authority.

## Do not adopt yet
- 49 agents
- 75 generic skills
- full studio hierarchy
- sprint/story bureaucracy
- economy/live-ops systems
- engine-specific agents before engine selection
- autonomous multi-agent implementation
- large registries and hook infrastructure

## Current product anchor

Before recommending or building a feature, read docs/PRODUCT_DIRECTION.md. The current player experience is walking, noticing, observing and photographing believable real places. Do not invent conventional game systems merely to provide a reward loop for the camera.

## Our loop
The loop in docs/WORKFLOW.md: Describe → Inspect → Recommend → Build → Test and play → Record.

## Milestones
These were pre-production gates; since D-005 they are milestones to reach, not conditions for building.

A Product: game and non-goals are clear.
B Visual: visual language is supported by references.
C Architecture: major technical decisions have evidence or scoped experiments.
D Core prototype: the walking + photography experience works in real generated places. This is an ongoing development target, not a gate that must be completed before building.

## Visual-reference protocol
References are evidence, not instructions. Preserve provenance. Record what is interesting and what should not be copied. User reactions are first-class evidence. Do not generate replacement art when the task is reference research.

## Rule
Build directly when a change is local and easy to change. Investigate first, briefly, when it touches several systems, introduces a new basic data representation or risks lock-in. Larger architecture needs an explicit user decision (docs/WORKFLOW.md).


## Documentation contract

Documentation is part of the working product, not a separate cleanup task.

When implementation, research, testing or user feedback changes the current scope, product intent, core loop, non-goals, feature status, or an accepted design/architecture decision, update the relevant document in the same change.

Use docs/PRODUCT_DIRECTION.md for current product scope and docs/DECISIONS.md for accepted decisions. Do not silently leave old scope in active documentation. Historical experiment notes may remain historical and should be labelled as such.

## Specialist routing and review (expanded workflow)

The existing technical-director coordinates work; creative-director and art-director retain their existing advisory roles. The owner is the only final decision-maker. Do not create a second hierarchy.

| Work | Primary role | Review as relevant |
|---|---|---|
| Walking, driving, collision | physics-specialist | gameplay-ux-specialist, audio-specialist, verification-specialist |
| Geographic data and generation | world-builder, gis-specialist | performance-specialist, verification-specialist |
| Rendering and atmosphere | rendering-specialist | technical-art-specialist, performance-specialist |
| Assets and visual consistency | technical-art-specialist, art-director | rendering-specialist |
| Sound | audio-specialist | gameplay-ux-specialist |
| Controls and photography | gameplay-ux-specialist, photography-designer | verification-specialist |
| Architecture and cross-system changes | technical-director | relevant specialists, performance-specialist, verification-specialist |

Use one role for small reversible changes; for cross-system or risky changes, select a lead and only relevant reviewers. Delegate read-only investigation in parallel when supported; assign disjoint write scopes or integrate sequentially. Reviewers report findings and evidence, not automatic approvals. Resolve conflicts against accepted decisions and measurements; escalate creative or architectural choices to the owner. If separate agents are unavailable, explicitly label a single-agent review as such. Never imply a role file starts an autonomous process.

Handoff: issue and accepted constraints; inspected paths; proposed change and ownership; evidence/test commands; risks and open questions. PR summary should identify actual reviewers, tests run/not run and unresolved findings. No mandatory bureaucracy for local fixes.

Examples: #202 physics + audio + UX; #203 first audit existing D-035 driving, then physics + performance + verification; #201 review D-036 cache before world/GIS + performance investigation. These issues are proposals, not accepted architecture.
