# World size and performance

**Large (240 × 160) is the default. Small (120 × 80) uses the same Windows build and native extension.** The [performance checks](godot.md#performance-checks) default to Large. For Small, append `-- --small` to the Godot command for `scale.gd` or pass `-Small` to `./tools/godot-battle-test.ps1`. The measurements below describe the dated builds and hardware used for each experiment.

## Combat rendering, 24 December 2026

The [battle driver](../godot/tests/world/battle.gd) compares the native Windows release at `98a6594` with this pass. Both use the Ryzen AI 9 HX 470, Radeon 890M, Godot 4.8 Compatibility, 120 × 80, Wide at 1280 × 720, storm, dummy audio, VSync off and Ember 471064. Each case measures 480 intervals. The working settlement has 21 buildings, 25 assigned workers, 40 troops and 100 attackers. Health is raised to keep the crowd in play.

**Where the time went.** In a separate 240-frame diagnostic, hiding world objects reduced the working median from 21–23 ms to 15 ms. Hiding the effects and markers layer brought it to 13 ms. These timings overlap. A frame with 48 simultaneous wraith impacts could issue over 3,000 draw calls. The simulation alone took about 1.4 ms per tick.

**Fixed steps.** This pair uses the same [release test](godot.md#performance-checks) with draw counters enabled. Late frames took over 16.67 ms. The rally case calls the two tower crews down to join the other 38 troops.

| Fight | Median ms before → after | p95 ms before → after | Late / 480 before → after |
|---|---:|---:|---:|
| 1× | 14.97 → 9.07 | 21.85 → 11.83 | 204 → 0 |
| 2× | 15.95 → 7.15 | 24.04 → 11.21 | 214 → 0 |
| 2× working | 17.59 → 10.95 | 24.63 → 13.19 | 274 → 1 |
| 2× working with rally | 23.42 → 11.17 | 32.25 → 15.27 | 423 → 6 |
| 2× working with 200 attackers | 31.25 → 13.31 | 37.15 → 18.76 | 445 → 47 |

Median draw calls in the working fight fell from 1,783 to 712 and the peak from 3,511 to 971. The one late frame launched the autosave at 16.72 ms. The separate arrival case spent 10.17 ms on the warning and 14.15 ms on the spawn, up from 7.52 and 11.76 ms in the comparison run.

**Repeatability.** A second fixed-step run of the 100-attacker working fight recorded a 10.63 ms median, 13.39 ms p95 and three late frames. With the 60 FPS cap and the game clock running, the two runs averaged 48.91 and 51.93 FPS before, then 59.98 FPS both times. The slowest rolling 60 frames went from 41.63–46.52 to 59.49–59.60 FPS. Individual frames still reached 26.83 ms.

**Stress test.** With 200 attackers on Small, average frame rate improved from 36.94 to 59.93 FPS. Run this case with `./tools/godot-battle-test.ps1 -Small -Stress -Realtime`. The slowest rolling 60 frames improved from 31.86 to 59.36 FPS. The cap allows faster frames to make up for slower ones. With fixed steps and no cap, 29–47 of 480 frames still exceeded 16.67 ms across two runs. Use fixed steps to compare the same moments in combat, since elapsed game time varies with frame rate in the capped test.

**Simulation.** Taking the median of three headless runs per build, the [scale test](../godot/tests/world/scale.gd) went from 1,336 to 1,288 µs per tick and 159 to 104 µs for night visibility. Adding a wood wall on the first walkable tile brought tick time to 2,015 µs before and 1,462 µs after. Both scenarios preserved their respective save digests after 480 ticks.

**Daylight markers.** Starting with the same fight, set the clock to 10 seconds and shift every other attacker 900 pixels east. Across 121 calls per run, `Hud.threats` returned 50 enemies per call in both builds. Median time dropped from 4,580 to 113 µs. This case stresses the cost of checking distant enemies against every sight source.

**Adding units and effects.** Keep combat decisions in `Rules.step` at 30 Hz. Pack positions once per targeting phase and recheck health after earlier strikes. The native sight and depth queries use double precision and preserve input order for ties. Register new eight-frame actor strips in [Sprites](../godot/world/sprites.gd) to share the atlas with shadows and hit flashes. For repeated attacks, share [mesh geometry](../godot/world/combat_art.gd) across units at the same tick of the animation. Keep positions and facing in the draw transform so the cache stays independent of population and map size.

## Windows client pass, 24 December 2026

Compared `96700f4` with this pass on a Ryzen AI 9 HX 470, Radeon 890M, Windows x86-64, Godot 4.8 Compatibility. Both used the corrected arrival window, Ember 471064 and equal resource density at each size. Large doubles both dimensions and translates the origin and noise. The first draw excludes game creation and the opening save. The rendered numbers below use hidden 1280 × 720 releases, Wide, storm, dummy audio, VSync off and 480 scripted intervals at 2×.

The [headless check](../godot/tests/world/scale.gd) times simulation and visible enemies separately, then forces 21 hearth field rebuilds from the indexed map. These editor medians include the Godot boundary. The 480-tick working battle ended with the same serialized state digest before and after at each size. Tests also compare every route parent and distance before, during and after a bridge crossing in all five regions.

| CPU work in ms | 120 × 80 before | After | 240 × 160 before | After |
|---|---:|---:|---:|---:|
| Simulation tick | 4.28 | 1.94 | 4.67 | 2.41 |
| Visible enemies | 1.19 | 0.25 | 1.15 | 0.40 |
| Hearth field | 14.17 | 0.06 | 53.01 | 0.24 |

**Rendered frames.** The uncapped runs below use the last baseline and final export for each size. The arrival case measures first draw, warning and spawn. The working fight has 65 colonists, 21 buildings, all 25 workers assigned and 100 attackers. Late frames took more than 16.67 ms.

| Map and build | First draw | Warning / spawn (ms) | Working fight median / p95 (ms) | Late frames | Save frame (ms) |
|---|---:|---:|---:|---:|---:|
| 120 × 80 baseline | 2.79 s | 14.07 / 13.92 | 20.58 / 28.89 | 402 / 480 | 30.30 |
| 120 × 80 accelerated | 1.35 s | 16.73 / 17.12 | 19.49 / 27.18 | 318 / 480 | 26.66 |
| 240 × 160 baseline | 10.23 s | 54.65 / 26.69 | 20.59 / 33.49 | 366 / 480 | 27.21 |
| 240 × 160 accelerated | 4.81 s | 10.50 / 17.24 | 21.02 / 29.27 | 325 / 480 | 41.58 |

First draw and the large-map warning improved consistently. Frame times varied with machine activity, including other checks during uncapped runs. A second 240 × 160 baseline gave 9.97 s, a 30.81 ms warning and a 19.31 ms working median. An earlier accelerated build before indexing renewable resources gave 5.58 s, 10.84 ms and 16.20 ms. The full-frame data does not establish a consistent median gain. The 41.58 ms save frame was the longest in the final working fight.

**Frame pacing.** With the 60 FPS cap, normal elapsed time and catch-up ticks, the working fight still falls short of 60 FPS. The table shows each 480-frame average and its slowest rolling 60 frames. The 240 × 160 repeat ran immediately after its baseline with the other suites stopped. Elapsed time changes how many ticks fit into 480 frames. Use the fixed-step checks above for simulation parity.

| Map | Baseline FPS | Accelerated FPS | Slowest 60 before | Slowest 60 after |
|---|---:|---:|---:|---:|
| 120 × 80 | 43.69 | 49.27 | 39.88 | 45.28 |
| 240 × 160 | 41.59 | 48.87, 49.64 | 38.58 | 43.23, 46.28 |

**Expansion.** Isolated editor runs at 240 × 160 with 100 people and 100 buildings used 11 calls per operation without drawing. Opening Work fell from 193–205 ms to 0.68–1.18 ms and checking visible Cottage sites from 169–286 ms to 7.37–14.81 ms. The final plant regrowth scan took 0.067 ms against 3.20 ms on the same 8,453 resources. Resource searches still cover the whole map for distant jobs and salvage.

To stage the district, start with the working camp, add 35 settlers and extend each diagonal with four campfires six tiles apart on both axes. Sample the combined build area with Godot RNG seed 42, placing 35 staffed farms followed by 28 cottages on legal plots. Check the same five Work target IDs, suggested Cottage at (2916, 1908) and 132 valid sites in a 1280 × 720 view centered on the hearth.

**Terrain.** The native base painter matched the script's pixels, water mask and decorative stream across five regions. A separate 120 × 80 editor test of 22 alternating 75-pixel pans at Wide reduced the median from 0.63 to 0.40 ms. Indexing resources and motes limits lookups during movement. The ground and mask still cover the whole world. Mountains, details, uploads and memory still scale with map area.

**Autosaves.** Nine rotating headless release comparisons per size used a staged 65-person, 21-building fight, changed 100 wood records per save, then mutated the live run before joining. Median handoff fell from 5.47 to 4.86 ms at 120 × 80, 16.77 to 8.86 ms at 240 × 160 and 35.02 to 29.02 ms at 360 × 240. These isolated save tests excluded the native kernels. The writer still validates and replaces the same JSON. The main thread compares every resource and copies changed records, the tile array and mutable game state. See the [earlier experiment](#autosaves) for the faster case with known changes.

**Map coverage.** The larger opening survey covered 16 seeds per region, both clearings, first deliveries, carts, connectivity, save reloads and 1,056 raid formations per region. The largest opening save was 887,464 bytes before the timestamp. This leaves late-game capacity, handheld and console timing, and travel balance to verify.

## Earlier desktop experiments

The rest of this page describes the December 21–22 builds and proposed work as of that benchmark. The hardware, client and experimental drivers differ from the Windows pass above.

**At 360 × 240, a town of 100 people and 100 buildings averaged 59.97 FPS against ten attackers and 44.04 FPS against 100 on a desktop.** The lighter fight still had a 35 ms autosave frame. Opening Work took 217 ms. A separate arrival test took 22.76 seconds to draw the first frame and 72.83 ms to issue the raid warning. The [roadmap](roadmap.md) starts at 240 × 160 and keeps the final size open.

## Test setup

Measured 21–22 December 2026 on isolated copies of `a360d79` with local edits. Godot 4.8 Windows x86-64 release, Compatibility renderer, Ryzen 7 5800X3D, RTX 3080 Ti. Only the Valley was measured. These results establish neither Ashlands performance nor a Steam Deck or console budget. The tests included no NPC outposts, new event system or teleportation.

**Rebuild the comparison.** Start with the [Windows performance checks](godot.md#performance-checks) and [battle driver](../godot/tests/world/battle.gd). Run each size with fixed steps and repeat with `-Realtime`. The other dimensions in these tables came from local experiments. Use separate profiles and change one variable at a time.

**Scale density.** The experiments translated the [Valley origin](../godot/sim/valley.gd) by half the extra columns and rows and subtracted that offset when sampling elevation and moisture. This kept the starting landscape comparable. The [wild resource attempts](../godot/sim/map.gd) (420 and the first 22), the 24 attempts per plant type and the herd size of 12 scaled by area, rounded to whole counts. Actual resource counts vary.

**Draw frames.** Use the Ember, seed 471064, storm, Wide at 1280 × 720, 2× speed, VSync off, dummy audio and a hidden window. Raise health to keep everyone fighting. Warm up with 12 draws at zero elapsed time. Measure 480 intervals between draws per case. Uncapped runs feed 1/60 s per frame. Capped runs use elapsed time, including the limiter and catch-up ticks. Neither measures the physical display. Small differences between runs can reflect other machine activity.

**Correct the arrival window.** The original scripted case ended at game time `395 + 85/30 + 480 × 2/60 ≈ 413.83` seconds, before the warning at 415 and spawn at 425. Discard that run. After the 85 setup ticks, set day 50 and `s.clock = Rules.SECOND_WAVE - 13.0`, then recalculate `elapsed` and the weather deadline before queuing the wave. Require both events in the sample. The measurements below used this correction in isolation.

## Terrain and camera

One run per size. Creation times cover `Rules.create_game`. The opening save and cold first draw were timed separately in the eight-building arrival case. Peak RAM is the process working set across both cases. Pan measures the median of 22 calls to `Terrain.prepare` alternating 75 pixels left and right in the working settlement.

| Tiles | Nodes | Deer | Create ms | Opening save ms | First draw s | Peak MiB | Pan ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| 120 × 80 | 2,181 | 12 | 44 | 28 | 2.49 | 346 | 0.41 |
| 180 × 120 | 4,929 | 27 | 90 | 65 | 5.73 | 530 | 0.92 |
| 240 × 160 | 8,453 | 48 | 158 | 97 | 10.55 | 744 | 1.56 |
| 360 × 240 | 17,981 | 108 | 338 | 226 | 22.76 | 1,440 | 3.61 |
| 480 × 320 | 31,292 | 192 | 649 | 429 | 42.01 | 2,483 | 5.90 |

[Ground](../godot/world/ground.gd) already paints strips on worker threads, waits for all of them and assembles full-world images. [Terrain](../godot/world/terrain.gd) uploads the ground and mask. At 360 × 240, two base images alone need about 237 MiB (8640 × 5760 pixels at four RGBA bytes plus one mask byte), before temporary strips, mipmaps or GPU copies. A 64-pixel margin delays the next visibility refresh, which still scans all resources and motes.

**Proposed test.** Start with 32 × 32 tile chunks, a bounded cache and a margin ahead of movement. Bake from stable world coordinates with neighbor data at borders. Limit uploads per frame and discard stale work when changing journeys. Measure cold start, rapid reversals, peak RAM and GPU memory. Inspect seams, mountains, water, Ashlands magma, weather and fortifications at both zooms. Chunk size is untested.

The [map panel](../godot/ui/panels.gd) floors `480 / rows` for terrain but uses the fractional scale for markers. At 480 × 320 these are 1 and 1.5 pixels per tile. Above 480 rows the terrain cell becomes zero. Use one projection for ground, markers and selection, then test distant edges.

## Raids and ordinary ticks

One uncapped run per case and size. Both have 65 colonists, including 40 troops, and 100 attackers. **Arrival** has eight buildings and 25 idle settlers. **Battle** starts with all attackers in sight, 21 buildings and 25 assigned gatherers. All times are milliseconds per rendered frame. Late means over 16.67 ms. Autosave is the whole frame that launched it.

| Tiles | Arrival warning | Arrival spawn | Battle median | p95 | p99 | Worst | Late / 480 | Autosave |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 120 × 80 | 16.88 | 14.30 | 14.06 | 15.22 | 21.24 | 24.02 | 16 | 15.64 |
| 180 × 120 | 24.10 | 13.61 | 13.84 | 15.08 | 19.73 | 24.22 | 9 | 17.76 |
| 240 × 160 | 36.44 | 13.90 | 13.89 | 16.31 | 21.35 | 24.35 | 21 | 20.88 |
| 360 × 240 | 72.83 | 15.86 | 14.36 | 17.59 | 22.09 | 31.06 | 30 | 31.06 |
| 480 × 320 | 126.96 | 15.83 | 14.80 | 16.73 | 21.68 | 43.16 | 24 | 43.16 |

**Headless first day.** Run the Ember on seeds 471064, 42 and 2048. Light the hearth at spawn, provide 1,000 food, assign two woodcutters, a miner and a forager, order a tower at its suggested site and stand still. Clear the cached route field before timing 14,400 calls to `Rules.step` at 30 Hz. Each range spans the three seeds. In all 15 cases the worst tick was the first warning, zero-based tick 10,799.

| Tiles | Step p95 ms | Worst tick ms |
|---|---:|---:|
| 120 × 80 | 0.117–0.140 | 8.243–9.416 |
| 180 × 120 | 0.156–0.161 | 17.222–17.811 |
| 240 × 160 | 0.192–0.199 | 28.855–29.859 |
| 360 × 240 | 0.326–0.364 | 66.448–67.891 |
| 480 × 320 | 0.568–0.617 | 122.781–135.146 |

## Sprawling settlement

Extend the 21-building battle with four diagonal chains of four Forward Campfires, 35 staffed Plantations and 28 Cottages. Use seed 42 for site selection. The resulting 100 buildings support 40 troops, 25 gatherers and 35 extra farmers. Ten attackers match the size of the second wave on night 15, when 20 split evenly across dusk and the second wave. Both fights are staged.

One real-time run per fight at 360 × 240, 108 deer, 2× and a 60 FPS cap. The slowest span covers 60 consecutive frames. Frame times include the limiter.

| Attackers | Average FPS | Slowest span FPS | p95 ms | p99 ms | Worst ms | Autosave ms |
|---|---:|---:|---:|---:|---:|---:|
| 10 | 59.97 | 58.96 | 18.48 | 21.19 | 35.23 | 35.23 |
| 100 | 44.04 | 40.51 | 28.72 | 42.42 | 47.90 | 38.11 |

Two uncapped runs per row. Values are in run order.

| Tiles | Attackers | Median ms | p95 ms | Late / 480 |
|---|---:|---:|---:|---:|
| 240 × 160 | 100 | 20.31 / 20.27 | 23.60 / 31.77 | 480 / 480 |
| 360 × 240 | 10 | 14.38 / 14.43 | 21.90 / 25.55 | 79 / 102 |
| 360 × 240 | 100 | 20.58 / 20.38 | 28.29 / 23.38 | 480 / 480 |

Cutting the map from 86,400 to 38,400 tiles barely moved the median in this stress case. Every frame missed the target. Improving first draw and raid planning still leaves sustained combat to profile.

## Work and placement

Median of five [Work menu](../godot/ui/menus.gd) builds in the 21-building battle, measured outside the frame sample.

| Tiles | 120 × 80 | 180 × 120 | 240 × 160 | 360 × 240 | 480 × 320 |
|---|---:|---:|---:|---:|---:|
| Work ms | 16.22 | 37.17 | 62.67 | 160.51 | 240.39 |

**Work.** In the 360 × 240 town with 100 buildings, opening Work took 216.71 ms. Four separate `find_work` calls for wood, stone, forage and relics took 211.38 ms. An experimental GDScript lookup collected assigned job IDs once, grouped available resources in one ordered pass and called `nearest` per group. It returned the same four targets in **12.64 ms** on this seed. This timed just those lookups. Test other origins, reserved jobs, empty stock and replanting. Equal distances favor the last eligible item in map order.

**Placement.** At 240 × 160, going from 21 to 100 buildings grew the Cottage preview from 277 candidates in 6.6 ms to 1,767 in about 150 ms. At 360 × 240, `build_area` plus `site_error` checked 1,755 candidates, 246 valid, in 152.84 ms. Finding a suggested site separately took 11.31 ms (medians of three). Cache footprints and affected build areas. Check unfinished sites, removal, campfire reach and the Quarry exception against [colony rules](../godot/sim/colony.gd).

**Local queries.** Reuse [`nodeByCell` and `resources_in`](../godot/sim/state.gd) for bounded searches. Preserve global nearest choices where the job has no range limit. Update the index on additions, moves, removals and reordering. Amount changes alone leave positions intact. Profile `ripen_plants` separately. It still scans all nodes every whole second. A queue of regrowth deadlines could skip inactive plants.

## Hearth routes

The [cached route field](../godot/sim/movement.gd) runs a breadth-first search outward from the hearth. The first raid warning pays for a full rebuild if the cache is cold. Precomputing at settlement shifts that work earlier. Each range below spans three seed medians, in milliseconds per rebuild. Times exclude preparing the byte mask for the packed and native variants.

| Tiles | Game GDScript | Packed GDScript | C++ | Rust | Mask preparation |
|---|---:|---:|---:|---:|---:|
| 120 × 80 | 6.61–7.65 | 2.65–3.07 | 0.069–0.095 | 0.075–0.086 | 1.63–1.65 |
| 180 × 120 | 14.34–18.61 | 6.15–6.56 | 0.168–0.172 | 0.186–0.189 | 3.40–3.53 |
| 240 × 160 | 27.25–28.06 | 10.93–11.62 | 0.305–0.313 | 0.336–0.349 | 5.93–6.10 |
| 360 × 240 | 62.78–63.26 | 25.76–27.45 | 0.625–0.634 | 0.800–0.818 | 13.42–15.71 |
| 480 × 320 | 120.08–122.89 | 43.57–46.33 | 1.078–1.119 | 1.002–1.017 | 24.42–24.69 |
| 600 × 400 | 176.16–186.06 | — | 1.733–1.758 | 1.574–2.035 | 45.63–46.20 |
| 960 × 640 | 469.35–474.98 | — | 5.073–5.177 | 5.290–5.329 | 99.45–101.29 |

**Method.** Use the first-day setup before any fortifications. Erase `raidPaths` before each of five `_hearth_paths` runs. Time packing separately once per seed. Export columns, rows and hearth index as little-endian 32-bit integers, one walkability byte per cell, then the signed 32-bit parent and distance arrays. Set unseen entries to −1, home parent to home and home distance to zero. Visit left, right, up, down without row wrapping.

Preallocate the queue, parents and distances in packed GDScript (seven runs). Use standalone C++17 (MSVC `/O2`) and Rust (`rustc -O`, edition 2021) with one warm-up and 51 timed runs each. Packed GDScript matched every parent and distance on 15 maps. Both native implementations matched on all 21. An earlier Rust run at 360 × 240 took 0.760–0.792 ms. The table uses the repeat alongside C++. Neither native result includes the Godot boundary or returning data to the engine.

**Port decision.** Both languages handled this search quickly. Prefer C++ for [Godot's official binding](https://docs.godotengine.org/en/4.8/tutorials/scripting/cpp/about_godot_cpp.html) and fewer toolchain assumptions on future ports. [Rust bindings](https://godot-rust.github.io/book/) are community maintained. Confirm [console support](https://godotengine.org/consoles/) with each port provider, including dynamic or static linking. No console toolchain was tested here.

The [GDExtension adapter](../native/bindings.cpp) passes packed buffers to the search. Building a fresh mask at 360 × 240 consumed most of a frame. The game indexes walkable terrain once and overlays structures when rebuilding the hearth field. Test breach planning, ally gates, bridges and destroyed defenses. Include conversion, transfer and invalidation in the integrated timing.

## Autosaves

The [clock](../godot/app/clock.gd) requests an autosave every six real seconds during play. In the December 21–22 baseline, the main thread deep-copied the run with `run.duplicate(true)`. The writer encoded JSON, wrote a temporary file, read it back, parsed and validated it, then replaced the old file with backup and rollback. [Saves](../godot/platform/saves.gd) now reuses unchanged resource records in each snapshot. Passing live state to that thread would lose the point-in-time guarantee.

**Paired headless test.** All fixtures had 100 attackers. Times in milliseconds compare the original deep copy with a snapshot that tracked changed records. Handoff ends when the worker starts. Total includes waiting for the worker and disk. Cache creation happens once at load.

| Tiles | People / buildings | Pairs | Cache build | Handoff median | Handoff p95 | Total median |
|---|---:|---:|---:|---:|---:|---:|
| 120 × 80 | 65 / 21 | 9 | 1.27 | 1.55 → 0.44 | 1.97 → 0.65 | 31 → 30 |
| 360 × 240 | 100 / 100 | 21 | 15.20 | 17.73 → 1.16 | 20.11 → 1.50 | 256 → 234 |
| 480 × 320 | 65 / 21 | 9 | 26.54 | 32.86 → 1.10 | 33.49 → 1.48 | 459 → 398 |

For each pair, change 100 wood records and alternate which implementation runs first. Immediately after queuing each save, change live stock, a resource and a worker's hunger before joining. **All 78 writes** reloaded with the hearth referencing the actual building and produced the expected pre-mutation JSON on re-encoding. The 93% reduction at 360 × 240 applies to median handoff. That experiment did not measure rendered FPS. Pause, quit and other blocking saves can still wait for the writer.

**Snapshot design.** Keep a private immutable copy of tiles and resource records per journey. Replace changed records and shallow-copy their ordered list for each save. Deep-copy the remaining mutable state, including actors. Omit effects, sounds, `raidPaths`, the duplicate hearth reference and derived indexes (`nodeByCell`, `schoolPools`, `schoolChange`, `finCells`). Rebuild indexes and restore the hearth reference on load. Keep the existing JSON and verification path.

The experiment knew which records changed. The game compares saved records against the current resources. Explicit change tracking would need to cover pickup, depletion, returned cargo, `ripeAt`, bloom changes, uprooting, replanting, removal and ordering. Never mutate records visible to a pending write. Test changes during a write, failed writes and retries, slot switches, immediate reads, pause, disconnect, suspend and quit. Extend the [storage tests](../godot/tests/platform/storage.gd) to keep the last valid save and prevent an older write from replacing a newer one.

## Save capacity

The snapshot optimization leaves file size unchanged. The [reader](../godot/platform/saves.gd) caps files at **4 MiB (4,194,304 bytes)** and checks the exact map dimensions. Initial JSON sizes cover three seeds after opening orders but before the first tick. Battle sizes come from the separate 21-building fixture. These are UTF-8 bytes before adding the save timestamp.

| Tiles | Area | Initial JSON bytes | Battle JSON bytes | Initial saves passed |
|---|---:|---:|---:|---:|
| 120 × 80 | 1× | 192,143–223,732 | 269,022 | 3/3 |
| 180 × 120 | 2.25× | 451,500–506,925 | 552,017 | 3/3 |
| 240 × 160 | 4× | 827,877–882,459 | 927,419 | 3/3 |
| 360 × 240 | 9× | 1,862,043–1,920,158 | 1,965,489 | 3/3 |
| 480 × 320 | 16× | 3,326,548–3,392,472 | 3,437,634 | 3/3 |
| 600 × 400 | 25× | 5,143,621–5,337,803 | — | 0/3 |
| 960 × 640 | 64× | 13,444,077–13,689,056 | — | 0/3 |

The two largest cases only tested generation, routes and saves headlessly. They generated in about 1.0 and 2.6–2.8 seconds with 300 and 768 deer respectively. All six saves exceeded the limit. The largest successful initial size, 480 × 320, still needs a late-game and endless save test.

**Journey compatibility.** The reader accepts 120 × 80 and 240 × 160 in the current save format. The [release notes](release.md#journey-compatibility) cover the restart requirement for earlier journeys.

If full saves become too large, version the generator and store region, dimensions, seed and changes to the generated world. Preserve removals, additions, IDs, order, timers, random streams and all live state. Test regeneration against a full snapshot across upgrades. A seed alone cannot reproduce a map after its generation rules change.
