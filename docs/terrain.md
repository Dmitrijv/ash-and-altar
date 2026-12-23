# Terrain art

Edit [terrain.png](../godot/art/terrain.png) at native resolution on transparency. Export the full sheet without trimming, [reimport in Godot](godot.md) and check the colors and shadows by day and at night.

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

Woodcutters fell trees five pixels above the ground contact point. The roots stay planted while the trunk falls away from the cutter. Reserve frame 20 and Ashlands frames 37–38 for logs after impact.

Light comes from the upper left. Draw the object and its own shading. The game casts shadows from the silhouette and adds glints to the chest. Allow for trees spaced one 24-pixel tile apart and a hero about 27 pixels tall. Keep trunks narrow, reserve broad shapes for crowns and check that neighboring resource types remain easy to tell apart.

## Frostmere

[Terrain](../godot/world/terrain.gd) uses frames 0–11 for Frostmere's forest and adds snow to exposed edges and bright needles at runtime. Check that tree trunks stay dark as they fall. [Ground](../godot/world/ground.gd) paints snowdrifts, ice shelves and open springs. [Mountains](../godot/world/mountains.gd) lowers the snow line.

## Riverlands

[willows.png](../godot/art/willows.png) holds six trees in one row of 64 × 80 cells with pivot (32, 70). Frames 64–69 share the Valley's fallen log. Check the hanging branches against the banks and the orange salmon against the water during a cloudburst.

## Salt Coast

[salt-coast.png](../godot/art/salt-coast.png) uses seven 64 × 80 cells in one row with pivot (32, 70). Frames 57–58 show a wreck with and without loose planks. Frames 59–60 show a full and empty mussel bed. Frames 61–63 are windblown pines. Keep the red pennant visible above the surf. [Ground](../godot/world/ground.gd) paints sand and shingle. The [surf shader](../godot/world/surf.gdshader) uses the water mask for foam and whitecaps.

## Ashlands

[ashlands.png](../godot/art/ashlands.png) uses two rows of eight cells with the same grid and pivot. Frames 37–38 are burned logs, 39–46 are twisted trees and 47–52 are stone deposits. Use uneven splits and short streaks of exposed grain on the log ends. Bright rings look like eyes at game scale. Keep the roots dark and light the upper left edges with ash. Small orange cracks mark smoldering timber.

[Ground](../godot/world/ground.gd) paints windblown ash, darker scoria and ember pockets. The [magma shader](../godot/world/magma.gdshader) animates the rift and [lighting](../godot/world/lighting.gdshader) carries smoke across it. Check the basalt crossings in daylight and during cinders at night.

## Wild plants

[plants.png](../godot/art/plants.png) adds five 64 × 80 cells in one row using the same pivot. Frames 32–33 show ripe bilberries and hazel. Frames 34–36 show the harvested red berry, bilberry and hazel bushes. The red berry bush keeps its original ripe variants on the main sheet.

[ash-plants.png](../godot/art/ash-plants.png) uses four cells on the same grid. Frames 53–54 show Ashroot with and without pale shoots. Frames 55–56 show a Cinder bloom with open flowers and closed buds. The renderer adds drifting pollen while the flowers are open.

## Retired Rain Bell

[bell.png](art/bell.png) is reserved for future use. It remains a single transparent 64 × 80 cell with pivot (32, 70) and a ground shadow.

## Supply carts in Godot

Edit [cart.png](../godot/art/cart.png) as two transparent 64 × 80 cells side by side, both with pivot (32, 70) and a ground shadow. Keep the green pennant on the loaded Mason's Cart at left. The empty frame at right takes the provision and relic overlays from [cart-loads.svg](../godot/art/cart-loads.svg), in that order on the same grid. [The renderer](../godot/world/carts.gd) crops out the resting shafts and draws the harness and moving spokes. Keep the wheel hub at (39.5, 61.5) and the side rail solid at (20, 54) and (20, 58) in both cells.

[Cart ends](../godot/art/cart-ends.svg) use the same grid and pivot. The rear gate at left faces the viewer on northbound trips. The front crossbar at right takes the shafts on southbound trips. Check both grips and the join to the frame in all four directions.

## Where to change things

[terrain.gd](../godot/world/terrain.gd) selects variants, offsets them by a few pixels, projects shadows and animates the landscape. [ground.gd](../godot/world/ground.gd) paints the meadow, ponds and path separately.

[map.gd](../godot/sim/map.gd) samples two seeded Perlin fields across 120 × 80 tiles. Elevation shapes lakes and mountain ranges. Moisture separates woods from wildflower meadows. Stone clusters along the foothills and berries favor meadows. The generator fills disconnected pockets before placing resources. Grass and meadow allow walking and building. Water and mountains block both.

[mountains.gd](../godot/world/mountains.gd) shades rock and snow from the mountain footprint. The peaks and the Old Altar's stone ring are decorative. Keep changes to passability in the simulation. Run the [Godot suite](godot.md#verification-and-release) after changing the sheets or map generation.
