# AI Studio Workflow

Status: Candidate

This is a deliberately small adaptation of Claude Code Game Studios for Open Walking Sim. The upstream project provides role-based agents, phase-aware workflows, checkpoints, review gates and extensive automation. It currently has 49 agents, 75 skills and 15 hooks, but its own README notes that the engine route and deep system-design workflow have not received the same external validation as its initial prototyping workflow.

We should borrow the useful process ideas without importing the entire framework.

## Adopt
1. Named specialist roles.
2. Phase-aware next steps.
3. Explicit checkpoints and decisions.
4. Review before implementation.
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

## Our loop
Explore → Challenge → Experiment → Synthesize → Decide → Record → Verify → Implement.

## Gates
A Product: game and non-goals are clear.
B Visual: visual language is supported by references.
C Architecture: major technical decisions have evidence or scoped experiments.
D Vertical slice: generate → refine → walk → photograph works in a small real place.

## Visual-reference protocol
References are evidence, not instructions. Preserve provenance. Record what is interesting and what should not be copied. User reactions are first-class evidence. Do not generate replacement art when the task is reference research.

## Rule
If the next action can be answered by research, comparison or a small experiment, do that before building production systems.
