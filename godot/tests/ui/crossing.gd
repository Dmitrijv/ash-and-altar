extends "res://tests/ui/pointer.gd"


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Lighthouse pointer checks need a display.")
		quit(1)
		return
	create_timer(90).timeout.connect(func(): printerr("Lighthouse checks timed out"); quit(1))
	captures = captures.path_join("crossing")
	DirAccess.make_dir_recursive_absolute(captures)
	AudioServer.set_bus_mute(0, true)
	app = Main.instantiate()
	app.platform = Desktop.new("user://crossing-ui-%d" % Time.get_ticks_usec())
	var settings: Dictionary = app.platform.load_settings()
	settings.fullscreen = false
	app.platform.save_settings(settings)
	app.manual_clock = true
	app.initial_seed = 471064
	root.add_child(app)
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = dimensions
		await process_frame
		await _crossing()
		if failed:
			quit(1)
			return
		print("Lighthouse checks passed at ", root.size)
	app.platform.quit()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.device = 0
		event.pressed = pressed
		_send(event)


func _both_views(label: String) -> void:
	for zoom: int in [100, 200]:
		app.ui.options.zoom = zoom
		await _capture(label + ("-wide" if zoom == 100 else "-close"))


func _watch_cart(id: String) -> void:
	var s: Dictionary = app.ui.game
	_expect(not app.ui.panel and Rules.Cart.outbound(s).get("id") == id, "dispatch " + id)
	for tick in 1500:
		var cart := Rules.Cart.outbound(s)
		if not cart or failed:
			return
		if Rules.distance(cart, Rules.beacon_position(s)) < 60:
			await _both_views(id)
			break
		app.frame(0.1)
	for tick in 200:
		if not Rules.Cart.outbound(s):
			return
		app.frame(0.1)
	_expect(false, "arrive with " + id)


func _crossing() -> void:
	var ui: RefCounted = app.ui
	ui.open("select")
	ui.region = "salt_coast"
	ui.options.shapes = false
	await _capture("preview")
	ui.start_fresh("ember", 471064, "salt_coast")
	var s: Dictionary = ui.game
	var point := Rules.beacon_position(s)
	_key(KEY_M)
	await _capture("map")
	_click(_target("action", "build"))
	_expect(ui.panel == "world", "world map shortcut")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_key(KEY_E)
	_expect(s.hearth != null, "light hearth")
	s.hero.x = point.x - 19
	s.hero.y = point.y + 18
	s.day = 2
	await _both_views("ruin")
	_click(_target("action", "accept"))
	_expect(ui.panel == "beacon" and ui.rows[0].issue == "Extend campfire reach", "click lighthouse prompt and explain reach")
	if failed:
		return
	await _capture("blocked")
	_click(_target("index", 0))
	_expect(ui.panel == "beacon" and not s.sites, "blocked order stays focusable")
	_key(KEY_ESCAPE)
	s.stock.merge({"wood": 70, "stone": 24, "food": 84}, true)
	for fire: Dictionary in Rules.SaltCoast.campfire_chain(s.map, s.hearth, s.beacon.cell):
		var issue := Fixtures.build(s, "campfire", fire)
		_expect(not issue, "campfire connection " + issue)
	_key(KEY_E)
	_key(KEY_ENTER)
	await _watch_cart("supplies")
	_expect(not ui.panel and not Rules.beacon_site(s).is_empty(), "restore by keyboard")
	if failed:
		return
	_key(KEY_E)
	_expect(Rules.beacon_site(s).has("paused"), "interact to pause")
	_key(KEY_E)
	_expect(not Rules.beacon_site(s).has("paused"), "resume construction")
	Fixtures.finish(s)
	await _both_views("unlit")
	_pad(JOY_BUTTON_A)
	_expect(ui.panel == "beacon" and not ui.rows[0].issue.is_empty(), "explain missing relic")
	await _capture("missing-relic")
	_pad(JOY_BUTTON_B)
	s.stock.relic = 1
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_A)
	await _watch_cart("beacon_relic")
	_expect(Rules.beacon_lit(s), "light beacon on arrival")
	if failed:
		return
	_pad(JOY_BUTTON_A)
	await _capture("first-boat")
	_pad(JOY_BUTTON_A)
	_expect(not ui.panel and not s.beacon.pending.is_empty(), "dispatch by gamepad")
	if failed:
		return
	for tick in 130:
		app.frame(0.1)
	await _both_views("inbound")
	for tick in 98:
		app.frame(0.1)
	_expect(s.beacon.rescued == 1 and not Rules.free_beds(s), "first family ashore")
	await _both_views("arrival")
	s.day = 6
	_pad(JOY_BUTTON_A)
	_expect(ui.rows[0].issue == "Need 2 free beds · 0 free", "full beds")
	await _capture("full-beds")
	_pad(JOY_BUTTON_B)
	ui.open("council")
	ui.select_tab(Menus.Tab.PEOPLE)
	await _capture("people")
	ui.open("travel")
	await _capture("departure-warning")
	ui.open("guide")
	_pad(JOY_BUTTON_DPAD_LEFT)
	await _capture("guide")
	ui.open("")
	s.effects.clear()
	s.news.clear()
	app.overlay.feed.rows.clear()
	for i in 2:
		_expect(not Fixtures.build(s, "house", Rules.suggested_site(s, "house")), "Cottage")
	s.beacon.rescued = 3
	s.day = Rules.NIGHTS
	s.clock = Rules.TIDE_ORDER_LIMIT - Rules.STEP
	s.waves = Rules._day_waves(s)
	ui.options.shapes = true
	await _both_views("ready")
	_key(KEY_M)
	await _capture("ready-map")
	_key(KEY_M)
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_A)
	var stock: Dictionary = s.stock.duplicate()
	var clock: float = s.clock
	_expect(ui.panel == "evacuation" and ui.index == 0, "safe confirmation default")
	app.frame(0.1)
	app.controller_changed(0, false)
	app.suspend()
	_pad(JOY_BUTTON_A)
	app.suspended = false
	_expect(ui.panel == "evacuation" and s.clock == clock and s.stock == stock, "focus loss and disconnect stay paused")
	await _capture("confirm")
	_pad(JOY_BUTTON_B)
	_expect(ui.panel == "beacon" and s.stock == stock and not s.beacon.committed, "cancel evacuation")
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_DPAD_DOWN)
	await _capture("commit")
	_click(_target("index", 1))
	_expect(not ui.panel and s.beacon.committed, "commit by pointer")
	if failed:
		return
	s.clock = Rules.DUSK + 46
	s.waves.clear()
	s.beacon.departed = 1
	s.beacon.boarding = 6.5
	s.hearth.hp -= 34
	Rules.spawn_raid(s, 1, false, [{"x": point.x + 18, "y": point.y + 33}], true)
	await _both_views("contested")
	s.enemies.clear()
	await _both_views("boarding")
	s.beacon.boarding = Rules.BOARD_SECONDS - Rules.STEP
	Rules.advance_crossing(s)
	s.effects.back().life = 2.3
	await _both_views("departure")
	s.effects.clear()
	s.clock = Rules.CYCLE
	s.status = "lost"
	ui.open("lost")
	await _capture("tide")
	s.status = "won"
	s.day += 1
	s.clock = 0.0
	s.beacon.departed = 3
	ui.open("won")
	await _capture("victory")
	_click(_target("index", 0))
	_expect(s.endless and s.status == "playing", "keep playing")
	await _both_views("empty-landing")
	s.beacon.committed = false
	s.beacon.departed = 0
	s.status = "won"
	s.endless = false
	ui.open("won")
	await _capture("king")
	ui.to_title()
