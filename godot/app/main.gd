extends Node

signal journey_ready

const MIN_LOADING_MS := 400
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
var elapsed := 0.0
var manual_clock := false
var initial_seed: Variant
var suspended := false
var pause_on_arrival := false
var closing := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	platform.exit_requested.connect(_shutdown)
	ui = Controller.new(platform, initial_seed if initial_seed != null else platform.valley_seed())
	if DisplayServer.get_name() != "headless":
		ui.journey_loader = _load_journey
	controls = Controls.new(ui)
	Input.joy_connection_changed.connect(controller_changed)
	add_child(world)
	add_child(overlay)
	add_child(sound)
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
	if overlay.loading:
		pause_on_arrival = true
	controls.clear()
	clock.reset()
	ui.pause()


func controller_changed(device: int, connected: bool) -> void:
	if not connected:
		if overlay.loading and controls.device == device:
			pause_on_arrival = true
		controls.disconnected(device)
		if ui.panel:
			clock.reset()


func _input(event: InputEvent) -> void:
	if suspended or overlay.loading:
		return
	controls.handle(event)
	if ui.panel:
		clock.reset()


func _process(delta: float) -> void:
	frame(delta)


func _load_journey(row: Dictionary) -> void:
	controls.clear(true)
	clock.reset()
	pause_on_arrival = false
	overlay.show_loading(row)
	world.visible = false
	# Present the destination before synchronous map generation or disk access.
	await RenderingServer.frame_post_draw
	if closing:
		return
	var started := Time.get_ticks_msec()
	ui.enter_journey(row)
	var remaining := MIN_LOADING_MS - (Time.get_ticks_msec() - started)
	if remaining > 0:
		await get_tree().create_timer(remaining / 1000.0).timeout
	overlay.loading = ""
	if pause_on_arrival:
		ui.pause()
	frame(0)
	journey_ready.emit()


func frame(delta: float) -> void:
	if closing:
		return
	var dt := minf(0.1, delta)
	elapsed += dt
	if overlay.loading:
		overlay.time = elapsed
		overlay.queue_redraw()
		return
	ui.error_time = maxf(0.0, ui.error_time - dt)
	if not suspended:
		controls.poll(dt)
		clock.advance(ui, delta)
	world.visible = not ui.game.is_empty()
	var scene := clock.render_state(ui.game)
	if ui.game:
		scene = World.visible_state(scene)
		ui.advance_zoom(dt)
		world.scale = Vector2.ONE * ui.world_scale()
		world.update_view(scene, ui.world_state(elapsed), ui.options)
		ui.camera = world.view.position
		ui.hand = world.hand
	overlay.update_view(ui, elapsed, scene)
	sound.update_mix(ui, dt, suspended)
