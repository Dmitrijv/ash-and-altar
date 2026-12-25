# Ash & Altar · Astra Ultra master handoff

**Implement Task 1 only.** Deliver the Salt Coast campaign through both endings, verify it in the game and stop for playtesting. Tasks 2–6 are directions to reconsider after that playtest. Keep this file as the shared brief across assignments.

Read [AGENTS.md](../AGENTS.md), inspect the current diff and follow the [roadmap](roadmap.md). Preserve unrelated work. This brief describes proposed gameplay. The linked code describes what ships in the current checkout.

## What we want players to come back for

Our target is a colony defense game worth roughly €20. The test is whether finishing one journey gives someone a concrete reason to start another. A new coastline should change where you build, what you produce and whom you leave behind when you go out to fight. The same hero on the same seed should support more than one good plan.

In two [scripted Ember journeys](../godot/tests/route.gd) on Large seed 471064, the same strategy won in the Valley and Ashlands. Construction ended on Day 5 with one Plantation, a Watchtower, an Archery Range and three Sun Forges. Three research projects sufficed. Hero combat continued through Night 15. The saves entered endless play with 207 and 134 food respectively. A winning route can run out of colony decisions early. These runs tell us little about the average player or willingness to pay.

Keep the 15-night clock, active hero combat, quiet stretches, controller-first play and single continuous map. Use the existing economy to create competing demands after Day 5. Treat the numbers below as first-playtest values. If a number makes the route trivial or impossible, tune it against a matched run and record why.

## Task 1 · The Last Crossing

**Three fishing families are stranded on the outer rocks. Restore the light, give them shelter and hold the landing while their boats cross the bar on Night 15.** A relief ship will pass Wreck Strand on the spring tide. The skiffs can reach it only from the sheltered inlet. The hero and settlement stay behind. Victory leads into the same endless settlement.

The player can ignore the ruin and play the full Hollow King campaign. Helping a family leaves that choice open. Only a deliberate, confirmed order on Day 15 replaces the King. Show both endings from the start.

Tell the story in a few lines at the light. The first flare gives the player a reason to go there. The shipwrights patch the skiffs, and the pilots know how to lead the King onto the wrong sandbar. Use these details to explain the deadline and the King's absence without adding a dialogue system or a cutscene.

### The journey

| When | What the player sees and decides |
|---|---|
| Scouting and Day 1 | A dark lighthouse on the headland. A site near the inlet makes food easy. Building toward the point shortens the walk to the rescue boats. The local map shows the ruin and both ways to win. |
| First gale, or Day 2 at the latest | A flare beyond the wrecks. The net makers need two beds. Use timber for the beacon, a Cottage or tonight's defenses. |
| Day 6 | The shipwrights signal. Take in the next travelers or save beds for the family. Assign a guard to the point or go there yourself. |
| Day 11 | The pilots signal. House the last family, bank provisions and decide which front the hero will defend. |
| Day 15 before the dusk warning | At the lighthouse, choose the evacuation or keep the King fight. Show the cost, the two fronts and the consequence of missing the tide before confirmation. |
| Night 15 | The first wave heads for the landing. The second heads for the hearth while the last boat still needs protection. |

### Place and restore the light

Use the [Beacon Point idea](biome-ideas.md#salt-coast) as a landmark on **Wreck Strand**. Keep the existing region, layout, two clearings and map sizes. No new map selection step.

Pick a deterministic, reachable dry shore tile facing open sea on the headland. Prefer a site outside the ordinary hearth radius of both recommended clearings, close enough to reach with one or two Forward Campfires. Check both clearings by path and by legal campfire placement. Prefer a nearer valid site over an unreachable one. Preserve the inlet's fishing bank, six salvage sites, carts, Old Altar and dry approaches. Check the coast generator's fallback too.

Reserve one walkable ground tile for the base. Keep the boat and jetty over water as scenery. Allow interaction from land. Standard placement, previews, planting and construction must agree about the reserved base. Keep map generation and gameplay random draws stable. The light gives no extra building radius, drop-off, raid warning or sight through fog.

After settlement, interact at the ruin to **Restore lighthouse**. Require completed hearth or campfire coverage using ordinary building reach. Show the missing connection when out of range. Charge **8 timber and 4 stone** once. Use a normal construction job with 30 seconds of work, pause, reassignment and saved progress. Allow it to wait for an idle builder. Keep this unique repair out of the general Build catalog.

### Bring the families ashore

Each signal stays available. Serve families in order, one boat at a time. The first opens on the actual first gale or dawn of Day 2, whichever comes first. The others open at dawn on Days 6 and 11 even if a previous family is waiting. The usual [weather rules](../godot/sim/rules.gd) can delay a gale. Never force a weather change or require a particular number of gales.

At the restored light, choose **Guide boat in** during safe daylight. During a gale the current carries the boat in for **2 timber** of fuel. In other weather spend **6 timber** to send a pilot skiff. Both require **12 food and two free beds**. Show both prices and the current one. No fishing research, boat purchase, specific hero or visitor roll is required.

Validate the command against live state. Pay and reserve both beds together. Lock the price at dispatch. The boat needs **20 seconds of escort**. Count time while the coast is safe for daytime work and a living hero, guard or archer is within four tiles of the base. A nearby staffed post can cover it while the hero leaves. Measure actual ground positions. A vacant tower or an assignment across the map gives no credit.

Pause progress when the escort leaves, a raid threatens or night falls. Show why and resume from the same point. A weather change alone never interrupts the trip. On arrival, light one of three lanterns and show the family ashore. Keep the beds reserved. These are civilian guests with provisions paid up front. They grant no workers, consume no further meals and leave normal migrants, the Tavern and the Great Boar encounter free to run.

Use one bed calculation for the HUD, People, welcome, auto-accept, veteran enlistment and rescue checks. A starting town with four settlers and six beds can shelter the first family immediately. The next needs a Cottage if nobody else joins. Show the breakdown, for example **4 settlers · 2 guests · 6/6 beds**. Releasing beds must never remove settlers or count as a death.

### Commit to the crossing

Stop taking new rescue orders at dawn on Day 15. A boat already in transit can finish before the dusk warning. Give advance notice on Day 14. While all three families are ashore, offer **Prepare evacuation** at the light on Day 15 until the warning begins, six minutes after dawn at 1×.

Require **8 timber, 4 stone and 24 food** to provision the crossing. Show the landing on the map and preview the battle. Default the confirmation to **Decide later**. Back leaves the plan and stock untouched. On confirmation, charge once and replace that night's pending waves immediately. Day 15's ordinary waves may already be queued. Save the choice through the normal journey system.

The whole project costs **22–34 timber, 8 stone and 60 food**, plus six guest beds, expansion and defenses. Check these totals against what players have left after feeding the settlement. A run with no discounted rescues must still be viable.

> **Send the boats tonight?**
>
> The pilots can draw the King away. His raiders will strike the landing, then the hearth. Get all three boats away before dawn or lose the settlement.
>
> **Decide later** / **Commit to evacuation**

If the warning arrives without confirmation, keep the ordinary King waves, victory and defeat rules. Return the cost and beds of any unfinished rescue exactly once. Sheltered families remain safe inland and release their beds on victory. Give the player a clear message. Missing the optional route never causes defeat.

### Night 15 · Two places to defend

Keep the existing 90-second night and 28 attackers. At dusk send 14 toward the landing. At dusk +35 seconds send 14 toward the hearth. Use existing non-boss formations, combat, walls, posts and rally. Omit the King only for the committed crossing. Earlier nights and later endless waves keep their normal schedules.

Plan the first approach against the light, from reachable land outside the simulation spawn view. Landing raiders engage nearby defenders and barriers as usual. With no target they close on the boarding point and contest it. After the last departure, survivors head for the hearth. Avoid routing every attacker through the hearth first. Keep staffed lookouts responsible for estimates of incoming raids. Announcing the objective gives no free bearing or enemy reveal.

| Boat | Earliest start after dusk | Requirement |
|---|---|---|
| Net makers | 0 seconds | 12 seconds of safe boarding |
| Shipwrights | 30 seconds | 12 seconds of safe boarding |
| Pilots | 60 seconds | 12 seconds of safe boarding |

Board in order, one boat at a time. Each needs an escort within four tiles and no living raider within three tiles of the base. Use the same escort rule as the daytime rescue, with combat allowed. Accumulate safe seconds, pause on contest or absence and keep partial progress. The hero can push a pack off the landing or leave an archer to cover it. Release two beds per departure and make the boat visibly put out to sea.

With uninterrupted cover the boats leave at 12, 42 and 72 seconds after dusk. If the second leaves at 68 seconds, the third starts immediately and can leave at 80. The player still has ten seconds to recover from a last attack.

Resolve the last combat and boarding tick before testing the tide. Hero death, hearth destruction or losing every settler takes precedence. At **90 seconds** freeze the departure count. Fewer than three boats away means defeat with a specific reason. Three away means finish any remaining fight, then win at the first safe dawn. The existing final-night clock can wait for stragglers. That wait grants no extra boarding time.

Use the normal outcome screens. Show **Three families reached safe waters** or **The tide turned · 2 of 3 boats escaped** as appropriate. Explain actual hero, hearth or population losses first. Keep playing enters Day 16 with the town intact and the lighthouse lit. No repeated rescues, charges, rewards or victory prompts. Keep Retry and Return to title consistent with other journeys.

### What the player must be able to read

| Surface | Required information and actions |
|---|---|
| Region preview and Field Guide | Wreck Strand offers the King or an evacuation. Explain guests, gales, escort range, the last rescue day and the commitment deadline. Keep the other four previews unchanged. |
| Local map | One distinct lighthouse silhouette, its state, the next requirement and the deadline. The [existing map](../godot/ui/panels.gd) already has a long coast legend. Use a short objective line and keep the world map shortcut visible. |
| Lighthouse interaction | Use the existing interact action and menu pattern. Show progress, stock beside cost, free beds and the actual blocker on a focusable row. Examples include **Need 2 free beds · 1 free**, **Extend campfire reach** and **Escort left the landing**. |
| World and HUD | Show a broken tower, a repaired light and one warm window per sheltered family. During a crossing draw a small skiff, the escort boundary and progress. When the hero is away, keep the next action legible without covering raid warnings or hunger. |
| Final night | Keep the tide clock, departure count and immediate blocker visible. Examples include **1/3 away · Clear the landing** and **2/3 away · Escort needed**. Show when the next boat can start. Keep hearth danger visible while fighting at the coast. |

Use original pixel art matching the [sprite sheets](sprites.md) and [terrain](terrain.md). Give the lamp a restrained sweep toward the sea. Align the boat to open water and keep it distinct from fishing boats. Stage the three departures so the last empty landing reads as a success. Show every important change without relying on sound or color. Include source assets, import settings and applicable UIDs.

Check keyboard, pointer, letter and shape gamepad prompts. At the light use **E / A / Cross** or click the prompt. Confirm and Back must work without a pointer. Register actual drawn click bounds. Keep menus paused and focus loss or disconnect safe. Use the existing feed for transient news. Avoid a permanent quest panel.

### Implementation boundaries

Start with the shortest complete route from a new coast to one rescued family, including reload. Then finish the three-family economy, the decision and the two endings. Finish the art, input checks and balance pass within this assignment.

| Area | Where to start | Constraint |
|---|---|---|
| Map and arrival | [Salt Coast](../godot/sim/salt_coast.gd), [state](../godot/sim/state.gd) | Pick and save the cell once. Travel into the coast creates a fresh opportunity. Travel out discards local progress under the current one-way rules. Warn about leaving guests in the existing departure confirmation. Retry uses the arrival seed and unlocks. |
| Work and population | [Colony](../godot/sim/colony.gd), [rules](../godot/sim/rules.gd) | Reuse construction, stock checks, jobs and population limits. Keep guests separate from workers and travelers. Validate again on confirmation, including stale menu rows. |
| Clock and combat | [Rules](../godot/sim/rules.gd), [combat](../godot/sim/combat.gd), [movement](../godot/sim/movement.gd) | Advance through `Rules.step` at 30 Hz. Integrate with `_day_waves`, `_schedule` and `_check_outcome`. Preserve the existing hearth route for ordinary raids. Keep the landing target explicit through forecast, spawn, movement and reload. |
| Presentation | [Menus](../godot/ui/menus.gd), [controller](../godot/ui/controller.gd), [feed](../godot/ui/feed.gd), [HUD](../godot/ui/hud.gd), [panels](../godot/ui/panels.gd), [world](../godot/world/world.gd) | Derive the prompt, progress and blocked reason from the same rules as the command. Keep rendering and camera zoom independent of timing and raid placement. |
| Persistence | [Saves](../godot/platform/saves.gd), [clock](../godot/app/clock.gd) | Preserve the current save format if possible. Restore the actual hearth reference. Check both foreground and background saves. Loading an existing victory currently enters endless play. |

Use a small optional coast record, for example `s.beacon`. Keep the cell, number rescued, pending boat with price paid and progress, commitment, departures, current boarding progress and ending as needed. Derive guest occupancy from pending, sheltered and departed families. Use the existing site and building records for repair progress. Store only facts that cannot be reconstructed safely. A reload must preserve which wave and raiders are heading for the light.

Validate region, land, footprint, counts, paid amounts, timers, available beds and legal combinations. Reject impossible states such as four departures, overlapping repairs or a committed crossing with fewer than three rescued families. Preserve ordinary v2 journeys without a beacon record as classic runs. Offer the new route on fresh Salt Coast maps. Preserve settings. Document any necessary compatibility break in the handoff and [release notes](release.md#journey-compatibility).

Keep the implementation specific to this campaign. Leave a shared scenario framework, new currencies, persistent regional settlements, new hero classes and the rest of the roadmap outside Task 1.

### Verification and handback

**Establish the baseline before editing.** On the working tree based on `75625d4` with local wildlife changes, the rules suite passed. The existing headless Salt Coast Ember journey on Large seed 471064 lost on Night 14 at 6,681.9 simulation seconds, RNG `1526162233`. Recheck on the checkout you receive. Preserve the failing case for comparison. Add or adapt a legitimate winning strategy separately and keep the victory assertions.

Follow [verification and release](godot.md#verification-and-release) and [Salt Coast playtesting](playtesting.md#salt-coast). With the repo's Godot console executable in `$godot`, run the relevant checks separately. Import new assets before running them. Prefer headless or minimized execution and isolated test profiles.

```powershell
& $godot --headless --path godot --script res://tests/sim/salt_coast.gd
& $godot --headless --path godot --script res://tests/sim/salt_coast.gd -- --survey
& $godot --headless --path godot --script res://tests/run.gd
& $godot --headless --path godot --script res://tests/journey.gd -- --salt-coast
& $godot --path godot --script res://tests/ui/pointer.gd
```

Extend the tests with a reproducible evacuation route. Document its exact command in [playtesting](playtesting.md). The existing coast journey exercises the King path. Keep each route independently runnable.

| Evidence required | Acceptance check |
|---|---|
| Map survey | Extend the [coast survey](../godot/tests/sim/salt_coast.gd) beyond its default Large map. Check both sizes and clearings for dry access, usable build connections, valid sea, unobstructed salvage and viable raid approaches. Report seed count and failures. |
| Economy | Test gale and calm prices, no usable gale, delayed rescue, overlapping migrants, auto-accept, full beds, empty stock, no builder, escort death, recall and return. Rejected or repeated commands cause no extra spend. |
| Final night | Test ignored ruin, partial rescue, confirmation canceled, commitment just before and at cutoff, each wave's destination, contest and recovery, a last-tick departure, a missed tide and simultaneous lethal damage. Confirm King presence on the classic route and absence on the crossing. |
| Persistence | Compare uninterrupted and reloaded play mid-repair, mid-rescue, after commitment, with a forecast queued, during contested boarding and after victory. Check a previous v2 save, invalid state, altar travel, Retry, Continue and endless play through the next raid. |
| Full journeys | Win both ways through normal inputs on the same seed and hero. Demonstrate a loss and retry. Exercise all three heroes and both sizes across the checks. Compare 1× and 2× at equal simulation ticks. Keep other regions' replays passing. |
| Presentation | Capture the ruin, restoration blocker, full beds, arrival, confirmation, contested landing and both results. Inspect long labels at 100% in 1280 × 720 and 1920 × 1080, Close and Wide. Distinguish scripted input from physical controller and TV testing. |

**Report what changed in play.** Give the seed, hero, starting site, when each family landed, costs, beds, troop posts and final outcome. Compare the two strategies after Day 5. Name a decision that changed where the player built and another that changed who fought at the hearth. Flag stretches spent waiting for weather or dusk. Include test commands, failures, capture paths, save impact and outstanding hardware checks. Keep generated output untracked.

**Stop here for a playtest.** Can a player discover the second ending unaided, explain why a boat stopped, recover from a missed gale and describe a different plan for the next run? If three Forges by the hearth and a few menu clicks can win the evacuation, revisit the landing defense before expanding the concept.

## Tasks 2–6 · Provisional

These are candidates for later assignments. Revisit their order and scope after each playable milestone. The questions below are the reasons to consider each one.

| Task | Possible next experiment | What we want to learn |
|---|---|---|
| 2 · Regional campaigns | Try a Riverlands supply convoy at Three Fords next. Use what works to explore distinct goals for the Valley, Frostmere and Ashlands. | Does each region change the winning plan, or only the scenery? |
| 3 · Settlement specializations | Try mutually exclusive choices at the Day 4 and 9 hearth upgrades. Compare a farmer militia with a Tavern that supplies mercenaries. | Can the same hero win the same scenario with different economies? |
| 4 · Settler histories | Start with one relationship formed through a shared rescue, apprenticeship or battle. Let it affect a later assignment. | Does losing a particular person change a decision? |
| 5 · Returning visitors | Let the Great Boar hunter remember who helped and return with a request or an offer. | Do players recognize the consequences of an earlier choice without needing a journal? |
| 6 · Balance and replayability | Compare matched runs across heroes, regions and routes. Observe fresh players and returning players separately. | Where does one strategy dominate? What makes someone voluntarily start again? |
