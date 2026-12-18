extends RefCounted

const Rules = preload("res://sim/rules.gd")
const RUN = "ash-altar.run.v1.json"
const SETTINGS = "ash-altar.settings.v1.json"
const AUTO_FPS := -1
const FRAME_RATES := [AUTO_FPS, 30, 60, 90, 120, 144, 165, 240, 0]
const DEFAULTS = {
	"volume": 0, "hints": true, "flashes": false, "shapes": true,
	"fullscreen": true, "wide": true, "fps": AUTO_FPS, "showFps": false
}
const OLD_PLANTS = {"tomatoes": "bilberries", "peppers": "hazel"}
const MAX_BYTES = 4 * 1024 * 1024

var directory: String
var _writer := Thread.new()


func _init(folder: String = "user://") -> void:
	directory = ProjectSettings.globalize_path(folder)


static func encode_run(run: Dictionary) -> String:
	var data := run.duplicate()
	data.erase("hearth")
	data.erase("raidPaths")
	data.map = run.map.duplicate()
	data.map.erase("nodeByCell")
	data.map.erase("schoolPools")
	data.map.erase("schoolChange")
	data.map.erase("finCells")
	data.effects = []
	data.sounds = []
	return JSON.stringify(data, "", false, true)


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
	if a.kind != "settler" and a.carrying != null:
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
	if map.has("cart"):
		if map.has("carts"):
			return false
		map.carts = {"cart": map.cart}
	if not map.has("carts"):
		return not has_perch
	if not s.hearth or s.day < 2 or not map.carts is Dictionary:
		return false
	if not map.carts.has("cart") and (not s.campaign or has_perch or not map.carts.has("provisions")):
		return false
	for id: String in map.carts:
		var cart: Variant = map.carts[id]
		if s.campaign and (id not in Rules.Cart.DAYS or s.day < Rules.Cart.DAYS[id]):
			return false
		if id not in Rules.Cart.LOADS or not _position(cart, map) or cart.get("id") != id or cart.get("kind") != "cart":
			return false
		if not _fields(cart, ["amount"]) or cart.amount not in [0, 1]:
			return false
		if cart.has("pusher") and (not _fields(cart, ["pusher"]) or cart.pusher < 1):
			return false
		if cart.has("rolled"):
			if not _fields(cart, [], ["rolled"]) or cart.rolled < 0 or not Rules.land(map, cart.x, cart.y):
				return false
		else:
			if not _landmark(s, cart, jobs) or Rules.distance(s.hearth, cart) < Rules.Cart.CLEARANCE:
				return false
			if Rules.distance(s.altar, cart) < Rules.Cart.SEPARATION or (map.has("bell") and Rules.distance(map.bell, cart) < Rules.Cart.SEPARATION):
				return false
		if cart.has("trail"):
			if cart.amount or not cart.has("rolled") or not cart.trail is Array or cart.trail.size() > Rules.Cart.MAX_TRAIL:
				return false
			var last: Dictionary = cart
			for point: Variant in cart.trail:
				if not _position(point, map) or not Rules.land(map, point.x, point.y) or Rules.distance(last, point) > 3:
					return false
				last = point
		if cart.amount or cart.has("trail") or (map.has("cart") and not has_perch):
			jobs[id] = "cart"
	return not has_perch or Rules.cart_delivered(s)


static func _deer(s: Dictionary, jobs: Dictionary) -> bool:
	if not s.has("deer"):
		return true
	if not s.campaign or not s.deer is Dictionary:
		return false
	for id: String in s.deer:
		var deer: Variant = s.deer[id]
		if not _actor(deer, ["deer"], s.map) or not _fields(deer, ["rng"], ["graze"]):
			return false
		if deer.get("id") != id or deer.variant >= Rules.Hunting.HERD_SIZE or id != "deer" + str(deer.variant):
			return false
		if (deer.hp != 0 and deer.hp != 1) or not Rules.land(s.map, deer.x, deer.y):
			return false
		if not deer.has("heading"):
			deer.heading = PI if deer.facing < 0 else 0.0
			deer.rest = maxf(deer.graze, 6.0)
		if not _fields(deer, [], ["heading", "rest"]) or deer.rng < 0 or deer.rng > 0xffffffff:
			return false
		if deer.graze < 0 or deer.graze > deer.rest or deer.rest > 16:
			return false
		if deer.has("goal") and (not _position(deer.goal, s.map) or not Rules.land(s.map, deer.goal.x, deer.goal.y)):
			return false
		if deer.moving and not deer.has("goal"):
			return false
		if not deer.hp:
			if not s.hearth:
				return false
			jobs[id] = "deer"
	return true


static func _valley(s: Dictionary, jobs: Dictionary) -> bool:
	var valley: Dictionary = s.map
	if not valley.get("tiles") is Array or valley.tiles.size() != valley.cols * valley.rows or not valley.get("nodes") is Array:
		return false
	var allowed := ["grass", "water"] if valley.cols == Rules.LEGACY_SIZE.x else ["grass", "meadow", "water", "mountain"]
	for tile: Variant in valley.tiles:
		if tile not in allowed:
			return false
	if valley.has("generator"):
		if not _fields(valley, ["generator"]) or valley.generator != Rules.VALLEY_VERSION or valley.cols != Rules.VALLEY_SIZE.x:
			return false
		if valley.get("layout") not in ["Lakeside Meadow", "Two Passes"] or not valley.get("sites") is Array or valley.sites.size() != 2:
			return false
		for p: Variant in valley.sites + [valley.get("altar")]:
			if not _position(p, valley) or Rules.center(p.x) != p.x or Rules.center(p.y) != p.y or not Rules.land(valley, p.x, p.y):
				return false
		if valley.sites[0] == valley.sites[1] or Rules.distance(valley.altar, s.altar) != 0:
			return false
	elif valley.has("sites") or valley.has("altar") or valley.has("layout"):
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
		if node.get("kind") in OLD_PLANTS:
			node.kind = OLD_PLANTS[node.kind]
		if node.get("kind") not in Rules.PLANTS and node.get("kind") not in ["wood", "stone", "relic"]:
			return false
		if node.kind in Rules.PLANTS and node.amount > Rules.PLANTS[node.kind].food:
			return false
		if node.has("ripeAt"):
			if node.kind not in Rules.PLANTS or node.amount or not _fields(node, ["ripeAt"]):
				return false
			if node.ripeAt < 0 or node.ripeAt > ceili(s.elapsed) + Rules.PLANTS[node.kind].seconds:
				return false
		var cell: int = floori(node.x / Rules.TILE) + valley.cols * floori(node.y / Rules.TILE)
		if node.get("id") != "n" + str(cell) or jobs.has(node.id) or not Rules.walkable(valley.tiles[cell]):
			return false
		jobs[node.id] = node.kind

	s.hearth = null
	var altars := []
	var quarry_faces := {}
	var has_perch := false
	for i in s.buildings.size():
		var b: Variant = s.buildings[i]
		if not _position(b, valley) or b.get("id") != "b" + str(i) or b.get("kind") not in Rules.BUILDINGS or b.kind == "altar":
			return false
		if not _fields(b, ["level"], ["boost", "cooldown"]) or b.level < 1 or b.level > 3:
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
				for old: String in OLD_PLANTS:
					if b.saplings.has(old):
						b.saplings[OLD_PLANTS[old]] = b.saplings[old]
						b.saplings.erase(old)
				for kind: String in b.saplings:
					if kind not in Rules.PLANTS or not _fields(b.saplings, [kind]) or b.saplings[kind] < 0:
						return false
			if b.has("research") and not _project(s, b.research):
				return false
			s.hearth = b
		elif b.kind in ["farm", "fishery"]:
			if Rules.research_lock(s, b.kind) or (b.kind == "fishery" and not _hut(s, b)):
				return false
			jobs[b.id] = b.kind
		elif b.kind in ["mill", "quarry"]:
			if b.has("offcuts") and (b.kind != "mill" or not _fields(b, ["offcuts"]) or b.offcuts < 0 or b.offcuts >= 100):
				return false
			if b.level != 1 or Rules.research_lock(s, b.kind) or not Rules.land(valley, b.x, b.y):
				return false
			if Rules.center(b.x) != b.x or Rules.center(b.y) != b.y:
				return false
			if b.kind == "quarry":
				var face := Rules.quarry_face(valley, b)
				if face < 0 or quarry_faces.has(face):
					return false
				if not _fields(b, ["amount"]) or b.amount < 0 or b.amount > Rules.bonus(s, Rules.Tech.QUARRYING):
					return false
				quarry_faces[face] = true
				jobs[b.id] = b.kind
		elif b.kind == "tower" and b.level > 1:
			if has_perch or b.level != 2:
				return false
			has_perch = true
		elif b.kind in Rules.ALTARS:
			if b.kind in altars or b.level != 1 or Rules.research_lock(s, b.kind):
				return false
			altars.append(b.kind)
	if valley.has("bell"):
		var bell: Variant = valley.bell
		if not _landmark(s, bell, jobs) or bell.get("kind") != "bell":
			return false
		if bell.get("status") not in ["available", "armed", "spent"] or Rules.distance(s.hearth, bell) <= Rules.Bell.CLEARANCE:
			return false
	if not _carts(s, jobs, has_perch):
		return false
	if valley.has("schools"):
		if not valley.schools is Array or not _water_cells(valley, valley.schools):
			return false
	# Population validation resolves jobs against the validated resources.
	Rules.index_resources(valley)
	return s.hearth != null or (not s.buildings and not s.enemies and not s.visitors and not s.elapsed)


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


static func _hut(s: Dictionary, hut: Dictionary) -> bool:
	if not Rules.land(s.map, hut.x, hut.y) or Rules.Fishing.berth(s.map, hut) < 0:
		return false
	if hut.level > 2 or (hut.level == 2 and Rules.Tech.BOATBUILDING not in s.tech):
		return false
	if hut.has("boat") and (hut.boat != true or hut.level != 2):
		return false
	if not hut.get("catches", []) is Array:
		return false
	for item: Variant in hut.get("catches", []):
		if not _fields(item, ["food"], ["time"]) or item.time < 0 or item.time > s.elapsed:
			return false
		if item.food not in [Rules.CATCH_FOOD, Rules.SCHOOL_FOOD]:
			return false
	return true


static func _fisherman(s: Dictionary, p: Dictionary) -> bool:
	var map: Dictionary = s.map
	if p.carrying != null and (p.carrying != "food" or p.load not in [Rules.CATCH_FOOD, Rules.SCHOOL_FOOD]):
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
	var hut: Dictionary = Rules.employed_at(s, p)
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
	if not p.has("mana") and not p.has("autocast") and not p.has("prayerSlot"):
		Rules.prepare_priest(p, chapel.level)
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


static func _population(s: Dictionary, jobs: Dictionary) -> bool:
	var ids := {}
	var pushers := {}
	var carts: Dictionary = s.map.get("carts", {})
	var towers := {}
	var chapel := {}
	var occupied: Array[int] = []
	for b in s.buildings:
		if b.kind == "tower":
			towers[b.id] = {"guard": true, "deck": true}
		elif b.kind == "chapel":
			if chapel or b.level > Rules.CHAPEL_LEVELS.size():
				return false
			chapel = b
	for p: Variant in s.people:
		if not _actor(p, Rules.PEOPLE, s.map) or not _fields(p, ["id", "load"], ["work", "hunger"]):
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
			if p.kind not in Rules.TROOPS or not towers.has(p.post) or not towers[p.post].erase(Rules.post_slot(p.kind)):
				return false
		if p.carrying == null and p.load != 0:
			return false
		if p.has("mill"):
			if p.carrying != "wood" or not _fields(p, ["mill"]) or p.mill < 0 or p.mill >= s.buildings.size():
				return false
			if s.buildings[p.mill].kind != "mill":
				return false
		if jobs.get(p.job) != "fishery":
			for field in ["spot", "bank", "voyage", "leg", "recall", "brokenRod", "driftwood"]:
				if p.has(field):
					return false
		if p.job != null:
			if carts.has(p.job) and p.id == carts[p.job].get("pusher"):
				if p.kind != "settler" or p.carrying != null:
					return false
				if not Rules.land(s.map, p.x, p.y):
					return false
				pushers[p.job] = true
				continue
			if p.kind != "settler" or not jobs.has(p.job):
				return false
			var kind: String = jobs[p.job]
			if kind == "cart":
				var cart: Dictionary = s.map.carts[p.job]
				if (cart.amount == 0) != (p.carrying == "cart"):
					return false
				if p.carrying:
					# Older journeys stored the wreck at its original site throughout delivery.
					if s.map.has("cart"):
						cart.x = p.x
						cart.y = p.y
						Rules.Cart.hitch(cart)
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
			if kind == "deer":
				if p.carrying != "food" or p.load != Rules.Hunting.FOOD:
					return false
			elif kind == "fishery":
				if not _fisherman(s, p):
					return false
			elif p.carrying != null:
				if kind == "farm" or p.carrying != ("food" if kind in Rules.PLANTS else kind):
					return false
				if p.load < 1 or p.load > Rules.load_limit(s, p, kind):
					return false
			if kind in Rules.PLANTS:
				var plant: Dictionary = Rules.employed_at(s, p)
				if (not plant.amount and not p.carrying) or plant.amount + p.load > Rules.PLANTS[kind].food:
					return false
				# A final load already on its way in an older save still leaves a living bush.
				if not plant.amount and not plant.has("ripeAt"):
					Rules.start_growth(s, plant)
			jobs.erase(p.job)
		elif p.carrying != null:
			return false
	for cart in carts.values():
		var puller: Variant = Rules.worker(s, cart)
		if cart.has("pusher"):
			if not puller or not pushers.has(cart.id):
				return false
		elif puller:
			# Solo expeditions from older journeys leave a loaded cart where it stopped.
			Rules.Cart.disband(s, cart)
		elif cart.has("trail"):
			return false
	for e: Variant in s.enemies:
		if not _actor(e, ["wolf", "husk", "wraith", "herald", "brute"], s.map):
			return false
	var spots := {}
	for v: Variant in s.visitors:
		if not _actor(v, ["visitor"], s.map) or not _fields(v, ["id"]) or not v.get("waiting") is bool:
			return false
		if ids.has(v.id) or v.id < 1 or v.id >= s.nextId or v.get("role") not in ["", "guard", "archer"]:
			return false
		if v.variant >= Rules.VISITOR_SPOTS.size() or spots.has(v.variant):
			return false
		ids[v.id] = true
		spots[v.variant] = true
	if s.has("visitorsLeaveAt"):
		if not s.campaign or not s.visitors or not _number(s.visitorsLeaveAt):
			return false
		if s.visitorsLeaveAt <= s.elapsed or s.visitorsLeaveAt > s.elapsed + Rules.CYCLE:
			return false
	elif s.campaign and Rules.waiting(s):
		s.visitorsLeaveAt = s.elapsed + Rules.CYCLE
	return true


static func _restore_visitors(s: Dictionary) -> bool:
	if s.has("visitors"):
		return s.visitors is Array and not s.has("visitor") and s.visitors.size() <= Rules.VISITOR_SPOTS.size()
	if not s.has("visitor"):
		return false
	var v: Variant = s.visitor
	s.erase("visitor")
	s.visitors = []
	if v == null:
		return true
	if not v is Dictionary or not v.get("met", false) is bool:
		return false
	# Honor an existing second-traveler offer, including one still on the road.
	v.erase("met")
	v.waiting = v.get("waiting", false)
	v.id = s.nextId
	s.nextId += 1
	v.role = ""
	if s.visitorsResolved == 1:
		v.role = "guard" if s.seed % 2 == 0 else "archer"
	s.visitors.append(v)
	s.nextVisitor = s.elapsed + Rules.DEMO_VISIT_INTERVAL
	return true


static func _research(s: Dictionary) -> bool:
	var learned := {}
	for i in s.tech.size():
		var raw: Variant = s.tech[i]
		if not _number(raw) or raw != int(raw):
			return false
		var id := int(raw)
		if id not in Rules.Tech.NODES or learned.has(id):
			return false
		s.tech[i] = id
		learned[id] = true
	# Plantations predate the two food branches. Keep built plots and paid Sowing projects.
	if not s.map.has("schools"):
		var farming := Rules.Tech.SOWING in learned
		for b: Variant in s.buildings:
			if b is Dictionary:
				var project: Variant = b.get("research")
				if b.get("kind") == "farm" or (project is Dictionary and project.get("id") == Rules.Tech.SOWING):
					farming = true
		if farming and Rules.Tech.FARMING not in learned and Rules.Tech.SUSTAINABLE_LIVING not in learned:
			s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING] + s.tech
	for id: int in s.tech:
		if Rules.prerequisites(s, id):
			return false
	return true


static func _project(s: Dictionary, project: Variant) -> bool:
	if not _fields(project, ["id"], ["remaining"]) or project.id not in Rules.Tech.NODES:
		return false
	# The cost was paid at the start. Only the unfinished work travels with the save.
	return project.id not in s.tech and not Rules.prerequisites(s, project.id) \
		and project.remaining > 0 and project.remaining <= Rules.research_time(s, project.id)


static func _restore(s: Variant) -> bool:
	if not _fields(s, ["seed", "rng", "day", "front", "nextId", "kills", "losses"],
			["elapsed", "clock", "nextWeather", "lightning", "nextVisitor", "messageTime"]):
		return false
	s.erase("raidPaths")
	if not s.has("campaign"):
		s.campaign = false
	if not s.campaign is bool or (s.has("quietUntil") and (not _number(s.quietUntil) or s.quietUntil < 0)):
		return false
	if s.day < 1 or s.rng < 0 or s.rng > 0xffffffff or s.front < 0 or s.get("status") not in ["playing", "won", "lost"]:
		return false
	if not s.has("visitorsResolved"):
		s.visitorsResolved = 0
	if not _fields(s, ["visitorsResolved"]) or s.visitorsResolved < 0:
		return false
	if not _restore_visitors(s) or not s.get("message") is String or not _fields(s.get("stock"), ["wood", "stone", "relic"], ["food"]):
		return false
	if not s.has("autoWelcome"):
		s.autoWelcome = false
	for key in ["sacrificed", "rally", "endless", "autoWelcome"]:
		if not s.get(key) is bool:
			return false
	for key in ["buildings", "people", "enemies", "waves", "tech"]:
		if not s.get(key) is Array:
			return false
	for wave: Variant in s.waves:
		if not _fields(wave, ["count"], ["time"]) or not wave.get("boss", false) is bool or wave.count < 0 or wave.count > 4 + 2 * s.day:
			return false
	if not _fields(s.get("map"), ["seed", "cols", "rows"]) or s.map.seed != s.seed:
		return false
	if Vector2(s.map.cols, s.map.rows) not in [Vector2(Rules.VALLEY_SIZE), Vector2(Rules.LEGACY_SIZE)]:
		return false
	if not _actor(s.get("hero"), Rules.HEROES.keys(), s.map) or not _fields(s.hero, [], ["dash", "dodge", "power"]):
		return false
	if s.hero.dash > 0 and not _fields(s.hero, [], ["dx", "dy"]):
		return false
	if not _position(s.get("altar"), s.map) or s.altar.get("kind") != "altar" or not _fields(s.altar, ["level"], ["boost"]):
		return false
	if s.get("weather") not in Rules.FORECASTS:
		return false
	if s.get("previousWeather") == null:
		s.previousWeather = s.weather
	if s.get("weatherSince") == null:
		s.weatherSince = s.elapsed
	if s.previousWeather not in Rules.FORECASTS or not _number(s.weatherSince) or s.weatherSince < 0 or s.weatherSince > s.elapsed:
		return false
	s.effects = []
	s.sounds = []
	var jobs := {}
	return _research(s) and _valley(s, jobs) and _deer(s, jobs) and _population(s, jobs)


static func _resume(run: Variant) -> Dictionary:
	if not _restore(run) or run.status == "lost" or run.people.is_empty():
		return {}
	if run.map.erase("cart"):
		Rules.Cart.reveal(run)
	Rules.index_water(run.map)
	if not run.map.has("schools"):
		Rules.spawn_schools(run.map, floori(run.elapsed / Rules.SCHOOL_INTERVAL))
	if run.campaign and not run.has("deer"):
		Rules.spawn_deer(run)
	if run.status == "won":
		run.status = "playing"
		run.endless = true
	return run


static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if not text.is_empty() and json.parse(text) == OK else null


static func decode_run(json: String) -> Dictionary:
	return _resume(_parse(json))


static func _settings(options: Variant) -> Dictionary:
	if not _fields(options, ["volume"]) or options.volume < 0 or options.volume > 10:
		return {}
	var result := DEFAULTS.duplicate()
	result.volume = options.volume
	if options.has("fps") and _fields(options, ["fps"]) and options.fps in FRAME_RATES:
		result.fps = options.fps
	for key in ["hints", "flashes", "shapes", "fullscreen", "wide", "showFps"]:
		if key in ["fullscreen", "wide", "showFps"] and not options.has(key):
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


func save_game(run: Dictionary, background := false, slot := 1) -> bool:
	if run.get("status") == "lost":
		return delete_game(slot)
	# Only one writer may own the temporary file. A newer save supersedes its result.
	finish_autosave()
	if background and _writer.start(_save_run.bind(run.duplicate(true), slot)) == OK:
		return true
	return _save_run(run, slot)


func _save_run(run: Dictionary, slot: int) -> bool:
	# File timestamps have only second precision when switching journeys.
	var data := run.merged({"savedAt": Time.get_unix_time_from_system()}, true)
	return _write(_run_name(slot), encode_run(data))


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
