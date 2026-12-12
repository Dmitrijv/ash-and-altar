# Ash & Altar

Keep this a small, single-plane, controller-first colony defense game. The playable target is a 16:9 TV at couch distance. Preserve a clear route from the title through settlement, three nights, victory or defeat, and back. Keep keyboard and gamepad actions equivalent.

Start with the user's requested outcome. Inspect the relevant files and current diff, then make the smallest coherent change. Preserve unrelated edits. Different contributors can work on simulation, presentation and assets independently. Agree on shared state fields and assign a single editor to shared files before parallel changes.

## Where to work

| Change | Entry point |
|---|---|
| Hero, building, troop and economy values | `src/game/data.js` |
| Serializable state, ids, random stream and notifications | `src/game/state.js` |
| Fixed-step clock, events, arrival and win/loss rules | `src/game/simulation.js` |
| Building, jobs, training, hauling, research and sacrifice | `src/game/colony.js` |
| Combat, powers, movement and routing | `src/game/combat.js`, `src/game/movement.js` |
| Procedural world | `src/art/terrain/map.js` (pure module) |
| Input, screen transitions and menu choices | `src/input.js`, `src/ui/controller.js`, `src/ui/menus.js` |
| Panels, HUD, title and drawing helpers | `src/ui/` |
| World layers, lighting, actors and landscapes | `src/art/world.js`, `src/art/sprites.js`, `src/art/terrain.js` |
| Music and feedback | `src/audio.js`, `src/audio/` |
| Frame loop, assets and saves | `src/main.js`, `src/storage.js` |

## Contracts

Use plain JavaScript modules. Keep gameplay independent of the DOM, render rate, fonts and sound. Advance it through `step` at 30 Hz. Use the seeded random stream for decisions. Timers use seconds. Positions use world pixels, positive right and down. Tile centers start at (12, 12) with 24-pixel spacing. The world canvas is 640 × 360. The interface is 1280 × 720.

Keep run state JSON-serializable. Save jobs as ids. On load the hearth must reference the actual building. If changing persisted fields, account for existing saves and add a round-trip test. Validate commands before charging resources. A job delivers stock only at the hearth. The altar defaults to leaving.

Route new controls through named actions and keep the field guide and prompts current. Preserve pause on focus loss and disconnect. Check long labels, full beds, empty stock and insufficient workers. Keep player choices visible without a pointer. No world simulation should run behind a menu.

Use [sprite](docs/sprites.md) and [terrain](docs/terrain.md) sheets for artist changes. Preserve grid, pivot and row order. Keep source and license information for third-party material in [art sources](docs/art-sources.md). The optional GitHub skills under `.agents/skills/` cover general game design, 2D and web game development. Their upstream revision and license are recorded there and in the art sources.

## Verification

Run the nearest relevant Node test first, then `npm test` for changes to shared rules. Use `npm run smoke` after input or presentation changes and inspect the relevant captures in ignored `output/`. Use `npm run playtest` for the full loop. [Playtesting](docs/playtesting.md) explains setup and seed selection.

Report what changed, how to reproduce it and which checks passed. Distinguish scripted gamepad input from a physical controller and TV test. Leave generated test output and dependencies untracked.
