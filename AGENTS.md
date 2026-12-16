# Ash & Altar

Keep this a small, single-plane, controller-first colony defense game. The playable target is a 16:9 TV at couch distance. Preserve a clear route from the title through settlement, three nights, victory or defeat, and back. Keep keyboard and gamepad actions equivalent.

Start with the user's requested outcome. Inspect the relevant files and current diff, then make the smallest coherent change. Preserve unrelated edits. Different contributors can work on simulation, presentation and assets independently. Agree on shared state fields and assign a single editor to shared files before parallel changes.

## Where to work

Paths are relative to [the Godot project](godot/project.godot).

| Change | Entry point |
|---|---|
| Hero, building, troop and economy values | `sim/data.gd` |
| State, IDs, random stream and notifications | `sim/state.gd`, `sim/data.gd` |
| Fixed-step clock, events, arrivals and win/loss rules | `app/clock.gd`, `sim/rules.gd` |
| Building, jobs, training, hauling, research and sacrifice | `sim/colony.gd` |
| Combat, powers, movement and routing | `sim/combat.gd`, `sim/movement.gd` |
| Procedural world, Rain Bell and Mason's Cart | `sim/map.gd`, `sim/bell.gd`, `sim/cart.gd` |
| Input, screen transitions and menu choices | `project.godot`, `input/controls.gd`, `ui/controller.gd`, `ui/menus.gd` |
| Panels, HUD, title and drawing helpers | `ui/` |
| World layers, lighting, actors and landscapes | `world/`, `art/` |
| Music and feedback | `audio/sound.gd`, `audio/tracks/` |
| Scene, frame loop, desktop services and saves | `main.tscn`, `app/main.gd`, `platform/` |

## Contracts

Use typed GDScript. Keep gameplay independent of the scene tree, render rate, fonts and sound. Advance it through `Rules.step` at 30 Hz. Use the seeded random stream for decisions. Timers use seconds. Positions use world pixels, positive right and down. Tile centers start at (12, 12) with 24-pixel spacing. The world viewport is 640 × 360. The interface is 1280 × 720.

Reserve only the ground tiles a building's base needs. Match the placement preview to that footprint. Roofs and raised decks can overlap the scenery behind them.

Keep run state JSON-serializable. Save jobs as ids. On load the hearth must reference the actual building. If changing persisted fields, account for existing saves and add a round-trip test. Validate commands before charging resources. A job delivers stock only at the hearth. The altar defaults to leaving.

Route new controls through named actions and keep the field guide and prompts current. Preserve pause on focus loss and disconnect. Check long labels, full beds, empty stock and insufficient workers. Keep player choices visible without a pointer. No world simulation should run behind a menu.

Use [sprite](docs/sprites.md) and [terrain](docs/terrain.md) sheets for artist changes. Preserve grid, pivot and row order. Keep source assets, import settings and UID files under version control. Record third-party sources and licenses in [art sources](docs/art-sources.md), including the optional game design and 2D skills under `.agents/skills/`.

## Verification

If you have to run the game to test something, do it minimised if at all possible to minimise getting in the way of using the computer for other purposes.

Follow the [Godot setup and test commands](docs/godot.md). Run the nearest relevant suite first, then `res://tests/run.gd` for shared rules. Use `res://tests/journey.gd` for the full loop and `res://tests/ui/pointer.gd` for mouse input. After input or presentation changes, inspect the relevant [playtest captures](docs/playtesting.md) in ignored `output/godot-captures/`.

Report what changed, how to reproduce it and which checks passed. Distinguish scripted gamepad input from a physical controller and TV test. Leave generated test output and dependencies untracked.
