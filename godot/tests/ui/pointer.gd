extends SceneTree

# Use real window coordinates so the native stretch and letterbox transforms are exercised.
const Main = preload("res://main.tscn")
const Desktop = preload("res://platform/desktop.gd")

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


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.position = pos
		click.pressed = pressed
		_send(click)


func _run() -> void:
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
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 960)]:
		root.size = dimensions
		await process_frame
		await process_frame
		_expect(root.size == dimensions, "could not set requested dimensions " + str(dimensions))
		await _route()
		if failed:
			quit(1)
			return
		print("Pointer checks passed at ", root.size)
	app.platform.quit()


func _route() -> void:
	var ui: RefCounted = app.ui
	var ratio := root.size.x / 1280.0
	var offset := Vector2(0, (root.size.y - 720 * ratio) * 0.5)
	ui.save = {}
	ui.open("title")
	await _capture("title")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(248, 473) * ratio + offset
	_send(motion)
	_expect(ui.rows[ui.index].name == "Settings", "hover changed focus")
	_click(Vector2(248, 361) * ratio + offset)
	_expect(ui.panel == "select", "click opens hero selection once")
	await _capture("hero")
	_click(Vector2(888, 200) * ratio + offset)
	_expect(ui.game and ui.game.hero.kind == "ember", "choose Ember")
	if failed:
		return

	ui.action("accept")
	ui.action("build")
	ui.action("accept")
	await _capture("placement")
	_click(Vector2(784, 408) * ratio + offset)
	_expect(ui.panel == "place" and ui.cursor.x == 1044 and ui.cursor.y == 756, "site alignment")
	if offset.y > 0:
		_click(Vector2(400, offset.y / 2), MOUSE_BUTTON_RIGHT)
		_expect(ui.panel == "place", "letterbox must ignore right-click")
	_click(Vector2(700, 120) * ratio + offset, MOUSE_BUTTON_RIGHT)
	_expect(ui.panel == "build", "right-click cancels placement")
	ui.action("back")
	ui.action("council")
	ui.action("map")
	ui.action("map")
	await _capture("research")
	ui.to_title()
	_expect(ui.rows[ui.index].name == "Continue", "save and return")
	await _capture("continue")
