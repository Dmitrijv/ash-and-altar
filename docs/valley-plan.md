# Valley generation

**The first decision is where to settle.** A bank or ridge shelters one clearing. The other favors room to expand. Both have nearby timber and berries. On a new journey one gets a stone deposit and the other a relic. The party can arrive at either, and players can settle anywhere that fits a hearth. Scouting costs no game time.

## Why the opening changed

The earlier 120 × 80 generator made 256 distinct terrain maps in a 256-seed sample. All 256 allowed the same Plantation, Watchtower and Barracks arrangement two tiles south, west and north of the starting hearth. With the hero beside it, all 1,536 scheduled night forecasts placed the lead raider above or below the wide view. The center clearing and the search for the closest offscreen spawn made different terrain play alike at the start.

## How a valley is built

[The generator](../godot/sim/valley.gd) blends a curved shoreline or a ridge into seeded elevation and moisture fields. **Lakeside Meadow** favors open ground beside the water. **Two Passes** cuts two gaps through the ridge and keeps a strip behind them open so both lead somewhere. The seed varies the direction, bends, thickness and gaps.

The generator scores sheltered positions and open plots within one scouting view. It checks room for a hearth, two large buildings and a tower. A four-way flood fill removes isolated ground. Starter resources go down before wild patches and forest. [Work](../godot/sim/colony.gd) chooses by direct distance, so a nearby deposit across a barrier can cause a long detour. The placement check screens for that case.

The [Old Altar](../godot/sim/map.gd) goes on a reachable, empty 3 × 3 plot. The seeded search looks for a plot at least 34 tiles from both clearings and falls back to the farthest available plot. There is no trail from camp. Approaching within six tiles adds the altar to the map.

New valleys keep ponds of at least nine water tiles connected along their edges. [Fish schools](../godot/sim/state.gd) need at least 25 connected tiles. Smaller ponds still allow ordinary catches.

Outside Salt Coast, a big fin needs at least 256 connected water tiles with a path through water to the map edge. Diagonal contact doesn't count. In every region the fin needs three tiles of clear water around it. Loading a journey preserves the shoreline and rechecks which schools can have fins.

[Raids](../godot/sim/combat.gd) consider offscreen formations around the chosen hearth. A path search estimates the lead raider’s march and direction on entering a circle the size of Watchtower sight. A ten-second warning keeps its positions through a save. Moving into the spawn area forces a new forecast. The [three carts](../godot/sim/cart.gd) favor directions 120° apart from a seeded bearing, subject to walking distance and clearance.

[New journeys](../godot/sim/state.gd) use generator 3 and a private random stream. After six failed candidates the generator falls back to the [earlier layout](../godot/sim/map.gd). Continue reads stored terrain and resources. Retry regenerates the same seed, region, size and map number with the current rules. Older journeys on map 2 or later get the new resource spacing on retry.

## Supplies after crossing

The journey's map number sets the minimum distances from both clearings to wild timber and stone in every region. Each clearing keeps up to three starter trees on map 2, two on map 3 and one thereafter. Map 2 also keeps one stone deposit. Food, salvage and relics keep their regional distribution.

| Map | Small timber | Small stone | Large timber | Large stone |
|---|---:|---:|---:|---:|
| 2 | 12 tiles | 16 tiles | 12 tiles | 16 tiles |
| 3 | 16 tiles | 22 tiles | 18 tiles | 25 tiles |
| 4 | 20 tiles | 28 tiles | 24 tiles | 34 tiles |
| 5 onward | 24 tiles | 34 tiles | 30 tiles | 43 tiles |

Density rises over the next five tiles. Within twice the minimum distance, the generator screens out deposits where walking from the nearer clearing takes more than twice the straight-line distance. The remaining wild clusters give [Storage crews](godot.md#carts-and-storage) multiple jobs at one stop.

## Research and further reading

[Emre Önal and Abdullah Bulbul, *A constructive approach to strategy game map generation*](https://doi.org/10.1016/j.entcom.2024.100886). The authors combine noise and spatial sampling with a search for base locations. In Ash & Altar, score candidate hearth sites for shelter and building space and leave the final choice to the player.

[Age of Empires IV, *Generated Map Basics*](https://support.ageofempires.com/hc/en-us/articles/4865310033684-Generated-Map-Basics). Placement order gives important objects priority. Reserve the clearings and starter supplies before filling in the wilderness.

[Red Blob Games, *Making maps with noise functions*](https://www.redblobgames.com/maps/terrain-from-noise/). Combine elevation and moisture for terrain types, then use a shape to influence elevation where the layout needs a specific feature.

[Factorio, *Friday Facts #401 – New terrain, new planet*](https://www.factorio.com/blog/post/fff-401). Too many gaps in a cliff can demand continuous defenses. Designing paths alongside the barriers gives the player a reason to cover particular approaches.

[David Pittman, *Procedural Level Design in Eldritch*, GDC 2015](https://media.gdcvault.com/gdc2015/presentations/Pittman_David_Procedural%20Level%20Design.pdf). Prescribe important spaces and check that adjoining areas connect. A pass needs a usable exit on the far side.

[Julian Togelius et al., *Multiobjective Exploration of the StarCraft Map Space*](https://julian.togelius.com/Togelius2010Multiobjective.pdf). Evaluate several properties together. A good haul time can coexist with poor access or a single predictable raid route.

[Gillian Smith and Jim Whitehead, *Analyzing the Expressive Range of a Level Generator*](https://www.pcgworkshop.com/archive/smith2010analyzing.pdf). Inspect distributions across seeds. Plot shelter against delivery time to find repeated combinations and missing tradeoffs.

## Checks and playtesting

The [survey](../godot/tests/sim/valleys.gd) uses `100000 + ((371064 + i × 104729) mod 900000)` for the first 256 seeds and 1,000 more. It settles both sites, checks connectivity and altar placement, builds the opening buildings, times four specialist deliveries from the hearth, places the carts and checks all 15 nights per site. It closes each pass in turn on seed 471064. See [test commands](godot.md#verification-and-release) and [playable seeds](playtesting.md#reproducible-valleys).

The first generator 3 survey produced 632 Two Passes and 624 Lakeside Meadow valleys. Both sites worked on all 1,256 seeds. The slowest first deliveries took 8.53 seconds for timber and berries, 14.3 for stone and 13.1 for relics. With the hero beside the hearth, 2,956 of 15,072 lead raiders started beyond the left or right edge of the wide view, including corners. This measures spawn positions. Raiders can turn on the way in.

For the next playtest, record the chosen clearing, first Watchtower and route to the cart. Look for seeds where players change their plan and ask why. A river with two crossings is a candidate if the first two landscapes produce distinct choices.
