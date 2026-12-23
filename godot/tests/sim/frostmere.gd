extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Valleys = preload("res://tests/sim/valleys.gd")
const Fishing = preload("res://tests/sim/fishing.gd")


func _initialize() -> void:
	quit(1)
	var errors := run(1256 if "--survey" in OS.get_cmdline_user_args() else 16)
	for message in errors:
		printerr(message)
	if errors.is_empty():
		print("Passed Frostmere checks.")
		quit(0)


static func run(count := 16) -> Array[String]:
	var stats := {"waves": 0, "side": 0, "delivery": {}}
	for i in count:
		var seed := 100000 + (371064 + i * 104729) % 900000
		var s := Rules.create_game(seed, "ember", "frostmere")
		var map: Dictionary = s.map
		if not Rules.is_frostmere(map) or map.get("layout") != "Three Narrows" or not map.schools:
			return ["Missing Frostmere lakes on %d" % seed]
		if i < 2 and (map != Rules.generate_map(seed, "frostmere") or s.rng != seed):
			return ["Changed Frostmere seed or gameplay stream on %d" % seed]
		var paths := Rules._paths(map, Rules._index(map, s.hero.x, s.hero.y))
		if paths.count(-1) != map.tiles.count("mountain") + map.tiles.count("water"):
			return ["Unreachable ground in Frostmere on %d" % seed]
		if paths[Rules._index(map, s.altar.x, s.altar.y)] < 0 or s.altar.discovered:
			return ["Blocked or revealed Frostmere altar on %d" % seed]
		for site: Dictionary in map.sites:
			if Rules.distance(site, s.altar) < 34 * Rules.TILE:
				return ["Nearby Frostmere altar on %d" % seed]
			var camp := s.duplicate(true)
			var issue := Valleys._settle(camp, site, stats)
			if issue:
				return ["Frostmere %d at %s: %s" % [seed, site, issue]]
			if Rules.site_error(camp, Rules.suggested_site(camp, "fishery"), "fishery"):
				return ["No fishing bank by %s on %d" % [site, seed]]
		if (i + 1) % 250 == 0:
			print("Checked ", i + 1, " basins")
	print("Frostmere ", count, ", waves ", stats.waves, ", longest first deliveries ", stats.delivery)
	return _snow()


static func _snow() -> Array[String]:
	var s := Rules.create_game(471064, "warden", "frostmere")
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FISHING]
	var hut := Fishing._hut(s)
	if not hut:
		return ["Missing Frostmere fishery"]
	var fisher: Dictionary = Rules.worker(s, hut)
	for tick in 600:
		Rules.step(s)
		if fisher.work > 0:
			break
	if not fisher.work:
		return ["Frostmere fisher never cast"]
	var start: float = fisher.work
	Rules.step(s)
	if not is_equal_approx(fisher.work - start, Rules.STEP):
		return ["Clear weather changed the cast rate"]
	s.nextWeather = s.elapsed
	Rules.step(s)
	start = fisher.work
	Rules.step(s)
	if s.weather != "snow" or not is_equal_approx(fisher.work - start, 2 * Rules.STEP):
		return ["Snowfall should double casting speed"]
	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded or loaded.weather != "snow" or not Rules.is_frostmere(loaded.map) or not is_same(loaded.hearth, loaded.buildings[0]):
		return ["Could not resume a snowy Frostmere settlement"]
	return []
