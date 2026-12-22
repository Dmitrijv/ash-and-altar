---
name: ash-and-altar-ui
description: Design, critique or implement Ash & Altar's in-game HUD, menus, prompts and icons. Use for visual hierarchy, combat feedback, resource displays, controller navigation and readability on a TV.
---

# Ash & Altar UI

Start with the player's next decision. During a raid, can they see a threat, tell whose health is falling and know whether they can dodge? In Build, can they compare the cost with their stock and see what prevents placement?

## Read the scene

Inspect the relevant code and a representative capture when available. For a critique, tie each finding to a missed cue, obscured action or difficult choice. For a plan, describe the affected states and trade-offs. Keep critique and planning read-only unless the user asks for edits.

When given a reference, identify the detail the player likes and compare it at the same display size. Measure the useful part separately from its surroundings. A larger health fill can fit a smaller HUD if the portrait and frame take less space. Treat positions, palettes and mechanics in the reference as independent choices.

## Give the world room

Decide what needs a permanent place, what matters only when it changes and what can wait for inspection. Keep urgent cues visible while watching the hero. Leave the threat, approach route and placement preview clear. Keep comparisons visible together in Council and Build.

Group items with alignment and spacing. Keep an icon closer to its value than to the next icon. Add backing where terrain competes with text. Reserve the strongest accent or motion for what needs attention now. Reclaim space from repeated labels, borders and padding before shrinking numbers or input glyphs.

Distinguish hero and hearth damage at a glance. Show actual health immediately. A brief trailing mark can show the loss. Keep each ability recognizable through its cooldown and signal readiness even without sound or color. Check whether combat cues shift when Rally appears or a prompt changes width.

For a centered resource column, recenter the group when rows appear or disappear. Preserve row order and align quantities so a change from 9 to 10 leaves icons still. Check zero stock, a negative food trend and full beds. A player should be able to tell how much food is available even while the balance is falling.

## Fit the existing game

Trace [overlay.gd](../../../godot/ui/overlay.gd) to the affected drawing code. [Hud.inventory](../../../godot/ui/hud.gd) also appears in [menu details](../../../godot/ui/panels.gd). Check every caller before changing a shared layout.

Use [Paint](../../../godot/ui/paint.gd) as the starting point for type, palette and button glyphs. Match new icons to the existing pixel grid and judge their silhouettes at the smallest rendered size. Check the final text size since `Paint.text` can shrink to fit before Wide scales the HUD. Keep camera-relative markers separate from the 1280 × 720 interface.

Trace [menu rows](../../../godot/ui/menus.gd) through [controller.gd](../../../godot/ui/controller.gd). Use the command's cost and eligibility checks. A focused row can still be unavailable. Show both the focus marker and the reason, such as a missing worker. Check entry, movement, confirmation and Back without a pointer.

For scaled shortcuts, register the drawn bounds through `action_target`. [Pointer input](../../../godot/input/controls.gd) already arrives in canvas coordinates and the first matching target wins.

## Check the result

After implementation, follow the [Godot checks](../../../docs/godot.md#verification-and-release). Use `res://tests/run.gd` for menu and controller rules, `res://tests/journey.gd` for scripted keyboard and pad play and `res://tests/ui/pointer.gd` for mouse targets. When prompts change, compare keyboard, letter and shape glyphs with the longest relevant label.

Inspect [playtest captures](../../../docs/playtesting.md) in Close and Wide at 1280 × 720. Compare the same state before and after the change. The pointer route's `arrival-close` and `arrival-wide` show the same settlement. Check contrast against bright grass and `ashlands-night` lava. Watch transitions in motion when timing matters. Distinguish scripted checks from [physical controller and TV testing](../../../docs/playtesting.md#physical-controller-check).
