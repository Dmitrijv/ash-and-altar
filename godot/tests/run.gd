extends SceneTree

const Controller = preload("res://tests/ui/controller_test.gd")


func _initialize() -> void:
	# Leave a failing exit code if a test aborts before returning its diagnostics.
	quit(1)
	var suites := {
		"replay": preload("res://tests/sim/replay.gd").run,
		"valleys": preload("res://tests/sim/valleys.gd").run,
		"ashlands": preload("res://tests/sim/ashlands.gd").run,
		"salt_coast": preload("res://tests/sim/salt_coast.gd").run,
		"crossing": preload("res://tests/sim/crossing.gd").run,
		"frostmere": preload("res://tests/sim/frostmere.gd").run,
		"riverlands": preload("res://tests/sim/riverlands.gd").run,
		"veteran": preload("res://tests/sim/veteran.gd").run,
		"tavern": preload("res://tests/sim/tavern.gd").run,
		"raids": preload("res://tests/sim/raids.gd").run,
		"abilities": preload("res://tests/sim/abilities.gd").run,
		"cantor": preload("res://tests/sim/cantor.gd").run,
		"altars": preload("res://tests/sim/altars.gd").run,
		"trades": preload("res://tests/sim/trades.gd").run,
		"cart": preload("res://tests/sim/cart.gd").run,
		"depot": preload("res://tests/sim/depot.gd").run,
		"posts": preload("res://tests/sim/posts.gd").run,
		"hunting": preload("res://tests/sim/hunting.gd").run,
		"boar": preload("res://tests/sim/boar.gd").run,
		"priest": preload("res://tests/sim/priest.gd").run,
		"research": preload("res://tests/sim/research.gd").run,
		"industry": preload("res://tests/sim/industry.gd").run,
		"campfire": preload("res://tests/sim/campfire.gd").run,
		"fortifications": preload("res://tests/sim/fortifications.gd").run,
		"fishing": preload("res://tests/sim/fishing.gd").run,
		"plants": preload("res://tests/sim/plants.gd").run,
		"herald": preload("res://tests/sim/herald.gd").run,
		"storage": preload("res://tests/platform/storage.gd").run,
		"controller": Controller.run,
		"choices": preload("res://tests/ui/choices.gd").run,
		"world": preload("res://tests/world/test_world.gd").run,
		"audio": preload("res://tests/audio.gd").run,
	}
	var selected := OS.get_cmdline_user_args()
	var full := selected.is_empty()
	if full:
		selected = PackedStringArray(suites.keys())
	else:
		# Replay and Controller already run these checks in the full suite.
		suites.colony = preload("res://tests/sim/colony.gd").run
		suites.zoom = Controller.zoom_input
		if selected == PackedStringArray(["--list"]):
			print("Available checks: ", ", ".join(suites.keys()))
			quit(0)
			return
		for name in selected:
			if not suites.has(name):
				printerr("Unknown check '%s'. Available: %s" % [name, ", ".join(suites.keys())])
				return

	var errors: Array = []
	for name in selected:
		var result: Variant = suites[name].call()
		if not result is Array:
			printerr("Aborted check ", name)
			return
		errors.append_array(result)
	for issue in errors:
		printerr(issue)
	if errors.is_empty():
		if full:
			print("Passed rules, disk saves, controller, clock, world and audio checks.")
		else:
			print("Passed checks: ", ", ".join(selected))
		quit(0)
