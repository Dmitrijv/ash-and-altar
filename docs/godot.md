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

Run each check separately and stop on failure. The first suite compares ordered commands, movement, sound cues and state checkpoints against the JavaScript reference at `9692f48`, accounting for the Rain Bell and the Day 2 cart notice. From the split wave on tick 6,692, the original inputs continue through victory with separate native encounter checks. The second drives the main scene with keyboard and gamepad events, a fixed seed and manual frames, saving captures in `output/godot-captures/`. Use `--headless` for the same journey without captures. The pointer route also sends Aster to mine, posts Finn, walks east to the cart and upgrades a Watchtower. [Playtesting](playtesting.md) covers the browser route and physical checks.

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

Distribute the whole `output/godot/` folder. Keep the executable, matching PCK, `Godot.txt`, `cinzel.txt` and `jersey10.txt` together. The game runs without the editor, Node or a network connection.

The install test copies this package to a new temporary directory. An external driver and an override in that copy allow the unmodified executable to run the journey in two processes with an isolated save. It exits after disconnect, reinstalls the package and continues through day four. Pass `-PreviousBuild <directory>` to start with an earlier native package or `-Headless` on CI. Tests and fixtures stay out of the release PCK.

## Saves

The game keeps one journey and its settings in `%APPDATA%\Godot\app_userdata\Ash and Altar\` as `ash-altar.run.v1.json` and `ash-altar.settings.v1.json`. To transfer from the browser, use **Settings → Export journey** on the original profile and address. Select **Import journey** on the Windows title screen, choose the JSON file and check the hero and valley. Cancel is selected first. Import replaces both local files and leaves browser storage untouched.

Older journeys keep a waiting traveler ordinary. Their first resolved visit counts toward the new veteran offer. Journeys past the first rain reveal their Rain Bell on the next simulation step. Its location and remaining charge survive reloads and endless play.

Trades follow settler IDs, including in browser imports. A missing Mason's Cart appears on the next step from Day 2 onward. The cart holds one load. While a worker carries it, the plans remain unavailable. After delivery, one level 2 Watchtower records that the plans were used. A posted guard keeps the tower ID through reloads.

## Maintaining the native game

The scene host in `godot/app/` steps `sim/` at 30 Hz and shares one run with `world/`, `ui/` and `audio/`. Screen choices and bindings live in `ui/`, `input/` and `project.godot`. Keep desktop services and JSON handling in `platform/`. Preserve JavaScript field names in saves and use scalar floats for simulation coordinates. The renderer and pointer share the same rounded camera. Keep source assets, import settings and UID files under version control.

The supplied assets and fixtures are ready to use. To refresh them, use Node 22 and `npm ci --ignore-scripts`. Run `node tools/godot-art.js` after changing the [workshop](sprites.md) art. Run `node tools/godot-audio.js` after changing the [score](audio.md), with FFmpeg including libvorbis on PATH or in `$env:FFMPEG`. Both tools use installed Chrome or `$env:BROWSER = 'msedge'`. Reimport after changes.

Regenerate reference fixtures with `node tools/godot-fixtures.js` only when intentionally changing the baseline. For a divergence, append the first and last tick of the interval to record every intermediate state. Regenerate without arguments after diagnosis. Running `npm run playtest` before the native journey also tests import of the actual downloaded file from the disposable browser profile.
