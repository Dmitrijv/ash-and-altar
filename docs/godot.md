# Native Windows build

The native game uses [Godot 4.8 Standard](https://godotengine.org/download/archive/4.8-stable/), typed GDScript and the Compatibility renderer. For a source checkout, install Visual Studio with Desktop development with C++, the Windows SDK, CMake 3.25 or newer and Python 3 on PATH. The launcher can find the CMake bundled with Visual Studio. Run setup before opening [project.godot](../godot/project.godot). The [setup script](../tools/godot-setup.ps1) downloads and checks the official Windows editor and template archives. It keeps the editor and x86-64 release template under ignored `output/godot-tools/`. With a matching installation already available, set `$godot` to that editor instead.

```powershell
./tools/godot-setup.ps1
$godot = './output/godot-tools/Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path godot --import
& $godot --path godot
```

To play the reference route, run `./output/godot/Ash-and-Altar.exe -- --seed=471064`, choose **New Journey** and select **The Ember**. Continue always uses the saved map.

On the hero screen, press **C / LB / L1** or click **Change size** to switch between **Large** (240 × 160 tiles) and **Small** (120 × 80). Press **M / RB / R1** to cycle through the Valley, Ashlands, Salt Coast, Frostmere and Riverlands. Changing either keeps the seed. Each new journey defaults to a Large Valley. Retries and altar crossings keep the selected size.

## C++ acceleration

Every build uses [ash_kernels](../native/CMakeLists.txt) for ground painting, hearth routes, targeting, sight and depth sorting. The simulation owns damage, target eligibility, route invalidation and seeded decisions. Both sizes use the same code and profile.

`Play.cmd`, `Install.cmd` and export setup build and install the release DLL, extension descriptor, UID and binding license before Godot imports the project. The first configure downloads the pinned, hash-checked godot-cpp 10.0.1 archive. Dependencies and binaries stay untracked. After changing C++, close the game and editor and rerun `./tools/godot-setup.ps1 -Mode Install` before using the editor.

## World map and the Old Altar

Open the local map with **M / RB / R1**, then press **B / X / Square** to preview the route. Travel follows **Valley → Frostmere → Salt Coast → Riverlands → Ashlands → Valley**. Each crossing generates a new map, including the next time you visit a region.

Find the Old Altar and interact with **E / A / Cross**. Choose **World map**, then **Travel** to leave. You can travel while scouting, after settling or in endless play. The altar defaults to **Leave in peace** and the crossing defaults to **Stay here**. An offering unlocks the Night Spire and is optional.

**Travel is one way.** The new map replaces the old settlement in the same journey slot. Keep your hero, completed research, Night Spire unlock and auto-accept preference. Fishing and Boatbuilding become Hunting and Smoke curing in the Ashlands and switch back on departure. Start Day 1 with four new settlers, starting supplies and a fresh 15-night defense. Retry restores the same seed, region and unlocks held on arrival.

The first map has plentiful supplies in any region. After each crossing through map 5, expect longer hauls for timber and stone from either starting clearing. Map 2 keeps one nearby stone deposit. From map 3, scout for stone or build a Quarry against a mountain. Both clearings keep forage and enough timber to get [a cart and Storage](#carts-and-storage) running. Look for a spot within six tiles of both trees and stone so the two workers can share a cart.

## World zoom

Use the **mouse wheel** or **+ / −** to zoom while scouting, playing or placing a building. On a controller, hold **LT / L2** and tap **LB / L1** to zoom out or **RB / R1** to zoom in. During placement, the wheel keeps the site under the pointer where the map edges allow.

**Settings → World zoom** offers 90%, 100%, 125%, 150% and 200%. The game remembers the selection across journeys. The default is 100%. Existing Wide and Close settings carry over as 100% and 200%. The HUD stays the same size, and night sight stays the same distance.

## Gathering

Stand by a tree, stone, relic, plant or salvage site and tap **E / A / Cross** to send the first idle settler. Tap again to recall them before pickup. Hold for 0.35 seconds at either game speed to choose a settler or see other options. Clicking and holding the on-screen prompt works the same way.

At Ashroot, a tap picks the shoots and leaves the root to regrow. Hold to choose **Dig up root** instead.

## Frostmere

Three narrow land bridges connect the island to the outer forest. Build a Fisherman's Hut on a spring bank. The first weather change brings snow. During snowfall, casts progress twice as fast from shore and by boat. Leave a settler free to collect the extra fish.

## Salt Coast

On Wreck Strand, settle beside the fishing inlet or follow the beach toward the wrecks. A [Forward Campfire](#forward-campfire) at the bend shortens the return trip. A posted archer in a Watchtower can hunt seals and puffins along the beach or deer inland.

The first wreck starts with six timber and the mussel bed beside it holds eight food. **Salvage planks** and **Gather mussels** in Work choose the shortest walk from the hearth. Interact at a site to pick it yourself. A woodcutter or forager can bring home the matching load in one trip. Other workers need two.

The first gale is due four minutes after settlement. Gulls circle the wrecks and the map shows all three pairs of sites 30 seconds before a gale is due. Raids and other events can delay it. A gale refills unclaimed sites and leaves active jobs alone. Supplies stay until gathered.

### The Last Crossing

On a new coast, find the lighthouse on the local map. Extend building reach with completed Forward Campfires. In daylight, use **E / A / Cross** at the ruin to send two idle settlers from the hearth with 8 timber and 4 stone. On delivery, a builder starts 30 seconds of restoration work. The tower occupies one walkable tile and gives no extra building reach or sight.

Use the finished tower to send a second cart with one relic and two idle settlers. The beacon lights on delivery. Use **Work → Haul relic** to stock the hearth. You can follow either cart on the map or release either hauler in People to recall the cart and recover its cargo.

The net makers signal in the first gale or by Day 2, the shipwrights on Day 6 and the pilots on Day 11. Guide them in order through Day 14. Each boat reserves two beds and costs 12 food and 6 timber, reduced to 2 timber during a gale. Keep the hero, a guard or an archer within four tiles for 20 safe daylight seconds. Guests do no work and eat no more meals.

With all three families ashore, confirm **Prepare evacuation** before the Day 15 dusk warning, six minutes after dawn at 1×. It costs 8 timber, 4 stone and 24 food. Leaving the decision open keeps the Hollow King fight. At the warning, an unfinished rescue returns its stock and beds. Sheltered families release their beds on victory.

If you commit, 14 raiders march on the landing at dusk and 14 on the hearth 35 seconds later. Each skiff needs 12 seconds of escort with no living raider within three tiles. Boarding opens at 0, 30 and 60 seconds. Interrupted boarding keeps its progress. Get all three away within 90 seconds and finish the fight. Either victory lets you continue the same settlement in endless play.

## Riverlands

On Three Fords, a posted archer in a Watchtower between the twin crossings can cover both approaches. The wider meadow by the third ford has room for a Fisherman's Hut on each fork. Research Fishing and leave a settler free to collect the catch.

The first cloudburst is due four minutes after settlement. Leaping salmon and orange diamonds on the local map mark the next fork 30 seconds ahead. Raids and other events can delay the storm. While it lasts, shore and boat fishers favor the marked water. Each cast finished there brings seven food back to the hut. The next cloudburst favors the opposite fork.

## The Ashlands

Fire craft unlocks one Sun Forge for the Ember. Its tools speed up construction, woodcutting, stone mining and cart travel by 25% across the settlement. In the Ashlands, basalt crossings link the banks of the Ember Rift. The forge bonus rises to 50% if a side of its base touches magma.

Hunting and Smoke curing take the place of Fishing and Boatbuilding. Hunting marks ash lizards and rams on the map. Both yield five food, or eight with Smoke curing at pickup. Rams favor scoria. When cinders start falling and every minute they continue, one missing lizard can emerge near the hero in safe daylight.

The Ashlands have Ashroot and Cinder blooms near both starting clearings. **Forage** gathers Ashroot shoots for two food. The shoots regrow in 120 seconds. At a ripe plant, **Dig up root** sends a worker for six food and destroys the plant. **Transplant** uses the usual Farming and Green thumb rules and gives no food.

Cinder blooms open for the first 90 seconds of each fall of cinders. Each yields four food once. Work favors open blooms within 12 tiles of the hearth. The map shows the time left. At closing, workers keep picked flowers and abandon unfinished trips. Transplanted blooms wait for the next fall.

At 1:30, 3:30 and 5:30 each day, a magma crab can emerge in safe daylight. It needs ripe, unclaimed Ashroot within three tiles of a magma bank and within 12 tiles of the hero, hearth, campfire or Hunter's Hut. It takes ten seconds to eat the shoots. Approach to fight it before it returns to the rift. A posted hunter collects a fallen crab within the hut's daytime radius, even if the hero killed it. Each crab takes one slot on the meat rack and yields 12 food, or 16 with Smoke curing.

## Forward Campfire

Open **Build** after lighting the hearth. Move up or down between sections and left or right between icons. Use **C / M**, the shoulder buttons or the tab names to switch between Buildings and Fortifications. An exclamation mark means the building is unavailable. Focus it to see why.

Choose a site to see the green outline of the current building area. Dots mark valid sites for the selected building. The Quarry can still go beside any mountain.

Place a Forward Campfire on one open tile inside the green outline or up to five tiles beyond it for four timber and one stone. Gold shows the extra ground it will cover. Once construction finishes, you can build within six tiles of the campfire or place another campfire up to eleven tiles from it. Interact with it to post or recall one guard and one archer. Both defend the camp on foot.

Haulers choose the shortest walk at pickup. The hearth wins ties. Timber can also go to a Woodcutter's Hut or a Lumber Mill. Only deliveries to the mill earn extra timber. Crews recovering carts found on the map always return to the hearth.

## Carts and Storage

Bring home the Provision, Mason's or Relic Cart to keep one cart along with its cargo. The Mason's plans still unlock one extra perch independently. The left resource column shows only whole units available to spend. For more carts, research **Toolcraft → Milling → Cartwright** at the hearth. Cartwright costs four timber and takes 150 seconds. **Work → Build a cart** spends four timber per cart.

Choose **Build → Settlement → Storage** with one cart, four timber and two idle settlers. Place it on one clear tile reachable from the hearth, even outside the build area. The crew takes the timber from the hearth, builds Storage and stays there. Storage does not extend the build area.

Tap a resource within the six-tile ring to send an available local worker first. Hold to choose a settler. The crew can work trees, stone, quarries, plants, salvage and relics. Workers pile bundles on the platform beneath the red pennant. When both settlers hitch up, the pile moves onto the cart. One resource spans the full width. For mixed loads, the two resources with the most units sit side by side. Open Storage for the full inventory and exact quantities.

Six loads fill the cart. After eight idle seconds the crew takes a partial load too. Interact at Storage to inspect the goods, send a partial cart early or fill vacant crew slots.

Choose **Send crew to hearth** at Storage to bring the crew home and leave the goods in place. At an assigned resource, tap to recall the worker to Storage or hold to open the menu and send just that worker home. Wait for carried bundles to be delivered and the cart to return before dismissing the crew. Returning settlers take new jobs once they reach the hearth. Select a returning settler in **People** to make them available sooner.

Only delivery at the hearth or a Forward Campfire adds the goods to stock. The crew chooses the shortest walk, brings the empty cart back and resumes unfinished orders. Beyond hearth range, longer runs and more staffed routes increase the risk of wolves. Watch for the warning and escort the crew. If a hauler falls, restaff Storage to recover the stranded cart and its cargo.

## Woodcutter's Hut

Research Toolcraft and spend four timber to build a hut on a Cottage-sized site. The gold ring and arrows show which trees are within five tiles. Workers fell and split those trees 20% faster once the hut is complete. Overlapping huts give the bonus once.

Interact with the hut to assign a settler to the nearest free tree. Woodcutters leave timber on the rack and return to chopping. The rack shows up to six logs. Approach the hut for the exact count.

In safe daylight an idle settler collects up to six timber per trip, after food pickups. Timber enters shared stock when the hauler reaches the hearth. If the hauler falls, the bundle returns to the rack.

## Windmills

Farming unlocks a Windmill for six timber and one stone. Line up two wheat Plantations on opposite sides, across or down, sharing full edges with the mill. Gold corners show which fields can work together. Interact with the mill to assign a farmer. It offers to complete a staffed pair first.

Both farmers start the sails and grow wheat 20% faster (25 seconds at base speed). A third plot grows at normal speed. Staff all four sides for 30% faster growth on all four (about 23 seconds). Rain, Irrigation and temporary boosts still apply. The first mill to serve a plot keeps it.

Switching a crop preserves progress. Changing away from wheat or recalling a farmer breaks that pair immediately. A remaining pair keeps its 20% bonus.

## Fortifications

In **Build**, select **Fortifications** with **M** or **RB / R1**. Confirm each wall, gate or bridge tile, then go back to choose another piece. Close Build to let settlers start work. A wall or bridge section costs one timber or one stone. A gate costs two.

A Watchtower costs four timber and a Stone Tower costs four stone. The Watchtower is also available under **Buildings**. All towers occupy one tile, join walls and gates of either material, allow passage and give the same lookout range.

A Rune Tower costs four stone and one relic. Post one priest to raise spell range from 105 to 201. On deck, spells cost 40% less mana. Heal costs 6, Hymn and Mercy cost 12 each. High ground, Far sight and Kindness still apply. The priest returns to the Chapel to pray as usual.

Walls stop everyone. Gates open for allies and travelers. Raiders break through both, and stone withstands more hits. Interact with a wall or gate to check its health or dismantle it without a refund.

Start a bridge at the bank and extend it one tile at a time. Builders work from land or finished sections. Anyone can cross a finished deck. Wood spans water. Only stone spans magma.

## Hero abilities

Light the hearth to fight. **Left-click** toward a foe, press **J**, or aim with the right stick and squeeze **RT / R2**. Tap for a quick attack. Hold until the bar under the hero turns gold, then release for a charged attack. It takes half a second of game time after recovery. Dodge to cancel. A miss still costs recovery time. Troops and defenses fight on their own.

The Warden sweeps foes back in an arc. Charge to reach farther, push harder and interrupt a windup. The Ember's bolt pushes the first foe it hits. A charged bolt scatters foes around the impact or at maximum range. The Cantor pushes foes along a line. Charge to widen the line and strike it again 0.4 seconds later, even if you move away.

Guards give a smaller shove. Foes can still attack if you stay in reach. Snare and Toll prevent knockback, and the Hollow King and the boar stand their ground.

Open **Pause → Field Guide → Combat** for the selected hero's four abilities. **1 / LT + X / L2 + Square** uses the right stick or movement direction. When you use this ability or attack with **J / RT / R2** without aiming, moving sets your direction and standing still targets the nearest foe. **2 / LT + A / L2 + Cross** targets the nearest pack. **3 / Y / Triangle** triggers the hero's original power and linked altars. **Q** still works. You can also click the icons.

The Warden can Snare a pack, then close in for extra damage with Briar Cut. The Ember's Sear pierces a line and hits harder inside Firebreak. The Cantor can draw enemies together with Vortex, stop them with Toll and chain Fork through four targets.

The ultimate icon brightens with each enemy kill, including kills by troops and defenses. After six kills the icon is fully visible. Two gold highlights circle its border when the ultimate is ready. Trigger the ultimate with **4 / LT + Y / L2 + Triangle**. Stampede follows the Warden, Starfall tracks the Ember's nearest visible foes between impacts, and Requiem heals allies while striking enemies around the Cantor. Kills during an ultimate count toward the next one. Charge carries over between waves. A cast with no valid target keeps its charge or cooldown.

Step out of the red circles or dodge with **Shift / B / Circle** as the inner ring reaches the edge. With a mouse, move to the bottom left and click **Dodge**. Snare and Vortex interrupt a windup. Expect a flanking pack twelve seconds after the second wave on nights 5, 10 and 14. The Hollow King's slam gets faster and wider at half health.

## Rally

Tap **R** or click the left stick (**L3**) to call free troops. With a mouse, move to the bottom left and click **Rally**. Tap again to send them home.

Hold for 0.35 seconds at either game speed to call everyone, including tower crews, campfire defenders and hunters. Let go when the horn sounds. Troops keep following you, even after opening a menu or loading a save. Gold rings mark responding troops. Towers lose their lookout and combat bonuses. Priests finish praying before they join you.

Hold again to restore previous orders. Troops return to their posts and hunters retrieve dropped kills in safe daylight. Free troops you rallied with a tap beforehand stay with you.

## Hunting

Research Sustainable living. In the Ashlands, follow it with Hunting. Build a Hunter's Hut for five timber. Interact with it to post one trained or enlisted archer.

Deer share the Valley with pheasants, Frostmere with snow hares and the Riverlands with beavers. Look within three tiles of water for beavers. On the Salt Coast, look for seals and puffins on sand. Outside the Ashlands each catch yields four food. Each species adds a distinct Tavern dish, including mutton from Ashlands rams.

By day the hunter searches within 39 tiles of the hut, favoring meadows for deer and the edges of magma for ash lizards. The hunter spots game within 10 tiles of their own position and closes to normal bow range. At night the hut radius returns to 13 tiles and hunting stops.

Hunters carry each kill back to their hut. Watchtower archers still hunt from the deck without research. Settlers fetch those kills directly from the field.

At night, during raid warnings and in combat, hunters leave their kills in the field and defend the hearth. The archer posted at the hut retrieves any unfinished kill in safe daylight. Recall the hunter at the hut to make the archer available for another post.

## Hut storage

Hunters and fishers return to their own huts. Each hut has two storage slots. Each holds one kill or catch, including any driftwood. After Sustainable living, research **Storekeeping** for four timber over 150 seconds to give every hut four slots. The boat upgrade stays separate.

Each fish or cut of meat hanging on the rack represents one load awaiting pickup. Idle settlers collect food in safe daylight. If the hut fills and no settler is free or already hauling from it, the hunter or fisher delivers one load and resumes work. Loads in transit still reserve their slots. Food, timber and Tavern fare count on arrival at the hearth or a Forward Campfire.

Settlers and fishers finish deliveries after dark. If a hunter must defend, rallies with the troops or is recalled, the meat returns to the rack. Watchtower kills still need a free settler.

## Developer console

Light the hearth, press **F1**, type a command and press **Enter**. On a controller, click the right stick (**R3**), cycle commands with **X / Square** and confirm with **A / Cross**. The console pauses play. **Esc** or **B / Circle** cancels.

`build` unlocks all research, including any project in progress, and opens Build with free, instant construction. Play stays paused. Normal placement and building limits apply. Planting still requires a sapling in stock but keeps it. Back out of Build to restore normal costs and construction times. Your journey keeps all research and anything you built.

Both `raid` and `wave` accept an optional size, for example `raid XXL` or `wave m`. Choose **S** (3 attackers, the default), **M** (6), **L** (10), **XL** (16) or **XXL** (28). On a controller, use **LB / L1** and **RB / R1** to cycle sizes.

`wave` spawns the attackers offscreen immediately and resumes play. They march toward the hearth even if another raid is approaching.

`raid` sends the attackers after 10 game seconds. A staffed Watchtower can spot them during that time. If a raid is already approaching or fewer than 10 seconds remain before dawn, try again afterward. Both commands keep the regular waves scheduled and save the extra attack with the journey.

`migrants` sends the next group immediately, even at night or during a raid. Use `migrants 1` or `migrants 2` to choose the number of recruits. Without a size, the usual rules apply. On a controller, cycle sizes with **LB / L1** and **RB / R1**. A bard or merchant can still join the group. Finish the current visit or Great Boar encounter first.

`hunter` starts the Great Boar encounter, even at night or during a raid. Wait for other guests to leave first. This uses the journey's one encounter.

The console is available in the editor and debug builds. To enable it in a release build, run `./output/godot/Ash-and-Altar.exe -- --dev-console`.

## Verification and release

Choose checks using the [verification policy](../AGENTS.md#verification). Run the closest check first and investigate failures before expanding coverage. Use the editor path in `$godot` from the setup above.

### Focused checks

Pass names after `--`. The [headless runner](../godot/tests/run.gd) accepts one or more names, including `RefCounted` suites that cannot run directly with `--script`. Use `colony` to check colony rules alone, `replay` to include campaign replays, `zoom` for the zoom input checks or `controller` for all controller checks. Pick the relevant commands below.

```powershell
& $godot --headless --path godot --script res://tests/run.gd -- --list
& $godot --headless --path godot --script res://tests/run.gd -- controller storage
& $godot --headless --path godot --script res://tests/run.gd -- zoom
```

The [pointer runner](../godot/tests/ui/pointer.gd) accepts one name. `zoom` covers scouting, placement and aiming. `core` runs the common route through settings, menus, saves and reloads. Both run at 1280 × 720, 1920 × 1080 and 1280 × 960. The `hud` and `depot` scenarios run at both 16:9 sizes. Other individual scenarios use 1280 × 720. For changed text, also inspect the affected view at 1920 × 1080. Captures go to `output/godot-captures/ui/`.

```powershell
& $godot --headless --path godot --script res://tests/ui/pointer.gd -- --list
& $godot --minimized --audio-driver Dummy --path godot --script res://tests/ui/pointer.gd -- zoom
& $godot --minimized --audio-driver Dummy --path godot --script res://tests/ui/pointer.gd -- hud
```

### Full checks and release

Omit selectors to run each runner in full. [CI](../.github/workflows/test.yml) runs the full headless suite, journey, Windows export, license and install checks on pushes and pull requests. Run relevant rendered checks locally.

The [campaign replays](../godot/tests/sim/replay.gd) use [Small map fixtures](../godot/tests/sim/fixtures) with terrain recorded on `e06e3b5` and a relic pickup saved at tick 237. They check terrain and resources on 54 seeds and compare a saved relic delivery with uninterrupted play. The Warden and Ember each defend a stocked settlement for 15 nights, including the Great Boar on Day 3. Each dawn records day, status, RNG, kills, losses, food, hearth health, weather and a digest of sound cues with their tick numbers.

The [scripted journey](playtesting.md) also tests selecting and deleting saves. For captures, replace `--headless` with `--minimized` in the journey command below. The pointer and profiling scripts require a display.

The suite checks both clearings on 16 seeds. For the [full valley survey](valley-plan.md#checks-and-playtesting), run `& $godot --headless --path godot --script res://tests/sim/valleys.gd -- --survey`. It covers 1,256 seeds, times the first deliveries and checks night raid formations.

```powershell
& $godot --headless --path godot --script res://tests/run.gd
& $godot --headless --path godot --script res://tests/journey.gd
& $godot --minimized --audio-driver Dummy --path godot --script res://tests/ui/pointer.gd
& $godot --path godot --disable-vsync --script res://tests/world/profile.gd
New-Item -ItemType Directory -Force -Path output/godot
& $godot --headless --path godot --export-release "Windows Desktop" ../output/godot/Ash-and-Altar.exe
& $godot --headless --path godot --script res://tests/licenses.gd
./tools/godot-install-test.ps1
```

Package the executable, matching PCK, `ash_kernels.dll`, `godot-cpp.txt`, `Godot.txt`, `cinzel.txt` and `jersey10.txt` from `output/godot/`. Leave out any local profiles or logs. The game runs offline without the editor.

The install test copies this package to a new temporary directory. An external driver and an override in that copy allow the unmodified executable to run the journey in two processes with an isolated save. It exits after disconnect, reinstalls the package and continues through victory and into endless play. Pass `-PreviousBuild <directory>` to start with a package that uses the same journey format or `-Headless` on CI. Tests and fixtures stay out of the release PCK.

## Saves

The game saves each journey separately in `%APPDATA%\Godot\app_userdata\Ash and Altar\`. Each slot uses `ash-altar.run.<number>.v2.json`. All journeys share `ash-altar.settings.v1.json`. The game saves during play every six seconds, on pause and on exit.

**Continue** resumes the most recently saved playable journey. **Load Journey** lists saves newest first. Deletion defaults to Cancel. Defeat closes only the active journey. Pre-update journeys, including endless runs, require a fresh start. The game ignores those files and preserves settings.

[Saves](../godot/platform/saves.gd) validates the version and the pair of dimensions in `map.cols` and `map.rows`. Loading restores the selected terrain, announced raid positions, next arrival and weather deadlines, the optional `quietUntil` deadline after events or combat, and partial mill bonuses in `offcuts` (hundredths of a timber). The map's `biome` is `ashlands`, `salt_coast`, `frostmere` or `riverlands`. Maps without this field use the Valley.

Fresh Salt Coast journeys include a `beacon` record with the base cell, light status, families rescued, pending boat and paid fuel, commitment, departures and boarding progress. The two outbound carts use the same crew, position and trail records as other carts. Construction uses ordinary site and building records. Landing waves and their raiders carry `landing: true`. Earlier v2 maps without the record retain their existing campaign and footprints. A completed lighthouse in a v2 journey that predates relic deliveries stays lit.

The `arrival` record stores the map number, the number of completed projects carried over at arrival and whether the Night Spire was already unlocked. Keep completed projects in learning order for retries.

Hero cooldowns, ultimate charge, ongoing spells, enemy windups and their target positions survive a save. Existing waves keep their scheduled times and counts.

Travelers reserve their IDs and trades on the way in. A group waits one full day and night (eight minutes at 1×) from the first arrival at the hearth or Tavern. The group shares one saved deadline, `visitorsLeaveAt`. Accepting or refusing a recruit leaves the other guests' deadline unchanged.

Placement pays for a building and reserves its footprint. The `sites` dictionary stores unfinished work in placement order. Each builder takes the site's ID as a job. Progress starts on arrival and survives recall, death and reload. Completed walls, gates and bridges live in `map.structures`, indexed by tile on load. Losing a wall leaves the building IDs in `buildings` intact. Lighting the hearth and planting saplings are immediate.

Trees save the time of the felling strike in `felledAt`. Felling yields no timber. Workers split the log for each load, even after recall or a reload. Haulers bound for a mill, Woodcutter's Hut or campfire save the building index in `dropoff`. The Woodcutter's Hut saves waiting timber in `amount`. A hauler carrying a bundle to the hearth uses the hut ID as their job.

Each Plantation saves its own crop. New plots start with wheat. Changing crops keeps the farmer and harvest progress. Wheat serves grain and cabbage serves greens. A rye harvest fills an empty Tavern keg in place of food. With a full keg or no Tavern, rye feeds the camp like wheat.

The [Tavern](../godot/sim/tavern.gd) saves the food types served since the last party set out, the keg and any song in progress. The first worker still sets out alone at 2:00. Later groups start with a 30% chance of a pair and a 12.5% veteran chance per recruit. The Tavern and each distinct food type cut 45 seconds off the wait and add five percentage points to both chances. Beer counts twice. Weather, raids and night can still delay arrivals.

One keg brings a bard alongside the recruits. The keg clears when the bard sets out. Paying three food adds two minutes to the other guests' wait. They toast the bard during the 30-second song. The valley seed and bard's ID determine whether crops grow twice as fast for a minute (60%), a brawl costs up to two timber (20%) or the bard steals up to four food (20%). Only a brawl that costs timber breaks the bench. It takes 12 seconds to mend.

After the first worker, a party without a bard has a one-in-three chance to bring a merchant if there is room beside the Tavern and a trade to make. One lot is three timber, two stone or four food. The merchant asks for one lot of the most plentiful supply (at least two lots) and brings one of the scarcest (less than one lot). The offer is fixed when the party departs. Meet the merchant with **V** or **LT** to trade once, decide later or wave them on. The awning reserves no ground and uses no salvage cart.

New journeys mark the Old Altar on the map once the hero comes within six tiles, including while scouting. The save records `altar.discovered`.

In the campaign, `map.carts` gains the Provision Cart on Day 2, the Mason's Cart on Day 4 and the Relic Cart on Day 7. Two settlers share the cart's job ID. `cart.pusher` stores the rear settler's ID. Only the puller carries the load. Once both arrive, the wheels follow a short trail of footsteps. Losing either settler frees the survivor and leaves the cart where it stopped. Delivery releases both workers, credits the cargo and one cart and keeps the spent entry.

Journeys without `stock.cart` load with zero spare carts. Earlier frame salvage stays spent. Storage workers keep the site or building ID in `storage` and the current order in `job`. Dismissal clears `storage` and sets `job` to the hearth ID until arrival. The building holds `loads` until delivery. A moving cart belongs to its site or building. Only the loaded trip to a fire has a `dropoff` index.

The hunter travels as a wounded visitor. The boar saves its charge direction and remaining distance. Killing it creates `map.carts.boar` at the kill site. Hauling the carcass brings 24 food to the hearth and leaves the spare cart count unchanged. The spent entry prevents another chase.

Trades follow settler IDs. Only delivery of the Mason's Cart unlocks a second perch. A single level 2 Watchtower or Stone Tower records that the plans were used. One guard and one archer or priest can share either tower. Each posted troop keeps its building ID in `post` through reloads. Boosted confidence depends on the tower crew's current positions.

Training limits come from the living roster, completed research and Chapel level. Enlisted guards and archers carry `veteran: true` until they return to work. They stay in service even above the limit. Training new archers requires an Archery Range.

Small maps start with up to 12 roaming animals and Large maps with up to 48. Two look for open ground near the starting party. Animals roam during scouting without advancing the colony clock and rest longer in their preferred habitat. Each saves its own random stream, heading, destination and rest timers. Existing journeys keep their animals and pending deliveries. Dawn fills vacant spots outside the camera view with the regional mix.

A downed animal stays in `wildlife` until delivery. Its `hut` ID reserves the kill for the posted hunter. Adding `food` records the yield when the hunter unloads.

Fishing huts keep catches and any driftwood in `fish`, keyed by catch ID. Idle settlers can take other orders until pickup. The carrier's job is the animal or catch ID until delivery. During a delivery the fisher keeps the hut ID in `fishery` and the hunter keeps their `post`. If a carrier falls, the load becomes available at its pickup point again.

## Maintaining the native game

The scene host in `godot/app/` steps `sim/` at 30 Hz and shares one run with `world/`, `ui/` and `audio/`. Screen choices and bindings live in `ui/`, `input/` and `project.godot`. Keep desktop services and JSON handling in `platform/`. Use scalar floats for simulation coordinates. The world draws directly to the display with nearest filtering. Snap the camera and hero to display pixels after accounting for zoom and window stretch. The HUD and pointer share this camera in world coordinates. Keep source assets, import settings and UID files under version control.

Save compatibility is optional when a migration would complicate the code. Test saving and resuming a new journey. If older journeys stop loading, tell players which saves are affected, whether they need to start over and whether their settings carry over.

Edit [sprites](sprites.md), [terrain](terrain.md) and [audio](audio.md) in place, then rerun the import and test suite. Keep the recorded fixtures as an independent baseline. The original asset generators and [their instructions](https://github.com/Dmitrijv/ash-and-altar/blob/3baab007d5a4d07c23ecc3a73933dda8e32b32ea/docs/godot.md#maintaining-the-native-game) remain in Git at `3baab00`.

### Performance checks

Use the [world benchmarks](world-benchmarks.md) for the [roadmap](roadmap.md) workloads. The arrival case now fails if either the warning or spawn is missing.

Run the same [headless workload](../godot/tests/world/scale.gd) on Large and Small. Use `--small` for the headless driver and `-Small` for the Windows battle script. The optional survey checks both clearings on 16 seeds per region, connectivity, first deliveries, opening save round trips, carts and 15 nights of raid formations. It does not play out combat for 15 nights.

```powershell
& $godot --headless --path godot --script res://tests/world/scale.gd
& $godot --headless --path godot --script res://tests/world/scale.gd -- --small
& $godot --headless --path godot --script res://tests/world/scale.gd -- --survey
./tools/godot-battle-test.ps1
./tools/godot-battle-test.ps1 -Small
```

Reproduce the slow action before changing it. Keep the seed, hero, route, worker assignments, raid size and speed fixed. Time one change at a time. Compare median and p95 milliseconds across repeated runs and record which events coincide with the longest frames. Measure first use separately. Precomputing hearth paths, for example, moves work from the first raid warning to settlement.

For simulation costs, time `Rules.step` with `Time.get_ticks_usec()`. A useful first-day check runs the Ember on seeds 471064, 42 and 2048. Light the hearth at spawn, assign two woodcutters, a miner and a forager, build a tower at its suggested site and step 14,400 times without moving. Provide enough food for all eight meals to avoid ending the run early. Check the first raid warning and ticks when `map.schoolChange.at` matches `elapsed`. Time `Menus.nearby` and placement separately since they run outside the simulation.

For rendering, use the [world profile](../godot/tests/world/profile.gd). It covers a 1280 × 720 storm raid at 2× and omits the HUD, input and saves. Match the renderer, hardware, viewport, frame cap and VSync. For camera hitches, compare the same moving route and stationary views. Hide one drawing layer at a time while keeping simulation and camera behavior intact. Headless timings measure CPU work only.

For the large battle target, export a Windows release and run `./tools/godot-battle-test.ps1`. To compare a different build, pass `-Release` with its executable path. The [driver](../godot/tests/world/battle.gd) runs a hidden copy in `output/battle-profile/` with its own profile, the Wide view at 1280 × 720, VSync off and dummy audio. Save the log and captures before the next run.

The target is 60 FPS with 65 colonists and 100 attackers. By default the driver measures 480 uncapped intervals between draws per case with scripted 1/60 s steps. Check the warning, spawn and autosave frames against 16.67 ms as well as the median, p95, p99 and number of late frames. Repeat on the same machine.

Run `./tools/godot-battle-test.ps1 -Realtime` to check frame pacing at the 60 FPS cap with Godot's elapsed time and normal catch-up ticks. These intervals include the limiter's wait. Compare the average FPS and the slowest rolling 60 frames. Neither mode measures physical display timing.

Seed 471064 uses the Ember, a storm, eight buildings, 40 troops and 25 idle settlers. The arrival case follows the day 50 warning and march at 2×. The two sustained fights place all attackers in sight at 1× and 2×. A fourth case repeats the 2× fight with 21 buildings, enough beds and all 25 workers assigned. The driver adds colonists directly and raises health to keep the workload steady. Use it for performance comparisons only.

Run `./tools/godot-battle-test.ps1 -Rally` for the working fight alone with all 40 troops called to the hero, including the two tower crews. Use `-Stress` for the working fight with 200 attackers. Both switches work together and accept `-Realtime`. The driver reports median, p95 and peak draw calls alongside frame times. Compare both when adding new troop sheets, attack warnings or effects. For a simulation change, compare the [scale test](../godot/tests/world/scale.gd) save digest after 480 ticks as well.

Check offscreen drawing and overlapping translucent effects even when draw calls are low. Keep repeated scenery in small regions the renderer can skip. Bake static layers once where blending permits and check edges while scrolling. Workers and raiders must keep moving outside the camera.

Keep derived indexes out of saves. [Resource queries](../godot/sim/state.gd) narrow the candidates by tile, then preserve map order and exact distance or footprint checks. Rebuild the resource index when adding, moving or reordering nodes. Changes to amounts alone need no rebuild. Reclassify fishing cells only when terrain changes. Verify equal-distance choices, seeded outcomes and save round trips before accepting a speedup.

### Research

Give each new node a permanent integer ID in [sim/research.gd](../godot/sim/research.gd). List its parents in `needs` and place it after them in the catalog. IDs 0–3 use the current hero's entries in [data.gd](../godot/sim/data.gd). The hearth stores only the active ID and seconds remaining.

The two regional food projects share IDs, costs, durations and prerequisites. Use `Rules.tech_data(s, id)` for names and effects so the saved region selects the right project.

Store the actual duration in seconds in `Tech.NODES[id].seconds` alongside the cost, effect and description. Use `{bonus}` in the description and read it with `bonus(s, id)` for a flat increase or `multiplier(s, id)` for a percentage in the affected rule.

Green thumb costs four food and takes 150 seconds after Farming. It guarantees one sapling per uprooted bush. Sowing and its upgrades are independent of Green thumb.

Set the column, row, branch and icon in [ui/research_map.gd](../godot/ui/research_map.gd). Place parents to the left of their children. Use a half row in `via` to route a link through a gap. For a root with several children, `aim` sets the preferred row when moving right and framing its branch.

Keep the sky free of grid lines. In each column, use one row between closely related upgrades and at least 1.5 rows between distinct branches. With the current cards, that leaves 18 and 54 pixels of clear space respectively. Expand `EXTENT` as needed to preserve those gaps. Keep all starting projects fully visible when the tree first opens and route links through empty space.

Up and down stay in the column. Left and right favor connected nodes. The view follows the selection. Drag to pan, scroll vertically or hold Shift to scroll horizontally. For layout and navigation, check the `core` pointer captures. For research rules and prerequisites, run `run.gd -- research plants` and check dependent systems.
