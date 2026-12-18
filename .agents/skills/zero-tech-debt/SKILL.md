---
name: zero-tech-debt
description: Refactor an Ash & Altar feature around its intended player experience and architecture. Use for technical debt reviews, structural cleanup, or removing obsolete save compatibility and accidental complexity.
---

# Zero Tech Debt

Describe in one or two sentences how the feature should work if designed today. Identify what players must still be able to do and which saved state matters.

1. Trace real callers before preserving a mode, wrapper, alias or fallback. Check Godot callbacks, signals, scenes, input actions, serialized keys, tests and replay fixtures. Distinguish current journeys from historical recordings.
2. Remove unused paths. Prefer one flow with names that describe gameplay. Split at a clear boundary such as simulation, persistence, controls or drawing. Avoid building a framework for a single feature.
3. Give each rule one owner. Keep gameplay decisions and seeded draws in the simulation. Let menus and prompts use the same eligibility rules as commands. Keep format conversion at the save boundary where possible.
4. Verify the intended flow and the assumptions removed. Follow [AGENTS.md](../../../AGENTS.md) and the [Godot checks](../../../docs/godot.md#verification-and-release). For saved state, compare a resumed journey with uninterrupted play. Preserve meaningful regression coverage when retiring old behavior.

Keep the change scoped to the feature. Report what was removed, what still needs compatibility and why. If old saves break, document affected journeys, restart requirements and settings in the release notes and handoff.
