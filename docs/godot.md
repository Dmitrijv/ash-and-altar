# Native Windows build

The native game uses [Godot 4.8 Standard](https://godotengine.org/download/archive/4.8-stable/), typed GDScript and the Compatibility renderer. Open [project.godot](../godot/project.godot) in the editor or use PowerShell from the repository root. The [setup script](../tools/godot-setup.ps1) downloads and checks the official Windows editor and template archives. It keeps the editor and x86-64 release template under ignored `output/godot-tools/`. With a matching installation already available, set `$godot` to that editor instead.

```powershell
./tools/godot-setup.ps1
$godot = './output/godot-tools/Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path godot --import
& $godot --path godot
```

To play the reference route, run `./output/godot/Ash-and-Altar.exe -- --seed=471064`, choose **New Journey** and select **The Ember**. Continue always uses the saved valley.

## Developer console

During play, press **F1**, type `raid` and press **Enter**. On a controller, click the right stick (**R3**) and confirm the prefilled command with **A / Cross**. The console pauses play. **Esc** or **B / Circle** cancels.

Light the hearth first. The command resumes play and adds three attackers after 10 game seconds. A staffed Watchtower can spot them during that time. The regular waves stay scheduled. The extra raid affects the current journey and saves normally. If a raid is already approaching or fewer than 10 seconds remain before dawn, try again afterward.

The console is available in the editor and debug builds. To enable it in a release build, run `./output/godot/Ash-and-Altar.exe -- --dev-console`.

## Verification and release

Run each check separately and stop on failure. The suite compares commands, movement, sound cues and state checkpoints with [recorded fixtures](../godot/tests/sim/fixtures) from `9692f48`, accounting for the Rain Bell and the Day 2 cart notice. The three-night replays use the recorded weather times and defer extra travelers to preserve the order of random draws. The scripted journey uses the current 15-night campaign throughout. From the first scout onward, the replays check noncombat cues and the economy through victory. Separate raid tests cover warnings, formations and the march to the hearth.

The [scripted journey](playtesting.md) also tests selecting and deleting saves. Add `--headless` to run it without captures. The pointer and profiling scripts require a display.

The suite checks both clearings on 16 seeds. For the [full valley survey](valley-plan.md#checks-and-playtesting), run `& $godot --headless --path godot --script res://tests/sim/valleys.gd -- --survey`. It covers 1,256 seeds, times the first deliveries and checks night raid formations.

```powershell
& $godot --headless --path godot --script res://tests/run.gd
& $godot --path godot --script res://tests/journey.gd
& $godot --path godot --script res://tests/ui/pointer.gd
& $godot --path godot --disable-vsync --script res://tests/world/profile.gd
New-Item -ItemType Directory -Force -Path output/godot
& $godot --headless --path godot --export-release "Windows Desktop" ../output/godot/Ash-and-Altar.exe
& $godot --headless --path godot --script res://tests/licenses.gd
./tools/godot-install-test.ps1
```

Distribute the whole `output/godot/` folder. Keep the executable, matching PCK, `Godot.txt`, `cinzel.txt` and `jersey10.txt` together. The game runs offline without the editor.

The install test copies this package to a new temporary directory. An external driver and an override in that copy allow the unmodified executable to run the journey in two processes with an isolated save. It exits after disconnect, reinstalls the package and continues through victory and into endless play. Pass `-PreviousBuild <directory>` to start with an earlier native package or `-Headless` on CI. Tests and fixtures stay out of the release PCK.

## Saves

The game saves each journey separately in `%APPDATA%\Godot\app_userdata\Ash and Altar\`. The original `ash-altar.run.v1.json` stays in place as journey 1. Additional journeys use `ash-altar.run.<number>.v1.json`. All journeys share `ash-altar.settings.v1.json`. The game saves during play every six seconds, on pause and on exit.

**Continue** resumes the most recently saved playable journey. **Load Journey** lists saves newest first. Deletion defaults to Cancel. Defeat closes only the active journey. Browser JSON import has been removed. Previously imported journeys remain playable.

New 120 × 80 valleys store the generator version, landscape, two clearings and Old Altar position. Loading retains the saved map and any announced raid positions. Retry reproduces the same valley, including older unversioned 120 × 80 and 80 × 60 layouts.

An existing Muster Hall becomes a one-tile Bell Altar in the same spot. It keeps the saved `hall` kind, the Cantor's research and any active Toll.

New journeys save `campaign: true`. Journeys without that flag retain the original three-night schedule, gathering rates, research and victory on both resume and retry. The campaign saves its next arrival and weather deadlines, the optional `quietUntil` deadline after events or combat, and partial mill bonuses in `offcuts` (hundredths of a timber).

Older journeys keep the role of a traveler already approaching or waiting at the hearth, including the former second-traveler veteran offer. New arrivals reserve their IDs and trades on the way in. Their roles and places by the fire survive reloads.

In the campaign, a group waits one full day and night (eight minutes at 1×) from the first traveler's arrival at the hearth. The group shares one saved deadline, `visitorsLeaveAt`. Accepting or refusing one traveler leaves the other's deadline unchanged. Older campaign saves give waiting travelers a full day on first load. Three-night journeys keep unlimited waiting.

Journeys past the first rain reveal their Rain Bell on the next simulation step. Its location and remaining charge survive reloads and endless play.

In the campaign, `map.carts` gains the Provision Cart on Day 2, the Mason's Cart on Day 4 and the Relic Cart on Day 7. Earlier journeys reveal all three on Day 2. Two settlers share the cart's job ID. `cart.pusher` stores the rear settler's ID. Only the puller carries the load. Once both arrive, the wheels follow a short trail of footsteps. Losing either settler frees the survivor and leaves the cart where it stopped. Delivery releases both workers, pays for the cargo and frame once and keeps the spent entry.

Older journeys keep completed deliveries. A solo expedition stops on load and the settler becomes idle. Send a pair to the cart at its last position. No restart is required.

Trades follow settler IDs. Only delivery of the Mason's Cart unlocks a second perch. One level 2 Watchtower records that the plans were used. One guard and one archer or priest can share a Watchtower. Each keeps its tower ID in `post` through reloads, even on the way there. Boosted confidence depends on their current positions.

Campaign valleys start with up to 12 deer. Two look for open ground near the starting party and the others spread across the valley. They roam during scouting without advancing the colony clock. They favor open meadows and graze longer there. Dawn fills vacant spots outside the camera view. Each deer saves its own random stream, heading, destination and grazing timers. Older campaigns without deer get a herd on load. Three-night saves keep their existing food supply.

A downed deer stays in `deer` until delivery. An idle settler can take another order until pickup, when the deer ID becomes their job. If the carrier dies, another settler can collect the deer at the original site.

## Maintaining the native game

The scene host in `godot/app/` steps `sim/` at 30 Hz and shares one run with `world/`, `ui/` and `audio/`. Screen choices and bindings live in `ui/`, `input/` and `project.godot`. Keep desktop services and JSON handling in `platform/`. Use scalar floats for simulation coordinates. The renderer and pointer share the same rounded camera. Keep source assets, import settings and UID files under version control.

Save compatibility is optional when a migration would complicate the code. Test saving and resuming a new journey. If older journeys stop loading, tell players which saves are affected, whether they need to start over and whether their settings carry over.

Edit [sprites](sprites.md), [terrain](terrain.md) and [audio](audio.md) in place, then rerun the import and test suite. Keep the recorded fixtures as an independent baseline. The original asset and fixture generators and [their instructions](https://github.com/Dmitrijv/ash-and-altar/blob/3baab007d5a4d07c23ecc3a73933dda8e32b32ea/docs/godot.md#maintaining-the-native-game) remain in Git at `3baab00`.

### Performance checks

Reproduce the slow action before changing it. Keep the seed, hero, route, worker assignments, raid size and speed fixed. Time one change at a time. Compare median and p95 milliseconds across repeated runs and record which events coincide with the longest frames. Measure first use separately. Precomputing hearth paths, for example, moves work from the first raid warning to settlement.

For simulation costs, time `Rules.step` with `Time.get_ticks_usec()`. A useful first-day check runs the Ember on seeds 471064, 42 and 2048. Light the hearth at spawn, assign two woodcutters, a miner and a forager, build a tower at its suggested site and step 14,400 times without moving. Provide enough food for all eight meals to avoid ending the run early. Check the first raid warning and ticks when `map.schoolChange.at` matches `elapsed`. Time `Menus.nearby` and placement separately since they run outside the simulation.

For rendering, use the [world profile](../godot/tests/world/profile.gd). It covers a 1280 × 720 storm raid at 2× and omits the HUD, input and saves. Match the renderer, hardware, viewport, frame cap and VSync. For camera hitches, compare the same moving route and stationary views. Hide one drawing layer at a time while keeping simulation and camera behavior intact. Headless timings measure CPU work only.

For the large battle target, export a Windows release and run `./tools/godot-battle-test.ps1`. To compare a different build, pass `-Release` with its executable path. The [driver](../godot/tests/world/battle.gd) runs a hidden copy in `output/battle-profile/` with its own profile, the Wide view at 1280 × 720, VSync off and dummy audio. Save the log and captures before the next run.

The target is 60 FPS with 65 colonists and 100 attackers. By default the driver measures 480 uncapped intervals between draws per case with scripted 1/60 s steps. Check the warning, spawn and autosave frames against 16.67 ms as well as the median, p95, p99 and number of late frames. Repeat on the same machine.

Run `./tools/godot-battle-test.ps1 -Realtime` to check frame pacing at the 60 FPS cap with Godot's elapsed time and normal catch-up ticks. These intervals include the limiter's wait. Compare the average FPS and the slowest rolling 60 frames. Neither mode measures physical display timing.

Seed 471064 uses the Ember, a storm, eight buildings, 40 troops and 25 idle settlers. The arrival case follows the day 50 warning and march at 2×. The two sustained fights place all attackers in sight at 1× and 2×. A fourth case repeats the 2× fight with 21 buildings, enough beds and all 25 workers assigned. The driver adds colonists directly and raises health to keep the workload steady. Use it for performance comparisons only.

Check offscreen drawing and overlapping translucent effects even when draw calls are low. Keep repeated scenery in small regions the renderer can skip. Bake static layers once where blending permits and check edges while scrolling. Workers and raiders must keep moving outside the camera.

Keep derived indexes out of saves. [Resource queries](../godot/sim/state.gd) narrow the candidates by tile, then preserve map order and exact distance or footprint checks. Rebuild the resource index when adding, moving or reordering nodes. Changes to amounts alone need no rebuild. Reclassify fishing cells only when terrain changes. Verify equal-distance choices, seeded outcomes and save round trips before accepting a speedup.

### Research

Give each new node a permanent integer ID in [sim/research.gd](../godot/sim/research.gd). List its parents in `needs` and place it after them in the catalog. IDs 0–3 use the current hero's entries in [data.gd](../godot/sim/data.gd). The hearth stores only the active ID and seconds remaining. Older saves without a project start idle.

For a shared upgrade, put the cost, base duration, effect value and description together. Use `Rules.research_time(s, id)` for the duration in the current journey. Use `{bonus}` in the description and read it with `bonus(s, id)` for a flat increase or `multiplier(s, id)` for a percentage in the affected rule.

Set the column, center y, branch and icon in [ui/research_map.gd](../godot/ui/research_map.gd). Place every parent to the left of its children. For links that skip a column, use `via_y` to route through a gap. Up and down stay in the column. Left and right favor connected nodes. Check `res://tests/sim/research.gd`, then the full suite and the pointer captures.
