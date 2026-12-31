extends SceneTree

# Use real window coordinates so the native stretch and letterbox transforms are exercised.
const Main = preload("res://main.tscn")
const Desktop = preload("res://platform/desktop.gd")
const Hud = preload("res://ui/hud.gd")
const Menus = preload("res://ui/menus.gd")
const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Riverlands = preload("res://tests/sim/riverlands.gd")

var app: Node
var captures := ProjectSettings.globalize_path("res://../output/godot-captures/ui")
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failed = true
		printerr("FAIL: ", root.size, " ", label)


func _capture(label: String) -> void:
	app.frame(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var filename := "%s-%dx%d.png" % [label, root.size.x, root.size.y]
	var image := root.get_texture().get_image()
	_expect(image.save_png(captures.path_join(filename)) == OK, "capture " + filename)


func _visit_finished() -> void:
	var s: Dictionary = app.ui.game
	Fixtures.finish(s)
	s.hero.x = s.buildings.back().x
	s.hero.y = s.buildings.back().y
	_key(KEY_E)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _hover(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	_send(motion)


func _mouse_button(pos: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT, shift := false) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.shift_pressed = shift
	click.position = pos
	click.pressed = pressed
	_send(click)


func _click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, shift := false) -> void:
	for pressed in [true, false]:
		_mouse_button(pos, pressed, button, shift)


func _finish_zoom() -> void:
	for tick in ceili(app.ui.ZOOM_DURATION / 0.1):
		app.frame(0.1)


func _target(field: String, value: Variant) -> Vector2:
	var ratio := root.size.x / 1280.0
	for hit: Dictionary in app.ui.targets:
		if hit.get(field) == value:
			var center: Vector2 = hit.rect.get_center()
			_expect(Rect2(0, 0, 1280, 720).encloses(hit.rect), "target inside interface")
			return center * ratio + Vector2(0, (root.size.y - 720 * ratio) * 0.5)
	_expect(false, "missing %s target %s in %s" % [field, value, app.ui.panel])
	return Vector2.ZERO


func _building_pos(kind: String) -> Vector2:
	var index: int = app.ui.rows.find_custom(func(row): return row.kind == kind)
	return _target("index", index)


func _wait_for_journey(capture := "") -> void:
	_expect(not app.overlay.loading.is_empty() and not app.ui.targets, "loading blocks input")
	if not app.overlay.loading:
		return
	if capture:
		_key(KEY_ESCAPE)
		await _capture(capture)
	if app.overlay.loading:
		await app.journey_ready


func _research_pos(id: int) -> Vector2:
	var ratio := root.size.x / 1280.0
	var center: Vector2 = app.ui.research_map.screen_rect(id).get_center()
	return center * ratio + Vector2(0, (root.size.y - 720 * ratio) * 0.5)


func _key(code: int, frames := 0) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = pressed
		_send(key)
		if pressed:
			for tick in frames:
				app.frame(0.1)


func _run() -> void:
	var scenarios := {
		"hud": _hud, "primary": _primary, "clearings": _clearings, "plants": _plants,
		"fishing": _fishing, "hunting": _hunting, "industry": _industry, "campfire": _campfire,
		"fortifications": _fortifications, "travelers": _travelers, "tavern": _tavern,
		"chapel": _chapel, "altars": _altars, "cantor": _cantor, "ashlands": _ashlands,
		"ash_food": _ash_food, "salt_coast": _salt_coast, "riverlands": _riverlands,
		"expedition": _expedition, "depot": _depot,
	}
	var args := OS.get_cmdline_user_args()
	var available := ["core", "zoom"] + scenarios.keys()
	if args == PackedStringArray(["--list"]):
		print("Available pointer checks: ", ", ".join(available))
		quit(0)
		return
	if args.size() > 1 or (args.size() == 1 and args[0] not in available):
		printerr("Select one pointer check: ", ", ".join(available))
		quit(1)
		return
	var focus := "" if args.is_empty() else args[0]
	if DisplayServer.get_name() == "headless":
		printerr("Pointer tests need a display.")
		quit(1)
		return
	create_timer(60).timeout.connect(func(): printerr("Pointer tests timed out"); quit(1))
	DirAccess.make_dir_recursive_absolute(captures)
	AudioServer.set_bus_mute(0, true)
	app = Main.instantiate()
	app.platform = Desktop.new("user://pointer-test-%d" % Time.get_ticks_usec())
	app.manual_clock = true
	app.initial_seed = 471064
	root.add_child(app)
	_expect(root.mode == Window.MODE_FULLSCREEN, "first launch should be borderless fullscreen")
	_key(KEY_F)
	_expect(root.mode == Window.MODE_WINDOWED and not app.platform.load_settings().fullscreen, "F saves windowed mode")
	_expect(root.size == Vector2i(1280, 720), "first windowed size should exclude the frame")
	var sizes := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 960)]
	if scenarios.has(focus):
		sizes.resize(2 if focus in ["depot", "hud"] else 1)
	for dimensions: Vector2i in sizes:
		root.size = dimensions
		await process_frame
		_key(KEY_F)
		_key(KEY_F)
		await process_frame
		_expect(root.size == dimensions, "fullscreen toggle should preserve " + str(dimensions))
		if scenarios.has(focus):
			await scenarios[focus].call()
		else:
			await _route(focus == "zoom")
			if not focus and not failed and dimensions == Vector2i(1280, 720):
				await _scenarios(scenarios)
		if failed:
			quit(1)
			return
		print("Pointer checks passed at ", root.size, " (" + focus + ")" if focus else "")
	app.platform.quit()


func _route(zoom_only: bool) -> void:
	var ui: RefCounted = app.ui
	var ratio := root.size.x / 1280.0
	var offset := Vector2(0, (root.size.y - 720 * ratio) * 0.5)
	ui.open("title")
	await _capture("title")
	_hover(Vector2(248, 473) * ratio + offset)
	_expect(ui.rows[ui.index].name == "Settings", "hover changed focus")
	_click(Vector2(248, 361) * ratio + offset)
	_expect(ui.panel == "select", "click opens hero selection once")
	await _capture("hero")
	_click(Vector2(800, 544) * ratio + offset)
	_expect(ui.map_size == Rules.SMALL_MAP and ui.seed == 471064, "click to change map size without rerolling")
	await _capture("hero-small")
	_click(Vector2(640, 200) * ratio + offset)
	await _wait_for_journey("loading-new")
	_expect(ui.game and ui.game.hero.kind == "ember" and Rules.map_size(ui.game.map) == Rules.SMALL_MAP, "choose Ember on a small map")
	_click(Vector2(640, 360) * ratio + offset, MOUSE_BUTTON_RIGHT)
	_expect(ui.panel.is_empty(), "right-click during play must not open a menu")
	if failed:
		return

	await _capture("wide")
	var center := Vector2(640, 360) * ratio + offset
	if offset.y > 0:
		_click(Vector2(400, offset.y / 2), MOUSE_BUTTON_WHEEL_UP)
		_expect(ui.options.zoom == 100, "letterbox must ignore zoom")
	_click(center, MOUSE_BUTTON_WHEEL_DOWN)
	_finish_zoom()
	await _capture("zoom-90")
	_expect(ui.options.zoom == 90 and app.platform.load_settings().zoom == 90, "wheel zooms out and saves while scouting")
	_expect(app.world.view.size.is_equal_approx(Vector2(1280, 720) / 0.9), "90% shows the wider world")
	_click(center, MOUSE_BUTTON_WHEEL_UP)
	_finish_zoom()
	_expect(ui.options.zoom == 100, "one wheel step returns to Wide")
	_click(_target("action", "accept"))
	_expect(ui.game.hearth != null, "wide interaction lights the hearth")
	_key(KEY_E)
	_expect(ui.on_research_tab(), "E at the hearth opens Research")
	await _capture("hearth-research")
	_click(Vector2(394, 32) * ratio + offset)
	_expect(ui.panel == "council" and ui.tab == Menus.Tab.PEOPLE, "click People from Research")
	_key(KEY_ESCAPE)
	await _capture("settled")
	ui.game.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	_click(Vector2(1190, 45) * ratio + offset)
	_expect(ui.speed == 1, "the old clock position is clear")
	_click(Vector2(1140, 650) * ratio + offset)
	_expect(ui.speed == 2, "click the sky to toggle speed")
	_click(Vector2(1275, 715) * ratio + offset)
	_expect(ui.speed == 1, "click the lower right of the clock to restore speed")
	_hover(Vector2(72, 694) * ratio + offset)
	await _capture("mouse-shortcuts")
	_click(_target("action", "build"))
	_expect(ui.panel == "build", "wide construction shortcut")
	await _capture("construction")
	var camera: Vector2 = ui.camera
	_click(Vector2(327, 269) * ratio + offset)
	await _capture("placement")
	_expect(ui.panel == "place" and ui.camera == camera, "selecting a building keeps the wide view still")
	_expect(ui.cursor.x == ui.game.hearth.x - 336 and ui.cursor.y == ui.game.hearth.y - 96, "preview starts under the click even beyond build range")
	if failed:
		return
	var stock: Dictionary = ui.game.stock.duplicate()
	_click(Vector2(327, 239) * ratio + offset)
	_expect(ui.panel == "place" and ui.error_time and ui.game.stock == stock, "invalid click keeps placement open without charging")
	_hover(Vector2(699, 360) * ratio + offset)
	await _capture("placement-hover")
	_expect(ui.camera == camera and ui.cursor.x == ui.game.hearth.x + 48 and ui.cursor.y == ui.game.hearth.y, "preview follows the mouse after a rejected click")
	var anchor := Vector2(699, 360) * ratio + offset
	_click(anchor, MOUSE_BUTTON_WHEEL_UP)
	app.frame(0.1)
	await _capture("placement-zoom-moving")
	_expect(app.world.scale.x > 1.0 and app.world.scale.x < 1.25, "placement zoom eases in")
	_expect((ui.camera + Vector2(699, 360) / app.world.scale).is_equal_approx(camera + Vector2(699, 360)),
			"the world stays anchored under the wheel during zoom")
	_finish_zoom()
	await _capture("placement-zoom")
	_expect(ui.options.zoom == 125 and ui.cursor.x == ui.game.hearth.x + 48 and ui.cursor.y == ui.game.hearth.y,
			"wheel keeps the tile under the cursor")
	_expect(ui.panel == "place" and not ui.game.sites and ui.game.stock == stock, "zoom never confirms placement")
	_click(anchor, MOUSE_BUTTON_WHEEL_DOWN)
	_finish_zoom()
	_expect(ui.camera.is_equal_approx(camera), "reversing the placement zoom restores the camera")
	_click(Vector2(730, 378) * ratio + offset)
	_expect(not ui.panel and ui.game.sites.size() == 1 and ui.game.buildings.size() == 1, "one left-click starts a site and resumes play")
	if failed:
		return
	var farm: Dictionary = ui.game.sites.values()[0]
	_expect(farm.x == ui.game.hearth.x + 72 and farm.y == ui.game.hearth.y + 24, "reserve the clicked tile")
	_expect(ui.game.stock.wood == stock.wood - Rules.BUILDINGS.farm.cost.wood, "charge for one plantation")
	if zoom_only:
		app.frame(0)
		_aim_after_zoom(ratio, offset)
		_expect(app.platform.delete_game(ui.slot), "clear the zoom test journey")
		ui.leave()
		return
	for tick in 35:
		app.frame(0.1)
	await _capture("building-wide")
	var remaining: float = farm.remaining
	for action in ["pause", "down", "down", "accept", "up", "up", "up", "up"]:
		ui.action(action)
	await _capture("frame-rate")
	_key(KEY_LEFT)
	_expect(ui.options.fps == 0 and Engine.max_fps == 0, "keyboard selects Uncapped")
	_expect(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "uncapped disables VSync")
	_key(KEY_LEFT)
	_expect(Engine.max_fps == 240 and app.platform.load_settings().fps == 240, "apply and save 240 FPS")
	_expect(ui.rows[8].name == "Show net food" and ui.rows[8].value == "Off", "net food starts hidden")
	_click(_target("index", 8))
	_expect(ui.rows[8].value == "On" and app.platform.load_settings().showNetFood, "click Show net food")
	_click(_target("index", 7))
	_expect(ui.options.showFps and app.platform.load_settings().showFps, "click Show FPS")
	for action in ["up", "right", "right", "up", "accept", "right", "right"]:
		ui.action(action)
	_expect(Engine.max_fps == 0 and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED, "Auto restores VSync")
	_expect(ui.options.zoom == 200 and app.platform.load_settings().zoom == 200, "select and save Close")
	_finish_zoom()
	await _capture("settings-zoom")
	for action in ["back", "back"]:
		ui.action(action)
	_expect(farm.remaining == remaining, "menus pause construction")
	for tick in 20:
		app.frame(0.1)
	await _capture("building-close")
	for tick in 35:
		app.frame(0.1)
	_expect(not ui.game.sites and ui.game.buildings.size() == 2 and ui.game.stock.wood == stock.wood - Rules.BUILDINGS.farm.cost.wood, "complete the plantation once")
	await _capture("fps")
	camera = ui.camera
	var pixel: float = 1.0 / (ratio * ui.world_scale())
	ui.game.hero.x += pixel
	ui.game.hero.y += pixel
	ui.action("build")
	await _capture("construction-close")
	_expect(ui.camera.is_equal_approx(camera + Vector2.ONE * pixel), "Close camera follows one display pixel on both axes")
	camera = ui.camera
	stock = ui.game.stock.duplicate()
	_click(_target("action", "accept"))
	_hover(Vector2(814, 529) * ratio + offset)
	await _capture("placement-close")
	_expect(ui.camera == camera and ui.cursor.x == ui.game.hearth.x + 72 and ui.cursor.y == ui.game.hearth.y + 96, "Choose site follows the mouse without panning in Close")
	_click(Vector2(820, 396) * ratio + offset)
	_expect(ui.panel == "place" and ui.error_text == "Site occupied" and ui.cursor.x == farm.x and ui.cursor.y == farm.y, "Close click checks the occupied tile")
	if offset.y > 0:
		_click(Vector2(400, offset.y / 2), MOUSE_BUTTON_RIGHT)
		_expect(ui.panel == "place", "letterbox must ignore right-click")
	_hover(Vector2(100, 360) * ratio + offset)
	_key(KEY_RIGHT)
	_expect(not Rules.site_error(ui.game, ui.cursor), "keyboard can resume placement from a distant mouse tile")
	_hover(Vector2(814, 529) * ratio + offset)
	_expect(ui.cursor.y == ui.game.hearth.y + 96, "mouse resumes tracking after keyboard placement input")
	_click(Vector2(700, 120) * ratio + offset, MOUSE_BUTTON_RIGHT)
	_expect(ui.panel == "build" and ui.game.stock == stock and ui.game.buildings.size() == 2, "right-click cancels without building or charging")
	ui.action("back")
	for tick in (Rules.FIRST_VISITOR + 15) * 10:
		app.frame(0.1)
	await _capture("arrival-close")
	_expect(not ui.panel and ui.game.elapsed > Rules.FIRST_VISITOR, "arrival does not stop the clock")
	_click(_target("action", "visitor"))
	_expect(ui.panel == "visitor", "click Close traveler in the feed")
	for action in ["back", "pause", "down", "down", "accept", "up", "up", "left"]:
		ui.action(action)
	_expect(not ui.options.showNetFood and not app.platform.load_settings().showNetFood, "hide net food with left")
	for action in ["up", "accept", "up", "up", "left", "left", "left", "back", "back"]:
		ui.action(action)
	_expect(ui.options.zoom == 100, "return to Wide with left")
	_finish_zoom()
	await _capture("arrival-wide")
	_click(_target("action", "visitor"))
	_expect(ui.panel == "visitor", "click Wide notice after deferring")
	_click(Vector2(640, 360) * ratio + offset, MOUSE_BUTTON_RIGHT)
	ui.action("council")
	ui.action("map")
	ui.action("map")
	await _capture("research")
	var menu_time: float = ui.game.elapsed
	var start := _research_pos(Rules.Tech.SOWING)
	var drag := InputEventMouseButton.new()
	drag.button_index = MOUSE_BUTTON_LEFT
	drag.position = start
	drag.pressed = true
	_send(drag.duplicate())
	drag.position -= Vector2(320, 0) * ratio
	_hover(drag.position)
	drag.pressed = false
	_send(drag)
	_expect(ui.on_research_tab() and not ui.game.hearth.has("research") and ui.research_map.offset.x == 320,
		"drag a ready project without starting it")
	await _capture("research-panned")
	_click(start, MOUSE_BUTTON_WHEEL_UP, true)
	app.frame(0.03)
	await _capture("research-moving")
	_click(_research_pos(Rules.Tech.BOUNTY))
	_expect(ui.rows[ui.index].tech == Rules.Tech.BOUNTY, "hit a moving node")
	_click(start, MOUSE_BUTTON_WHEEL_UP, true)
	_click(start, MOUSE_BUTTON_WHEEL_DOWN)
	_click(start, MOUSE_BUTTON_WHEEL_DOWN)
	_expect(ui.options.zoom == 100, "research scrolling does not zoom the world")
	app.frame(0.03)
	_expect(ui.research_map.offset.x > 0 and ui.research_map.offset.x < 320 and ui.research_map.offset.y > 0, "smooth pan")
	for tick in 5:
		app.frame(0.1)
	await _capture("research-scrolled")
	_expect(ui.game.elapsed == menu_time, "panning advanced the world")
	_hover(_research_pos(Rules.Tech.LEGACY))
	_expect(ui.rows[ui.index].tech == Rules.Tech.LEGACY, "hover the hero's final upgrade")
	_click(_research_pos(Rules.Tech.TALENT))
	_expect(ui.on_research_tab() and ui.rows[ui.index].tech == Rules.Tech.TALENT and not ui.game.hearth.has("research"), "locked research label")
	await _capture("research-locked")
	_click(_research_pos(Rules.Tech.ORIGIN) - Vector2(96, 0) * ratio)
	_expect(not ui.panel and ui.game.hearth.has("research"), "start Fire craft from the icon")
	if failed:
		return
	for tick in Rules.Tech.NODES[0].seconds * 10:
		app.frame(0.1)
	_key(KEY_C)
	_key(KEY_A)
	await _capture("research-unlocked")
	_click(_research_pos(Rules.Tech.BEACONS))
	_expect(not ui.panel and ui.game.hearth.research.id == Rules.Tech.BEACONS, "start Beacons")
	for tick in 25:
		app.frame(0.1)
	await _capture("research-hearth")
	_click(_target("action", "speed"))
	await _capture("research-double-speed")
	_click(_target("action", "speed"))
	_key(KEY_C)
	_key(KEY_A)
	await _capture("research-active")
	_click(Vector2(282, 32) * ratio + offset)
	_expect(ui.panel == "council" and ui.tab == Menus.Tab.WORK, "click Work from Research")
	for action in ["back", "pause", "down", "accept"]:
		ui.action(action)
	await _capture("foraging-guide")
	ui.action("right")
	await _capture("survival")
	ui.action("right")
	await _capture("controls")
	ui.to_title()
	_expect(ui.rows[ui.index].name == "Continue", "save and return")
	await _capture("continue")
	_click(Vector2(248, 473) * ratio + offset)
	await _capture("journeys")
	_click(Vector2(430, 365) * ratio + offset)
	await _wait_for_journey("loading-save")
	_expect(ui.game and ui.game.hero.kind == "ember" and ui.game.hearth, "click to load the settlement")
	if failed:
		return
	_aim_after_zoom(ratio, offset)
	await _gather()
	ui.to_title()
	await _capture("reloaded")
	_click(Vector2(248, 473) * ratio + offset)
	await _capture("journeys-reloaded")
	_click(Vector2(985, 365) * ratio + offset)
	_expect(ui.panel == "delete" and ui.index == 0, "click Delete opens confirmation")
	await _capture("delete")
	_click(_target("index", 1))
	_expect(ui.panel == "journeys" and not ui.rows, "confirm deletion of the last journey")
	await _capture("journeys-empty")
	_click(_target("action", "back"))
	_expect(ui.panel == "title" and ui.rows[0].name == "New Journey", "back to a title without Continue")


func _aim_after_zoom(ratio: float, offset: Vector2) -> void:
	var ui: RefCounted = app.ui
	var h: Dictionary = ui.game.hero
	var center := Vector2(640, 360) * ratio + offset
	_click(center, MOUSE_BUTTON_WHEEL_UP)
	_expect(ui.options.zoom == 125, "zoom before aiming")
	var hand: Vector2 = (Vector2(h.x, h.y - 10) - ui.camera) * ui.world_scale()
	_click((hand + Vector2(-130, -65)) * ratio + offset)
	app.frame(0.04)
	_expect(h.has("bolt") and Vector2(h.bolt.dx, h.bolt.dy).distance_to(Vector2(-2, -1).normalized()) < 0.02,
			"world click aims immediately after zoom through the window stretch")
	_click(center, MOUSE_BUTTON_WHEEL_DOWN)
	_finish_zoom()


func _scenarios(scenarios: Dictionary) -> void:
	for scenario: Callable in scenarios.values():
		await scenario.call()
		if failed:
			return

	var ui: RefCounted = app.ui
	ui.open("journeys")
	await _capture("journeys-full")
	_click(Vector2(550, 170), MOUSE_BUTTON_WHEEL_UP)
	_expect(ui.index == ui.rows.size() - 1 and ui.index >= 7, "scroll to older journeys")
	await _capture("journeys-older")
	_hover(Vector2(550, 170))
	_expect(ui.index == ui.rows.size() - 7 and ui.index == ui.first_journey, "hover keeps scrolled rows in place")
	for journey: Dictionary in ui.journeys:
		app.platform.delete_game(journey.slot)
	ui.to_title()


func _primary() -> void:
	var ui: RefCounted = app.ui
	for kind: String in Rules.HEROES:
		ui.start_fresh(kind, 471064)
		ui.options.zoom = 200
		_key(KEY_E)
		var s: Dictionary = ui.game
		s.hero.y -= 96
		var at := Vector2(s.hero.x, s.hero.y)
		var dir := Vector2(4, -1).normalized()
		for distance: int in [-44, 66, 94]:
			var pos := at + dir * distance
			s.enemies.append(Rules.actor("wolf", {"x": pos.x, "y": pos.y}, 80))
		await _capture(kind + "-ready")
		var point: Vector2 = (at - Vector2(0, 10) - ui.camera + dir * 100) * ui.world_scale()
		_mouse_button(point, true)
		for i in 3:
			app.frame(0.1)
		await _capture(kind + "-charging")
		for i in 3:
			app.frame(0.1)
		_expect(s.enemies[1].hp == 80 and s.hero.get("drawTime", 0) == Rules.DRAW_TIME,
				"hold must charge without attacking as " + kind)
		await _capture(kind + "-aim")
		_mouse_button(point, false)
		app.frame(0.1)
		if kind == "ember":
			await _capture("ember-flight")
			app.frame(0.1)
		await _capture(kind + "-strike")
		_expect(s.enemies[0].hp == 80 and s.enemies[1].hp < 80 and (s.enemies[2].hp < 80) == (kind != "warden"),
				"aim past the closer wolf and hit only foes in reach as " + kind)
		ui.options.zoom = 100
		for i in 5:
			app.frame(0.1)
		_mouse_button(Vector2(860, 305), true)
		for i in 6:
			app.frame(0.1)
		await _capture(kind + "-aim-wide")
		var steady: float = app.world._overlay._aim_opacity
		_key(KEY_S, 1)
		app.frame(Rules.STEP * 0.5)
		_expect(app.world._ui.aim.is_equal_approx(dir) and ui.attack_direction().normalized().is_equal_approx(dir),
				"held attack and release stay on the pointer between movement ticks as " + kind)
		_hover(Vector2(640, 220))
		app.frame(0.1)
		_expect(steady > 0 and app.world._overlay._aim_opacity > steady,
				"turning should brighten a faded attack guide as " + kind)
		_key(KEY_ESCAPE)
		_mouse_button(Vector2(860, 305), false)
		_key(KEY_ESCAPE)
		app.frame(0.1)
		_expect(not ui.attack_source and not s.hero.cooldown, "pause must cancel the drawn attack")
		ui.to_title()


func _hud() -> void:
	var ui: RefCounted = app.ui
	var ratio := root.size.x / 1280.0
	ui.start_fresh("cantor", 42)
	ui.options.zoom = 200
	_key(KEY_E)
	var s: Dictionary = ui.game
	s.stock = {"wood": 40, "stone": 19, "food": 10.0, "relic": 1, "cart": 0}
	s.hero.hp = 83
	for i in Rules.capacity(s) - s.people.size():
		Rules.add_settler(s, s.hearth)
	var net_food: bool = ui.options.showNetFood
	ui.options.showNetFood = true
	s.clock = Rules.DUSK * 0.5
	await _capture("hud-noon")
	_click(Vector2(5, 715) * ratio)
	_expect(ui.panel == "council", "click the lower left of the workforce to open Council")
	_key(KEY_ESCAPE)
	_hover(Vector2(640, 360) * ratio)
	s.clock = Rules.DUSK - 5.0
	await _capture("hud-sunset")
	s.clock = (Rules.DUSK + Rules.CYCLE) * 0.5
	await _capture("hud-night")
	s.clock = 0.0
	ui.options.showNetFood = net_food
	Fixtures.build(s, "tower", {"x": s.hearth.x + 48, "y": s.hearth.y})
	Fixtures.build(s, "barracks", {"x": s.hearth.x, "y": s.hearth.y - 48})
	Rules.train(s, "guard")
	s.hero.x += 48
	var guard: Dictionary = s.people[0]
	Rules.post_troop(s, s.buildings[1], guard)
	guard.x = s.hero.x
	guard.y = s.hero.y
	Rules.trigger_raid(s)
	s.hero.charge = Rules.ULTIMATE_KILLS - 1
	for tick in 9:
		app.frame(0.1)
	_expect(not Rules.lookout_report(s).is_empty(), "staffed tower reports the approaching raid")
	await _capture("hud-raid-close")
	_expect(not ui.targets.any(func(hit): return hit.get("action") in ["rally", "dodge"]), "hidden shortcuts must leave the world clickable")
	s.enemies.append(Rules.actor("husk", {"x": s.hero.x + 60, "y": s.hero.y}, 180))
	_click(_target("action", "ultimate"))
	_expect(s.hero.charge == Rules.ULTIMATE_KILLS - 1 and not s.hero.has("ultimate"), "partial charge stays banked")
	for action: String in ["power", "skill_two", "skill_one"]:
		_click(_target("action", action))
	_hover(Vector2(72, 694) * ratio)
	await _capture("hud-shortcuts")
	_click(_target("action", "dodge"))
	_hover(Vector2(640, 360) * ratio)
	for tick in 8:
		app.frame(0.1)
	_expect(s.hero.power > 20 and s.hero.dodge > 0 and s.hero.skillOne > 0 and s.hero.skillTwo > 0,
			"Close clicks trigger Toll, Vortex, Fork and Dodge")
	_expect(not ui.attack_source and not s.hero.cooldown, "HUD clicks must not fire a primary")
	ui.pad = true
	var shapes: bool = ui.options.shapes
	ui.options.shapes = false
	await _capture("hud-cooldown")
	ui.options.shapes = true
	s.hero.charge = Rules.ULTIMATE_KILLS
	for tick in 4:
		app.frame(0.1)
	await _capture("hud-raid-200")
	var targets: Array = ui.targets.duplicate(true)
	for zoom: int in [150, 125, 90, 100]:
		ui.options.zoom = zoom
		await _capture("hud-raid-%d" % zoom)
		_expect(ui.targets == targets, "zoom %d moved HUD targets" % zoom)
	await _capture("hud-raid-wide")
	_click(_target("action", "ultimate"))
	_expect(s.hero.has("ultimate") and not s.hero.charge, "Wide click spends Requiem")
	for kind: String in s.stock:
		s.stock[kind] = 0
	Rules._damage(s.hearth, 15)
	for tick in 14:
		app.frame(0.1)
	await _capture("hud-empty")
	ui.open("guide")
	await _capture("hud-guide")
	_click(Vector2(910, 76) * ratio)
	_expect(ui.tab == 3, "click directly from Settling to Combat")
	ui.pad = true
	await _capture("combat-guide")
	ui.options.shapes = shapes
	ui.pad = false
	s.tech = range(Rules.Tech.NODES.size())
	for crop: String in Rules.PLANTS:
		s.hearth.get_or_add("saplings", {})[crop] = 2
	ui.open("build")
	await _capture("construction-full")
	for i in ui.rows.size():
		_hover(_target("index", i))
		_expect(ui.index == i, "each unlocked building and sapling has a distinct hover target")
	_key(KEY_RIGHT)
	_expect(ui.rows[ui.index].kind == "berries", "wrap within saplings")
	_key(KEY_DOWN)
	_expect(ui.rows[ui.index].kind == "farm", "wrap to food")

	s.hero.hp = 0
	s.status = "lost"
	ui.open("lost")
	await _capture("defeat")
	_click(_target("index", 0))
	app.suspend()
	app.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait_for_journey("loading-retry")
	_expect(ui.panel == "pause" and ui.game.seed == 42 and not ui.game.elapsed, "retry pauses after focus loss while loading")
	ui.to_title()


func _ashlands() -> void:
	var ui: RefCounted = app.ui
	ui.open("select")
	await _capture("ashlands-select")
	_click(Vector2(320, 544))
	_expect(ui.region == "ashlands" and ui.seed == 471064, "click to switch region without rerolling")
	_key(KEY_C)
	await _capture("ashlands-heroes")
	_click(Vector2(640, 200))
	await _wait_for_journey()
	var s: Dictionary = ui.game
	_expect(Rules.is_ashlands(s.map) and s.hero.kind == "ember", "start in the rift")
	if failed:
		return
	await _capture("ashlands-wide")
	_key(KEY_E)
	for project in [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.HUNTING]:
		_key(KEY_E)
		app.frame(0)
		await process_frame
		await RenderingServer.frame_post_draw
		_hover(_research_pos(project))
		await _capture("ashlands-research-%d" % s.tech.size())
		_click(_research_pos(project))
		for tick in 60:
			app.frame(0.1)
	_expect(Rules.Tech.HUNTING in s.tech, "research Hunting")
	if failed:
		return
	_key(KEY_M)
	await _capture("ashlands-map")
	_key(KEY_M)
	s.stock.wood = 24
	_key(KEY_B)
	await _capture("ashlands-hut-build")
	_click(_building_pos("hunting_hut"))
	var site := Rules.suggested_site(s, "hunting_hut")
	var point: Vector2 = (Vector2(site.x, site.y) - ui.camera) * ui.world_scale()
	_hover(point)
	await _capture("ashlands-hut-preview")
	_expect(ui.panel == "place" and ui.cursor.kind == "hunting_hut" and Rules.prey_in_range(s, ui.cursor), "preview the hunting grounds")
	if failed:
		return
	_click(point)
	_visit_finished()
	_expect(ui.panel == "hunting_hut" and ui.rows[0].issue, "empty hut needs an archer")
	if failed:
		return
	var hut: Dictionary = ui.post
	await _capture("ashlands-hut-empty")
	_key(KEY_ESCAPE)
	Fixtures.build(s, "archery", Rules.suggested_site(s, "archery"))
	Rules.train(s, "archer")
	ui.options.zoom = 200
	app.clock.reset()
	_key(KEY_E)
	await _capture("ashlands-hut-post")
	_click(_target("index", 0))
	_expect(not ui.panel and Rules.posted_troop(s, hut, "hunter") == s.people[0], "post the archer at the hut")
	if failed:
		return
	s.hero.x += 24
	s.hero.y += 15
	for tick in 10:
		app.frame(0.1)
	await _capture("ashlands-hunt")
	for tick in 80:
		app.frame(0.1)
		if s.people[0].attack:
			break
	_expect(s.wildlife.values().any(func(a): return not a.hp), "hunt game without a hero action")
	app.frame(0.1)
	await _capture("ashlands-shot")
	var hunter: Dictionary = s.people[0]
	var food: float = s.stock.food
	for tick in 100:
		app.frame(0.1)
		if hunter.carrying:
			break
	_expect(hunter.carrying == "food" and s.stock.food == food, "hunter collected the kill")
	if failed:
		return
	var kill: Dictionary = Rules.employed_at(s, hunter)
	await _capture("ashlands-hunter-return")
	for tick in 600:
		app.frame(Rules.STEP)
		if not hunter.carrying:
			break
	_expect(Rules.stored_food(s, hut) == Rules.Hunting.LIZARD_FOOD and s.stock.food == food, "meat waits at the hut")
	await _capture("ashlands-hut-delivery")
	_key(KEY_E)
	await _capture("ashlands-hut-recall")
	_key(KEY_ESCAPE)
	for tick in 60:
		app.frame(0.1)
		if Rules.worker(s, kill):
			break
	var hauler: Variant = Rules.worker(s, kill)
	_expect(hauler and hauler.kind == "settler" and s.stock.food == food, "settler collects the meat at the hut")
	for tick in 3:
		app.frame(0.1)
	await _capture("ashlands-meat-haul")
	s.hero.x = s.hearth.x - 18
	s.hero.y = s.hearth.y + 16
	s.tech.append(Rules.Tech.ORIGIN)
	s.stock.stone = 5
	_key(KEY_B)
	ui.focus(ui.rows.find_custom(func(row): return row.kind == "forge"))
	_key(KEY_E)
	_expect(ui.panel == "place" and Rules.magma_forge(s.map, ui.cursor), "suggest a heated forge")
	await _capture("ashlands-forge")
	_key(KEY_E)
	for tick in 180:
		app.frame(0.1)
	s.nextWeather = s.elapsed
	for tick in 150:
		app.frame(0.1)
	_expect(s.weather == "cinders" and s.buildings.back().kind == "forge", "cinders over the forge")
	await _capture("ashlands-cinders")
	s.clock = Rules.DUSK + 10.0
	for tick in 9:
		app.frame(0.1)
	await _capture("ashlands-night")
	ui.open("guide")
	await _capture("ashlands-guide")
	ui.options.zoom = 100
	ui.to_title()


func _ash_food() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("ember", 471064, "ashlands")
	var s: Dictionary = ui.game
	_key(KEY_E)
	ui.options.zoom = 200
	var plant: Dictionary = Rules.find_work(s, "ashroot")
	s.hero.x = plant.x
	s.hero.y = plant.y
	_key(KEY_E, 4)
	await _capture("ashlands-shoots")
	_key(KEY_DOWN)
	_key(KEY_B)
	await _capture("ashlands-dig")
	_expect(ui.rows[ui.index].get("dig", false) and ui.candidate().id == 2, "choose a digger")
	_key(KEY_ESCAPE)
	s.hero.x = s.hearth.x
	s.hero.y = s.hearth.y
	s.clock = Rules.Crab.FIRST_VISIT - Rules.STEP
	s.elapsed = s.clock
	app.frame(Rules.STEP)
	_expect(s.enemies and s.enemies[0].kind == "crab", "a magma crab comes ashore")
	if failed:
		return
	var crab: Dictionary = s.enemies[0]
	s.hero.x = crab.x - 4 * Rules.TILE
	s.hero.y = crab.y
	_expect(Rules.land(s.map, s.hero.x, s.hero.y), "dry approach to the crab")
	_key(KEY_J)
	for tick in 12:
		app.frame(0.1)
	await _capture("ashlands-crab")
	for tick in 40:
		app.frame(0.1)
		if crab.attack > 0:
			break
	_expect(crab.attack > 0 and s.hero.hp < s.hero.maxHp, "crab closes and strikes")
	await _capture("ashlands-claws")
	for tick in 55:
		if s.enemies and not s.hero.cooldown:
			_key(KEY_J)
		app.frame(0.1)
	_expect(not s.enemies and not crab.hp, "manual firebolts finish the crab")
	await _capture("ashlands-shell")
	s.hero.x = s.hearth.x
	s.hero.y = s.hearth.y
	s.nextWeather = s.elapsed
	app.frame(0.1)
	for tick in 140:
		app.frame(0.1)
	var bloom: Dictionary = Rules.find_work(s, "bloom")
	s.hero.x = bloom.x
	s.hero.y = bloom.y + 2 * Rules.TILE
	_expect(Rules.land(s.map, s.hero.x, s.hero.y), "dry approach to the flowers")
	app.frame(0.1)
	await _capture("ashlands-blooms")
	_key(KEY_M)
	await _capture("ashlands-bloom-map")
	_key(KEY_M)
	_key(KEY_C)
	for i in 3:
		_key(KEY_DOWN)
	await _capture("ashlands-bloom-work")
	_expect(ui.rows[ui.index].kind == "bloom", "nearby blooms take priority in Work")
	_click(_target("index", ui.index))
	_expect(s.people[0].job and Rules.employed_at(s, s.people[0]).kind == "bloom", "click to gather blooms")
	ui.options.zoom = 100
	ui.to_title()


func _salt_coast() -> void:
	var ui: RefCounted = app.ui
	ui.open("select")
	_key(KEY_M)
	await _capture("coast-switch")
	_click(Vector2(320, 544))
	await _capture("coast-heroes")
	_click(Vector2(640, 200))
	await _wait_for_journey()
	var s: Dictionary = ui.game
	_expect(Rules.is_coast(s.map) and s.seed == 471064, "click to choose the Salt Coast")
	if failed:
		return
	await _capture("coast-wide")
	_key(KEY_E)
	ui.options.zoom = 200
	await _capture("coast-close")
	var seal: Dictionary = Rules.nearest(s.hero, s.wildlife.values().filter(func(a): return a.kind == "seal"))
	s.hero.x = seal.x + Rules.TILE * 2
	s.hero.y = seal.y
	await _capture("coast-seal")
	var outer: Dictionary = s.map.nodes.filter(func(n): return n.kind == "planks")[1]
	s.hero.x = outer.x
	s.hero.y = outer.y + Rules.TILE
	ui.options.zoom = 100
	await _capture("coast-strand")
	ui.options.zoom = 200
	var wreck: Dictionary = Rules.find_work(s, "planks")
	s.hero.x = wreck.x
	s.hero.y = wreck.y + Rules.TILE
	s.nextWeather = s.elapsed + 5.0
	for tick in 15:
		app.frame(0.1)
	await _capture("coast-gulls")
	_key(KEY_M)
	await _capture("coast-map")
	_key(KEY_M)
	for tick in 170:
		app.frame(0.1)
	_expect(s.weather == "gale", "a gale follows the gulls")
	await _capture("coast-gale")
	ui.options.zoom = 100
	await _capture("coast-gale-wide")
	_key(KEY_C)
	ui.focus(ui.rows.find_custom(func(row): return row.kind == "planks"))
	await _capture("coast-planks")
	_key(KEY_DOWN)
	await _capture("coast-mussels")
	_click(_target("index", ui.index))
	_expect(s.people[0].job and Rules.employed_at(s, s.people[0]).kind == "mussels", "click to gather mussels")
	ui.open("guide")
	ui.action("right")
	ui.action("right")
	await _capture("coast-guide")
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	s.stock.wood = 24
	_expect(not Fixtures.build(s, "tavern", Rules.suggested_site(s, "tavern")), "build a coastal Tavern")
	ui.open("tavern")
	await _capture("coast-tavern")
	ui.open("travel")
	ui.focus(1)
	await _capture("coast-riverlands")
	ui.to_title()


func _riverlands() -> void:
	var ui: RefCounted = app.ui
	ui.open("select")
	for i in 3:
		_key(KEY_M)
	await _capture("river-switch")
	_click(Vector2(320, 544))
	await _capture("river-heroes")
	_click(Vector2(640, 200))
	await _wait_for_journey()
	var s: Dictionary = ui.game
	_expect(Rules.is_riverlands(s.map) and s.seed == 471064, "click to choose Riverlands")
	if failed:
		return
	ui.options.zoom = 100
	await _capture("river-wide")
	s.hero.x = Rules.cell_center(s.map, s.map.forks[0][0]).x
	app.frame(0.1)
	await _capture("river-meadow")
	_key(KEY_E)
	s.nextWeather = s.elapsed + 5.0
	app.frame(0.1)
	_key(KEY_M)
	await _capture("river-map")
	_key(KEY_B)
	await _capture("river-route")
	_key(KEY_ESCAPE)
	_key(KEY_M)
	var fork := Rules.Riverlands.salmon_run(s, true)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FISHING]
	var bank := Riverlands._bank(s, fork)
	_expect(bank and not Fixtures.build(s, "fishery", bank), "build on the marked fork")
	if failed:
		return
	var hut: Dictionary = s.buildings.back()
	Rules.assign(s, hut)
	s.hero.x = bank.x
	s.hero.y = bank.y + Rules.TILE
	ui.options.zoom = 200
	await _capture("river-close")
	for tick in 130:
		app.frame(0.1)
	_expect(Rules.Riverlands.salmon_run(s) == fork, "cloudburst follows the marked fork")
	await _capture("river-salmon")
	ui.options.zoom = 100
	await _capture("river-storm")
	ui.open("guide")
	ui.action("right")
	ui.action("right")
	await _capture("river-guide")
	ui.to_title()


func _clearings() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 42)
	var s: Dictionary = ui.game
	await _capture("lakeside")
	_key(KEY_M)
	await _capture("clearings")
	_key(KEY_M)
	_key(KEY_D, 30)
	_key(KEY_S, 16)
	_expect(s.elapsed == 0 and not s.hearth, "scouting should cost no time")
	_key(KEY_E)
	_expect(s.hearth and Rules.distance(s.hearth, s.map.sites[1]) == 0, "walk to the second clearing and settle")
	ui.to_title()


func _gather() -> void:
	var ui: RefCounted = app.ui
	var s: Dictionary = ui.game
	var tree: Dictionary = Rules.find_work(s, "wood")
	s.hero.x = tree.x
	s.hero.y = tree.y
	app.frame(0.1)
	await _capture("gather-wide")
	_click(_target("action", "accept"))
	_expect(not ui.panel and Rules.worker(s, tree) != null, "click to dispatch a woodcutter")
	await _capture("gather-recall")
	_key(KEY_E)
	_expect(not Rules.worker(s, tree), "tap E to recall the woodcutter")
	ui.options.zoom = 200
	await _capture("gather-close")
	var prompt := _target("action", "accept")
	_mouse_button(prompt, true)
	app.frame(0.1)
	await _capture("gather-tap")
	app.frame(0.1)
	await _capture("gather-hold")
	for tick in 2:
		app.frame(0.1)
	_mouse_button(prompt, false)
	await _capture("gather-menu")
	_expect(ui.panel == "resource" and not Rules.worker(s, tree), "hold the prompt without assigning")
	_click(_target("index", 0))
	_expect(not ui.panel and Rules.worker(s, tree) != null, "confirm the selected worker")
	ui.options.zoom = 100


func _plants() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 42)
	var s: Dictionary = ui.game
	_key(KEY_E)
	var bush: Dictionary = Rules.find_work(s, "berries")
	s.hero.x = bush.x
	s.hero.y = bush.y
	_key(KEY_E, 4)
	await _capture("berry-bush")
	_expect(ui.rows[ui.index].action == "assign" and not ui.rows.back().action, "gather first and leave last")
	_click(_target("index", 1))
	_expect(ui.panel == "plant" and ui.error_text == "Research Farming" and bush.amount > 0, "locked uproot")
	_key(KEY_ESCAPE)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	_key(KEY_C)
	_key(KEY_A)
	_key(KEY_RIGHT)
	_key(KEY_UP)
	await _capture("green-thumb")
	_click(_research_pos(Rules.Tech.GREEN_THUMB))
	_expect(s.hearth.get("research", {}).get("id") == Rules.Tech.GREEN_THUMB, "start Green thumb")
	for tick in Rules.Tech.NODES[Rules.Tech.GREEN_THUMB].seconds * 30:
		Rules.advance_research(s)
	_key(KEY_E, 4)
	_key(KEY_DOWN)
	await _capture("uproot")
	_expect(ui.rows[ui.index].value == "Guaranteed sapling", "show Green thumb on Uproot")
	_click(_target("index", 1))
	_expect(not ui.panel and s.hearth.get("saplings", {}).get("berries") == 1, "recover a berry sapling")
	if failed:
		return
	s.hearth.saplings.bilberries = 1
	s.hearth.saplings.hazel = 1
	for tick in 9:
		app.frame(0.1)
	await _capture("uprooted")
	_expect(Hud.side_items(s).get("berries") == "1", "show recovered saplings in the side column")
	_expect(app.overlay.feed.rows.any(func(row):
		return row.accent == "+1" and row.title == "Berry bush" and not row.detail and row.icon == "berries"
	), "show the uprooted plant on one line")
	_key(KEY_B)
	_key(KEY_UP)
	await _capture("sapling")
	_click(_building_pos("berries"))
	var site := Rules.suggested_site(s, "berries")
	var point: Vector2 = (Vector2(site.x, site.y) - ui.camera) * ui.world_scale()
	_hover(point)
	await _capture("plant-preview")
	_click(point)
	_expect(not ui.panel and s.hearth.saplings.berries == 0, "place berry sapling")
	var items := Hud.side_items(s)
	_expect(not items.has("berries") and items.has("bilberries") and items.has("hazel"), "hide only the planted sapling")
	await _capture("planted")
	s.hero.x = site.x
	s.hero.y = site.y
	_key(KEY_E, 4)
	await _capture("growing")
	_expect(ui.panel == "plant" and not ui.rows[0].action, "bare plant defaults to leave")
	_key(KEY_ENTER)
	s.elapsed = s.map.nodes.back().ripeAt - Rules.STEP
	app.frame(Rules.STEP)
	_key(KEY_C)
	for i in 3:
		_key(KEY_DOWN)
	await _capture("forage")
	_expect(ui.rows[ui.index].target == s.map.nodes.back(), "Work selects ripe planted bush")
	_key(KEY_ESCAPE)
	for button: int in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_A]:
		for pressed in [true, false]:
			var event := InputEventJoypadButton.new()
			event.device = 0
			event.button_index = button
			event.pressed = pressed
			_send(event)
			if pressed and ui.gather_source:
				for tick in 4:
					app.frame(0.1)
	_expect(s.people[1].job == s.map.nodes.back().id, "pick the regrown berries with a gamepad")
	ui.to_title()


func _fishing() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("ember", 235)
	ui.game.stock.wood = 24
	ui.game.stock.stone = 7
	var s: Dictionary = ui.game
	_key(KEY_E)
	for project in [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FISHING]:
		_key(KEY_C)
		_key(KEY_A)
		await _capture("fishing-research-%d" % s.tech.size())
		_click(_research_pos(project))
		for tick in 60:
			app.frame(0.1)
	_expect(Rules.Tech.FISHING in s.tech, "research both steps to unlock the hut")
	if failed:
		return
	_key(KEY_B)
	await _capture("fishing-build")
	_click(_building_pos("fishery"))
	var site := Rules.suggested_site(s, "fishery")
	_click((Vector2(site.x, site.y) - ui.camera) * ui.world_scale())
	_visit_finished()
	_expect(ui.panel == "fishery", "place a hut on the bank")
	if failed:
		return
	var hut: Dictionary = ui.hut
	await _capture("fishing-hut")
	_click(_target("action", "build"))
	_click(_target("index", 0))
	_expect(s.people[1].job == hut.id, "cycle and assign a fisherman")
	_key(KEY_C)
	_key(KEY_A)
	await _capture("boatbuilding")
	_click(_research_pos(Rules.Tech.BOATBUILDING))
	s.hero.x = hut.x - 19
	s.hero.y = hut.y + 8
	var stored := false
	for tick in Rules.Tech.NODES[Rules.Tech.BOATBUILDING].seconds * 10:
		app.frame(0.1)
		if not stored and Rules.stored_food(s, hut):
			stored = true
			await _capture("fishing-stored")
			_key(KEY_E)
			await _capture("fishing-rack")
			_key(KEY_ESCAPE)
	_expect(stored, "a catch waits at the hut")
	s.hero.x = hut.x
	s.hero.y = hut.y
	_key(KEY_E)
	await _capture("fishing-upgrade")
	_click(_target("index", 0))
	_expect(hut.level == 2 and not hut.has("boat"), "upgrade the hut without a boat")
	await _capture("fishing-boat")
	_click(_target("index", 0))
	_expect(hut.get("boat", false) and not ui.panel, "buy a boat")
	for tick in 140:
		app.frame(0.1)
	await _capture("fishing-offshore")
	_key(KEY_C)
	_key(KEY_A)
	_key(KEY_LEFT)
	_key(KEY_DOWN)
	_expect(ui.rows[ui.index].tech == Rules.Tech.STOREKEEPING, "navigate to Storekeeping")
	await _capture("storekeeping")
	_click(_research_pos(Rules.Tech.STOREKEEPING))
	_expect(s.hearth.get("research", {}).get("id") == Rules.Tech.STOREKEEPING, "start Storekeeping")
	ui.to_title()


func _hunting() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 471064)
	var s: Dictionary = ui.game
	s.stock.wood = 20
	await _capture("grazing-before-settlement")
	_key(KEY_E)
	app.frame(0.1)
	_key(KEY_B)
	await _capture("hunting-tower")
	_key(KEY_ENTER)
	var site := Vector2(s.hearth.x + 120, s.hearth.y - 48)
	var point: Vector2 = (site - ui.camera) * ui.world_scale()
	_hover(point)
	await _capture("hunting-preview")
	_expect(ui.cursor.kind == "tower" and Rules.prey_in_range(s, ui.cursor).size() == 2, "hover over a deer and pheasant in bow range")
	_click(point)
	Fixtures.finish(s)
	_expect(not ui.panel and s.buildings.back().kind == "tower", "place hunting tower")
	if failed:
		return
	_key(KEY_B)
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	await _capture("archery-range")
	_click(_building_pos("archery"))
	var range_site := Rules.suggested_site(s, "archery")
	_click((Vector2(range_site.x, range_site.y) - ui.camera) * ui.world_scale())
	Fixtures.finish(s)
	_expect(not ui.panel and s.buildings.back().kind == "archery", "place an Archery Range")
	if failed:
		return
	s.hero.x = range_site.x
	s.hero.y = range_site.y
	_key(KEY_E)
	_expect(ui.panel == "train" and ui.rows[ui.index].kind == "archer", "open archer training at the range")
	await _capture("archer-training")
	_click(_target("index", 1))
	_expect(not ui.panel and s.people[0].kind == "archer", "train an archer without a Barracks")
	if failed:
		return
	s.hero.x = site.x
	s.hero.y = site.y + 16
	_key(KEY_E)
	_expect(ui.rows[ui.index].kind == "archer", "available archer precedes untrained roles")
	await _capture("hunting-post")
	_key(KEY_ENTER)
	var food: float = s.stock.food
	for tick in 29:
		app.frame(0.1)
	await _capture("hunting-shot")
	for tick in 81:
		app.frame(0.1)
	_expect(s.people.filter(func(p): return p.carrying == "food").size() == 2 and s.stock.food == food, "settlers bringing venison home")
	await _capture("hunting-return")
	for tick in 60:
		app.frame(0.1)
	_expect(s.stock.food == food + 2 * Rules.Hunting.FOOD, "deliver both catches")
	await _capture("hunting-delivery")
	ui.to_title()


func _industry() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("ember", 471064)
	var s: Dictionary = ui.game
	s.stock.wood = 24
	s.stock.stone = 7
	_key(KEY_E)
	for project in [Rules.Tech.TOOLCRAFT, Rules.Tech.MILLING, Rules.Tech.QUARRYING]:
		_key(KEY_C)
		_key(KEY_A)
		_key(KEY_RIGHT if s.tech.size() == 1 else KEY_DOWN)
		for tick in 5:
			app.frame(0.1)
		await _capture("industry-research-%d" % s.tech.size())
		_click(_research_pos(project))
		_expect(s.hearth.has("research"), "start industry project")
		if failed:
			return
		for tick in Rules.Tech.NODES[s.hearth.research.id].seconds * 30:
			Rules.advance_research(s)
	_expect(s.tech == [Rules.Tech.TOOLCRAFT, Rules.Tech.MILLING, Rules.Tech.QUARRYING], "research both Toolcraft branches")
	if failed:
		return
	_key(KEY_B)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	await _capture("mill")
	_click(_building_pos("mill"))
	var tree: Dictionary = Rules.find_work(s, "wood")
	var site := Rules.suggested_site(s, "mill")
	var point: Vector2 = (Vector2(site.x, site.y) - ui.camera) * ui.world_scale()
	_hover(point)
	await _capture("mill-preview")
	_click(point)
	Fixtures.finish(s)
	_expect(not ui.panel and s.buildings.back().kind == "mill", "place a Lumber Mill near trees")
	if failed:
		return
	_key(KEY_C)
	_key(KEY_DOWN)
	await _capture("mill-work")
	_key(KEY_ENTER)
	_key(KEY_B)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_LEFT)
	await _capture("quarry")
	_click(_building_pos("quarry"))
	await _capture("quarry-preview")
	_click((Vector2(ui.cursor.x, ui.cursor.y) - ui.camera) * ui.world_scale())
	_visit_finished()
	_expect(ui.panel == "quarry", "place the quarry against a mountain")
	if failed:
		return
	var quarry: Dictionary = ui.quarry
	quarry.amount = 2
	_key(KEY_B)
	await _capture("quarry-assign")
	_click(_target("index", 0))
	_expect(s.people[2].job == quarry.id and s.people[0].job == tree.id, "assign a miner and a woodcutter")
	ui.options.zoom = 200
	for tick in 50:
		app.frame(0.1)
	await _capture("industry-close")
	for tick in 300:
		app.frame(0.1)
		if not s.people[2].job:
			break
	_expect(not quarry.amount and not s.people[2].job, "quarry ran dry and released its miner")
	await _capture("quarry-exhausted")
	ui.options.zoom = 100
	s.hero.x = s.hearth.x
	s.hero.y = s.hearth.y
	app.frame(0)
	_key(KEY_B)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	await _capture("woodcutter-hut")
	_click(_building_pos("woodcutter_hut"))
	site = Rules.suggested_site(s, "woodcutter_hut")
	point = (Vector2(site.x, site.y) - ui.camera) * ui.world_scale()
	_hover(point)
	await _capture("woodcutter-hut-preview")
	_click(point)
	_visit_finished()
	var hut: Dictionary = s.buildings.back()
	_expect(hut.kind == "woodcutter_hut" and ui.panel == "council" and ui.rows[ui.index].target == Rules.find_work(s, "wood", hut), "assign timber near the Woodcutter's Hut")
	ui.to_title()


func _fortifications() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 471064, "ashlands")
	var s: Dictionary = ui.game
	s.stock.stone = 15
	_key(KEY_E)
	_key(KEY_B)
	await _capture("fortifications-tabs")
	_click(_target("tab", 1))
	await _capture("fortifications-build")
	_expect(ui.tab == 1 and ui.rows[0].kind == "wood_wall", "open Fortifications")
	if failed:
		return
	var camp := Vector2(s.hearth.x, s.hearth.y)
	var line := {
		"wood_wall": [Vector2(-3, 2), Vector2(-2, 2), Vector2(-1, 2), Vector2(1, 2), Vector2(2, 2)],
		"stone_wall": [Vector2(-1, -3), Vector2(0, -3), Vector2(1, -3), Vector2(2, -3), Vector2(2, -4)],
		"wood_gate": [Vector2(0, 2)],
		"stone_gate": [Vector2(2, -2)],
		"stone_bridge": [Vector2(3, -2), Vector2(4, -2), Vector2(5, -2), Vector2(6, -2)]
	}
	for kind: String in line:
		_click(_building_pos(kind))
		_expect(ui.panel == "place" and ui.cursor.kind == kind, "select " + kind)
		for tile: Vector2 in line[kind]:
			var screen: Vector2 = camp + tile * Rules.TILE - ui.camera
			_hover(screen)
			if kind == "stone_bridge" and tile.x == 4:
				await _capture("fortifications-preview")
			_click(screen)
			_expect(ui.cursor.get("queued", false) and not ui.error_time, "queue %s at %s" % [kind, tile])
		_click(Vector2(640, 360), MOUSE_BUTTON_RIGHT)
		await _capture("fortifications-" + kind)
		if failed:
			return
	_click(_building_pos("stone_tower"))
	var tower_site: Vector2 = camp + Vector2(-2, -3) * Rules.TILE - ui.camera
	_hover(tower_site)
	await _capture("fortifications-tower")
	_click(tower_site)
	_expect(not ui.panel and s.sites.size() == 17 and not s.elapsed, "place a tower against the planned wall")
	ui.options.zoom = 200
	for tick in 330:
		app.frame(0.1)
		if not s.sites:
			break
	_expect(s.map.structures.size() == 16 and not s.sites, "finish both defenses and span the rift")
	_expect(s.buildings.back().kind == "stone_tower", "finish the Stone Tower")
	for tick in 35:
		app.frame(0.1)
	await _capture("fortifications-close")
	_key(KEY_D, 2)
	_key(KEY_S, 4)
	_expect(Rules._index(s.map, s.hero.x, s.hero.y) == Rules._index(s.map, camp.x, camp.y + 2 * Rules.TILE), "walk into the gate")
	await _capture("fortifications-open")
	_key(KEY_E)
	await _capture("fortifications-inspect")
	_expect(ui.panel == "barrier", "inspect a gate")
	ui.options.zoom = 100
	ui.to_title()


func _depot() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 471064, "valley", Rules.SMALL_MAP)
	var s: Dictionary = ui.game
	ui.options.zoom = 100
	var ratio := root.size.x / 1280.0
	s.stock.wood = 24
	s.tech = [Rules.Tech.TOOLCRAFT, Rules.Tech.MILLING]
	_key(KEY_E)
	_key(KEY_E)
	_key(KEY_RIGHT)
	ui.research_map.advance(1.0)
	await _capture("cartwright")
	_click(_research_pos(Rules.Tech.CARTWRIGHT))
	_expect(s.hearth.has("research"), "select Cartwright after Milling")
	if failed:
		return
	s.hearth.research.remaining = Rules.STEP
	Rules.advance_research(s)
	_key(KEY_C)
	ui.focus(ui.rows.find_custom(func(row): return row.action == "make_cart"))
	await _capture("cart-work")
	_click(_target("index", ui.index))
	_expect(not ui.panel and s.stock.cart == 1, "build a cart from Work")
	var site := Vector2(s.hearth.x + 16 * Rules.TILE, s.hearth.y)
	s.hero.x = site.x
	s.hero.y = site.y + 24
	await _capture("cart-stock")
	_key(KEY_B)
	_key(KEY_DOWN)
	_key(KEY_LEFT)
	await _capture("storage-build")
	_click(_building_pos("storage"))
	var point: Vector2 = (site - ui.camera) * ui.world_scale() * ratio
	_hover(point)
	await _capture("storage-placement")
	_click(point)
	_expect(not ui.panel and s.sites.size() == 1 and not Hud.side_items(s).has("cart"), "place remote Storage and spend cart")
	if failed:
		return
	for tick in 360:
		Rules.step(s)
	await _capture("storage-outbound")
	for tick in 900:
		Rules.step(s)
		if not s.sites:
			break
	_expect(not s.sites and s.buildings.back().kind == "storage", "cart crew completes Storage")
	if failed:
		return
	var depot: Dictionary = s.buildings.back()
	var tree: Dictionary = Rules.find_work(s, "wood", depot)
	var timber: int = tree.amount
	s.hero.x = tree.x
	s.hero.y = tree.y
	await _capture("storage-order")
	_key(KEY_E, 4)
	if ui.candidate().has("storage") and not Rules.matches_trade(ui.candidate(), "wood"):
		_key(KEY_B)
	await _capture("storage-worker")
	_expect(ui.panel == "resource" and ui.candidate().has("storage") and Rules.matches_trade(ui.candidate(), "wood"), "choose the local woodcutter")
	if failed:
		return
	_click(_target("index", 0))
	_key(KEY_E, 4)
	await _capture("storage-gatherer")
	_expect(ui.panel == "resource" and ui.rows[1].action == "dismiss_storage", "offer a direct return to the hearth at the tree")
	_key(KEY_ESCAPE)
	var wood: int = s.stock.wood
	for tick in 4200:
		Rules.step(s)
		if not Rules.worker(s, tree):
			break
	_expect(not tree.amount and depot.loads and s.stock.wood == wood, "store timber locally before delivery")
	if failed:
		return
	s.hero.x = depot.x + 13
	s.hero.y = depot.y + 34
	for tick in 60:
		Rules.step(s)
	await _capture("storage-wide")
	ui.options.zoom = 200
	await _capture("storage-close")
	var timber_loads: Array = depot.loads
	depot.loads = []
	for kind in ["wood", "stone", "food", "relic", "wood", "food"]:
		depot.loads.append({"kind": kind, "amount": 1})
	await _capture("storage-mixed")
	depot.loads = timber_loads
	_key(KEY_E)
	await _capture("storage-menu")
	_expect(ui.panel == "storage" and not ui.rows[0].issue, "inspect a partial load")
	if failed:
		return
	s.rng = 1234
	_click(_target("index", 0))
	_expect(not ui.panel and depot.has("cart"), "dispatch a partial cart by pointer")
	for tick in 205:
		Rules.step(s)
	await _capture("storage-convoy")
	_key(KEY_M)
	await _capture("storage-map")
	_key(KEY_M)
	s.hero.x = s.hearth.x + 60
	s.hero.y = s.hearth.y + 24
	for tick in 750:
		Rules.step(s)
		if not depot.loads:
			break
	_expect(not depot.loads and s.stock.wood == wood + timber, "unload the selected tree at the hearth")
	for tick in 10:
		Rules.step(s)
	await _capture("storage-unload")
	s.hero.x = (depot.x + s.hearth.x) * 0.5
	for tick in 230:
		Rules.step(s)
	await _capture("storage-return")
	for tick in 750:
		Rules.step(s)
		if not depot.has("cart"):
			break
	_expect(not depot.has("cart") and s.stock.wood == wood + timber, "return the empty cart to Storage")
	s.hero.x = depot.x + 13
	s.hero.y = depot.y + 34
	_key(KEY_E)
	_key(KEY_DOWN)
	await _capture("storage-dismiss")
	_click(_target("index", 1))
	_expect(not ui.panel and not Rules.Depot.crew(s, depot), "send the whole crew home by pointer")
	_key(KEY_C)
	ui.select_tab(Menus.Tab.PEOPLE)
	var returning: int = ui.rows.find_custom(func(row): return row.target.job == s.hearth.id)
	_expect(returning >= 0, "show the walk home in People")
	if failed:
		return
	ui.focus(returning)
	await _capture("storage-home")
	_key(KEY_ESCAPE)
	_key(KEY_E)
	await _capture("storage-restaff")
	_click(_target("index", 0))
	_expect(not ui.panel and Rules.Depot.crew(s, depot).size() == 2, "restaff the vacant post by pointer")
	ui.open("guide")
	ui.select_tab(1)
	await _capture("storage-guide")
	ui.to_title()


func _campfire() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 471064, "valley", Rules.SMALL_MAP)
	var s: Dictionary = ui.game
	s.stock.wood = 32
	s.stock.stone = 10
	_key(KEY_E)
	_key(KEY_B)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	await _capture("campfire-build")
	_click(_building_pos("campfire"))
	var site := Vector2(s.hearth.x + 14 * Rules.TILE, s.hearth.y)
	_hover(site - ui.camera)
	await _capture("campfire-preview")
	_expect(ui.panel == "place" and ui.cursor.kind == "campfire" and not Rules.site_error(s, ui.cursor), "preview the forward campfire")
	if failed:
		return
	_click(site - ui.camera)
	Fixtures.finish(s)
	var camp: Dictionary = s.buildings.back()
	Fixtures.build(s, "barracks", Rules.suggested_site(s, "barracks"))
	Rules.train(s, "guard")
	s.hero.x = camp.x + 29
	s.hero.y = camp.y + 12
	_key(KEY_E)
	await _capture("campfire-post")
	_click(_target("index", 0))
	_expect(not ui.panel and Rules.posted_troop(s, camp, "guard") == s.people[0], "post a guard at the campfire")
	if failed:
		return
	for tick in 60:
		app.frame(0.1)
	_key(KEY_B)
	await _capture("campfire-list")
	_click(_building_pos("tower"))
	var forward: Vector2 = site + Vector2(4, 1) * Rules.TILE - ui.camera
	_hover(forward)
	await _capture("campfire-range")
	_click(forward)
	_expect(not ui.panel and s.sites.size() == 1, "build a Watchtower beyond the hearth")
	ui.options.zoom = 200
	await _capture("campfire-close")
	s.clock = Rules.DUSK + 10
	_key(KEY_B)
	_key(KEY_ENTER)
	await _capture("campfire-night")
	ui.options.zoom = 100
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	ui.to_title()


func _chapel() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 471064)
	ui.game.stock.wood = 24
	ui.game.stock.stone = 7
	var s: Dictionary = ui.game
	for key in [KEY_E, KEY_B, KEY_LEFT, KEY_ENTER, KEY_ENTER]:
		_key(key)
	Fixtures.finish(s)
	var chapel := Rules.chapel(s)
	_expect(not chapel.is_empty(), "build the Chapel")
	if failed:
		return
	s.hero.x = chapel.x
	s.hero.y = chapel.y + 16
	_key(KEY_E)
	_key(KEY_ENTER)
	_key(KEY_E)
	_key(KEY_DOWN)
	await _capture("chapel-upgrade")
	_click(_target("index", 3))
	_expect(chapel.level == 2 and not ui.panel, "click to upgrade the Chapel")
	if failed:
		return
	_key(KEY_C)
	_key(KEY_RIGHT)
	await _capture("priest-roster")
	_click(_target("index", 0))
	await _capture("priest-spells")
	_click(Vector2(200, 258))
	var p: Dictionary = s.people[0]
	_expect(ui.panel == "priest" and p.autocast.heal and not p.autocast.hymn, "toggle only Hymn by its icon")
	if failed:
		return
	app.frame(0.1)
	await _capture("priest-hymn-off")
	_click(Vector2(640, 360), MOUSE_BUTTON_RIGHT)
	_key(KEY_ESCAPE)
	p.mana = Rules.HEAL.mana
	s.people[1].hp -= 12
	for tick in 30:
		app.frame(0.1)
	_expect(Rules.prayer_slots(s) == [0] and p.mana > 0, "walk to the Chapel and start praying")
	await _capture("prayer-wide")
	ui.options.zoom = 200
	await _capture("prayer-close")
	ui.options.zoom = 100
	ui.open("guide")
	ui.action("right")
	await _capture("priest-guide")
	ui.open("")
	s.stock.stone = 4
	s.stock.relic = 1
	_key(KEY_B)
	_key(KEY_M)
	await _capture("rune-tower-tab")
	var row := _building_pos("rune_tower")
	_hover(row)
	await _capture("rune-tower-build")
	_click(row)
	var site := Vector2(s.hearth.x + 120, s.hearth.y - 72)
	var point: Vector2 = site - ui.camera
	_hover(point)
	await _capture("rune-tower-preview")
	_click(point)
	_expect(not ui.panel and not s.stock.relic and s.sites.size() == 1, "spend a relic on one Rune Tower")
	if failed:
		return
	_visit_finished()
	await _capture("rune-tower-post")
	_click(_target("index", 0))
	var tower: Dictionary = s.buildings.back()
	_expect(not ui.panel and tower.kind == "rune_tower" and p.get("post") == tower.id, "post the priest by click")
	s.hero.x -= 29
	s.hero.y += 14
	for tick in 100:
		app.frame(0.1)
	_expect(Rules.manning_deck(s, p), "the priest finishes praying and takes the Rune Tower")
	await _capture("rune-tower-wide")
	ui.options.zoom = 200
	await _capture("rune-tower-close")
	s.clock = Rules.DUSK + 10.0
	s.hero.x = tower.x + 180
	s.hero.y = tower.y
	s.hero.hp -= 30
	app.frame(0.1)
	app.frame(0.1)
	_expect(s.hero.hp == s.hero.maxHp - 18 and p.mana == 54, "heal for 12 using 6 mana beyond ordinary tower range")
	await _capture("rune-tower-cast")
	_key(KEY_C)
	_key(KEY_RIGHT)
	await _capture("rune-tower-roster")
	_click(_target("index", 0))
	_expect(ui.panel == "priest" and ui.rows[0].mana == 6 and ui.rows[1].mana == 12, "show Rune Tower mana costs")
	await _capture("rune-tower-spells")
	ui.options.zoom = 100
	ui.to_title()


func _travelers() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 100071)
	_key(KEY_E)
	preload("res://tests/sim/veteran.gd").next_party(ui.game)
	for tick in 200:
		app.frame(0.1)
		if tick == 40:
			await _capture("travelers-approach")
	await _capture("travelers")
	_click(_target("action", "visitor"))
	_expect(ui.panel == "visitor" and ui.rows[1].action == "enlist", "notice highlights the veteran")
	await _capture("guard")
	_click(_target("action", "build"))
	_expect(ui.rows[1].action == "toggle_welcome" and ui.tab == 1, "cycle to the worker")
	await _capture("companion")
	_click(_target("action", "build"))
	await _capture("enlist")
	_click(_target("index", 1))
	_expect(not ui.panel and ui.game.people.back().kind == "guard" and ui.game.visitors.size() == 1, "enlist only the guard")
	await _capture("enlisted")
	_key(KEY_V)
	await _capture("worker")
	_click(_target("index", 1))
	_expect(ui.game.autoWelcome and ui.game.visitors.size() == 1, "toggle worker auto-accept while paused")
	_key(KEY_ESCAPE)
	app.frame(0.1)
	_expect(ui.game.visitors.is_empty() and ui.game.people.size() == 6, "welcome the waiting worker on resume")
	_key(KEY_C)
	_key(KEY_UP)
	await _capture("auto-accept")
	_click(_target("index", ui.index))
	_expect(not ui.game.autoWelcome, "disable auto-accept from Work")
	ui.to_title()


func _tavern() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("warden", 471064)
	var s: Dictionary = ui.game
	_key(KEY_E)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	for action in ["build", "accept", "accept"]:
		ui.action(action)
	_visit_finished()
	for i in 3:
		_key(KEY_DOWN)
	var plot: Dictionary = s.buildings.back()
	await _capture("plantation-cabbage")
	_key(KEY_ENTER)
	_expect(ui.panel == "farm" and plot.crop == "cabbage" and ui.candidate(), "select cabbage before assigning a farmer")
	_key(KEY_ENTER)
	var farmer: Variant = Rules.worker(s, plot)
	_key(KEY_B)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_LEFT)
	await _capture("tavern-build")
	_key(KEY_ENTER)
	await _capture("tavern-placement")
	_key(KEY_ENTER)
	_visit_finished()
	var inn := Rules.Tavern.find(s)
	_expect(ui.panel == "tavern" and not inn.is_empty(), "place and open the Tavern")
	if failed:
		return
	await _capture("tavern")
	_key(KEY_ESCAPE)
	s.hero.x = plot.x
	s.hero.y = plot.y + 12
	_key(KEY_E)
	_key(KEY_DOWN)
	await _capture("plantation-rye")
	_click(_target("index", 1))
	_expect(not ui.panel and plot.crop == "rye" and farmer and Rules.worker(s, plot) == farmer, "change the crop on a staffed plot")
	if failed:
		return
	for i in 1450:
		app.frame(0.1)
	_expect(inn.brew == "beer" and Rules.waiting(s).size() == 1, "save beer through the first worker")
	if failed:
		return
	_key(KEY_V)
	_key(KEY_ENTER)
	s.hero.x = inn.x - 24
	s.hero.y = inn.y + 12
	_key(KEY_E)
	await _capture("tavern-keg")
	_expect(ui.panel == "tavern", "interact with the Tavern")
	_key(KEY_ESCAPE)
	s.nextVisitor = s.elapsed + Rules.Tavern.appeal(inn) * Rules.Tavern.EARLIER
	ui.options.zoom = 200
	for tick in 600:
		app.frame(0.1)
	await _capture("tavern-party")
	_key(KEY_V)
	await _capture("tavern-bard")
	_expect(ui.panel == "visitor" and ui.rows[ui.index].action == "song", "bard offer before enlistment")
	if failed:
		return
	var food: float = s.stock.food
	var deadline: float = s.visitorsLeaveAt
	app.frame(0.1)
	_click(_target("index", 0))
	_expect(not ui.panel and inn.has("song") and s.stock.food == food - 3, "pay for the song")
	_expect(s.visitorsLeaveAt == deadline + Rules.Tavern.EXTRA_STAY, "keep other visitors longer")
	for tick in 14:
		app.frame(0.1)
	await _capture("tavern-song")
	for tick in 310:
		app.frame(0.1)
	await _capture("tavern-outcome")
	_expect(not inn.has("song"), "resolve the song")
	ui.options.zoom = 100
	ui.to_title()


func _expedition() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("ember", 471064, "valley", Rules.SMALL_MAP)
	var s: Dictionary = ui.game
	s.stock.wood = 31
	s.stock.stone = 7
	_key(KEY_E)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	_key(KEY_C)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	await _capture("choose-worker")
	_click(Vector2(640, 652))
	_key(KEY_B)
	_expect(ui.candidate() == s.people[2], "click and keyboard cycle to Aster")
	await _capture("miner")
	_key(KEY_ENTER)
	for action in ["build", "down", "accept", "accept"]:
		ui.action(action)
	Fixtures.finish(s)
	for action in ["build", "accept", "accept"]:
		ui.action(action)
	var origin := Vector2(s.hero.x, s.hero.y)
	_visit_finished()
	s.hero.x = origin.x
	s.hero.y = origin.y
	await _capture("choose-farmer")
	for action in ["accept", "build", "down", "right", "accept", "accept"]:
		ui.action(action)
	Fixtures.finish(s)
	for i in 350:
		app.frame(0.1)
		if s.stock.stone == 6:
			break
	var tower: Dictionary = s.buildings[1]
	_expect(tower.kind == "tower" and s.stock.stone == 6, "one specialist stone load before training")
	for action in ["council", "up", "up", "up", "accept"]:
		ui.action(action)
	await _capture("choose-guard")
	_key(KEY_ENTER)
	_expect(not Fixtures.build(s, "archery", Rules.suggested_site(s, "archery")), "build a range for Bryn")
	for action in ["council", "up", "up", "up", "accept", "down", "build", "accept"]:
		ui.action(action)
	_key(KEY_D, 7)
	_key(KEY_E)
	await _capture("tower-post")
	_click(_target("index", 0))
	_expect(not ui.panel and Rules.posted_troop(s, tower, "guard") == s.people[1], "post Finn by clicking")
	if failed:
		return
	for tick in 1200:
		app.frame(0.1)
		if Rules.waiting(s):
			_key(KEY_V)
			_key(KEY_ENTER)
			break
	_expect(s.people.size() == 5 and not s.people[2].job, "welcome Moss after mining")
	if failed:
		return
	s.day = Rules.Cart.LOADS.cart.day
	Rules.Cart.reveal(s)
	_key(KEY_M)
	await _capture("cart-map")
	_key(KEY_M)
	_key(KEY_R)
	_key(KEY_D, 36)
	await _capture("wreck")
	_key(KEY_E)
	await _capture("dispatch")
	_expect(ui.panel == "cart" and ui.rows[ui.index].name == "Send Aster & Moss", "walk to cart")
	if failed:
		return
	_click(_target("action", "build"))
	_expect(ui.rows[ui.index].name == "Send Moss & Aster", "swap roles by pointer")
	_click(_target("index", ui.index))
	for tick in 155:
		app.frame(0.1)
		if s.people[4].carrying:
			break
	_expect(s.people[4].carrying == "cart" and s.people[2].job == "cart", "crew reached cart")
	_expect(not Hud.side_items(s).has("cart"), "hide the cart while hauling")
	for tick in 25:
		app.frame(0.1)
	await _capture("carrier")
	_key(KEY_M)
	await _capture("cargo-map")
	_key(KEY_M)
	_key(KEY_A, 36)
	for tick in 160:
		app.frame(0.1)
		if Rules.perch_available(s):
			break
	_expect(Hud.side_items(s).get("cart") == "1", "show the delivered cart")
	await _capture("cart-delivered")
	_key(KEY_E)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_expect(ui.panel == "tower" and ui.rows[ui.index].action == "perch", "perch after delivery")
	if failed:
		return
	await _capture("upgrade")
	_key(KEY_ENTER)
	_expect(tower.level == 2 and not Rules.perch_available(s), "one second perch")
	_expect(Hud.side_items(s).get("cart") == "1", "building the perch only spends the plans")
	await _capture("posted-tower")
	_key(KEY_E)
	await _capture("tower-archer")
	_click(_target("index", ui.index))
	_expect(not ui.panel and Rules.posted_troop(s, tower, "deck") == s.people[3], "post Bryn on the upgraded tower")
	for tick in 25:
		app.frame(0.1)
	_expect(Rules.boosted_confidence(s, s.people[1]), "staffed deck boosts Finn")
	# Let Finn patrol out from behind the tower.
	for tick in 30:
		app.frame(0.1)
	await _capture("tower-confidence")
	ui.options.zoom = 200
	await _capture("tower-confidence-close")
	_key(KEY_D, 16)
	_hover(Vector2(72, 694))
	await _capture("rally-shortcuts")
	_mouse_button(_target("action", "rally"), true)
	app.frame(0.1)
	app.frame(0.1)
	_expect(not s.rallyAll and Rules.boosted_confidence(s, s.people[1]), "keep watch until the hold completes")
	await _capture("rally-hold")
	for tick in 2:
		app.frame(0.1)
	_mouse_button(Vector2(640, 360), false)
	for tick in 40:
		app.frame(0.1)
	_expect(s.rallyAll and not s.rally and not Rules.boosted_confidence(s, s.people[1]), "release outside Rally keeps the whole army rallied")
	_expect(Rules.distance(s.hero, s.people[1]) < 38 and Rules.distance(s.hero, s.people[3]) < 38, "both soldiers reach the hero")
	_hover(Vector2(72, 694))
	await _capture("rally-all")
	var restore := _target("action", "rally")
	_mouse_button(restore, true)
	for tick in 4:
		app.frame(0.1)
	_mouse_button(restore, false)
	_expect(not s.rallyAll and not s.rally, "a second hold restores posts without a tap")
	_key(KEY_A, 16)
	for tick in 26:
		app.frame(0.1)
	_expect(Rules.boosted_confidence(s, s.people[1]), "both soldiers return to their tower")
	ui.options.zoom = 100
	await _capture("rally-return")
	_key(KEY_E)
	await _capture("tower-recall")
	_click(_target("index", 0))
	_expect(not ui.panel and not Rules.posted_troop(s, tower, "guard") and s.people[1].kind == "guard", "recall Finn without retraining")
	_expect(Rules.posted_troop(s, tower, "deck") == s.people[3], "guard recall leaves Bryn on deck")
	_hover(Vector2(72, 694))
	await _capture("rally-mixed")
	_click(_target("action", "rally"))
	_expect(s.rally and Rules.manning_deck(s, s.people[3]), "Wide Rally target toggles only the free guard")
	_key(KEY_R, 5)
	_expect(s.rallyAll and s.rally, "holding R calls the posted archer after the tap")
	await _capture("rally-mixed-all")
	_key(KEY_R, 5)
	_expect(not s.rallyAll and s.rally, "holding R again keeps only the guard")
	ui.to_title()


func _altars() -> void:
	var ui: RefCounted = app.ui
	ui.start_fresh("ember", 471064)
	ui.game.stock.stone = 7
	_key(KEY_E)
	_key(KEY_B)
	await _capture("altar-list")
	_expect(not ui.rows.any(func(row): return row.kind in ["forge", "cinder_altar"]), "hide buildings until Fire craft is complete")
	for i in 2:
		if i == 1:
			_key(KEY_B)
			await _capture("mercy-built")
		var kind: String = Rules.COMMON_ALTARS[i]
		var point := _building_pos(kind)
		_hover(point)
		_expect(ui.rows[ui.index].kind == kind, "hover " + kind)
		_click(point)
		_expect(ui.panel == "place" and ui.cursor.kind == kind, "select " + kind)
		if failed:
			return
		var site := Vector2(700 + i * Rules.TILE, 354)
		_hover(site)
		await _capture(kind)
		_click(site)
		Fixtures.finish(ui.game)
		_expect(not ui.panel and ui.game.buildings.back().kind == kind, "place " + kind)
		if failed:
			return
	_expect(ui.game.buildings.size() == 3 and ui.game.buildings[2].x - ui.game.buildings[1].x == Rules.TILE, "one tile per altar")
	ui.to_title()


func _cantor() -> void:
	var ui: RefCounted = app.ui
	ui.open("select")
	# The recorded walk to the altar follows the passes on Small.
	_key(KEY_C)
	await _capture("heroes")
	_hover(Vector2(1036, 200))
	_expect(ui.rows[ui.index].kind == "cantor", "hover Cantor")
	await _capture("cantor")
	_click(Vector2(1036, 200))
	await _wait_for_journey()
	_expect(ui.game and ui.game.hero.kind == "cantor", "choose Cantor")
	if failed:
		return

	ui.game.stock.stone = 7
	for action in ["accept", "council", "left", "accept"]:
		ui.action(action)
	for tick in Rules.Tech.NODES[0].seconds * 10:
		app.frame(0.1)
	for action in ["build", "up", "right"]:
		ui.action(action)
	await _capture("bell-altar")
	for action in ["accept", "accept", "council", "down", "down", "down", "down", "accept"]:
		ui.action(action)
	var s: Dictionary = ui.game
	for tick in (Rules.FIRST_RAIN + 6) * 10:
		app.frame(0.1)
		if s.front and Rules.weather_blend(s) == 1:
			break
	_expect(s.weather == "rain" and not s.map.has("bell") and s.stock.relic == 1, "first rain and relic delivery")
	_expect(not s.altar.discovered, "Old Altar hidden at the hearth")
	if failed:
		return
	ui.action("map")
	await _capture("rain-map")
	_click(_target("action", "build"))
	_expect(ui.panel == "world" and not ui.rows, "preview the world without a travel action")
	await _capture("world-preview")
	_click(_target("action", "back"))
	_expect(ui.panel == "map", "return to the local map")
	ui.action("back")

	# Separate the two circles while keeping the Bell Altar in view.
	_key(KEY_D, 10)
	_key(KEY_Q)
	for tick in 5:
		app.frame(0.1)
	_expect(Rules.toll_active(s) and Rules.hero_altar(s), "Toll at the Cantor and Bell Altar")
	await _capture("toll")

	# Cross the southern pass, then skirt the mountains to the north.
	_key(KEY_S, 12)
	_key(KEY_A, 41)
	_key(KEY_W, 36)
	_key(KEY_A, 87)
	_key(KEY_S, 36)
	app.frame(0.1)
	_expect(s.altar.discovered and ui.context.get("target") == s.altar, "walk to the Old Altar")
	if failed:
		return
	await _capture("old-altar")
	_key(KEY_E)
	_expect(ui.panel == "altar" and ui.rows[ui.index].name == "Leave in peace", "Old Altar default")
	await _capture("altar-offer")
	_key(KEY_ENTER)
	_key(KEY_W, 20)
	_key(KEY_M)
	await _capture("altar-map")
	_key(KEY_M)
	_key(KEY_S, 20)
	_key(KEY_E)
	await _capture("altar-return")
	_click(_target("index", 1))
	_expect(ui.panel == "travel" and ui.index == 0, "travel defaults to staying")
	if failed:
		return
	await _capture("world-map")
	_click(Vector2(467, 678))
	_expect(ui.panel == "altar" and ui.index == 0 and is_same(s, ui.game), "stay at the altar")
	await _capture("altar-stay")
	_click(_target("index", 1))
	ui.pad = true
	var shapes: bool = ui.options.shapes
	ui.options.shapes = false
	await _capture("world-letters")
	ui.options.shapes = true
	await _capture("world-shapes")
	ui.options.shapes = shapes
	_hover(Vector2(755, 678))
	_expect(ui.index == 1, "hover focuses travel to Frostmere")
	await _capture("world-depart")
	_click(Vector2(755, 678))
	await _wait_for_journey("loading-travel")
	_expect(not ui.panel and Rules.is_frostmere(ui.game.map) and ui.game.tech == s.tech, "travel to Frostmere with research")
	if failed:
		return
	ui.options.zoom = 100
	await _capture("frostmere-wide")
	_key(KEY_E)
	ui.options.zoom = 200
	await _capture("frostmere-close")
	_key(KEY_M)
	await _capture("frostmere-map")
	_key(KEY_B)
	await _capture("frostmere-route")
	_key(KEY_ESCAPE)
	_key(KEY_M)
	ui.options.zoom = 100
	ui.game.nextWeather = 0.0
	for tick in 130:
		app.frame(0.1)
	await _capture("frostmere-snow")
	ui.to_title()
