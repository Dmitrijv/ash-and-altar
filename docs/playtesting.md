# Playtesting

Follow the [Godot setup and test commands](godot.md#verification-and-release). Run the rules and asset suite first. For a focused replay check, use `& $godot --headless --path godot --script res://tests/sim/replay.gd`.

## Scripted journey

The [journey](../godot/tests/route.gd) sends keyboard and gamepad events to the main scene and advances a manual clock. It plays the Ember on valley 471064 with an isolated save, disconnects, resumes, survives three nights and enters endless play. It then imports a [legacy save](../godot/tests/sim/fixtures/pickup.json) from valley 42.

The [pointer route](../godot/tests/ui/pointer.gd) also sends Aster to mine, posts Finn, walks east to the cart and upgrades a Watchtower. It posts Bryn on deck, checks Finn's Boosted confidence and recalls Finn while Bryn stays on deck. Check rendered captures in `output/godot-captures/` and its `ui/` subfolder for clipping, contrast, prompts and alignment.

## Reproducible valleys

Run `& $godot --path godot -- --seed=471064` and choose **New Journey**. X on hero selection rerolls the map. Continue always uses the saved valley.

On valley 100001, settle at (108, 60) near the northwest lake. The suggested building site should be (180, 252). On valley 100000, send a worker for a relic and check that its site stays reserved until delivery. Both cases are covered by the [colony tests](../godot/tests/sim/colony.gd).

## Physical controller check

Start with a connected pad at normal couch distance. Try both a light stick tilt and a full diagonal. Release the stick and check for drift. Tap and hold the D-pad in each menu. Back out of placement, change tabs, read the guide and switch prompt styles. Confirm the altar opens with leaving selected.

During a raid, rally troops, dodge, cast a power, unplug the pad and reconnect. Verify pause, focus recovery and correct button labels. Check 16:9 full screen at the TV's normal settings, especially the outermost controls, thunder flash option, small type and night contrast. Confirm that mute survives a restart. Record the build, display, pad model, seed, hero and the smallest input sequence for any defect.
