extends "res://tests/ui/pointer.gd"

const Hunter = preload("res://tests/sim/boar.gd")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Watch checks need a display.")
		quit(1)
		return
	create_timer(90).timeout.connect(func(): printerr("Watch checks timed out"); quit(1))
	captures = captures.path_join("watch")
	DirAccess.make_dir_recursive_absolute(captures)
	AudioServer.set_bus_mute(0, true)
	app = Main.instantiate()
	app.platform = Desktop.new("user://watch-ui-%d" % Time.get_ticks_usec())
	var settings: Dictionary = app.platform.load_settings()
	settings.fullscreen = false
	app.platform.save_settings(settings)
	app.manual_clock = true
	root.add_child(app)
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = dimensions
		await process_frame
		await _watch()
		if failed:
			quit(1)
			return
		print("A watch owed passed at ", root.size)
	app.platform.quit()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.device = 0
		event.pressed = pressed
		_send(event)


func _watch() -> void:
	var ui: RefCounted = app.ui
	ui.options.zoom = 100
	ui.options.shapes = false
	ui.start_fresh("warden", 471064)
	_key(KEY_E)
	_pad(JOY_BUTTON_RIGHT_STICK)
	_pad(JOY_BUTTON_X)
	_pad(JOY_BUTTON_A)
	_expect(Rules.Boar.active(ui.game) and not ui.panel, "run hunter in the console")
	if failed:
		return
	_expect(not Hunter.intercept(ui.game), "save the wounded hunter")
	_key(KEY_V)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_expect(not ui.panel and ui.game.has("watchOwed"), "turn away the hunter")
	if failed:
		return
	ui.persist()
	ui.load_journey(ui.slot)
	var s: Dictionary = ui.game
	Hunter.skip_to(s, s.watchOwed.due - Rules.STEP)
	s.hero.x = s.hearth.x
	s.hero.y = s.hearth.y
	for tick in 300:
		app.frame(0.1)
		if Rules.waiting(s):
			break
	_expect(not ui.panel and Rules.waiting(s).size() == 1, "return without interrupting play")
	if failed:
		return
	for tick in 8:
		app.frame(0.1)
	await _capture("return-wide")
	ui.options.zoom = 200
	await _capture("return-close")
	_key(KEY_V)
	_expect(ui.panel == "visitor" and ui.index == 0 and ui.rows[0].action == "take_both" and ui.rows.back().name == "Decide later", "take both first and defer last")
	var now: float = s.elapsed
	app.frame(0.1)
	_expect(s.elapsed == now, "visitor menu freezes the world")
	await _capture("offer")
	_key(KEY_UP)
	_key(KEY_ENTER)
	app.frame(0.1)
	_expect(not ui.panel and s.elapsed > now and s.visitors.size() == 1, "resume countdown")
	_expect(ui.persist(), "save the waiting offer")
	for i in 2:
		Rules.add_settler(s, s.hearth)
	s.stock.wood = 0
	s.people[0].name = "Alexandria Rowan"
	_key(KEY_V)
	_key(KEY_ENTER)
	_expect(ui.panel == "visitor" and ui.rows[0].issue and ui.rows[1].issue, "full beds and no timber")
	await _capture("full")
	_key(KEY_DOWN)
	await _capture("timber")
	_key(KEY_B)
	_expect(ui.rows[1].pupil == s.people[1], "keyboard cycles workers")
	_key(KEY_ESCAPE)
	ui.load_journey(ui.slot)
	var saved: Dictionary = ui.game
	for value in [1.0, 0.0]:
		var lt := InputEventJoypadMotion.new()
		lt.axis = JOY_AXIS_TRIGGER_LEFT
		lt.axis_value = value
		lt.device = 0
		_send(lt)
	_expect(ui.panel == "visitor" and ui.pad, "LT opens the return")
	if failed:
		return
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_X)
	_expect(ui.index == 1 and ui.rows[1].pupil == saved.people[1], "cycle by gamepad")
	await _capture("letter")
	_pad(JOY_BUTTON_B)
	_expect(not ui.panel and saved.visitors.size() == 1, "Back leaves the offer intact")
	ui.options.shapes = true
	_key(KEY_V)
	_pad(JOY_BUTTON_DPAD_UP)
	_pad(JOY_BUTTON_DPAD_UP)
	await _capture("release")
	_pad(JOY_BUTTON_A)
	_expect(not ui.panel and not saved.visitors and saved.people.size() == 4, "release the debt by gamepad")
	ui.load_journey(ui.slot)
	_key(KEY_V)
	_key(KEY_ENTER)
	_expect(not ui.panel and not Rules.free_beds(ui.game) and ui.game.people[-2].veteran, "take both by keyboard")
	for tick in 8:
		app.frame(0.1)
	await _capture("household")
	ui.load_journey(ui.slot)
	saved = ui.game
	for tick in 8:
		app.frame(0.1)
	await _capture("deferred")
	_click(_target("action", "visitor"))
	_expect(ui.panel == "visitor", "click the return notice")
	if failed:
		return
	await _capture("mouse")
	_click(_target("action", "build"))
	_click(_target("action", "build"))
	_expect(ui.rows[1].pupil == saved.people[2], "mouse cycles to Aster")
	_click(_target("index", 1))
	_expect(not ui.panel and saved.people[2].kind == "archer" and saved.stock.wood == 8, "teach Aster by mouse")
	if failed:
		return
	_expect(not Fixtures.build(saved, "tower", Rules.suggested_site(saved, "tower")), "build a Watchtower")
	var tower: Dictionary = saved.buildings.back()
	saved.hero.x = tower.x
	saved.hero.y = tower.y
	_key(KEY_E)
	_key(KEY_ENTER)
	_expect(not ui.panel and Rules.posted_troop(saved, tower, "deck") == saved.people[2], "post Aster before dusk")
	for tick in 100:
		app.frame(0.1)
		if Rules.manning_deck(saved, saved.people[2]):
			break
	_expect(Rules.manning_deck(saved, saved.people[2]), "Aster reached the deck")
	_key(KEY_D, 8)
	await _capture("posted")
	ui.open("guide")
	await _capture("guide")
	ui.to_title()
