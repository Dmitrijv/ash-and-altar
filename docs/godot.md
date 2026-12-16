# Native Windows build

The native game uses [Godot 4.8 Standard](https://godotengine.org/download/archive/4.8-stable/), typed GDScript and the Compatibility renderer. Open [project.godot](../godot/project.godot) in the editor or use PowerShell from the repository root. The [setup script](../tools/godot-setup.ps1) downloads and checks the official Windows editor and template archives. It keeps the editor and x86-64 release template under ignored `output/godot-tools/`. With a matching installation already available, set `$godot` to that editor instead.

```powershell
./tools/godot-setup.ps1
$godot = './output/godot-tools/Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path godot --import
& $godot --path godot
```

To play the reference route, run `./output/godot/Ash-and-Altar.exe -- --seed=471064`, choose **New Journey** and select **The Ember**. Continue always uses the saved valley.

## Verification and release

Run each check separately and stop on failure. The suite compares commands, movement, sound cues and state checkpoints with [recorded fixtures](../godot/tests/sim/fixtures) from `9692f48`, accounting for the Rain Bell and the Day 2 cart notice. Replays check the new weather and traveler intervals, then use the recorded weather times and defer additional travelers to preserve the order of random draws. The scripted journey plays with the current forecast and arrivals throughout. From the first scout onward, the replays check noncombat cues and the economy through victory. Separate raid tests cover warnings, formations and the march to the hearth.

The [scripted journey](playtesting.md) also tests save import. Add `--headless` to run it without captures. The pointer and profiling scripts require a display.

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

The install test copies this package to a new temporary directory. An external driver and an override in that copy allow the unmodified executable to run the journey in two processes with an isolated save. It exits after disconnect, reinstalls the package and continues through day four. Pass `-PreviousBuild <directory>` to start with an earlier native package or `-Headless` on CI. Tests and fixtures stay out of the release PCK.

## Saves

The game keeps one journey and its settings in `%APPDATA%\Godot\app_userdata\Ash and Altar\` as `ash-altar.run.v1.json` and `ash-altar.settings.v1.json`. It saves during play every six seconds, on pause and on exit.

For an older browser save, open the [archived demo](https://github.com/Dmitrijv/ash-and-altar/blob/3baab007d5a4d07c23ecc3a73933dda8e32b32ea/README.md#play-in-a-browser) in the original browser profile at its original address. Choose **Settings → Export journey**. On the Windows title screen select **Import journey**, choose the JSON file and check the hero and valley. Cancel is selected first. Import replaces both local files and leaves browser storage untouched.

New 120 × 80 valleys store the generator version, landscape, two clearings and Old Altar position. Continue and import retain the saved map and any announced raid positions. Retry reproduces the same valley, including older unversioned 120 × 80 and 80 × 60 layouts.

An existing Muster Hall becomes a one-tile Bell Altar in the same spot. It keeps the saved `hall` kind, the Cantor's research and any active Toll.

Older journeys keep the role of a traveler already approaching or waiting at the hearth, including the former second-traveler veteran offer. New arrivals reserve their IDs and trades on the way in. Their roles and places by the fire survive reloads.

Journeys past the first rain reveal their Rain Bell on the next simulation step. Its location and remaining charge survive reloads and endless play.

Trades follow settler IDs, including in browser imports. A missing Mason's Cart appears on the next step from Day 2 onward. The cart holds one load. While a worker carries it, the plans remain unavailable. After delivery, one level 2 Watchtower records that the plans were used. One guard and one archer or priest can share a Watchtower. Each keeps its tower ID in `post` through reloads, even on the way there. Boosted confidence depends on their current positions.

## Maintaining the native game

The scene host in `godot/app/` steps `sim/` at 30 Hz and shares one run with `world/`, `ui/` and `audio/`. Screen choices and bindings live in `ui/`, `input/` and `project.godot`. Keep desktop services and JSON handling in `platform/`. Preserve existing save field names and use scalar floats for simulation coordinates. The renderer and pointer share the same rounded camera. Keep source assets, import settings and UID files under version control.

Edit [sprites](sprites.md), [terrain](terrain.md) and [audio](audio.md) in place, then rerun the import and test suite. Keep the recorded fixtures as an independent baseline. The original asset and fixture generators and [their instructions](https://github.com/Dmitrijv/ash-and-altar/blob/3baab007d5a4d07c23ecc3a73933dda8e32b32ea/docs/godot.md#maintaining-the-native-game) remain in Git at `3baab00`.

### Research

Give each new node a permanent integer ID in [sim/research.gd](../godot/sim/research.gd). List its parents in `needs` and place it after them in the catalog. IDs 0–3 use the current hero's entries in [data.gd](../godot/sim/data.gd). The hearth stores only the active ID and seconds remaining. Older saves without a project start idle.

For a shared upgrade, put the cost, duration, effect value and description together. Use `{bonus}` in the description and read it with `bonus(s, id)` for a flat increase or `multiplier(s, id)` for a percentage in the affected rule.

Set the column, center y, branch and icon in [ui/research_map.gd](../godot/ui/research_map.gd). Place every parent to the left of its children. For links that skip a column, use `via_y` to route through a gap. Up and down stay in the column. Left and right favor connected nodes. Check `res://tests/sim/research.gd`, then the full suite and the pointer captures.
