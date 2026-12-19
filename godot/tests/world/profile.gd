extends SceneTree

# Optional rendered stress check: godot --path godot --disable-vsync --script res://tests/world/profile.gd
const World = preload("res://world/world.gd")
const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const FRAMES := 240


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("World profiling needs a display.")
		quit(1)
		return
	call_deferred("_profile")


func _profile() -> void:
	var start := Time.get_ticks_usec()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var world := World.new()
	viewport.add_child(world)
	var s := Rules.create_game(471064, "ember")
	var ui := {"panel": "", "time": 0.0, "context": {}}
	var settings := {"flashes": false}
	world.update_view(s, ui, settings)
	await RenderingServer.frame_post_draw
	print("Valley 471064 cold world %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))

	Rules.build(s, "fire", s.hero)
	s.hero.x -= 18
	s.hero.y += 16
	Fixtures.build(s, "tower", Rules.suggested_site(s))
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Fixtures.build(s, "farm", Rules.suggested_site(s))
	s.clock = Rules.DUSK + 10.0
	s.elapsed = s.clock
	s.weather = "storm"
	s.previousWeather = "storm"
	s.nextWeather = s.elapsed + 35.0
	s.nextVisitor = s.nextWeather
	Rules.spawn_raid(s, 12, true)
	var times := PackedFloat64Array()
	var expected_time: float = s.elapsed + FRAMES * Rules.STEP
	# At 2x, each 1/60 s of input advances one 30 Hz simulation tick.
	for i in FRAMES:
		var before := Time.get_ticks_usec()
		Rules.step(s)
		ui.time += 1.0 / 60
		world.update_view(World.visible_state(s), ui, settings)
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec() - before) / 1000.0)
	times.sort()
	print("Storm raid, 2x world and rules only, %d frames. Median %.2f ms, p95 %.2f ms, max %.2f ms." %
		[FRAMES, times[FRAMES >> 1], times[floori(FRAMES * 0.95)], times[-1]])
	quit(0 if s.status == "playing" and is_equal_approx(s.elapsed, expected_time) else 1)
