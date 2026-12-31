extends "res://sim/movement.gd"

const Valley = preload("res://sim/valley.gd")
const Ashlands = preload("res://sim/ashlands.gd")
const SaltCoast = preload("res://sim/salt_coast.gd")
const Frostmere = preload("res://sim/frostmere.gd")
const Riverlands = preload("res://sim/riverlands.gd")
const WILDLIFE = ["deer", "seal", "lizard", "crab", "pheasant", "hare", "beaver", "puffin", "ram"]
const REGIONAL_GAME = {
	"valley": "pheasant", "frostmere": "hare", "riverlands": "beaver",
	"salt_coast": "puffin", "ashlands": "ram",
}
const HIT_FLASH = 0.2

enum Water { NONE, POND, SCHOOL, BIG_FISH }


static func generate_map(seed: int, region := "valley", size: Vector2i = LARGE_MAP, map_number := 1) -> Dictionary:
	var map: Dictionary
	match region:
		"ashlands": map = Ashlands.new(size).generate(seed)
		"salt_coast": map = SaltCoast.new(size).generate(seed)
		"frostmere": map = Frostmere.new(size).generate(seed)
		"riverlands": map = Riverlands.new(size).generate(seed)
		_: map = Valley.new(size).generate(seed)
	map.structures = {}
	index_terrain(map, true)
	if map_number > 1:
		_space_deposits(map, map_number)
	index_resources(map)
	spawn_schools(map)
	return map


static func _starting_sites(map: Dictionary) -> Array:
	if map.has("sites"):
		return map.sites
	var center := map_size(map) / 2
	return [cell_center(map, center.y * map.cols + center.x)]


static func _starter_deposits(map: Dictionary, sites: Array, map_number: int) -> Dictionary:
	# One tree plus starting stock covers Toolcraft through Cartwright, a cart and Storage.
	var reserve := {}
	# Only the two-clearing layouts guarantee timber within six tiles.
	var timber_range := 6 * TILE if map.has("sites") else BUILD_RADIUS
	var trees: Array = map.nodes.filter(func(n): return n.kind == "wood")
	for site: Dictionary in sites:
		for i in maxi(1, 5 - map_number):
			var tree: Variant = nearest(site, trees, timber_range)
			if not tree:
				break
			reserve[tree.id] = true
			trees.erase(tree)
	if map_number == 2:
		var stones: Array = map.nodes.filter(func(n): return n.kind == "stone")
		var rock: Variant = nearest(sites[0], stones)
		if rock:
			reserve[rock.id] = true
	return reserve


static func _space_deposits(map: Dictionary, map_number: int) -> void:
	var sites := _starting_sites(map)
	var reserve := _starter_deposits(map, sites, map_number)
	var stage := mini(map_number - 2, 3)
	var large := map_size(map) == LARGE_MAP
	var reach := {"wood": 12 + stage * (6 if large else 4), "stone": 16 + stage * (9 if large else 6)}
	var routes: Array[PackedInt32Array] = []
	for site: Dictionary in sites:
		var home := _index(map, site.x, site.y)
		routes.append(AshKernels.hearth_paths(map.routeMask, map.cols, home).distances)

	var draw := random_stream(map.seed ^ 0x4841554c)
	map.nodes = map.nodes.filter(func(node: Dictionary) -> bool:
		var radius: int = reach.get(node.kind, 0)
		if not radius or reserve.has(node.id):
			return true
		var site: Variant = nearest(node, sites, 2 * radius * TILE)
		if not site:
			return true
		# Work chooses by direct distance. Avoid long detours at the near edge of a forest or seam.
		var tiles := distance(node, site) / TILE
		var walk := routes[sites.find(site)][_index(map, node.x, node.y)]
		return walk <= 2 * tiles and draw.call() < smoothstep(radius, radius + 5, tiles)
	)


static func index_resources(map: Dictionary) -> void:
	# Store positions in the array so a copied run always resolves its own nodes.
	var by_cell := PackedInt32Array()
	by_cell.resize(map.tiles.size())
	by_cell.fill(-1)
	var renewables := PackedInt32Array()
	for i in map.nodes.size():
		var node: Dictionary = map.nodes[i]
		by_cell[_index(map, node.x, node.y)] = i
		if node.kind in PLANTS or node.kind in SALVAGE:
			renewables.append(i)
	map.nodeByCell = by_cell
	map.renewableIndices = renewables


static func current_resource(map: Dictionary, node: Dictionary) -> bool:
	var cell := _index(map, node.get("x", -1), node.get("y", -1))
	if cell < 0:
		return false
	var i: int = map.nodeByCell[cell]
	return i >= 0 and is_same(map.nodes[i], node)


static func resources_in(map: Dictionary, area: Rect2) -> Array[Dictionary]:
	var by_cell: PackedInt32Array = map.nodeByCell
	var first := Vector2i((area.position / TILE).floor()).max(Vector2i.ZERO)
	var last := Vector2i((area.end / TILE).floor()).min(Vector2i(map.cols - 1, map.rows - 1))
	var indices: Array[int] = []
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var i := by_cell[y * map.cols + x]
			if i >= 0:
				indices.append(i)
	# Replanted resources come last. Equal distances and placement errors use map order.
	indices.sort()
	var nodes: Array[Dictionary] = []
	for i in indices:
		nodes.append(map.nodes[i])
	return nodes


static func _fishing_water(map: Dictionary, fill_puddles: bool) -> PackedByteArray:
	var water := PackedByteArray()
	water.resize(map.tiles.size())
	for first in map.tiles.size():
		if water[first] or map.tiles[first] != "water":
			continue
		var pond: Array[int] = [first]
		water[first] = Water.POND
		var reaches_edge := false
		var head := 0
		while head < pond.size():
			var adjacent := neighbors(map, pond[head])
			if adjacent.size() < 4:
				reaches_edge = true
			for next in adjacent:
				if not water[next] and map.tiles[next] == "water":
					water[next] = Water.POND
					pond.append(next)
			head += 1

		var area := pond.size()
		if fill_puddles and area < MIN_POND_TILES:
			# A pocket surrounded by mountains must not become unreachable land.
			var bank := pond.any(func(cell: int) -> bool: return near_shore(map, cell))
			for cell in pond:
				map.tiles[cell] = "grass" if bank else "mountain"
				water[cell] = Water.NONE
		if area < MIN_SCHOOL_TILES:
			continue

		var big_fish := is_coast(map) or (reaches_edge and area >= MIN_BIG_FISH_TILES)
		for cell in pond:
			water[cell] = Water.BIG_FISH if big_fish else Water.SCHOOL
	return water


static func index_terrain(map: Dictionary, fill_puddles := false) -> void:
	var water := _fishing_water(map, fill_puddles)
	var mask := PackedByteArray()
	mask.resize(map.tiles.size())
	for cell in mask.size():
		mask[cell] = int(walkable(map.tiles[cell]))
	map.routeMask = mask

	if is_riverlands(map):
		map.forks = Riverlands.forks(map)
	# Shorelines stay fixed. Preserve cell order for the seeded school draws.
	var shallows := PackedInt32Array()
	var deep := PackedInt32Array()
	# A spot keeps its type through school moves, fades and reloads.
	var draw_fin := random_stream(map.seed ^ 0x46494e)
	map.finCells = PackedInt32Array()
	for cell in map.tiles.size():
		if water[cell] < Water.SCHOOL:
			continue
		if near_shore(map, cell):
			shallows.append(cell)
		else:
			deep.append(cell)
			if draw_fin.call() < BIG_FISH_CHANCE and water[cell] == Water.BIG_FISH and _open_water(map, cell):
				map.finCells.append(cell)
	map.schoolChange = {}
	map.schoolPools = []
	_school_pools(map.schoolPools, shallows, 30.0)
	_school_pools(map.schoolPools, deep, 44.0)


static func _open_water(map: Dictionary, cell: int) -> bool:
	var cols: int = map.cols
	var x := cell % cols
	var y := cell / cols
	var r := BIG_FISH_RADIUS
	if x < r or x >= cols - r or y < r or y >= map.rows - r:
		return false
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r and map.tiles[cell + dy * cols + dx] != "water":
				return false
	return true


# Keep one school per group without overlapping the neighboring draw.
static func _school_pools(pools: Array, cells: PackedInt32Array, spacing: float) -> void:
	var count := ceili(cells.size() / spacing)
	for i in count:
		pools.append(cells.slice(i * cells.size() / count, (i + 1) * cells.size() / count))


static func school_stream(map: Dictionary, turn: int) -> Callable:
	return random_stream(map.seed ^ 0x46495348 ^ (turn * 7919))


static func spawn_schools(map: Dictionary) -> void:
	var draw := school_stream(map, 0)
	map.schools = []
	for pool: PackedInt32Array in map.schoolPools:
		map.schools.append(pool[floori(draw.call() * pool.size())])


static func _riverbank(map: Dictionary, cell: int) -> bool:
	var cols: int = map.cols
	var tiles: Array = map.tiles
	var x := cell % cols
	for i in range(1, 4):
		if (x >= i and tiles[cell - i] == "water") or (x + i < cols and tiles[cell + i] == "water"):
			return true
		var offset := i * cols
		if (cell >= offset and tiles[cell - offset] == "water") or (cell + offset < tiles.size() and tiles[cell + offset] == "water"):
			return true
	return false


static func wildlife_terrain(map: Dictionary, cell: int, kind: String) -> bool:
	match kind:
		"seal", "puffin": return map.tiles[cell] == "sand"
		"deer": return map.tiles[cell] != "sand"
		"beaver": return _riverbank(map, cell)
	return true


static func pasture(s: Dictionary, cell: int, kind := "") -> bool:
	if cell < 0 or not walkable(s.map.tiles[cell]) or s.map.structures.has(cell):
		return false
	if not wildlife_terrain(s.map, cell, kind):
		return false
	var index: int = s.map.nodeByCell[cell]
	return index < 0 or not node_present(s.map.nodes[index])


static func _room_to_roam(s: Dictionary, pos: Dictionary, kind: String) -> bool:
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var step := direction * TILE
		var next := Vector2(pos.x, pos.y) + step
		var end := next + step
		if pasture(s, _index(s.map, next.x, next.y), kind) and pasture(s, _index(s.map, end.x, end.y), kind):
			return true
	return false


static func wildlife_kinds(map: Dictionary) -> Array:
	var kinds := ["lizard", "crab"] if is_ashlands(map) else ["deer"]
	if is_coast(map):
		kinds.append("seal")
	kinds.append(REGIONAL_GAME[map.get("biome", "valley")])
	return kinds


static func base_wildlife_kind(map: Dictionary, variant: int) -> String:
	if is_coast(map) and variant < 4:
		return "seal"
	return "lizard" if is_ashlands(map) else "deer"


static func wildlife_kind(map: Dictionary, variant: int) -> String:
	var spacing := 6 if is_coast(map) else 3
	if variant < herd_size(map) and variant % spacing == 1:
		return REGIONAL_GAME[map.get("biome", "valley")]
	return base_wildlife_kind(map, variant)


static func preferred_habitat(map: Dictionary, cell: int, kind := "") -> bool:
	if kind == "ram":
		return map.tiles[cell] == "scoria"
	var waterfront := kind in ["beaver", "puffin"]
	if not waterfront and not is_ashlands(map):
		return map.tiles[cell] == "meadow"
	var liquid := "water" if waterfront else "magma"
	for next in neighbors(map, cell):
		if map.tiles[next] == liquid:
			return true
	return false


static func _wildlife_site(s: Dictionary, kind: String, draw: Callable, nearby: bool, avoid: Rect2) -> Dictionary:
	var best := {}
	var score := -INF
	var others: Array = s.wildlife.values()
	for attempt in (96 if kind in ["seal", "puffin", "beaver"] else 24):
		var cell: int
		if nearby:
			var x: float = s.hero.x + (draw.call() - 0.5) * 22 * TILE
			var y: float = s.hero.y + (draw.call() - 0.5) * 12 * TILE
			cell = _index(s.map, x, y)
		else:
			cell = floori(draw.call() * s.map.tiles.size())
		if not pasture(s, cell, kind):
			continue
		var pos := cell_center(s.map, cell)
		if avoid.has_point(Vector2(pos.x, pos.y)) or distance(s.hero, pos) < 5 * TILE:
			continue
		if nearby and not _clear(s.map, s.hero, pos):
			continue
		if nearest(pos, others, (4 if nearby else 8) * TILE) or nearest(pos, s.buildings, 32):
			continue
		var value: float = draw.call()
		if preferred_habitat(s.map, cell, kind):
			value += 1.0 if kind in ["puffin", "beaver"] else 0.45
		if value > score and _room_to_roam(s, pos, kind):
			score = value
			best = pos
	return best


static func herd_size(map: Dictionary) -> int:
	return 12 * area_scale(map_size(map))


static func spawn_wildlife(s: Dictionary, avoid := Rect2(), cinders := false) -> void:
	var opening := not s.has("wildlife")
	if opening:
		s.wildlife = {}
	for i in herd_size(s.map):
		var kind := wildlife_kind(s.map, i)
		if cinders and kind != "lizard":
			continue
		# Keep the original slot's random stream and let existing journeys finish hauling its old occupant.
		var slot := base_wildlife_kind(s.map, i) + str(i)
		if s.wildlife.has(slot) or s.wildlife.has(kind + str(i)):
			continue
		var seed_value := hash([s.seed, s.day, slot])
		var site := _wildlife_site(s, kind, random_stream(seed_value), cinders or (opening and i < 2), avoid)
		if not site:
			continue
		add_animal(s, site, i, seed_value)
		if cinders:
			effect(s, "ring", site, site, "#ffaf5e", 0.7)
			return


static func add_animal(s: Dictionary, site: Dictionary, variant: int, seed_value: int) -> Dictionary:
	var animal := actor(wildlife_kind(s.map, variant), site, 1)
	animal.variant = variant
	animal.id = animal.kind + str(variant)
	animal.rng = seed_value
	animal.heading = random(animal) * TAU
	animal.facing = -1 if cos(animal.heading) < 0 else 1
	animal.rest = 6.0 + random(animal) * 6.0
	animal.graze = animal.rest - random(animal) * 4.0
	s.wildlife[animal.id] = animal
	return animal


static func create_game(seed: int, hero: String = "warden", region := "valley", size: Vector2i = LARGE_MAP,
		arrival: Dictionary = FIRST_ARRIVAL) -> Dictionary:
	var map := generate_map(seed, region, size, arrival.number)
	var start: Dictionary = _starting_sites(map)[0]
	var altar: Dictionary = map.altar
	var s := {
		"seed": seed, "rng": seed & 0xffffffff, "map": map, "nextId": 1,
		"arrival": arrival.duplicate(),
		"hero": actor(hero, start, 150), "hearth": null,
		"altar": {"x": altar.x, "y": altar.y, "kind": "altar", "level": 1, "boost": 0.0, "discovered": false},
		"buildings": [], "sites": {}, "people": [], "enemies": [], "effects": [], "sounds": [],
		"rally": false, "rallyAll": false,
		"stock": STARTING_STOCK.duplicate(), "tech": [], "sacrificed": false,
		"day": 1, "clock": 0.0, "weather": "clear", "front": 0, "nextWeather": float(FIRST_RAIN), "lightning": 0.0,
		"previousWeather": "clear", "weatherSince": 0.0,
		"nextVisitor": float(FIRST_VISITOR), "visitors": [], "visitorsResolved": 0, "autoWelcome": false,
		"waves": [], "kills": 0, "losses": 0,
		"news": [], "message": "", "messageTime": 0.0, "status": "playing", "endless": false, "elapsed": 0.0,
	}
	s.hero.merge({"dash": 0.0, "dodge": 0.0, "power": 0.0, "skillOne": 0.0, "skillTwo": 0.0, "charge": 0})
	var point := SaltCoast.beacon_cell(map) if is_coast(map) else -1
	if point >= 0:
		s.beacon = {
			"cell": point, "lit": false, "rescued": 0, "pending": {},
			"committed": false, "departed": 0, "boarding": 0.0,
		}
	for i in 4:
		add_settler(s, start)
	spawn_wildlife(s)
	return s


static func destination(map: Dictionary) -> String:
	return WORLD_ROUTE[map.get("biome", "valley")]


static func travel(s: Dictionary) -> Dictionary:
	if s.status != "playing" or distance(s.hero, s.altar) > INTERACT_REACH:
		return {}
	# Walk all six-digit seeds before repeating, independently of time spent here.
	var seed := 100000 + posmod(s.seed - 100000 + 104729, 900000)
	var arrival := {"number": s.arrival.number + 1, "techCount": s.tech.size(), "spire": s.sacrificed}
	var next := create_game(seed, s.hero.kind, destination(s.map), map_size(s.map), arrival)
	next.tech = s.tech.duplicate()
	next.sacrificed = s.sacrificed
	next.autoWelcome = s.autoWelcome
	announce(next, "%s  ·  Map %d" % [region_name(next.map), next.arrival.number], "")
	return next


static func retry(s: Dictionary) -> Dictionary:
	var run := create_game(s.seed, s.hero.kind, s.map.get("biome", "valley"), map_size(s.map), s.arrival)
	# Research is append-only. A retry keeps only the unlocks brought through the altar.
	run.tech = s.tech.slice(0, s.arrival.techCount)
	run.sacrificed = s.arrival.spire
	return run


static func actor(kind: String, pos: Dictionary, hp: float) -> Dictionary:
	return {
		"kind": kind, "x": float(pos.x), "y": float(pos.y), "hp": hp, "maxHp": hp,
		"facing": 1, "variant": 0, "moving": false, "attack": 0.0,
		"cooldown": 0.0, "hit": 0.0, "boost": 0.0, "carrying": null,
	}


static func settler_name(id: int) -> String:
	return NAMES[(id - 1) % NAMES.size()]


static func add_settler(s: Dictionary, pos: Dictionary, id := 0) -> Dictionary:
	if not id:
		id = s.nextId
		s.nextId += 1
	var person := actor("settler", pos, SETTLER_HEALTH)
	person.merge({
		"id": id, "variant": id - 1, "name": settler_name(id),
		"job": null, "work": 0.0, "load": 0, "hunger": 0.0,
	}, true)
	if not s.hearth:
		person.x += -26 if id % 2 else 26
		person.y += -18 if id < 3 else 20
	s.people.append(person)
	return person


static func waiting(s: Dictionary) -> Array:
	var guests := []
	for visitor in s.visitors:
		if not visitor.waiting:
			continue
		if visitor.role:
			guests.push_front(visitor)
		else:
			guests.append(visitor)
	return guests


static func night(s: Dictionary) -> bool:
	return s.clock >= DUSK


static func raid_imminent(s: Dictionary) -> bool:
	if not s.waves or not s.waves[0].count:
		return false
	var wave: Dictionary = s.waves[0]
	var seconds := DUSK_WARNING if wave.time == DUSK else RAID_WARNING
	return wave.time - s.clock <= seconds


static func raiding(s: Dictionary) -> bool:
	# A lone crab on the bank should not halt work or delay travelers across the map.
	return s.enemies and (s.enemies.size() > 1 or s.enemies[0].kind != "crab")


static func hunting_safe(s: Dictionary) -> bool:
	return not night(s) and not raiding(s) and not raid_imminent(s)


static func weather_blend(s: Dictionary) -> float:
	if s.weather == s.previousWeather:
		return 1.0
	# Showers build quickly. Give the wind and the last drops longer to die away.
	var seconds := 6.0 if s.weather in ["rain", "storm"] else 12.0
	var t := minf(1.0, (s.elapsed - s.weatherSince) / seconds)
	return t * t * (3 - 2 * t)


static func hero_data(s: Dictionary) -> Dictionary:
	return HEROES[s.hero.kind]


static func toll_active(s: Dictionary) -> bool:
	return s.hero.kind == "cantor" and s.hero.power > HEROES.cantor.skills[2].cooldown - TOLL_DURATION


static func toll_radius(s: Dictionary) -> int:
	return 120 if Tech.TALENT in s.tech else 96


static func hero_altar(s: Dictionary) -> Dictionary:
	var kind: String = hero_data(s).altar
	for b in s.buildings:
		if b.kind == kind:
			return b
	return {}


static func bonus(s: Dictionary, id: int, field := "bonus") -> int:
	return Tech.NODES[id][field] if id in s.tech else 0


static func multiplier(s: Dictionary, id: int) -> float:
	return 1.0 + bonus(s, id) / 100.0


static func _far_sight(s: Dictionary) -> int:
	return 40 if s.hero.kind == "ember" and Tech.TALENT in s.tech else 0


static func defense_range(s: Dictionary, kind: String) -> int:
	var radius: int = BUILDINGS[kind].get("range", 0)
	return radius + _far_sight(s) if radius else 0


static func sight_radius(s: Dictionary, source: Dictionary) -> int:
	if source.kind == "lighthouse":
		return 0
	if source.kind in TOWERS:
		return TOWER_SIGHT + _far_sight(s) + bonus(s, Tech.BEACONS)
	if source.kind == "fire":
		return 114 + source.level * 15 + bonus(s, Tech.LANTERNS)
	if source.kind in HEROES:
		return 144
	if source.kind in PEOPLE:
		return 108
	return maxi(50, defense_range(s, source.kind))


static func in_sight(s: Dictionary, enemy: Dictionary) -> bool:
	return not night(s) or within_sight_range(s, enemy)


static func _sight_sources(s: Dictionary) -> Array:
	var sources: Array = [s.hero] + s.buildings + s.people
	if s.has("beacon"):
		sources = sources.filter(func(a): return a.kind != "lighthouse")
	return sources


static func within_sight_range(s: Dictionary, enemy: Dictionary) -> bool:
	for source in _sight_sources(s):
		if distance(source, enemy) <= sight_radius(s, source):
			return true
	return false


static func visible_enemies(s: Dictionary) -> Array:
	return sighted_enemies(s) if night(s) else s.enemies


static func sighted_enemies(s: Dictionary, include_wildlife := false) -> Array:
	if not s.enemies:
		return s.enemies
	var mask := _sight_mask(s)
	var seen := []
	for i in s.enemies.size():
		var enemy: Dictionary = s.enemies[i]
		if mask[i] or (include_wildlife and enemy.kind in ["boar", "crab"]):
			seen.append(enemy)
	return seen


static func _sight_mask(s: Dictionary) -> PackedByteArray:
	# Check buildings before troops so a tower can reveal a group in one pass.
	var sources := _sight_sources(s)
	var areas := PackedFloat64Array()
	areas.resize(sources.size() * 3)
	for i in sources.size():
		var source: Dictionary = sources[i]
		areas[i * 3] = source.x
		areas[i * 3 + 1] = source.y
		areas[i * 3 + 2] = sight_radius(s, source)
	return AshKernels.sight_mask(areas, _positions(s.enemies))


static func beacon_position(s: Dictionary) -> Dictionary:
	var pos := cell_center(s.map, s.beacon.cell)
	pos.kind = "lighthouse"
	return pos


static func beacon_lit(s: Dictionary) -> bool:
	return s.has("beacon") and s.beacon.lit


static func beacon_built(s: Dictionary) -> bool:
	return s.has("beacon") and s.buildings.any(func(b): return b.kind == "lighthouse")


static func beacon_site(s: Dictionary) -> Dictionary:
	if not s.has("beacon"):
		return {}
	return s.sites.get("site" + str(s.beacon.cell), {})


static func guest_beds(s: Dictionary) -> int:
	if not s.has("beacon") or s.day > NIGHTS:
		return 0
	var light: Dictionary = s.beacon
	return 2 * (light.rescued - light.departed + int(not light.pending.is_empty()))


static func occupied_beds(s: Dictionary) -> int:
	return s.people.size() + guest_beds(s)


static func free_beds(s: Dictionary) -> int:
	return capacity(s) - occupied_beds(s)


static func cottage_beds(s: Dictionary) -> int:
	return 3 + bonus(s, Tech.JOINERY)


static func capacity(s: Dictionary) -> int:
	var beds := CAPACITY
	for b in s.buildings:
		if b.kind == "house":
			beds += cottage_beds(s)
	return beds


static func idle(s: Dictionary) -> Array:
	return s.people.filter(func(p): return p.kind == "settler" and not p.job)


static func worker(s: Dictionary, target: Dictionary) -> Variant:
	for p in s.people:
		if ((p.job == target.id or p.get("storage") == target.id) and p.id != target.get("pusher")) or p.get("fishery") == target.id:
			return p
	return null


static func storage_capacity(s: Dictionary) -> int:
	return HUT_LOADS + bonus(s, Tech.STOREKEEPING)


static func hut_loads(s: Dictionary, hut: Dictionary) -> Array:
	# Reserve a slot through delivery so a fallen hauler's load can be collected again.
	if hut.kind == "fishery":
		return hut.get("fish", {}).values()
	return s.wildlife.values().filter(func(a: Dictionary) -> bool: return a.get("hut") == hut.id and a.has("food"))


static func waiting_loads(s: Dictionary, hut: Dictionary) -> Array:
	var loads := hut_loads(s, hut)
	for i in range(loads.size() - 1, -1, -1):
		if worker(s, loads[i]):
			loads.remove_at(i)
	return loads


static func stored_food(s: Dictionary, hut: Dictionary) -> int:
	var total := 0
	for cargo: Dictionary in waiting_loads(s, hut):
		total += cargo.food
	return total


static func fetch_cargo(s: Dictionary, p: Dictionary, pickup: Dictionary, resource: String, amount: int, dt: float) -> void:
	if not walk(s.map, p, pickup, 46 * multiplier(s, Tech.BOOTS) * dt, 12):
		return
	p.job = pickup.id
	p.carrying = resource
	p.load = amount


static func employed_at(s: Dictionary, p: Dictionary) -> Variant:
	if not p.job:
		return null
	if s.map.has("carts") and s.map.carts.has(p.job):
		return s.map.carts[p.job]
	if s.wildlife.has(p.job):
		return s.wildlife[p.job]
	if s.sites.has(p.job):
		return s.sites[p.job]
	for b in s.buildings:
		if b.id == p.job or (b.has("fish") and b.fish.has(p.job)):
			return b
	# Resource IDs are "n" followed by the tile index, including in browser saves.
	var cell := String(p.job).substr(1).to_int()
	var by_cell: PackedInt32Array = s.map.nodeByCell
	if cell >= 0 and cell < by_cell.size():
		var i := by_cell[cell]
		if i >= 0 and s.map.nodes[i].id == p.job:
			return s.map.nodes[i]
	return null


static func assigned_post(s: Dictionary, p: Dictionary) -> Dictionary:
	if p.has("post"):
		for b in s.buildings:
			if b.id == p.post:
				return b
	return {}


static func on_post_duty(s: Dictionary, p: Dictionary) -> bool:
	# A full rally suspends duty but keeps the slot reserved for the return trip.
	return p.has("post") and not s.rallyAll


static func manning_deck(s: Dictionary, p: Dictionary) -> bool:
	if not on_post_duty(s, p) or p.kind == "guard":
		return false
	var post := assigned_post(s, p)
	return post.get("kind") in TOWERS and p.x == post.x and p.y == post.y


# The deck raises the sprite and its effects. Combat still uses ground coordinates.
static func deck_height(s: Dictionary, p: Dictionary) -> int:
	return DECK_HEIGHT if manning_deck(s, p) else 0


static func post_news(s: Dictionary, text: String, kind: String, amount := 0.0) -> void:
	# Replays can run many days without a display consuming events.
	if s.news.size() >= 200:
		s.news.pop_front()
	s.news.append({"text": text, "kind": kind, "amount": amount})


static func announce(s: Dictionary, message: String, sound: String = "confirm", seconds: float = 3) -> void:
	post_news(s, message, sound)
	# Only the latest unexpired announcement follows a journey through a save.
	s.message = message
	s.messageTime = seconds
	if sound:
		s.sounds.append(sound)


static func effect(s: Dictionary, kind: String, origin: Dictionary, to: Dictionary, color: String, duration: float = 0.3) -> void:
	s.effects.append({
		"kind": kind, "x": origin.x, "y": origin.y - deck_height(s, origin),
		"endX": to.x, "endY": to.y - deck_height(s, to),
		"color": color, "duration": duration, "life": duration,
	})


static func _damage(a: Dictionary, amount: float) -> void:
	if a.get("dash", 0) > 0:
		return
	a.hp = maxf(0, a.hp - amount)
	a.hit = HIT_FLASH


static func remove_barrier(s: Dictionary, piece: Dictionary) -> void:
	s.map.structures.erase(_index(s.map, piece.x, piece.y))
	routes_changed(s)
	effect(s, "ring", piece, piece, "#ffb384")
	announce(s, BUILDINGS[piece.kind].name + " destroyed", "crash")


static func heal(a: Dictionary, amount: float) -> void:
	if a.hp > 0:
		a.hp = minf(a.maxHp, a.hp + amount)
