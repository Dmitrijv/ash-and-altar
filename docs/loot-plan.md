# Ash & Altar · Enemy drops and the Satchel

**Give the hero a reason to cross the battlefield after a raid.** Defeat a wolf, see a bottle bounce into the grass and walk over to collect it. Drink it now or save it for the next wave. When a ring drops, decide which bonus to wear. Keep the Satchel into endless play. Start each new journey empty.

## First pass

The Satchel opens after settlement with **four shared slots**. Each dose or spare ring takes one slot. Group identical doses in one row and show the occupied slots below. The hero can wear one ring, which takes no bag space. These numbers are starting points for playtesting.

| Item | Effect | Limit |
| --- | --- | --- |
| Red Tonic | Restore 35 hero health | Stop at maximum health. Keep the dose if already full. |
| Wraith Essence | Subtract 6 seconds from the remaining hero power cooldown | Stop at zero. Keep the dose if ready or while Toll is active. |
| Fang Ring | Attack 15% faster | Divide the hero’s basic attack interval by 1.15. Apply on the next attack. |
| Husk Band | Take 15% less damage | Applies to enemy hits on the hero. Dodge still avoids the whole hit. |
| Mist Ring | Walk 12% faster | Add to Swift stride for 22% together. Leave dodge distance unchanged. |

**Toolcraft → Leatherwork** adds four slots for any item. Spend 4 stone and 12 seconds of hearth research to increase capacity from 4 to 8. The extra slots open on completion. The hero still wears one ring.

With three Red Tonics and one Wraith Essence, the Satchel is full. A Husk Band stays on the ground. Drink a tonic to make room, or finish Leatherwork and walk back to collect the ring as item 5 of 8.

## Drop timing

The [raid schedule](../godot/sim/rules.gd) sends 4, 7 and 10 enemies across the three nights, plus daytime scouts. At a flat 20% chance per kill, about 41% of first nights would yield nothing from their four raiders.

Guarantee a Red Tonic on kill 1. Drop a different ring on kills 3, 8 and 15. Shuffle the three rings once per valley seed. If the player clears each wave, they’ll see one ring by the end of Night 1, another during Night 2 and the last on Day 3 or in the first wave that night. Each other kill has a 20% chance to drop one dose, split evenly between the two types. Count daytime kills and kills by troops, defenses and powers.

Give each drop a short bounce, a distinct silhouette, a glint and a ground shadow. Keep it on reachable land. Draw icons at 24 pixels in Wide and 36 in Close. Auto-collect within 28 world pixels after landing. Play a short cue and float the name above the hero. Combine repeated names and keep raid warnings visible. When full, show “Satchel full” with the item name and leave the drop in place. Loose bottles last one full cycle (125 seconds). Rings stay until collected.

## Controls

Open the Satchel with the right stick button (R3), I or the HUD prompt. Pause the world. Up and down select a row. A or E drinks, equips, swaps or removes. Clicking a row selects it and clicking the action confirms. B or Esc returns to play. Keep selection stable after use and explain blocked actions.

Preview the bonus lost on a swap. Exchange rings in place even with a full bag. Removing a ring without a replacement requires an empty slot. Never consume a dose or replace a ring on pickup.

## Implementation order

**1. Drops and saves.** Add a small item catalog and rules in `godot/sim/`. Generate one result at the existing kill counter in [combat.gd](../godot/sim/combat.gd). Use a separate deterministic stream derived from the valley seed and kill number so loot cannot change raids, travelers or weather. Advance pickup and expiry in [Rules.step](../godot/sim/rules.gd). Keep items separate from colony stock and worker jobs.

Save dose counts, owned ring IDs, one optional equipped ring ID and loose drops with positions and remaining lifetime. Derive capacity from completed research. In [saves.gd](../godot/platform/saves.gd), default older journeys to an empty Satchel. For a missed ring milestone, drop one outstanding ring on the next kill, counting loose rings as already awarded. Reject duplicate rings, unowned equipment, invalid positions and overfilled bags. Round-trip a full bag, a loose ring and a worn ring before and after the upgrade.

**2. Satchel and combat.** Validate before spending or swapping. Read bonuses from equipped IDs so repeated swaps and reloads cannot compound them. [Toll](../godot/sim/state.gd) derives its active window from the cooldown. Show “Wait for Toll to end” during those four seconds. Add the named action in `project.godot` and [controls.gd](../godot/input/controls.gd). Use the existing paused menu, controller and pointer paths. Update the guide, HUD and README.

**3. Research and art.** Reserve ID 36 for Leatherwork in [research.gd](../godot/sim/research.gd). In [research_map.gd](../godot/ui/research_map.gd), place the leather bag icon in column 2 at y 555, route the Toolcraft link through y 530 and move Devotion to y 505. Keep all existing IDs. Share one five-cell icon sheet between world and Satchel. Document its grid, pivot and order in [sprites.md](sprites.md).

**4. Verify.** Test two drops competing for the last slot, full-bag swaps, blocked removal and pickup after Leatherwork finishes. Check simultaneous kills, identical rewards across reloads, shorelines, missed drops, all three heroes, both game speeds, paused timers, controller disconnect and legacy saves. Run research, shared rules, journey and pointer suites. Inspect Wide and Close captures, then play through Night 3 on a controller and TV. Compare how often players run out of space with and without Leatherwork.
