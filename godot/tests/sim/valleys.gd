extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")


func _initialize() -> void:
	quit(1)
	var issues := run(1256 if "--survey" in OS.get_cmdline_user_args() else 16)
	for issue in issues:
		printerr(issue)
	if issues.is_empty():
		quit(0)


static func run(count := 16) -> Array[String]:
	var issues: Array[String] = []
	var layouts := {}
	var stats := {"waves": 0, "side": 0, "delivery": {}}
	for i in count:
		var seed := 100000 + (371064 + i * 104729) % 900000
		var s := Rules.create_game(seed)
		var map: Dictionary = s.map
		if map.get("generator") != Rules.VALLEY_VERSION or map.sites.size() != 2:
			return ["Seed %d did not produce two clearings" % seed]
		layouts[map.layout] = layouts.get(map.layout, 0) + 1
		if i < 4 and map != Rules.generate_map(seed):
			return ["Seed %d did not reproduce" % seed]
		var a: Dictionary = map.sites[0]
		var b: Dictionary = map.sites[1]
		if s.rng != seed or Rules.distance(a, s.hero) or Rules.distance(s.altar, map.altar):
			return ["Seed %d changed the gameplay stream or misplaced the party or altar" % seed]
		if absf(a.x - b.x) > 11 * Rules.TILE or absf(a.y - b.y) > 6 * Rules.TILE or Rules.distance(a, b) < 9 * Rules.TILE:
			return ["Seed %d has a crowded or offscreen clearing" % seed]
		var paths := Rules._paths(map, Rules._index(map, a.x, a.y))
		if paths.count(-1) != map.tiles.count("mountain") + map.tiles.count("water") or not Rules.land(map, s.altar.x, s.altar.y):
			return ["Seed %d isolated part of the valley" % seed]
		var plot := Rect2(Vector2(s.altar.x, s.altar.y), Vector2.ZERO).grow(Rules.TILE)
		if Rules.resources_in(map, plot) or s.altar.discovered:
			return ["Seed %d started with an obstructed or revealed Old Altar" % seed]
		if seed == 471064 and not _two_passes(map, a):
			return ["Seed 471064 lost a route through the western ridge"]
		for site: Dictionary in map.sites:
			if Rules.distance(site, s.altar) < 34 * Rules.TILE:
				return ["Seed %d placed the Old Altar too close to a clearing" % seed]
			var issue := _settle(s.duplicate(true), site, stats)
			if issue:
				return ["Seed %d at %s: %s" % [seed, site, issue]]
		if (i + 1) % 250 == 0:
			print("Checked ", i + 1, " valleys")
	if layouts.size() < 2 or not stats.side:
		issues.append("Missing landscape variety or side approaches")
	print("Valleys ", layouts, ", waves ", stats.waves, ", side approaches ", stats.side,
		", longest first delivery in seconds ", stats.delivery)
	return issues


static func _two_passes(map: Dictionary, site: Dictionary) -> bool:
	# Block each gap in turn. Both must reach the same ground behind the ridge.
	var start := Rules._index(map, site.x, site.y)
	for direction in [-1, 1]:
		var blocked := map.duplicate()
		blocked.tiles = map.tiles.duplicate()
		for i in range(1, 15):
			blocked.tiles[start - 5 + direction * i * map.cols] = "mountain"
		var path := Rules._route(blocked, start, start - 12)
		if not path or path.size() > 36:
			return false
	return true


static func _settle(s: Dictionary, site: Dictionary, stats: Dictionary) -> String:
	if Rules.build(s, "fire", site):
		return "blocked hearth"
	s.hero.x = site.x - 18
	s.hero.y = site.y + 16
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	s.stock.wood += Rules.BUILDINGS.tower.cost.wood
	for kind: String in ["farm", "tower", "barracks"]:
		if Fixtures.build(s, kind, Rules.suggested_site(s, kind)):
			return "no room for " + kind
	for kind: String in Rules.TRADES:
		var seconds := _delivery(s, kind)
		if seconds < 0:
			return "missing or delayed " + kind
		stats.delivery[kind] = maxf(stats.delivery.get(kind, 0), seconds)

	s.day = Rules.Cart.LOADS.reliquary.day
	Rules.Cart.reveal(s)
	if not s.map.get("carts", {}).has_all(Rules.Cart.LANDMARKS):
		return "missing expedition"
	for p: Dictionary in s.map.carts.values():
		if not Rules.land(s.map, p.x, p.y) or Rules.distance(site, p) <= Rules.BUILD_RADIUS:
			return "blocked or misplaced " + p.kind

	var view := Rules._spawn_view(s)
	for day in range(1, Rules.NIGHTS + 1):
		s.day = day
		s.clock = 0.0
		s.waves.clear()
		Rules._schedule(s)
		var waves: Array = s.waves
		for wave: Dictionary in waves:
			if wave.time < Rules.DUSK:
				continue
			s.clock = wave.time - 10
			s.waves = [wave]
			var positions := Rules.raid_positions(s)
			if positions.size() != wave.count:
				return "incomplete wave"
			for p: Dictionary in positions:
				if not Rules.land(s.map, p.x, p.y) or view.has_point(Vector2(p.x, p.y)):
					return "blocked or visible raider"
			stats.waves += 1
			if positions[0].x < view.position.x or positions[0].x >= view.end.x:
				stats.side += 1
	return ""


# Time a specialist's first round trip from the hearth, including gathering.
static func _delivery(s: Dictionary, kind: String) -> float:
	var node: Variant = Rules.find_work(s, "ashroot" if kind == "berries" and Rules.is_ashlands(s.map) else kind)
	if not node:
		return -1
	var p: Dictionary = s.people[Rules.TRADES.find(kind)]
	p.x = s.hearth.x
	p.y = s.hearth.y
	var stock := "food" if kind == "berries" else kind
	var initial: float = s.stock[stock]
	for tick in roundi(Rules.MEAL / Rules.STEP):
		Rules._haul(s, p, node, Rules.STEP)
		if s.stock[stock] > initial:
			return snappedf((tick + 1) * Rules.STEP, 0.01)
	return -1
