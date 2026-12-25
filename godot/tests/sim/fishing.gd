extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Tech = Rules.Tech
const Fish = Rules.Fishing


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed fishing checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_unlocks, _placement, _ponds, _big_fish, _schools, _bank, _boat, _storage, _saved_farm]:
		var error: String = check.call()
		if error:
			errors.append("Fishing " + check.get_method() + "  " + error)
	return errors


static func _camp(region := "valley") -> Dictionary:
	var s := Rules.create_game(42, "warden", region, Rules.SMALL_MAP)
	Rules.build(s, "fire", s.hero)
	s.tech = [Tech.SUSTAINABLE_LIVING, Tech.FISHING]
	return s


static func _hut(s: Dictionary) -> Dictionary:
	var site := Rules.suggested_site(s, "fishery")
	if Fixtures.build(s, "fishery", site):
		return {}
	var hut: Dictionary = s.buildings.back()
	Rules.assign(s, hut)
	return hut


static func _unlocks() -> String:
	var s := _camp()
	var site := Rules.suggested_site(s, "fishery")
	s.tech = []
	var stock: Dictionary = s.stock.duplicate()
	if not Rules.research(s, Tech.FISHING) or not Rules.research(s, Tech.FARMING) or Rules.research(s, Tech.SUSTAINABLE_LIVING):
		return "food branches before Sustainable living"
	for i in 120:
		Rules.step(s)
	if not Rules.build(s, "farm", site) or not Rules.build(s, "fishery", site) or not Rules.research(s, Tech.BOATBUILDING):
		return "Sustainable living should unlock only research"
	if s.stock.food != stock.food - 1 or s.stock.wood != stock.wood or Rules.research(s, Tech.FISHING):
		return "early charge or locked fishing"
	for i in 180:
		Rules.step(s)
	var dry := Rules.suggested_site(s, "tower")
	if Rules.build(s, "fishery", dry) != "Build within 2 tiles of water" or s.stock.wood != stock.wood:
		return "inland placement or charge"
	var water := Rules.cell_center(s.map, Fish.berth(s.map, site))
	if Rules.build(s, "fishery", water) != "Find dry land" or not Rules.locked(s, "farm"):
		return "water placement or farming bypass"
	var hut := _hut(s)
	if not hut or not Rules.improve_hut(s, hut, false) or not Rules.assign(s, hut):
		return "shore site, early upgrade or duplicate assignment"
	s.tech.append(Tech.BOATBUILDING)
	if not Rules.improve_hut(s, hut, true) or Rules.improve_hut(s, hut, false) or hut.has("boat"):
		return "boat must be built separately after the upgrade"
	s.stock.wood = 0
	if not Rules.improve_hut(s, hut, true) or hut.has("boat") or s.stock.wood:
		return "boat without timber"
	s.stock.wood = Rules.BOAT_COST.wood * 2
	if Rules.improve_hut(s, hut, true) or not Rules.improve_hut(s, hut, true) or s.stock.wood != Rules.BOAT_COST.wood:
		return "duplicate boat charge"
	return ""


static func _placement() -> String:
	var map := {"cols": 7, "rows": 3, "tiles": []}
	map.tiles.resize(map.cols * map.rows)
	map.tiles.fill("grass")
	var hut := Rules.cell_center(map, 10)
	map.tiles[7] = "water"
	if Fish.berth(map, hut) >= 0:
		return "allowed a hut three tiles from water"
	map.tiles[8] = "water"
	if Fish.landing(map, hut) != {"bank": 9, "spot": 8}:
		return "missing bank one tile beyond the hut"
	map.tiles[11] = "water"
	if Fish.berth(map, hut) != 11:
		return "a farther dock displaced adjacent water"
	map.tiles[11] = "grass"
	map.tiles[9] = "mountain"
	if Fish.berth(map, hut) >= 0:
		return "reached water through a mountain"
	map.tiles[2] = "water"
	if Fish.landing(map, hut) != {"bank": 3, "spot": 2}:
		return "missing bank around a corner"
	return ""


static func _ponds() -> String:
	var map := {"seed": 42, "cols": 19, "rows": 9, "tiles": []}
	map.tiles.resize(map.cols * map.rows)
	map.tiles.fill("grass")
	# Each pair touches at a corner. The top two ponds also straddle the row break.
	var lake := Rect2i(8, 4, 5, 5)
	for rect: Rect2i in [Rect2i(0, 0, 4, 2), Rect2i(4, 2, 3, 3), Rect2i(13, 0, 6, 4), lake]:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				map.tiles[y * map.cols + x] = "water"
	Rules.index_terrain(map, true)
	if map.tiles[0] != "grass" or map.tiles.count("water") != 9 + 24 + 25:
		return "expected only the eight-tile puddle to dry up"
	var spots := 0
	for pool: PackedInt32Array in map.schoolPools:
		for cell in pool:
			if not lake.has_point(Vector2i(cell % map.cols, cell / map.cols)):
				return "school can move into a small pond"
			spots += 1
	if spots != 25:
		return "expected all 25 lake tiles to support schools"

	var s := _camp()
	var puddle := Rules._index(s.map, s.hero.x, s.hero.y) + 1
	s.map.tiles[puddle] = "water"
	s.map.schools.append(puddle)
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted a school in a puddle"
	return ""


static func _big_fish() -> String:
	var map := {"seed": 42, "cols": 18, "rows": 18, "tiles": []}
	map.tiles.resize(map.cols * map.rows)
	map.tiles.fill("grass")
	for y in range(1, 17):
		for x in range(1, 17):
			map.tiles[y * map.cols + x] = "water"
	map.tiles[0] = "water"
	Rules.index_terrain(map)
	if map.finCells or not map.schoolPools:
		return "a diagonal outlet should leave the lake to ordinary schools"

	# Move one tile to open a channel at exactly 256 connected tiles.
	map.tiles[0] = "grass"
	map.tiles[1] = "water"
	map.tiles[16 * map.cols + 16] = "grass"
	Rules.index_terrain(map)
	if not map.finCells:
		return "no fins in a large lake with an outlet"
	map.tiles[16 * map.cols + 15] = "grass"
	Rules.index_terrain(map)
	if map.finCells or not map.schoolPools:
		return "a 255-tile inlet should have only ordinary schools"

	map.tiles[1] = "grass"
	map.biome = "salt_coast"
	Rules.index_terrain(map)
	if not map.finCells:
		return "missing Salt Coast exception for sheltered water"
	return ""


static func _schools() -> String:
	var s := _camp()
	var first: Array = s.map.schools.duplicate()
	if not first or first != _camp().map.schools or s.rng != s.seed:
		return "unseeded schools or changed event rolls"
	var shore := 0
	for cell in s.map.tiles.size():
		if s.map.tiles[cell] == "water" and Fish.near_shore(s.map, cell):
			shore += 1
	var coastal := 0
	var fins := 0
	for cell: int in first:
		if s.map.tiles[cell] != "water":
			return "school on land"
		coastal += int(Fish.near_shore(s.map, cell))
		fins += int(cell in s.map.finCells)
	if coastal != ceili(shore / 30.0) or not fins or coastal + fins >= first.size():
		return "expected shore schools, offshore schools and big fish"
	for cell: int in s.map.finCells:
		if cell % s.map.cols < 3 or cell % s.map.cols >= s.map.cols - 3:
			return "fin too close to the map edge"
		for y in range(-3, 4):
			for x in range(-3, 4):
				if x * x + y * y > 9:
					continue
				var i: int = cell + y * s.map.cols + x
				if i < 0 or i >= s.map.tiles.size() or s.map.tiles[i] != "water":
					return "fin without room to circle"

	s.elapsed = Rules.SCHOOL_INTERVAL
	Fish.update_schools(s)
	var moved: Dictionary = s.map.schoolChange
	if not moved or moved.from not in first or moved.to in first:
		return "missing school transition"
	var expected := first.duplicate()
	expected.erase(moved.from)
	expected.append(moved.to)
	if s.map.schools != expected:
		return "expected exactly one school to move"
	if s.map.schools.size() != first.size() or Fish.near_shore(s.map, moved.from) != Fish.near_shore(s.map, moved.to):
		return "changed the number of shore or offshore schools"

	var saved := Saves.encode_run(s)
	if "schoolPools" in saved or "schoolChange" in saved or "finCells" in saved or "nodeByCell" in saved or "renewableIndices" in saved:
		return "derived map indexes leaked into the save"
	var resumed := Saves.decode_run(saved)
	if not resumed or resumed.map.schools != s.map.schools or resumed.map.finCells != s.map.finCells:
		return "lost current schools on reload"
	var changes := 0
	for i in roundi(Rules.SCHOOL_INTERVAL / Rules.STEP):
		s.elapsed += Rules.STEP
		resumed.elapsed = s.elapsed
		Fish.update_schools(s)
		Fish.update_schools(resumed)
		if s.map.schoolChange.at == s.elapsed:
			changes += 1
	if resumed.map.schools != s.map.schools or resumed.rng != s.seed or s.rng != s.seed:
		return "reloading changed the next schools or event rolls"
	if changes < 2:
		return "schools did not move at separate times"

	s = _camp()
	s.elapsed = Rules.SCHOOL_INTERVAL
	s.people[0].spot = moved.from
	Fish.update_schools(s)
	if s.map.schools != first:
		return "moved a reserved school"
	s.people[0].erase("spot")
	s.map.schools.erase(moved.from)
	Fish.update_schools(s)
	if s.map.schools.size() != first.size() or moved.to not in s.map.schools:
		return "depleted water never refilled"
	s.map.schools.append(moved.from)
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted two schools in one pool"
	s.map.schools.erase(moved.from)

	s.map.schools.append(Rules._index(s.map, s.hero.x, s.hero.y))
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted school on land"
	return ""


static func _bank() -> String:
	var s := _camp()
	var hut := _hut(s)
	if not hut:
		return "no fishing site in Lakeside Meadow"
	s.tech.append(Tech.FARMING)
	if Fixtures.build(s, "tavern", Rules.suggested_site(s, "tavern")):
		return "could not build a tavern"
	var inn := Rules.Tavern.find(s)
	s.map.schools = []
	var p: Dictionary = s.people[0]
	for i in 300:
		Rules.step(s)
		if p.work > 0:
			break
	if not p.work or p.has("voyage") or not Rules.land(s.map, p.x, p.y) or not Fish.near_shore(s.map, p.spot):
		return "no shore cast"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.people[0].bank != p.bank or saved.people[0].spot != p.spot:
		return "lost cast on reload"

	saved.map.schools = [p.spot]
	saved = Saves.decode_run(Saves.encode_run(saved))
	if not saved or saved.map.schools != [p.spot]:
		return "lost the school being fished"
	var fisher: Dictionary = saved.people[0]
	saved.rng = 0
	fisher.work = Rules.CAST_TIME
	Rules.step(saved)
	if fisher.load != Rules.SCHOOL_FOOD or not fisher.get("driftwood") or saved.map.schools:
		return "ordinary school should guarantee a catch and still roll for timber"

	var bank: int = p.bank
	p.work = Rules.CAST_TIME
	s.rng = 1500 # Next draw exceeds the base catch chance.
	Rules.step(s)
	if p.carrying or s.stock.food != 20:
		return "ordinary cast could not miss"
	Rules.step(s)
	if p.bank == bank:
		return "repeated shore location"
	for i in 300:
		Rules.step(s)
		if p.work > 0:
			break
	s.rng = 0
	p.work = Rules.CAST_TIME
	Rules.step(s)
	if p.load != Rules.CATCH_FOOD or s.stock.food != 20 or not Rules.release(s, p):
		return "base catch or early credit"
	for i in 400:
		Rules.step(s)
		if not p.carrying:
			break
	if p.carrying or Rules.distance(p, hut) > 12 or Rules.stored_food(s, hut) != Rules.CATCH_FOOD:
		return "shore fisherman did not unload at the hut"
	if s.stock.food != 20 or Rules.food_balance(s) != -4 or inn.fare:
		return "stored fish counted toward stock, food trend or tavern fare"
	if Rules.release(s, p) or p.has("bank") or p.job:
		return "shore recall"
	s.clock = Rules.DUSK
	s.waves.clear()
	for tick in 60:
		Rules.step(s)
	if Rules.stored_food(s, hut) != Rules.CATCH_FOOD or s.stock.food != 20:
		return "started a pickup at night"
	s.clock = 30
	for tick in 600:
		Rules.step(s)
		if s.stock.food > 20:
			break
	if s.stock.food != 20 + Rules.CATCH_FOOD or Rules.food_balance(s) != Rules.CATCH_FOOD - 4 or hut.fish or inn.fare != ["fishery"]:
		return "delivery, food trend or tavern fare after recalling the fisherman"
	return ""


static func _boat() -> String:
	var s := _camp("salt_coast")
	s.stock.wood += Rules.BOAT_COST.wood
	var hut := _hut(s)
	s.tech.append(Tech.BOATBUILDING)
	if Rules.improve_hut(s, hut, false) or Rules.improve_hut(s, hut, true):
		return "could not launch"
	var p: Dictionary = s.people[0]
	var dock := Fish.berth(s.map, hut)
	var lake := Rules._paths(s.map, dock, -1, true)
	var pool := -1
	for cell: int in s.map.finCells:
		# Leave room for a recall and finish the round trip before the first meal.
		var distance := Rules.distance(hut, Rules.cell_center(s.map, cell))
		if lake[cell] >= 0 and distance > 96 and distance < 240:
			pool = cell
			break
	if pool < 0:
		return "no big fish offshore"
	s.map.schools = [pool]
	for i in 300:
		Rules.step(s)
		if p.has("voyage") and Rules.distance(p, hut) > 50:
			break
	if not p.has("voyage") or p.spot != pool or Rules.land(s.map, p.x, p.y):
		return "failed to sail to the school"
	var coast := Saves.decode_run(Saves.encode_run(s))
	coast.people = [coast.people[0]]
	coast.hero.x = hut.x + 120
	var wolf := Rules.actor("wolf", hut, 43)
	coast.enemies = [wolf]
	Rules.fight(coast, Rules.STEP)
	if Rules.distance(wolf, p) > 68 or not wolf.moving:
		return "raider stranded by a passing boat"
	var recalled := Saves.decode_run(Saves.encode_run(s))
	if not recalled or not recalled.buildings[1].boat or recalled.people[0].voyage != p.voyage:
		return "lost boat in transit"
	var other: Dictionary = recalled.people[0]
	Rules.release(recalled, other)
	for i in 300:
		Rules.step(recalled)
		if not other.job:
			break
	if other.job or other.has("voyage") or not Rules.land(recalled.map, other.x, other.y):
		return "recall stranded a worker"
	for i in 1200:
		Rules.step(s)
		if Rules.land(s.map, p.x, p.y):
			return "boat crossed land"
		if p.work > 0:
			break
	if not p.work:
		return "never cast from boat"
	p.work = Rules.CAST_TIME - Rules.STEP
	s.rng = 0 # The big fish escapes.
	var miss := Saves.decode_run(Saves.encode_run(s))
	if not miss:
		return "lost cast at a big fish on reload"
	var empty: Dictionary = miss.people[0]
	Rules.step(miss)
	if pool in miss.map.schools or empty.carrying or empty.load or empty.has("driftwood") or miss.stock != s.stock:
		return "escaped fish left a school or gave a reward"
	if not empty.get("brokenRod") or empty.work:
		return "escape should break the rod"
	var stop := Rules.cell_center(miss.map, empty.voyage[0])
	for tick in floori(Fish.SNAP_PAUSE / Rules.STEP):
		if tick == 5:
			miss = Saves.decode_run(Saves.encode_run(miss))
			if not miss or not miss.people[0].get("brokenRod"):
				return "lost broken rod during the pause"
			empty = miss.people[0]
		Rules.step(miss)
		if empty.moving or empty.work or Rules.distance(empty, stop):
			return "moved or recast during the pause after a snap"
	for i in 3:
		Rules.step(miss)
	if not empty.moving or not Rules.distance(empty, stop):
		return "did not start rowing home after the pause"
	for i in 1200:
		Rules.step(miss)
		if empty.work or empty.carrying:
			return "cast again before replacing the rod"
		if not empty.has("voyage"):
			break
	if Rules.distance(empty, hut) or empty.has("brokenRod") or empty.has("spot") or empty.job != hut.id:
		return "failed to replace the rod at the hut"
	Rules.step(miss)
	if not empty.has("voyage"):
		return "did not resume fishing with the new rod"

	s.rng = 42 # Land the fish, then find driftwood.
	Rules.step(s)
	if not p.get("driftwood") or p.load != Rules.SCHOOL_FOOD or pool in s.map.schools or s.stock.food != 20:
		return "school catch or bonus"
	var wood: int = s.stock.wood
	var lost := Saves.decode_run(Saves.encode_run(s))
	lost.people[0].hp = 0
	Rules.step(lost)
	if Rules.worker(lost, lost.buildings[1]) or lost.stock != s.stock:
		return "lost cargo reached the hearth or left the hut occupied"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.people[0].carrying:
		return "lost returning boat"
	p = s.people[0]
	for i in 1200:
		Rules.step(s)
		if not p.carrying:
			break
		if s.stock.wood != wood or (p.has("voyage") and Rules.land(s.map, p.x, p.y)):
			return "bonus before delivery or boat on land"
	hut = s.buildings[1]
	if p.carrying or p.has("voyage") or Rules.distance(p, hut) or Rules.stored_food(s, hut) != Rules.SCHOOL_FOOD:
		return "boat did not unload at the dock"
	if s.stock.wood != wood or s.stock.food != 20:
		return "boat credited the catch before delivery"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "lost catch at the dock"
	hut = s.buildings[1]
	var cargo: Dictionary = hut.fish.values()[0]
	for tick in 300:
		Rules.step(s)
		if Rules.worker(s, cargo):
			break
	var carrier: Variant = Rules.worker(s, cargo)
	if not carrier or Rules.distance(carrier, hut) > 12 or Rules.worker(s, hut) != s.people[0] or carrier == s.people[0]:
		return "fetching fish displaced the fisherman"
	if s.stock.wood != wood or s.stock.food != 20 or Rules.stored_food(s, hut):
		return "hauler paid out or duplicated the catch at pickup"
	lost = s.duplicate(true)
	Rules.worker(lost, cargo).hp = 0
	Rules.step(lost)
	if Rules.stored_food(lost, lost.buildings[1]) != Rules.SCHOOL_FOOD or lost.stock != s.stock:
		return "losing the hauler should make the catch available again"
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed:
		return "lost fish hauler on reload"
	for tick in 360:
		Rules.step(s)
		Rules.step(resumed)
		if not carrier.job:
			break
	if carrier.job or Rules.distance(carrier, s.hearth) > 19 or s.stock.wood != wood + 2 or s.stock.food != 20 + Rules.SCHOOL_FOOD:
		return "no hearth delivery"
	if s.stock != resumed.stock or s.rng != resumed.rng or hut.fish or resumed.buildings[1].fish:
		return "delivery changed after reload"
	if not Saves.decode_run(Saves.encode_run(s)):
		return "save after delivery"
	return ""


static func _storage() -> String:
	var s := _camp()
	var hut := _hut(s)
	var fisher: Dictionary = s.people[0]
	var haulers: Array = s.people.slice(1)
	s.people.resize(1)
	s.stock.food = 100
	if Rules.idle(s) or Rules.storage_capacity(s) != 2:
		return "expected two rack slots and no free haulers"
	for limit in [2, 4]:
		for tick in 4800:
			Rules.step(s)
			if Rules.hut_loads(s, hut).size() == limit:
				break
		if Rules.hut_loads(s, hut).size() != limit or not Rules.stored_food(s, hut):
			return "hut never filled"
		var saved := Saves.decode_run(Saves.encode_run(s))
		if not saved:
			return "could not save a full hut"
		var error := _self_delivery(saved)
		if error:
			return error
		if limit == 2:
			s.stock.wood = 4
			if Rules.research(s, Tech.STOREKEEPING) or s.stock.wood or Rules.storage_capacity(s) != 2:
				return "storekeeping payment or premature bonus"
			for tick in Tech.NODES[Tech.STOREKEEPING].seconds * 30:
				Rules.advance_research(s)
			if Rules.storage_capacity(s) != 4 or not Rules.research(s, Tech.STOREKEEPING):
				return "storekeeping should double storage once"
		else:
			var invalid := s.duplicate(true)
			invalid.tech.erase(Tech.STOREKEEPING)
			if Saves.decode_run(Saves.encode_run(invalid)):
				return "accepted four loads without Storekeeping"

	s.people.append_array(haulers)
	for p: Dictionary in haulers:
		p.x = hut.x
		p.y = hut.y
	Rules.step(s)
	if Rules.idle(s) or not Saves.decode_run(Saves.encode_run(s)) or Rules.waiting_loads(s, hut).size() != 1:
		return "three haulers should leave one catch on the rack"
	for tick in 600:
		Rules.step(s)
		if fisher.has("spot"):
			return ""
	return "the fisherman stayed idle after delivery freed a rack slot"


static func _self_delivery(s: Dictionary) -> String:
	var hut: Dictionary = s.buildings[1]
	var fisher: Dictionary = s.people[0]
	var catch_with_timber: Dictionary = hut.fish.values()[0]
	catch_with_timber.food = Rules.SCHOOL_FOOD
	catch_with_timber.driftwood = true
	var waiting := Rules.stored_food(s, hut)
	var stock: Dictionary = s.stock.duplicate()
	Rules.step(s)
	if not fisher.carrying or not hut.fish.has(fisher.job) or Rules.worker(s, hut) != fisher or Rules.find_work(s, "fishery"):
		return "the lone fisherman should take a catch and keep the hut staffed"
	if Rules.stored_food(s, hut) != waiting - fisher.load or s.stock != stock or hut.has("catches"):
		return "pickup duplicated or credited the catch"
	var amount: int = fisher.load
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed:
		return "could not save a fisherman delivering fish"
	fisher.fishery = "wrong hut"
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted a fisherman returning to the wrong hut"
	var person: Dictionary = resumed.people[0]
	var home: Dictionary = resumed.buildings[1]
	for tick in 600:
		Rules.step(resumed)
		if person.has("spot"):
			break
	if person.job != home.id or not person.has("spot") or person.has("fishery"):
		return "the fisherman did not resume casting after delivery"
	if resumed.stock.food != stock.food + amount or resumed.stock.wood != stock.wood + 2:
		return "the fisherman should deliver fish and driftwood together"
	if home.catches.size() != 1 or home.fish.size() != Rules.storage_capacity(s) - 1:
		return "expected one catch delivered after reloading"
	return ""


static func _saved_farm() -> String:
	var s := _camp()
	s.tech = [Tech.SUSTAINABLE_LIVING, Tech.FARMING]
	Fixtures.build(s, "farm", Rules.suggested_site(s))
	Rules.assign(s, s.buildings.back())
	s.hearth.research = {"id": Tech.SOWING, "remaining": 3.0}
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or Rules.locked(saved, "farm") or not Rules.locked(saved, "fishery") or saved.map.schools != s.map.schools:
		return "lost existing farms or unlocked fishing"
	if saved.hearth.research.remaining != 3.0 or not Rules.worker(saved, saved.buildings.back()):
		return "lost paid Sowing project or farmer"
	s.map.erase("schools")
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted missing school state"
	return ""
