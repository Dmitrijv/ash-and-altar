extends SceneTree

const Replay = preload("res://tests/sim/replay.gd")
const Veteran = preload("res://tests/sim/veteran.gd")
const Bell = preload("res://tests/sim/bell.gd")
const Raids = preload("res://tests/sim/raids.gd")
const Cantor = preload("res://tests/sim/cantor.gd")
const Trades = preload("res://tests/sim/trades.gd")
const Cart = preload("res://tests/sim/cart.gd")
const Posts = preload("res://tests/sim/posts.gd")
const Priest = preload("res://tests/sim/priest.gd")
const Herald = preload("res://tests/sim/herald.gd")
const Choices = preload("res://tests/ui/choices.gd")
const Storage = preload("res://tests/platform/storage.gd")
const Controller = preload("res://tests/ui/controller_test.gd")
const World = preload("res://tests/world/test_world.gd")
const Sound = preload("res://audio/sound.gd")


func _initialize() -> void:
	# Leave a failing exit code if a test aborts before returning its diagnostics.
	quit(1)
	var errors: Array = []
	for suite in [Replay, Veteran, Bell, Raids, Cantor, Trades, Cart, Posts, Priest, Herald, Storage, Controller, Choices, World]:
		var result: Variant = suite.run()
		if not result is Array:
			printerr("Aborted suite ", suite.resource_path)
			return
		errors.append_array(result)
	for name: String in Sound.CUES + Sound.BARS.keys() + ["wind", "rain", "fire"]:
		var track: AudioStream = load("res://audio/tracks/%s.ogg" % name)
		if not track or track.get_length() <= 0:
			errors.append("Missing audio for " + name)
		elif name in Sound.BARS and absf(track.get_length() - Sound.BARS[name] * 32) > 0.001:
			errors.append("Expected four eight-bar passes for " + name)
	for issue in errors:
		printerr(issue)
	if errors.is_empty():
		print("Passed rules, disk saves, controller, clock, world and audio checks.")
		quit(0)
