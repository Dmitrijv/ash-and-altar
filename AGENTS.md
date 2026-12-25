# Ash & Altar

Keep this a small, single-plane, controller-first colony defense game. The playable target is a 16:9 TV at couch distance. Preserve a clear route from the title through settlement, 15 nights, victory or defeat, and back. Keep keyboard and gamepad actions equivalent.

Inspect the relevant code and current diff. Make the smallest coherent change that meets the request. Preserve unrelated edits. Before parallel work, agree on state fields and assign one editor per shared file.

A direct `c&p` request authorizes committing the requested work and pushing it to `main` at `https://github.com/Dmitrijv/ash-and-altar`. Keep Auto-review enabled. Verify the `origin` push URL and outgoing commits before a normal fast-forward push, then verify the remote commit. This excludes unrelated commits, force pushes and ref deletions.

Prefer self-explanatory code. Only comment non-obvious intent, constraints, trade-offs or behavior that a future agent might reasonably mistake for a bug. Never restate what the code does. Remove redundant or stale comments when touching relevant code.

## Where to work

The [main roadmap](docs/roadmap.md) sets development priorities. Its [world benchmarks](docs/world-benchmarks.md) distinguish measured limits from proposed changes.

From the repo root, `rg -n -t gdscript '\bplant\(' godot` finds definitions and calls without printing single-line JSON fixtures. For broad searches, start with `-l`. Inspect individual fixture fields with `ConvertFrom-Json`.

| Area | Entry points under [godot/](godot/project.godot) |
|---|---|
| Scene, clock, saves | `main.tscn`, `app/main.gd`, `app/clock.gd`, `platform/saves.gd` |
| `Rules` inheritance in `sim/` | `rules.gd` → `crossing.gd` → `combat.gd` → `abilities.gd` → `colony.gd` → `state.gd` → `movement.gd` → `data.gd` |
| Balance, RNG, jobs, building | `sim/data.gd`, `sim/colony.gd`, [research catalog and layout](docs/godot.md#research) |
| Valley generation | `sim/state.gd` calls `sim/valley.gd` with `sim/map.gd` as the fallback |
| Landmarks and fishing | `sim/map.gd`, `sim/cart.gd`, `sim/fishing.gd` |
| Input and menus | `project.godot`, `input/controls.gd`, `ui/controller.gd`, `ui/menus.gd` |
| Presentation | `ui/`, `world/`, `art/`, `audio/sound.gd` |

## Contracts

Use typed GDScript. Keep gameplay independent of the scene tree, render rate, fonts and sound. Advance it through `Rules.step` at 30 Hz. Use the seeded random stream for decisions. Timers use seconds. Positions use world pixels, positive right and down. Tile centers start at (12, 12) with 24-pixel spacing. The world viewport is 640 × 360. The interface is 1280 × 720.

Reserve only the ground tiles a building's base needs. Match the placement preview to that footprint. Roofs and raised decks can overlap the scenery behind them.

Keep run state JSON-serializable. Save jobs as ids. On load the hearth must reference the actual building. Test round trips for the current format when changing persisted fields.

Prefer simple code over backward save compatibility. If an update breaks old saves, say so explicitly in the handoff and release notes. State which journeys are affected, whether players must start over and whether settings survive.

Validate commands before charging resources. A job delivers stock only at the hearth. The altar defaults to leaving.

Route new controls through named actions and keep the field guide and prompts current. Preserve pause on focus loss and disconnect. Check long labels, full beds, empty stock and insufficient workers. Keep player choices visible without a pointer. No world simulation should run behind a menu.

Keep all HUD, menu and world labels sharp. Draw text at its final size on whole pixels and avoid fractional scaling of glyphs. For small pixel labels, use `c.pixel_font` for both measurement and drawing as in the [event feed](godot/ui/feed.gd). Inspect changed labels at 100% in 1280 × 720 and 1920 × 1080 captures. Check for blur and merged strokes, especially when long text shrinks to fit.

Keep the Research tree free of background grid lines. Group related upgrades closely and preserve the [spacing between branches](docs/godot.md#research) as the tree grows.

Use [sprite](docs/sprites.md) and [terrain](docs/terrain.md) sheets for artist changes. Preserve grid, pivot and row order. Keep source assets, import settings and UID files under version control. Record third-party sources and licenses in [art sources](docs/art-sources.md), including the optional game design and 2D skills under `.agents/skills/`.

## Verification

If you have to run the game to test something, do it minimised if at all possible to minimise getting in the way of using the computer for other purposes.

Follow the [Godot commands](docs/godot.md#verification-and-release). Run the nearest suite first. Only `SceneTree` suites run directly with `--script`. Use `res://tests/sim/replay.gd` for colony checks and `res://tests/run.gd` for other `RefCounted` suites and shared rules.

Use `res://tests/journey.gd` for the full loop and `res://tests/ui/pointer.gd` for mouse input. After input or presentation changes, inspect the relevant [playtest captures](docs/playtesting.md) in `output/godot-captures/`.

For performance work, follow the [profiling notes](docs/godot.md#performance-checks). Compare the same seeded workload before and after a change.

Report what changed, how to reproduce it and which checks passed. Distinguish scripted gamepad input from a physical controller and TV test. Leave generated test output and dependencies untracked.
