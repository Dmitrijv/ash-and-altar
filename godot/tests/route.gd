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
	if ui.options.has("fps"):
		_pad([DOWN, DOWN, DOWN, RIGHT])
		_expect(Engine.max_fps == 30, "gamepad frame cap")
		_pad([JOY_BUTTON_DPAD_LEFT])
		_expect(Engine.max_fps == 0 and ui.options.fps == -1, "return to Auto")
	await _shot("settings", "settings")
	_pad([B, A, RIGHT])
	await _shot("heroes", "select")
	_pad([A])
	_expect(ui.game.get("seed") == 471064 and ui.game.hero.kind == "ember", "Ember 471064")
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
	_pad([A])
	await _shot("plantation", "farm")
	_pad([A, X, DOWN, A, A, LB, DOWN, DOWN, A, LB, RB, RB, JOY_BUTTON_DPAD_LEFT, DOWN])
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
	await _shot("resumed")
	_expect(ui.speed == 1 and app.overlay.key_name("council") == "L1", "1x with shape prompts")
	if ui.game.get("campaign", false):
		await _campaign()
	else:
		await _demo()
	if not failed:
		await _finish()


func _demo() -> void:
	_tick(144)
	_expect(ui.game.tech == [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING, 0] and not ui.game.hearth.has("research"), "Fire craft completed after reload")
	await _shot("approach")
	_tick(50)
	await _shot("arrival")
	_expect(ui.game.visitors.size() == 1 and ui.game.visitors[0].waiting, "traveler waiting without pausing")
	_pad([LT, UP, A])
	await _shot("auto-accept", "visitor")
	_expect(ui.game.autoWelcome and ui.rows[2].name == "Resume", "enable auto-accept at the hearth")
	_pad([UP, A])
	_tick(80)
	await _shot("rain")
	_pad([MENU])
	var s: Dictionary = ui.game
	_expect(s.people.size() == 5 and s.stock.stone > 0 and s.stock.food > 0 and s.weather == "rain", "welcome and delivery")
	_pad([MENU, LB, UP, A, B])
	_expect(not s.autoWelcome, "disable auto-accept in Work")
	_pad([X, DOWN, DOWN, A, A, LB, DOWN, DOWN, DOWN, DOWN, DOWN, A, DOWN, A, RT])
	_expect(s.rally and s.people.any(func(p): return p.kind == "archer"), "rally archer")
	await _shot("rally")
	_pad([RT, LB, DOWN, A, LB, DOWN, DOWN, A, VIEW])
	_expect(ui.speed == 2 and not s.rally, "double speed and send home")
	_tick(170)
	await _shot("travelers")
	_expect(s.visitors.size() == 2 and s.visitors[1].role == "archer", "pair with an archer")
	_pad([LT])
	await _shot("visitor", "visitor")
	_expect(ui.rows.size() == 4 and ui.rows[3].action == "enlist" and not ui.rows[3].issue, "veteran can enlist")
	_pad([DOWN, A, X, DOWN, A, A])
	_tick(95)
	_expect(Rules.night(s) and s.visitors.size() == 1 and not s.visitors[0].role and s.kills + s.enemies.size() >= 2, "refuse one guest and defend")
	await _shot("night")
	_pad([MENU, MENU, LB, DOWN, A, LB, DOWN, DOWN, A])

	var forged := false
	var encounters := {}
	var weather := {}
	for i in 175:
		_tick(10)
		if s.status != "playing":
			break
		# This driver also loads against the previous package during upgrade tests.
		if s.day == 2 and s.waves:
			var wave: Dictionary = s.waves[0]
			if not encounters.has("day-raid") and wave.time < Rules.DUSK and wave.time - s.clock <= 10:
				encounters["day-raid"] = true
				await _shot("day-raid")
			if not encounters.has("night-raid") and Rules.night(s) and wave.time - s.clock <= 10:
				encounters["night-raid"] = true
				await _shot("night-raid")
		if not encounters.has("herald") and s.enemies.any(func(e): return e.kind == "herald"):
			encounters.herald = true
			await _shot("herald")
		if not encounters.has("king") and s.enemies.any(func(e): return e.kind == "brute"):
			encounters.king = true
			await _shot("king")
		if s.enemies and not s.hero.power:
			_pad([Y])
		if s.weather in ["cloudy", "storm", "snow"] and not weather.has(s.weather) \
				and s.day >= 2 and Rules.weather_blend(s) == 1:
			weather[s.weather] = true
			await _shot(s.weather)
		if not forged and s.day == 2:
			await _shot("dawn")
			_pad([X, DOWN, DOWN, DOWN, DOWN, A, A])
			forged = s.buildings.back().kind == "forge"
			_expect(forged, "Sun Forge")
			await _shot("forge")
		if i % 12 == 0:
			await tree.process_frame
	await _shot("outcome", "won")
	_expect(encounters.size() == 4, "daylight warning, night raid, Herald and King")
	_expect(weather.size() == 3 and forged and s.day == 4, "clouds, storm and snow through day four")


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
	_expect(s.people.size() == 5 and s.weather == "rain", "first rain and welcome")
	await _shot("rain")
	_pad([LB, UP, A, B])
	_pad([X, DOWN, DOWN, A, A, LB, DOWN, DOWN, DOWN, DOWN, DOWN, A, DOWN, A, RT])
	_expect(s.rally and s.people.any(func(p): return p.kind == "archer"), "rally archer")
	await _shot("rally")
	_pad([RT, LB, DOWN, DOWN, A, LB, DOWN, A])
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
			if dawn in [2, 3, 5]:
				_pad([X, DOWN, DOWN, DOWN, DOWN, A, A])
				_expect(s.buildings.back().kind == "forge" and not ui.panel, "Sun Forge")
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
		if s.enemies and not s.hero.power and Rules.nearest(s.hero, s.enemies, 110):
			_pad([Y])
		if s.weather != "rain" and not weather.has(s.weather) and Rules.weather_blend(s) == 1:
			weather[s.weather] = true
			await _shot(s.weather)
		if i % 40 == 0:
			await tree.process_frame
	await _shot("outcome", "won")
	_expect(departed and s.visitorsResolved >= 4, "unanswered travelers leave and later groups arrive")
	_expect(encounters.size() == 5 and weather.size() == Rules.FORECASTS.size() - 1 and s.day == 16,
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
		_pad([DOWN, A, A, MENU, UP, UP, A])
		_expect(ui.panel == "title" and ui.journeys.size() == 2, "new journey keeps the first settlement")
		_pad([DOWN, DOWN, A, DOWN])
		await _shot("journeys", "journeys")
		_pad([A])
		_expect(ui.game.get("endless", false) and ui.game.hero.kind == "ember", "load the older journey")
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
