extends RefCounted

const Controller = preload("res://ui/controller.gd")
const ACTIONS = [
	"up", "down", "left", "right", "accept", "back", "dodge", "build",
	"power", "council", "map", "pause", "speed", "full", "rally", "visitor", "dev_console"
]
const DIRECTIONS = ["up", "down", "left", "right"]
const CANVAS = Rect2(0, 0, 1280, 720)

var ui: Controller
var held: Dictionary = {}
var axes: Dictionary = {}
var device := -1
var direction := ""
var repeat_in := 0.0
var pointer_idle := 0.0


func _init(controller: Controller) -> void:
	ui = controller


static func stick(x: float, y: float) -> Dictionary:
	var magnitude := sqrt(x * x + y * y)
	if magnitude < 0.22:
		return {"x": 0.0, "y": 0.0}
	var strength := minf(1, (magnitude - 0.22) / 0.70)
	return {"x": x * strength / magnitude, "y": y * strength / magnitude}


func clear() -> void:
	held.clear()
	axes.clear()
	device = -1
	direction = ""
	ui.move = stick(0, 0)


func disconnected(id: int) -> void:
	axes.erase(id)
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
	if id != device:
		# Do not leave a previous controller's D-pad latched when changing devices.
		for key: String in held.keys():
			if key.begins_with("pad/"):
				held.erase(key)
		device = id
	ui.pad = true


func button(name: String, event: InputEvent, pad: bool) -> void:
	var key := name
	if pad:
		key = "pad/%d/%s" % [event.device, name]
	elif event is InputEventKey:
		key = str(event.physical_keycode)
	if not event.is_action_pressed(name):
		held.erase(key)
		movement()
		return
	if held.has(key):
		return
	if pad:
		activate_pad(event.device)
	else:
		ui.pad = false
	held[key] = name
	movement()
	if name not in DIRECTIONS:
		ui.action(name)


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
	pointer_idle += dt
	if pointer_idle > 2 and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if direction:
		repeat_in -= dt
		if repeat_in <= 0.000001:
			if ui.panel:
				ui.action(direction)
			repeat_in = 0.125


func pointer(event: InputEventMouse) -> void:
	pointer_idle = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Viewport input already uses canvas coordinates, including the stretch transform.
	if not CANVAS.has_point(event.position):
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		return
	if event is InputEventMouseButton:
		if not event.pressed:
			return
		ui.pad = false
		if event.button_index == MOUSE_BUTTON_RIGHT and ui.panel:
			ui.action("back")
			return
		if ui.rows.size() > 7 and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			ui.action("up" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "down")
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
	for hit: Dictionary in ui.targets:
		if not hit.rect.has_point(event.position):
			continue
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
		if hit.has("index"):
			ui.focus(hit.index)
		if event is InputEventMouseButton:
			ui.action(hit.get("action", "accept"), event.position)
		return
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if ui.panel == "place":
		ui.point(event.position)
		if event is InputEventMouseButton:
			ui.action("accept")
