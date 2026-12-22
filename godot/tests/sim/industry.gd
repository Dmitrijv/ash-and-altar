extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Tech = Rules.Tech


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed industry checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_toolcraft, _woodcutter_hut, _timber_pickup, _mill_site, _mill, _windmill, _routes, _quarry, _remote]:
		var error: String = check.call()
		if error:
			errors.append("Industry %s: %s" % [check.get_method(), error])
	return errors


static func _camp(seed: int = 471064) -> Dictionary:
	var s := Rules.create_game(seed, "warden")
	Rules.build(s, "fire", s.hero)
	return s


static func _toolcraft() -> String:
	var s := _camp()
	var stock: Dictionary = s.stock.duplicate()
	if not Rules.research(s, Tech.MILLING) or not Rules.research(s, Tech.QUARRYING) or s.stock != stock:
		return "skipped Toolcraft or charged too early"
	if Rules.research(s, Tech.TOOLCRAFT):
		return "shared root requires another branch"
	for tick in Tech.NODES[Tech.TOOLCRAFT].seconds * 30:
		Rules.advance_research(s)
	if Rules.tech_error(s, Tech.MILLING) or Rules.tech_error(s, Tech.QUARRYING):
		return "one branch requires the other"
	if not Rules.locked(s, "mill") or not Rules.locked(s, "quarry"):
		return "Toolcraft unlocked construction directly"
	for kind: String in ["wood", "stone", "berries"]:
		var site: Dictionary = Rules.find_work(s, kind)
		var p := Rules.idle_person(s)
		Rules.assign(s, site, p.id)
		p.x = site.x
		p.y = site.y
		Rules.feed_and_work(s, p, 1)
		if p.work != (1.0 if kind == "berries" else 1.25):
			return "incorrect gathering speed for " + kind
	return ""


static func _woodcutter_hut() -> String:
	var s := _camp()
	var before: int = s.stock.wood
	var site := Rules.suggested_site(s, "woodcutter_hut")
	if not Rules.build(s, "woodcutter_hut", site) or s.stock.wood != before:
		return "built or paid before Toolcraft"
	s.tech = [Tech.TOOLCRAFT]
	if Rules.site_rect(site, "woodcutter_hut") != Rules.site_rect(site, "house"):
		return "different footprint from a Cottage"
	if Rules.build(s, "woodcutter_hut", site) or s.stock.wood != before - 4:
		return "hut construction or cost"
	var tree: Dictionary = Rules.find_work(s, "wood", site)
	if tree not in Rules.timber_in_range(s, site) or Rules.woodcutter_bonus(s, tree):
		return "missed nearby tree in preview or sped up work before completion"
	Fixtures.finish(s)
	var hut: Dictionary = s.buildings.back()
	if not Rules.assign(s, hut) or Rules.delivery_destination(s, hut, "stone") != s.hearth:
		return "staffed the hut or accepted stone"
	var edge := {"x": hut.x + 5 * Rules.TILE, "y": hut.y}
	if Rules.woodcutter_bonus(s, edge) != 20:
		return "missed tree at the edge"
	edge.x += 1
	if Rules.woodcutter_bonus(s, edge):
		return "sped up work outside the ring"
	var p: Dictionary = s.people[0]
	if Rules.assign(s, tree, p.id):
		return "tree assignment"
	p.x = tree.x
	p.y = tree.y
	s.buildings.append(hut.duplicate())
	Rules.step(s)
	s.buildings.pop_back()
	if not is_equal_approx(p.work, Rules.STEP * 1.25 * 1.2):
		return "hut speed stacked or lost Toolcraft"
	for tick in 300:
		Rules.step(s)
		if p.carrying:
			break
	if p.get("dropoff") != s.buildings.find(hut) or p.load != 2 or s.stock.wood != before - 4:
		return "wrong drop-off, load or early credit"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.people[0].get("dropoff") != p.dropoff:
		return "lost hut delivery on reload"
	for tick in 180:
		Rules.step(saved)
		if not saved.people[0].carrying:
			break
	if saved.stock.wood != before - 4 or saved.buildings.back().amount != 2 or Rules.distance(saved.people[0], hut) > 19:
		return "timber should wait at the hut without entering shared stock"
	s = Saves.decode_run(Saves.encode_run(saved))
	if not s or s.buildings.back().amount != 2:
		return "lost stored timber on reload"
	hut = s.buildings.back()
	for tick in 180:
		Rules.step(s)
		if Rules.worker(s, hut):
			break
	var hauler: Variant = Rules.worker(s, hut)
	if not hauler or hauler.carrying != "wood" or hauler.load != 2 or hauler.has("dropoff") or hut.amount or s.stock.wood != before - 4:
		return "idle settler did not collect the timber for the hearth"
	saved = Saves.decode_run(Saves.encode_run(s))
	if not saved:
		return "lost timber on the way to the hearth"
	for tick in 180:
		Rules.step(saved)
		if not Rules.worker(saved, saved.buildings.back()):
			break
	if saved.stock.wood != before - 2 or saved.buildings.back().amount or saved.people[0].job != tree.id:
		return "hearth delivery or ongoing woodcutting"
	return ""


static func _timber_pickup() -> String:
	var s := _camp()
	s.tech = [Tech.TOOLCRAFT]
	if Fixtures.build(s, "woodcutter_hut", Rules.suggested_site(s, "woodcutter_hut")):
		return "could not build hut"
	var hut: Dictionary = s.buildings.back()
	var stock: int = s.stock.wood
	hut.amount = -1
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted negative timber"
	hut.amount = 8
	var p: Dictionary = s.people[0]
	p.x = hut.x
	p.y = hut.y
	s.clock = Rules.DUSK
	if Rules._pickup_trips(s):
		return "sent a hauler out after dark"
	s.clock = 0
	Rules.step(s)
	if p.job != hut.id or p.load != 6 or hut.amount != 2 or Rules._pickup_trips(s):
		return "wrong bundle or multiple haulers collecting the same stack"
	p.dropoff = s.buildings.find(hut)
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted a delivery back to the same hut"
	p.erase("dropoff")
	p.hp = 0
	Rules.step(s)
	if hut.amount != 8 or s.stock.wood != stock:
		return "a fallen hauler lost or credited timber"
	return ""


static func _windmill() -> String:
	var s := _camp()
	var center := {"x": s.hearth.x + 4 * Rules.TILE, "y": s.hearth.y}
	if not Rules.locked(s, "windmill"):
		return "Windmill available before Farming"
	s.tech = [Tech.SUSTAINABLE_LIVING, Tech.FARMING]
	s.stock.wood = 60
	s.map.nodes.clear()
	Rules.index_resources(s.map)
	for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.ONE]:
		var site := {"x": center.x + direction.x * 48, "y": center.y + direction.y * 48}
		if Fixtures.build(s, "farm", site):
			return "could not place field at " + str(direction)
	if Fixtures.build(s, "windmill", center):
		return "could not place Windmill between four fields"
	var mill: Dictionary = s.buildings.back()
	var plot: Dictionary = s.buildings[1]
	if Rules.windmill_plots(s, mill).size() != 4 or Rules.windmill_active(s, mill) or not Rules.assign(s, mill):
		return "diagonal plot counted or unstaffed Windmill running"
	var east: Dictionary = s.buildings[2]
	var north: Dictionary = s.buildings[3]
	var south: Dictionary = s.buildings[4]
	if Rules.assign(s, plot) or Rules.windmill_active(s, mill) or Rules._growth_rate(s, plot) != 1.0:
		return "a lone farm powered the Windmill"
	if Rules.assign(s, north) or Rules.windmill_active(s, mill):
		return "two farms around a corner formed a pair"
	if Rules.assign(s, east) or not Rules.windmill_active(s, mill):
		return "opposite farmers did not start the Windmill"
	if Rules._growth_rate(s, north) != 1.0 or Rules._growth_rate(s, east) != 1.2:
		return "only the opposite pair should benefit with three farmers"
	var farmer: Dictionary = Rules.worker(s, plot)
	farmer.x = plot.x + 12
	farmer.y = plot.y + 10
	var food: float = s.stock.food
	Rules.feed_and_work(s, farmer, 24.9)
	if s.stock.food != food:
		return "early wheat harvest"
	Rules.feed_and_work(s, farmer, 0.11)
	var production := Rules.MEAL * Rules.harvest(s) / Rules.HARVEST_TIME
	if s.stock.food != food + Rules.harvest(s) or not is_equal_approx(Rules.food_balance(s) + s.people.size(), production * 3.4):
		return "wheat harvest and forecast disagree"
	var second := {"x": plot.x, "y": plot.y - 48}
	if Rules.windmill_plots(s, second) or Fixtures.build(s, "windmill", second) or Rules.windmill_active(s, s.buildings.back()):
		return "second Windmill promised an extra bonus"
	if Rules.assign(s, south) or not is_equal_approx(Rules.food_balance(s) + s.people.size(), production * 5.2):
		return "four farmers did not receive 30% each"
	for field in [plot, east, north, south]:
		if not is_equal_approx(Rules._growth_rate(s, field), 1.3):
			return "four-sided Windmill missed a field"
	var southern: Dictionary = Rules.worker(s, south)
	southern.x = south.x + 12
	southern.y = south.y + 10
	food = s.stock.food
	Rules.feed_and_work(s, southern, 23.07)
	if s.stock.food != food:
		return "early four-sided harvest"
	Rules.feed_and_work(s, southern, 0.01)
	if s.stock.food != food + Rules.harvest(s):
		return "late four-sided harvest"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not is_equal_approx(Rules.food_balance(saved), Rules.food_balance(s)):
		return "Windmill lost on reload"
	Rules.select_crop(s, east, "rye")
	if Rules._growth_rate(s, plot) != 1.0 or Rules._growth_rate(s, south) != 1.2:
		return "breaking one pair did not leave the other running"
	Rules.select_crop(s, east, "wheat")
	Rules.release(s, southern)
	s.tech.append_array([Tech.SOWING, Tech.IRRIGATION])
	s.weather = "rain"
	plot.boost = 60.0
	var rate := 1.2 * Rules.RAIN_GROWTH * 2.0
	if not is_equal_approx(Rules._growth_rate(s, plot), rate * 1.2):
		return "mill stacked twice or displaced Irrigation, rain or chorus"
	for crop in ["rye", "cabbage"]:
		Rules.select_crop(s, plot, crop)
		if Rules.windmill_active(s, mill) or not is_equal_approx(Rules._growth_rate(s, plot), rate):
			return "mill boosted " + crop
		if not is_equal_approx(Rules._growth_rate(s, east), rate / 2):
			return "opposite plot kept the bonus after switching crops"
	return ""


static func _mill_site() -> String:
	var s := _camp()
	s.tech = [Tech.TOOLCRAFT, Tech.MILLING]
	s.map.nodes.clear()
	var bay := {"x": s.hearth.x + 3 * Rules.TILE, "y": s.hearth.y}
	var wheel := {"x": bay.x + Rules.TILE, "y": bay.y}
	var cell := floori(wheel.y / Rules.TILE) * int(s.map.cols) + floori(wheel.x / Rules.TILE)
	for offset in [-1, 0, 1, -s.map.cols, s.map.cols]:
		s.map.tiles[cell + offset] = "grass"
	var stock: Dictionary = s.stock.duplicate()
	var edge := {"x": s.hearth.x + 9 * Rules.TILE, "y": s.hearth.y}
	if Rules.build(s, "mill", edge) != "Outside build area":
		return "wheel outside the settlement"
	s.map.tiles[cell] = "water"
	if Rules.build(s, "mill", bay) != "Find dry land":
		return "wheel in water"
	s.map.tiles[cell] = "mountain"
	if Rules.build(s, "mill", bay) != "Find level ground":
		return "wheel inside a mountain"
	s.map.tiles[cell] = "grass"
	s.map.nodes.append({"id": "tree", "kind": "wood", "amount": 1, "x": wheel.x, "y": wheel.y})
	Rules.index_resources(s.map)
	if Rules.build(s, "mill", bay) != "Clear resources first" or s.stock != stock:
		return "built through a tree or charged for a blocked site"
	s.map.nodes.clear()
	Rules.index_resources(s.map)
	if Rules.build(s, "mill", bay):
		return "two clear tiles should fit a mill"
	if Rules.site_error(s, bay, "tower") != "Site occupied" or Rules.site_error(s, wheel, "tower") != "Site occupied":
		return "unreserved mill tile"
	if Rules.site_error(s, {"x": bay.x - Rules.TILE, "y": bay.y}, "mill") != "Site occupied":
		return "second wheel overlapped the first loading bay"
	for offset in [1, -s.map.cols, s.map.cols]:
		if Rules.site_error(s, Rules.cell_center(s.map, cell + offset), "tower"):
			return "mill reserved extra ground"
	return ""


static func _mill() -> String:
	var s := _camp()
	s.tech = [Tech.TOOLCRAFT, Tech.MILLING]
	var tree: Dictionary = Rules.find_work(s, "wood")
	var p: Dictionary = s.people[0]
	if Fixtures.build(s, "mill", Rules.suggested_site(s, "mill")):
		return "mill beside timber"
	var mill: Dictionary = s.buildings.back()
	if Rules.distance(tree, mill) != Rules.TILE or Rules.assign(s, tree, p.id):
		return "tree assignment or mill suggestion"
	if not Rules.assign(s, mill) or not Rules.locked(s, "quarry"):
		return "staffed a mill or unlocked quarry"
	if Rules.delivery_destination(s, s.hearth, "wood") != s.hearth:
		return "bypassed closer hearth"
	var before: int = s.stock.wood
	for tick in 600:
		Rules.step(s)
		if p.carrying:
			break
	if not p.has("dropoff") or p.load != 2 or s.stock.wood != before or not Rules.release(s, p):
		return "woodcutter pickup, early credit or recall"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.people[0].get("dropoff") != p.dropoff:
		return "lost mill in transit"
	p.mill = p.dropoff
	p.erase("dropoff")
	if not Saves.decode_run(Saves.encode_run(s)):
		return "could not resume an older mill delivery"
	p.mill = 0
	if Saves.decode_run(Saves.encode_run(s)):
		return "hearth counted as a mill"
	p = saved.people[0]
	for tick in 120:
		Rules.step(saved)
		if not p.carrying:
			break
	if not p.job or p.has("dropoff") or saved.stock.wood != before + 2 or Rules.distance(p, mill) > 19:
		return "timber yield or delivery point"
	s = Saves.decode_run(Saves.encode_run(saved))
	if not s or s.buildings.back().get("offcuts") != 40 or not s.people[0].job:
		return "partial mill bonus or repeated trip lost on reload"
	for tick in 3000:
		Rules.step(s)
		if not s.people[0].job:
			break
	if s.people[0].job or s.stock.wood != before + 12 or s.buildings.back().offcuts:
		return "small loads did not earn the full mill bonus"
	return ""


static func _routes() -> String:
	var tiles := []
	tiles.resize(35)
	tiles.fill("grass")
	var map := {"cols": 7, "rows": 5, "tiles": tiles}
	var start := Rules.cell_center(map, 16)
	var fire := Rules.cell_center(map, 0)
	fire.kind = "fire"
	var mill := Rules.cell_center(map, 18)
	mill.kind = "mill"
	var s := {"map": map, "hearth": fire, "buildings": [fire, mill]}
	# The closer mill lies across a lake.
	for cell in [10, 17, 24]:
		tiles[cell] = "water"
	if Rules.delivery_destination(s, start, "wood") != fire:
		return "chose a detour across water"
	mill.kind = "campfire"
	if Rules.delivery_destination(s, start, "relic") != fire:
		return "chose a distant campfire across water"
	var camp := Rules.cell_center(map, 14)
	camp.kind = "campfire"
	s.buildings.append(camp)
	if Rules.delivery_destination(s, start, "wood") != camp:
		return "missed a shorter timber trip to camp"
	var nearby := Rules.cell_center(map, 15)
	nearby.kind = "mill"
	s.buildings.append(nearby)
	if Rules.delivery_destination(s, start, "wood") != nearby:
		return "did not use the closest mill"
	if Rules.delivery_destination(s, start, "relic") != camp:
		return "courier ignored camp or delivered to a mill"
	return ""


static func _quarry() -> String:
	var s := _camp()
	s.tech = [Tech.TOOLCRAFT, Tech.QUARRYING]
	var site := Rules.suggested_site(s, "quarry")
	var face := Rules.quarry_face(s.map, site)
	var stock: Dictionary = s.stock.duplicate()
	if face < 0 or not Rules.build(s, "quarry", Rules.cell_center(s.map, face)):
		return "missing face or built on impassable rock"
	var inland := Rules.suggested_site(s, "tower")
	if Rules.build(s, "quarry", inland) != "Build beside a mountain" or s.stock != stock:
		return "inland quarry or charge"
	if Fixtures.build(s, "quarry", site) or not Rules.locked(s, "mill"):
		return "could not build independently"
	var quarry: Dictionary = s.buildings.back()
	var miner: Dictionary = s.people[2]
	if quarry.amount != 32 or Rules.assign(s, quarry, miner.id) or not Rules.assign(s, quarry):
		return "reserve or duplicate job"
	for tick in 11000:
		Rules.step(s)
		if not quarry.amount:
			break
	if quarry.amount or miner.carrying != "stone" or miner.load != 2 or s.stock.stone != stock.stone + 30:
		return "final stone load credited early or wrong trade"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not is_same(Rules.employed_at(saved, saved.people[2]), saved.buildings.back()):
		return "lost the final load on reload"
	miner.hp = 0
	Rules.step(s)
	if quarry.amount != 2 or Rules.worker(s, quarry):
		return "lost undelivered stone with the miner"
	quarry.amount = 33
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted an oversized reserve"
	for tick in 120:
		Rules.step(saved)
	quarry = saved.buildings.back()
	if saved.people[2].job or saved.stock.stone != stock.stone + 32 or Rules.find_work(saved, "quarry"):
		return "final delivery or auto-release"
	if not Rules.assign(saved, quarry) or not Rules.build(saved, "quarry", site):
		return "reopened an exhausted quarry"
	var empty := Saves.decode_run(Saves.encode_run(saved))
	if not empty or empty.buildings.back().amount:
		return "exhaustion lost on reload"
	return ""


static func _remote() -> String:
	var s := _camp(235)
	s.tech = [Tech.TOOLCRAFT, Tech.QUARRYING]
	var site := Rules.suggested_site(s, "quarry")
	if Rules.distance(site, s.hearth) <= Rules.BUILD_RADIUS or not Rules.site_error(s, site, "tower"):
		return "quarry exception leaked to other buildings"
	if Fixtures.build(s, "quarry", site) or Rules.assign(s, s.buildings.back()):
		return "remote placement"
	var before: int = s.stock.stone
	for tick in 1500:
		Rules.step(s)
		if s.stock.stone != before:
			break
	if s.stock.stone != before + 1:
		return "remote worker did not deliver a regular load"
	return ""
