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
		print("Passed Salt Coast checks.")
		quit(0)


static func run(count := 16) -> Array[String]:
	var stats := {"waves": 0, "side": 0, "delivery": {}}
	for i in count:
		var seed := 100000 + (371064 + i * 104729) % 900000
		var s := Rules.create_game(seed, "ember", "salt_coast")
		var map: Dictionary = s.map
		if not Rules.is_coast(map) or map.get("layout") != "Wreck Strand" or not map.schools:
			return ["Missing fishing inlet on %d" % seed]
		if not s.wildlife.values().any(func(a): return a.kind == "seal"):
			return ["No seals on %d" % seed]
		if i < 2 and (map != Rules.generate_map(seed, "salt_coast") or s.rng != seed):
			return ["Changed seed or gameplay stream on %d" % seed]
		var paths := Rules._paths(map, Rules._index(map, s.hero.x, s.hero.y))
		if paths.count(-1) != map.tiles.count("mountain") + map.tiles.count("water"):
			return ["Unreachable coast on %d" % seed]
		for kind: String in Rules.SALVAGE:
			var sites: Array = map.nodes.filter(func(n): return n.kind == kind)
			if sites.size() != 3 or sites.any(func(n): return not _on_beach(map, n)):
				return ["Missing, obscured or misplaced %s on %d" % [kind, seed]]
		var wreck: Dictionary = Rules.find_work(s, "planks", s.hero)
		var first := Rules._index(map, wreck.x, wreck.y)
		var inland := 1 if wreck.x > s.hero.x else -1
		for offset in 9:
			if map.tiles[first + inland * offset] == "water":
				return ["Narrow headland behind the first wreck on %d" % seed]
		for site: Dictionary in map.sites:
			if Rules.distance(site, s.altar) < 34 * Rules.TILE or not Rules.land(map, s.altar.x, s.altar.y):
				return ["Blocked or nearby altar on %d" % seed]
			var issue := Valleys._settle(s.duplicate(true), site, stats)
			if issue:
				return ["Salt Coast %d at %s: %s" % [seed, site, issue]]
		Rules.build(s, "fire", s.hero)
		if Rules.site_error(s, Rules.suggested_site(s, "fishery"), "fishery"):
			return ["No fishing bank by the inlet on %d" % seed]
		if (i + 1) % 250 == 0:
			print("Checked ", i + 1, " coasts")
	print("Salt Coast ", count, ", waves ", stats.waves, ", longest first deliveries ", stats.delivery)
	var issue := _salvage()
	if issue:
		return [issue]
	issue = _hunt()
	if issue:
		return [issue]
	return []


static func _on_beach(map: Dictionary, node: Dictionary) -> bool:
	var cell := Rules._index(map, node.x, node.y)
	if map.tiles[cell] != "sand":
		return false
	var front := Rect2(node.x - Rules.TILE, node.y, 2 * Rules.TILE, 2 * Rules.TILE)
	if Rules.resources_in(map, front).any(func(n): return n.kind == "wood"):
		return false
	for step: int in [-1, 1, -map.cols, map.cols]:
		if map.tiles[cell + step] == "water" or map.tiles[cell + 2 * step] == "water":
			return true
	return false


static func _salvage() -> String:
	var s := Rules.create_game(471064, "warden", "salt_coast")
	Rules.build(s, "fire", s.hero)
	var beach := {"x": s.hearth.x - 11 * Rules.TILE, "y": s.hearth.y - 2 * Rules.TILE}
	if Fixtures.build(s, "campfire", beach):
		return "Could not set up a campfire on the way to the wrecks"
	var stock: Dictionary = s.stock.duplicate()
	var first := {}
	for kind: String in Rules.SALVAGE:
		var target: Variant = Rules.find_work(s, kind)
		if not target or Rules.assign(s, target) or Rules.find_work(s, kind):
			return "Expected one stocked " + kind + " site before the first gale"
		first[kind] = target.id
	for tick in 900:
		Rules.step(s)
		if s.people[0].carrying and s.people[1].carrying:
			break
	if s.stock != stock or s.people[0].load != Rules.SALVAGE.planks or s.people[1].load != Rules.SALVAGE.mussels:
		return "Wrong specialist load or stock credited on the beach"
	s.nextWeather = s.elapsed + Rules.STEP
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.gale_soon(s):
		return "Forecast or cargo lost on reload"
	Rules.step(s)
	if s.weather != "gale" or not Rules.find_work(s, "planks") or not Rules.find_work(s, "mussels"):
		return "Gale did not stock the outer strand"
	for person in s.people.slice(0, 2):
		if person.get("dropoff") != 1:
			return "Wrong campfire destination after reload"
		if Rules.employed_at(s, person).amount:
			return "Gale replaced a reserved load"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not is_same(s.hearth, s.buildings[0]):
		return "Cannot resume the gale"
	for tick in 900:
		Rules.step(s)
		if not s.people[0].job and not s.people[1].job:
			break
	if s.stock.wood != stock.wood + Rules.SALVAGE.planks or s.stock.food != stock.food + Rules.SALVAGE.mussels:
		return "Salvage was not delivered exactly once"
	for front in 8:
		s.elapsed = s.nextWeather
		Rules._update_weather(s)
		if s.weather == "gale":
			break
	if s.map.nodes.any(func(n): return n.kind in Rules.SALVAGE and n.amount != Rules.SALVAGE[n.kind]):
		return "A later gale failed to replenish the wrecks"
	for kind: String in Rules.SALVAGE:
		if Rules.find_work(s, kind).id != first[kind]:
			return "Work chose a longer walk around the inlet for " + kind
	s.map.biome = "ashlands"
	if Saves.decode_run(Saves.encode_run(s)):
		return "Cross-region save accepted"
	return ""


static func _hunt() -> String:
	var s := Rules.create_game(471064, "warden", "salt_coast")
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	s.stock.wood = 24
	s.stock.stone = 5
	for kind: String in ["tower", "archery", "tavern"]:
		if Fixtures.build(s, kind, Rules.suggested_site(s, kind)):
			return "Could not build " + kind
	var tower: Dictionary = s.buildings[1]
	s.hero.x = tower.x
	s.hero.y = tower.y
	if Rules.train(s, "archer") or Rules.post_troop(s, tower, s.people[0]):
		return "Could not post a shore archer"
	var seal: Dictionary = Rules.nearest(tower, s.wildlife.values().filter(func(a): return a.kind == "seal"))
	s.wildlife = {seal.id: seal}
	var food: float = s.stock.food
	var resumed := false
	for tick in 900:
		Rules.step(s)
		if not s.wildlife:
			break
		if not resumed and s.people.any(func(p): return p.job == seal.id):
			s = Saves.decode_run(Saves.encode_run(s))
			if not s:
				return "Lost a seal on the way home"
			resumed = true
	if not resumed or s.wildlife or s.stock.food != food + Rules.Hunting.FOOD:
		return "Seal was not hunted and delivered"
	if Rules.Tavern.find(s).fare != ["seal"] or not Saves.decode_run(Saves.encode_run(s)):
		return "Seal missing from the tavern"
	return ""
