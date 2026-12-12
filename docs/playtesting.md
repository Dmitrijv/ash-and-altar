# Playtesting

Use Node.js 22. `npm test` needs no installed packages. A single suite can be run with `node --test tests/colony.test.js`. Simulation tests use real commands at a fixed timestep. The two survival routes cover both heroes, all three nights, daytime attacks, the final boss and every weather type.

## Browser checks

Run `npm ci --ignore-scripts` once. `npm run smoke` exercises the menus, construction, council, disconnect, save recovery, travelers, training and first raid. `npm run playtest` extends the same route through day four. The browser test starts its own loopback server and a disposable Chrome profile. On Windows, use `$env:BROWSER = 'msedge'` in PowerShell to test installed Edge instead.

[tools/smoke.js](../tools/smoke.js) supplies a standard pad through the browser Gamepad API, advances animation frames and records rendered text. The actual input handler, game rules, save format and rendering code run unchanged. Check the PNGs in `output/` for clipping, contrast, readable prompts and alignment. The test stops on missing labels, failed state assertions and browser errors. It cannot establish real frame rates, audio quality or controller feel.

For a reproducible map start the local server with `npm start`, visit [valley 471064](http://127.0.0.1:4173/?seed=471064) and choose New Journey. The URL accepts one to nine decimal digits. X on hero selection rerolls the map. Continue always uses the existing save. Use an isolated browser profile when testing a new journey.

[Valley 100001](http://127.0.0.1:4173/?seed=100001) has a useful corner case. Settle at (108, 60) near the northwest lake. The site at (180, 252) should be suggested for the plantation. [Valley 100000](http://127.0.0.1:4173/?seed=100000) has a relic west of spawn at (804, 732). Check that its site remains reserved until delivery.

## Physical controller check

Start with a connected pad at normal couch distance. Try both a light stick tilt and a full diagonal. Release the stick and check for drift. Tap and hold the D-pad in each menu. Back out of placement, change tabs, read the guide and switch prompt styles. Confirm the altar opens with leaving selected.

During a raid, rally troops, dodge, cast a power, unplug the pad and reconnect. Verify pause, focus recovery and correct button labels. Check 16:9 full screen at the TV's normal settings, especially the outermost controls, thunder flash option, small type and night contrast. Confirm that mute survives a reload. Record browser, display, pad model, seed, hero and the smallest input sequence for any defect.
