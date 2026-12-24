extends SceneTree

const Battle = preload("res://tests/world/battle.gd")
const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Valleys = preload("res://tests/sim/valleys.gd")
const World = preload("res://world/world.gd")


func _initialize() -> void:
	quit(1)
	print("World ", Rules.VALLEY_SIZE, " native=", ClassDB.class_exists(&"AshKernels"))
	var battle := Battle.new()
	var s := battle._camp(true)
	battle._battle(s)
	var failed := battle.failed
	battle.free()
	if failed:
		return
	for actor in [s.hero, s.hearth] + s.people + s.enemies:
		actor.hp = 100000.0
		actor.maxHp = actor.hp
	var ticks := PackedInt64Array()
	var sight := PackedInt64Array()
	for i in Battle.FRAMES:
		var start := Time.get_ticks_usec()
		Rules.step(s)
		ticks.append(Time.get_ticks_usec() - start)
		start = Time.get_ticks_usec()
		var scene := World.visible_state(s)
		sight.append(Time.get_ticks_usec() - start)
		if scene.enemies.size() != Battle.RAIDERS or s.people.size() != Battle.POPULATION:
			printerr("Incomplete battle workload")
			return
	var routes := PackedInt64Array()
	for i in 21:
		s.erase("raidPaths")
		var start := Time.get_ticks_usec()
		Rules._hearth_paths(s)
		routes.append(Time.get_ticks_usec() - start)
	_report("Step", ticks)
	_report("Sight", sight)
	_report("Hearth field", routes)
	print("Battle save digest ", Saves.encode_run(s).sha256_text())

	if "--survey" in OS.get_cmdline_user_args():
		for region: String in Rules.REGIONS:
			var issue := _survey(region)
			if issue:
				printerr(region, " ", issue)
				return
	quit(0)


static func _report(label: String, samples: PackedInt64Array) -> void:
	samples.sort()
	print("%s us median=%d p95=%d max=%d" % [label, samples[samples.size() >> 1],
		samples[floori(samples.size() * 0.95)], samples[-1]])


static func _survey(region: String) -> String:
	var stats := {"waves": 0, "side": 0, "delivery": {}}
	var largest := 0
	for i in 16:
		var seed := 100000 + (371064 + i * 104729) % 900000
		var s := Rules.create_game(seed, "ember", region)
		var map: Dictionary = s.map
		if map.get("sites", []).size() != 2 or map.get("biome", "valley") != region:
			return "%d missing clearings" % seed
		var home := Rules._index(map, s.hero.x, s.hero.y)
		var paths := Rules._paths(map, home)
		if paths.count(-1) != map.tiles.count("mountain") + map.tiles.count("water") + map.tiles.count("magma"):
			return "%d unreachable ground" % seed
		var text := Saves.encode_run(s)
		largest = maxi(largest, text.to_utf8_buffer().size())
		var loaded := Saves.decode_run(text)
		if not loaded or JSON.parse_string(Saves.encode_run(loaded)) != JSON.parse_string(text):
			return "%d opening save changed on reload" % seed
		for site: Dictionary in map.sites:
			var issue := Valleys._settle(s.duplicate(true), site, stats)
			if issue:
				return "%d at %s: %s" % [seed, site, issue]
	print(region, " largest opening save in bytes ", largest, " ", stats)
	return ""
