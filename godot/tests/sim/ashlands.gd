extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Valleys = preload("res://tests/sim/valleys.gd")
const Tech = Rules.Tech


func _initialize() -> void:
	quit(1)
	var errors := run(1256 if "--survey" in OS.get_cmdline_user_args() else 16)
	for message in errors:
		printerr(message)
	if errors.is_empty():
		print("Passed Ashlands checks.")
		quit(0)


static func run(count := 16) -> Array[String]:
	var errors: Array[String] = []
	var stats := {"waves": 0, "side": 0, "delivery": {}}
	for i in count:
		var seed := 100000 + (371064 + i * 104729) % 900000
		var s := Rules.create_game(seed, "ember", "ashlands")
		var map: Dictionary = s.map
		if map.get("layout") != "Ember Rift" or not Rules.is_ashlands(map) or not map.tiles.has("magma"):
			return ["Missing rift on %d" % seed]
		if "water" in map.tiles or map.schools or map.schoolPools or s.rng != seed:
			return ["Water, fish, or gameplay rolls on %d" % seed]
		if map.nodes.any(func(n): return n.kind == "berries" or (n.kind == "bloom" and n.amount)):
			return ["Valley berries or early flowers on %d" % seed]
		if i < 2 and (map != Rules.generate_map(seed, "ashlands") or not Saves.decode_run(Saves.encode_run(s))):
			return ["Could not reproduce or resume %d" % seed]
		var paths := Rules._paths(map, Rules._index(map, s.hero.x, s.hero.y))
		if paths.count(-1) != map.tiles.count("mountain") + map.tiles.count("magma"):
			return ["Unreachable ground on %d" % seed]
		for site: Dictionary in map.sites:
			for kind: String in ["ashroot", "bloom"]:
				if not map.nodes.any(func(n): return n.kind == kind and Rules.distance(n, site) <= 6 * Rules.TILE):
					return ["Missing %s near a clearing on %d" % [kind, seed]]
			var issue := Valleys._settle(s.duplicate(true), site, stats)
			if issue:
				return ["Ashlands %d at %s: %s" % [seed, site, issue]]
		if Rules.build(s, "fire", s.hero) or not Rules.magma_forge(map, Rules.suggested_site(s, "forge")):
			return ["No heated forge by the first clearing on %d" % seed]
		if (i + 1) % 250 == 0:
			print("Checked ", i + 1, " rifts")
	print("Ashlands ", count, ", waves ", stats.waves, ", longest first deliveries ", stats.delivery)
	for check in [_hunt, _tower, _forge, _weather, _dig, _blooms, _crab]:
		var result: Variant = check.call()
		if result == null or result:
			errors.append("Ashlands %s: %s" % [check.get_method(), result])
	return errors


static func _camp(size := Rules.LARGE_MAP) -> Dictionary:
	var s := Rules.create_game(471064, "ember", "ashlands", size)
	Rules.build(s, "fire", s.hero)
	return s


static func _dig() -> String:
	var s := _camp()
	var root: Dictionary = Rules.find_work(s, "ashroot")
	if not Rules.assign(s, root, 1, true):
		return "dug a distant root"
	s.hero.x = root.x
	s.hero.y = root.y
	var food: float = s.stock.food
	if Rules.assign(s, root, 1, true) or Rules.release(s, s.people[0]) or s.people[0].has("dig"):
		return "failed to cancel before digging"
	if Rules.assign(s, root, 1, true) or not Saves.decode_run(Saves.encode_run(s)):
		return "lost the order to dig"
	for tick in 360:
		Rules.step(s)
		if s.people[0].carrying:
			break
	if Rules.node_present(root) or s.stock.food != food or s.people[0].load != Rules.ROOT_FOOD:
		return "digging should remove the plant and require delivery"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "lost a dug root in transit"
	root = Rules.employed_at(s, s.people[0])
	for tick in 240:
		Rules.step(s)
	if s.people[0].job or s.people[0].has("dig") or s.stock.food != food + Rules.ROOT_FOOD:
		return "wrong root delivery"
	s.elapsed = 200
	Rules.ripen_plants(s)
	if Rules.node_present(root) or s.hearth.has("saplings"):
		return "eating the root also yielded a plant"
	return ""


static func _blooms() -> String:
	var s := _camp()
	if Rules.find_work(s, "bloom"):
		return "blooms ready without cinders"
	s.nextWeather = 0.0
	Rules.step(s)
	var plant: Dictionary = Rules.find_work(s, "bloom")
	if not plant or Rules.assign(s, plant, 1):
		return "first cinders did not open the flowers"
	var food: float = s.stock.food
	for tick in 360:
		Rules.step(s)
		if s.people[0].carrying:
			break
	var late: Dictionary = Rules.find_work(s, "bloom")
	if not s.people[0].carrying or Rules.assign(s, late, 2):
		return "could not gather two blooms at once"
	s.elapsed = s.weatherSince + Rules.BLOOM_SECONDS - Rules.STEP
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "lost a bloom before closing"
	Rules.step(s)
	if Rules.find_work(s, "bloom") or s.people[1].job or not s.people[0].carrying:
		return "closing must recall late pickers but preserve harvested loads"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "lost picked flowers after closing"
	for tick in 240:
		Rules.step(s)
	if s.stock.food != food + Rules.PLANTS.bloom.food or s.people[0].job:
		return "closed bloom did not deliver exactly once"
	for front in 8:
		s.elapsed = s.nextWeather
		Rules._update_weather(s)
		if s.weather == "cinders":
			break
	if not Rules.find_work(s, "bloom"):
		return "blooms never reopened"
	plant = Rules.find_work(s, "bloom")
	s.tech = [Tech.SUSTAINABLE_LIVING, Tech.FARMING, Tech.GREEN_THUMB]
	s.hero.x = plant.x
	s.hero.y = plant.y
	if Rules.uproot(s, plant) or Rules.plant(s, "bloom", plant) or s.map.nodes.back().amount:
		return "transplanting a bloom should wait for fresh cinders"
	if not Saves.decode_run(Saves.encode_run(s)):
		return "could not resume a dormant transplant"
	return ""


static func _crab() -> String:
	var s := _camp()
	s.clock = Rules.Crab.FIRST_VISIT - Rules.STEP
	s.elapsed = s.clock
	Rules.step(s)
	if not s.enemies or s.enemies[0].kind != "crab" or not Rules.hunting_safe(s):
		return "no crab at the rift, or its arrival stopped hunting"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "could not resume a crab emerging"
	var quiet := s.duplicate(true)
	var index: int = quiet.map.nodeByCell[quiet.enemies[0].root]
	var root: Dictionary = quiet.map.nodes[index]
	var feeding: Dictionary = quiet.enemies[0]
	for tick in 540:
		Rules.step(quiet)
		if feeding.feeding > 0 and feeding.feeding < 0.1 and not quiet.people[0].job:
			if Rules.assign(quiet, root):
				return "could not contest the shoots"
	if quiet.enemies or quiet.kills or not root.has("ripeAt") or quiet.hearth.hp != quiet.hearth.maxHp:
		return "unopposed crab should eat shoots and go back into the rift"
	if quiet.people[0].job or quiet.stock.food != s.stock.food:
		return "the late picker should return empty-handed"

	var crab: Dictionary = s.enemies[0]
	if Rules.distance(crab, root) < Rules.TILE:
		return "crab should approach from the bank on the reference rift"
	s.hero.x = crab.x
	s.hero.y = crab.y
	var food: float = s.stock.food
	for tick in 210:
		Rules.step(s, {"x": 0, "y": 0, "attack": "release"} if tick % 18 == 0 else Rules.STILL)
	if s.hero.hp >= s.hero.maxHp or s.enemies or s.stock.food != food:
		return "crab combat or premature stock"
	var catches: Array = s.wildlife.values().filter(func(a): return a.kind == "crab")
	if catches.size() != 1 or Rules.worker(s, catches[0]) or not Rules.Hunting.needs_hunter(catches[0]):
		return "a settler bypassed the hunter"
	if not Saves.decode_run(Saves.encode_run(s)):
		return "could not resume an unclaimed shell"
	var id: String = catches[0].id
	s.tech = [Tech.SUSTAINABLE_LIVING, Tech.HUNTING]
	s.stock.wood = 24
	for kind: String in ["hunting_hut", "archery"]:
		if Fixtures.build(s, kind, Rules.suggested_site(s, kind)):
			return "failed to build " + kind
	var hut: Dictionary = s.buildings[1]
	s.hero.x = hut.x
	s.hero.y = hut.y
	if Rules.train(s, "archer") or Rules.post_troop(s, hut, s.people[0]):
		return "could not post a crab hunter"
	food = s.stock.food
	for tick in 600:
		Rules.step(s)
		if s.people[0].carrying:
			break
	if s.people[0].job != id or s.people[0].load != Rules.Hunting.CRAB_FOOD:
		return "hunter did not retrieve the crab"
	var invalid := s.duplicate(true)
	invalid.people[0].load = 16
	if Saves.decode_run(Saves.encode_run(invalid)):
		return "accepted cured crab before Smoke curing"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "lost a crab on the way to the hut"
	for tick in 600:
		Rules.step(s)
		if s.wildlife[id].has("food"):
			break
	if Rules.stored_food(s, s.buildings[1]) != Rules.Hunting.CRAB_FOOD or s.stock.food != food:
		return "crab meat must wait on the rack"
	s.tech.append(Tech.SMOKING)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or Rules.Hunting.yield_food(s, "crab") != 16:
		return "lost crab meat or wrong cured yield"
	for tick in 240:
		Rules.step(s)
		if not s.wildlife.has(id):
			break
	if s.wildlife.has(id) or s.stock.food != food + Rules.Hunting.CRAB_FOOD:
		return "a stored crab changed value or failed to arrive"
	return ""


static func _hunt() -> String:
	var s := _camp(Rules.SMALL_MAP)
	var prey: Dictionary = s.wildlife.lizard0
	s.wildlife = {prey.id: prey}
	if not Rules.assign(s, prey) or Rules.worker(s, prey):
		return "assigned a worker directly to live prey"
	for tech in [Tech.SUSTAINABLE_LIVING, Tech.HUNTING]:
		if not Rules.research_lock(s, "hunting_hut"):
			return "unlocked the hut before Hunting"
		if Rules.research(s, tech):
			return "could not start " + Rules.tech_data(s, tech).name
		for tick in Tech.NODES[tech].seconds * 30:
			Rules.advance_research(s)
	if not Rules.research_lock(s, "fishery"):
		return "unlocked fishing in the Ashlands"
	s.stock.wood = 15
	for kind: String in ["hunting_hut", "archery"]:
		if Fixtures.build(s, kind, Rules.suggested_site(s, kind)):
			return "could not build " + kind
	var hut: Dictionary = s.buildings[1]
	s.hero.x = hut.x
	s.hero.y = hut.y
	if Rules.train(s, "archer") or Rules.post_troop(s, hut, s.people[0]):
		return "could not post a hunter"
	if Rules.distance(hut, prey) <= Rules.post_radius(s, "archer") or not Rules.prey_in_range(s, hut):
		return "expected a lizard beyond tower range"
	var food: float = s.stock.food
	for tick in 30:
		Rules.step(s)
	if not s.people[0].moving or not prey.hp:
		return "hunter should approach before shooting"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or Rules.posted_troop(s, s.buildings[1], "hunter") != s.people[0]:
		return "lost the hunter on the trail"
	prey = s.wildlife.lizard0
	for tick in 300:
		Rules.step(s)
		if not prey.hp:
			break
	if prey.hp or Rules.distance(s.people[0], prey) > Rules.UNITS.archer.range or s.kills:
		return "hunter failed to take a normal bow shot"
	for tick in 600:
		Rules.step(s)
		if Rules.worker(s, prey):
			break
	if not Rules.worker(s, prey) or s.stock.food != food:
		return "no carrier or premature deposit"
	var carrier: Dictionary = Rules.worker(s, prey)
	carrier.load = 8
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted cured meat before researching it"
	carrier.load = Rules.Hunting.LIZARD_FOOD
	s.tech.append(Tech.SMOKING)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not is_same(s.hearth, s.buildings[0]) or Rules.Hunting.yield_food(s) != 8:
		return "lost in-flight catch on load"
	for tick in 600:
		Rules.step(s)
		if not s.wildlife.has(prey.id):
			break
	if s.stock.food != food + Rules.Hunting.LIZARD_FOOD or s.wildlife.has(prey.id):
		return "old catch must keep its original value"
	return ""


static func _tower() -> String:
	var s := _camp()
	s.tech = [Tech.SUSTAINABLE_LIVING, Tech.FARMING, Tech.HUNTING, Tech.SMOKING]
	s.stock.wood = 24
	s.stock.stone = 5
	for kind: String in ["tower", "archery", "tavern"]:
		if Fixtures.build(s, kind, Rules.suggested_site(s, kind)):
			return "could not build " + kind
	var tower: Dictionary = s.buildings[1]
	s.hero.x = tower.x
	s.hero.y = tower.y
	if Rules.train(s, "archer") or Rules.post_troop(s, tower, s.people[0]):
		return "could not post a hunter"
	s.wildlife.clear()
	Rules.add_animal(s, s.hearth, 0, 42)
	var food: float = s.stock.food
	for tick in 300:
		Rules.step(s)
	if s.wildlife or s.kills or s.stock.food != food + 8 or Rules.Tavern.find(s).fare != ["lizard"]:
		return "tower hunt failed to deliver cured meat to the village"
	if not Saves.decode_run(Saves.encode_run(s)):
		return "lost the new tavern dish on load"
	return ""


static func _forge() -> String:
	var s := _camp()
	s.tech = [Tech.ORIGIN]
	s.stock.stone = 5
	var lava := Rules.cell_center(s.map, s.map.tiles.find("magma"))
	var stock: Dictionary = s.stock.duplicate()
	if Rules.land(s.map, lava.x, lava.y) or not Rules.build(s, "forge", lava) or s.stock != stock:
		return "walked or built on magma, or paid for an invalid site"
	var pos := Rules.suggested_site(s, "forge")
	if Fixtures.build(s, "forge", pos):
		return "construction failed"
	var forge: Dictionary = s.buildings.back()
	s.enemies = [Rules.actor("wolf", forge, 100)]
	Rules._defend(s, forge)
	if s.enemies[0].hp != 100 or Rules.defense_range(s, "forge"):
		return "the forge still attacks"
	if Rules.tool_speed(s) != 1.5 or not Rules.locked(s, "forge"):
		return "heated tool rate or duplicate forge"
	for kind: String in ["wood", "stone"]:
		var node: Dictionary = Rules.find_work(s, kind)
		var worker: Dictionary = s.people[0]
		worker.x = node.x
		worker.y = node.y
		worker.work = 0.0
		Rules._haul(s, worker, node, Rules.STEP)
		if not is_equal_approx(worker.work, Rules.STEP * 1.5):
			return "forge did not speed up " + kind
	for i in s.map.tiles.size():
		if s.map.tiles[i] == "magma":
			s.map.tiles[i] = "ash"
	if Rules.tool_speed(s) != 1.25:
		return "ordinary tool rate"
	return ""


static func _weather() -> String:
	var s := _camp()
	s.wildlife.erase("lizard0")
	s.wildlife.erase("ram1")
	s.wildlife.erase("lizard2")
	for i in 12:
		s.elapsed = s.nextWeather
		Rules._update_weather(s)
		if not i:
			if s.weather != "cinders" or not s.wildlife.has("lizard0"):
				return "first cinders did not draw out a lizard"
			for tick in roundi(60.0 / Rules.STEP) - 1:
				s.elapsed += Rules.STEP
				Rules._update_weather(s)
				if s.wildlife.has("lizard2"):
					return "cinders drew a second lizard before a full minute"
			s.elapsed += Rules.STEP
			Rules._update_weather(s)
			if not s.wildlife.has("lizard2") or s.wildlife.has("ram1"):
				return "cinders skipped the next minute"
		if s.weather == s.previousWeather or s.weather not in Rules.ASH_FORECASTS:
			return "invalid weather front"
		s = Saves.decode_run(Saves.encode_run(s))
		if not s:
			return "could not resume weather"
	s.map.tiles[0] = "water"
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted water in an Ashlands save"
	return ""
