# Ash & Altar · Godot port plan

Build a native **Godot 4.8 Standard** game in `godot/` using typed GDScript. Target Windows on Steam first. Keep the JavaScript game playable as the reference and the sprite workshop as an art tool. The native build should run offline without Node, a browser or a server.

**First milestone** — Play the Ember on valley `471064` from the title through the first night and into dawn. Build and staff a plantation, mine stone, raise defenses, save, disconnect the controller, relaunch and continue. This exercises the simulation, interface, renderer and saves together before spending time matching every effect.

Use commit `9692f48` as the baseline. Preserve the single-plane game, balance, both heroes and three-night campaign. Defer new content, Steam achievements and cloud sync. All Godot paths, commands and assignments below are proposed.

## Run four workstreams in parallel

Start all four agents together. Use the existing [project contracts](../AGENTS.md) for gameplay. Scope GDScript conventions to `godot/` and leave the browser source in JavaScript. Paths in the assignments are relative to `godot/` unless stated otherwise.

| Stage | Lead · integration | A · rules | B · world | C · controls and UI |
|---|---|---|---|---|
| 0 · Establish the reference | Pin [editor and templates](https://godotengine.org/download/archive/4.8-stable/), create the project, root scene, input map, test runner and Windows preset. Prove an empty export launches. | Record maps, save samples and command traces from Node. Agree on fields with the lead. | Export both sheets, stage art and fonts, check pivots and transparency. | Record the browser route, screen transitions, action bindings and screenshots. |
| 1 · Settle | Wire the clock, screen changes and save adapter. Test a mid-haul reload. | Port data, state, map, movement, hearth, placement and hauling. | Draw a seeded valley, actors, cargo and placement preview. Expose one camera transform. | Build title, hero choice, movement controls, HUD, build menu, placement and pausing. |
| 2 · Survive | Connect sound cues and the scripted native route. Test through first dawn in a Windows export. | Complete food, visitors, training, Fire craft, weather, raids, powers and outcomes. | Add ground detail, occlusion, night lighting, weather and combat feedback. | Add Work, People, Research, troop commands, traveler choices, map, settings and Continue. |
| 3 · Complete | Render audio assets, finish playback and test save failures, exit and updates. | Finish both tech trees, altar, troop recall, repair, boss, defeat and endless play. | Match remaining frames, effects, transitions and edge views. Profile loading and busy nights. | Finish guide, altar, confirmations, victory, defeat, retry and controller-accessible Quit. |
| 4 · Verify | Run clean import, tests, export and installed-build checks. | Investigate the first differing tick in each replay. | Compare captures and measure frame times on target hardware. | Repeat routes with keyboard, physical pad and TV. Record issues separately from scripted results. |

**Ownership.** The lead owns `project.godot`, `export_presets.cfg`, the main scene, `app/`, `platform/`, `audio/`, `tests/run.gd`, `tests/journey.gd`, root configuration and CI. A owns `sim/` and fixture generation. B owns `world/` and `art/`. C owns `input/` and `ui/`. Each adds tests under its own `tests/<area>/`. The lead runs shared imports and exports. Keep one editor per scene, including its import settings.

**Handoffs.** In stage 0 agree on run fields, actions, menu rows, cue names and camera coordinates. A supplies a fresh run and a mid-delivery save so B and C can render real data immediately. If a worker becomes available early, the lead can transfer ownership of the audio directory and offline exporter together. Report changed paths, checks, first failure and outstanding hardware work at each handoff.

**Integration order.** Import assets, compare rules, connect controls and saves, then attach world, UI and audio. Stage 1 ends with placement and delivery after the tick 155 reload below. Stage 2 ends with the first dawn on `471064`. Stage 3 ends with both campaign routes and all loss paths. Keep each passing build available while the next stage runs.

## Shared behavior

The lead wires a single run to all four workstreams. C sends named actions and movement. A exposes run creation, command validation, queries and one fixed step. Commands return an empty string on success or a player-facing reason on rejection. B and C read the same state and never advance it. The host drains sound cues once per frame. Save only run data and settings, keeping scene nodes, callbacks, input state and playback out of the files.

### Simulation

Mirror [data and balance](../src/game/data.js), [run state](../src/game/state.js) and [step order](../src/game/simulation.js) in plain GDScript modules that run headlessly. Keep the current JSON field names, node and building IDs, array order and seconds. Use scalar floats for rule positions and timers. [Vector2](https://docs.godotengine.org/en/4.8/classes/class_vector2.html) normally reduces coordinate precision. Convert at the rendering boundary.

The [host](../src/main.js) samples movement, applies named commands once and accumulates up to 0.1 seconds per frame multiplied by speed. Consume `1.0 / 30.0` seconds per step. Keep 1× and 2× independent of music and menu time. Scouting allows movement while daylight and hunger stay frozen.

Run zero steps behind any panel, including placement. After each step check the outcome first, then auto-open a visitor only when waiting and unmet. Set `met` before opening so **Decide later** sticks. Stop remaining steps and clear accumulated time when a panel opens, even at 2×.

Match cooldowns → hero movement → workers → settlement clock → weather → travelers → combat → outcome. Preserve floating-point accumulation. On both reference survival runs the first dawn occurs on tick **3,751**. Hard-coding 3,750 ticks per day changes the run.

Keep [map generation](../src/art/terrain/map.js) and run randomness separate. Advance each stream with `(state * 1664525 + 1013904223) & 0xffffffff`, then divide by `4294967296.0`. Preserve draw order. Generate 80 × 60 tiles, 24 pixels apart, starting at (12, 12). Use `floori(dx * slope + 0.5)` for resource patches to match JavaScript rounding at negative halves.

Port [movement](../src/game/movement.js) directly. Check bounds before [array access](https://docs.godotengine.org/en/4.8/classes/class_array.html), since index −1 selects the last element. Preserve X-then-Y sliding, clear-path checks, left/right/up/down breadth-first routing and last-wins ties for nearest targets. Break equal placement distances by original search order. Keep [colony](../src/game/colony.js) validation before payment and [combat](../src/game/combat.js) decisions outside the scene tree.

### Controls and screens

Map [named actions](../src/input.js) once. The [controller](../src/ui/controller.js) owns panel, tab, index, cursor, speed and active input device. [Menus](../src/ui/menus.js) supply ordered rows with label, detail, cost, issue and action. One route handles focus and confirmation to prevent double activation. Keep blocked choices readable and focusable. Show seven rows at a time in scrolling lists.

Keep the 0.22 radial dead zone, 0.70 response range, digital precedence, 0.48 menu threshold and 350/125 ms repeat. Preserve pad Back to dodge in play, Escape to pause, Shift to dodge, X to reroll on selection and shoulder tabs. Match [all bindings](../README.md#controls), hover, click and right-click. Clicking ground in placement moves the cursor only. Keep the hearth interaction's hero offset (−18, +16) and dash reset.

Pause and save on focus loss or active controller disconnect. Clear held input and require explicit resume. Keep safe defaults for replacement, failed saves and **Leave in peace** at the altar. Preserve ABXY and shape prompts, volume, guidance, flashes and full screen. Keep hunger and raid warnings visible with guidance off. Replace browser-specific help and errors with desktop wording.

### Saves

Keep [v1 run and settings](../src/storage.js) in separate [`user://` files](https://docs.godotengine.org/en/4.8/tutorials/io/data_paths.html) under a stable application name. Write a temporary file, validate it and replace the previous save only on success. Use [full-precision JSON](https://docs.godotengine.org/en/4.8/classes/class_json.html). Restore integer IDs and indices, preserve fractional food, jobs, paths, cargo, RNG, waves and weather. Clear transient sounds and effects. Rebind the hearth to the fire in the buildings array.

Save on start, every six real seconds during play, pause, outcome and exit. Resume at 1×. A win continues in endless play. A loss closes the journey. Test unavailable storage, corrupt data, old weather fields and interrupted writes. On a failed exit save, default to Resume with explicit discard available.

**Browser transfer.** The web build currently saves to local storage and has no export button. Prove v1 compatibility with disposable fixtures in stage 1. In stage 3 the lead adds a browser export option and native JSON importer. C provides replacement confirmation. Validate the run and settings before import and preserve the original browser data. Test from the original profile and address.

### Presentation and sound

Stage `title.png`, `heroes.png` (Warden left, Ember right), both fonts and [workshop](../artist.html) exports inside `godot/art/`. After installed overrides load, use **Save sheet** once for Actors and once for Terrain. Keep the [sprite](sprites.md) grid at 512 × 1944 with 64 × 72 cells and pivot (32, 54). Keep [terrain objects](terrain.md) at 512 × 320 with 64 × 80 cells and pivot (32, 70). Import losslessly without trimming. Match [frame timing](../src/art/sprites.js), mirrored cargo, hit flashes and building levels.

Display a fixed 640 × 360 [SubViewport](https://docs.godotengine.org/en/4.8/classes/class_subviewport.html) with nearest filtering behind a 1280 × 720 interface. Use [canvas_items scaling with kept aspect](https://docs.godotengine.org/en/4.8/tutorials/rendering/multiple_resolutions.html). Share the [rounded camera origin](../src/art/world.js) across world, HUD and pointer placement. Interface coordinates equal `(world − origin) × 2`. Reject clicks in the letterbox bars.

Generate [ground](../src/art/terrain/ground.js) once per map with seed XOR 4171. Animate visible details separately. Draw shadows, placement range, stable foot-Y sorted objects, night lighting, weather, vignette, combat effects, bars, placement ghost and HUD in order. Preserve fading obstacles, the six-second weather blend and optional lightning. Keep cosmetic randomness separate from gameplay.

Use the [original score and effects](audio.md) to render seamless title, day and night loops offline, retaining all four passes. Export the 20 named cues and separate ambience. Preserve bar-boundary resume, cooldowns, weather fades, hearth proximity, quiet menus with audible feedback and persistent mute. Listen for loop seams, clipped reverb and bursts after resume.

## Acceptance checks

Run `npm test` and `npm run playtest` using the [playtesting setup](playtesting.md). Keep browser captures in `output/` and native captures in `output/godot-captures/`. Use isolated test saves. The browser harness replaces browser APIs and cannot drive Godot.

**Rules baseline.** The following values were measured in Node at `9692f48`. Count calls to `step` from the first settled tick, including mining. These are direct rule tests with no UI pauses.

| Scenario | Expected result |
|---|---|
| Warden 42, fire at (972, 732), immediately assign the nearest relic, zero movement | 768 water tiles, 1,227 nodes, relic `n2433`. RNG 378494188 after tick 1. Save at pickup on tick 155 with zero relic stock. Reload and deliver once on tick 275. Rain begins on tick 900. |
| [Colony](../tests/colony.test.js) and [terrain](../tests/terrain.test.js) | Seed 100001, fire (108, 60), suggested site (180, 252). Seed 100000 keeps the empty relic site reserved in transit. Check carrier death and rejected costs. Verify connected land and accessible resources across seeds 0–49. |
| [Survival](../tests/survival.test.js), Warden 42 | Day 4 victory at tick 11,253. Hearth 330 HP, 36 kills, zero losses. Wood/stone/food/relic 1/6/82/0. RNG 1886291818. |
| Same route, Ember 2026 | Same victory tick, health, kills and losses. Stock 7/6/56/0. RNG 4050016763. |

Record each JavaScript tick's ordered commands and movement before stepping, then save expected state at pickup, delivery, weather changes, raids and dawns. Replay the fixed inputs in Godot so the survival script cannot hide drift by reacting differently. Compare discrete fields exactly. Start with an absolute tolerance of `0.000001` for positions and timers. On mismatch, replay the failing interval tick by tick. Report the seed, first differing tick, command, RNG and field values.

**Native journey.** Give the rendered test runner a fixed seed and manual frame clock. Replay [the browser route](../tools/smoke.js) through [input events](https://docs.godotengine.org/en/4.8/classes/class_input.html) and invoke the same disconnect handler as the device callback. Assert named destinations because adding Quit changes menu wraparound. On `471064`, select Shapes and Ember. At pause expect fire, farm, tower, two jobs, tech `[0]` and an active power cooldown. Verify disconnect, Continue, prompts, welcome, rain, fifth settler, archer, rally, 2×, visitor refusal and first dawn. In stage 3 include the guide, snow, Sun Forge, victory, day four and return to title.

**Failure paths.** Port the [controller and save tests](../tests/controller.test.js). Check that five real seconds in pause or placement at 2× leave elapsed time, stock and RNG unchanged. Defer a visitor, reload and reopen through Work. Test full beds, empty stock, insufficient workers, both research branches, altar refusal, a single sacrifice, each loss condition, same-valley retry and return to title.

**Visual and hardware checks.** Compare title, scouting, placement, research, rain, night, snow and outcome at matching game states. Inspect flash-off storms, long labels, camera edges and pointer alignment at 720p, 1080p and a letterboxed size. Test cold load and frame times during a busy 2× raid. Record physical controller, disconnect, TV readability and listening results separately from scripted evidence.

## Export and release

Run these [Godot CLI](https://docs.godotengine.org/en/4.8/tutorials/editor/command_line_tutorial.html) checks from the repository root with the pinned editor on PATH and matching templates installed. Both test scripts extend `SceneTree` and exit nonzero on failure. In [CI](../.github/workflows/test.yml), use separate PowerShell steps alongside the browser checks so a failed test stops the export.

```powershell
godot --headless --path godot --import
godot --headless --path godot --script res://tests/run.gd
New-Item -ItemType Directory -Force -Path output/godot
godot --headless --path godot --export-release "Windows Desktop" ../output/godot/Ash-and-Altar.exe
```

On a machine with a display, run `godot --path godot --script res://tests/journey.gd` for rendered comparisons. Commit source assets, [import settings](https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/import_process.html), [UID files](https://godotengine.org/article/uid-changes-coming-to-godot-4-4/) and the export preset. Ignore `godot/.godot/`, credentials and `output/`. [Exclude tests and fixtures](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_projects.html) from the export. Ship the whole export directory with the matching PCK if separate, both font notices and [Godot and dependency licenses](https://docs.godotengine.org/en/4.8/about/complying_with_licenses.html) beside the executable.

**Steam.** Launch the export outside the checkout. Verify a clean install, controller-only launch and quit, then update over a saved journey. Reconcile [art sources](art-sources.md) and the [content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) with the shipped build. Configure [SteamPipe](https://partner.steamgames.com/doc/sdk/uploading) and repeat on a private Steam build before review. Keep the last working package for rollback.

**Consoles.** Before scheduling each target, verify platform approval, matching engine support and hardware access. The [Godot Foundation](https://godotengine.org/article/godot-foundation-receives-donation-of-console-porting-technology-from-w4-games/) targets 2027 for its rollout, with Nintendo arrangements still pending as of December 2026. [W4 Games](https://www.w4games.com/consoles) offers earlier access through professional services. Isolate user selection, saves, suspend and resume, controller changes and platform services in `platform/`. Budget device profiling and certification separately for each console. A Windows pass establishes only the desktop baseline.
