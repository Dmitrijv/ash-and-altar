extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed Forward Campfire checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_margin, _expansion, _deliveries, _basket, _defenders]:
		var issue: Variant = check.call()
		if issue == null or issue:
			errors.append("Campfire %s: %s" % [check.get_method(), issue])
	return errors


static func _settlement() -> Dictionary:
	var s := Rules.create_game(471064, "warden", "valley", Rules.SMALL_MAP)
	s.stock.wood = 40
	s.stock.stone = 15
	Rules.build(s, "fire", s.hero)
	return s


static func _east(s: Dictionary, tiles: int) -> Dictionary:
	return {"x": s.hearth.x + Rules.TILE * tiles, "y": s.hearth.y}


static func _margin() -> String:
	var s := _settlement()
	var edge := _east(s, 14)
	var sites := Rules.build_area(s.map, s.buildings, "campfire")
	var stock: Dictionary = s.stock.duplicate()
	if not sites.has(Vector2i(edge.x, edge.y)) or sites.has(Vector2i(edge.x + Rules.TILE, edge.y)):
		return "the campfire preview should reach five tiles past the hearth boundary"
	if Rules.build(s, "tower", edge) != "Outside build area":
		return "placed a tower in the campfire margin"
	if Rules.build(s, "campfire", _east(s, 15)) != "Outside build area" or s.stock != stock:
		return "accepted or charged for a distant campfire"
	if Rules.build(s, "campfire", edge) or not Saves.decode_run(Saves.encode_run(s)):
		return "could not place or reload a campfire site at the new limit"
	Fixtures.finish(s)
	return "lost a campfire built in the margin" if not Saves.decode_run(Saves.encode_run(s)) else ""


static func _expansion() -> String:
	var s := _settlement()
	var edge := _east(s, 8)
	var next := _east(s, 14)
	if Rules.build(s, "campfire", edge):
		return "could not start a campfire inside the settlement"
	if not Rules.build(s, "tower", next) or not Rules.build(s, "campfire", _east(s, 15)):
		return "unfinished campfire extended the settlement"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.sites:
		return "lost construction"
	for tick in 450:
		Rules.step(s)
		if not s.sites:
			break
	if s.sites or Rules.site_error(s, next, "tower") or not Rules.site_error(s, next, "mill"):
		return "wrong range at the outer tile or mill wheel"
	var area := Rules.build_area(s.map, s.buildings)
	for i in range(8, 17):
		var pos := _east(s, i)
		if area.has(Vector2i(pos.x, pos.y)) != (i <= 14) or Rules.in_build_range(s.buildings, pos) != (i <= 14):
			return "placement overlay disagrees with building range"
	if Rules.build(s, "campfire", _east(s, 20)) != "Outside build area":
		return "placed a campfire twelve tiles from the previous one"
	if Fixtures.build(s, "campfire", _east(s, 19)) or Rules.build(s, "tower", _east(s, 17)):
		return "could not chain a campfire or build beyond the first one"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not is_same(saved.hearth, saved.buildings[0]) or not saved.sites:
		return "lost hearth or forward construction"
	s.buildings[1].x = s.hearth.x + 15 * Rules.TILE
	return "two isolated fires legitimized each other" if Saves.decode_run(Saves.encode_run(s)) else ""


static func _deliveries() -> String:
	var s := _settlement()
	Fixtures.build(s, "campfire", _east(s, 8))
	if Rules.delivery_destination(s, _east(s, 4), "stone") != s.hearth:
		return "campfire should only win shorter trips"
	var node := _east(s, 12)
	node.kind = "stone"
	node.id = "n" + str(Rules._index(s.map, node.x, node.y))
	node.amount = 2
	s.map.nodes.append(node)
	Rules.index_resources(s.map)
	var miner: Dictionary = s.people[2]
	var before: int = s.stock.stone
	if Rules.assign(s, node, miner.id):
		return "miner unavailable"
	for tick in 1000:
		Rules.step(s)
		if miner.carrying:
			break
	if miner.get("dropoff") != 1 or node.amount or s.stock.stone != before or not Rules.release(s, miner):
		return "pickup, early credit or recall"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.people[2].get("dropoff") != 1:
		return "lost the delivery in transit"
	miner.dropoff = 0
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted an invalid destination"
	miner = saved.people[2]
	for tick in 180:
		Rules.step(saved)
		if not miner.carrying:
			break
	if miner.job or miner.has("dropoff") or Rules.distance(miner, saved.buildings[1]) > 19 or saved.stock.stone != before + 2:
		return "wrong destination, release or amount"
	return ""


static func _basket() -> String:
	var s := _settlement()
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FISHING]
	Fixtures.build(s, "campfire", _east(s, 8))
	var bank := _east(s, 12)
	s.map.tiles[Rules._index(s.map, bank.x, bank.y) + 1] = "water"
	if Fixtures.build(s, "fishery", bank):
		return "no forward fishing site"
	var hut: Dictionary = s.buildings.back()
	var id := Rules.Fishing.catch_id(hut, 0)
	hut.fish = {id: {"id": id, "food": Rules.SCHOOL_FOOD, "driftwood": true}}
	var p: Dictionary = s.people[0]
	p.x = hut.x
	p.y = hut.y
	var stock: Dictionary = s.stock.duplicate()
	Rules.step(s)
	if p.get("dropoff") != 1 or s.stock != stock or not Saves.decode_run(Saves.encode_run(s)):
		return "basket pickup or save"
	for tick in 150:
		Rules.step(s)
		if not p.carrying:
			break
	if hut.fish or s.stock.food != stock.food + Rules.SCHOOL_FOOD or s.stock.wood != stock.wood + 2:
		return "fish and driftwood did not arrive together"
	return ""


static func _defenders() -> String:
	var s := _settlement()
	Fixtures.build(s, "campfire", _east(s, 8))
	var camp: Dictionary = s.buildings.back()
	for kind: String in ["barracks", "archery"]:
		Fixtures.build(s, kind, Rules.suggested_site(s, kind))
	s.hero.x = camp.x
	for kind: String in ["guard", "archer"]:
		if Rules.train(s, kind) or Rules.post_troop(s, camp, Rules.free_troops(s, kind)[0]):
			return "could not post a " + kind
	s.hero.x = s.hearth.x
	for tick in 210:
		Rules.step(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "lost defenders on reload"
	camp = s.buildings[1]
	var guard := Rules.posted_troop(s, camp, "guard")
	var archer := Rules.posted_troop(s, camp, "archer")
	if not guard or not archer or Rules.distance(guard, camp) > Rules.POST_RADIUS or Rules.distance(archer, camp) > Rules.POST_RADIUS:
		return "defenders left camp"
	if Rules.troop_counts(s).free or Rules.boosted_confidence(s, guard) or Rules.deck_height(s, archer) or Rules._on_watch(s, guard):
		return "posted troops joined a rally or gained tower benefits"
	s.rallyAll = true
	for tick in 150:
		Rules.step(s)
	if Rules.distance(guard, s.hero) > 38 or Rules.distance(archer, s.hero) > 38:
		return "the campfire crew did not answer the rally"
	s.rallyAll = false
	for tick in 150:
		Rules.step(s)
	if Rules.distance(guard, camp) > Rules.POST_RADIUS or Rules.distance(archer, camp) > Rules.POST_RADIUS:
		return "the campfire crew did not return"
	var wolf := Rules.actor("wolf", guard, 50)
	s.enemies = [wolf]
	Rules.fight(s, Rules.STEP)
	if wolf.hp != 50 - Rules.UNITS.guard.damage - Rules.UNITS.archer.damage:
		return "both defenders should attack"
	s.hero.x = camp.x
	if Rules.recall_troop(s, camp, "archer") or Rules.troop_counts(s).free != 1 or not guard.has("post"):
		return "recall should free just the archer"
	return ""
