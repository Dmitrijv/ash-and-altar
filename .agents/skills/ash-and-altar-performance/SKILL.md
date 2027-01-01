---
name: ash-and-altar-performance
description: Use when planning or building large Ash & Altar features, scaling maps or crowds, or diagnosing Godot frame drops and stalls.
---

# Godot 4.8 Compatibility

Profile peak load (actors × candidates × updates/second). Target the largest cost first. At 2× speed and 60 FPS, one `Rules.step` and rendering share 16.67 ms.

Batch related queries (`work_targets`). Filter by tile (`resources_in`). Test depleted resources and unreachable goals. Share reverse distance fields by goal and movement rules, preserving neighbor order.

Schedule rare work by simulation time. Spread optional preparation across ticks with an exact fallback (`_prepare_march`). Bound caches. Rebuild derived indexes on input changes and load. Omit them from saves.

For visuals, test `a.distance_squared_to(b) <= r * r`. Before `_length`, reject targets beyond range on either axis. Preserve double precision, ties and RNG order. `Vector2` narrows doubles.

Hoist repeated lookups into typed locals. Use `any()` for existence. Count without `filter()`. Pack positions once per combat phase. Recheck health after hits. Give threads isolated snapshots. Justify threads or C++ with measured gains including copies and waits.

Cull drawing early. Preserve offscreen simulation. Redraw static layers on change. Reuse the `Sprites` atlas and `CombatArt` meshes. Check translucent overdraw. Cap terrain memory and per-frame uploads. Avoid per-frame `Texture2D.get_image()`.

Repeat [seeded checks](../../../docs/godot.md#performance-checks) before and after. Exercise the feature at peak. Use `scale.gd` for CPU time and save digest. Verify replays. Run `godot-battle-test.ps1` on fresh releases. Compare median, p95, late frames and spikes on first use or autosave. Use `-Realtime` for pacing.
