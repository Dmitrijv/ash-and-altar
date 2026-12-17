# Pacing a 15–20 night campaign

**Playable milestone.** New journeys run for 15 nights with the Hollow King in the last wave, then offer endless play. Existing journeys retain their three-night rules. The economic route and paid hearth upgrades below remain ideas for future testing. For now the hearth upgrades automatically on Days 4 and 9. See the [playtest route](playtesting.md#campaign-pacing).

On the same 16 valleys, the first campaign warning came at 6:00. The controlled production test below gave medians of 40 timber, 23 stone and six repeat orders by dusk with immediate reassignment. These are scripted measurements. Player feedback is still needed on the length of the day.

## Original proposal

**Test 6½ minutes of daylight and a 90-second night.** Give players six minutes to feed the settlement, explore and rethink a defense before the first warning. Keep movement, attacks and building placement responsive. Make Night 3 a checkpoint. At 1×, Night 15 ends after **2 hours** and Night 20 after **2 hours 40 minutes**. At 2× those times halve. Scouting before settlement, paused menus and finishing a fight can add time.

Start with a two-day playtest. The risk is spending the extra daylight reassigning workers or waiting for dusk. All proposed timings are hypotheses.

## Why the opening feels rushed

The [first raid warning](../godot/sim/rules.gd) can come **27 seconds** after lighting the hearth, or at 70 seconds without scouts. Victory is possible around **6:15** if the last enemies are dead. [Menus pause play](../godot/app/clock.gd).

I settled the Ember at spawn on the first 16 [valley survey seeds](../godot/tests/sim/valleys.gd) in Godot 4.8 at `fb4759e`. With no further orders, the first meal came at 24 seconds, a traveler was waiting at **26.1–29.1 seconds**, rain started at 30 and the Rain Bell appeared at 36. Ten valleys had Day 1 scouts. In three, the warning was already up when the Bell appeared. Spawn times below exclude the walk to the hearth.

| Event | Current at 1× | First experiment at 1× |
|---|---|---|
| Daylight and night | 1:20 and 0:45 | 6:30 and 1:30 |
| First daylight raid | 62% chance on Day 1 at 0:37–1:01, guaranteed on Day 2 | None through Day 3. From Day 4, try one announced scouting party every 3–4 days around midday |
| Night waves | At dusk and 18 seconds later, 10 seconds of warning | First warning at 6:00, spawns at 6:30 and 7:05. Give the second wave its own 10-second warning |
| [Travelers](../godot/sim/state.gd) | First group sets out at 0:19, then eligible every 43 seconds in daylight, 1–3 people | One worker sets out at 2:00. Then one group of 1–2 every 1–2 days |
| Weather | Rain at 0:30. Rain, storms and snow last 48–72 seconds, clear and cloudy periods 60–84 | Rain at 4:00, Bell around 4:06. Each weather pattern lasts 8–12 minutes |

Start the next traveler interval once the current group has joined or left. This lets a player with full beds defer a decision without another group piling up. Retain manual veteran offers and optional auto-welcome. Defer departures and weather changes during warnings, combat and the first minute after the last enemy falls. Separate deferred events by at least a minute. Keep hunger and danger visible.

## What the evidence supports

**Let players see a plan work.** [Ryan, Rigby and Przybylski](https://selfdeterminationtheory.org/SDT/documents/2006_RyanRigbyPrzybylski_MandE.pdf) linked perceived autonomy and competence with game enjoyment. [Brändle et al.](https://www.nature.com/articles/s41598-025-14628-2) found a preference for intermediate difficulty across three games, with expectations and success also contributing. In a [preregistered tactical game study with 311 players](https://doi.org/10.1098/rsos.220274), changing the difficulty relative to player skill produced no significant difference in enjoyment or engagement. Test whether a player can explain how a tower placement or staffing choice saved the hearth. A target win rate alone misses that.

**Protect time to finish a task.** [Bailey and Konstan](https://www.sciencedirect.com/science/article/abs/pii/S074756320500107X) measured more errors and annoyance from mid-task interruptions than from interruptions between tasks. These were computer tasks, so the transfer to play is a hypothesis. Two practical precedents are [Valve starting recovery after fighting subsides](https://cdn.cloudflare.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf#page=89) and [Against the Storm postponing the next group of newcomers while one waits](https://eremitegames.com/camps-update-2/).

**Give progress different time scales.** [Berridge, Robinson and Aldridge](https://doi.org/10.1016/j.coph.2008.12.014) distinguish wanting, liking and learning. [Schultz](https://pubmed.ncbi.nlm.nih.gov/27069377/) describes dopamine responses to differences between expected and received rewards. Neither gives a reliable interval for “dopamine hits.” Show a load reaching the hearth within seconds, let a surplus fund a player-chosen project over minutes and let a successful defense pay off that investment at night. Ask which moment felt satisfying and why.

## What must change with the clock

**Work and stock.** On seed 471064 the starting stock paid for Farming and its prerequisite, a Plantation, Watchtower, Barracks and Cottage within ten simulation seconds. Extending daylight alone would let two specialists deliver nearly four times the timber needed for the entire research tree, at the cost of 40 repeat orders. The medians below cover one woodcutter and one miner across the 16 valleys, excluding starting stock and initial orders.

| Time in clear daylight | When idle workers got new jobs | Timber delivered | Stone delivered | Repeat orders |
|---|---|---:|---:|---:|
| 1:20 | Immediately | 75 | 32 | 11 |
| 6:30 | Immediately | 270 | 108 | 40 |
| 6:30 | Once a minute | 70 | 48 | 12 |

To repeat this controlled production test, settle at spawn, offset the hero by (−18, 16), assign Nell to timber and Aster to stone. Always pick the nearest available node to the hearth. Research Sustainable living immediately, Farming at 4 seconds and staff the suggested plantation with Finn at 10. Leave Bryn idle. Run [Rules.step](../godot/sim/rules.gd) at 30 Hz, resetting `clock` to 1 before each step with an empty wave queue. Let `elapsed` advance. Defer weather and travelers beyond the sample.

Try **12 timber, 3 stone and 20 food** to start. A Plantation leaves enough for either a Watchtower or Barracks. Keep the first delivery quick, then test smaller loads over several trips per tree or deposit. Aim for 30–45 timber and 20–32 stone per specialist by dusk with at most six repeat orders combined. If later settlements still need constant orders, let a worker finish a small cluster near the selected site before returning idle.

**Food.** Four people exhaust the untouched food reserve in two minutes today. Try meals every 60 seconds and three food per staffed plantation every 30 seconds, up from 24 and 12 seconds respectively. One basic plot still feeds six in clear weather. Measure actual fishing deliveries on both valley layouts and retune catches alongside farming. Test a smaller rain bonus, initially 15% instead of 50%, and sparser thunder during long storms. Check meal healing, starvation, foraging, dawn food and the food forecast together.

**Research.** The [36 projects](../godot/sim/research.gd) total 7:42 of research time, excluding resource delays. The Ember's catalog costs 69 timber, 63 stone, 53 food and one relic. Keep the ten-second path to Farming or Fishing. Aim for three or four completions by Night 1. Tie advanced projects to completed work, such as a first harvest for Sowing. Price later upgrades against troops and construction. Leave useful specializations open after Night 10.

## Give the later nights a purpose

**Nights 1–3** teach defense and recovery. Keep four attackers on Night 1. Reveal the Provision Cart on Day 2, then offer a choice between sending two workers out and keeping production running. Use Night 3 to introduce the Herald. Show progress at dawn and continue playing.

**Nights 4–10** shift attention to expansion. Reveal the Mason's Cart on Day 4 and the Relic Cart on Day 7. Replace the automatic hearth upgrades on Days 2 and 3 with projects players can fund in this stretch. Alternate split approaches and escorted raids with lighter nights. Test 6–12 attackers across both waves. Preview the next major threat at dawn so players can plan their spending.

**Nights 11–20** test what the player built. Today's [endless mode](../godot/sim/combat.gd) repeats the King every night after his Night 3 debut, adds seven health per enemy per day and schedules 46 attackers on Night 15 and 61 on Night 20. Separate campaign length, Herald introduction and boss timing. Start with 12–20 nightly attackers, vary formations and hold base health steady while testing counts. Reserve the King for Night 20.

**Try two victory routes.** Open one supply shipment on each of Days 5, 10 and 15. Deliver food, timber and stone from hearth stock to help neighboring settlements. Price each shipment against a day's measured surplus so it competes with upgrades. Leave missed shipments available. Win at the first safe dawn after surviving at least 15 nights and completing all three shipments, or defeat the King and clear Night 20. Show both goals from settlement. Keep endless play available after either win.

## Order of work and playtest decisions

**First, test the opening.** Change the [timers](../godot/sim/data.gd), [schedule](../godot/sim/rules.gd), [warnings](../godot/sim/combat.gd) and [production](../godot/sim/colony.gd) together. Preserve seeded randomness, 1×/2× and menu pause. Show minutes and seconds on the HUD. Compare the current build against 5:00 and 6:30 daylight on matched seeds, alternating play order. Keep the new variants otherwise identical.

Start with five new and five returning players. Aim for four of five newcomers to secure food and try a defense before the first warning without coaching. Record the first interruption of a plan, repeat orders, idle stretches over a minute and why players use 2×. Prefer the shorter day if both meet the goal and players routinely wait for dusk on the longer one. If both feel rushed, identify the competing task before adding time.

**Then test the campaign.** Play to Night 10 before building out the finale. At each dawn ask what the player wants to do next. If the answer keeps repeating, fix the choices before extending the run. Test both victory routes across all heroes, including recovery from a lost worker, full beds, empty stock and a mid-campaign save break. Record active time, menu time, resource surpluses and voluntary continuation separately.

**Before release**, keep existing journeys on their original schedule and give new journeys a saved campaign version. Round-trip pending waves, research, guests, weather and shipments through [saves](../godot/platform/saves.gd). Update objectives, the field guide and victory text. Keep the three-night journey as a regression check. Add campaign checkpoints to the [replays and journey tests](godot.md#verification-and-release), inspect the [captures](playtesting.md) and check controller and keyboard readability on a TV.
