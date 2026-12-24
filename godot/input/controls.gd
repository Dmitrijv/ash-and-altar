extends RefCounted

const Controller = preload("res://ui/controller.gd")
const ResearchMap = Controller.ResearchMap
const ACTIONS = [
	"up", "down", "left", "right", "accept", "back", "dodge", "attack", "build",
	"council", "map", "pause", "speed", "full", "rally", "visitor", "dev_console", "zoom_in", "zoom_out"
] + Controller.SKILL_ACTIONS
const SKILL_CHORDS = {"build": "skill_one", "accept": "skill_two", "power": "ultimate"}
const ZOOM_CHORDS = {"council": "zoom_out", "map": "zoom_in"}
const DIRECTIONS = ["up", "down", "left", "right"]
const CANVAS = Rect2(0, 0, 1280, 720)

var ui: Controller
var held: Dictionary = {}
var axes: Dictionary = {}
var aim_axes: Dictionary = {}
var device := -1
var direction := ""
var repeat_in := 0.0
var pointer_idle := 0.0
var grab := Vector2.INF
var dragging := false


func _init(controller: Controller) -> void:
	ui = controller


static func stick(x: float, y: float) -> Dictionary:
	var magnitude := sqrt(x * x + y * y)
	if magnitude < 0.22:
		return {"x": 0.0, "y": 0.0}
	var strength := minf(1, (magnitude - 0.22) / 0.70)
	return {"x": x * strength / magnitude, "y": y * strength / magnitude}


func clear(keep_device := false) -> void:
	held.clear()
	axes.clear()
	aim_axes.clear()
	ui.aim_stick = Vector2.ZERO
	ui.clear_attack()
	ui.clear_rally_press()
	ui.clear_gather_press()
	grab = Vector2.INF
	if not keep_device:
		device = -1
	direction = ""
	ui.move = stick(0, 0)


func disconnected(id: int) -> void:
	axes.erase(id)
	aim_axes.erase(id)
	if device == id:
		clear()
		ui.pause()


func handle(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer(event)
		return
	if event is InputEventKey:
		if event.pressed and (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			return
		if ui.panel == "console" and event.pressed and console_key(event):
			return
		if event.echo:
			return
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		var raw: Vector2 = aim_axes.get(event.device, Vector2.ZERO)
		raw[event.axis - JOY_AXIS_RIGHT_X] = event.axis_value
		aim_axes[event.device] = raw
		if raw.length() >= 0.22:
			activate_pad(event.device)
		if event.device == device:
			ui.aim_stick = raw.normalized() if raw.length() >= 0.22 else Vector2.ZERO
		return
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var raw: Vector2 = axes.get(event.device, Vector2.ZERO)
		raw[event.axis] = event.axis_value
		axes[event.device] = raw
		if raw.length() >= 0.22:
			activate_pad(event.device)
		if event.device == device:
			movement()
		return
	for name: String in ACTIONS:
		if event.is_action(name):
			button(name, event, pad)
			return


func console_key(event: InputEventKey) -> bool:
	if event.is_action("ui_text_backspace"):
		ui.command = ui.command.left(-1)
	elif event.unicode >= 32 and event.unicode < 127:
		if ui.command.length() < 32:
			ui.command += String.chr(event.unicode)
	else:
		return false
	ui.error_time = 0
	ui.pad = false
	return true


func activate_pad(id: int) -> void:
	if ui.attack_source != "mouse":
		ui.pointer_pos = Vector2.INF
	if id != device:
		# Do not leave a previous controller's D-pad latched when changing devices.
		for key: String in held.keys():
			if key.begins_with("pad/"):
				if key == ui.rally_source:
					ui.clear_rally_press()
				if key == ui.gather_source:
					ui.clear_gather_press()
				if key == ui.attack_source:
					ui.clear_attack()
				held.erase(key)
		ui.aim_stick = Vector2.ZERO
		device = id
	ui.pad = true


func button(name: String, event: InputEvent, pad: bool) -> void:
	var key := name
	if pad:
		key = "pad/%d/%s" % [event.device, name]
	elif event is InputEventKey:
		key = str(event.physical_keycode)
	if not event.is_action_pressed(name):
		var visit: bool = pad and held.get(key) == "visitor" and not ui.panel
		held.erase(key)
		if name == "rally":
			ui.release_rally(key)
		elif name == "accept":
			ui.finish_gather(key)
		elif name == "attack":
			ui.release_attack(key)
		elif visit:
			ui.action("visitor")
		movement()
		return
	if held.has(key):
		return
	if pad:
		activate_pad(event.device)
	else:
		if ui.attack_source != "mouse":
			ui.pointer_pos = Vector2.INF
		ui.pad = false
	held[key] = name
	movement()
	if name in DIRECTIONS:
		return
	# LT opens a visit on release only if it wasn't used as a modifier.
	if pad:
		if name == "visitor":
			if ui.panel:
				held[key] = ""
			return
		var trigger := "pad/%d/visitor" % device
		if held.has(trigger):
			held[trigger] = ""
			if not ui.panel or ui.panel == "place":
				name = ZOOM_CHORDS.get(name, name)
			if not ui.panel:
				name = SKILL_CHORDS.get(name, name)
	_press(name, key)


func _press(name: String, key: String, pos := Vector2.INF) -> void:
	if name == "rally":
		ui.begin_rally(key)
	elif name == "attack":
		ui.begin_attack(key)
	elif name == "accept" and not ui.panel:
		ui.interact(key)
	else:
		ui.action(name, pos)


func movement() -> void:
	var down := held.values()
	var x := int("right" in down) - int("left" in down)
	var y := int("down" in down) - int("up" in down)
	var raw: Vector2 = axes.get(device, Vector2.ZERO)
	ui.move = stick(x, y) if x or y else stick(raw.x, raw.y)
	var next := ""
	if maxf(absf(ui.move.x), absf(ui.move.y)) >= 0.48:
		if absf(ui.move.x) > absf(ui.move.y):
			next = "right" if ui.move.x > 0 else "left"
		else:
			next = "down" if ui.move.y > 0 else "up"
	if next == direction:
		return
	direction = next
	repeat_in = 0.35
	if direction and ui.panel:
		ui.action(direction)


func poll(dt: float) -> void:
	ui.advance_rally(dt)
	ui.advance_gather(dt)
	if ui.on_research_tab():
		ui.research_map.advance(dt)
	pointer_idle += dt
	if pointer_idle > 2 and ui.attack_source != "mouse" and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		ui.pointer_pos = Vector2.INF
	if direction:
		repeat_in -= dt
		if repeat_in <= 0.000001:
			if ui.panel:
				ui.action(direction)
			repeat_in = 0.125


func pointer(event: InputEventMouse) -> void:
	pointer_idle = 0
	ui.pointer_pos = event.position
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Wait for release over the tree so a drag can start on a research node.
	var over_tree := ui.on_research_tab() and ResearchMap.VIEW.has_point(event.position)
	if not ui.on_research_tab():
		grab = Vector2.INF
	if event is InputEventMouseMotion and grab != Vector2.INF:
		var delta := grab - event.position
		if dragging or delta.length() >= 5:
			dragging = true
			ui.research_map.pan(delta, true)
			grab = event.position
			Input.set_default_cursor_shape(Input.CURSOR_DRAG)
		return
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and ui.attack_source == "mouse":
			if CANVAS.has_point(event.position):
				ui.release_attack("mouse")
			else:
				ui.clear_attack()
			return
		if event.button_index == MOUSE_BUTTON_LEFT and ui.rally_source == "mouse":
			ui.release_rally("mouse")
			return
		if event.button_index == MOUSE_BUTTON_LEFT and ui.gather_source == "mouse":
			if CANVAS.has_point(event.position):
				ui.finish_gather("mouse")
			else:
				ui.clear_gather_press()
			return
		if event.button_index != MOUSE_BUTTON_LEFT or grab == Vector2.INF:
			return
		grab = Vector2.INF
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		if dragging or not over_tree:
			return
	# Viewport input already uses canvas coordinates, including the stretch transform.
	if not CANVAS.has_point(event.position):
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		return
	if event is InputEventMouseButton:
		ui.pad = false
		if event.button_index == MOUSE_BUTTON_RIGHT and ui.panel:
			grab = Vector2.INF
			ui.action("back")
			return
		if event.is_action("zoom_in") or event.is_action("zoom_out"):
			var up := event.is_action("zoom_in")
			if not ui.panel or ui.panel == "place":
				ui.action("zoom_in" if up else "zoom_out", event.position)
			elif over_tree:
				var step := Vector2(ResearchMap.PITCH, 0) if event.shift_pressed else Vector2(0, 2 * ResearchMap.ROW)
				ui.research_map.pan(-step if up else step)
			elif ui.rows.size() > 7:
				ui.action("up" if up else "down")
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if over_tree and event.pressed:
			grab = event.position
			dragging = false
			ui.research_map.pan(Vector2.ZERO, true)
			return
	for hit: Dictionary in ui.targets:
		if not hit.rect.has_point(event.position):
			continue
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
		if hit.has("tab"):
			if event is InputEventMouseButton:
				ui.select_tab(hit.tab)
			return
		if hit.has("index"):
			ui.focus(hit.index)
		if event is InputEventMouseButton:
			_press(hit.get("action", "accept"), "mouse", event.position)
		return
	var can_attack: bool = not ui.panel and ui.game and ui.game.hearth
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if can_attack else Input.CURSOR_ARROW)
	if ui.panel == "place":
		ui.point(event.position)
		if event is InputEventMouseButton:
			ui.action("accept")
	elif can_attack and event is InputEventMouseButton and event.is_action_pressed("attack"):
		ui.begin_attack("mouse")
