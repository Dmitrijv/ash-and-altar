extends Node

const Desktop = preload("res://platform/desktop.gd")
const Rules = preload("res://sim/rules.gd")
const STEP := 1.0 / 60.0
const POPULATION := 65
const RAIDERS := 100
const FRAMES := 480

var app: Node
var failed := false
var map_size := Rules.SMALL_MAP if "--small" in OS.get_cmdline_user_args() else Rules.LARGE_MAP
var realtime := "--realtime" in OS.get_cmdline_user_args()


func _ready() -> void:
	app = get_tree().root.get_node("AshAndAltar")
	app.manual_clock = true
	app.platform = Desktop.new(OS.get_executable_path().get_base_dir().path_join("profile"))
	var settings := Desktop.DEFAULTS.duplicate()
	settings.fullscreen = false
	settings.fps = 60 if realtime else 0
	if not app.platform.save_settings(settings):
		get_tree().quit(1)
		return
	call_deferred("_run")


func _check(problem: String) -> void:
	if problem:
		printerr(problem)
		failed = true


func _camp(working: bool) -> Dictionary:
	var s := Rules.create_game(471064, "ember", "valley", map_size)
	_check(Rules.build(s, "fire", s.hero))
	s.hero.x -= 18.0
	s.hero.y += 16.0
	s.stock.wood = 1000
	s.stock.food = 1000.0
	s.stock.stone = 1000
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	for kind: String in ["tower", "barracks", "chapel", "farm", "house", "house", "tower"]:
		_check(Rules.build(s, kind, Rules.suggested_site(s, kind)))
		if s.sites:
			Rules._finish_building(s, kind, s.sites.values()[0])
	for i in POPULATION - s.people.size():
		Rules.add_settler(s, s.hearth)
	# Keep the original 40-troop workload independent of campaign training limits.
	var roles := ["archer", "archer", "guard", "priest"]
	for i in 36:
		var role := "guard" if i % 2 == 0 else "archer"
		roles.append("priest" if i % 12 == 0 else role)
	for i in roles.size():
		var role: String = roles[i]
		Rules._pay(s, Rules.UNITS[role].cost)
		Rules._equip(s.people[i], role)
		if role == "priest":
			Rules.prepare_priest(s.people[i], 1)
	for i in 2:
		var tower: Dictionary = s.buildings[1 if i == 0 else -1]
		s.hero.x = tower.x
		s.hero.y = tower.y
		_check(Rules.post_troop(s, tower, s.people[i]))
	s.hero.x = s.hearth.x - 18.0
	s.hero.y = s.hearth.y + 16.0
	s.day = 3
	s.endless = true
	s.clock = Rules.DUSK + 5.0
	s.elapsed = (s.day - 1) * Rules.CYCLE + s.clock
	s.weather = "storm"
	s.previousWeather = "storm"
	s.nextWeather = s.elapsed + 100.0
	s.front = 3
	if working:
		s.tech.append_array([Rules.Tech.ORIGIN, Rules.Tech.JOINERY])
		for i in 13:
			_check(Rules.build(s, "house", Rules.suggested_site(s, "house")))
			if s.sites:
				Rules._finish_building(s, "house", s.sites.values()[0])
		for i in 25:
			var trade: String = ["wood", "stone", "wood", "forage", "wood"][i % 5]
			var site: Variant = Rules.find_work(s, trade)
			if site:
				_check(Rules.assign(s, site))
		if Rules.capacity(s) < POPULATION or Rules.idle(s):
			_check("Workers need beds and jobs")
	for i in 85:
		Rules.step(s)
	if s.people.size() != POPULATION or s.buildings.size() != (21 if working else 8):
		_check("Unexpected camp size")
	return s


func _battle(s: Dictionary, raiders := RAIDERS) -> void:
	s.clock = Rules.SECOND_WAVE
	s.elapsed = (s.day - 1) * Rules.CYCLE + s.clock
	var positions := []
	for i in raiders:
		var offset := Vector2.from_angle(0.7 + i * 2.4) * (65 + (i % 5) * 17)
		var pos := {"x": s.hearth.x + offset.x, "y": s.hearth.y + offset.y}
		while not Rules.land(s.map, pos.x, pos.y) or not Rules._clear(s.map, pos, s.hearth):
			offset *= 0.9
			pos = {"x": s.hearth.x + offset.x, "y": s.hearth.y + offset.y}
		positions.append(pos)
	Rules.spawn_raid(s, raiders, true, positions)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var raiders := 200 if "--stress" in args else RAIDERS
	print("Battle profile: ", OS.get_processor_name(), " release=", OS.has_feature("release"),
		" size=", get_tree().root.size, " zoom=", app.ui.options.zoom, "% fps=", Engine.max_fps,
		" tiles=", map_size, " raiders=", raiders)
	if "--rally" in args or "--stress" in args:
		await _measure("rally" if "--rally" in args else "workers", 2, raiders)
	else:
		await _measure("arrival", 2)
		await _measure("battle", 1)
		await _measure("battle", 2)
		await _measure("workers", 2)
	if not failed:
		print("Battle profile complete.")
	app.platform.quit()


func _measure(label: String, speed: int, raiders := RAIDERS) -> void:
	var s := _camp(label in ["workers", "rally"])
	if label == "rally":
		s.rallyAll = true
	if label == "arrival":
		s.day = raiders >> 1
		# Include the warning and spawn inside the 16 simulated seconds we measure.
		s.clock = Rules.SECOND_WAVE - 13.0
		s.elapsed = (s.day - 1) * Rules.CYCLE + s.clock
		s.nextWeather = s.elapsed + 100.0
		s.waves = [{"time": Rules.SECOND_WAVE, "count": raiders, "boss": true}]
	else:
		_battle(s, raiders)
	# Keep the full population in combat through the autosave at six seconds.
	for a in [s.hero, s.hearth] + s.people + s.enemies:
		a.hp = 100000.0
		a.maxHp = a.hp
	app.clock.reset()
	app.clock.save_in = 6.0
	app.ui.start(s)
	app.ui.speed = speed
	var cold := Time.get_ticks_usec()
	for i in 12:
		app.frame(0)
		await RenderingServer.frame_post_draw
		if i == 0 and label == "arrival":
			print("First world draw %.2f ms" % ((Time.get_ticks_usec() - cold) / 1000.0))

	var frames := PackedFloat64Array()
	var draws := PackedInt32Array()
	var misses := 0
	var worst := 0
	var warning := -1.0
	var spawn := -1.0
	var save := -1.0
	app.set_process(realtime)
	var start := Time.get_ticks_usec()
	var last := start
	for i in FRAMES:
		await get_tree().process_frame
		var waiting: bool = s.waves and not s.waves[0].has("positions")
		var before: int = s.enemies.size()
		var before_save: float = app.clock.save_in
		if not realtime:
			app.frame(STEP)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		if waiting and s.waves and s.waves[0].has("positions"):
			warning = ms
		if before < s.enemies.size():
			spawn = ms
		if app.clock.save_in > before_save:
			save = ms
		if ms > 1000 * STEP:
			misses += 1
		if frames.is_empty() or ms > frames[worst]:
			worst = i
		frames.append(ms)
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if app.ui.error_time > 0.0:
			_check(app.ui.error_text)
			return

	app.set_process(false)
	if not app.platform.finish_autosave() or save < 0:
		_check("Missing or failed autosave")
	if s.status != "playing" or s.people.size() != POPULATION or s.enemies.size() != raiders:
		_check("Incomplete battle workload")
	if label == "arrival" and (warning < 0 or spawn < 0):
		_check("Missing raid warning or arrival")
	if label != "arrival" and app.world._run.enemies.size() != raiders:
		_check("Raiders outside sight")
	if label == "rally" and (not s.rallyAll or Rules.troop_counts(s).total != 40):
		_check("Incomplete rally")
	var budget := " over_budget=%d/%d" % [misses, frames.size()]
	if realtime:
		# The limiter sleeps between draws. Check sustained pacing over every 60 frames.
		var window := 0.0
		var longest := 0.0
		for i in frames.size():
			window += frames[i]
			if i >= 60:
				window -= frames[i - 60]
			longest = maxf(longest, window)
		print("%s %dx fps: average=%.3f slowest_60=%.3f" %
			[label, speed, FRAMES * 1000000.0 / (last - start), 60000.0 / longest])
		budget = ""
	frames.sort()
	draws.sort()
	print("%s %dx draw calls: median=%d p95=%d max=%d" % [label, speed,
		draws[FRAMES >> 1], draws[floori(FRAMES * 0.95)], draws[-1]])
	print("%s %dx ms: median=%.2f p95=%.2f p99=%.2f max=%.2f worst_frame=%d%s save=%.2f" %
		[label, speed, frames[FRAMES >> 1], frames[floori(FRAMES * 0.95)], frames[floori(FRAMES * 0.99)],
		frames[-1], worst, budget, save])
	if label == "arrival":
		print("Warning %.2f ms, spawn %.2f ms" % [warning, spawn])
	var folder := OS.get_executable_path().get_base_dir()
	var capture := folder.path_join("%s-%dx.png" % [label, speed])
	if get_tree().root.get_texture().get_image().save_png(capture) != OK:
		_check("Could not save " + capture)
