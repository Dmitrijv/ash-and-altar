# Ash & Altar · Content plan

**Build toward a two-front attack on Night 2.** Give the player a reason to take in a veteran, send a worker after a relic and decide which approach to defend in person. Keep Night 1 familiar. On Night 3, let the player intercept the Hollow King before he reaches the fire.

Target [Godot](godot.md) first, keeping the browser game playable and its saves importable. Preserve three nights, endless play, one plane and the existing buttons. All additions and tuning below are proposals.

## Why start here

At `4aac22a`, [travelers](../godot/ui/menus.gd) all offer the same bargain. The [Old Altar](../godot/sim/state.gd) is fixed, and each hero has just one use for a delivered relic. [Raids](../godot/sim/combat.gd) already happen by day. Both nightly waves use the same formation logic, and the King chooses targets like a wolf.

In 200 Node simulations of the browser rules, active defense won **50/50 valleys per hero** without accepting travelers, researching or visiting the altar. Standing still without powers won **7/50 as Warden** and **34/50 as Ember**. All losses came on day three. This single opening tells us little about human difficulty. Keep raid sizes and health unchanged for the first playtest.

To repeat, use seeds 0–49 and the [survival test](../tests/survival.test.js) opening through training the guard. Apply the [hero offset](../godot/ui/controller.gd) of (−18, +16) when lighting the hearth. Refuse each waiting traveler immediately. Compare `defend()` against stationary auto-attacks.

## First handoff · Lead

Agree on two optional save additions before parallel edits. Increment `visitorsResolved` on welcome, enlistment or refusal. Store the Rain Bell in `map.bell` with position and status (`available`, `armed`, `spent`). Validate both on load. Older journeys start at zero, keep any waiting visitor ordinary and reveal a missing bell once the first rain has fully arrived or passed.

## Parallel assignments

Paths are relative to `godot/`. Each owner writes their own focused tests. Only the named owner edits a shared file.

| Agent | Work that can start together | Files owned |
|---|---|---|
| **Settlement** | Veteran recruitment, then the bell interaction, map legend and Field Guide using sample states | `sim/colony.gd`, `ui/` except `hud.gd`, `tests/ui/`, veteran tests |
| **Valley** | Rain Bell placement, offering, rescue effect, artwork and sound | New `sim/bell.gd`, `world/`, `art/`, `audio/`, bell and world tests |
| **Raids** | Daylight warning, split wave, King behavior and visible threat cues | `sim/combat.gd`, `ui/hud.gd`, raid tests |
| **Lead** | Arrival and weather hooks, save compatibility, integration tests and builds | `sim/{data,state,rules}.gd`, `app/`, `platform/`, test runners, replays, journey and storage tests |

### Settlement · The second traveler

Keep the first traveler ordinary. The second offers service as a guard on even seeds or an archer on odd seeds. Append **Enlist for 3 food** after Welcome in, Turn away and Decide later. Require a free bed and a Barracks. Enlist the newcomer even when every worker is busy.

Welcoming both fills all six starting beds, exactly what one unboosted plantation feeds. A veteran saves two stone or three timber, but a worker could haul the next relic. Show the role, cost and beds before confirmation. Deferral and reload keep the offer. Test full beds, no Barracks, insufficient food and double confirmation.

### Valley · The Rain Bell

When the first rain finishes fading in, about 36 seconds after settlement, a bell sounds in the woods. Mark it on the map. It remains after the rain, so players can finish a raid first. Use a cracked bronze silhouette, a low chime and a visible ring that also works with sound off.

The Old Altar takes a life for power. The bell takes **one delivered relic** to save a life. Leave by default. If armed, the bell restores the next settler, guard or archer struck by a fatal enemy hit to full health in place, once. Keep their job and cargo. Hunger and sacrifice remain final. Saving the relic instead brings Evergreen or Phoenix closer.

Search grass left, right, up, down for the closest reachable site beyond 294 pixels from the hearth, clear of the build area, resources and altar. Avoid drawing from the raid random stream. Checking all 52,816 valid starting sites on the 54 [reference maps](../godot/tests/sim/fixtures/maps.json) found a spot in 13–17 steps. Test seed 4 at (1620, 228) for the 17-step case. Preserve the [terrain grid and pivot](terrain.md).

### Raids · A different decision each night

| When | Encounter and response |
|---|---|
| Night 1 | Keep the current waves. Learn when to rally and when to send troops home. |
| Day 2 | Warn ten game seconds before the guaranteed raid. Escort a carrier or defend the hearth. A loaded worker cannot be recalled. |
| Night 2 | At dusk mark both approaches for the second wave. Split its five raiders into groups of three and two, keeping one wraith. Cover one flank or stay home. Waves are 18 seconds apart. Powers take 22 or 24 seconds to recharge. |
| Night 3 | Mark the King with a crown. He passes workers and archers. Outside hearth range, only the hero or a guard within melee reach can hold him. Once in range he attacks the hearth. His escort fights normally. |

Use the same seeded land positions for warnings and spawns. Favor opposite sides, taking the widest available separation near shores. Keep warnings visible through reloads, weather notices, guidance off and 2× speed. Test the King on a clear path, then add a guard. Verify he stops, attacks and resumes when the guard leaves or falls.

## Integration order

1. **Lead, Settlement and Raids** play through Night 2 with a worker, veteran and refusal on separate runs. On Ember 471064, welcome the first traveler and expect the guard offer around 68 seconds. Compare losses and first hearth damage with troops rallied or home. Keep both heroes viable without a veteran.
2. **Valley → Raids** connect the rescue immediately after a lethal enemy strike, before the next attacker acts. **Settlement** shows bell status on the map. **Lead** checks two lethal hits in one tick, a loaded carrier, no spending in transit and saves before and after rescue.
3. **Lead** runs both heroes through the King, victory, endless, defeat and retry. Keep [reference checks](../godot/tests/sim/replay.gd) through unchanged behavior and add native expectations at deliberate differences. Verify old saves, browser import and the [471064 journey](../godot/tests/route.gd) through disconnect and relaunch. Check keyboard, scripted pad, frozen menus and the packaged build. Test a physical pad and 16:9 TV separately.

## Next parallel round · The Cantor

Once the split raid works for both current heroes, add a third way to cover two approaches. **Toll** stops enemies moving for four seconds around the Cantor and one Muster Hall. Enemies in reach can still attack. Place the Hall on one side and stand on the other.

| Agent | Assignment |
|---|---|
| **Lead** | Define the four research nodes. Unlock the Hall, widen Toll, shield troops near the Hall, then spend a relic to make the hearth ring too. Test a mid-cast reload. |
| **Settlement** | Enforce one Hall, exclusive to the Cantor. Replace the two fixed card positions and portrait crops with a controller-selectable third portrait. |
| **Valley** | Deliver the portrait, hero and Hall strips, readable circles and a distinct choral cue. Preserve [existing sprite rows](sprites.md) and document the new art. |
| **Raids** | Give each hero explicit power behavior. Test overlapping circles, ranged attacks, the King and the existing heroes. Keep the Hall out of turret targeting. |
