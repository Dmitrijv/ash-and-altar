extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Menus = preload("res://ui/menus.gd")


func _initialize() -> void:
	quit(1)
	var issues := run()
	for issue in issues:
		printerr(issue)
	if issues.is_empty():
		print("Passed hunting checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_grazing, _regional_game, _watch, _hut, _search, _hut_delivery, _storage, _delivery, _interruption]:
		var error: Variant = check.call()
		if error == null or error:
			errors.append("Hunting %s: %s" % [check.get_method(), error])
	return errors


static func _camp(post := "tower") -> Dictionary:
	var s := Rules.create_game(471064, "warden", "valley", Rules.SMALL_MAP)
	s.stock.wood = 20
	Rules.build(s, "fire", s.hero)
	Rules.step(s)
	if post == "hunting_hut":
		s.tech = [Rules.Tech.SUSTAINABLE_LIVING]
	Fixtures.build(s, post, {"x": s.hero.x + 120, "y": s.hero.y - 48})
	Fixtures.build(s, "archery", Rules.suggested_site(s, "archery"))
	Rules.train(s, "archer")
	s.hero.x += 120
	s.hero.y -= 48
	Rules.post_troop(s, s.buildings[1], s.people[0])
	return s


static func _same_herd(a: Dictionary, b: Dictionary) -> bool:
	if a.keys() != b.keys():
		return false
	for id: String in a:
		var before: Dictionary = a[id]
		var after: Dictionary = b[id]
		if before.rng != after.rng or before.moving != after.moving or Rules.distance(before, after) > 0.00001:
			return false
		if not is_equal_approx(before.graze, after.graze) or not is_equal_approx(before.heading, after.heading):
			return false
		if before.has("goal") != after.has("goal") or (before.has("goal") and Rules.distance(before.goal, after.goal) > 0.00001):
			return false
	return true


static func _grazing() -> String:
	var s := Rules.create_game(42, "warden", "valley", Rules.SMALL_MAP)
	if s.wildlife.size() != Rules.herd_size(s.map) or s.wildlife != Rules.retry(s).wildlife:
		return "scouting should start with the seeded herd"
	var herd: Dictionary = s.wildlife.duplicate(true)
	var walking_since := {}
	var last_step := {}
	var meadow := 0
	var longest := 0.0
	for tick in 1800:
		Rules.step(s)
		for d: Dictionary in s.wildlife.values():
			var cell := Rules._index(s.map, d.x, d.y)
			if not Rules.pasture(s, cell):
				return "deer walked into an obstacle"
			if d.moving:
				if not walking_since.has(d.id):
					walking_since[d.id] = tick
				last_step[d.id] = tick
			elif walking_since.has(d.id):
				if (tick - walking_since[d.id]) * Rules.STEP < 2.5:
					return "a blocked corner cut a walk short"
				walking_since.erase(d.id)
			if (tick - last_step.get(d.id, 0)) * Rules.STEP > 20:
				return "a deer got stuck between grazing stops"
			meadow += int(s.map.tiles[cell] == "meadow")
			longest = maxf(longest, Rules.distance(herd[d.id], d))
	if s.rng != s.seed or s.elapsed or s.clock or s.people[0].hunger:
		return "scouting advanced campaign time or gameplay rolls"
	if longest < 12 * Rules.TILE or meadow < 900 * s.wildlife.size():
		return "expected sustained travel and a preference for meadows"

	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not _same_herd(s.wildlife, saved.wildlife):
		return "could not resume the herd while scouting"
	Rules.build(saved, "fire", saved.hero)
	for i in 240:
		Rules.step(s)
		Rules.step(saved)
	if not _same_herd(s.wildlife, saved.wildlife):
		return "placing the hearth reset or redirected the herd"
	s.erase("wildlife")
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted missing wildlife"
	return ""


static func _regional_game() -> String:
	var species := {
		"valley": "pheasant", "frostmere": "hare", "riverlands": "beaver",
		"salt_coast": "puffin", "ashlands": "ram",
	}
	for region: String in species:
		var s := Rules.create_game(471064, "warden", region, Rules.SMALL_MAP)
		var kind: String = species[region]
		var id := kind + "1"
		if not s.wildlife.has(id) or kind not in Rules.Tavern.dishes(s.map):
			return "missing regional game or dish in " + region
		var animal: Dictionary = s.wildlife[id]
		var start := animal.duplicate()
		for tick in 450:
			Rules.step(s)
			var cell := Rules._index(s.map, animal.x, animal.y)
			if not Rules.pasture(s, cell, kind):
				return kind + " left its habitat"
		var resumed := Saves.decode_run(Saves.encode_run(s))
		if Rules.distance(start, animal) < Rules.TILE or not resumed or not _same_herd(s.wildlife, resumed.wildlife):
			return "could not roam and resume in " + region

		# A journey from before regional game may still have the original animal in this slot.
		animal.kind = Rules.base_wildlife_kind(s.map, animal.variant)
		animal.id = animal.kind + str(animal.variant)
		s.wildlife.erase(id)
		s.wildlife[animal.id] = animal
		resumed = Saves.decode_run(Saves.encode_run(s))
		if not resumed:
			return "lost an existing herd in " + region
		Rules.spawn_wildlife(resumed)
		if resumed.wildlife.has(id):
			return "doubled an occupied herd slot in " + region
	return ""


static func _watch() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	var archer: Dictionary = s.people[0]
	if Rules.prey_in_range(s, tower).size() != 2:
		return "placement preview lost the deer or pheasant"
	Rules.fight(s, Rules.STEP)
	if archer.cooldown:
		return "shot before reaching the deck"
	archer.x = tower.x
	archer.y = tower.y
	s.clock = Rules.DUSK
	Rules.fight(s, Rules.STEP)
	s.clock = Rules.DUSK - 1
	Rules.fight(s, Rules.STEP)
	if archer.cooldown:
		return "hunted at night or during a warning"
	s.clock = 10
	var wolf := Rules.actor("wolf", {"x": tower.x + 150, "y": tower.y}, 50)
	s.enemies = [wolf]
	Rules.fight(s, Rules.STEP)
	if wolf.hp != 38 or Rules.prey_in_range(s, tower).size() != 2:
		return "archer should defend the camp first"
	s.enemies.clear()
	Rules.fight(s, Rules.STEP)
	if Rules.prey_in_range(s, tower).size() != 2:
		return "hunt ignored the bow cooldown"
	archer.cooldown = 0.0
	Rules.recall_troop(s, tower, "deck")
	Rules.fight(s, Rules.STEP)
	return "free archer hunted" if archer.cooldown else ""


static func _hut() -> String:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	var site := Rules.suggested_site(s, "hunting_hut")
	var wood: int = s.stock.wood
	if not Rules.build(s, "hunting_hut", site) or s.stock.wood != wood:
		return "paid for a locked hut"
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING]
	s.stock.wood = 24
	if Rules.build(s, "hunting_hut", site) or not Saves.decode_run(Saves.encode_run(s)):
		return "could not save the hut under construction"
	for tick in 300:
		Rules.step(s)
	if s.sites:
		return "hunter's hut never finished"
	var hut: Dictionary = s.buildings.back()
	s.hero.x = hut.x
	s.hero.y = hut.y
	if not Rules.assign(s, hut) or not Rules.add_perch(s, hut):
		return "the hut accepted a worker or a second perch"
	if Fixtures.build(s, "archery", Rules.suggested_site(s, "archery")) or Rules.train(s, "archer") or Rules.train(s, "archer"):
		return "could not train two archers"
	var hunter: Dictionary = s.people[0]
	if Rules.post_troop(s, hut, hunter) or not Rules.post_troop(s, hut, s.people[1]):
		return "expected one archer per hut"
	var invalid := s.duplicate(true)
	invalid.people[1].post = hut.id
	if Saves.decode_run(Saves.encode_run(invalid)):
		return "loaded two hunters at one hut"
	invalid.people[1].erase("post")
	invalid.people[0].kind = "guard"
	if Saves.decode_run(Saves.encode_run(invalid)):
		return "loaded a guard at the hut"
	invalid.people[0].erase("post")
	if not Rules.post_troop(invalid, invalid.buildings[1], invalid.people[0]):
		return "posted a guard at the hut"

	hunter.x = hut.x
	hunter.y = hut.y
	s.wildlife.clear()
	var deer := Rules.add_animal(s, {"x": hut.x + 39 * Rules.TILE + 1, "y": hut.y}, 0, 42)
	if Rules.prey_in_range(s, hut) or Rules.deck_height(s, hunter):
		return "hut extended its range or raised the hunter onto a deck"
	deer.x -= 1
	if not Rules.prey_in_range(s, hut):
		return "deer at the edge of the circle should be in range"
	s.clock = Rules.DUSK
	deer.x = hut.x + 13 * Rules.TILE + 1
	if Rules.prey_in_range(s, hut):
		return "the night radius grew past 13 tiles"
	deer.x -= 1
	if not Rules.prey_in_range(s, hut):
		return "lost the edge of the night circle"
	s.clock = 10
	deer.x = hut.x + 216
	for tick in 45:
		Rules.step(s)
	var gap := Rules.distance(hunter, s.hearth)
	if gap <= 90 or not deer.hp:
		return "hunter did not move out toward the deer"
	Rules.trigger_raid(s)
	for tick in 30:
		Rules.step(s)
	if not Rules.raid_imminent(s) or Rules.lookout_report(s):
		return "hunter should not act as a lookout during a raid warning"
	if Rules.distance(hunter, s.hearth) >= gap or not deer.hp:
		return "hunter did not break off the chase at the warning"
	s.waves.clear()
	s.clock = Rules.DUSK
	deer.x = hunter.x
	deer.y = hunter.y
	Rules.fight(s, Rules.STEP)
	if not deer.hp:
		return "hunted at night"
	s.clock = 30
	s.messageTime = 0.0
	s.sounds.clear()
	Rules.fight(s, Rules.STEP)
	if deer.hp or s.sounds != ["bow"] or s.effects.back().kind != "arrow":
		return "failed to resume hunting with a bow"
	var impact: float = s.effects.back().duration - Rules.ARROW_FADE
	for tick in ceili(impact / Rules.STEP):
		if deer.hit <= Rules.HIT_FLASH or s.messageTime:
			return "deer fell before the arrow arrived"
		Rules.step(s)
	if deer.hit > Rules.HIT_FLASH or not s.message.begins_with("Deer down"):
		return "missing deer hit on impact"
	return ""


static func _search() -> String:
	var s := _camp("hunting_hut")
	var hut: Dictionary = s.buildings[1]
	var hunter: Dictionary = s.people[0]
	hunter.x = hut.x
	hunter.y = hut.y
	s.wildlife = {"deer5": s.wildlife.deer5}
	var deer: Dictionary = s.wildlife.deer5
	deer.graze = 16.0
	deer.rest = deer.graze
	if not Rules.prey_in_range(s, hut) or Rules.distance(hunter, deer) < 20 * Rules.TILE:
		return "expected distant game inside the hunting grounds"
	var empty := s.duplicate(true)
	empty.wildlife.clear()
	var rng: int = s.rng
	for tick in 90:
		Rules.step(s)
		Rules.step(empty)
		if Rules.distance(hunter, empty.people[0]) > 0.00001:
			return "unseen prey changed the hunter's route"
	if Rules.distance(hunter, hut) < 4 * Rules.TILE or not hunter.moving:
		return "the hunter waited at the hut instead of searching"
	if s.rng != rng:
		return "the search changed campaign rolls"

	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded:
		return "could not save a searching hunter"
	for tick in 90:
		Rules.step(s)
		Rules.step(loaded)
		if Rules.distance(hunter, loaded.people[0]) > 0.00001:
			return "reloading changed the search route"
	loaded.buildings[1].search = {"x": -1, "y": 0}
	if Saves.decode_run(Saves.encode_run(loaded)):
		return "accepted a search outside the map"
	return ""


static func _hut_delivery() -> String:
	var s := _camp("hunting_hut")
	var hut: Dictionary = s.buildings[1]
	var hunter: Dictionary = s.people[0]
	hunter.x = hut.x
	hunter.y = hut.y
	var food: float = s.stock.food
	s.wildlife.clear()
	var deer := Rules.add_animal(s, {"x": hut.x + 14 * Rules.TILE, "y": hut.y}, 0, 42)
	deer.rest = 16.0
	deer.graze = deer.rest
	for tick in 600:
		Rules.step(s)
		if Rules.worker(s, deer):
			break
	if hunter.job != deer.id or hunter.carrying != "food" or Rules.distance(hunter, deer) > 12:
		return "the hunter should collect the distant kill personally"
	if Rules.idle(s).size() != 3 or s.stock.food != food or "Hunter" not in Menus.roster(s)[0].name:
		return "a settler claimed the hunter's kill or the hunter lost their post"

	var rallied := s.duplicate(true)
	rallied.rallyAll = true
	for tick in 30:
		Rules.step(rallied)
	var archer: Dictionary = rallied.people[0]
	if archer.carrying or archer.job or archer.post != hut.id or Rules.distance(archer, hut) >= Rules.distance(hunter, hut):
		return "a rallied hunter should leave the kill and head for the hero"
	rallied.rallyAll = false
	for tick in 45:
		Rules.step(rallied)
	if archer.job != deer.id or rallied.stock.food != food:
		return "the hunter lost the kill after rally"

	var interrupted := Saves.decode_run(Saves.encode_run(s))
	if not interrupted:
		return "could not resume the hunter carrying meat"
	interrupted.waves.clear()
	interrupted.clock = Rules.DUSK
	for tick in 30:
		Rules.step(interrupted)
	var resumed: Dictionary = interrupted.people[0]
	if resumed.job or resumed.carrying or Rules.distance(resumed, interrupted.hearth) >= Rules.distance(hunter, s.hearth):
		return "hunter failed to leave the kill to defend the hearth"
	interrupted.clock = 30
	for tick in 90:
		Rules.step(interrupted)
	if resumed.job != deer.id or interrupted.stock.food != food:
		return "hunter did not retrieve the interrupted kill"
	if Rules.recall_troop(interrupted, interrupted.buildings[1], "hunter") or resumed.job or Rules.Hunting.update(interrupted, true):
		return "recalling the hunter should leave the kill for the next hunter"
	if not Saves.decode_run(Saves.encode_run(interrupted)):
		return "could not save an unfinished kill at a vacant hut"

	for kind in ["wood", "stone", "wood"]:
		Rules.assign(s, Rules.find_work(s, kind))
	for tick in 600:
		Rules.step(s)
		if not hunter.carrying:
			break
	if Rules.distance(hunter, hut) > 12 or Rules.stored_food(s, hut) != Rules.Hunting.FOOD or s.stock.food != food:
		return "meat should wait at the hut with no idle settlers"
	var invalid := s.duplicate(true)
	invalid.wildlife[deer.id].food += 1
	if Saves.decode_run(Saves.encode_run(invalid)):
		return "accepted extra food stored at the hut"
	if "haul meat" in Menus.objective(s) or Rules.release(s, s.people[1]):
		return "a staffed hut should not require a separate hauler"
	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded:
		return "could not resume meat stored at the hut"
	var hauler: Dictionary = loaded.people[1]
	for tick in 300:
		Rules.step(s)
		Rules.step(loaded)
		if hauler.carrying:
			break
	if hauler.job != deer.id or Rules.distance(hauler, hut) > 12 or loaded.stock.food != food:
		return "a settler should fetch the meat from the hut"
	if Rules.stored_food(loaded, hut) or not Saves.decode_run(Saves.encode_run(loaded)):
		return "the settler's load was duplicated at the hut or failed to save"
	for tick in 240:
		Rules.step(s)
		Rules.step(loaded)
	if loaded.stock.food != food + Rules.Hunting.FOOD or loaded.wildlife or hauler.job or loaded.stock != s.stock:
		return "expected one hearth delivery with or without a reload"
	return ""


static func _storage() -> String:
	var s := _camp("hunting_hut")
	var hut: Dictionary = s.buildings[1]
	s.stock.stone += 1
	var issue := Fixtures.build(s, "campfire", {"x": s.hearth.x + 8 * Rules.TILE, "y": s.hearth.y})
	if issue:
		return issue
	s.people.resize(1)
	s.people[0].x = hut.x
	s.people[0].y = hut.y
	s.wildlife.clear()
	for i in 3:
		var deer := Rules.add_animal(s, {"x": hut.x + 15 + i, "y": hut.y}, i, 42 + i)
		deer.graze = 15.0
		deer.rest = deer.graze
	for tick in 180:
		Rules.step(s)
		if Rules.hut_loads(s, hut).size() == 2:
			break
	if Rules.stored_food(s, hut) != 2 * Rules.Hunting.FOOD or Rules.prey_in_range(s, hut).size() != 1:
		return "the hunter should fill the rack before hauling"
	var error := _self_delivery(s.duplicate(true))
	if error:
		return error
	s.tech.append(Rules.Tech.STOREKEEPING)
	for tick in 90:
		Rules.step(s)
	if Rules.stored_food(s, hut) != 3 * Rules.Hunting.FOOD or not Saves.decode_run(Saves.encode_run(s)):
		return "the hunter did not resume after Storekeeping or the extra meat failed to save"
	return ""


static func _self_delivery(s: Dictionary) -> String:
	var hut: Dictionary = s.buildings[1]
	var hunter: Dictionary = s.people[0]
	var food: int = s.stock.food
	Rules.step(s)
	if not hunter.carrying or hunter.post != hut.id or Rules.stored_food(s, hut) != Rules.Hunting.FOOD or s.stock.food != food:
		return "the lone hunter should take one load without crediting it"
	if Rules.waiting_loads(s, hut).size() != 1 or Rules.hut_loads(s, hut).size() != 2:
		return "the load in transit should reserve a slot without appearing on the rack"
	if hunter.get("dropoff") != 3:
		return "the hunter should deliver to the closer campfire"
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed:
		return "could not save a hunter delivering meat"
	for tick in 30:
		Rules.step(s)
	s.rallyAll = true
	Rules.step(s)
	if hunter.carrying or hunter.job or hunter.has("dropoff") or Rules.stored_food(s, hut) != 2 * Rules.Hunting.FOOD or s.stock.food != food:
		return "a rally should leave both loads on the rack"
	if not Saves.decode_run(Saves.encode_run(s)):
		return "could not save an interrupted delivery"

	var home: Dictionary = resumed.buildings[1]
	for tick in 480:
		Rules.step(resumed)
		if resumed.stock.food > food and Rules.stored_food(resumed, home) == 2 * Rules.Hunting.FOOD:
			break
	if resumed.stock.food != food + Rules.Hunting.FOOD or Rules.stored_food(resumed, home) != 2 * Rules.Hunting.FOOD:
		return "the hunter should deliver once and hunt the remaining deer"
	return ""


static func _delivery() -> String:
	var s := _camp()
	var food: float = s.stock.food
	for tick in 330:
		Rules.step(s)
	var carriers: Array = s.people.filter(func(p): return p.carrying == "food")
	if carriers.size() != 2 or carriers[0].job == carriers[1].job or s.stock.food != food or s.kills:
		return "expected two distinct loads, no early food and no raid kills"
	var roster := Menus.roster(s)
	if Rules.release(s, carriers[0]) != "Wait for delivery":
		return "released a hauler before delivery"
	if "Venison" not in roster[carriers[0].id - 1].name or "Pheasant" not in roster[carriers[1].id - 1].name:
		return "missing delivery in People"
	var loaded := Saves.decode_run(Saves.encode_run(s))
	if not loaded:
		return "failed to reload venison and pheasant deliveries"
	carriers[0].load += 1
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted extra venison"
	for tick in 300:
		Rules.step(loaded)
	if loaded.stock.food != food + 2 * Rules.Hunting.FOOD or Rules.idle(loaded).size() != 3 or loaded.wildlife.size() != Rules.herd_size(loaded.map) - 2:
		return "did not pay once per animal and release both workers"
	loaded.clock = Rules.CYCLE - Rules.STEP
	loaded.waves.clear()
	Rules.step(loaded)
	if loaded.wildlife.size() != Rules.herd_size(loaded.map):
		return "missing fresh game after dawn"
	for p: Dictionary in carriers:
		var deer: Dictionary = loaded.wildlife[p.job]
		if Rules._spawn_view(loaded).has_point(Vector2(deer.x, deer.y)):
			return "replacement game appeared on screen at dawn"
	return ""


static func _interruption() -> String:
	var s := _camp()
	for kind in ["wood", "stone", "wood"]:
		Rules.assign(s, Rules.find_work(s, kind))
	for tick in 100:
		Rules.step(s)
	if "venison" not in Menus.objective(s) or Rules.idle(s):
		return "hunters interrupted assigned work or failed to signal an unclaimed deer"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or Rules.release(s, s.people[1]):
		return "could not free a worker after reload"
	var food: float = s.stock.food
	var p: Dictionary = s.people[1]
	s.waves.push_front({"time": s.clock + Rules.RAID_WARNING, "count": 1})
	if Rules.Hunting.update(s, Rules.hunting_safe(s)):
		return "an idle settler set out during a warning"
	s.waves.pop_front()
	Rules.step(s)
	if p.job or Rules.assign(s, Rules.find_work(s, "wood"), p.id) or Rules.release(s, p):
		return "a player order should take priority until pickup"
	for tick in 300:
		Rules.step(s)
		if p.carrying:
			break
	if p.carrying != "food":
		return "idle worker never collected the deer"
	var deer: Dictionary = Rules.employed_at(s, p)
	p.hp = 0
	Rules.step(s)
	if Rules.worker(s, deer) or s.stock.food != food or not s.wildlife.has(deer.id):
		return "carrier death should leave the deer available without paying"
	return ""
