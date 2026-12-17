extends SceneTree

const Rules = preload("res://sim/rules.gd")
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
	for check in [_campaign_mill, _toolcraft, _mill_site, _mill, _routes, _quarry, _remote]:
		var error: String = check.call()
		if error:
			errors.append("Industry %s: %s" % [check.get_method(), error])
	return errors


static func _camp(seed: int = 471064) -> Dictionary:
	var s := Rules.create_game(seed, "warden", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false)
	Rules.build(s, "fire", s.hero)
	return s


static func _campaign_mill() -> String:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	s.tech = [Tech.TOOLCRAFT, Tech.MILLING]
	var tree: Dictionary = Rules.find_work(s, "wood")
	if Rules.build(s, "mill", Rules.suggested_site(s, "mill")) or Rules.assign(s, tree):
		return "mill or assignment"
	var before: int = s.stock.wood
	for tick in 900:
		Rules.step(s)
		if s.stock.wood != before:
			break
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.stock.wood != before + 2 or s.buildings.back().get("offcuts") != 40 or not s.people[0].job:
		return "partial mill bonus or repeated trip lost on reload"
	for tick in 3000:
		Rules.step(s)
		if not s.people[0].job:
			break
	if s.people[0].job or s.stock.wood != before + 12 or s.buildings.back().offcuts:
		return "small loads did not earn the full mill bonus"
	return ""


static func _toolcraft() -> String:
	var s := _camp()
	var stock: Dictionary = s.stock.duplicate()
	if not Rules.research(s, Tech.MILLING) or not Rules.research(s, Tech.QUARRYING) or s.stock != stock:
		return "skipped Toolcraft or charged too early"
	if Rules.research(s, Tech.TOOLCRAFT):
		return "shared root requires another branch"
	for tick in 180:
		Rules.step(s)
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
	if Rules.build(s, "mill", edge) != "Too far from the hearth":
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
	if Rules.build(s, "mill", Rules.suggested_site(s, "mill")):
		return "mill beside timber"
	var mill: Dictionary = s.buildings.back()
	if Rules.distance(tree, mill) != Rules.TILE or Rules.assign(s, tree, p.id):
		return "tree assignment or mill suggestion"
	if not Rules.assign(s, mill) or not Rules.locked(s, "quarry"):
		return "staffed a mill or unlocked quarry"
	if Rules.timber_destination(s, s.hearth) != s.hearth:
		return "bypassed closer hearth"
	var before: int = s.stock.wood
	for tick in 300:
		Rules.step(s)
		if p.carrying:
			break
	if not p.has("mill") or p.load != 10 or s.stock.wood != before or not Rules.release(s, p):
		return "woodcutter pickup, early credit or recall"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.people[0].get("mill") != p.mill:
		return "lost mill in transit"
	p.mill = 0
	if Saves.decode_run(Saves.encode_run(s)):
		return "hearth counted as a mill"
	p = saved.people[0]
	for tick in 120:
		Rules.step(saved)
		if not p.job:
			break
	if p.job or p.has("mill") or saved.stock.wood != before + 12 or Rules.distance(p, mill) > 19:
		return "timber yield or delivery point"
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
	if Rules.timber_destination(s, start) != fire:
		return "chose a detour across water"
	var nearby := Rules.cell_center(map, 15)
	nearby.kind = "mill"
	s.buildings.append(nearby)
	if Rules.timber_destination(s, start) != nearby:
		return "did not use the closest mill"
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
	if Rules.build(s, "quarry", site) or not Rules.locked(s, "mill"):
		return "could not build independently"
	var quarry: Dictionary = s.buildings.back()
	var miner: Dictionary = s.people[2]
	if quarry.amount != 32 or Rules.assign(s, quarry, miner.id) or not Rules.assign(s, quarry):
		return "reserve or duplicate job"
	for tick in 1200:
		Rules.step(s)
		if not quarry.amount:
			break
	if quarry.amount or miner.carrying != "stone" or miner.load != 8 or s.stock.stone != stock.stone + 24:
		return "final stone load credited early or wrong trade"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not is_same(Rules.employed_at(saved, saved.people[2]), saved.buildings.back()):
		return "lost the final load on reload"
	miner.hp = 0
	Rules.step(s)
	if quarry.amount != 8 or Rules.worker(s, quarry):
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
	if Rules.build(s, "quarry", site) or Rules.assign(s, s.buildings.back()):
		return "remote placement"
	var before: int = s.stock.stone
	for tick in 1500:
		Rules.step(s)
		if s.stock.stone != before:
			break
	if s.stock.stone != before + 4:
		return "remote worker did not deliver a regular load"
	return ""
