extends Node

const Desktop = preload("res://platform/desktop.gd")
const Clock = preload("res://app/clock.gd")
const Controls = preload("res://input/controls.gd")
const Controller = preload("res://ui/controller.gd")
const Overlay = preload("res://ui/overlay.gd")
const World = preload("res://world/world.gd")
const Sound = preload("res://audio/sound.gd")

var platform := Desktop.new()
var clock := Clock.new()
var ui: Controller
var controls: Controls
var world := World.new()
var overlay := Overlay.new()
var sound := Sound.new()
var picker := FileDialog.new()
var elapsed := 0.0
var manual_clock := false
var initial_seed: Variant
var suspended := false
var closing := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	platform.exit_requested.connect(_shutdown)
	platform.choose_file.connect(_choose_file)
	ui = Controller.new(platform, initial_seed if initial_seed != null else platform.valley_seed())
	controls = Controls.new(ui)
	Input.joy_connection_changed.connect(controller_changed)
	$Valley/World.add_child(world)
	add_child(overlay)
	add_child(sound)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.json ; Ash and Altar journey"])
	picker.title = "Import a browser journey"
	picker.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	picker.use_native_dialog = false
	picker.file_selected.connect(import_file)
	add_child(picker)
	set_process(not manual_clock)
	frame(0)


func _exit_tree() -> void:
	platform.finish_autosave()


func _shutdown() -> void:
	if closing:
		return
	closing = true
	set_process_input(false)
	await sound.stop_playback()
	get_tree().quit()


func _choose_file() -> void:
	controls.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	picker.popup_centered_ratio(0.75)


func import_file(path: String) -> void:
	var transfer := Desktop.read_transfer(path)
	if transfer.is_empty():
		ui.error("Choose a valid Ash and Altar journey.")
		return
	ui.confirm_import(transfer.run, transfer.settings)


func _notification(what: int) -> void:
	if not is_node_ready() or closing:
		return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			ui.quit()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if not manual_clock:
				suspend()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			suspended = false


func suspend() -> void:
	suspended = true
	controls.clear()
	clock.reset()
	ui.pause()


func controller_changed(device: int, connected: bool) -> void:
	if not connected:
		controls.disconnected(device)
		if ui.panel:
			clock.reset()


func _input(event: InputEvent) -> void:
	if suspended or picker.visible:
		return
	controls.handle(event)
	if ui.panel:
		clock.reset()


func _process(delta: float) -> void:
	frame(delta)


func frame(delta: float) -> void:
	if closing:
		return
	var dt := minf(0.1, delta)
	elapsed += dt
	ui.error_time = maxf(0.0, ui.error_time - dt)
	if not suspended and not picker.visible:
		controls.poll(dt)
		clock.advance(ui, delta)
	$Valley.visible = not ui.game.is_empty()
	var scene := clock.render_state(ui.game)
	if ui.game:
		scene = World.visible_state(scene)
		var zoom := ui.world_scale()
		if $Valley.scale.x != zoom:
			$Valley/World.size = Vector2i(Controls.CANVAS.size / zoom)
			$Valley.size = Controls.CANVAS.size / zoom
			$Valley.scale = Vector2.ONE * zoom
		world.update_view(scene, ui.world_state(elapsed), ui.options)
		ui.camera = world.view.position
	overlay.update_view(ui, elapsed, scene)
	sound.update_mix(ui, dt, suspended)
