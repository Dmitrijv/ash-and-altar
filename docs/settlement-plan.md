# Settlement life in the Valley and Ashlands

**Start with three distinct Cottages, then show how a rye harvest brings a bard to town.** The settlements look busy, but few jobs visibly change the place. Fishing at 0:04–0:06 gets this right. The line goes taut, the fish lands in the boat and the fisher rows home.

Times refer to the 34-second trailer *Ash & Altar — The Valley and the Ashlands*. Both Day 10 settlements were staged with the HUD hidden and dusk accelerated. Check pacing and balance in ordinary play.

## First pass · Give each street a shape

**0:09, 0:13 and 0:26.** The new house matches the one behind it exactly. Three identical gables under the Ashlands wall make the repetition especially obvious. Cover the lava and those homes could be in the Valley.

Keep the steep gable. Add a low thatched roof with a deep porch and a split roof with a side chimney. Give all three the same front step and window shape so they still read as Cottages. Use timber braces and stacked firewood in the Valley, basalt plinths and iron shutters in the Ashlands. Stagger the windows lighting up at dusk.

Keep one build choice, footprint, price and bed count. Use the existing [sprite grid and pivot](sprites.md#layout). Cycle roofs by site, offset by map seed. In a row or column of three adjoining Cottages, all three should differ and match their previews after construction and reload.

**0:02 and 0:24.** Little connects buildings to their surroundings. Join neighboring doorsteps with worn earth, carry wheel ruts through gates and scatter chips beside the Lumber Mill. At a magma-powered Sun Forge, let a channel from the bank to the firebox glow with each shot. Keep these details cosmetic and clear of placement outlines.

## Second pass · Follow a harvest to the Tavern

**0:12–0:15.** Six scarecrows and six fences make the fields look like stamps. Run one fence around adjoining plots, separate them with furrows and alternate scarecrows with baskets and sheaves. Keep each plot selectable.

The [crop art](../godot/world/sprites.gd) sways independently of [harvest progress](../godot/sim/colony.gd). Show shoots, filling rows and ripe crops as the farmer works. Leave stubble or cut cabbage stems after harvest. Preserve progress on crop changes, stop visible growth when unstaffed and leave food timing alone.

**0:10–0:12.** The bard plays to passing traffic. The game already connects rye, beer, [visitors](../godot/sim/rules.gd) and [songs](../godot/sim/tavern.gd). Put a keg by the door when rye fills it. Clear it when the bard sets out. When the player hires the bard, let waiting guests turn and raise a cup. Break a bench only if a brawl costs timber. Keep workers on task.

## First new building · Windmill

The Windmill in [ideas.txt](ideas.txt) would break up the field rows and give players a reason to plan around them. Try the [four-field layout](idea%20images/551026896_preview_4Fields.png) first. Give it one Plantation-sized site and canvas sails above the wheat. Build it separately so surrounding a Cottage with crops never costs beds.

**Prototype a 20% growth bonus** for staffed wheat sharing a full edge with the Windmill. No diagonal or stacking bonuses. Turn the sails while a field benefits. Highlight affected plots before purchase with either controller or keyboard. Keep the food forecast and actual harvests in sync.

At base speed a harvest takes 25 seconds instead of 30. Four wheat farmers around a mill would produce 96% of five farmers' output on the same land, freeing one settler for defense or timber. Compare both layouts before setting a price. Check rain, Irrigation, chorus and switching to rye.

**Later, try the visiting merchant from the same notes.** A trader unfolds a striped awning beside the Tavern and offers one exchange of surplus goods for a shortage. Let the player trade or wave them on. Keep the gate clear and leave salvage carts alone.

## What to check in the next cut

**0:07–0:08 and 0:19–0:21.** The Valley cart briefly turns transparent and the cut comes before unloading. Hold through delivery from a clear angle. Keep the Ashlands bridge crossing and the raid on that same route. They show exactly why the gate matters.

**0:23–0:25.** Branches hide parts of the woodcutters' swings. Give the Ashlands a sequence as clear as fishing by following a [magma crab](godot.md#the-ashlands) from Ashroot to the hunter's basket. This already works in the game. The capture skipped the crab's visits.

**0:29.** The brute flashes solid white and large rings cover the defenders. Check the fight at normal zoom. If the units still disappear, preserve the brute's outline during hits and soften the rings without changing attack timing.

Compare both maps in Close and Wide at couch distance, with the HUD on and off. Can a viewer distinguish three homes, point to the next harvest and tell when the Tavern is ready for a bard?
