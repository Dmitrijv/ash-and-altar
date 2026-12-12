# Ash & Altar

Lead four settlers into a valley of dead oaks and ruined shrines. Choose where to light your hearth, feed the camp and defend it through three nights. A victory lets you continue with the same settlement.

![A settlement under the night sky](docs/gameplay.png)

## Windows game

Launch `Ash-and-Altar.exe` beside `Ash-and-Altar.pck`. The [Godot project](godot/project.godot) runs offline. See [building and testing on Windows](docs/godot.md) to create the package from source.

To transfer a browser save, open the game in the original browser profile at its original address. Choose **Settings → Export journey**, then **Import journey** on the Windows title screen. Confirm the valley before replacing your native journey and settings. The browser copy stays in place.

### New in the Windows game

**Choose who goes.** In Council → Work, at the Barracks or when assigning a farmer, press X on a controller or B on the keyboard to cycle idle settlers. Nell cuts timber, Finn gathers berries and Aster mines stone. Each carries twice the usual load in their trade. Bryn runs relics home faster. Travelers show their trade before you take them in.

**Hold a Watchtower.** Walk up to a tower to post one trained guard. Rally the rest of your troops for an escort. A shield marks the post. Return to the tower to recall the guard for free. Returning a soldier to work under People still costs their training.

**Salvage the Mason's Cart.** On Day 2, find the green diamond on the map. Visit in daylight, highlight **Send**, then choose a carrier. Follow the green marker home. Delivery brings 8 timber, 4 stone and plans for one upgrade. Visit the Watchtower you want to improve and choose **Add second perch**. That tower can fire at two different foes at once.

**Break the charge.** On Night 3, listen for a low horn and look for the red banner. The Hollow Herald speeds up nearby wolves until you bring it down or draw them away. The King follows in the second wave with another Herald.

**The Cantor** can hold two approaches at once. Research **Call to arms** and build a Muster Hall on one side of the hearth. Stand on the other and press Y or Q. **Toll** stops enemies moving near you and the Hall for four seconds. They can still attack within reach.

The second traveler is a veteran. Welcome a worker or spend three food to enlist a guard or archer at your Barracks. Both need a free bed.

When the first rain settles, look for the **Rain Bell** on the map. Visit it to offer a delivered relic. The bell saves one worker or soldier from a fatal blow. Hunger and sacrifice are final. Keep the relic for research or haul a second one.

Watch for a daytime warning on Day 2. At dusk, numbered markers show where the next two groups will arrive. On Night 3, intercept the crowned Hollow King with your hero or a guard before he reaches the fire.

## Play in a browser

The browser version remains the original two-hero demo. On Windows with Node.js 22 installed, double-click **[Play.cmd](Play.cmd)**. On any platform run `npm start` from this folder and open [the game](http://127.0.0.1:4173/). Keep the server running during play. Ctrl+C stops it. All game assets are bundled. Playing requires no package installation or internet connection.

Use a standard gamepad with Chrome or Edge. Press a button to switch the prompts. **Settings** offers ABXY or shape icons, full screen, volume, guidance and lightning flashes. If the browser blocks audio or full screen, press F on the title screen. An alternative is to click the full screen prompt.

The game autosaves one journey in this browser on this address. It saves every six seconds during play, when pausing, and on page exit. Starting a new journey asks before replacing an active one. A defeat ends that save. Changing browser, profile, host or port changes where the save lives.

## Offline build

Run `npm ci --ignore-scripts` once, then `npm run build`. Open `output/Ash-and-Altar.html` in Chrome or Edge. The file includes the game, artwork, score and font licenses. It needs no server. Treat its saves as separate from the local server's saves. See [release preparation](docs/release.md) for packaged testing and the remaining platform work.

## First night

Explore as long as you like before lighting the fire. Start on open ground, build a **Plantation** and assign a farmer. One plantation normally feeds six people. Add a **Watchtower**. Send someone to mine stone through **Council → Work**. Workers carry everything home, including relic chests. Recall a worker in **People**.

The first rain starts 30 seconds after settlement. Weather then changes every 36–60 game seconds, with a six-second fade in the landscape and sound. Rain speeds up farming while the clock reads Rain. Storms bring thunder once the rain has built up.

Train a guard or archer in the **Barracks**. Your hero attacks automatically within reach. Close in on ranged spirits as the Warden. As the Ember, stay near your defenses to hasten them with Overfire. Night raids come in waves. You lose if the hero falls, all settlers die or the hearth goes out.

At dawn the hearth grows. **Research** unlocks a Healing Grove or Sun Forge. Finish both branches and recover a relic for the final upgrade. The purple marker on the map is the Old Altar. An offering permanently costs a settler and unlocks the Night Spire for that journey.

## Controls

| Action | Standard pad | Keyboard |
|---|---|---|
| Move, choose or position a building | Left stick or D-pad | WASD or arrows |
| Confirm, interact or light the hearth | A | E, Enter or Space |
| Back | B | Esc |
| Dodge | B in the world | Shift |
| Build, reroll on hero selection | X | B |
| Cycle idle settlers in Windows menus | X | B |
| Hero power | Y | Q |
| Council, previous tab | LB | C in the world, left in menus |
| Valley map, next tab | RB | M in the world, right in menus |
| Rally soldiers or send them home | RT | R |
| Normal or double speed | View | Tab |
| Pause | Menu | Esc or P |

Menus and placement stop time. Disconnecting a controller or leaving the active window pauses play. Mouse clicks work on menus and action prompts. Use a gamepad or keyboard to walk.

## Work on the game

The [sprite workshop](http://127.0.0.1:4173/artist.html) previews, imports and exports PNGs without editing code. Start with the [sprite guide](docs/sprites.md), [terrain guide](docs/terrain.md), [sound guide](docs/audio.md) or [art sources](docs/art-sources.md).

[AGENTS.md](AGENTS.md) maps the code and checks. Run `npm test` for the simulation and art tests. Run `npm ci --ignore-scripts` once for Playwright Core, then `npm run playtest` for a scripted browser journey using installed Chrome. See [playtesting](docs/playtesting.md) for reproduction and hardware checks.
