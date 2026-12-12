# Character and building art

Start the game server and open [Sprite workshop](http://127.0.0.1:4173/artist.html). Select **Actors** or **Buildings**, choose a sprite, enable **Pivot** and click any frame to pause. **Save row** gives you a transparent 512 × 72 PNG strip. The workshop loads any installed sheet automatically.

Edit the strip in your pixel editor with a 64 × 72 grid. Keep the layered source alongside your own working files. Export at 1× with transparency and no trimming, spacing or rotation. Drop the PNG onto the workshop with the matching sprite selected. Check the motion and silhouette against Meadow, Night and Transparent. Night approximates a color wash. Check final lighting in play.

Choose **Save sheet** and place the full 512 × 1944 PNG at `assets/sprites.png`. Reload the game. The workshop holds edits in the current tab until you download them. To revert to built-in art, move that PNG out of `assets/` and reload. For trees, rocks, berries and chests see [Terrain art](terrain.md).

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

Actor and cargo frames 1–2 idle, 3–6 walk, 7 winds up and 8 strikes. Buildings loop all eight frames at five per second. Hearths and the forge run at ten. Repeat unchanged frames. Lighting comes from the upper left. At the native 640 × 360 view, settlers stand about 20 pixels tall and heroes about 27. Buildings occupy roughly 44 × 36 ground pixels, with roofs extending upward.

Use worn cloth, dark iron and rough timber. Keep bright edges on faces, shoulders and metal so figures separate from the ground at night. The Warden wears verdigris green and the Ember wears oxblood. Reserve the strongest warm highlights for fire and lit windows.

## Cantor and Muster Hall in Godot

Edit [cantor-actor.png](../godot/art/cantor-actor.png) and [hall.png](../godot/art/hall.png) directly as separate transparent 512 × 72 strips. Use the same grid, pivot and frame order as above. Keep the Cantor's silver braid, indigo cowl and brass handbell readable against the terrain. The Hall's bell, windows and pennants loop at five frames per second. Include the Hall's ground shadow. Godot draws the protection marks and Toll circles.

The [portrait](../godot/art/cantor.png) is separate. Keep the workshop sheet at 27 rows. [Reimport in Godot](godot.md), then check the hero cards, walking in both directions, a hit flash, the Hall preview and Toll at night.

## Watchtower upgrade in Godot

Edit [perch.png](../godot/art/perch.png) as a transparent 64 × 72 overlay with pivot (32, 54). The same overlay sits over all eight Watchtower frames. Keep the extra balcony and green banner on the left so the posted guard's shield stays visible on the right.

## Hollow Herald in Godot

Edit [herald.png](../godot/art/herald.png) as a transparent 512 × 72 strip with the same pivot and animation order as other actors. Keep the torn red standard below the health bar, which sits 55 pixels above the feet. Check the pale emblem in both directions at night. The game adds the banner light, hit flash and paired chevrons beside wolves within reach.

## Source

[sprites.js](../src/art/sprites.js) defines the row order, frame timing and PNG hooks. Built-in artwork lives in [actors.js](../src/art/sprites/actors.js), [buildings.js](../src/art/sprites/buildings.js) and [ritual.js](../src/art/sprites/ritual.js). In a stamp, one character paints one pixel. Dots and spaces preserve earlier layers. Run `node --test tests/sprites.test.js` after changing those painters to catch undefined colors and pixels spilling into adjacent cells.
