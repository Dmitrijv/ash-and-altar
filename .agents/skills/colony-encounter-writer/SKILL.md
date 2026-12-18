---
name: colony-encounter-writer
description: Draft or revise short, branching visitor encounters for Ash & Altar. Use for traveler pitches, migrant dilemmas, resource gambles, and their consequences in the plain-text idea format or as in-game copy.
---

# Colony encounter writer

Write original low-fantasy encounters in which a stranger needs something the settlement can barely spare. Give the player enough evidence to make a wager and a reason to consider a different answer next journey.

## Choose the scope

For brainstorming, skim the visitor ideas in [docs/ideas.txt](../../../docs/ideas.txt) for continuity and avoid repeating their twists. Draw freely on proposed systems such as tavern brawls, impatient migrants, visiting specialists who lend research skills, cart repairs, and winter crossings. Make clear when a pitch depends on a new mechanic.

For playable copy, check [visitor decisions](../../../godot/sim/colony.gd), [resources and jobs](../../../godot/sim/data.gd), and the relevant UI before promising effects. Fit encounters to the [campaign pacing](../../../docs/playtesting.md#campaign-pacing). Preserve existing costs, choices, and outcomes when rewriting. Keep hidden possibilities in design notes and show the player the immediate commitment before they choose.

## Build the dilemma

Open at a specific place under pressure. A wet bowstring at the gate can establish the rain, the state of the watch, and why the guard wants the conversation over.

Give the visitor a concrete request, a claim the player cannot fully verify, and one detail that admits two readings. Decide privately what the visitor stands to gain. Let a settler have a credible reason to disagree.

Price the choice in work as well as goods. Who leaves a post, which haul will be late, or who takes the last bed? Say when the cost falls due. Leave the truth of the bargain uncertain.

For a new idea, sketch two or three distinct outcomes. Usually give acceptance two plausible resolutions and refusal one consequence. Tie the difference to a hidden fact, settlement conditions, or a later choice. Follow the cost through to a visible change by the next relevant shift or night.

Test the choice with full stores and again with hungry workers. If the same answer always wins, change the stakes. Let caution sometimes pay and kindness sometimes cost more than promised. Keep genuine generosity possible. Vary the source of trouble across a batch so every stranger needn't be a thief.

## Voice

Use these works as craft references. Keep the people, dialogue, and events original.

- **Andrzej Sapkowski, *The Last Wish* and *Sword of Destiny*.** Build competing claims around a local grudge or superstition. Let both parties tell the truth about different parts of the same event.
- **Joe Abercrombie, *The Blade Itself* and *The Heroes*.** Give a practiced liar a reasonable excuse. Find dry humor in the gap between a grand promise and the laborer's immediate concern.
- **Cormac McCarthy, *The Road* and *Blood Meridian*.** Choose a few physical details that affect the work. Let the sound of an axle or the weight of wet timber carry the dread.

Keep speech short, tired, and specific. Show guilt through a worker leaving bread by the gate. Cut lore speeches, ornamental description, stock fantasy phrases, and moral verdicts.

## Default idea format

Unless the user requests another format, write plain text with one beat per line, lowercase, headed `-- idea N`. Continue existing numbering for an extension. Put the arrival, pitch, and immediate cost before the possible outcomes. Use "maybe" for alternatives and name the refusal branch explicitly.

Example proposal

```text
  -- idea 7
  a wounded hunter staggers out of the dark woods with a massive beast chasing
  if you open the gates or send fighters out to cover them they might survive 
  beast might smash a wooden gate or cause general damage
  if the beast is killed idle workers haul huge meat and hide piles back
  if you have medicine or priests healing hunter makes them join as exp archer
  leaving them outside is cold and might lower morale or cause a settler to quit
  failing to save hunter might make some people feel bad
```
