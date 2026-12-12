# Terrain art

Start the game server and open [Sprite workshop](../artist.html) at `/artist.html`. Choose **Terrain** and turn on **Pivot**. The workshop loads `assets/terrain.png` when installed. Use **Save cell** for one source PNG or **Save sheet** for all 32 cells.

Paint at native resolution on transparency. Select the matching cell and drop your PNG onto the page. Check its colors against Meadow and Night. Save the **full sheet** to `assets/terrain.png` and refresh the game to check actual lighting. The workshop keeps edits only in the open tab.

## Layout

The sheet is 512 × 320 pixels. Cells are 64 × 80, eight across, with no gaps. The ground contact point is (32, 70) measured from the top left. The following frame numbers start at zero and run left to right across rows.

| Frames | Artwork |
| --- | --- |
| 0–5 | Pine |
| 6–11 | Spruce |
| 12–17 | Oak, bare in frames 12 and 15 |
| 18–19 | Maple |
| 20 | Fallen log |
| 21–25 | Stone |
| 26–30 | Berries |
| 31 | Relic chest |

Light comes from the upper left. Draw the object and its own shading. The game casts shadows from the silhouette and adds glints to the chest. Allow for trees spaced one 24-pixel tile apart and a hero about 27 pixels tall. Keep trunks narrow, reserve broad shapes for crowns and check that neighboring resource types remain easy to tell apart.

## Rain Bell in Godot

Edit [bell.png](../godot/art/bell.png) directly as a single transparent 64 × 80 cell with pivot (32, 70). Include its ground shadow. Keep the bronze crack visible against dark trees. The renderer adds pale blue motes, dims the spent bell and fades trees in front of it. [Reimport in Godot](godot.md) and check after the first rain settles. Keep the workshop sheet at 32 cells.

## Mason's Cart in Godot

Edit [cart.png](../godot/art/cart.png) as two transparent 64 × 80 cells side by side, both with pivot (32, 70) and a ground shadow. Keep the green pennant on the loaded cart at left. The empty frame at right appears on pickup. The carrier combines the timber and stone rows of the actor sheet. Check both states on Day 2 with trees in front of the cart.

## Where to change things

[nodes.js](../src/art/terrain/nodes.js) paints the built-in sheet. [terrain.js](../src/art/terrain.js) selects variants, offsets them by a few pixels and projects shadows. [ground.js](../src/art/terrain/ground.js) paints the meadow, ponds and path separately and animates the grass, windblown leaves and ripples. Its first four palettes set the grass, soil, water and bank colors.

[map.js](../src/art/terrain/map.js) controls land, water and resource placement. The broken road is decorative. Changes to the PNG cannot change what blocks movement, what can be harvested or where players can build. Run `node --test tests/terrain.test.js` after changing generation.
