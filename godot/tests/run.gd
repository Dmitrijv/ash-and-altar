extends SceneTree

const Replay = preload("res://tests/sim/replay.gd")
const Valleys = preload("res://tests/sim/valleys.gd")
const Ashlands = preload("res://tests/sim/ashlands.gd")
const SaltCoast = preload("res://tests/sim/salt_coast.gd")
const Frostmere = preload("res://tests/sim/frostmere.gd")
const Riverlands = preload("res://tests/sim/riverlands.gd")
const Veteran = preload("res://tests/sim/veteran.gd")
const Tavern = preload("res://tests/sim/tavern.gd")
const Raids = preload("res://tests/sim/raids.gd")
const Abilities = preload("res://tests/sim/abilities.gd")
const Cantor = preload("res://tests/sim/cantor.gd")
const Altars = preload("res://tests/sim/altars.gd")
const Trades = preload("res://tests/sim/trades.gd")
const Cart = preload("res://tests/sim/cart.gd")
const Posts = preload("res://tests/sim/posts.gd")
const Hunting = preload("res://tests/sim/hunting.gd")
const Boar = preload("res://tests/sim/boar.gd")
const Priest = preload("res://tests/sim/priest.gd")
const Research = preload("res://tests/sim/research.gd")
const Industry = preload("res://tests/sim/industry.gd")
const Campfire = preload("res://tests/sim/campfire.gd")
const Fortifications = preload("res://tests/sim/fortifications.gd")
const Fishing = preload("res://tests/sim/fishing.gd")
const Plants = preload("res://tests/sim/plants.gd")
const Herald = preload("res://tests/sim/herald.gd")
const Choices = preload("res://tests/ui/choices.gd")
const Storage = preload("res://tests/platform/storage.gd")
const Controller = preload("res://tests/ui/controller_test.gd")
const World = preload("res://tests/world/test_world.gd")
const Audio = preload("res://tests/audio.gd")


func _initialize() -> void:
	# Leave a failing exit code if a test aborts before returning its diagnostics.
	quit(1)
	if "--require-native" in OS.get_cmdline_user_args() and not ClassDB.class_exists(&"AshKernels"):
		printerr("Native build did not load AshKernels")
		return
	var errors: Array = []
	for suite in [Replay, Valleys, Ashlands, SaltCoast, Frostmere, Riverlands, Veteran, Tavern, Raids, Abilities, Cantor, Altars, Trades, Cart, Posts, Hunting, Boar, Priest, Research, Industry, Campfire, Fortifications, Fishing, Plants, Herald, Storage, Controller, Choices, World, Audio]:
		var result: Variant = suite.run()
		if not result is Array:
			printerr("Aborted suite ", suite.resource_path)
			return
		errors.append_array(result)
	for issue in errors:
		printerr(issue)
	if errors.is_empty():
		print("Passed rules, disk saves, controller, clock, world and audio checks.")
		quit(0)
