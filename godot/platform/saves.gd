extends RefCounted

const Rules = preload("res://sim/rules.gd")
const RUN = "ash-altar.run.v1.json"
const SETTINGS = "ash-altar.settings.v1.json"
const AUTO_FPS := -1
const FRAME_RATES := [AUTO_FPS, 30, 60, 90, 120, 144, 165, 240, 0]
const ZOOM_LEVELS := [90, 100, 125, 150, 200]
const DEFAULTS = {
	"volume": 0, "hints": true, "flashes": false, "shapes": true,
	"fullscreen": true, "zoom": 100, "fps": AUTO_FPS, "showFps": false
}
const MAX_BYTES = 4 * 1024 * 1024

var directory: String
var _writer := Thread.new()
var _saved_nodes: Array = []


func _init(folder: String = "user://") -> void:
	directory = ProjectSettings.globalize_path(folder)


static func encode_run(run: Dictionary) -> String:
	return JSON.stringify(_save_data(run), "", false, true)


static func _save_data(run: Dictionary) -> Dictionary:
	var data := run.duplicate()
	data.campaign = true
	data.erase("hearth")
	data.erase("news")
	data.erase("raidPaths")
	data.map = run.map.duplicate()
	data.map.structures = run.map.structures.values()
	data.map.erase("routeMask")
	data.map.erase("nodeByCell")
	data.map.erase("renewableIndices")
	data.map.erase("schoolPools")
	data.map.erase("schoolChange")
	data.map.erase("finCells")
	data.map.erase("forks")
	data.effects = []
	data.sounds = []
	return data


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


# JSON parses every number as a float. Restore only discrete fields.
static func _fields(data: Variant, integers: Array, numbers: Array = []) -> bool:
	if not data is Dictionary:
		return false
	for key: String in integers:
		var value: Variant = data.get(key)
		if not _number(value) or value != int(value):
			return false
		data[key] = int(value)
	for key: String in numbers:
		if not _number(data.get(key)):
			return false
	return true


static func _position(item: Variant, map: Dictionary) -> bool:
	return _fields(item, [], ["x", "y"]) and item.x >= 0 and item.x < map.cols * Rules.TILE \
		and item.y >= 0 and item.y < map.rows * Rules.TILE


static func _actor(a: Variant, kinds: Array, map: Dictionary) -> bool:
	if not _position(a, map) or a.get("kind") not in kinds or not a.get("moving") is bool:
		return false
	if not _fields(a, ["variant", "facing"], ["attack", "hit", "cooldown", "boost", "hp", "maxHp"]):
		return false
	if a.maxHp <= 0 or a.variant < 0 or not a.has("carrying"):
		return false
	if a.kind not in ["settler", "archer"] and a.carrying != null:
		return false
	if a.has("dest") and (not _fields(a, ["dest"]) or not a.has("path")):
		return false
	if not a.get("path", []) is Array or not a.get("stuck", false) is bool:
		return false
	for point: Variant in a.get("path", []):
		if not _position(point, map):
			return false
	return true


static func _landmark(s: Dictionary, site: Variant, jobs: Dictionary) -> bool:
	if not s.hearth or not _position(site, s.map):
		return false
	if Rules.center(site.x) != site.x or Rules.center(site.y) != site.y:
		return false
	var cell: int = floori(site.x / Rules.TILE) + s.map.cols * floori(site.y / Rules.TILE)
	return Rules.walkable(s.map.tiles[cell]) and not jobs.has("n" + str(cell))


static func _carts(s: Dictionary, jobs: Dictionary, has_perch: bool) -> bool:
	var map: Dictionary = s.map
	if not map.has("carts"):
		return not has_perch
	if not s.hearth or not map.carts is Dictionary:
		return false
	if not map.carts.has("cart") and not map.carts.has("provisions") and not map.carts.has("boar"):
		return false
	for id: String in map.carts:
		var cart: Variant = map.carts[id]
		if id not in Rules.Cart.LOADS or s.day < Rules.Cart.LOADS[id].get("day", 1):
			return false
		if not _position(cart, map) or cart.get("id") != id or cart.get("kind") != "cart":
			return false
		if not _fields(cart, ["amount"]) or cart.amount not in [0, 1]:
			return false
		if cart.has("pusher") and (not _fields(cart, ["pusher"]) or cart.pusher < 1):
			return false
		if id == "boar" and not cart.has("rolled"):
			return false
		if cart.has("rolled"):
			if not _fields(cart, [], ["rolled"]) or cart.rolled < 0 or not Rules.land(map, cart.x, cart.y, Rules.Travel.BREACH):
				return false
		else:
			if not _landmark(s, cart, jobs) or Rules.distance(s.hearth, cart) < Rules.Cart.CLEARANCE:
				return false
			if Rules.distance(s.altar, cart) < Rules.Cart.SEPARATION:
				return false
		if cart.has("trail"):
			if cart.amount or not cart.has("rolled") or not cart.trail is Array or cart.trail.size() > Rules.Cart.MAX_TRAIL:
				return false
			var last: Dictionary = cart
			for point: Variant in cart.trail:
				if not _position(point, map) or not Rules.land(map, point.x, point.y, Rules.Travel.BREACH) or Rules.distance(last, point) > 3:
					return false
				last = point
		if cart.amount or cart.has("trail"):
			jobs[id] = "cart"
	return not has_perch or Rules.cart_delivered(s)


static func _meat(s: Dictionary, kind: String, food: int) -> bool:
	# Smoke curing can finish after the first pickup.
	if kind == "crab":
		return food == Rules.Hunting.CRAB_FOOD or food == Rules.Hunting.yield_food(s, kind)
	return food == Rules.Hunting.yield_food(s) or (Rules.is_ashlands(s.map) and food == Rules.Hunting.LIZARD_FOOD)


static func _grazing_animal(s: Dictionary, animal: Dictionary, id: String) -> bool:
	if not _fields(animal, ["rng"], ["graze", "heading", "rest"]):
		return false
	if animal.variant >= Rules.HERD_SIZE + Rules.Boar.FLEEING_ANIMALS or id != animal.kind + str(animal.variant):
		return false
	if (animal.hp != 0 and animal.hp != 1) or animal.rng < 0 or animal.rng > 0xffffffff:
		return false
	if animal.graze < 0 or animal.graze > animal.rest or animal.rest > 16:
		return false
	if animal.has("goal") and (not _position(animal.goal, s.map) or not Rules.land(s.map, animal.goal.x, animal.goal.y, Rules.Travel.BREACH)):
		return false
	if animal.has("fleeing") and (not s.hearth or animal.variant < Rules.HERD_SIZE or animal.fleeing != true):
		return false
	return not animal.moving or animal.has("goal") or animal.has("fleeing")


static func _wildlife(s: Dictionary, jobs: Dictionary) -> bool:
	if s.has("deer"):
		s.wildlife = s.deer
		s.erase("deer")
	if not s.has("wildlife"):
		Rules.spawn_wildlife(s)
		return true
	if not s.wildlife is Dictionary:
		return false
	var kinds := ["lizard", "crab"] if Rules.is_ashlands(s.map) else ["deer"]
	if Rules.is_coast(s.map):
		kinds.append("seal")
	var pending := {}
	for id: String in s.wildlife:
		var animal: Variant = s.wildlife[id]
		if not _actor(animal, kinds, s.map) or animal.get("id") != id or not Rules.land(s.map, animal.x, animal.y, Rules.Travel.BREACH):
			return false
		if animal.kind == "crab":
			if animal.hp or not id.begins_with("crab") or not id.substr(4).is_valid_int():
				return false
		elif not _grazing_animal(s, animal, id):
			return false
		elif animal.kind == "seal" and animal.hp and s.map.tiles[Rules._index(s.map, animal.x, animal.y)] != "sand":
			return false
		if animal.has("food") and (not animal.has("hut") or not _fields(animal, ["food"]) or not _meat(s, animal.kind, animal.food)):
			return false
		if animal.has("hut"):
			var hut: int = s.buildings.find_custom(func(b): return b.kind == "hunting_hut" and b.id == animal.hut)
			if animal.hp or hut < 0:
				return false
			if animal.has("food"):
				if Rules.distance(animal, s.buildings[hut]) != 0:
					return false
			elif pending.has(hut):
				return false
			else:
				pending[hut] = true
		if not animal.hp:
			if not s.hearth:
				return false
			jobs[id] = animal.kind
	return true


static func _valley(s: Dictionary, jobs: Dictionary) -> bool:
	var valley: Dictionary = s.map
	valley.erase("routeMask")
	var structures: Variant = valley.get("structures", [])
	if not structures is Array:
		return false
	valley.structures = {}
	if not valley.get("tiles") is Array or valley.tiles.size() != valley.cols * valley.rows or not valley.get("nodes") is Array:
		return false
	var ashlands := Rules.is_ashlands(valley)
	var coast := Rules.is_coast(valley)
	var frostmere := Rules.is_frostmere(valley)
	var riverlands := Rules.is_riverlands(valley)
	if valley.has("biome") and not ashlands and not coast and not frostmere and not riverlands:
		return false
	var tiles := ["ash", "scoria", "magma", "mountain"] if ashlands else ["grass", "meadow", "water", "mountain"]
	if coast:
		tiles.append("sand")
	for tile: Variant in valley.tiles:
		if tile not in tiles:
			return false
	if valley.has("generator"):
		if not _fields(valley, ["generator"]) or valley.generator != Rules.VALLEY_VERSION:
			return false
		var layouts := ["Ember Rift"] if ashlands else ["Lakeside Meadow", "Two Passes"]
		if coast:
			layouts = ["Wreck Strand"]
		elif frostmere:
			layouts = ["Three Narrows"]
		elif riverlands:
			layouts = ["Three Fords"]
		if valley.get("layout") not in layouts or not valley.get("sites") is Array or valley.sites.size() != 2:
			return false
		for p: Variant in valley.sites:
			if not _position(p, valley) or Rules.center(p.x) != p.x or Rules.center(p.y) != p.y or not Rules.land(valley, p.x, p.y):
				return false
		if valley.sites[0] == valley.sites[1] or not valley.has("altar"):
			return false
	elif coast or frostmere or riverlands or valley.has("sites") or valley.has("layout"):
		return false
	if valley.has("altar") and (not _position(valley.altar, valley) or Rules.distance(valley.altar, s.altar) != 0):
		return false
	if Rules.center(s.altar.x) != s.altar.x or Rules.center(s.altar.y) != s.altar.y or not Rules.land(valley, s.altar.x, s.altar.y):
		return false
	for wave: Dictionary in s.waves:
		if not wave.has("positions"):
			continue
		if not valley.has("generator") or not wave.positions is Array or wave.positions.size() != wave.count:
			return false
		for p: Variant in wave.positions:
			if not _position(p, valley) or not Rules.land(valley, p.x, p.y):
				return false
	for node: Variant in valley.nodes:
		if not _position(node, valley) or not _fields(node, ["amount"]) or node.amount < 0:
			return false
		if node.get("kind") in Rules.SALVAGE:
			if not coast or node.amount > Rules.SALVAGE[node.kind]:
				return false
		elif node.get("kind") not in Rules.PLANTS and node.get("kind") not in ["wood", "stone", "relic"]:
			return false
		if node.has("felledAt"):
			if node.kind != "wood" or not _number(node.felledAt) or node.felledAt < 0 or node.felledAt > s.elapsed:
				return false
		if node.kind in Rules.PLANTS and node.amount > Rules.PLANTS[node.kind].food:
			return false
		if node.kind in ["ashroot", "bloom"] and not ashlands:
			return false
		if node.kind == "bloom" and (node.has("ripeAt") or (node.amount and not Rules.bloom_time(s))):
			return false
		if node.has("ripeAt"):
			if node.kind not in Rules.PLANTS or node.amount or not _fields(node, ["ripeAt"]):
				return false
			if node.ripeAt < 0 or node.ripeAt > ceili(s.elapsed) + Rules.PLANTS[node.kind].seconds:
				return false
		var cell: int = floori(node.x / Rules.TILE) + valley.cols * floori(node.y / Rules.TILE)
		if node.kind in Rules.SALVAGE and valley.tiles[cell] != "sand":
			return false
		if node.get("id") != "n" + str(cell) or jobs.has(node.id) or not Rules.walkable(valley.tiles[cell]):
			return false
		jobs[node.id] = node.kind

	s.hearth = null
	var altars := []
	var quarry_faces := {}
	var has_perch := false
	var has_tavern := false
	for i in s.buildings.size():
		var b: Variant = s.buildings[i]
		if not _position(b, valley) or b.get("id") != "b" + str(i) or b.get("kind") not in Rules.BUILDINGS or b.kind == "altar":
			return false
		if b.kind in Rules.FORTIFICATIONS:
			return false
		if not _fields(b, ["level"], ["boost", "cooldown"]) or b.level < 1 or b.level > 3:
			return false
		if b.has("fish") and b.kind != "fishery":
			return false
		for field in ["hit", "attack", "facing"]:
			if b.has(field) and not _number(b[field]):
				return false
		if b.kind == "fire":
			if i != 0 or not _fields(b, [], ["hp", "maxHp"]) or b.maxHp <= 0:
				return false
			if b.has("saplings"):
				if not b.saplings is Dictionary or Rules.Tech.FARMING not in s.tech:
					return false
				for kind: String in b.saplings:
					if kind in ["ashroot", "bloom"] and not ashlands:
						return false
					if kind not in Rules.PLANTS or not _fields(b.saplings, [kind]) or b.saplings[kind] < 0:
						return false
			if b.has("research") and not _project(s, b.research):
				return false
			s.hearth = b
		elif b.kind == "tavern":
			if has_tavern or b.level != 1 or Rules.research_lock(s, b.kind):
				return false
			if b.get("brew") not in ["", "rye", "beer"] or not b.get("fare") is Array:
				return false
			for dish in b.fare:
				if dish not in Rules.Tavern.dishes(valley) or b.fare.count(dish) != 1:
					return false
			if b.has("song") and b.song not in Rules.Tavern.SONGS:
				return false
			var duration: float = Rules.Tavern.SONG_LENGTH if b.has("song") else Rules.Tavern.BENCH_REPAIR
			if b.cooldown < 0 or b.cooldown > duration:
				return false
			has_tavern = true
		elif b.kind in ["farm", "fishery"]:
			if Rules.research_lock(s, b.kind) or (b.kind == "fishery" and not _hut(s, b, jobs)):
				return false
			if b.kind == "farm":
				b.crop = b.get("crop", "wheat")
				if b.crop not in Rules.CROPS:
					return false
			jobs[b.id] = b.kind
		elif b.kind in ["mill", "woodcutter_hut", "windmill", "quarry", "campfire"]:
			if b.has("offcuts") and (b.kind != "mill" or not _fields(b, ["offcuts"]) or b.offcuts < 0 or b.offcuts >= 100):
				return false
			if b.level != 1 or Rules.research_lock(s, b.kind) or not Rules.land(valley, b.x, b.y):
				return false
			if Rules.center(b.x) != b.x or Rules.center(b.y) != b.y:
				return false
			if b.kind == "campfire" and not Rules.in_build_range(s.buildings.slice(0, i), b, b.kind):
				return false
			if b.kind == "woodcutter_hut":
				b.amount = b.get("amount", 0)
				if not _fields(b, ["amount"]) or b.amount < 0:
					return false
				jobs[b.id] = b.kind
			if b.kind == "quarry":
				var face := Rules.quarry_face(valley, b)
				if face < 0 or quarry_faces.has(face):
					return false
				if not _fields(b, ["amount"]) or b.amount < 0 or b.amount > Rules.bonus(s, Rules.Tech.QUARRYING):
					return false
				quarry_faces[face] = true
				jobs[b.id] = b.kind
		elif b.kind == "hunting_hut":
			if b.level != 1 or Rules.research_lock(s, b.kind) or not Rules.land(valley, b.x, b.y):
				return false
			if b.has("search"):
				if not _position(b.search, valley) or not Rules.land(valley, b.search.x, b.search.y):
					return false
				if Rules.distance(b, b.search) > Rules.Hunting.DAY_RADIUS:
					return false
		elif b.kind in Rules.TOWERS and b.level > 1:
			if b.kind not in Rules.ARCHER_TOWERS or has_perch or b.level != 2:
				return false
			has_perch = true
		elif b.kind in Rules.ALTARS:
			if b.kind in altars or b.level != 1 or Rules.research_lock(s, b.kind):
				return false
			altars.append(b.kind)
	if not _structures(s, structures) or not _carts(s, jobs, has_perch):
		return false
	if not valley.get("schools") is Array or not _water_cells(valley, valley.schools):
		return false
	# Population validation resolves jobs against the validated resources.
	Rules.index_resources(valley)
	return s.hearth != null or (not s.buildings and not s.enemies and not s.visitors and not s.elapsed)


static func _structures(s: Dictionary, pieces: Array) -> bool:
	if not pieces:
		return true
	if not s.hearth:
		return false
	# Rebuild the tile index before checking carts, wildlife and unfinished sites.
	var settlement := s.duplicate()
	settlement.sites = {}
	for piece: Variant in pieces:
		if not _position(piece, s.map) or piece.get("kind") not in Rules.FORTIFICATIONS:
			return false
		if Rules.ground_error(settlement, piece, piece.kind):
			return false
		if piece.kind in Rules.BRIDGES:
			if piece.has("hp") or piece.has("hit"):
				return false
		else:
			if not _fields(piece, [], ["hp"]) or piece.hp <= 0 or piece.hp > Rules.BUILDINGS[piece.kind].health:
				return false
			if piece.has("hit") and not _number(piece.hit):
				return false
		var cell := Rules._index(s.map, piece.x, piece.y)
		s.map.structures[cell] = piece
	return true


static func _construction(s: Dictionary, jobs: Dictionary) -> bool:
	var sites: Variant = s.get("sites", {})
	if not sites is Dictionary or (sites and not s.hearth):
		return false
	s.sites = {}
	for id: String in sites:
		var site: Variant = sites[id]
		if not _position(site, s.map) or not _fields(site, [], ["remaining"]):
			return false
		if site.get("id") != id or id != "site" + str(Rules._index(s.map, site.x, site.y)):
			return false
		if site.get("kind") not in Rules.BUILDINGS or site.kind in ["fire", "altar"]:
			return false
		if site.remaining <= 0 or site.remaining > Rules.build_seconds(site.kind):
			return false
		if Rules.locked(s, site.kind) or Rules.ground_error(s, site, site.kind):
			return false
		if site.has("paused"):
			if site.paused != true:
				return false
		else:
			jobs[id] = "construction"
		s.sites[id] = site
	return true


static func _water_cells(map: Dictionary, cells: Array) -> bool:
	var seen := {}
	for i in cells.size():
		var cell: Variant = cells[i]
		if not _number(cell) or cell != int(cell) or cell < 0 or cell >= map.tiles.size():
			return false
		cells[i] = int(cell)
		if map.tiles[cells[i]] != "water" or seen.has(cells[i]):
			return false
		seen[cells[i]] = true
	return true


static func _catch_size(map: Dictionary, food: int) -> bool:
	return food in [Rules.CATCH_FOOD, Rules.SCHOOL_FOOD] or (food == Rules.SALMON_FOOD and Rules.is_riverlands(map))


static func _hut(s: Dictionary, hut: Dictionary, jobs: Dictionary) -> bool:
	if not Rules.land(s.map, hut.x, hut.y) or Rules.Fishing.berth(s.map, hut) < 0:
		return false
	if hut.level > 2 or (hut.level == 2 and Rules.Tech.BOATBUILDING not in s.tech):
		return false
	if hut.has("boat") and (hut.boat != true or hut.level != 2):
		return false
	var fish: Variant = hut.get("fish", {})
	if not fish is Dictionary:
		return false
	var slots := 0
	for slot in Rules.storage_capacity(s):
		var id := Rules.Fishing.catch_id(hut, slot)
		if not fish.has(id):
			continue
		var cargo: Variant = fish[id]
		if not _fields(cargo, ["food"]) or cargo.get("id") != id or not _catch_size(s.map, cargo.food):
			return false
		if cargo.has("driftwood") and (cargo.driftwood != true or cargo.food != Rules.SCHOOL_FOOD):
			return false
		jobs[id] = "fish"
		slots += 1
	if slots != fish.size():
		return false
	if not hut.get("catches", []) is Array:
		return false
	for item: Variant in hut.get("catches", []):
		if not _fields(item, ["food"], ["time"]) or item.time < 0 or item.time > s.elapsed:
			return false
		if not _catch_size(s.map, item.food):
			return false
	return true


static func _fisherman(s: Dictionary, p: Dictionary) -> bool:
	var map: Dictionary = s.map
	var hut: Dictionary = Rules.employed_at(s, p)
	if (p.carrying or p.has("spot")) and Rules.hut_loads(s, hut).size() >= Rules.storage_capacity(s):
		return false
	if p.carrying != null and (p.carrying != "food" or not _catch_size(map, p.load)):
		return false
	if p.has("driftwood") and (p.driftwood != true or p.load != Rules.SCHOOL_FOOD):
		return false
	if p.has("brokenRod") and (p.brokenRod != true or not p.has("voyage") or p.carrying or p.work != 0):
		return false
	if p.has("spot") and (not _fields(p, ["spot"]) or not _water_cells(map, [p.spot])):
		return false
	if p.has("bank"):
		if not _fields(p, ["bank"]) or p.bank < 0 or p.bank >= map.tiles.size() or not Rules.walkable(map.tiles[p.bank]):
			return false
		if p.has("spot") and p.spot not in Rules.Fishing.neighbors(map, p.bank):
			return false
	if not p.has("voyage"):
		return not p.has("leg") and not p.has("recall") and (not p.has("spot") or p.has("bank"))
	if not hut.get("boat", false) or not p.has("spot") or p.has("bank") or not _fields(p, ["leg"]):
		return false
	if not p.voyage is Array or p.leg < 0 or p.leg >= p.voyage.size() or not _water_cells(map, p.voyage):
		return false
	if p.has("recall") and (p.recall != true or p.carrying):
		return false
	if p.voyage.back() != Rules.Fishing.berth(map, hut) or map.tiles[Rules._index(map, p.x, p.y)] != "water":
		return false
	var last: int = p.spot
	for cell: int in p.voyage:
		if cell != last and cell not in Rules.Fishing.neighbors(map, last):
			return false
		last = cell
	return true


static func _priest(p: Dictionary, chapel: Dictionary, occupied: Array[int]) -> bool:
	if not chapel:
		return false
	if not _fields(p, [], ["mana"]) or p.mana < 0 or p.mana > Rules.UNITS.priest.mana:
		return false
	if not p.get("autocast") is Dictionary or p.autocast.size() != chapel.level:
		return false
	for i in chapel.level:
		if not p.autocast.get(Rules.CHAPEL_LEVELS[i].spell.id) is bool:
			return false
	if p.has("prayerSlot"):
		if not _fields(p, ["prayerSlot"]) or p.prayerSlot < 0 or p.prayerSlot >= chapel.level:
			return false
		if p.prayerSlot in occupied or Rules.distance(p, Rules.prayer_spot(chapel, p.prayerSlot)) > 0:
			return false
		occupied.append(p.prayerSlot)
	elif p.mana != int(p.mana):
		return false
	return true


static func _boar(e: Dictionary) -> bool:
	if not _fields(e, [], ["stun"]) or e.stun < 0 or e.stun > Rules.Boar.STUN:
		return false
	if not e.has("charge"):
		return e.attack == 0
	var charge: Variant = e.charge
	if not _fields(charge, [], ["dx", "dy", "left"]) or not charge.get("smashed") is bool:
		return false
	return charge.left > 0 and charge.left <= Rules.Boar.RUN and Vector2(charge.dx, charge.dy).is_normalized()


static func _population(s: Dictionary, jobs: Dictionary) -> bool:
	var ids := {}
	var pushers := {}
	var carts: Dictionary = s.map.get("carts", {})
	var posts := {}
	var chapel := {}
	var occupied: Array[int] = []
	for b in s.buildings:
		if b.kind in Rules.POST_SLOTS:
			posts[b.id] = {"slots": Rules.POST_SLOTS[b.kind], "filled": []}
		elif b.kind == "chapel":
			if chapel or b.level > Rules.CHAPEL_LEVELS.size():
				return false
			chapel = b
	for p: Variant in s.people:
		if not _actor(p, Rules.PEOPLE, s.map) or not _fields(p, ["id", "load"], ["work", "hunger"]):
			return false
		if p.has("veteran") and (p.veteran != true or p.kind not in ["guard", "archer"]):
			return false
		if p.kind == "priest":
			if not _priest(p, chapel, occupied):
				return false
		elif p.has("mana") or p.has("autocast") or p.has("prayerSlot"):
			return false
		if not p.get("name") is String or not p.has("job") or ids.has(p.id) or p.id < 1 or p.id >= s.nextId:
			return false
		ids[p.id] = true
		if p.has("post"):
			if not posts.has(p.post):
				return false
			var post: Dictionary = posts[p.post]
			var slot: String = post.slots.get(p.kind, "")
			if not slot or slot in post.filled:
				return false
			post.filled.append(slot)
		if p.carrying == null and p.load != 0:
			return false
		if p.has("dig") and (p.dig != true or jobs.get(p.job) != "ashroot"):
			return false
		if p.has("mill"):
			# Earlier journeys only recorded timber trips to a mill.
			p.dropoff = p.mill
			p.erase("mill")
		if p.has("dropoff"):
			if not _fields(p, ["dropoff"]) or p.dropoff < 0 or p.dropoff >= s.buildings.size():
				return false
			if p.kind != "settler" or p.carrying not in ["wood", "stone", "food", "relic"] or jobs.get(p.job) in ["fishery", "woodcutter_hut"]:
				return false
			if not Rules.accepts_delivery(s.buildings[p.dropoff].kind, p.carrying):
				return false
		if jobs.get(p.job) != "fishery":
			for field in ["spot", "bank", "voyage", "leg", "recall", "brokenRod", "driftwood"]:
				if p.has(field):
					return false
		if p.job != null:
			if carts.has(p.job) and p.id == carts[p.job].get("pusher"):
				if p.kind != "settler" or p.carrying != null:
					return false
				if not Rules.land(s.map, p.x, p.y, Rules.Travel.BREACH):
					return false
				pushers[p.job] = true
				continue
			if not jobs.has(p.job) or (p.kind != "settler" and not s.wildlife.has(p.job)):
				return false
			var kind: String = jobs[p.job]
			if kind == "cart":
				var cart: Dictionary = s.map.carts[p.job]
				if (cart.amount == 0) != (p.carrying == "cart"):
					return false
				if p.carrying:
					if not cart.has("trail"):
						return false
					var end: Dictionary = cart.trail.back() if cart.trail else cart
					if Rules.distance(end, p) > 1:
						return false
			if kind == "quarry":
				var quarry: Dictionary = Rules.employed_at(s, p)
				if (not quarry.amount and not p.carrying) or quarry.amount + p.load > Rules.bonus(s, Rules.Tech.QUARRYING):
					return false
				kind = "stone"
			if kind in Rules.WILDLIFE:
				var animal: Dictionary = s.wildlife[p.job]
				if p.carrying != "food" or not _meat(s, kind, p.load) or p.load != animal.get("food", p.load):
					return false
				if Rules.Hunting.needs_hunter(animal):
					if p.kind != "archer" or not animal.has("hut") or p.get("post") != animal.hut:
						return false
				elif p.kind != "settler":
					return false
			elif kind == "fish":
				var hut: Dictionary = Rules.employed_at(s, p)
				if p.carrying != "food" or p.load != hut.fish[p.job].food:
					return false
			elif kind == "fishery":
				if not _fisherman(s, p):
					return false
			elif kind == "woodcutter_hut":
				if p.carrying != "wood" or p.load < 1 or p.load > Rules.TIMBER_BUNDLE:
					return false
			elif p.carrying != null:
				if kind in ["farm", "construction"] or p.carrying != Rules.cargo_kind(kind):
					return false
				if p.has("dig"):
					if p.load != Rules.ROOT_FOOD:
						return false
				elif p.load < 1 or p.load > Rules.load_limit(p, kind):
					return false
			if kind in Rules.SALVAGE:
				var salvage: Dictionary = Rules.employed_at(s, p)
				if (not salvage.amount and not p.carrying) or salvage.amount + p.load > Rules.SALVAGE[kind]:
					return false
			if kind in Rules.PLANTS:
				var plant: Dictionary = Rules.employed_at(s, p)
				var yield_limit: int = Rules.ROOT_FOOD if p.has("dig") else Rules.PLANTS[kind].food
				if (not plant.amount and not p.carrying) or plant.amount + p.load > yield_limit:
					return false
				if not plant.amount and plant.has("ripeAt") != (kind != "bloom" and not p.has("dig")):
					return false
			jobs.erase(p.job)
		elif p.carrying != null:
			return false
	for cart in carts.values():
		var puller: Variant = Rules.worker(s, cart)
		if cart.has("pusher"):
			if not puller or not pushers.has(cart.id):
				return false
		elif puller or cart.has("trail"):
			return false
	var chase := false
	var crab := false
	for e: Variant in s.enemies:
		if not _actor(e, ["wolf", "husk", "wraith", "herald", "brute", "boar", "crab"], s.map):
			return false
		if not e.get("slam", false) is bool:
			return false
		for timer in ["stun", "snare"]:
			if e.has(timer) and (not _number(e[timer]) or e[timer] < 0 or e[timer] > 3):
				return false
		if e.has("knockback"):
			var push: Variant = e.knockback
			if e.kind in Rules.HEAVY_ENEMIES or not _fields(push, [], ["x", "y"]) \
					or Vector2(push.x, push.y).length() > Rules.CHARGED_KNOCKBACK_SPEED + 0.001:
				return false
		if e.has("windup"):
			var area: Variant = e.windup
			if e.kind not in ["husk", "wraith", "brute"] or not _position(area, s.map) \
					or not _fields(area, ["radius"], ["duration", "left"]):
				return false
			if area.radius <= 0 or area.radius > 68 or area.left <= 0 or area.left > area.duration or area.duration > 1.3:
				return false
		if e.kind == "crab":
			if crab or not Rules.is_ashlands(s.map) or not _fields(e, ["root"], ["life", "feeding"]):
				return false
			if e.life > Rules.Crab.VISIT_TIME or e.root < 0 or e.root >= s.map.tiles.size() or not _position(e.get("shore"), s.map):
				return false
			if not Rules.land(s.map, e.shore.x, e.shore.y, Rules.Travel.BREACH) or e.feeding < 0 or e.feeding > Rules.Crab.FEED_TIME:
				return false
			crab = true
		if e.kind == "boar":
			if chase or not is_same(e, s.enemies[0]) or carts.has("boar") or not _boar(e):
				return false
			chase = true
	var spots := {}
	var performer_or_trader := false
	var inn := Rules.Tavern.find(s)
	for v: Variant in s.visitors:
		if not _actor(v, ["visitor"], s.map) or not _fields(v, ["id"]) or not v.get("waiting") is bool:
			return false
		if ids.has(v.id) or v.id < 1 or v.id >= s.nextId or v.get("role") not in ["", "guard", "archer", "bard", "merchant"]:
			return false
		if v.has("hunter"):
			if v.hunter != true or v.role != "archer" or s.visitors.size() != 1:
				return false
			if not chase and not carts.has("boar"):
				return false
		if chase and (not v.has("hunter") or v.waiting or s.has("visitorsLeaveAt")):
			return false
		if (v.role == "bard") != (v.variant == Rules.BARD_SPOT):
			return false
		if v.role == "bard" and inn.has("song"):
			return false
		if (v.role == "merchant") != (v.variant >= Rules.FIRST_STALL):
			return false
		if v.role in ["merchant", "bard"]:
			if performer_or_trader or not inn:
				return false
			performer_or_trader = true
		if v.role == "merchant" and (not Rules.Tavern.valid_offer(v) or v.cooldown < 0 or v.cooldown > Rules.Tavern.UNFOLD):
			return false
		if v.variant >= Rules.VISITOR_SPOTS.size() or spots.has(v.variant):
			return false
		ids[v.id] = true
		spots[v.variant] = true
	if s.has("visitorsLeaveAt"):
		if not s.visitors or not _number(s.visitorsLeaveAt):
			return false
		var extra := Rules.Tavern.EXTRA_STAY if inn and not spots.has(Rules.BARD_SPOT) else 0
		if s.visitorsLeaveAt <= s.elapsed or s.visitorsLeaveAt > s.elapsed + Rules.CYCLE + extra:
			return false
	elif Rules.waiting(s):
		s.visitorsLeaveAt = s.elapsed + Rules.CYCLE
	return true


static func _research(s: Dictionary) -> bool:
	var learned := {}
	var inherited := {}
	for i in s.tech.size():
		var raw: Variant = s.tech[i]
		if not _number(raw) or raw != int(raw):
			return false
		var id := int(raw)
		if id not in Rules.Tech.NODES or learned.has(id):
			return false
		s.tech[i] = id
		learned[id] = true
		if i < s.arrival.techCount:
			inherited[id] = true
	for id: int in s.tech:
		if Rules.prerequisites(s, id):
			return false
		if id in inherited and not inherited.has_all(Rules.Tech.NODES[id].needs):
			return false
	return true


static func _project(s: Dictionary, project: Variant) -> bool:
	if not _fields(project, ["id"], ["remaining"]) or project.id not in Rules.Tech.NODES:
		return false
	# The cost was paid at the start. Only the unfinished work travels with the save.
	return project.id not in s.tech and not Rules.prerequisites(s, project.id) \
		and project.remaining > 0 and project.remaining <= Rules.Tech.NODES[project.id].seconds


static func _skills(h: Dictionary, map: Dictionary) -> bool:
	h.merge({"charge": 0, "skillOne": 0.0, "skillTwo": 0.0})
	# Held input ends on load. A shot already released must finish exactly once.
	h.erase("drawTime")
	for key: String in ["bolt", "echo"]:
		if not h.has(key):
			continue
		var shot: Variant = h[key]
		if not _position(shot, map) or not _fields(shot, [], ["dx", "dy"]) or not Vector2(shot.dx, shot.dy).is_normalized():
			return false
		if key == "bolt":
			if h.kind != "ember" or not shot.get("charged") is bool or not _number(shot.get("travel")):
				return false
			var stats: Dictionary = Rules.HEROES.ember
			if shot.travel < 0 or shot.travel >= (stats.chargedRange if shot.charged else stats.range):
				return false
		elif h.kind != "cantor" or not _number(shot.get("left")) or shot.left <= 0 or shot.left > Rules.ECHO_DELAY:
			return false
	if not _fields(h, ["charge"], ["skillOne", "skillTwo"]) or h.charge < 0 or h.charge > Rules.ULTIMATE_KILLS:
		return false
	if h.skillOne < 0 or h.skillTwo < 0:
		return false
	if h.has("field"):
		if h.kind == "warden" or not _position(h.field, map) or not _number(h.field.get("left")):
			return false
		if h.field.left <= 0 or h.field.left > (3.0 if h.kind == "ember" else 2.0):
			return false
		if h.kind == "ember" and not _number(h.field.get("tick")):
			return false
	if h.has("ultimate"):
		var stats: Dictionary = Rules.ULTIMATES[h.kind]
		if not _fields(h.ultimate, ["beats"], ["tick"]) or h.ultimate.beats <= 0 or h.ultimate.beats > stats.beats:
			return false
		if h.ultimate.tick < 0 or h.ultimate.tick > stats.interval or (h.kind == "ember" and not _position(h.ultimate, map)):
			return false
	return true


static func _restore(s: Variant) -> bool:
	# Three-night saves share the filename but lack the campaign marker.
	if not s is Dictionary or not s.get("campaign") is bool or not s.campaign:
		return false
	s.erase("campaign")
	if not _fields(s, ["seed", "rng", "day", "front", "nextId", "kills", "losses", "visitorsResolved"],
			["elapsed", "clock", "nextWeather", "weatherSince", "lightning", "nextVisitor", "messageTime"]):
		return false
	s.erase("raidPaths")
	if s.has("quietUntil") and (not _number(s.quietUntil) or s.quietUntil < 0):
		return false
	if s.day < 1 or s.rng < 0 or s.rng > 0xffffffff or s.front < 0 or s.get("status") not in ["playing", "won", "lost"]:
		return false
	if s.visitorsResolved < 0:
		return false
	if not s.get("message") is String or not _fields(s.get("stock"), ["wood", "stone", "relic"], ["food"]):
		return false
	s.rallyAll = s.get("rallyAll", false)
	for key in ["sacrificed", "rally", "rallyAll", "endless", "autoWelcome"]:
		if not s.get(key) is bool:
			return false
	for key in ["buildings", "people", "enemies", "waves", "tech", "visitors"]:
		if not s.get(key) is Array:
			return false
	if not s.has("arrival"):
		s.arrival = Rules.FIRST_ARRIVAL.duplicate()
	if not _fields(s.arrival, ["number", "techCount"]) or not s.arrival.get("spire") is bool:
		return false
	if s.arrival.number < 1 or s.arrival.techCount < 0 or s.arrival.techCount > s.tech.size():
		return false
	if s.arrival.number == 1 and s.arrival != Rules.FIRST_ARRIVAL:
		return false
	if s.arrival.spire and not s.sacrificed:
		return false
	for wave: Variant in s.waves:
		if not _fields(wave, ["count"], ["time"]) or not wave.get("boss", false) is bool or wave.count < 0:
			return false
		if wave.has("consoleSize"):
			if wave.get("boss", false) or Rules.CONSOLE_RAIDS.get(wave.consoleSize) != wave.count:
				return false
		elif wave.count > 4 + 2 * s.day:
			return false
	if not _fields(s.get("map"), ["seed", "cols", "rows"]) or s.map.seed != s.seed:
		return false
	if Vector2i(s.map.cols, s.map.rows) != Rules.VALLEY_SIZE:
		return false
	if not _actor(s.get("hero"), Rules.HEROES.keys(), s.map) or not _fields(s.hero, [], ["dash", "dodge", "power"]):
		return false
	if not _skills(s.hero, s.map):
		return false
	if s.hero.dash > 0 and not _fields(s.hero, [], ["dx", "dy"]):
		return false
	if not _position(s.get("altar"), s.map) or s.altar.get("kind") != "altar" or not _fields(s.altar, ["level"], ["boost"]):
		return false
	# Older journeys already showed the altar on the map.
	if not s.altar.has("discovered"):
		s.altar.discovered = true
	if not s.altar.discovered is bool:
		return false
	var forecasts := Rules.forecasts(s.map)
	if s.get("weather") not in forecasts or s.get("previousWeather") not in forecasts:
		return false
	if s.weatherSince < 0 or s.weatherSince > s.elapsed:
		return false
	s.effects = []
	s.sounds = []
	s.news = []
	var jobs := {}
	return _research(s) and _valley(s, jobs) and _construction(s, jobs) and _wildlife(s, jobs) and _population(s, jobs)


static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if not text.is_empty() and json.parse(text) == OK else null


static func _restore_terrain(s: Dictionary) -> void:
	var map: Dictionary = s.map
	Rules.index_terrain(map)
	# Older shores can leave schools in puddles or put two in the same pool.
	var pool_at := {}
	for i in map.schoolPools.size():
		for cell: int in map.schoolPools[i]:
			pool_at[cell] = i
	var schools := {}
	for cell: int in map.schools:
		if not pool_at.has(cell):
			continue
		var pool: int = pool_at[cell]
		if not schools.has(pool) or not Rules.Fishing.school_reserved(s, schools[pool]):
			schools[pool] = cell
	map.schools = schools.values()


static func decode_run(json: String) -> Dictionary:
	var run: Variant = _parse(json)
	if not _restore(run) or run.status == "lost" or run.people.is_empty():
		return {}
	if run.map.has("bell"):
		if run.map.bell is Dictionary and run.map.bell.get("status") == "armed":
			run.stock.relic += 1
		run.map.erase("bell")
		if "Rain Bell" in run.message:
			run.message = ""
			run.messageTime = 0.0
	_restore_terrain(run)
	if run.status == "won":
		run.status = "playing"
		run.endless = true
	if run.messageTime > 0 and run.message:
		Rules.post_news(run, run.message, "")
	return run


static func _settings(options: Variant) -> Dictionary:
	if not _fields(options, ["volume"]) or options.volume < 0 or options.volume > 10:
		return {}
	var result := DEFAULTS.duplicate()
	result.volume = options.volume
	if options.has("fps") and _fields(options, ["fps"]) and options.fps in FRAME_RATES:
		result.fps = options.fps
	if _fields(options, ["zoom"]) and options.zoom in ZOOM_LEVELS:
		result.zoom = options.zoom
	elif not options.has("zoom") and options.get("wide") == false:
		result.zoom = 200
	for key in ["hints", "flashes", "shapes", "fullscreen", "showFps"]:
		if key in ["fullscreen", "showFps"] and not options.has(key):
			continue
		if not options.get(key) is bool:
			return {}
		result[key] = options[key]
	return result


static func read_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES:
		return ""
	return file.get_as_text()


static func _run_name(slot: int) -> String:
	# Keep the original single journey in place as slot 1.
	return RUN if slot == 1 else "ash-altar.run.%d.v1.json" % slot


func _read_path(name: String) -> String:
	var path := directory.path_join(name)
	return path if FileAccess.file_exists(path) else path + ".bak"


func load_settings() -> Dictionary:
	var settings := _settings(_parse(read_file(_read_path(SETTINGS))))
	return settings if settings else DEFAULTS.duplicate()


func _slots() -> Dictionary:
	finish_autosave()
	var slots := {}
	var folder := DirAccess.open(directory)
	if not folder:
		return slots
	for file: String in folder.get_files():
		var name := file.trim_suffix(".bak")
		var slot := 1 if name == RUN else name.trim_prefix("ash-altar.run.").trim_suffix(".v1.json").to_int()
		if slot > 0 and name == _run_name(slot):
			slots[slot] = name
	return slots


func new_slot() -> int:
	var taken := _slots()
	var slot := 1
	while taken.has(slot):
		slot += 1
	return slot


static func summary(run: Dictionary, slot: int, saved_at: float) -> Dictionary:
	var local := int(saved_at) + int(Time.get_time_zone_from_system().bias) * 60
	return {
		"slot": slot, "hero": run.hero.kind, "seed": run.seed, "day": run.day,
		"region": Rules.region_name(run.map), "mapNumber": run.arrival.number,
		"endless": run.endless, "saved_at": saved_at,
		"date": Time.get_datetime_string_from_unix_time(local, true).left(16)
	}


func list_games() -> Array[Dictionary]:
	var games: Array[Dictionary] = []
	var slots := _slots()
	for slot: int in slots:
		var path := _read_path(slots[slot])
		var run := decode_run(read_file(path))
		if run:
			var stamp: Variant = run.get("savedAt")
			games.append(summary(run, slot, stamp if _number(stamp) else FileAccess.get_modified_time(path)))
	games.sort_custom(func(a, b): return a.saved_at > b.saved_at)
	return games


func load_game(slot := 1) -> Dictionary:
	finish_autosave()
	var run := decode_run(read_file(_read_path(_run_name(slot))))
	run.erase("savedAt")
	return run


func delete_game(slot: int) -> bool:
	finish_autosave()
	var path := directory.path_join(_run_name(slot))
	for suffix: String in [".tmp", ".bak", ""]:
		if FileAccess.file_exists(path + suffix) and DirAccess.remove_absolute(path + suffix) != OK:
			return false
	return true


func autosaving() -> bool:
	return _writer.is_alive()


func finish_autosave() -> bool:
	return not _writer.is_started() or _writer.wait_to_finish() == true


func _snapshot(data: Dictionary) -> Dictionary:
	var tiles: Array = data.map.tiles
	var nodes: Array = data.map.nodes
	# Keep the keys in place to preserve JSON order while copying only the smaller state.
	data.map.tiles = null
	data.map.nodes = null
	data = data.duplicate(true)
	data.map.tiles = tiles.duplicate()

	_saved_nodes.resize(nodes.size())
	for i in nodes.size():
		var node: Dictionary = nodes[i]
		if _saved_nodes[i] != node:
			_saved_nodes[i] = node.duplicate(true)
	data.map.nodes = _saved_nodes
	return data


func save_game(run: Dictionary, background := false, slot := 1) -> bool:
	if run.get("status") == "lost":
		return delete_game(slot)
	# The writer owns the resource copies and temporary file until we join it.
	finish_autosave()
	var data := _save_data(run)
	if background:
		data = _snapshot(data)
		if _writer.start(_save_run.bind(data, slot)) == OK:
			return true
	elif _saved_nodes.size() != data.map.nodes.size():
		# Prime the cache on entering a map. Correctness never depends on a cache hit.
		_saved_nodes = data.map.nodes.duplicate(true)
	return _save_run(data, slot)


func _save_run(data: Dictionary, slot: int) -> bool:
	# File timestamps have only second precision when switching journeys.
	data.savedAt = Time.get_unix_time_from_system()
	return _write(_run_name(slot), JSON.stringify(data, "", false, true))


func save_settings(settings: Dictionary) -> bool:
	return _write(SETTINGS, JSON.stringify(settings))


func _write(name: String, data: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	var path := directory.path_join(name)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file or not file.store_string(data):
		return false
	file.close()
	if read_file(path + ".tmp") != data:
		return false
	var parsed: Variant = _parse(data)
	var valid := _restore(parsed) if name != SETTINGS else not _settings(parsed).is_empty()
	if not valid:
		return false

	if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, path + ".bak") != OK:
		return false
	if DirAccess.rename_absolute(path + ".tmp", path) != OK:
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.rename_absolute(path + ".bak", path)
		return false
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")
	return true
