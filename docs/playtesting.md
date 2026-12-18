# Playtesting

Follow the [Godot setup and test commands](godot.md#verification-and-release). Run the rules and asset suite first. For a focused replay check, use `& $godot --headless --path godot --script res://tests/sim/replay.gd`.

## Scripted journey

The [journey](../godot/tests/route.gd) sends keyboard and gamepad events to the main scene and advances a manual clock. It plays the Ember on valley 471064 with an isolated save, disconnects, resumes, survives 15 nights, defeats the Hollow King and enters endless play. Upgrading a three-night save exercises its original schedule. It starts a second journey in the same valley, loads the Ember again, cancels and then confirms deletion of the second journey, and checks the surviving save after relaunch.

The [pointer route](../godot/tests/ui/pointer.gd) walks to the second clearing on Lakeside Meadow. On Two Passes it reaches the Rain Bell through the southern pass, sends Aster to mine, posts Finn, walks east to the cart and upgrades a Watchtower. It posts Bryn on deck, checks Finn's Boosted confidence and recalls Finn while Bryn stays on deck. Check rendered captures in `output/godot-captures/` and its `ui/` subfolder for clipping, contrast, prompts and alignment.

In a new campaign check that the Provision Cart appears on Day 2, the Mason’s Cart on Day 4 and the Relic Cart on Day 7. For the following route use the original three-night save on Day 2 in Two Passes. At the green cart, choose **Next pair** to put Moss in front and Aster behind. Follow them west. Check the ropes meet Moss's shoulders and Aster pushes against the rear as the wheel turns. The hearth should gain 11 timber and 4 stone. The orange cart should show its rear gate heading north. Follow the blue cart south and check the puller grips both straps at chest height with the marker clear of the crossbar. Save on a bend and continue. Both settlers and the cart should resume in place.

## Campaign pacing

Start a **New Journey** at 1×. After settlement, check the first worker sets out at 2:00 and rain begins at 4:00. Defer that worker through the next dawn and check that no new group arrives. Try a farm and a fishing start. Record when you first have a dependable food supply, when you first change your plan, and any stretches spent waiting for dusk. Check that the clock pauses in menus and runs twice as fast at 2×.

Check that **Leaving in 8:00** starts at the hearth. Open the traveler menu with **V** or **LT**, choose **Decide later**, save and continue. The countdown should resume where it stopped. Keep playing without answering. Check that the countdown turns coral for the last 30 seconds, the traveler moves on and another group sets out one to two days later when conditions allow.

Post a guard, archer or priest at a Watchtower before 2:00. Look for a mint callout like “Migrant S!” while the traveler approaches. The welcome prompt should appear at the hearth even without a lookout. At 6:00, look for a red callout like “Raiders NE!” With two staffed towers, only the troop nearest the approaching group should call out. Walk until that tower leaves the screen and check that the callout disappears. Return and recall both troops to silence the warning. The first raid should still arrive at 6:30.

Check the first Herald on Night 3, the first scouting party on Day 4, and the King in the second wave of Night 15. Save during the final warning and confirm that the same attackers approach after loading. After victory, keep playing into Day 16 or return to the title.

## Reproducible valleys

Run `& $godot --path godot -- --seed=471064` and choose **New Journey**. X on hero selection rerolls the map. Continue always uses the saved valley.

Start as the Warden and look east before placing the hearth. Two deer graze near the party. Watch them lower their heads, nibble grass and raise their heads before walking on. The colony clock should stay still. Lighting the hearth should leave the deer where they are.

Light the hearth at spawn and place a Watchtower five tiles east and two north. The mint circle shows bow range and the dotted circle shows night sight. Assign Nell to cut timber, build a Barracks and train an archer after the first timber delivery. Post the archer at the tower. The first deer may have moved on by then. Wait for another to wander into range. By day, a peach marker follows each downed deer from the field to the idle settler carrying it home. Stock rises by four food at the hearth. Raid warnings, fighting and night stop new hunts and pickups. Carriers already on the way home finish the trip.

On valley 100071, light the hearth at spawn. Watch a worker and a guard walk in from the south and reach the hearth around 30 seconds. Open the notice with LT, V or a click. Cycle with X on the pad or B on the keyboard. Turn on **Auto-accept workers** and resume. Only the guard should still be waiting. Enlist the guard without a Barracks or research. On 471064 the second group includes an archer.

On valley 9, enable **Auto-accept workers** in Council → Work before the first group arrives. Two workers should take the last beds. Save, continue and build a cottage. The third worker should join when play resumes.

On **471064** (Two Passes), check both gaps in the western ridge. The second clearing lies northeast. On **42** (Lakeside Meadow), walk southeast to the second clearing. Confirm the day clock stays still and no banner or rings suggest where to settle. Open the map with M or RB before and after settlement. Only the lit hearth should get a marker and legend entry.

On valley 121010, send a worker for a relic and check that its site stays reserved until delivery. The [colony tests](../godot/tests/sim/colony.gd) also cover the northwest lake building site on the original 80 × 60 valley 100001.

## Physical controller check

Start with a connected pad at normal couch distance. Try both a light stick tilt and a full diagonal. Release the stick and check for drift. Tap and hold the D-pad in each menu. Back out of placement, change tabs, read the guide and switch prompt styles. Confirm the altar opens with leaving selected.

During a raid, rally troops, dodge, cast a power, unplug the pad and reconnect. Verify pause, focus recovery and correct button labels. Check 16:9 full screen at the TV's normal settings, especially the outermost controls, thunder flash option, small type and night contrast. Confirm that mute survives a restart. Record the build, display, pad model, seed, hero and the smallest input sequence for any defect.
