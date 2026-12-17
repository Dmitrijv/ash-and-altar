# Ash & Altar

Lead four settlers into a valley of dead oaks and ruined shrines. Choose where to light your hearth, feed the camp and defend it through three nights. A victory lets you continue with the same settlement.

![A settlement under the night sky](docs/gameplay.png)

## Windows game

After cloning, double-click **Play.cmd** in the repository root. The first launch downloads Godot 4.8 Standard (about 70 MB) into `output/godot-tools/` and prepares the game. Later launches work offline. Double-click **Install.cmd** to set up the game without launching it.

If you have the Windows package, keep its files together and launch `Ash-and-Altar.exe`. To edit the game, open [project.godot](godot/project.godot) in Godot 4.8 Standard and press F5. See [building and testing on Windows](docs/godot.md) for export instructions.

**New Journey** keeps your other settlements. **Continue** resumes the most recent save. Choose **Load Journey** to pick another run. To delete a journey, highlight it and press X or Square on the controller, press B on the keyboard, or click **Delete**. Confirm to erase that journey permanently. The **Field Guide** is in the pause menu.

### Settlement and defense

**Scout before settling.** Time stands still until you light the hearth. The two gold rings mark suggested clearings. Check the map with RB or M to compare shelter, stone and relics. You can also settle on other open ground.

**Choose who goes.** In Council → Work, at the Barracks or when assigning a farmer or fisherman, press X on a controller or B on the keyboard to cycle idle settlers. Nell cuts timber, Finn gathers berries and nuts and Aster mines stone. Each carries twice the usual load in their trade. Bryn runs relics home faster. Travelers show their trade before you take them in.

**Forage.** Look for bilberries and hazel along the edge of the woods. Choose **Council → Work → Forage** for the nearest ripe bush, or press A or E beside a specific one. The worker returns to idle after the last delivery. Red berries grow back in about 90 seconds, bilberries in 75 and hazelnuts in 60.

**Move a bush.** Research **Sustainable living → Farming**. Harvest first to keep the food, then visit the bush and choose **Uproot**. You have a 50% chance of keeping a sapling. Open **Build** to plant it on one clear tile near the hearth.

**Train a Priest.** Build a Chapel and train an idle settler there. Select the priest in **Council → People** or **Train troops** to toggle each spell. A moving gold border marks autocast. Priests can heal your hero and other settlers, including other priests. They cannot heal themselves.

**Upgrade the Chapel.** Each level adds one prayer slot and a spell. **Heal** restores 12 health to the ally with the lowest share of health for 10 mana. Level 2 costs 5 timber and 2 stone. It unlocks **Hymn**, which spends 20 mana to heal all nearby allies for 10 when at least two are hurt. Level 3 costs 7 timber and 4 stone. It unlocks **Mercy**, which spends 20 mana to restore 30 health to an ally at or below one third health.

Priests try Mercy, Hymn and Heal in that order. When they run out of mana for their enabled spells, they leave the fight to pray. The counter above the Chapel shows occupied slots out of the total. Prayer restores 10 mana per second. At 60 mana, priests return to their post or follow the current rally order.

**Hold a Watchtower.** Four timber buys a narrow lookout that reveals raiders up to nine tiles away at night, even when empty. Only a posted archer can shoot. A priest can take the deck instead to heal allies. The deck increases either unit's range from 105 to 165.

Post a guard at the same tower to patrol the ground below. While an archer or priest is on deck, **Boosted confidence** lets the guard take 25% less damage within the patrol area. Visit the tower to assign or recall either soldier. Press X on a controller or B on the keyboard to cycle soldiers of the same role. Posted soldiers stay when you rally. Recall keeps their training.

**Haul carts home.** From Day 2, visit a cart in daylight with two idle settlers available. Highlight **Send** and use **Next pair** (X on controller, B on keyboard) to choose who pulls and who pushes. Both must reach the cart before it moves. Escort the crew or track them on the map. They keep going after dark. If either falls, the survivor is free and the cart waits for a new pair. Each cart adds **3 timber** from its frame at the hearth.

The orange **Provision Cart** holds 12 food. The blue **Relic Cart** holds 1 relic. The green **Mason's Cart** holds 8 timber, 4 stone and plans for one Watchtower upgrade. After delivery, visit a Watchtower and choose **Add second perch**. Its archer can hit two different foes at once.

**Break the charge.** On Night 3, listen for a low horn and look for the red banner. The Hollow Herald speeds up nearby wolves until you bring it down or draw them away. The King follows in the second wave with another Herald.

**Research at the hearth.** Interact with the hearth to open Research. The Council shortcut opens Work, one tab to the right of Research. From your hero's first upgrade, move up to **Sustainable living** or down to **Toolcraft**. Move up and down a column, follow links left and right or hover over an upgrade to see its cost and effect. Where two paths meet, learn both first. Use LB and RB or C and M to change tabs.

The hearth takes payment when you start a project. Its two pillars burn until the project finishes. Only one project runs at a time. Menus stop the timer and Continue resumes it.

**Gather timber and stone.** Toolcraft speeds up chopping and mining by 25%. Research **Milling** to build a Lumber Mill near trees. Choose a clear tile for the loading bay and leave the tile to its right free for the wheel. Workers take timber to the bay when the walk is shorter, gaining 20% more timber on delivery. Press A or E at the mill to send someone to the nearest free tree.

**Work a quarry.** After Toolcraft, research **Quarrying**. Place the hoist on open ground sharing an edge with a mountain, even beyond the usual building range. Assign a worker there or in **Council → Work**. Each quarry holds 32 stone. The worker returns to idle after the last delivery to the hearth.

**Feed the camp.** Sustainable living opens two research paths and gives no bonus itself. **Farming** unlocks Plantations. **Fishing** unlocks the Fisherman's Hut. Build it on dry ground sharing an edge with water and assign one settler. The fisherman changes spots along the bank between casts. Watch for ripples and jumping fish. Schools give larger catches and sometimes driftwood.

**Reach open water.** Research **Boatbuilding**, visit the hut and upgrade it to level 2. Choose **Build a boat** there. The fisherman rows out to schools on the same body of water and brings the catch back to the hearth.

**Build an altar.** The last three entries in **Build** take one tile each. Place one of each kind per valley. Every time you press Y or Q to cast, the **Mercy Altar** heals allies within four tiles for 20 and the **Wrath Altar** strikes the nearest foe within four tiles for 45 damage.

Your hero's first upgrade unlocks their altar. The Warden's **Briar Altar** echoes Wildheart, the Ember's **Cinder Altar** echoes Overfire and the Cantor's **Bell Altar** echoes Toll. Place it on one approach and defend the other yourself. Each target feels your power once, even where the circles overlap. Toll stops movement for four seconds. Enemies in reach can still attack.

**Meet travelers.** Groups of one to three walk in from beyond the screen. Up to six wait by the hearth while you play. Click the notice under your portrait or press LT or V to meet them. Turn on **Auto-accept workers** in Council → Work or when meeting a worker. Workers then join as beds open up. Guards and archers always wait for your decision. They can enlist for three food and a free bed without research or a Barracks.

When the first rain settles, look for the **Rain Bell** on the map. Visit it to offer a delivered relic. The bell saves one worker or soldier from a fatal blow. Hunger and sacrifice are final. Keep the relic for research or haul a second one.

The red marker shows how many raiders are coming and from which direction. Each wave marches in from one side. On Night 2, look for a slower, tougher Husk behind the wolves. On Night 3, intercept the crowned Hollow King with your hero or a guard before he reaches the fire.

## First night

Explore as long as you like before lighting the fire. Research **Sustainable living**, then **Farming** or **Fishing**. Assign a farmer to a **Plantation** or a fisherman to a hut by the water. One plantation normally feeds six people. Add a **Watchtower**. Send someone to mine stone through **Council → Work**. Workers carry stone and relic chests back to the hearth. Recall a worker in **People**.

The first rain starts 30 seconds after settlement. Rain, storms and snow last 48–72 game seconds, with 60–84 seconds of clear or cloudy skies between them. Watch the wind carry cloud shadows across the valley before a storm. Rain speeds up farming while the clock reads Rain. Thunder starts only once the storm has built up.

Train an archer in the **Barracks** and post them at the Watchtower. Your hero attacks automatically within reach. Close in on ranged spirits as the Warden. As the Ember, stay near your defenses to hasten them with Overfire. Night raids come in waves. You lose if the hero falls, all settlers die or the hearth goes out.

At dawn the hearth grows. The Warden can also research a Healing Grove and the Ember a Sun Forge. Learn both upgrades in your hero's branch and recover a relic for the final upgrade. The purple marker on the map is the Old Altar. An offering permanently costs a settler and unlocks the Night Spire for that journey.

## Controls

| Action | Standard pad | Keyboard |
|---|---|---|
| Move, choose or position a building | Left stick or D-pad | WASD or arrows |
| Confirm, interact or light the hearth | A | E, Enter or Space |
| Back | B | Esc |
| Dodge | B in the world | Shift |
| Build, reroll on hero selection | X | B |
| Meet waiting travelers | LT | V |
| Cycle idle settlers or travelers in menus | X | B |
| Hero power | Y | Q |
| Council, previous tab | LB | C |
| Valley map, next tab | RB | M |
| Rally soldiers or send them home | RT | R |
| Normal or double speed | View | Tab |
| Pause | Menu | Esc or P |

Menus and placement stop time. Disconnecting a controller or leaving the active window pauses play. Mouse clicks work on menus and action prompts. Move the mouse to position a building, left-click to place it or right-click to cancel. Use a gamepad or keyboard to walk.

**Settings → Game view** defaults to **Wide** for a broader view of the valley. Choose **Close** for larger characters and a larger HUD. Settings also offers ABXY or shape icons, full screen, volume, guidance and lightning flashes.

**Settings → Frame rate** defaults to **Auto**, which uses VSync with the current display. Choose a fixed limit from 30 to 240 FPS or **Uncapped** to turn VSync off. **Show FPS** displays the measured render rate below your hero’s portrait. These settings do not change game speed.

## Work on the game

Edit the [sprites](docs/sprites.md), [terrain](docs/terrain.md) and [sound](docs/audio.md) directly in the Godot project. See [art sources](docs/art-sources.md) for credits and licenses.

[AGENTS.md](AGENTS.md) maps the code. See [valley generation](docs/valley-plan.md) for the algorithm and research, [playtesting](docs/playtesting.md) for scripted journeys and hardware checks, and [release preparation](docs/release.md) for distribution.
