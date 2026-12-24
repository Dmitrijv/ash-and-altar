extends Node

# Input events and the regular frame path, with an isolated disk profile and manual clock.
const Main = preload("res://main.tscn")
const Desktop = preload("res://platform/desktop.gd")
const Rules = preload("res://sim/rules.gd")
const A = JOY_BUTTON_A
const B = JOY_BUTTON_B
const X = JOY_BUTTON_X
const Y = JOY_BUTTON_Y
const UP = JOY_BUTTON_DPAD_UP
const DOWN = JOY_BUTTON_DPAD_DOWN
const RIGHT = JOY_BUTTON_DPAD_RIGHT
const LB = JOY_BUTTON_LEFT_SHOULDER
const RB = JOY_BUTTON_RIGHT_SHOULDER
const L3 = JOY_BUTTON_LEFT_STICK
const RT = -1
const LT = -2
const VIEW = JOY_BUTTON_BACK
const MENU = JOY_BUTTON_START

var app: Node
var ui: RefCounted
var folder := "user://journey-test-%d" % Time.get_ticks_usec()
var captures := ProjectSettings.globalize_path("res://../output/godot-captures")
var failed := false
var rendered := DisplayServer.get_name() != "headless"
var region := "valley"
var phase := "all"

@onready var tree := get_tree()
@onready var root := tree.root


func _ready() -> void:
	# The Windows check attaches this driver externally to the installed main scene.
	if OS.has_feature("template"):
		var args := OS.get_cmdline_user_args()
		phase = args[0]
		folder = "user://journey-test-" + args[1]
		captures = OS.get_executable_path().get_base_dir().path_join("../captures")
		_configure(root.get_node("AshAndAltar"))
	tree.create_timer(300).timeout.connect(func(): printerr("Journey timed out"); tree.quit(1))
	call_deferred("_run")


func _configure(scene: Node) -> void:
	app = scene
	app.platform = Desktop.new(folder)
	app.manual_clock = true
	app.initial_seed = 471064


func _launch() -> void:
	if app:
		app.free()
	_configure(Main.instantiate())
	root.add_child(app)
	ui = app.ui


func _expect(condition: bool, label: String) -> void:
	if not condition and not failed:
		failed = true
		printerr("FAIL: ", label, " panel=", ui.panel, " row=", ui.index, " error=", ui.error_text,
				" time=", ui.game.get("elapsed"), " rng=", ui.game.get("rng"))
		tree.quit(1)


func _tick(frames: int = 1, interval: float = 0.1) -> void:
	for i in frames:
		app.frame(interval)


func _wait_for_building(kind: String) -> void:
	for i in 400:
		if not ui.game.sites or failed:
			break
		_tick()
	_expect(not ui.panel and not ui.game.sites and ui.game.buildings.back().kind == kind, "finish " + kind)


func _send(event: InputEvent) -> void:
	if failed:
		return
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	_send(event)


func _pad(buttons: Array) -> void:
	for button: int in buttons:
		for pressed in [true, false]:
			if button in [RT, LT]:
				_axis(JOY_AXIS_TRIGGER_RIGHT if button == RT else JOY_AXIS_TRIGGER_LEFT, 1 if pressed else 0)
			else:
				var event := InputEventJoypadButton.new()
				event.device = 0
				event.button_index = button
				event.pressed = pressed
				_send(event)
			_tick(1, 0.04)


func _keys(keys: Array) -> void:
	for code: int in keys:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.pressed = pressed
			_send(event)
			_tick(1, 0.04)


func _wait_for_journey() -> void:
	if app.overlay.loading:
		await app.journey_ready


func _shot(label: String, panel: String = "") -> void:
	_tick(1, 0.04)
	_expect(ui.panel == panel, label)
	if rendered:
		await tree.process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_expect(image.save_png(captures.path_join(label + ".png")) == OK, "capture " + label)
	print(label, "  ", ui.game.get("elapsed", 0), "s")


func _run() -> void:
	await tree.process_frame
	if "--ashlands" in OS.get_cmdline_user_args():
		region = "ashlands"
	elif "--salt-coast" in OS.get_cmdline_user_args():
		region = "salt_coast"
	elif "--frostmere" in OS.get_cmdline_user_args():
		region = "frostmere"
	elif "--riverlands" in OS.get_cmdline_user_args():
		region = "riverlands"
	if region != "valley":
		captures = captures.path_join(region)
	if rendered:
		DirAccess.make_dir_recursive_absolute(captures)
		AudioServer.set_bus_mute(0, true)
	if phase == "all":
		_launch()
	else:
		if not app or not app.ui:
			printerr("Missing native scene")
			tree.quit(1)
			return
		ui = app.ui
		_expect(not ResourceLoader.exists("res://tests/journey.gd"), "tests excluded from package")
	if not app.manual_clock or ui.platform.directory != ProjectSettings.globalize_path(folder):
		printerr("Refusing to send input outside the isolated journey profile.")
		tree.quit(1)
		return
	if phase != "continue":
		await _settle()
		if failed:
			return
		if phase == "install":
			_pad([UP])
			_expect(ui.rows[ui.index].name == "Save & quit", "save and quit")
			if not failed:
				print("Installation checkpoint passed.")
				_pad([A])
			return
		_launch()
	await _survive()


func _settle() -> void:
	await _shot("title", "title")
	_pad([DOWN, DOWN, A, DOWN, DOWN, DOWN])
	if ui.options.shapes:
		_pad([A])
		_expect(not ui.options.shapes, "ABXY")
	_pad([A])
	_expect(ui.options.shapes, "Shapes")
	_pad([DOWN, DOWN, DOWN, RIGHT])
	_expect(Engine.max_fps == 30, "gamepad frame cap")
	_pad([JOY_BUTTON_DPAD_LEFT])
	_expect(Engine.max_fps == 0 and ui.options.fps == -1, "return to Auto")
	await _shot("settings", "settings")
	_pad([B, A, RIGHT])
	if region == "ashlands":
		_pad([RB])
	elif region == "salt_coast":
		_pad([RB, RB])
	elif region == "frostmere":
		_pad([RB, RB, RB])
	elif region == "riverlands":
		_pad([RB, RB, RB, RB])
	await _shot("heroes", "select")
	_pad([A])
	await _wait_for_journey()
	_expect(ui.game.get("seed") == 471064 and ui.game.hero.kind == "ember", "Ember 471064")
	_expect(ui.game.map.get("biome", "valley") == region, "selected region")
	_expect(Rules.map_size(ui.game.map) == Rules.LARGE_MAP, "default to Large")
	await _shot("scouting")
	_axis(JOY_AXIS_LEFT_X, 0.8)
	app.suspend()
	app.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_tick(2)
	_expect(ui.panel == "pause" and ui.move == Rules.STILL and not app.suspended, "focus requires resume")
	_pad([DOWN, A, RB, RB])
	_expect(ui.tab == 2, "combat guide")
	await _shot("controls", "guide")
	_pad([B, MENU])
	_pad([A, A])
	_expect(ui.on_research_tab(), "interact with the hearth to open Research")
	_pad([UP, A])
	_tick(40)
	_pad([LB, LB, RIGHT, A])
	_tick(60)
	_expect(ui.game.tech == [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING], "unlock plantations")
	_pad([X])
	await _shot("construction", "build")
	_pad([A, UP, DOWN])
	await _shot("site", "place")
	var site := Vector2(ui.cursor.x, ui.cursor.y)
	var elapsed: float = ui.game.elapsed
	_axis(JOY_AXIS_TRIGGER_LEFT, 1)
	_pad([LB])
	_expect(ui.options.zoom == 90, "LT + LB zooms out during placement")
	await _shot("site-zoom", "place")
	_pad([RB])
	_axis(JOY_AXIS_TRIGGER_LEFT, 0)
	_expect(ui.options.zoom == 100 and ui.panel == "place" and Vector2(ui.cursor.x, ui.cursor.y) == site
			and ui.game.elapsed == elapsed, "LT + RB restores zoom without moving the site or advancing time")
	_pad([A])
	_tick(30)
	await _shot("building")
	_wait_for_building("farm")
	_pad([LB])
	await _shot("plantation", "council")
	_pad([A, X, DOWN, A, A])
	_wait_for_building("tower")
	_pad([LB, DOWN, DOWN, A, LB, RB, RB, JOY_BUTTON_DPAD_LEFT, DOWN])
	_expect(ui.on_research_tab() and ui.rows[0].name == "Fire craft", "research tab")
	await _shot("research", "council")
	_pad([RIGHT, UP])
	_expect(ui.rows[ui.index].tech == Rules.Tech.TALENT, "gamepad crosses the hero branch")
	_pad([JOY_BUTTON_DPAD_LEFT, A, RB])
	await _shot("valley", "map")
	_pad([B, Y, MENU])
	await _shot("pause", "pause")
	var settled: Dictionary = app.platform.load_game()
	_expect(not settled.is_empty(), "pause disk save")
	if failed:
		return
	_expect(settled.buildings.map(func(b): return b.kind) == ["fire", "farm", "tower"], "defenses")
	_expect(settled.people.filter(func(p): return p.job != null).size() == 2, "two jobs")
	_expect(settled.hearth.research.id == 0 and settled.tech.size() == 2 and settled.hero.power > 0, "Fire craft in progress and Overfire")
	_tick(50)
	_expect(ui.game.hearth.research.remaining == settled.hearth.research.remaining, "research paused")
	_pad([MENU])
	_axis(JOY_AXIS_LEFT_X, -0.75)
	_axis(JOY_AXIS_LEFT_Y, 0.1)
	_tick(3)
	app.controller_changed(0, false)
	await _shot("disconnect", "pause")
	var stopped: Dictionary = app.platform.load_game()
	_expect(stopped.hero.x < settled.hero.x and stopped.elapsed - settled.elapsed < 0.6, "disconnect saves and pauses")


func _survive() -> void:
	await _shot("continue", "title")
	_expect(ui.rows[0].name == "Continue", "Continue available after relaunch")
	_pad([A])
	await _wait_for_journey()
	await _shot("resumed")
	_expect(ui.game.map.get("biome", "valley") == region, "resume in the selected region")
	_expect(ui.speed == 1 and app.overlay.key_name("council") == "L1", "1x with shape prompts")
	await _campaign()
	if not failed:
		await _finish()


func _campaign() -> void:
	var s: Dictionary = ui.game
	_pad([LB, DOWN, A, LB, DOWN, A, VIEW])
	_expect(ui.speed == 2 and Rules.idle(s).is_empty(), "staff two timber jobs and speed up")
	_tick(570)
	await _shot("approach")
	_tick(40)
	await _shot("arrival")
	_expect(s.visitors.size() == 1 and s.visitors[0].waiting and 0 in s.tech, "first worker after Fire craft")
	_pad([LT, UP, A])
	await _shot("auto-accept", "visitor")
	_pad([UP, A])
	_tick(580)
	var first: String = {
		"valley": "rain", "ashlands": "cinders", "salt_coast": "gale", "frostmere": "snow", "riverlands": "storm",
	}[region]
	_expect(s.people.size() == 5 and s.weather == first, "first weather and welcome")
	await _shot(first)
	_pad([LB, UP, A, B])
	_pad([X, DOWN, RIGHT, RIGHT, A, A])
	_wait_for_building("archery")
	_pad([LB, DOWN, DOWN, DOWN, DOWN, DOWN])
	if region == "salt_coast":
		_pad([DOWN, DOWN])
	_pad([A, A, L3])
	_expect(s.rally and s.people.any(func(p): return p.kind == "archer"), "rally archer")
	await _shot("rally")
	_pad([L3, LB, DOWN, DOWN, A, LB, DOWN, A])
	if region == "salt_coast":
		_pad([LB, DOWN, DOWN, DOWN, DOWN, DOWN, DOWN])
		await _shot("mussels", "council")
		_pad([A])
	if failed:
		return

	var encounters := {}
	var weather := {}
	var dawn := 1
	var leaving := false
	var departed := false
	for i in 3700:
		# Keep every 30 Hz step and autosave, drawing only the last frame of each interval.
		for frame in 9:
			app.clock.advance(ui, 0.1)
		_tick()
		if s.status != "playing" or failed:
			break
		if not leaving and s.has("visitorsLeaveAt") and s.visitorsLeaveAt - s.elapsed <= 30:
			leaving = true
			await _shot("last-call")
		if leaving and not departed and not s.visitors:
			departed = true
			await _shot("departure")
		if s.day != dawn:
			dawn = s.day
			print("Day ", dawn, " hearth ", s.hearth.hp, " settlers ", s.people.size())
			if dawn == 2:
				await _shot("dawn")
			if region == "salt_coast" and not Rules.worker(s, s.buildings[1]) and Rules.idle_person(s):
				_pad([LB, A])
			if dawn in [2, 3, 5]:
				_pad([X, UP, UP, A, A])
				_wait_for_building("forge")
				if dawn == 2:
					await _shot("forge")
				if dawn < 5:
					_pad([LB, DOWN, DOWN, A, LB, DOWN, A])
		if Rules.raid_imminent(s):
			var label := "day-raid" if s.waves[0].time < Rules.DUSK else "night-raid"
			if not encounters.has(label):
				encounters[label] = true
				await _shot(label)
		if not encounters.has("night") and Rules.night(s):
			encounters.night = true
			await _shot("night")
		for kind: String in ["herald", "brute"]:
			if not encounters.has(kind) and s.enemies.any(func(e): return e.kind == kind):
				_expect(s.day == (15 if kind == "brute" else 3), "first " + kind)
				encounters[kind] = true
				await _shot("king" if kind == "brute" else kind)
		if s.enemies and Rules.nearest(s.hero, s.enemies, 130):
			if not s.hero.cooldown and Rules.nearest(s.hero, s.enemies, Rules.hero_data(s).range):
				_pad([RT])
			var skills := []
			if s.hero.charge == Rules.ULTIMATE_KILLS:
				skills.append(Y)
			if not s.hero.skillTwo:
				skills.append(A)
			if not s.hero.skillOne:
				skills.append(X)
			if skills:
				_axis(JOY_AXIS_TRIGGER_LEFT, 1)
				_pad(skills)
				_axis(JOY_AXIS_TRIGGER_LEFT, 0)
			if not s.hero.power and Rules.nearest(s.hero, s.enemies, 110):
				_pad([Y])
		if s.weather != first and not weather.has(s.weather) and Rules.weather_blend(s) == 1:
			weather[s.weather] = true
			await _shot(s.weather)
		if i % 40 == 0:
			await tree.process_frame
	await _shot("outcome", "won")
	_expect(departed and s.visitorsResolved >= 4, "unanswered travelers leave and later groups arrive")
	var expected := Rules.forecasts(s.map).size() - 1
	_expect(encounters.size() == 5 and weather.size() == expected and s.day == 16,
			"see every forecast, survive 15 nights and defeat the King")


func _finish() -> void:
	var day: int = ui.game.day
	_pad([A, MENU])
	var endless: Dictionary = app.platform.load_game()
	_expect(endless.endless and endless.status == "playing" and endless.day == day, "endless save")
	_keys([KEY_DOWN, KEY_ENTER])
	await _shot("guide", "guide")
	_keys([KEY_ESCAPE, KEY_UP, KEY_UP, KEY_ENTER])
	await _shot("saved", "title")
	_expect(ui.rows[0].name == "Continue", "title after victory")

	if phase == "all":
		_pad([DOWN, A, LB, A])
		if rendered:
			app.controller_changed(0, false)
		await _wait_for_journey()
		if rendered:
			_expect(ui.panel == "pause", "disconnect during loading pauses the new journey")
		else:
			_pad([MENU])
		_pad([UP, UP, A])
		_expect(ui.panel == "title" and ui.journeys.size() == 2, "new journey keeps the first settlement")
		_expect(ui.journeys[0].map_size == Rules.SMALL_MAP and ui.journeys[1].map_size == Rules.LARGE_MAP,
				"journeys retain independent map sizes")
		_pad([DOWN, DOWN, A, DOWN])
		await _shot("journeys", "journeys")
		_pad([A])
		await _wait_for_journey()
		_expect(ui.game.get("endless", false) and ui.game.hero.kind == "ember", "load the older journey")
		_expect(ui.game.map.get("biome", "valley") == region, "load the older region")
		_expect(Rules.map_size(ui.game.map) == Rules.LARGE_MAP, "load the older map size")
		_pad([MENU, UP, UP, A, DOWN, DOWN, A, DOWN, X])
		await _shot("delete", "delete")
		_expect(ui.rows[ui.index].name == "Cancel", "delete defaults to cancel")
		_pad([A])
		_expect(ui.panel == "journeys" and ui.index == 1 and ui.rows.size() == 2, "cancel keeps selection")
		_keys([KEY_B, KEY_DOWN, KEY_ENTER])
		_expect(ui.panel == "journeys" and ui.rows.size() == 1 and ui.rows[0].hero == "ember", "delete Warden only")
		if failed:
			return
		_launch()
		_expect(ui.journeys.size() == 1 and ui.journeys[0].endless, "deletion survives relaunch")
	_pad([UP])
	_expect(ui.rows[ui.index].name == "Quit", "controller quit")
	if not failed:
		print("Native journey passed, Ember 471064 through ", day - 1, " nights and endless.")
		_pad([A])
