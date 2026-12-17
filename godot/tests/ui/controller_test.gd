extends RefCounted

const Controller = preload("res://ui/controller.gd")
const Controls = preload("res://input/controls.gd")
const Menus = preload("res://ui/menus.gd")
const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Clock = preload("res://app/clock.gd")
const World = preload("res://world/world.gd")


class Memory:
	var saved := {}
	var settings := Saves.DEFAULTS.duplicate()
	var writable := true
	var closed := false

	func load_settings() -> Dictionary:
		return settings.duplicate()

	func save_settings(value: Dictionary) -> bool:
		settings = value.duplicate()
		return true

	func autosaving() -> bool:
		return false

	func finish_autosave() -> bool:
		return true

	func new_slot() -> int:
		var slot := 1
		while saved.has(slot):
			slot += 1
		return slot

	func save_game(s: Dictionary, _background := false, slot := 1) -> bool:
		if writable:
			saved.erase(slot)
			if s.status != "lost":
				saved[slot] = Saves.encode_run(s)
		return writable

	func load_game(slot := 1) -> Dictionary:
		return Saves.decode_run(saved.get(slot, ""))

	func list_games() -> Array[Dictionary]:
		var games: Array[Dictionary] = []
		for slot: int in saved:
			games.push_front(Saves.summary(load_game(slot), slot, 0))
		return games

	func delete_game(slot: int) -> bool:
		return writable and saved.erase(slot)

	func quit() -> void:
		closed = true


static func run() -> Array:
	var errors := []
	input_test(errors)
	console_test(errors)
	motion(errors)
	cantor(errors)
	journeys(errors)
	placement(errors)
	resource_targets(errors)
	choices(errors)
	traveler(errors)
	veteran(errors)
	bell(errors)
	lose_and_retry(errors)
	return errors


static func actions(ui: Controller, names: Array) -> void:
	for name: String in names:
		ui.action(name)


static func input_test(errors: Array) -> void:
	var ui := Controller.new(Memory.new(), 42)
	var input := Controls.new(ui)
	var diagonal := Controls.stick(1, -1)
	var slow := Controls.stick(0.4, 0)
	if Controls.stick(0.1, -0.15) != Rules.STILL or not (slow.x > 0 and slow.x < 1):
		errors.append("Stick drift or walking strength")
	if absf(diagonal.x * diagonal.x + diagonal.y * diagonal.y - 1) > 0.000001:
		errors.append("Diagonal speed")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_S
	key.pressed = true
	input.handle(key)
	input.handle(key)
	input.poll(0.349)
	if ui.index != 1:
		errors.append("Keyboard tap or duplicate press")
	input.poll(0.001)
	input.poll(0.125)
	if ui.index != 3:
		errors.append("Menu repeat timing")
	key.pressed = false
	input.handle(key)
	var axis := InputEventJoypadMotion.new()
	axis.device = 0
	axis.axis = JOY_AXIS_LEFT_X
	axis.axis_value = 0.54
	input.handle(axis)
	if ui.index != 3:
		errors.append("Analog navigation below threshold")
	axis.axis_value = 0.56
	input.handle(axis)
	if ui.index != 0:
		errors.append("Analog navigation above threshold")
	input.clear()
	ui.start_fresh("warden", 42)
	axis.axis_value = -0.75
	input.handle(axis)
	key.physical_keycode = KEY_W
	key.pressed = true
	input.handle(key)
	if ui.move != {"x": 0.0, "y": -1.0}:
		errors.append("Digital movement should override analog")
	key.pressed = false
	input.handle(key)
	if ui.move.x >= 0:
		errors.append("Analog movement did not resume")
	var button := InputEventJoypadButton.new()
	button.device = 0
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	input.handle(button)
	if ui.panel or not ui.game.hero.dash:
		errors.append("Controller Back must dodge")
	input.disconnected(1)
	if ui.panel:
		errors.append("Inactive controller disconnected")
	input.disconnected(0)
	if ui.panel != "pause" or ui.move != Rules.STILL:
		errors.append("Active disconnect failed to clear and pause")
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	input.handle(key)
	if ui.panel or ui.pad:
		errors.append("Escape failed to resume")
	key.pressed = false
	input.handle(key)
	key.pressed = true
	input.handle(key)
	if ui.panel != "pause":
		errors.append("Escape must pause")


static func _tap(input: Controls, code: Key, unicode := 0) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.unicode = unicode
	for pressed in [true, false]:
		key.pressed = pressed
		input.handle(key)


static func console_test(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var input := Controls.new(ui)
	ui.start_fresh("ember", 471064)
	ui.console_enabled = false
	_tap(input, KEY_F1)
	if ui.panel:
		errors.append("Disabled console opened")
	ui.console_enabled = true
	_tap(input, KEY_F1)
	if ui.panel != "console":
		errors.append("F1 did not open the console")
		return
	_tap(input, KEY_ESCAPE)
	if ui.panel or ui.game.hearth:
		errors.append("Cancelling the console changed the journey")

	ui.action("accept")
	var s := ui.game
	_tap(input, KEY_F1)
	var clock := Clock.new()
	clock.advance(ui, 0.1)
	_tap(input, KEY_E, 101)
	_tap(input, KEY_ENTER)
	if ui.panel != "console" or not ui.error_time or s.clock or s.waves:
		errors.append("Invalid console command should leave the game paused")
	_tap(input, KEY_BACKSPACE)
	for letter: String in ["r", "a", "i", "d"]:
		_tap(input, letter.to_upper().unicode_at(0) as Key, letter.unicode_at(0))
	if ui.command != "raid" or ui.error_time or ui.move != Rules.STILL or s.rally:
		errors.append("Typing leaked a shortcut or failed to edit the command")
	_tap(input, KEY_ENTER)
	if ui.panel or not Rules.raid_imminent(s):
		errors.append("Enter did not start a raid")
		return
	clock.advance(ui, Rules.STEP)
	if s.waves.size() != 3 or s.waves[1].time != Rules.DUSK:
		errors.append("First-tick raid replaced the natural waves")
		return
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed or resumed.waves.size() != 3 or resumed.waves[0] != s.waves[0]:
		errors.append("Queued console raid did not survive a save")
		return
	if not Rules.trigger_raid(resumed) or resumed.waves.size() != 3:
		errors.append("Console stacked a second wave during a warning")
	var scheduled: Array = resumed.waves.slice(1)
	for tick in Rules.RAID_WARNING * 30:
		Rules.step(resumed)
	if resumed.enemies.size() != 3 or resumed.waves != scheduled:
		errors.append("Console raid missed its deadline or changed the campaign")
	resumed.waves.clear()
	resumed.clock = Rules.CYCLE - 1
	if not Rules.trigger_raid(resumed) or resumed.waves:
		errors.append("Console queued a raid across dawn")

	ui.start_fresh("warden", 42)
	var button := InputEventJoypadButton.new()
	for code in [JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_A]:
		button.button_index = code
		for pressed in [true, false]:
			button.pressed = pressed
			input.handle(button)
	if ui.panel != "console" or not ui.error_time or ui.game.waves:
		errors.append("A raid needs a hearth")
	ui.action("back")
	ui.action("accept")
	ui.action("dev_console")
	ui.action("accept")
	if ui.panel or not Rules.raid_imminent(ui.game):
		errors.append("Controller could not run the prefilled raid command")


static func motion(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	ui.start_fresh("ember", 471064)
	var clock := Clock.new()
	var s := ui.game
	ui.move = {"x": 1.0, "y": 0.0}
	var start: float = s.hero.x
	clock.advance(ui, Rules.STEP)
	var after := Saves.encode_run(s)
	var positions := {}
	for i in 8:
		var frame := clock.render_state(s)
		positions[World.camera(frame).x] = true
		if not is_equal_approx(frame.hero.x, lerpf(start, s.hero.x, i / 8.0)):
			errors.append("Hero did not interpolate at 240 Hz")
			break
		if i < 7:
			clock.advance(ui, 1.0 / 240)
	if positions.size() < 3 or Saves.encode_run(s) != after:
		errors.append("The camera should move between ticks without changing the saved run")
	ui.action("accept")
	if not s.hearth or clock.render_state(s).hero.x != s.hero.x:
		errors.append("Lighting the hearth must snap to the new hero position")
	ui.speed = 2
	clock.advance(ui, 0.05)
	var view := clock.render_state(s)
	if not is_equal_approx(s.hero.x - view.hero.x, 88 * Rules.STEP / 8):
		errors.append("Catch-up should interpolate only the last tick")
	ui.pause()
	clock.advance(ui, 0.1)
	if clock.render_state(s).hero.x != s.hero.x:
		errors.append("Pausing should clear motion history")

	var rower: Dictionary = s.people[0]
	clock._remember(s)
	rower.voyage = [0]
	rower.x -= Rules.TILE
	if clock.render_state(s).people[0].x != rower.x:
		errors.append("Boarding must place the boat at the dock immediately")
	clock._remember(s)
	rower.erase("voyage")
	rower.x += Rules.TILE
	if clock.render_state(s).people[0].x != rower.x:
		errors.append("Landing must place the settler on shore immediately")

	var first := Rules.actor("wolf", {"x": 10, "y": 12}, 43)
	var second := Rules.actor("wolf", {"x": 18, "y": 12}, 43)
	s.enemies = [first, second]
	clock._remember(s)
	clock.remainder = Rules.STEP / 2
	second.x += 8
	s.enemies = [second, first.duplicate()]
	view = clock.render_state(s)
	if view.enemies[0].x != 22 or view.enemies[1].x != 10 or second.x != 26:
		errors.append("Deaths and reinforcements must preserve each surviving raider's motion")


static func cantor(errors: Array) -> void:
	for pad in [false, true]:
		var ui := Controller.new(Memory.new(), 471064)
		var input := Controls.new(ui)
		var keys := [KEY_ENTER, KEY_D, KEY_D, KEY_ENTER]
		if pad:
			keys = [JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A]
		for code: int in keys:
			var event: Variant = InputEventJoypadButton.new() if pad else InputEventKey.new()
			if pad:
				event.device = 0
				event.button_index = code
			else:
				event.physical_keycode = code
			for pressed in [true, false]:
				event.pressed = pressed
				input.handle(event)
		if ui.pad != pad or not ui.game or ui.game.hero.kind != "cantor":
			errors.append("Select the Cantor with keyboard or gamepad")
			return
		actions(ui, ["accept", "council", "left", "accept", "build"])
		var initial := ["tower", "barracks", "house", "shrine", "chapel"] + Rules.COMMON_ALTARS
		if ui.panel != "build" or ui.rows.map(func(row): return row.kind) != initial:
			errors.append("Only starter buildings should appear while Call to arms is in progress")
			return
		ui.action("back")
		ui.game.stock.stone = 4
		for tick in Rules.research_time(ui.game, 0) * 30:
			Rules.step(ui.game)
		actions(ui, ["build", "up", "up", "up", "accept", "accept"])
		if ui.panel or not Rules.hero_altar(ui.game):
			errors.append("Research and place the Bell Altar")
			return
		var stock: Dictionary = ui.game.stock.duplicate()
		if Rules.build(ui.game, "hall", Rules.suggested_site(ui.game)) != "Bell Altar already built" or ui.game.stock != stock:
			errors.append("Duplicate Bell Altar must be rejected before payment")
	for hero: String in ["warden", "ember"]:
		if Rules.locked(Rules.create_game(42, hero), "hall") != "Unavailable to this hero":
			errors.append("Bell Altar must be exclusive to the Cantor")


static func journeys(errors: Array) -> void:
	var memory := Memory.new()
	memory.settings.shapes = false
	var ui := Controller.new(memory, 42)
	if ui.rows.map(func(row): return row.name) != ["New Journey", "Load Journey", "Settings", "Quit"]:
		errors.append("Fresh title choices")
	actions(ui, ["down", "accept", "build", "accept"])
	if ui.panel != "journeys" or ui.rows or ui.game:
		errors.append("Empty journey list")
	actions(ui, ["back", "up", "accept", "accept"])
	ui.to_title()
	actions(ui, ["down", "accept", "right", "accept"])
	ui.to_title()
	actions(ui, ["down", "down", "accept", "down", "build"])
	if ui.panel != "delete" or ui.rows[ui.index].name != "Cancel":
		errors.append("Delete defaults to Cancel")
		return
	actions(ui, ["accept", "build", "back"])
	if ui.panel != "journeys" or ui.index != 1 or ui.rows.size() != 2:
		errors.append("Cancelling deletion should preserve both journeys and focus")
	ui.action("accept")
	if not ui.game or ui.game.hero.kind != "warden":
		errors.append("Load the older journey in the same valley")
		return
	ui.to_title()
	actions(ui, ["down", "down", "accept", "down", "build", "down"])
	memory.writable = false
	ui.action("accept")
	if ui.panel != "delete" or not ui.error_time or memory.saved.size() != 2:
		errors.append("A failed deletion should keep both journeys")
	memory.writable = true
	ui.action("accept")
	if ui.panel != "journeys" or ui.index or ui.rows.size() != 1 or ui.rows[0].hero != "warden" or ui.options.shapes:
		errors.append("Delete only the selected journey and preserve settings")
	actions(ui, ["accept", "accept"])
	memory.writable = false
	ui.pause()
	ui.to_title()
	if ui.panel != "discard" or ui.index != 0:
		errors.append("Failed save default")
	ui.action("accept")
	if ui.panel or not ui.game.hearth:
		errors.append("Failed save did not preserve the game")
	ui.quit()
	if ui.panel != "discard" or memory.closed:
		errors.append("Quit ignored save failure")
	actions(ui, ["down", "accept"])
	if not memory.closed:
		errors.append("Explicit discard should quit")


static func placement(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	ui.start(Rules.create_game(100001, "warden", Rules.LEGACY_SIZE))
	var s := ui.game
	s.hero.x = 108
	s.hero.y = 60
	s.hero.dash = 0.12
	ui.action("accept")
	if s.hero.x != 90 or s.hero.y != 76 or s.hero.dash != 0:
		errors.append("Hearth interaction offset or dash")
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	var before: Dictionary = s.stock.duplicate()
	actions(ui, ["build", "accept"])
	if ui.panel != "place" or ui.cursor.x != 180 or ui.cursor.y != 252:
		errors.append("Initial plantation site")
	for i in 16:
		ui.action("up")
	if ui.cursor.y != 12:
		errors.append("Site left valley")
	var input := Controls.new(ui)
	var motion := InputEventMouseMotion.new()
	ui.camera = Vector2(24, 48)
	motion.position = Vector2(60, 36)
	input.handle(motion)
	if ui.cursor.x != 84 or ui.cursor.y != 84 or ui.panel != "place":
		errors.append("Wide preview must follow mouse movement")
	ui.options.wide = false
	motion.position = Vector2(72, 72)
	input.handle(motion)
	if ui.cursor.x != 60 or ui.cursor.y != 84 or ui.panel != "place":
		errors.append("Close preview must follow mouse movement")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(-1, 0)
	input.handle(click)
	if ui.cursor.x != 60 or ui.cursor.y != 84:
		errors.append("Letterbox click changed site")
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = Vector2(72, 72)
	input.handle(click)
	if ui.panel != "build" or s.stock != before:
		errors.append("Backing out of placement charged resources")


static func resource_targets(errors: Array) -> void:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	s.hearth.saplings = {"berries": 3}
	var left := Rules.suggested_site(s)
	var right := {"x": left.x + Rules.TILE, "y": left.y}
	if Rules.plant(s, "berries", left) or Rules.plant(s, "berries", right):
		errors.append("Could not plant two adjacent bushes")
		return
	var first: Dictionary = s.map.nodes[-2]
	var second: Dictionary = s.map.nodes[-1]
	s.hero.x = left.x + Rules.TILE * 0.5
	s.hero.y = left.y
	s.elapsed = second.ripeAt
	Rules.ripen_plants(s)
	if not is_same(Menus.nearby(s).get("target"), second) or Rules.assign(s, second):
		errors.append("Equal-distance prompt should prefer the last bush")
		return
	if Rules.uproot(s, first) or Rules.plant(s, "berries", left):
		errors.append("Could not replace the first bush")
		return
	if not is_same(Menus.nearby(s).get("target"), s.map.nodes.back()) or not Rules.site_error(s, left, "tower"):
		errors.append("Replanted bush should win the tie and block construction")
	if not is_same(Rules.employed_at(s, s.people[0]), second):
		errors.append("Replanting shifted a worker to the wrong bush")


static func choices(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	ui.start_fresh("warden", 42)
	ui.action("accept")
	var s := ui.game
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	ui.action("accept")
	if ui.panel != "altar" or ui.rows[ui.index].name != "Leave in peace":
		errors.append("Altar default")
	ui.action("accept")
	if s.people.size() != 4:
		errors.append("Altar refusal took a settler")
	actions(ui, ["accept", "down", "accept", "accept"])
	if s.people.size() != 3 or not s.sacrificed or ui.panel or "silent" not in ui.error_text:
		errors.append("Altar must be single-use")
	s.stock.wood = 0
	actions(ui, ["build", "down", "accept"])
	if ui.panel != "build" or ui.index != 1 or not ui.error_time or s.buildings.size() != 1:
		errors.append("Blocked construction must remain focusable")
	for p: Dictionary in s.people:
		Rules.assign(s, Rules.find_work(s, "wood"))
	actions(ui, ["back", "council", "down", "down", "accept"])
	if ui.panel != "council" or ui.error_text != "No idle settlers":
		errors.append("Insufficient workers")
	ui.options.hints = false
	s.people[0].hunger = Rules.MEAL
	if not Menus.objective(s).begins_with("Hungry"):
		errors.append("Hunger warning")
	s.people[0].hunger = 0
	var objective := Menus.objective(s)
	Rules.spawn_raid(s, 1)
	if Menus.objective(s) != objective or Rules.within_sight_range(s, s.enemies[0]):
		errors.append("Distant daylight scouts should not trigger a HUD alert")


static func traveler(errors: Array) -> void:
	var memory := Memory.new()
	var ui := Controller.new(memory)
	ui.start_fresh("ember", 471064)
	ui.action("accept")
	var s := ui.game
	ui.action("visitor")
	if ui.panel:
		errors.append("Empty hearth opened a traveler menu")
	for i in (Rules.FIRST_VISITOR + 20) * 30:
		Rules.step(s)
		if Rules.waiting(s):
			break
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	Controls.new(ui).handle(key)
	if ui.panel != "visitor" or ui.rows.back().action != "toggle_welcome" or ui.rows.back().value != "Off":
		errors.append("Ordinary traveler choices")
	if ui.rows[2].get("value") != "Leaving in 8:00":
		errors.append("Show the full wait beside Decide later")
	actions(ui, ["down", "down", "accept", "speed", "pause"])
	ui = Controller.new(memory)
	ui.action("accept")
	if ui.speed != 1 or not Rules.waiting(ui.game):
		errors.append("Deferred visitor or speed after reload")
	Rules.add_settler(ui.game, ui.game.hearth)
	Rules.add_settler(ui.game, ui.game.hearth)
	ui.action("council")
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	Controls.new(ui).handle(wheel)
	if ui.rows[ui.index].action != "visitor":
		errors.append("Scroll to deferred traveler")
	if ui.rows[ui.index].get("value") != "Leaving in 8:00":
		errors.append("Show the same wait in Work after deferring and reloading")
	actions(ui, ["accept", "accept"])
	if ui.panel != "visitor" or not ui.error_text.begins_with("No beds"):
		errors.append("Full beds or Work access to deferred traveler")
	actions(ui, ["down", "accept"])
	if ui.panel or ui.game.visitors:
		errors.append("Refusing visitor")
	actions(ui, ["council", "up", "accept"])
	if not ui.game.autoWelcome or ui.rows[ui.index].value != "On":
		errors.append("Enable auto-accept in Work with no travelers waiting")
	ui.action("accept")
	if ui.game.autoWelcome or ui.rows[ui.index].value != "Off":
		errors.append("Disable auto-accept in Work")


static func veteran(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	ui.start(Rules.create_game(100071, "ember", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false))
	ui.action("accept")
	var s := ui.game
	for tick in 960:
		Rules.step(s)
	var worker: Dictionary = s.visitors[0]
	s.hero.x = worker.x
	s.hero.y = worker.y
	ui.action("accept")
	if ui.panel != "visitor" or ui.guests[ui.tab] != worker:
		errors.append("Walk up to the individual traveler")
		return
	actions(ui, ["build", "up"])
	if ui.rows[ui.index].action != "enlist" or ui.rows[ui.index].issue:
		errors.append("Cycle to an eligible veteran without a Barracks")
		return
	ui.action("back")
	s.stock.food = 2
	ui.action("visitor")
	actions(ui, ["up", "accept"])
	if ui.panel != "visitor" or ui.index != 3 or ui.error_text != "Need 1 more food":
		errors.append("Enlistment must be last and show its requirements")
		return
	actions(ui, ["up", "accept"])
	if ui.panel or s.visitors.size() != 2:
		errors.append("Deferring the veteran")
		return
	s.stock.food = 20
	actions(ui, ["council", "up", "accept", "up", "accept"])
	if ui.panel or s.visitors != [worker] or s.people.back().kind != "guard" or s.stock.food != 17:
		errors.append("Enlist a waiting veteran from Work")


static func bell(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	ui.start_fresh("warden", 42)
	ui.action("accept")
	var s := ui.game
	for tick in (Rules.FIRST_RAIN + 10) * 30:
		Rules.step(s)
	if not s.map.get("bell"):
		errors.append("Rain Bell missing after first rain")
		return
	s.hero.x = s.map.bell.x
	s.hero.y = s.map.bell.y
	actions(ui, ["accept", "down", "accept"])
	if ui.panel != "bell" or ui.error_text != "Need 1 delivered relic":
		errors.append("Rain Bell must require a delivered relic")
		return
	ui.action("back")
	s.stock.relic = 1
	actions(ui, ["accept", "accept"])
	if ui.panel or s.stock.relic != 1 or s.map.bell.status != "available":
		errors.append("Rain Bell must default to leaving")
	actions(ui, ["accept", "down", "accept", "accept"])
	if ui.panel != "bell" or ui.rows.size() != 1 or s.stock.relic or s.map.bell.status != "armed":
		errors.append("Rain Bell must take only one offering")


static func lose_and_retry(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var previous := Rules.create_game(471064, "warden", Rules.VALLEY_SIZE, 2)
	var loaded := Saves.decode_run(Saves.encode_run(previous))
	if not loaded or loaded.map != previous.map:
		errors.append("Reload changed an unversioned 120 × 80 valley")
		return
	ui.start(loaded)
	ui.open("lost")
	ui.action("accept")
	if ui.game.map != previous.map or ui.game.hero.x != Rules.START.x:
		errors.append("Retry replaced a pre-clearings valley")

	var legacy := Rules.create_game(42, "warden", Rules.LEGACY_SIZE)
	ui.start(legacy)
	ui.action("accept")
	legacy.hero.hp = 0
	Rules.step(legacy)
	ui.open("lost")
	ui.action("accept")
	if ui.game.map != legacy.map or ui.game.hero.x != Rules.LEGACY_START.x or ui.game.hearth:
		errors.append("Retry replaced an older valley")

	ui.start_fresh("ember", 471064)
	var opening: Dictionary = ui.game.map.duplicate(true)
	for reason: String in ["hero", "hearth", "people"]:
		ui.action("accept")
		if reason == "people":
			ui.game.people.clear()
		else:
			ui.game[reason].hp = 0
		Rules.step(ui.game)
		if ui.game.status != "lost":
			errors.append("Expected loss of " + reason)
			break
		ui.open("lost")
		ui.action("accept")
		if ui.panel or ui.game.seed != 471064 or ui.game.hero.kind != "ember" or ui.game.hearth or ui.game.map != opening:
			errors.append("Same-valley retry after loss of " + reason)
	ui.action("accept")
	ui.game.hero.hp = 0
	Rules.step(ui.game)
	ui.open("lost")
	actions(ui, ["down", "accept"])
	if ui.panel != "title" or ui.journeys.size() != 1 or ui.journeys[0].seed != 42:
		errors.append("Defeat should close only the active journey")
	actions(ui, ["up", "accept"])
	if not ui.platform.closed:
		errors.append("Quit from title")
