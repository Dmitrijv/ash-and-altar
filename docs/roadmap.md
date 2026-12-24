# Ash & Altar roadmap

**Build a larger, living world on one continuous map. Prototype 240 × 160 tiles first. Aim for 360 × 240 if it plays well on foot and holds 60 FPS on Steam Deck and the target consoles.** Keep the controller-first, 15-night defense campaign and its endless continuation. The Valley and Ashlands should both support the larger world.

The [world benchmarks](world-benchmarks.md) record the evidence and its limits. Regular Windows journeys still use 120 × 80 tiles. The [240 × 160 prototype](godot.md#performance-checks) has its own profile. Both builds use the new autosave path and can load the Windows C++ extension.

## What should feel different

**More room to settle.** A larger wilderness leaves the same cramped town if the useful building area stays fixed. The hearth reaches 226 pixels, about 9.4 tiles. A [Forward Campfire](godot.md#forward-campfire) adds a six-tile building radius, can chain up to eleven tiles to the next fire, accepts deliveries and can post a guard and an archer. Carts still return to the hearth. Start with generous clearings and room for connected farming, housing and defense districts. Playtest how often terrain, build reach and hauling distance limit expansion.

**A town whose work you can follow.** Show people using paths, bringing supplies to local drop-offs and gathering after work. Follow a rye harvest to a Tavern keg, then watch a bard arrive. Build on the [settlement plan](settlement-plan.md). A distant district should keep producing, taking deliveries and defending itself while the hero explores.

**A reason to leave and come back.** Space out landmarks, roaming herds, NPC outposts and seeded encounters. Give outposts their own activity. For example, a settlement could dispatch a trader, spend supplies and later need help. Let the player see what changed on returning. Preserve quiet stretches between events, clear raid warnings and time to act. Measure time between meaningful discoveries alongside travel time.

## How far to stretch

| Map in tiles | Area today = 1× | Wide views across | Walk across | Side to center |
|---|---:|---:|---:|---:|
| 120 × 80 · current | 1× | 2.25 | 33 s | 16 s |
| 240 × 160 · prototype | 4× | 4.50 | 65 s | 33 s |
| 360 × 240 · target | 9× | 6.75 | 98 s | 49 s |
| 480 × 320 · stretch | 16× | 9.00 | 131 s | 65 s |

These are straight horizontal distances at 1×, with 24 pixels per tile, 88 pixels per second and no upgrades, dashes or detours. Wide shows 1280 × 720 world pixels and Close shows 640 × 360.

**Even the prototype can put home beyond the 30-second dusk warning.** Other raid warnings give ten seconds. Test a late return from both banks, a blocked crossing and a raid defended by posted troops while the hero stays away. Tune warning time, routes or local defenses if exploration becomes a trap. Later, allow teleportation between player-built forward outposts. Leave eligible buildings, costs and restrictions open. Preload the destination before moving the hero. The first playtest must work on foot.

## Order of work

### 1. Establish the baseline and remove save stalls

The [arrival measurement](world-benchmarks.md#test-setup) now checks the warning and spawn. Keep comparing the same seeds, driver and hardware at each size.

The single writer now receives an isolated snapshot and reuses unchanged resource records. Comparing all records still costs time on large maps. The earlier [1.16 ms prototype](world-benchmarks.md#autosaves) already knew which records had changed. Measure the cost of tracking changes before introducing that complexity.

### 2. Make expansion responsive

Work now resolves job reservations together, uses the resource index and searches globally when needed. Placement reuses occupied tiles and checks visible candidates as the camera moves. Retest the [100-building case](world-benchmarks.md#work-and-placement) when footprints or placement rules change.

Profile dense fights separately. With 100 colonists, 100 buildings and 100 attackers, median frames took about 20 ms at both 240 × 160 and 360 × 240. Measure simulation, drawing and overlapping effects separately before choosing the next optimization.

### 3. Draw nearby terrain and speed up raid planning

Keep the full logical grid. [Paint, upload and retain nearby terrain](world-benchmarks.md#terrain-and-camera) within a fixed memory budget. At 360 × 240, generating the Valley took 0.34 seconds and the first draw took 22.76 seconds. Give terrain and markers a shared map projection.

Keep rules, saves and UI in typed GDScript. The [C++ extension](godot.md#c-acceleration) now paints the terrain base and speeds up the hearth field and nearest-target searches. Preserve parity tests and verify linking, memory and timing on each target before depending on it.

### 4. Prove the living world at 240 × 160

Keep workers, deliveries, hunts, combat and defenses running offscreen through `Rules.step` at 30 Hz. For distant ambient herds and NPC outposts, save stable IDs, seeded decisions, locations, cargo and next deadlines. Advance them in coarser steps on the simulation clock. Switch to individual movement near interaction, including near remote workers. Resolve each trip, cost and reward once. Moving the camera or reloading must never reroll an encounter. Menus stop the world.

Repeat the [opening survey](valley-plan.md#checks-and-playtesting) for both starting sites. Check first deliveries, crossings, the Old Altar, carts and all 15 nights. Exercise region-specific resources and hazards in the [Ashlands](playtesting.md#ashlands). Test a working district beyond the camera and revisit an outpost before and after a save. Decide [journey compatibility](world-benchmarks.md#save-capacity) before changing any shipping dimensions.

### 5. Decide the shipping size on hardware

Compare 240 × 160 and 360 × 240 on the same seeds and routes. Target **60 FPS, 16.67 ms per frame** at 1× and 2×. Keep the existing 65-colonist, 100-attacker target. Add the [100-person town](world-benchmarks.md#sprawling-settlement) with ten attackers and repeat with 100 as a stress test. Check cold start, scrolling, warnings, combat, menus, autosaves and travel. Record slow frames and memory alongside averages.

Run the [device checks](release.md#steam-deck) with a physical controller on handheld and TV. Keep the smaller size if the larger world adds empty travel, undermines defense or misses the performance target. Revisit 480 × 320 only after 360 × 240 passes. The two larger headless tests only measured technical limits.
