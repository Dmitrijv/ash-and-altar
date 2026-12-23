extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Valleys = preload("res://tests/sim/valleys.gd")


func _initialize() -> void:
	quit(1)
	var errors := run(1256 if "--survey" in OS.get_cmdline_user_args() else 16)
	for message in errors:
		printerr(message)
	if errors.is_empty():
		print("Passed Riverlands checks.")
		quit(0)


static func run(count := 16) -> Array[String]:
	var stats := {"waves": 0, "side": 0, "delivery": {}}
	for i in count:
		var seed := 100000 + (371064 + i * 104729) % 900000
		var s := Rules.create_game(seed, "ember", "riverlands")
		var map: Dictionary = s.map
		if not Rules.is_riverlands(map) or map.get("layout") != "Three Fords" or not map.schools:
			return ["Missing Three Fords on %d" % seed]
		if i < 2 and (map != Rules.generate_map(seed, "riverlands") or s.rng != seed):
			return ["Changed Riverlands seed or gameplay stream on %d" % seed]
		var paths := Rules._paths(map, Rules._index(map, s.hero.x, s.hero.y))
		if paths.count(-1) != map.tiles.count("mountain") + map.tiles.count("water"):
			return ["Unreachable ground in Riverlands on %d" % seed]
		if paths[Rules._index(map, s.altar.x, s.altar.y)] < 0 or s.altar.discovered:
			return ["Blocked or revealed Riverlands altar on %d" % seed]
		if not _fords(s):
			return ["Missing paired crossings or meadow ford on %d" % seed]
		for site: Dictionary in map.sites:
			if Rules.distance(site, s.altar) < 34 * Rules.TILE:
				return ["Nearby Riverlands altar on %d" % seed]
			var camp := s.duplicate(true)
			var issue := Valleys._settle(camp, site, stats)
			if issue:
				return ["Riverlands %d at %s: %s" % [seed, site, issue]]
			if Rules.site_error(camp, Rules.suggested_site(camp, "fishery"), "fishery"):
				return ["No fishing bank near %s on %d" % [site, seed]]
			var meadow: bool = site.x == Rules.cell_center(map, map.forks[0][0]).x
			for fork: PackedInt32Array in map.forks:
				var direct := not _bank(camp, fork).is_empty()
				if direct != meadow:
					return ["Expected direct salmon access only from the meadow on %d" % seed]
		if (i + 1) % 250 == 0:
			print("Checked ", i + 1, " rivers")
	print("Riverlands ", count, ", waves ", stats.waves, ", longest first deliveries ", stats.delivery)
	for boat: bool in [false, true]:
		var issue := _cloudburst(boat)
		if issue:
			return [issue]
	return []


static func _fords(s: Dictionary) -> bool:
	var map: Dictionary = s.map
	if not map.forks[0] or not map.forks[1]:
		return false
	var beds := Rules.cell_center(map, map.forks[0][0])
	var middle: float = (map.sites[0].x + map.sites[1].x) * 0.5
	var along := signf(beds.x - middle)
	var tower := {"x": middle - 7 * along * Rules.TILE, "y": s.hero.y}
	if Rules.site_error(s, tower, "tower"):
		return false
	var far := 0
	for side: int in [-1, 1]:
		var crossing := {"x": tower.x, "y": tower.y + side * 6 * Rules.TILE}
		if Rules.distance(tower, crossing) > Rules.post_radius(s, "archer"):
			return false
		var bank := {"x": tower.x, "y": tower.y + side * 11 * Rules.TILE}
		if not Rules._clear(map, tower, bank):
			return false
		var tip := {"x": middle + along * 15 * Rules.TILE, "y": tower.y}
		if Rules._clear(map, tip, {"x": tip.x, "y": tip.y + side * 13 * Rules.TILE}):
			far += 1
	return far == 1


static func _bank(s: Dictionary, fork: PackedInt32Array) -> Dictionary:
	for spot in fork:
		for cell in Rules.neighbors(s.map, spot):
			var pos := Rules.cell_center(s.map, cell)
			if not Rules.site_error(s, pos, "fishery") and Rules.Fishing.berth(s.map, pos) in fork:
				return pos
	return {}


static func _cloudburst(boat: bool) -> String:
	var s := Rules.create_game(471064, "warden", "riverlands")
	s.hero.x = Rules.cell_center(s.map, s.map.forks[0][0]).x
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FISHING, Rules.Tech.BOATBUILDING]
	s.stock.wood = 24
	s.nextWeather = 30.0
	var fork := Rules.Riverlands.salmon_run(s, true)
	if not Rules.salmon_soon(s) or Rules.Riverlands.salmon_run(s):
		return "Missing advance signal or early salmon bonus"
	var bank := _bank(s, fork)
	if not bank or Fixtures.build(s, "fishery", bank):
		return "Could not build by the spawning beds"
	var hut: Dictionary = s.buildings.back()
	if boat and (Rules.improve_hut(s, hut, false) or Rules.improve_hut(s, hut, true)):
		return "Could not launch a boat"
	s.nextWeather = 0.0
	Rules.step(s)
	if Rules.salmon_soon(s) or Rules.Riverlands.salmon_run(s) != fork:
		return "Cloudburst did not match the preview"
	Rules.assign(s, hut)
	var p: Dictionary = Rules.worker(s, hut)
	for tick in 600:
		Rules.step(s)
		if p.work > 0:
			break
	if not p.work or p.spot not in fork or p.has("voyage") != boat:
		return "Fisher missed the active fork"
	if boat and Rules.near_shore(s.map, p.spot):
		return "Boat should favor salmon in open water"
	var food: float = s.stock.food
	p.work = Rules.CAST_TIME
	Rules.step(s)
	if p.load != Rules.SALMON_FOOD or s.stock.food != food:
		return "Salmon should yield one full load, paid on delivery"
	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded or Rules.Riverlands.salmon_run(loaded) != fork or not is_same(loaded.hearth, loaded.buildings[0]):
		return "Lost the salmon run or catch on reload"
	loaded.nextWeather = loaded.elapsed
	loaded.quietUntil = 0.0
	var stored := false
	for tick in 900:
		Rules.step(loaded)
		if not stored and loaded.buildings.back().get("fish"):
			loaded = Saves.decode_run(Saves.encode_run(loaded))
			if not loaded or loaded.stock.food != food:
				return "Saving a full hut lost or delivered the salmon"
			stored = true
		if loaded.stock.food > food:
			break
	if not stored or Rules.Riverlands.salmon_run(loaded) or loaded.stock.food != food + Rules.SALMON_FOOD:
		return "Stored salmon should reach the hearth even after the storm"
	if not Saves.decode_run(Saves.encode_run(loaded)):
		return "Lost the delivered catch on reload"
	for front in 8:
		loaded.elapsed = loaded.nextWeather
		Rules._update_weather(loaded)
		if loaded.weather == "storm":
			return "Salmon repeated the same fork" if Rules.Riverlands.salmon_run(loaded) == fork else ""
	return "Missing second salmon run"
