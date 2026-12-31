# Playtesting

Start with the [focused checks](godot.md#focused-checks) for the changed behavior. Use the [verification policy](../AGENTS.md#verification) to decide when to run the full suite or journey.

## Map size

Choose **New Journey**. On the hero screen, check that **Large** (240 × 160 tiles) is selected. Press **C / LB / L1** or click **Change size** to switch to **Small** (120 × 80). Check that the selected hero, seed and region stay the same. Change region with **M / RB / R1** and reroll the seed with **B / X / Square**. Both actions should keep the selected size.

Start a Small journey, save and return to the title. Start another journey and check that Large is the default again. In **Load Journey**, check both sizes and load each slot. Verify that **Continue**, retry after defeat and travel to another region keep the active journey's size. Compare `ui/hero-1280x720` and `ui/hero-small-1280x720` in the pointer captures for readable labels and aligned controls.

## Scripted journey

The [journey](../godot/tests/route.gd) sends keyboard and gamepad events to the main scene and advances a manual clock. It plays the Ember on valley 471064 with an isolated save, disconnects, resumes, survives 15 nights, defeats the Hollow King and enters endless play. It starts a second journey in the same valley, loads the Ember again, cancels and then confirms deletion of the second journey, and checks the surviving save after relaunch.

The [pointer route](../godot/tests/ui/pointer.gd) walks to the second clearing on Lakeside Meadow. On Two Passes it crosses the southern pass to find the Old Altar. Compare `rain-map` and `altar-map` to check that its marker appears only after discovery. The route also sends Aster to mine, posts Finn, walks east to the cart and upgrades a Watchtower. It posts Bryn on deck, checks Finn's Boosted confidence and recalls Finn while Bryn stays on deck. Check rendered captures in `output/godot-captures/` and its `ui/` subfolder for clipping, contrast, prompts and alignment.

Compare `ui/hud-noon`, `ui/hud-sunset` and `ui/hud-night` at both resolutions. The sun and moon should move from left to right above a fixed shoreline. Click the sky or the day counter to toggle speed. In `ui/research-double-speed`, check that events sit above the active project and the clock. Click the workforce at bottom left for Council. Check the stock above it for a negative food balance. Routine deliveries should change the totals without adding feed entries.

Compare `ui/hud-raid-close`, `ui/hud-cooldown` and `ui/hud-raid-wide` for keyboard, letter and shape prompts. Check that the four abilities are centered under the health bar with matching gaps and the lookout warning remains legible. Hover over the lower left to reveal mouse shortcuts. In `ui/hud-shortcuts`, click **Dodge** and check that it lights up when ready. In `ui/hud-empty` the resource column should disappear and the feed should show the lookout, food shortage and hearth attack without a second generic raid warning.

For a quick [combat check](godot.md#hero-abilities), light the hearth and use the developer console's `wave M` command. Wait for the first group. Walk away while aiming back with the mouse or right stick. Tap **left click / J / RT / R2**, then hold until the bar turns gold and release. Interrupt a husk with the Warden, catch two wolves in the Ember's blast or lure a second foe into the Cantor's echo. Compare the `ui/<hero>-aim`, `-aim-wide` and `-strike` captures. Pause or dodge while charging and check that releasing never fires.

Try **2** then **1** on the pack. Dodge a wraith's red circle and check that the attack lands where you stood. After six kills, call another raid and cast **4** in range. Save during the ultimate, load and watch the remaining hits. Run `& $godot --headless --path godot --script res://tests/sim/abilities.gd` for the focused checks.

Leave one guard free and post an archer on a tower. Tap **R** or **L3** and walk away with the guard. Hold until the gold line below health fills and the two-note horn sounds. Let go and keep walking. Both troops should follow, even after a save and reload. Hold again. The guard should stay with you while the archer returns to the deck. Try again at double speed and with the mouse, releasing outside the bottom-left **Rally** shortcut. Compare `ui/rally-hold`, `ui/rally-all`, `ui/rally-return`, `ui/rally-mixed` and `ui/rally-mixed-all`.

In a new campaign check that the Provision Cart appears on Day 2, the Mason’s Cart on Day 4 and the Relic Cart on Day 7. At the green cart, choose **Next pair** to put Moss in front and Aster behind. Check that the ropes meet Moss's shoulders and Aster pushes against the rear as the wheel turns. The hearth should gain 8 timber, 4 stone and one cart. Building the second perch should leave the cart available. On northbound trips look for the cart's rear gate. On southbound trips the puller should grip both straps at chest height with the marker clear of the crossbar. Save on a bend and continue. Both settlers and the cart should resume in place.

Run `res://tests/run.gd -- cart depot world` for recovery, remote construction, mixed cargo, ambushes, saves and cart sprites. Use the rendered `res://tests/ui/pointer.gd -- depot` route to inspect Storage at both resolutions. In `storage-close`, timber should span the waypost platform. In `storage-mixed`, six loads across four resources should show only timber and food side by side. In `storage-convoy`, the timber should be on the departing cart and the platform should be empty.

## World map and Frostmere

On Valley seed 471064, preview **World map** from the local map. All five regions should fit on one screen at any world zoom. Check that the preview reveals no altar location. At the Old Altar, choose **World map**, cancel once, then travel to Frostmere. Continue should load map 2 on seed 575793 in the original slot. Compare `ui/world-preview`, `ui/world-map`, `ui/world-depart` and `ui/frostmere-route` for the highlighted crossing, readable one-way warning and next destination.

On hero selection press **M / RB / R1** three times to start directly in Frostmere. Run `& $godot --headless --path godot --script res://tests/journey.gd -- --frostmere` for the Ember's 15 nights there. Run `& $godot --headless --path godot --script res://tests/sim/frostmere.gd -- --survey` to check both clearings, deliveries, fishing banks, altar access and raid formations on 1,256 seeds.

## Riverlands

On hero selection press **M / RB / R1** four times. Compare `ui/river-wide`, `ui/river-meadow`, `ui/river-map` and `ui/river-salmon` for the fords and the salmon run. On seed 471064, walk ten tiles west before lighting the hearth to settle in the meadow. Look north for the first run. Watch a fisher carry seven food to a hut, then check that the stock rises only when a hauler reaches the hearth.

Run `& $godot --headless --path godot --script res://tests/journey.gd -- --riverlands` for the Ember's 15 nights. Run `& $godot --headless --path godot --script res://tests/sim/riverlands.gd -- --survey` to check both clearings, dry routes, deliveries, fishing banks and raid formations on 1,256 seeds.

## Salt Coast

These routes use the Ember at the first Wreck Strand clearing on Large seed 471064. Run each separately. The first fights the Hollow King. The second sends all three families to the relief ship. The third leaves the tower unstaffed, loses on Night 6 at 2,847.13 seconds (RNG 418755060) and checks Retry.

```powershell
& $godot --headless --path godot --script res://tests/journey.gd -- --salt-coast
& $godot --headless --path godot --script res://tests/journey.gd -- --salt-coast --evacuate
& $godot --headless --path godot --script res://tests/journey.gd -- --salt-coast --baseline
```

Both winning routes put an archer on the Watchtower, build a Sun Forge on Day 2 and a Barracks on Day 3, and use the Ember's attacks between casts. The King route trains two guards on Day 4 and keeps the hero at home.

For the crossing, haul a relic on Day 2. Cut extra timber and mine stone on Days 4–7. On Day 5 build a Cottage and two Forward Campfires toward the point. From the hearth the first fire is 12 tiles west and 7 north. Put the second 11 tiles north of that. At the ruin, send the supply cart and wait for reconstruction. Send the relic cart from the dark tower. Check that the beam starts only on delivery. Guide the net makers on Day 5 and the shipwrights on Day 6. With five settlers and four guests, all nine beds are full. Add two Cottages on Day 8, turn on automatic welcomes and bring in the pilots on Day 11. At full pilot-skiff prices the lighthouse orders together cost 34 timber, 8 stone, 60 food and one relic. The three Cottages and two campfires cost another 23 timber and 8 stone.

On Day 15 train two more archers and up to three guards. At the lighthouse, back out of confirmation once, then commit. Hold the landing with the Ember while the troops guard the hearth. Check the boat count at dusk, when the second front opens and when the tide turns. Return home after the third departure. Keep playing and defend through Day 17 dawn. To capture these routes, replace `--headless` with `--minimized` and look under `output/godot-captures/salt_coast/` and its `evacuation/` and `baseline/` subfolders.

Run `& $godot --headless --path godot --script res://tests/sim/salt_coast.gd -- --survey` to check both sizes and both clearings on 1,256 seeds, including dry routes, campfire connections, the open coast, starter deliveries, fishing and both raid destinations.

Run the focused clock, economy and save checks separately from the rendered input checks. The latter stage scenarios at 1280 × 720 and 1920 × 1080 in [the lighthouse test](../godot/tests/ui/crossing.gd). Inspect both cart loads, the dark tower, missing relic prompt, arrival, full beds, boarding, departure and endings under `output/godot-captures/ui/crossing/`.

```powershell
& $godot --headless --path godot --script res://tests/sim/crossing.gd
& $godot --minimized --audio-driver Dummy --path godot --script res://tests/ui/crossing.gd
& $godot --minimized --audio-driver Dummy --path godot --script res://tests/ui/pointer.gd -- salt_coast
```

In the runs above, the King route reached dawn with three settlers and 330 hearth health. The evacuation route recorded arrivals around 174 seconds into Day 5 (7/9 beds), 31 seconds into Day 6 (9/9) and 32 seconds into Day 11 (12/15). The player never waited for a gale. After paying for the crossing the town had 17 timber, 15 stone and 102 food. Committing 13 seconds after dawn left about 377 seconds until dusk at 1×.

The three boats escaped about 13, 42 and 72 seconds after dusk. Two settlers survived with 8 hearth health and 86 food. An earlier attempt with only three archers at home lost the settlement after the second boat. These scripted runs establish feasibility on one seed. They don't measure typical difficulty.

On seed 471064 press **M** or **RB / R1** twice on hero selection. Light the hearth at spawn. Follow the shore west to the wrecks. In Work, send the woodcutter for planks and the forager for mussels. Try a Forward Campfire on the bend and check that stock rises only on delivery. When gulls appear, check the map for **Gale approaching**, then revisit the empty beds after the gale. Compare the `ui/coast-*` pointer captures and the `salt_coast/` journey captures.

## Ashlands

Run `& $godot --headless --path godot --script res://tests/journey.gd -- --ashlands` for the Ember's 15 nights in the rift. Run `& $godot --headless --path godot --script res://tests/sim/ashlands.gd -- --survey` to check both clearings, deliveries, heated forge sites and raid formations on 1,256 seeds.

On seed 471064 press **M** or **RB / R1** on hero selection and choose the Ember. Light the hearth at spawn. Research Sustainable living and Hunting. Gather at least three more timber. Build an Archery Range, train an archer and place a Hunter's Hut with lizards in range. Press **E** or **A / Cross** at the hut and post the archer. Follow the peach marker from the downed lizard to the hunter, the hut and an idle settler. Check that food rises only when the settler reaches the hearth.

Try the first night without a plantation. Gather stone for Fire craft and leave a settler free to fetch game. Look for another lizard each minute of safe daylight during cinders. Compare the suggested Sun Forge site with one inland. Check the hunt, heat bonus and cinders in the `ui/ashlands-*` pointer captures.

On a fresh **471064** rift, tap **E / A / Cross** at a ripe Ashroot to send a worker for shoots. Check that the assignment stays out of the feed. Tap again before pickup to recall the worker. Hold to open the menu and choose a worker, dig up the root or transplant it after Farming. Leave a ripe plant near the magma for 1:30. Watch a crab feed, then try intercepting it on a retry. Post a hunter to recover the shell. At the first cinders, open Work and send several foragers to the pink blooms. Use the map countdown to verify that the petals close after 90 seconds and that picked flowers still arrive.

## Campaign pacing

On valley 471064, light the hearth and place a Cottage and a Watchtower. Check that two settlers walk to the sites and the gold bars start filling only on arrival. Interact with a site to pause, save, reload and resume. Check that beds and tower sight appear only when each building is ready. With no idle settlers, the next site should show an exclamation mark until a worker is free.

From Day 3, stay within building range of the hearth after the first minute of daylight. The chase needs a quiet valley with no visitors and at least 75 seconds before dusk or the next wave. To try the encounter immediately, settle on **471064** as the Warden and run [`hunter`](godot.md#developer-console). Follow the boar marker past the two fleeing deer. Step into the charge to shield the hunter. Try dodging sideways with a tree behind you. Check the boar stops at the trunk and stars appear. Save during the warning and resume to check the direction holds.

If the hunter survives, meet them with **V / LT**. Enlisting takes a bed and three food. Try staying home on a fresh run. Even if the hunter falls, approach the carcass and send two idle settlers. Watch the load turn on the way home and check that 24 food arrives only at the hearth.

For **A watch owed**, rescue Moss with `hunter` in a fresh Warden settlement on Large **471064**. Choose **Turn away** or let the first visit expire. Save and resume. Three days after departure, leave the hearth or Tavern approach clear during quiet daylight. Finish any other visit. Look for the bow wrapped in the old leg binding. Open the notice with **V / LT** or a click. **Decide later** and Back resume the one-day countdown.

Compare three towns. With two free beds and too few workers, spend six food to take Moss and an idle sibling. With full beds, use **B / X / Square** or click **Next** to choose an idle settler by trade. Spend four timber to teach that settler, then post the archer at a Watchtower. With little food and timber reserved for a Cottage, release the debt or wait a day. Check that nobody joins and nothing is spent. Ask who came back, why, and which job or beds the next watch cost.

Run `& $godot --headless --path godot --script res://tests/sim/boar.gd` for the accelerated clock and save checks. Run `& $godot --minimized --path godot --script res://tests/ui/watch.gd` for the scripted console rescue, reload and controls. Compare `return-wide`, `return-close`, `offer`, `full`, `timber`, `letter` and `posted` at both resolutions under `output/godot-captures/ui/watch/`.

Start a **New Journey** at 1×. After settlement, check the first worker sets out at 2:00 and rain begins at 4:00. Defer that worker through the next dawn and check that no new group arrives. Try a farm and a fishing start. Record when you first have a dependable food supply, when you first change your plan, and any stretches spent waiting for dusk. Check that the clock pauses in menus and runs twice as fast at 2×.

Check that **Leaving in 8:00** starts at the hearth. Open the traveler menu with **V** or **LT**, choose **Decide later**, save and continue. The countdown should resume where it stopped. Keep playing without answering. Check that the countdown turns coral for the last 30 seconds, the traveler moves on and another group sets out one to two days later when conditions allow.

After Farming, put a Windmill between two wheat Plantations. Check the joined rows and gold corners before building. Assign one farmer per plot and check for +20% growth. Staff a third side, then the fourth. Look for +30% on all four. Switch one to rye. Only the intact pair should keep turning the sails at +20%. Check the inner fences and food forecast after reloading.

Build two Plantations and a Tavern. Interact with a plot to preview wheat, rye and cabbage. Select cabbage before assigning one farmer and switch the other to rye while they work. Confirm the fields match their previews after a save and reload. The first rye harvest fills one keg and the next produces food again. Check the Grain and Greens markers at the Tavern.

The first worker leaves the keg untouched. Meet the next party at the Tavern with **V** or **LT**. The bard should offer a song even with full beds. Pay with another guest waiting and check that their timer gains two minutes. Watch for floating notes above the bard. Save during the song and continue. Check the outcome once and verify that the notes stop when the song ends and the lute fades when you walk away.

Post a guard, archer or priest at a Watchtower before 2:00. Look for “Migrant S!” or another bearing in mint in the right-hand feed. Travelers should appear there on arrival even without a lookout. At 6:00, look for a red raid warning with the direction, the nearest lookout's name and a countdown. The warning should stay visible when the tower leaves the screen. Return and recall both lookouts to silence it. The first raid should still arrive at 6:30.

Check the first Herald on Night 3, the first scouting party on Day 4, and the King in the second wave of Night 15. Save during the final warning and confirm that the same attackers approach after loading. After victory, keep playing into Day 16 or return to the title.

## Reproducible valleys

Run `& $godot --path godot -- --seed=471064` and choose **New Journey**. Match the [map size](#map-size), region and seed to reproduce a settlement.

Start as the Warden in the Valley and look east before placing the hearth. A deer and a pheasant are near the party. Watch the deer lower its head, nibble grass and look up. Its antlers and back should stay level through each stride. The colony clock should stay still. Lighting the hearth should leave the animals where they are.

Repeat on Small in each other region. Look for a white hare in Frostmere, a beaver by the water in the Riverlands, a puffin on Salt Coast sand and a ram in the Ashlands. Save during a hunt and resume. Check that the catch adds its own dish at the Tavern on delivery.

Light the hearth at spawn and research Toolcraft. Place a Woodcutter's Hut one tile east of its suggested site. Check that the front fence meets the green brackets and three trees are in range. Keep the other settlers busy and send Nell to chop nearby timber. The tree should fall with a crack. Watch two logs appear on the rack after each trip. Free a settler in daylight. The pile should shrink at pickup and stock should rise only at the hearth.

After Sustainable living, preview a Hunter's Hut near the hearth. Check the radius and prey count by day (936 pixels, 39 tiles) and at night (312 pixels, 13 tiles). With two free archers, use **B** or **X / Square** on the posting row to choose the second. Trigger a raid while the hunter carries a deer. Check that the hunter leaves the deer, defends the hearth and retrieves the deer in safe daylight. Keep settlers busy until two cuts hang on the drying rack. Follow the hunter carrying one home. Rally everyone during the trip and check that the meat reappears on the rack. Restore orders and check that hunting resumes after delivery.

On seed **235**, research Sustainable living and Fishing. Staff a Fisherman's Hut and keep everyone else busy. Look for one hanging fish per catch beside the door. After two catches, save while the fisher carries one home. Reload and check that the hut is still staffed and the fisher resumes casting after delivery. Research Storekeeping and check both hut types now show four slots. Free a settler in daylight. Watch the rack disappear at the last pickup and the food counter rise at the hearth. Upgrade to a boathouse and check the moving pennant, clear slipway and delivery of any driftwood with the fish. Compare the `ui/fishing-rack`, `ui/fishing-offshore`, `ui/ashlands-hut-recall` and `ui/storekeeping` captures.

Light the hearth at spawn and place a Watchtower five tiles east and two north. The mint circle shows bow range and the dotted circle shows night sight. Assign Nell to cut timber, build an Archery Range and train an archer after the first timber delivery. Post the archer at the tower. The first deer may have moved on by then. Wait for another to wander into range. By day, a peach marker follows each downed deer from the field to the idle settler carrying it home. Stock rises by four food at the hearth. Raid warnings, fighting and night stop new hunts and pickups. Carriers already on the way home finish the trip.

Check the roof counters in Wide and Close. The Barracks and Archery Range each start at `0/3`. Drill raises both limits to 5. The Chapel starts at `0/2` and gains one priest slot per upgrade. Compare its roof with the separate prayer count in **Train troops**. Posting a troop keeps its slot. Death or returning to work frees it. Enlisted veterans use no training slots.

The [traveler tests](../godot/tests/sim/veteran.gd) advance past the first worker and defer the next weather change. In the scripted 100071 visit, open the notice with LT, V or a click. Cycle between the worker and guard with X on the pad or B on the keyboard. Turn on **Auto-accept workers** and resume. Only the guard should still be waiting. Enlist the guard without a Barracks or research.

When a pair of workers arrives with one free bed, enable **Auto-accept workers** in Council → Work. One worker should take the last bed. Save, continue and build a cottage before the group deadline. The other worker should join when play resumes.

On **471064** (Two Passes), check both gaps in the western ridge. The second clearing lies northeast. On **42** (Lakeside Meadow), walk southeast to the second clearing. Confirm the day clock stays still and no banner or rings suggest where to settle. Open the map with M or RB before and after settlement. Only the lit hearth should get a marker and legend entry.

On valley 121010, send a worker for a relic and check that its site stays reserved until delivery. The [colony tests](../godot/tests/sim/colony.gd) also cover a tight northwest building site on valley 100000.

## Physical controller check

Start with a connected pad at normal couch distance. Try both a light stick tilt and a full diagonal. Release the stick and check for drift. Tap and hold the D-pad in each menu. Back out of placement, change tabs, read the guide and switch prompt styles. Confirm the altar opens with leaving selected.

Hold **LT / L2** and tap the shoulders through all [zoom levels](godot.md#world-zoom) while scouting, placing a building and fighting. Check that the selected site stays visible, the HUD stays fixed and releasing the trigger leaves the traveler menu closed. Check the saved zoom after a restart.

During a raid, rally troops, dodge, cast a power, unplug the pad and reconnect. Verify pause, focus recovery and correct button labels. Check 16:9 full screen at the TV's normal settings, especially the outermost controls, thunder flash option, small type and night contrast. Confirm that mute survives a restart. Record the build, display, pad model, seed, hero and the smallest input sequence for any defect.
