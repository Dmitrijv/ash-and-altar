extends RefCounted

const Controller = preload("res://ui/controller.gd")
const Controls = preload("res://input/controls.gd")
const Menus = preload("res://ui/menus.gd")
const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Clock = preload("res://app/clock.gd")
const World = preload("res://world/world.gd")
const Hud = preload("res://ui/hud.gd")
const Feed = preload("res://ui/feed.gd")
const Paint = preload("res://ui/paint.gd")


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
	errors.append_array(zoom_input())
	attack_input(errors)
	rally_input(errors)
	console_test(errors)
	raid_sizes(errors)
	migrant_sizes(errors)
	free_build_test(errors)
	motion(errors)
	cantor(errors)
	journeys(errors)
	placement(errors)
	resource_targets(errors)
	gather_input(errors)
	menu_sounds(errors)
	choices(errors)
	hud(errors)
	food_news(errors)
	traveler(errors)
	veteran(errors)
	lose_and_retry(errors)
	return errors


static func actions(ui: Controller, names: Array) -> void:
	for name: String in names:
		ui.action(name)


static func hud(errors: Array) -> void:
	if Hud.sky_frame(0) != 0 or Hud.sky_frame(Rules.DUSK / 2.0) != 64 or Hud.sky_frame(Rules.DUSK) != 128 \
			or Hud.sky_frame((Rules.DUSK + Rules.CYCLE) / 2.0) != 192 or Hud.sky_frame(Rules.CYCLE) != 0:
		errors.append("The sky clock must rotate through a full arc in each phase")
	var night_seconds := Rules.CYCLE - Rules.DUSK
	if Hud.sky_frame(Rules.DUSK / 256.0) != 0.5 or Hud.sky_frame(Rules.CYCLE - night_seconds / 256.0) != 255.5:
		errors.append("The sky clock must blend between frames, including the last frame before dawn")

	var ui := Controller.new(Memory.new())
	ui.start_fresh("ember", 471064)
	ui.action("accept")
	ui.options.hints = false
	var s := ui.game
	s.stock = {"wood": 9, "stone": 0, "food": 0.5, "relic": 2, "cart": 0}
	if Hud.stock(s) != ["wood", "relic"]:
		errors.append("Only spendable stock belongs in the resource column")
	s.stock.cart = 3
	if Hud.side_items(s) != {"wood": "9", "relic": "2", "cart": "3"}:
		errors.append("Count spare carts with the other nonzero resources")
	s.stock.cart = 0
	var canvas := Paint.new()
	canvas.ui = ui
	var feed := Feed.new()
	if s.news or s.messageTime or "settle" not in s.sounds:
		errors.append("Lighting the hearth should play its cue without a notification on screen or reload")
	if Fixtures.build(s, "tower", Rules.suggested_site(s, "tower")):
		errors.append("Could not build the HUD test tower")
	Rules.post_news(s, "Timber", "wood", 2)
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.news.size() != 1 or saved.news[0].text != "Watchtower built":
		errors.append("Continue must only restore the last active announcement")
	feed.update(canvas, 0, false)
	if s.news or feed.rows.map(func(row): return row.title) != ["Watchtower built", "Out of food"]:
		errors.append("Keep construction and shortages without routine settlement or delivery notices")
	elif feed.rows[0].icon != "hammer":
		errors.append("Completed construction must show a hammer")
	Rules.announce(s, "Toolcraft learned", "research")
	feed.update(canvas, 0, false)
	feed.update(canvas, Feed.DURATION - 1, false)
	Rules.announce(s, "Toolcraft learned", "research")
	feed.update(canvas, 0, false)
	feed.update(canvas, 2, false)
	if feed.rows.size() != 2 or feed.rows[1].accent != "×2":
		errors.append("Repeated announcements must refresh a single row")
	for i in 12:
		Rules.announce(s, "Arrival %d" % i, "arrival")
	feed.update(canvas, 0, false)
	if feed.rows.size() != Feed.MAX_ROWS or feed.rows[0].title != "Out of food" or feed.rows.back().title != "Arrival 11":
		errors.append("A burst of news displaced an active warning or the newest event")
	s.stock.food = 2.0
	feed.update(canvas, Feed.DURATION, false)
	if feed.rows or Hud.stock(s) != ["wood", "food", "relic"]:
		errors.append("Restocking must clear the warning and restore resource order")
	s.sounds.clear()
	actions(ui, ["power", "power"])
	if not s.hero.power or s.sounds != ["power"] or s.news or ui.error_time:
		errors.append("Casting twice should play one power sound and leave the feed clear")
	ui.options.hints = true
	feed.update(canvas, 0, false)
	if feed.rows.size() != 1 or feed.rows[0].key != "objective":
		errors.append("Guidance should offer a first-day goal during quiet play")
	Rules.announce(s, "Barracks built", "build")
	feed.update(canvas, 1, true)
	feed.update(canvas, 1, true)
	if feed.rows.size() != 1 or feed.rows[0].title != "Raiders in sight":
		errors.append("Combat should replace routine confirmations and guidance with a single raid alert")
	s.hearth.hit = 0.1
	feed.update(canvas, 0, true)
	if feed.rows.size() != 1 or feed.rows[0].key != "hearth":
		errors.append("A hearth attack supersedes the generic raid alert")
	s.hearth.hit = 0.0
	feed.update(canvas, Feed.DURATION, false)
	if feed.rows:
		errors.append("Combat ending should not repeat the same guidance")
	Rules._start_day(s)
	feed.update(canvas, 0, false)
	if feed.rows.size() != 1 or feed.rows[0].title != "Provision Cart on map":
		errors.append("Dawn should surface new landmarks without repeating the clock")
	Rules._start_day(s)
	feed.update(canvas, Feed.DURATION, false)
	if feed.rows:
		errors.append("Routine dawn and first-day guidance should stay quiet on day three")
	canvas.free()


static func food_news(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	ui.start_fresh("ember", 42)
	ui.action("accept")
	ui.options.hints = false
	var s := ui.game
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	var bush: Dictionary = Rules.find_work(s, "berries")
	var expected: float = s.stock.food + bush.amount + Rules.harvest(s)
	if Fixtures.build(s, "farm", Rules.suggested_site(s)):
		errors.append("Could not build a farm")
		return
	var plot: Dictionary = s.buildings.back()
	if Rules.assign(s, plot) or Rules.assign(s, bush):
		errors.append("Could not start farming and foraging")
		return
	var farmer: Dictionary = Rules.worker(s, plot)
	farmer.work = Rules.HARVEST_TIME / 2

	s.news.clear()
	var canvas := Paint.new()
	canvas.ui = ui
	var feed := Feed.new()
	for tick in 600:
		Rules.step(s)
		feed.update(canvas, Rules.STEP, false)
		if feed.rows:
			errors.append("Harvests and foraging should update stock silently")
			break
	if s.stock.food != expected:
		errors.append("Harvests and foraged food must still reach stock")
	canvas.free()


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


static func zoom_input() -> Array:
	var errors := []
	var memory := Memory.new()
	var ui := Controller.new(memory)
	var input := Controls.new(ui)
	_tap(input, KEY_MINUS)
	if ui.options.zoom != 100:
		errors.append("Title keys changed world zoom")
	ui.start_fresh("warden", 471064)
	_tap(input, KEY_MINUS)
	_tap(input, KEY_MINUS)
	if ui.world_scale() != 1.0 or memory.settings.zoom != 90:
		errors.append("Zoom should save immediately and start from the displayed scale")
	ui.advance_zoom(Controller.ZOOM_DURATION / 2)
	if not is_equal_approx(ui.world_scale(), 0.95):
		errors.append("Scouting zoom skipped the intermediate view")
	ui.advance_zoom(Controller.ZOOM_DURATION / 2)
	if ui.world_scale() != 0.9 or memory.settings.zoom != 90:
		errors.append("Zoom out must stop at 90% while scouting")
	for key in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_KP_ADD, KEY_EQUAL]:
		_tap(input, key)
	if ui.options.zoom != 200:
		errors.append("Zoom in must stop at 200%")
	ui.advance_zoom(Controller.ZOOM_DURATION / 2)
	var scale := ui.world_scale()
	_tap(input, KEY_KP_SUBTRACT)
	if scale <= 0.9 or scale >= 2.0 or ui.world_scale() != scale:
		errors.append("Changing zoom mid-transition jumped to a preset")
	ui.advance_zoom(Controller.ZOOM_DURATION)
	if ui.world_scale() != 1.5:
		errors.append("Interrupted zoom did not settle on the latest level")
	if ui.options.zoom != 150 or Controller.new(memory).options.zoom != 150:
		errors.append("Keyboard zoom did not survive a fresh controller")
	var minus := InputEventKey.new()
	minus.keycode = KEY_MINUS
	minus.physical_keycode = KEY_SLASH
	for pressed in [true, false]:
		minus.pressed = pressed
		input.handle(minus)
	if ui.options.zoom != 125:
		errors.append("Zoom out missed the minus key on an alternate layout")
	_tap(input, KEY_PLUS)
	ui.action("accept")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	var shoulder := InputEventJoypadButton.new()
	trigger.axis_value = 1.0
	input.handle(trigger)
	for button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		shoulder.button_index = button
		for pressed in [true, false]:
			shoulder.pressed = pressed
			input.handle(shoulder)
		if ui.panel or ui.options.zoom != (125 if button == JOY_BUTTON_LEFT_SHOULDER else 150):
			errors.append("LT + shoulder changed panels or zoomed the wrong way")
	trigger.axis_value = 0.0
	input.handle(trigger)
	if ui.panel or ui.error_time or memory.settings.zoom != 150:
		errors.append("Releasing a zoom chord must only change the view")
	ui.action("pause")
	_tap(input, KEY_MINUS)
	if ui.panel != "pause" or ui.options.zoom != 150:
		errors.append("Zoom shortcuts leaked through pause")
	return errors


static func attack_input(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var input := Controls.new(ui)
	var clock := Clock.new()
	ui.start_fresh("warden", 42)
	_tap(input, KEY_J)
	ui.action("accept")
	var s := ui.game
	# Keep the right wolf closest through the first shove and the buffered tap.
	var left := Rules.actor("wolf", {"x": s.hero.x - 36, "y": s.hero.y}, 80)
	var right := Rules.actor("wolf", {"x": s.hero.x + 17, "y": s.hero.y}, 80)
	s.enemies = [left, right]
	clock.advance(ui, Rules.STEP)
	if s.hero.cooldown or right.hp != 80:
		errors.append("An attack before settlement carried into play")
	_tap(input, KEY_J)
	clock.advance(ui, Rules.STEP * 2)
	if right.hp != 64 or left.hp != 80:
		errors.append("A quick stationary tap must aim at the nearest foe once")
	s.hero.cooldown = 0.1
	_tap(input, KEY_J)
	clock.advance(ui, 0.1)
	if right.hp != 48:
		errors.append("A tap just before recovery should fire on the first available tick")
	var axis := InputEventJoypadMotion.new()
	axis.device = 0
	axis.axis = JOY_AXIS_RIGHT_X
	axis.axis_value = -0.8
	input.handle(axis)
	if ui.move != Rules.STILL or ui.aim_stick != Vector2.LEFT:
		errors.append("Right stick should aim without walking")
	axis.axis = JOY_AXIS_LEFT_X
	axis.axis_value = 0.32
	input.handle(axis)
	axis.axis = JOY_AXIS_TRIGGER_RIGHT
	axis.axis_value = 1.0
	input.handle(axis)
	s.hero.cooldown = 0
	for i in 6:
		clock.advance(ui, 0.1)
	if left.hp != 80 or not s.hero.has("drawTime") or s.hero.facing != -1:
		errors.append("RT should charge while walking away without attacking")
	axis.axis_value = 0.0
	input.handle(axis)
	clock.advance(ui, Rules.STEP)
	if left.hp != 48 or right.hp != 48 or s.rally or ui.attack_source:
		errors.append("Release should swing toward the right stick without rallying")
	s.hero.cooldown = 0
	axis.axis_value = 1.0
	input.handle(axis)
	clock.advance(ui, 0.1)
	input.disconnected(0)
	if ui.panel != "pause" or ui.attack_source or s.hero.has("drawTime") or ui.aim_stick:
		errors.append("Disconnect should clear a held attack and aim")
	ui.action("back")
	axis.axis_value = 0.0
	input.handle(axis)
	clock.advance(ui, Rules.STEP)
	if s.hero.cooldown:
		errors.append("Release after resuming fired a cancelled attack")


static func rally_input(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var input := Controls.new(ui)
	ui.start_fresh("warden", 42)
	_tap(input, KEY_R)
	if ui.error_text != "Light the hearth first":
		errors.append("Rally before settlement")
	ui.action("accept")
	_tap(input, KEY_R)
	if ui.error_text != "Train or enlist soldiers first":
		errors.append("Rally with no soldiers")
	var s := ui.game
	s.stock.stone = 8
	s.stock.wood = 24
	Fixtures.build(s, "barracks", Rules.suggested_site(s, "barracks"))
	Fixtures.build(s, "tower", Rules.suggested_site(s, "tower"))
	var tower: Dictionary = s.buildings.back()
	s.hero.x = tower.x
	s.hero.y = tower.y
	if Rules.train(s, "guard") or Rules.post_troop(s, tower, s.people[0]) or Rules.train(s, "guard"):
		errors.append("Rally input setup")
		return

	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.pressed = true
	input.handle(key)
	input.poll(Controller.RALLY_HOLD - 0.01)
	if s.rally or s.rallyAll:
		errors.append("A pending press changed orders")
	key.pressed = false
	input.handle(key)
	if not s.rally or Rules.rallied(s, s.people[0]) or not Rules.rallied(s, s.people[1]):
		errors.append("Tapping R should rally only free troops")

	ui.speed = 2
	var trigger := InputEventJoypadButton.new()
	trigger.button_index = JOY_BUTTON_LEFT_STICK
	trigger.device = 0
	trigger.pressed = true
	input.handle(trigger)
	input.poll(0.2)
	input.handle(trigger)
	if s.rallyAll or not s.rally:
		errors.append("Double speed changed the hold threshold")
	input.poll(0.16)
	input.handle(key)
	if not s.rallyAll or not Rules.rallied(s, s.people[0]):
		errors.append("A repeated press or another key release interrupted the hold")
	input.poll(0.5)
	trigger.pressed = false
	input.handle(trigger)
	if not s.rallyAll or not s.rally or ui.cues.count("rally") != 1:
		errors.append("Holding L3 should rally everyone once and stay active on release")
	_tap(input, KEY_R)
	if not s.rallyAll or not s.rally:
		errors.append("A tap during a full rally changed the previous orders")
	ui.persist()
	ui.load_journey(ui.slot)
	s = ui.game
	if not s.rallyAll or not s.rally or s.people[0].post != tower.id:
		errors.append("Loading lost the full rally or the previous orders")

	key.pressed = true
	input.handle(key)
	input.poll(Controller.RALLY_HOLD - 0.01)
	_tap(input, KEY_M)
	_tap(input, KEY_M)
	key.pressed = false
	input.handle(key)
	if ui.panel or not s.rallyAll or not s.rally or ui.rally_source:
		errors.append("A menu should cancel only the pending press")
	key.pressed = true
	input.handle(key)
	input.poll(Controller.RALLY_HOLD)
	input.poll(0.5)
	key.pressed = false
	input.handle(key)
	if s.rallyAll or not s.rally or Rules.rallied(s, s.people[0]) or not Rules.rallied(s, s.people[1]):
		errors.append("The second hold should restore posts and keep the earlier tap")
	key.pressed = true
	input.handle(key)
	input.clear()
	key.pressed = false
	input.handle(key)
	if not s.rally or ui.rally_source:
		errors.append("Losing focus during a tap changed orders")
	trigger.pressed = true
	input.handle(trigger)
	input.poll(Controller.RALLY_HOLD)
	input.disconnected(0)
	if ui.panel != "pause" or not s.rallyAll or not s.rally:
		errors.append("Disconnect should pause without changing a completed rally")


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
	actions(ui, ["build", "build", "accept"])
	if ui.command != "build" or ui.panel != "console" or not ui.error_time or ui.free_build or ui.game.tech:
		errors.append("Free build needs a hearth")
	actions(ui, ["build", "accept"])
	if ui.command != "wave" or ui.panel != "console" or not ui.error_time or ui.game.enemies:
		errors.append("An immediate wave needs a hearth")
	actions(ui, ["build", "accept"])
	if ui.command != "migrants" or ui.panel != "console" or not ui.error_time or ui.game.visitors:
		errors.append("Migrants need a hearth")
	ui.action("back")
	ui.action("accept")
	ui.action("dev_console")
	ui.action("accept")
	if ui.panel or not Rules.raid_imminent(ui.game):
		errors.append("Controller could not run the prefilled raid command")
	var queued: Array = ui.game.waves.duplicate(true)
	actions(ui, ["dev_console", "build", "build", "build", "accept"])
	if ui.panel or ui.game.clock or ui.game.enemies.size() != 3 or ui.game.waves != queued:
		errors.append("Immediate wave should spawn without advancing time or replacing a pending raid")

	ui.start_fresh("warden", 471064)
	ui.action("accept")
	ui.game.clock = Rules.DUSK
	ui.game.waves = [{"time": Rules.DUSK + 5, "count": 3}]
	ui.action("dev_console")
	ui.action("build")
	ui.action("accept")
	if ui.panel or not Rules.Boar.active(ui.game) or Rules.waiting(ui.game) or not Rules.raid_imminent(ui.game):
		errors.append("Could not switch from raid to hunter during a night raid warning")


static func raid_sizes(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var input := Controls.new(ui)
	ui.console_enabled = true
	ui.start_fresh("ember", 471064)
	ui.action("accept")
	var s := ui.game
	_tap(input, KEY_F1)
	for invalid: String in ["raid XS", "wave S M", "raid 999"]:
		ui.command = invalid
		ui.action("accept")
		if ui.panel != "console" or not ui.error_time or s.waves or s.enemies:
			errors.append("Invalid size changed the game: " + invalid)
			return
	ui.command = ""
	for letter: String in "raid  xxl":
		_tap(input, letter.to_upper().unicode_at(0) as Key, letter.unicode_at(0))
	_tap(input, KEY_ENTER)
	if ui.panel or s.waves.size() != 1 or s.waves[0].count != 28:
		errors.append("Typing raid XXL should queue the largest wave")
		return
	Rules.step(s)
	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded or loaded.waves.size() != 3 or loaded.waves[0].positions.size() != 28:
		errors.append("Day-one XXL raid lost its formation on reload")
		return
	for i in 28:
		if Rules.distance(loaded.waves[0].positions[i], s.waves[0].positions[i]) > 0.001:
			errors.append("XXL raid moved on reload")
			return
	s.waves[0].consoleSize = "L"
	if Saves.decode_run(Saves.encode_run(s)):
		errors.append("Accepted a raid with a mismatched size")
	s.waves[0].erase("consoleSize")
	if Saves.decode_run(Saves.encode_run(s)):
		errors.append("Accepted an oversized day-one campaign wave")
	for tick in Rules.RAID_WARNING * 30:
		Rules.step(loaded)
	if loaded.enemies.size() != 28 or loaded.waves.size() != 2:
		errors.append("XXL attackers did not arrive together alongside the campaign schedule")

	ui.start_fresh("warden", 42)
	ui.pad = true
	actions(ui, ["accept", "dev_console", "council"])
	if ui.command != "raid XXL":
		errors.append("Previous size should wrap from small to XXL")
	actions(ui, ["build", "build", "build"])
	for size: String in ["M", "L", "XL", "XXL", "S"]:
		ui.action("map")
		if ui.command != "wave " + size:
			errors.append("Controller could not select wave " + size)
	actions(ui, ["map", "accept"])
	if ui.panel or ui.game.enemies.size() != 6 or ui.game.waves:
		errors.append("Controller wave M should send six attackers immediately")


static func migrant_sizes(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var input := Controls.new(ui)
	ui.console_enabled = true
	ui.start_fresh("warden", 471064)
	ui.action("accept")
	var s := ui.game
	_tap(input, KEY_F1)
	var rng: int = s.rng
	for invalid: String in ["migrants 0", "migrants 3", "migrants 1 2", "migrants S"]:
		ui.command = invalid
		ui.action("accept")
		if ui.panel != "console" or not ui.error_time or s.visitors or s.rng != rng:
			errors.append("Invalid migrant size changed the game: " + invalid)
			return
	ui.command = ""
	for letter: String in "Migrants  2":
		_tap(input, letter.to_upper().unicode_at(0) as Key, letter.unicode_at(0))
	_tap(input, KEY_ENTER)
	if ui.panel or s.clock or s.visitors.size() != 2 or Rules.waiting(s):
		errors.append("Migrants 2 should start a pair on the road before the first tick")
		return
	if not Rules.trigger_migrants(s) or s.visitors.size() != 2:
		errors.append("Migrants stacked a second party")
	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded or loaded.visitors.size() != 2:
		errors.append("Lost the migrant pair on reload")
		return
	for tick in 900:
		Rules.step(loaded)
	if Rules.waiting(loaded).size() != 2:
		errors.append("Both migrants should reach the hearth")

	ui.start_fresh("ember", 42)
	ui.pad = true
	actions(ui, ["accept", "dev_console", "build", "build", "build", "build"])
	for command: String in ["migrants 1", "migrants 2", "migrants"]:
		ui.action("map")
		if ui.command != command:
			errors.append("Controller could not select " + command)
	ui.game.clock = Rules.DUSK
	ui.game.waves = [{"time": Rules.DUSK + 5, "count": 3}]
	ui.action("accept")
	if ui.panel or ui.game.visitors.size() != 1 or not Rules.raid_imminent(ui.game):
		errors.append("Default migrants should send the first worker during a night raid warning")


static func free_build_test(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var input := Controls.new(ui)
	ui.console_enabled = true
	ui.start_fresh("warden", 471064)
	ui.action("accept")
	var s := ui.game
	if Rules.build(s, "tower", Rules.suggested_site(s, "tower")):
		errors.append("Could not start a paid tower before free build")
		return
	s.tech = [Rules.Tech.TOOLCRAFT]
	if Rules.research(s, Rules.Tech.SUSTAINABLE_LIVING):
		errors.append("Could not start research before free build")
		return
	var pending: Dictionary = s.sites.duplicate(true)
	var workers: Array = s.people.duplicate(true)
	s.stock.wood = 0
	s.stock.stone = 0
	var stock: Dictionary = s.stock.duplicate()
	_tap(input, KEY_F1)
	for letter: String in ["b", "u", "i", "l", "d"]:
		_tap(input, letter.to_upper().unicode_at(0) as Key, letter.unicode_at(0))
	_tap(input, KEY_ENTER)
	if ui.panel != "build" or not ui.free_build or ui.rows[0].cost or ui.rows[0].issue:
		errors.append("Free build should open construction with empty stock")
		return
	if s.tech.size() != Rules.Tech.NODES.size() or s.tech[0] != Rules.Tech.TOOLCRAFT or s.hearth.has("research"):
		errors.append("Free build should finish all research and preserve earlier unlocks")
	ui.action("accept")
	ui.move_site(s.hearth.x, s.hearth.y)
	ui.action("accept")
	if ui.panel != "place" or not ui.error_time or s.buildings.size() != 1:
		errors.append("Free build allowed an occupied site")
		return
	actions(ui, ["back", "accept", "accept"])
	if ui.panel != "build" or s.buildings.size() != 2 or s.buildings.back().kind != "farm":
		errors.append("Free build should finish the newly unlocked plantation and stay in Build")
		return
	actions(ui, ["map", "accept", "accept"])
	if ui.panel != "place" or not ui.cursor.get("queued", false) or s.map.structures.size() != 1:
		errors.append("Free build should finish a wall and allow another")
	actions(ui, ["back", "back", "build"])
	if ui.free_build or not ui.rows[0].issue or not ui.rows[0].cost:
		errors.append("Leaving free build did not restore costs")
	if s.stock != stock or s.sites != pending or s.people != workers or s.clock:
		errors.append("Free build changed resources, jobs or time")
	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded or loaded.tech != s.tech or loaded.buildings.size() != 2 or loaded.map.structures.size() != 1 or loaded.sites.size() != 1:
		errors.append("Free construction and research did not save alongside unfinished work")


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

	s.enemies = [first, second]
	clock._remember(s)
	first.x = 18.0
	second.x = 18.0
	s.enemies = [second, first.duplicate(), first]
	view = clock.render_state(s)
	if view.enemies[0].x != 22 or view.enemies[1].x != 18 or view.enemies[2].x != 14:
		errors.append("Identical raiders must interpolate from their own poses after reordering")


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
		var initial := ["tower", "barracks", "archery", "chapel", "house", "campfire", "storage", "shrine"] + Rules.COMMON_ALTARS
		if ui.panel != "build" or ui.rows.map(func(row): return row.kind) != initial:
			errors.append("Only starter buildings should appear while Call to arms is in progress")
			return
		ui.action("back")
		ui.game.stock.stone = 4
		for tick in Rules.Tech.NODES[0].seconds * 30:
			Rules.step(ui.game)
		actions(ui, ["build", "up", "right", "accept", "accept"])
		if ui.panel or Rules.hero_altar(ui.game) or not ui.game.sites:
			errors.append("Bell Altar should start as a construction site")
			return
		for tick in 300:
			Rules.step(ui.game)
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
	actions(ui, ["back", "up", "accept"])
	var input := Controls.new(ui)
	_tap(input, KEY_C)
	if ui.panel != "select" or ui.map_size != Rules.SMALL_MAP or ui.index or ui.region != "valley" or ui.seed != 42:
		errors.append("Changing size should keep the selected hero, region and seed")
	ui.action("accept")
	if Rules.map_size(ui.game.map) != Rules.SMALL_MAP:
		errors.append("Start the selected small map")
	ui.to_title()
	actions(ui, ["down", "accept", "right", "accept"])
	if Rules.map_size(ui.game.map) != Rules.LARGE_MAP:
		errors.append("Each new journey should default to a large map")
	ui.to_title()
	actions(ui, ["down", "down", "accept", "down", "build"])
	if ui.panel != "delete" or ui.rows[ui.index].name != "Cancel":
		errors.append("Delete defaults to Cancel")
		return
	actions(ui, ["accept", "build", "back"])
	if ui.panel != "journeys" or ui.index != 1 or ui.rows.size() != 2:
		errors.append("Cancelling deletion should preserve both journeys and focus")
	elif ui.rows[0].map_size != Rules.LARGE_MAP or ui.rows[1].map_size != Rules.SMALL_MAP:
		errors.append("Journey picker must show the saved sizes")
	ui.action("accept")
	if not ui.game or ui.game.hero.kind != "warden" or Rules.map_size(ui.game.map) != Rules.SMALL_MAP:
		errors.append("Load the older small journey in the same valley")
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
	ui.start(Rules.create_game(100000, "warden", "valley", Rules.SMALL_MAP))
	var s := ui.game
	s.hero.x = 108
	s.hero.y = 108
	s.hero.dash = 0.12
	ui.action("accept")
	if s.hero.x != 90 or s.hero.y != 124 or s.hero.dash != 0:
		errors.append("Hearth interaction offset or dash")
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	var before: Dictionary = s.stock.duplicate()
	actions(ui, ["build", "accept"])
	if ui.panel != "place" or ui.cursor.x != 180 or ui.cursor.y != 300:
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
	ui.options.zoom = 200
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


static func gather_input(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var input := Controls.new(ui)
	ui.start_fresh("warden", 42)
	_tap(input, KEY_E)
	ui.speed = 2
	var s := ui.game
	var bush: Dictionary = Rules.find_work(s, "berries")
	var tree: Dictionary = Rules.find_work(s, "wood")
	s.hero.x = bush.x
	s.hero.y = bush.y
	s.news.clear()
	s.sounds.clear()
	var message: String = s.message
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	input.handle(key)
	input.poll(Controller.GATHER_HOLD - 0.01)
	if ui.panel or Rules.worker(s, bush):
		errors.append("A pending E press should not assign or open the menu at double speed")
	key.pressed = false
	input.handle(key)
	if ui.panel or s.people[0].job != bush.id or s.news or s.message != message or s.sounds != ["confirm"]:
		errors.append("Tapping E should send one settler with just a confirmation sound")
	_tap(input, KEY_E)
	if Rules.worker(s, bush):
		errors.append("A second tap should recall the gatherer")

	key.pressed = true
	input.handle(key)
	s.hero.x = tree.x
	s.hero.y = tree.y
	key.pressed = false
	input.handle(key)
	if ui.panel or Rules.worker(s, tree) or Rules.worker(s, bush):
		errors.append("Moving to a different resource should cancel a pending tap")

	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	input.handle(button)
	input.poll(Controller.GATHER_HOLD)
	button.pressed = false
	input.handle(button)
	if ui.panel != "resource" or Rules.worker(s, tree) or ui.rows.size() != 2 or not is_same(ui.rows[0].target, tree):
		errors.append("Holding A should open the exact tree's menu without assigning on release")
		return
	s.news.clear()
	actions(ui, ["build", "accept"])
	if ui.panel or s.people[1].job != tree.id or s.news:
		errors.append("Choose a different worker for the tree without an assignment notice")

	s.hero.x = bush.x
	s.hero.y = bush.y
	button.pressed = true
	input.handle(button)
	input.disconnected(button.device)
	button.pressed = false
	input.handle(button)
	input.poll(Controller.GATHER_HOLD)
	if ui.panel != "pause" or Rules.worker(s, bush):
		errors.append("Disconnecting should cancel a pending resource interaction")
	ui.back()
	for person in Rules.idle(s):
		Rules.assign(s, Rules.find_work(s, "wood"), person.id)
	_tap(input, KEY_E)
	if ui.panel or ui.error_text != "No idle settlers" or Rules.worker(s, bush):
		errors.append("Tapping with no idle workers should explain why gathering failed")


static func menu_sounds(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	actions(ui, ["down", "down", "accept", "accept", "up", "accept"])
	if ui.cues != ["move", "move", "confirm", "move", "move", "back"]:
		errors.append("Opening settings, adjusting sound and leaving should each play one cue")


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
	ui.cues.clear()
	s.sounds.clear()
	actions(ui, ["accept", "down", "down", "accept", "accept"])
	if s.people.size() != 3 or not s.sacrificed or ui.panel != "altar" or ui.rows.size() != 2 or ui.rows[1].action != "travel":
		errors.append("A single offering must leave travel available")
	if "confirm" in ui.cues or s.sounds != ["altar"]:
		errors.append("An offering should play the altar sound without a menu confirmation")
	ui.action("back")
	s.stock.wood = 0
	actions(ui, ["build", "right", "accept"])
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
	if ui.panel != "visitor" or ui.rows.map(func(row): return row.action) != ["welcome", "toggle_welcome", "refuse", ""] or ui.rows[1].value != "Off":
		errors.append("Ordinary traveler choices")
	if ui.rows.back().get("value") != "Leaving in 8:00":
		errors.append("Show the full wait beside Decide later")
	actions(ui, ["up", "accept", "speed", "pause"])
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
	actions(ui, ["down", "down", "accept"])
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
	ui.start(Rules.create_game(100071, "ember"))
	ui.action("accept")
	var s := ui.game
	preload("res://tests/sim/veteran.gd").next_party(s)
	for tick in 600:
		Rules.step(s)
	var worker: Dictionary = s.visitors[0]
	s.hero.x = worker.x
	s.hero.y = worker.y
	ui.action("accept")
	if ui.panel != "visitor" or ui.guests[ui.tab] != worker:
		errors.append("Walk up to the individual traveler")
		return
	actions(ui, ["build", "down"])
	if ui.rows[ui.index].action != "enlist" or ui.rows[ui.index].issue:
		errors.append("Cycle to an eligible veteran without a Barracks")
		return
	ui.action("back")
	s.stock.food = 2
	ui.action("visitor")
	actions(ui, ["down", "accept"])
	if ui.panel != "visitor" or ui.index != 1 or ui.error_text != "Need 1 more food":
		errors.append("Enlistment must follow Welcome and show its requirements")
		return
	actions(ui, ["down", "down", "accept"])
	if ui.panel or s.visitors.size() != 2:
		errors.append("Deferring the veteran")
		return
	s.stock.food = 20
	actions(ui, ["council", "up", "accept", "down", "accept"])
	if ui.panel or s.visitors != [worker] or s.people.back().kind != "guard" or s.stock.food != 17:
		errors.append("Enlist a waiting veteran from Work")


static func lose_and_retry(errors: Array) -> void:
	var ui := Controller.new(Memory.new())
	var saved := Saves.decode_run(Saves.encode_run(Rules.create_game(42)))
	ui.start(saved)
	ui.action("accept")
	saved.hero.hp = 0
	Rules.step(saved)
	ui.open("lost")
	ui.action("accept")
	if ui.game.map != Rules.generate_map(42) or ui.game.hero.x != saved.map.sites[0].x or ui.game.hearth:
		errors.append("Retry replaced a saved valley")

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
