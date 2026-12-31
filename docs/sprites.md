# Character and building art

Open [actors.png](../godot/art/actors.png) in a pixel editor with a 64 × 72 grid. Keep the layered source alongside your working files. Export the full 512 × 1944 PNG at 1× with transparency and no trimming, spacing or rotation. [Reimport in Godot](godot.md) and check motion and silhouettes by day and at night. For trees, rocks, berries and chests see [terrain art](terrain.md).

## Layout

The sheet has 27 rows of eight frames. In each cell, (32, 54) is the ground point measured from the top left. Actors face right. The renderer mirrors them, adds a shadow, flashes on damage and draws any cargo at the same pivot. Include the ground shadow in building art.

| Rows | Artwork, in order |
| --- | --- |
| 1–2 | Warden, Ember |
| 3–6 | Four settler variants |
| 7–9 | Visitor, guard, archer |
| 10–12 | Wolf, wraith, brute |
| 13–16 | Carried wood, stone, food, relic |
| 17–19 | Hearth levels 1, 2 and 3 |
| 20–23 | Plantation, cottage, barracks, watchtower |
| 24–27 | Healing Grove, Sun Forge, Night Spire, Old Altar |

Actor and cargo frames 1–2 idle, 3–6 walk, 7 winds up and 8 strikes. Buildings loop all eight frames at five per second. Hearths and the forge run at ten. Repeat unchanged frames. Lighting comes from the upper left. In world pixels, settlers stand about 20 pixels tall and heroes about 27. Buildings occupy roughly 44 × 36 ground pixels, with roofs extending upward. Both Wide (1280 × 720) and Close (640 × 360) use the same sprites and pivots.

Use worn cloth, dark iron and rough timber. Keep bright edges on faces, shoulders and metal so figures separate from the ground at night. The Warden wears verdigris green and the Ember wears oxblood. Reserve the strongest warm highlights for fire and lit windows.

Keep the two side flames above the bowl rims at cell y = 34 on level 2 and y = 21 on level 3. The [hearth renderer](../godot/world/sprites.gd) draws those flames only during research. Level 1 borrows the level 2 pillars at x = 11–19 and 45–53. Check both states at all three levels after changing the sheet.

The [Forward Campfire](../godot/art/campfire.png) has eight frames at ten per second. Keep the left-facing stone hawk, its gold band and carved wing still while the fire flickers at its base. The whole sprite, including the shadow, fits within the middle 24 pixels of each cell.

Keep the proportions of the [troop reference](art/troops.png). Including equipment and outlines, the idle Guard spans 21 × 28 pixels, the Archer 25 × 27 and the Priest 22 × 30. Leave at least one pixel between the headgear and the bars in both views.

The [cart haulers](../godot/art/cart-haulers.svg) use the actor grid and pivot, one row per settler in the same order. The first two cells show the back and front. The next three overlay the puller's arms and straps from behind, in front and facing right. The renderer mirrors the side view over the walk cycle and draws the pusher's arms separately.

The [fortifications sheet](../godot/art/fortifications.svg) uses the actor grid and pivot. Each pair of rows has wood above stone. In rows 1–2, columns 1–2 show straight walls, 3–6 show each gate closed and open, and 7–9 show bridge previews. Columns 10–13 anchor landings at the west, east, north and south tile edges. Columns 14–15 continue or end a wall just below a gate.

Rows 3–4 hold walls and 5–6 hold decks. From column zero, add 1 for west, 2 for east, 4 for north and 8 for south. A wall extends toward each connection. A bridge leaves those edges open and rails the rest. Cover the full 24 × 24 deck beneath crossing actors. Keep highlights above and to the left on both axes.

The [construction sheet](../godot/art/construction.svg) uses the same grid and pivot. Rows cover the large foundation, single tile and mill. The first three columns show the foundation, posts and beams. Column four overlays the hammer from windup to impact. Keep the hammer head 12 pixels from the feet at impact so it meets the posts on either side.

The [gathering sheet](../godot/art/gathering.png) uses the actor grid and pivot. Rows 1–4 show settlers felling trees, 5–8 mining stone and 9–12 splitting logs overhead. Keep the same settler order and plant the boots throughout. Match frame 6 to the sound of the axe or pick landing. Quarries use the mining rows.

The [harvest sheet](../godot/art/harvest.png) uses the same grid, pivot and settler order. Rows 1–4 cut wheat, 5–8 cut rye and 9–12 lift cabbages by hand. Keep the boots planted as the worker bends into the crop in frames 4–5 and lifts it in frames 6–8.

The [Great Boar](../godot/art/boar.png) uses the actor grid. Frames 1–2 idle, 3–6 run, 7 lowers the tusks for a charge or stun and 8 lies on the ground. The cart uses that last frame for its load. Keep the three arrows clear of the health bar.

## Cantor and altars

Edit [cantor-actor.png](../godot/art/cantor-actor.png) as a transparent 512 × 72 strip using the same grid, pivot and frame order. Keep the Cantor's silver braid, indigo cowl and brass handbell readable against the terrain. The [portrait](../godot/art/cantor.png) is separate.

The [Briar](../godot/art/briar-altar.png), [Cinder](../godot/art/cinder-altar.png), [Bell](../godot/art/bell-altar.png), [Mercy](../godot/art/mercy-altar.png) and [Wrath](../godot/art/wrath-altar.png) altars each use a 512 × 72 strip at five frames per second. Keep each frame and its ground shadow within the middle 24 pixels of the cell. The Old Altar stays in row 27 of the main sheet.

[Reimport in Godot](godot.md), then check adjacent altars in both views and Toll at night. Godot draws the protection marks and power circles. The [original Muster Hall](art/muster-hall.png) is archived here.

## Fisherman's Hut and boat

The [Fisherman's Hut](../godot/art/fishing-hut.png) and [level 2 boathouse](../godot/art/boathouse.png) each use eight 64 × 72 cells with pivot (32, 54). Keep the timber ridge, blue shingles, lantern, net and barrel in the middle 24 pixels. Repeat the basic hut in all eight frames. The boathouse adds a lit loft and mast. Only the pennant moves, at five frames per second.

The [slipway](../godot/art/slipway.png) uses four cells facing west, east, north and south in that order. Its pivot sits on the adjacent water tile. Keep the north ramp angled past the roof. Both levels of the hut mirror on an east-facing bank so the rack stays clear of the dock.

The [hut stores sheet](../godot/art/hut-stores.svg) uses two rows of four 16 × 14 cells. Draw fish at (35, 45) in the first row and meat at (35, 43) in the second. Columns show one through four loads waiting for pickup. Mirror the fish rack's position with the hut. Hide an empty rack. The hut menus use the same cells.

The [rowboat](../godot/art/rowboat.png) uses two rows of eight frames. Draw the back of the hull in the top row and the near side and oar in the bottom row. The blades sweep left on the pull. The [renderer](../godot/world/fishing.gd) mirrors both layers for westbound trips and uses the first frame at the dock and while casting.

The [end views](../godot/art/rowboat-ends.svg) face north then south. Use the same 64 × 72 cells and pivot. Keep the oarlocks nine pixels either side of center and five pixels above the pivot. The renderer draws both oars.

The [fish school sheet](../godot/art/fish-schools.svg) uses 14 × 8 cells with pivot (7, 4). Keep two rows for the extended and folded tails. Draw each fish facing right in [Species order](../godot/world/fishing.gd). The columns are minnow, shiner, perch, mackerel, char, grayling, sand lance, herring, stickleback, cisco and trout.

Minnows dart along Valley and Riverlands banks. Shiners leap in open Valley water and trout in the river. Perch and grayling use both depths in their respective regions. On Salt Coast look for sand lance along the beach, mackerel offshore and herring in both. Frostmere has sticklebacks at the bank, cisco offshore and char throughout. The big fin has a pale ridged back inland and a tall pointed silhouette at sea.

## Beacon Point

[crossing.svg](../godot/art/crossing.svg) uses three rows of six 64 × 72 cells with pivot (32, 54). The first row contains the ruin, tower, jetty, hull, front rail and map marker. The second holds the sails, two pennant frames, adult front and back and a tintable coat. The third holds the child front and back, cloak, satchel and two boots. [Crossing](../godot/world/crossing.gd) seats passengers between hull and rail, tints their clothes by household and moves each walker along the pier using the rescue or boarding clock.

## Woodcutter's Hut, Lumber Mill and Quarry

The [Woodcutter's Hut](../godot/art/woodcutters-hut.png) uses eight 64 × 72 frames at five per second. Its world pivot is (32, 46), placing the fence at the front of the Cottage-sized site. Keep the empty rack and yard inside the middle 48 pixels. The [timber stack](../godot/art/timber-stack.png) overlays the rack at (32, 29). Its six 24 × 26 frames show one through six logs.

The [Storage waypost](../godot/art/storage.svg) uses one 64 × 72 cell with pivot (32, 54) on a one-tile base. In the world, the platform and pile shift down 15 pixels to align the base with the cottage steps. Keep the red pennant, sign and lamp above the timber platform. Center the pile at x = 31 with its bottom edge at y = 47. The last two loads add a darker row behind the first. Once the crew hitches the [cart](../godot/art/cart.png), leave the platform empty.

[Storage](../godot/world/storage.gd) uses the lower rows of the [cart load sheet](../godot/art/cart-loads.svg). Timber and stone start at y = 52, food and relics at y = 66. Each 36 × 12 full load has an 18 × 12 half load immediately to its right. The first bundle on the platform shows the top nine rows. Show the two largest totals, breaking ties by first delivery. Keep the pair in sheet order as quantities change.

The [mill](../godot/art/lumber-mill.png) and [hoist](../godot/art/quarry.png) use eight 64 × 72 frames each. The mill pivots between two tiles. Keep the loading bay on the left and the turning wheel on the right, with the base and shadow within the middle 48 pixels. The roof can overhang the base. Keep the hoist within the middle 24 pixels. Frame one parks it when the quarry runs dry.

The [quarry face](../godot/art/quarry-face.png) is anchored on the adjacent mountain tile. The first four cells face west, east, north and south from the hoist. The last four show the same cuts boarded up after the final load leaves.

## Cottages and streets

The [Cottages](../godot/art/cottages.png) use three 64 × 72 cells per row with the actor pivot. Keep the steep gable, low thatch and split roof in that order. Rows 1–2 show the Valley by day and night, rows 3–4 the Ashlands. Keep the steps and lower windows aligned. Row 21 of the actor sheet supplies the menu icon and animated smoke.

The [street details](../godot/art/streets.png) use centered 96 × 96 cells, Valley above Ashlands. Columns 1–4 join doorsteps 48 and 72 pixels apart, first eastward then southward. Columns 5–6 carry wheel ruts east and south. Center the last cell between the two Lumber Mill tiles.

Keep the bottom of the front step 15 pixels below the site center, excluding the shadow. To match the Cottage and Barracks, the renderer lowers the Archery Range and Tavern by 12 pixels and the Chapel by 6. The roof counts and Tavern props follow the buildings.

## Archery Range

The [Archery Range](../godot/art/archery-range.png) uses eight 64 × 72 frames. Keep the target to the right of the entrance and the green pennant above the eaves. The Barracks, Archery Range and Chapel display troop counts at (32, 21) on the roof.

## Plantations, Tavern and bard

Plantation menus use wheat from row 20 of the actor sheet and the [rye](../godot/art/rye.png) and [cabbage](../godot/art/cabbage.png) strips.

The [fields sheet](../godot/art/fields.png) has eight 48 × 64 cells per row with pivot (24, 40). Rows 1–2 hold soil and fences. Starting at cell zero, add 1 for a Plantation to the west, 2 east, 4 north and 8 south. Continue the furrows through each shared edge. Rows 3–5 show wheat, rye and cabbage. Column 1 shows cut stems, 2 shoots, 3–4 filling rows, 5–7 ripe crops and 8 the first cut on the farmer's side. In the ripe frames move only the grain tips by one pixel. Row 6 holds the scarecrow, basket and sheaf.

The [Windmill](../godot/art/windmill.png) uses three rows of eight standard building cells. Keep the hub at (32, 26). The sails make a quarter turn in 24 frames at 16 fps. Frame one parks them until an opposite pair has farmers. Paired wheat opens the inner fences. Each strip in the yard follows its own field's growth and harvest, leaving a path to the door.

The [Tavern](../godot/art/tavern.png) and [bard](../godot/art/bard.png) use eight 64 × 72 frames with the standard pivot. Keep the tankard sign fixed and the door clear for the performance. The bard uses frames 1–2 at rest, 3–6 to walk and 7–8 to strum with his feet planted. Two 12 × 12 [music notes](../godot/art/music-notes.png) rise and fade during a song.

The [merchant](../godot/art/merchant.png) and [Tavern props](../godot/art/tavern-props.png) use the same grid. The merchant idles in frames 1–2 and walks in 3–6. On the props strip, frames 1–4 show the bench breaking. The keg, cup, striped awning and laden counter follow. The merchant stands between the awning and counter.

## Priest and Chapel

The [Priest](../godot/art/priest.png) and [Chapel](../godot/art/chapel.png) use separate transparent 512 × 72 strips with the same pivot and frame order. The Priest raises the staff in frame 7. Hymn and Mercy leave its tip in frame 8, 13 pixels forward and 25 above the feet. Heal sends green shafts of light and faint plus signs up from a ring at the recipient's feet. Check the aura on a moving ally and a troop on deck at night. The Chapel's candles and windows loop at five frames per second.

## Towers and second perch

Rows 7–8 of the fortifications sheet hold the wooden Watchtower backing and the Stone Tower in column 1. Columns 2 and 3 extend the adjoining wall or gate behind the tower on the left and right. Column 5 caps a wall against the tower to its north. Match each joint to the wall material. Both decks use the same crew position and second perch.

Columns 6–9 reach the wider Night Spire base from the west, east, north and south. Draw them one tile out, behind the crystal and its supports. Columns 10–11 reuse the bridge ramps as west and east steps for vertical gates. Skip the step on any side that meets a bridge.

Keep all eight timber Watchtower frames in row 23 within the middle 24 pixels of each cell. The archer or priest stands on the open deck at (32, 28), 26 pixels above the ground pivot. Keep the space above the rear rail clear. The lamp flickers beneath the deck.

The [Rune Tower](../godot/art/rune-tower.png) uses eight 64 × 72 frames with the same deck and pivot. The buttresses widen into a flat stone base spanning the middle 24 pixels. Pale cyan light travels up the triangular rune. Keep all three hooked tips distinct against the dark teal stone and leave the deck clear for the priest.

The [second perch](../godot/art/perch.png) is a transparent 64 × 72 overlay with the same pivot. Its lower gallery and green banner fit between the supports without widening the tower.

The original [roofed tower strip](art/roofed-tower.png) and [matching perch](art/roofed-perch.png) are reserved for a future defensive building. They use the same 64 × 72 cells and (32, 54) pivot.

## Hunter's Hut

The [Hunter's Hut](../godot/art/hunters-hut.png) uses eight 64 × 72 cells with pivot (32, 54). Keep the antlers, green roof, bow and ground shadow within the middle 24 pixels. Only the window light changes.

## Regional game

The [pheasant](../godot/art/pheasant.png), [snow hare](../godot/art/hare.png), [beaver](../godot/art/beaver.png), [puffin](../godot/art/puffin.png) and [ram](../godot/art/ram.png) each face right in eight 64 × 72 cells with pivot (32, 54). Frames 1–2 show a rest and a brief gesture. Frames 3–6 advance every two pixels of travel for small animals and every four for the ram. Frame 7 shows the fall. Frame 8 doubles as the hunter's shoulder load.

## Deer

[deer.png](../godot/art/deer.png) and [deer-graze.png](../godot/art/deer-graze.png) each use eight 64 × 72 cells and the actor pivot at (32, 54). The stag faces right. On the main sheet frames 3–6 advance every four pixels of travel. Keep the antlers and back level as the legs step through. Frames 7 and 8 show the fall and the resting carcass. Hunters carry frame 8 on their shoulders to the hut. Deliveries from either hut use the food overlay.

Standing deer use the grazing sheet. Frame 1 keeps the head up at the start and end of a stop and during short pauses. Frames 2–4 lower the head and play in reverse to raise it. In frames 5–8 keep the nose, muzzle outline, eye, antlers and grass roots fixed. Bend the grass through frames 5–7 and reverse to release it. Alternate frames 5 and 8 for a slight change in lip shading as the deer chews.

## Seals

[seal.png](../godot/art/seal.png) uses eight 64 × 72 cells in one row with pivot (32, 54). Draw the seal facing right. Frames 1–2 show it resting and blinking. Frames 3–6 advance every four pixels along the beach. Frames 7–8 show the fall and resting catch. Hunters carry frame 8 on their shoulders.

## Ash lizards

[ash-lizard.png](../godot/art/ash-lizard.png) uses eight 64 × 72 cells in one row with pivot (32, 54). Draw the lizard facing right. Frames 1–2 show it basking, frames 3–6 advance every four pixels of travel and frames 7–8 show the fall and resting catch.

[ashlands-icons.svg](../godot/art/ashlands-icons.svg) holds the Hunting and Smoke curing icons in research order.

## Magma crabs

[magma-crab.png](../godot/art/magma-crab.png) uses eight 64 × 72 cells with pivot (32, 54). The larger claw faces right. Frames 1–2 pulse at rest, 3–6 scuttle, 7 strikes and 8 shows the fallen crab with its shell up and claws resting on the ground. Hunters carry the last frame on their shoulders.

## Hollow Herald and Husk

Edit [herald.png](../godot/art/herald.png) as a transparent 512 × 72 strip with the same pivot and animation order as other actors. Keep the torn red standard below the health bar, which sits 55 pixels above the feet. Check the pale emblem in both directions at night. The game adds the banner light, hit flash and paired chevrons beside wolves within reach.

The [Husk](../godot/art/husk.png) uses the same strip layout. Keep its crouched silhouette and ember cracks visible below the health bar, 24 pixels above the feet.

## Renderer and checks

[sprites.gd](../godot/world/sprites.gd) defines row order, frame timing and drawing. The [world tests](../godot/tests/world/test_world.gd) check sheet dimensions, transparency, pivots and frame selection.
