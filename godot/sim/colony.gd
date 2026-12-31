extends "res://sim/state.gd"

const Cart = preload("res://sim/cart.gd")
const Depot = preload("res://sim/depot.gd")
const Fishing = preload("res://sim/fishing.gd")
const Hunting = preload("res://sim/hunting.gd")
const Tavern = preload("res://sim/tavern.gd")
const ENLIST_COST = {"food": 3}
const HOUSEHOLD_COST = {"food": 6}
const TEACH_COST = {"wood": 4}
const WATCH_DELAY = 3 * CYCLE
const HAUL_REACH = 12
const AXE_INTERVAL := 1.15
const LOCAL_WORK_RADIUS = 24 * TILE
const TRADES = ["wood", "berries", "stone", "relic"]
const TRADE_NAMES = {"wood": "Woodcutter", "berries": "Forager", "stone": "Miner", "relic": "Courier"}


static func trade(p: Dictionary) -> String:
	return TRADES[(p.id - 1) % TRADES.size()]


static func trade_name(p: Dictionary) -> String:
	return TRADE_NAMES[trade(p)]


static func matches_trade(p: Dictionary, kind: String) -> bool:
	var cargo := cargo_kind(kind)
	return trade(p) == ("berries" if cargo == "food" else cargo)


static func load_limit(p: Dictionary, kind: String) -> int:
	var amount: int = RESOURCES[kind].load
	return amount * 2 if kind != "relic" and matches_trade(p, kind) else amount


static func idle_person(s: Dictionary, person_id: int = 0) -> Dictionary:
	for p in s.people:
		if p.kind == "settler" and not p.job and (not person_id or p.id == person_id):
			return p
	return {}


static func troop_counts(s: Dictionary) -> Dictionary:
	var total := 0
	var free := 0
	for p in s.people:
		if p.hp <= 0 or p.kind == "settler":
			continue
		total += 1
		if not p.has("post"):
			free += 1
	return {"total": total, "free": free}


static func update_rally(s: Dictionary) -> void:
	if not s.rally and not s.rallyAll:
		return
	var troops := troop_counts(s)
	if not troops.free:
		s.rally = false
	if not troops.total:
		s.rallyAll = false


static func missing(s: Dictionary, cost: Dictionary) -> String:
	for kind in cost:
		if s.stock[kind] < cost[kind]:
			var needed := String.num(cost[kind] - s.stock[kind]).trim_suffix(".0")
			return "Need %s more %s" % [needed, RESOURCES[kind].name.to_lower()]
	return ""


static func _pay(s: Dictionary, cost: Dictionary) -> void:
	for kind in cost:
		s.stock[kind] -= cost[kind]


static func make_cart(s: Dictionary) -> String:
	if not s.hearth or Tech.CARTWRIGHT not in s.tech:
		return "Research Cartwright"
	var issue := missing(s, Cart.COST)
	if issue:
		return issue
	_pay(s, Cart.COST)
	s.stock.cart += 1
	announce(s, "Cart built  ·  +1 cart", "build")
	return ""


static func research_lock(s: Dictionary, kind: String) -> String:
	if kind in ["farm", "windmill", "tavern"] and Tech.FARMING not in s.tech:
		return "Research Farming"
	if kind == "hunting_hut":
		var tech := Tech.HUNTING if is_ashlands(s.map) else Tech.SUSTAINABLE_LIVING
		return "" if tech in s.tech else "Research " + tech_data(s, tech).name
	if kind == "fishery":
		if is_ashlands(s.map):
			return "No water in the Ashlands"
		if Tech.FISHING not in s.tech:
			return "Research Fishing"
	if kind == "woodcutter_hut" and Tech.TOOLCRAFT not in s.tech:
		return "Research Toolcraft"
	if kind == "mill" and Tech.MILLING not in s.tech:
		return "Research Milling"
	if kind == "quarry" and Tech.QUARRYING not in s.tech:
		return "Research Quarrying"
	if kind not in HERO_ALTARS and kind not in ["forge", "grove"]:
		return ""
	var hero := hero_data(s)
	if kind != hero.altar and kind != hero.get("building"):
		return "Unavailable to this hero"
	return "" if Tech.ORIGIN in s.tech else "Research " + hero.tech[Tech.ORIGIN].name


static func locked(s: Dictionary, kind: String) -> String:
	var issue := research_lock(s, kind)
	if issue:
		return issue
	if kind == "wood_bridge" and is_ashlands(s.map):
		return "Only stone can span magma"
	if kind == "shrine" and not s.sacrificed:
		return "Make an offering at the Old Altar"
	if kind in ALTARS or kind in ["barracks", "archery", "chapel", "tavern", "forge"]:
		if s.buildings.any(func(b): return b.kind == kind):
			return BUILDINGS[kind].name + " already built"
		for site in s.sites.values():
			if site.kind == kind:
				return BUILDINGS[kind].name + " under construction"
	return ""


static func site_half_size(kind: String) -> int:
	if kind in POST_SLOTS or kind in ALTARS or kind in PLANTS or kind in FORTIFICATIONS:
		return TILE >> 1
	return TILE >> 1 if kind in ["fishery", "mill", "quarry", "lighthouse", "storage"] else TILE


static func site_rect(pos: Dictionary, kind: String = "") -> Rect2:
	if not kind:
		kind = pos.get("kind", "")
	var half_size := site_half_size(kind)
	var rect := Rect2(pos.x - half_size, pos.y - half_size, half_size * 2, half_size * 2)
	# The mill's left tile is the loading bay. The wheel sits to its right.
	if kind == "mill":
		rect.size.x += TILE
	return rect


static func quarry_face(map: Dictionary, pos: Dictionary) -> int:
	var base := _index(map, pos.x, pos.y)
	if base < 0:
		return -1
	for cell in neighbors(map, base):
		if map.tiles[cell] == "mountain":
			return cell
	return -1


static func magma_forge(map: Dictionary, pos: Dictionary) -> bool:
	return magma_bank(map, pos) >= 0


static func forge_bonus(map: Dictionary, pos: Dictionary) -> int:
	return MAGMA_BONUS if magma_forge(map, pos) else FORGE_BONUS


static func tool_speed(s: Dictionary) -> float:
	if s.hero.kind != "ember":
		return 1.0
	for b: Dictionary in s.buildings:
		if b.kind == "forge":
			return 1.0 + forge_bonus(s.map, b) / 100.0
	return 1.0


static func magma_bank(map: Dictionary, pos: Dictionary) -> int:
	if not is_ashlands(map):
		return -1
	# Check the tile centers just beyond the four sides of the footprint.
	for side: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		for offset in range(-1, 2):
			var tile := side * 2 + Vector2i(side.y, side.x) * offset
			var i := _index(map, pos.x + tile.x * TILE, pos.y + tile.y * TILE)
			if i >= 0 and map.tiles[i] == "magma":
				return i
	return -1


static func _placement_radius(source: String, kind: String) -> int:
	return BUILD_RADII[source] + (CAMPFIRE_MARGIN if kind == "campfire" else 0)


static func in_build_range(buildings: Array, pos: Dictionary, kind := "", margin := 0) -> bool:
	for b: Dictionary in buildings:
		if b.kind in BUILD_RADII and distance(b, pos) <= _placement_radius(b.kind, kind) + margin:
			return true
	return false


static func build_area(map: Dictionary, buildings: Array, kind := "") -> Dictionary:
	var area := {}
	var bounds := Rect2i(0, 0, map.cols * TILE, map.rows * TILE)
	for b: Dictionary in buildings:
		if b.kind not in BUILD_RADII:
			continue
		var radius := _placement_radius(b.kind, kind)
		var reach := floori(radius / float(TILE))
		var origin := Vector2i(b.x, b.y)
		for x in range(reach, -reach - 1, -1):
			for y in range(-reach, reach + 1):
				var offset := Vector2i(x, y) * TILE
				var point := origin + offset
				if offset.length_squared() <= radius * radius and bounds.has_point(point):
					area[point] = true
	return area


class SitePlan:
	var area := {}
	var occupied := {}
	var worked := {}
	var routes := PackedInt32Array()


static func site_plan(s: Dictionary, kind: String) -> SitePlan:
	var plan := SitePlan.new()
	if kind == "storage":
		plan.routes = _paths(s.map, _index(s.map, s.hearth.x, s.hearth.y))
	elif kind != "quarry":
		plan.area = build_area(s.map, s.buildings, kind)
	# Translate the candidate's footprint from tile (0, 0). Touching edges are legal,
	# so only integer offsets strictly between the two opposing edges overlap.
	var half := TILE >> 1
	var base := site_rect({"x": half, "y": half}, kind)
	for b: Dictionary in [s.altar] + s.buildings + s.sites.values():
		var rect := site_rect(b)
		var first := Vector2i(((rect.position - base.end) / TILE).floor()) + Vector2i.ONE
		var end := Vector2i(((rect.end - base.position) / TILE).ceil())
		for y in range(first.y, end.y):
			for x in range(first.x, end.x):
				plan.occupied[Vector2i(x * TILE + half, y * TILE + half)] = true
		if kind == "quarry" and b.kind == "quarry":
			plan.worked[quarry_face(s.map, b)] = true
	return plan


static func ground_error(s: Dictionary, pos: Dictionary, kind: String, plan: SitePlan = null) -> String:
	var point := Vector2i(pos.x, pos.y)
	var centered: bool = center(pos.x) == pos.x and center(pos.y) == pos.y
	if not centered:
		plan = null
	if s.hearth and kind not in ["quarry", "storage"]:
		if (not plan or point not in plan.area) and not in_build_range(s.buildings, pos, kind):
			return "Outside build area"
		if kind == "mill" and (not plan or point + Vector2i.RIGHT * TILE not in plan.area):
			if not in_build_range(s.buildings, {"x": pos.x + TILE, "y": pos.y}):
				return "Outside build area"
	if not centered and (kind in FORTIFICATIONS or kind in ["mill", "quarry", "campfire", "storage"]):
		return "Choose a tile"
	var base := site_rect(pos, kind)
	if s.has("beacon") and kind != "lighthouse" and base.intersects(site_rect(beacon_position(s))):
		return "Leave the lighthouse clear"
	if plan:
		if point in plan.occupied:
			return "Site occupied"
	else:
		for b in [s.altar] + s.buildings + s.sites.values():
			if base.intersects(site_rect(b)):
				return "Site occupied"

	var margin_x := 18 if base.size.x > TILE and kind != "mill" else 0
	var margin_y := 17 if base.size.y > TILE else 0
	var left := floori((pos.x - margin_x) / TILE)
	var right := left + 1 if kind == "mill" else floori((pos.x + margin_x) / TILE)
	var top := floori((pos.y - margin_y) / TILE)
	var bottom := floori((pos.y + margin_y) / TILE)
	var cols: int = s.map.cols
	var rows: int = s.map.rows
	var tiles: Array = s.map.tiles
	var structures: Dictionary = s.map.structures
	for x in range(left, right + 1):
		for y in range(top, bottom + 1):
			var cell := y * cols + x if x >= 0 and x < cols and y >= 0 and y < rows else -1
			if structures.has(cell):
				return "Site occupied"
			var tile: String = tiles[cell] if cell >= 0 else ""
			if tile == "magma" and kind in FORTIFICATIONS and BUILDINGS[kind].cost.has("wood"):
				return "Wood burns over magma  ·  Use a Stone Bridge"
			if kind in BRIDGES:
				if tile != "water" and tile != "magma":
					return "Choose water or magma" if kind == "stone_bridge" else "Choose water"
				continue
			if not walkable(tile):
				if tile == "magma":
					return "Move off the magma"
				if tile == "mountain" and kind == "quarry":
					return "Place the hoist at the foot of the mountain"
				return "Find level ground" if tile == "mountain" else "Find dry land"

	if kind == "fishery" and Fishing.berth(s.map, pos) < 0:
		return "Build within 2 tiles of water"
	if kind == "quarry":
		var face := quarry_face(s.map, pos)
		if face < 0:
			return "Build beside a mountain"
		if plan:
			return "Mountain face already worked" if face in plan.worked else ""
		for b in s.buildings + s.sites.values():
			if b.kind == "quarry" and quarry_face(s.map, b) == face:
				return "Mountain face already worked"
	return ""


static func _bridge_bank(s: Dictionary, pos: Dictionary, origin: Dictionary, planned := false) -> Dictionary:
	var banks := []
	for cell in neighbors(s.map, _index(s.map, pos.x, pos.y)):
		var bank := cell_center(s.map, cell)
		if land(s.map, bank.x, bank.y):
			banks.append(bank)
		elif planned and s.sites.get("site" + str(cell), {}).get("kind") in BRIDGES:
			banks.append(bank)
	return nearest(origin, banks) if banks else {}


static func waiting_for_bridge(s: Dictionary, site: Dictionary) -> bool:
	return site.kind in BRIDGES and not _bridge_bank(s, site, s.hearth)


static func site_error(s: Dictionary, pos: Dictionary, kind: String = "", plan: SitePlan = null) -> String:
	if not kind:
		kind = pos.get("kind", "")
	var issue := ground_error(s, pos, kind, plan)
	if issue:
		return issue
	if kind in BRIDGES and not _bridge_bank(s, pos, s.hearth, true):
		return "Start at the bank or extend a bridge"
	if kind == "storage":
		var reachable := plan.routes[_index(s.map, pos.x, pos.y)] >= 0 if plan else _trip_length(s.map, s.hearth, pos) < INF
		if not reachable:
			return "No cart route from the hearth"
	var base := site_rect(pos, kind)
	for cart in s.map.get("carts", {}).values():
		if cart.amount and base.grow(6).has_point(Vector2(cart.x, cart.y)):
			return "Site occupied"
	for n in resources_in(s.map, base.grow(6)):
		if not base.intersects(Rect2(n.x - 6, n.y - 6, 12, 12)):
			continue
		if n.get("kind") in SALVAGE:
			return "Leave the wreck beach clear"
		if node_present(n):
			return "Clear resources first"
		if worker(s, n):
			return "Wait for delivery"
	return ""


static func suggested_site(s: Dictionary, kind: String = "", plan: SitePlan = null) -> Dictionary:
	var fire: Dictionary = s.hearth
	if not plan:
		plan = site_plan(s, kind)
	if kind == "storage":
		var accepts := func(x: float, y: float) -> bool:
			return not site_error(s, {"x": x, "y": y}, kind, plan)
		var site := landmark_site(s.map, s.hero, accepts)
		return site if site else {"x": fire.x, "y": fire.y}
	if kind == "quarry":
		# Search by walking distance. Some valleys have no cliffs within the settlement.
		var accepts := func(x: float, y: float) -> bool:
			var pos := {"x": x, "y": y}
			return quarry_face(s.map, pos) >= 0 and not site_error(s, pos, kind, plan)
		var site := landmark_site(s.map, fire, accepts)
		return site if site else {"x": fire.x, "y": fire.y}
	if kind != "campfire":
		for b: Dictionary in s.buildings:
			if b.kind == "campfire" and distance(b, s.hero) < distance(fire, s.hero):
				fire = b
	var tree: Variant = find_work(s, "wood", fire) if kind in ["mill", "woodcutter_hut"] else null
	var origin := Vector2(tree.x, tree.y) if tree else Vector2(fire.x, fire.y)
	# Preserve search order for equally distant sites. Array.sort_custom is unstable.
	var by_distance := {}
	for point: Vector2i in plan.area:
		var d2 := int(origin.distance_squared_to(Vector2(point)))
		if not by_distance.has(d2):
			by_distance[d2] = []
		by_distance[d2].append(point)
	var distances := by_distance.keys()
	distances.sort()
	if kind == "campfire":
		distances.reverse()
	var blocked := {}
	var fallback := {}
	var best_wheat := 0
	var plan_wheat: bool = kind == "windmill" or (kind == "farm" and s.buildings.any(func(b): return b.kind == "windmill"))
	var prefer_magma := kind == "forge" and is_ashlands(s.map)
	for d2 in distances:
		for point: Vector2i in by_distance[d2]:
			var pos := {"x": point.x, "y": point.y}
			var issue := site_error(s, pos, kind, plan)
			if issue:
				if not blocked and issue == "Clear resources first":
					blocked = pos
				continue
			if plan_wheat:
				var count := _wheat_fit(s, pos, kind)
				if count == 4:
					return pos
				if count > best_wheat:
					best_wheat = count
					fallback = pos
			elif not prefer_magma or magma_forge(s.map, pos):
				return pos
			if not fallback:
				fallback = pos
	if fallback:
		return fallback
	return blocked if blocked else {"x": fire.x, "y": fire.y}


static func uproot_error(s: Dictionary, node: Dictionary) -> String:
	if not s.hearth:
		return "Light your hearth first"
	if Tech.FARMING not in s.tech:
		return "Research Farming"
	if node.get("kind") not in PLANTS or not node_present(node):
		return "Plant unavailable"
	if not current_resource(s.map, node):
		return "Plant unavailable"
	if distance(s.hero, node) > GATHER_REACH:
		return "Approach the plant"
	var person: Variant = worker(s, node)
	if person:
		return "Wait for delivery" if person.carrying else "Recall the worker first"
	return ""


static func uproot(s: Dictionary, node: Dictionary) -> String:
	var issue := uproot_error(s, node)
	if issue:
		return issue
	node.amount = 0
	node.erase("ripeAt")
	if node.kind == "bloom":
		# Dormant blooms otherwise return at the next fall of cinders.
		s.map.nodes = s.map.nodes.filter(func(n): return n.id != node.id)
		index_resources(s.map)
	if Tech.GREEN_THUMB in s.tech or random(s) < SAPLING_CHANCE:
		var saplings: Dictionary = s.hearth.get("saplings", {})
		saplings[node.kind] = saplings.get(node.kind, 0) + 1
		s.hearth.saplings = saplings
		post_news(s, PLANTS[node.kind].name, node.kind, 1)
		s.sounds.append("gather")
	else:
		announce(s, "No sapling", "back")
	return ""


static func start_growth(s: Dictionary, node: Dictionary) -> void:
	if node.kind != "bloom":
		node.ripeAt = ceili(s.elapsed) + PLANTS[node.kind].seconds


static func lose_harvest(s: Dictionary, node: Dictionary) -> void:
	node.amount = 0
	var person: Variant = worker(s, node)
	if person and not person.carrying:
		person.job = person.get("storage")
		person.work = 0.0
		person.erase("dig")


static func set_blooms(s: Dictionary, open: bool) -> void:
	for i in s.map.renewableIndices:
		var node: Dictionary = s.map.nodes[i]
		if node.kind != "bloom":
			continue
		if not open:
			lose_harvest(s, node)
		elif not worker(s, node):
			node.amount = PLANTS.bloom.food


static func plant(s: Dictionary, kind: String, pos: Dictionary, free_build := false) -> String:
	if not s.hearth:
		return "Light your hearth first"
	if Tech.FARMING not in s.tech:
		return "Research Farming"
	if kind not in PLANTS or not s.hearth.get("saplings", {}).get(kind, 0):
		return "No saplings left"
	if center(pos.x) != pos.x or center(pos.y) != pos.y:
		return "Choose a tile"
	var issue := site_error(s, pos, kind)
	if issue:
		return issue
	if not free_build:
		s.hearth.saplings[kind] -= 1
	var id := "n" + str(_index(s.map, pos.x, pos.y))
	# Replace any depleted resource on this tile, retaining one job ID per cell.
	s.map.nodes = s.map.nodes.filter(func(n): return n.id != id)
	var node := {"id": id, "kind": kind, "x": pos.x, "y": pos.y, "amount": 0}
	start_growth(s, node)
	s.map.nodes.append(node)
	index_resources(s.map)
	effect(s, "ring", pos, pos, "#c6f684")
	announce(s, PLANTS[kind].name + " planted", "build")
	return ""


static func ripen_plants(s: Dictionary) -> void:
	# Deadlines are whole seconds, including retries while a worker is returning.
	if floori(s.elapsed) == floori(s.elapsed - STEP):
		return
	var nodes: Array = s.map.nodes
	for i in s.map.renewableIndices:
		var node: Dictionary = nodes[i]
		if node.has("ripeAt") and s.elapsed >= node.ripeAt and not worker(s, node):
			node.amount = PLANTS[node.kind].food
			node.erase("ripeAt")


static func build_seconds(kind: String) -> int:
	if kind == "lighthouse":
		return 30
	if kind in FORTIFICATIONS:
		return 3 if kind in GATES else 2
	return 6 if kind == "farm" or (site_half_size(kind) < TILE and kind not in ["mill", "storage"]) else 10


static func build_cost(kind: String, free_build: bool) -> Dictionary:
	return {} if free_build else BUILDINGS[kind].cost


static func build_error(s: Dictionary, kind: String, free_build: bool) -> String:
	var issue := locked(s, kind)
	if not issue:
		issue = missing(s, build_cost(kind, free_build))
	if not issue and kind == "storage" and not free_build and idle(s).size() < 2:
		return "Need two idle settlers"
	return issue


static func build(s: Dictionary, kind: String, pos: Dictionary, free_build := false) -> String:
	if kind == "lighthouse":
		return "Restore the lighthouse at Beacon Point"
	if kind in PLANTS:
		return plant(s, kind, pos, free_build)
	if s.hearth and kind == "fire":
		return "Hearth already lit"
	if not s.hearth and kind != "fire":
		return "Light your hearth first"
	var issue := build_error(s, kind, free_build)
	if not issue:
		issue = site_error(s, pos, kind)
	if issue:
		return issue
	_pay(s, build_cost(kind, free_build))
	if kind == "fire":
		_finish_building(s, kind, pos)
		return ""
	return _start_site(s, kind, pos, free_build)


static func _start_site(s: Dictionary, kind: String, pos: Dictionary, free_build := false) -> String:
	var id := "site" + str(_index(s.map, pos.x, pos.y))
	var site := {"id": id, "kind": kind, "x": pos.x, "y": pos.y, "remaining": float(build_seconds(kind))}
	s.sites[id] = site
	_clear_stall(s, site)
	if free_build:
		_finish_building(s, kind, site)
		return ""

	if kind == "storage":
		site.cart = Depot.cart_at(site, s.hearth)
		Depot.staff(s, site)
		return ""

	staff_sites(s)
	if not worker(s, site):
		var reason := "Waiting for the next section" if waiting_for_bridge(s, site) else "Waiting for an idle settler"
		announce(s, BUILDINGS[kind].name + "  ·  " + reason, "")
	return ""


static func staff_sites(s: Dictionary) -> void:
	for site in s.sites.values():
		if site.has("paused") or worker(s, site):
			continue
		# A queued span can only be worked from a bank or a completed deck.
		if waiting_for_bridge(s, site):
			continue
		var builder: Variant = nearest(site, idle(s))
		if not builder:
			return
		builder.job = site.id
		builder.work = 0.0


static func resume_site(s: Dictionary, site: Dictionary) -> String:
	if not is_same(s.sites.get(site.id), site) or not site.has("paused"):
		return "Site unavailable"
	if site.kind == "storage":
		var issue := Depot.staff(s, site)
		if issue:
			return issue
	site.erase("paused")
	staff_sites(s)
	announce(s, BUILDINGS[site.kind].name + (" resumed" if worker(s, site) else "  ·  Waiting for an idle settler"))
	return ""


static func _construct(s: Dictionary, p: Dictionary, site: Dictionary, dt: float) -> void:
	var spot := {"x": site.x - 6, "y": site.y + 6}
	var facing := 1
	var corner := floori(5.0 * (1.0 - site.remaining / build_seconds(site.kind)))
	if site.kind in BRIDGES:
		var bank := _bridge_bank(s, site, p)
		if not bank:
			p.moving = false
			return
		# Work three pixels inside the edge of the bank.
		var reach := TILE / 2 - 3
		spot.x = bank.x + signf(site.x - bank.x) * reach
		spot.y = bank.y + signf(site.y - bank.y) * reach
		facing = -1 if site.x < spot.x else 1
	elif corner > 0:
		# Start at the boards, then work around the four corners of the frame.
		var base := site_rect(site)
		facing = -1 if corner <= 2 else 1
		# The posts sit four pixels inside the edge. The hammer reaches twelve.
		spot.x = base.get_center().x + facing * (base.size.x * 0.5 - 16)
		spot.y = site.y + 2
		if corner == 2 or corner == 3:
			spot.y = site.y + (15 if base.size.y > TILE else 9)

	if site.kind == "storage" and p.id != worker(s, site).id:
		spot.x = 2 * site.x - spot.x
		spot.y = 2 * site.y - spot.y
		facing = -facing
	var arrived := walk(s.map, p, spot, 46 * multiplier(s, Tech.BOOTS) * dt, 1)
	if arrived:
		p.facing = facing
	elif not p.work or site.kind in BRIDGES:
		return
	# Steps between joints count towards the build time, travel to the site does not.
	var work := dt * tool_speed(s)
	p.work += work
	site.remaining -= work
	if site.remaining <= 0.000001:
		_finish_building(s, site.kind, site)


static func _finish_building(s: Dictionary, kind: String, pos: Dictionary) -> void:
	if kind != "fire":
		var builder: Variant = worker(s, pos)
		if builder and kind != "storage":
			builder.job = null
			builder.work = 0.0
		s.sites.erase(pos.id)
	if kind in FORTIFICATIONS:
		# A breach must not renumber the buildings referenced by jobs and troop posts.
		var piece := {"kind": kind, "x": pos.x, "y": pos.y}
		if kind not in BRIDGES:
			piece.hp = BUILDINGS[kind].health
		s.map.structures[_index(s.map, pos.x, pos.y)] = piece
		routes_changed(s)
		effect(s, "ring", piece, piece, "#ffdc85", 0.6)
		announce(s, BUILDINGS[kind].name + " built", "build")
		return
	var b := {
		"id": "b" + str(s.buildings.size()), "kind": kind, "x": pos.x, "y": pos.y,
		"level": 1, "boost": 0.0, "cooldown": 0.0,
	}
	s.buildings.append(b)
	if kind == "farm":
		b.crop = "wheat"
	elif kind == "tavern":
		b.fare = []
		b.brew = ""
	elif kind == "quarry":
		b.amount = bonus(s, Tech.QUARRYING)
	elif kind == "woodcutter_hut":
		b.amount = 0
	elif kind == "storage":
		b.loads = []
		b.wait = 0.0
		for p in Depot.crew(s, pos):
			p.storage = b.id
			p.job = b.id
			p.work = 0.0
	effect(s, "ring", b, b, "#ffdc85", 0.6)
	if kind == "fire":
		s.hearth = b
		b.hp = FIRE_HEALTH
		b.maxHp = FIRE_HEALTH
		announce(s, "Hearth lit", "settle", 4)
	else:
		announce(s, BUILDINGS[kind].name + " built", "build")


static func hut_error(s: Dictionary, hut: Dictionary, boat: bool) -> String:
	if hut.get("kind") != "fishery" or not s.buildings.any(func(b): return is_same(b, hut)):
		return "Choose a Fisherman's Hut"
	if Tech.BOATBUILDING not in s.tech:
		return "Research Boatbuilding"
	if boat and hut.level < 2:
		return "Upgrade the hut first"
	if hut.get("boat", false):
		return "Boat already built"
	if not boat and hut.level == 2:
		return "Hut already upgraded"
	return missing(s, BOAT_COST if boat else HUT_UPGRADE)


static func improve_hut(s: Dictionary, hut: Dictionary, boat: bool) -> String:
	var issue := hut_error(s, hut, boat)
	if issue:
		return issue
	_pay(s, BOAT_COST if boat else HUT_UPGRADE)
	if boat:
		hut.boat = true
	else:
		hut.level = 2
	effect(s, "ring", hut, hut, "#8de9ef", 0.6)
	announce(s, "Boat built" if boat else "Hut upgraded", "build")
	return ""


static func post_error(s: Dictionary, post: Dictionary) -> String:
	if post.get("kind") not in POST_SLOTS or not s.buildings.any(func(b): return is_same(b, post)):
		return "Choose a completed post"
	if distance(s.hero, post) > 37:
		return "Approach the " + BUILDINGS[post.kind].name
	return ""


static func cart_delivered(s: Dictionary) -> bool:
	var cart: Dictionary = s.map.get("carts", {}).get("cart", {})
	return cart and cart.amount == 0 and not cart.has("trail")


static func perch_available(s: Dictionary) -> bool:
	return cart_delivered(s) and not s.buildings.any(func(b): return b.kind in ARCHER_TOWERS and b.level == 2)


static func perch_error(s: Dictionary, tower: Dictionary) -> String:
	if tower.get("kind") not in ARCHER_TOWERS:
		return "Choose a Watchtower or Stone Tower"
	var issue := post_error(s, tower)
	if issue:
		return issue
	return "" if perch_available(s) else "Need the mason's plans"


static func add_perch(s: Dictionary, tower: Dictionary) -> String:
	var issue := perch_error(s, tower)
	if issue:
		return issue
	tower.level = 2
	effect(s, "ring", tower, tower, Cart.LOADS.cart.color, 0.6)
	announce(s, "Second perch built", "build")
	return ""


static func training_site(s: Dictionary, kind: String) -> Dictionary:
	var building: String = UNITS[kind].building
	for b in s.buildings:
		if b.kind == building:
			return b
	return {}


static func chapel(s: Dictionary) -> Dictionary:
	return training_site(s, "priest")


static func prepare_priest(p: Dictionary, level: int) -> void:
	p.mana = UNITS.priest.mana
	p.autocast = {}
	for i in level:
		p.autocast[CHAPEL_LEVELS[i].spell.id] = true


static func chapel_upgrade_error(s: Dictionary) -> String:
	var church := chapel(s)
	if not church:
		return "Build a Chapel first"
	if church.level >= CHAPEL_LEVELS.size():
		return "Chapel fully upgraded"
	return missing(s, CHAPEL_LEVELS[church.level].cost)


static func upgrade_chapel(s: Dictionary) -> String:
	var issue := chapel_upgrade_error(s)
	if issue:
		return issue
	var church := chapel(s)
	var upgrade: Dictionary = CHAPEL_LEVELS[church.level]
	_pay(s, upgrade.cost)
	church.level += 1
	for p in s.people:
		if p.kind == "priest":
			p.autocast[upgrade.spell.id] = true
	effect(s, "ring", church, church, upgrade.spell.color, 0.6)
	announce(s, "Chapel level %d  ·  %s learned" % [church.level, upgrade.spell.id.capitalize()], "build")
	return ""


static func toggle_autocast(s: Dictionary, priest: Dictionary, spell: String) -> String:
	if priest.get("kind") != "priest" or not s.people.any(func(p): return is_same(p, priest)):
		return "Priest unavailable"
	if not priest.autocast.has(spell):
		return "Spell unavailable"
	priest.autocast[spell] = not priest.autocast[spell]
	return ""


static func candidates(s: Dictionary, target: Variant) -> Array:
	if not target:
		return idle(s)
	return Depot.local_workers(s, target) + idle(s)


static func assign(s: Dictionary, target: Dictionary, person_id: int = 0, dig := false) -> String:
	if not s.hearth:
		return "Light your hearth first"
	if dig and (target.kind != "ashroot" or distance(s.hero, target) > GATHER_REACH):
		return "Approach a ripe Ashroot"
	if target.has("remaining"):
		return "Still under construction"
	if target.kind == "crab":
		return "Post an archer at a Hunter's Hut"
	if target.kind in WILDLIFE:
		return "Idle settlers fetch game automatically"
	if target.kind in POST_SLOTS:
		return "Post a troop here"
	if target.kind in PLANTS and not current_resource(s.map, target):
		return "Plant unavailable"
	if target.kind in SALVAGE:
		if not current_resource(s.map, target):
			return "Salvage unavailable"
		if not target.amount and not worker(s, target):
			return "Wait for the next gale"
	if target.kind == "fishery" and not s.buildings.any(func(b): return is_same(b, target)):
		return "Choose a Fisherman's Hut"
	if target.kind in ["mill", "woodcutter_hut"]:
		return "Assign a worker to a tree"
	if target.kind == "windmill":
		return "Assign a farmer to nearby wheat"
	if target.kind == "tavern":
		return "Grow rye at a plantation"
	if target.kind == "quarry" and not s.buildings.any(func(b): return is_same(b, target)):
		return "Choose a Quarry"
	if target.kind == "cart":
		return Cart.dispatch(s, target, person_id)
	if target.kind == "storage":
		return "Assign a worker to a nearby resource"
	if worker(s, target):
		return "Already staffed"
	if target.has("ripeAt"):
		return "Still growing"
	if target.get("amount", 1) == 0:
		return "Depleted"
	var p := {}
	for person in candidates(s, target):
		if not person_id or person.id == person_id:
			p = person
			break
	if not p:
		return "Settler unavailable" if person_id else "No idle settlers"
	p.job = target.id
	p.work = 0.0
	if dig:
		p.dig = true
	s.sounds.append("confirm")
	return ""


static func release(s: Dictionary, p: Dictionary) -> String:
	if s.sites.has(p.job):
		if p.has("storage"):
			Depot.pause_site(s, s.sites[p.job])
		else:
			s.sites[p.job].paused = true
			p.job = null
			p.work = 0.0
		announce(s, "Construction paused  ·  Resume at the site")
		return ""
	if p.job in Cart.LOADS:
		var cart: Dictionary = s.map.carts[p.job]
		if cart.id in Cart.OUTBOUND:
			Cart.disband(s, cart)
			return ""
		if cart.has("trail"):
			return "Wait for delivery"
		Cart.disband(s, cart)
		announce(s, "Cart crew recalled")
		return ""
	if p.carrying:
		return "Wait for delivery"
	if p.has("storage"):
		var depot := Depot.station(s, p)
		if depot.has("cart") and Depot.crew(s, depot).size() == 2:
			return "Wait for the cart to return"
		if p.job != p.storage:
			p.job = p.storage
			p.work = 0.0
			p.erase("dig")
			announce(s, p.name + " returned to Storage")
			return ""
		p.erase("storage")
	p.erase("dig")
	if p.has("voyage"):
		p.recall = true
		p.work = 0.0
		announce(s, p.name + " is rowing back")
		return ""
	p.erase("bank")
	p.erase("spot")
	if p.kind == "priest":
		p.erase("mana")
		p.erase("autocast")
		p.erase("prayerSlot")
	if p.kind != "settler":
		p.kind = "settler"
		p.erase("post")
		p.erase("veteran")
		p.hp = ceilf(SETTLER_HEALTH * float(p.hp) / p.maxHp)
		p.maxHp = SETTLER_HEALTH
		update_rally(s)
	p.job = null
	p.work = 0.0
	announce(s, p.name + " is free")
	return ""


static func trained_count(s: Dictionary, kind: String) -> int:
	var count := 0
	for p in s.people:
		if p.kind == kind and p.hp > 0 and not p.has("veteran"):
			count += 1
	return count


static func troop_limit(s: Dictionary, kind: String) -> int:
	var base: int = UNITS[kind].limit
	if kind == "priest":
		return base + chapel(s).get("level", 1) - 1
	return base + bonus(s, Tech.DRILL, "slots")


static func training_error(s: Dictionary, kind: String, person_id: int = 0) -> String:
	if kind not in TROOPS:
		return "Choose a troop to train"
	var site := training_site(s, kind)
	var building: String = BUILDINGS[UNITS[kind].building].name
	if not site:
		var article := "an" if kind == "archer" else "a"
		return "Build %s %s first" % [article, building]
	if trained_count(s, kind) >= troop_limit(s, kind):
		if kind == "priest" and site.level < CHAPEL_LEVELS.size():
			return "Upgrade the Chapel for more priests"
		if kind != "priest" and Tech.DRILL not in s.tech:
			return "Research Drill for more %ss" % kind
		return building + " full"
	if not idle_person(s, person_id):
		return "Settler unavailable" if person_id else "No idle settlers"
	return missing(s, UNITS[kind].cost)


static func train(s: Dictionary, kind: String, person_id: int = 0) -> String:
	var issue := training_error(s, kind, person_id)
	if issue:
		return issue
	var p := idle_person(s, person_id)
	var def: Dictionary = UNITS[kind]
	_pay(s, def.cost)
	_equip(p, kind)
	if kind == "priest":
		prepare_priest(p, chapel(s).level)
	announce(s, p.name + " trained as " + def.name, "train")
	return ""


static func _equip(p: Dictionary, kind: String) -> void:
	p.kind = kind
	p.hp = UNITS[kind].health
	p.maxHp = p.hp


static func sacrifice(s: Dictionary) -> String:
	if s.sacrificed:
		return "Night Spire already unlocked"
	if not s.hearth or distance(s.hero, s.altar) > 48:
		return "Approach the Old Altar"
	var available := idle(s)
	if not available or s.people.size() < 2:
		return "Need a spare idle settler"
	var p: Dictionary = available.front()
	s.people.erase(p)
	s.sacrificed = true
	s.losses += 1
	effect(s, "ring", s.altar, s.altar, "#eab9ff", 1)
	announce(s, p.name + " is gone. Night Spire unlocked.", "altar", 5)
	return ""


static func tech_data(s: Dictionary, id: int) -> Dictionary:
	var node: Dictionary = Tech.NODES[id]
	if is_ashlands(s.map) and id in Tech.ASHLANDS:
		return node.merged(Tech.ASHLANDS[id], true)
	return node if node.has("name") else hero_data(s).tech[id]


static func prerequisites(s: Dictionary, id: int) -> String:
	var needed: Array[String] = []
	for parent: int in Tech.NODES[id].needs:
		if parent not in s.tech:
			needed.append(tech_data(s, parent).name)
	return "Requires " + " and ".join(needed) if needed else ""


static func tech_error(s: Dictionary, id: int) -> String:
	if not s.hearth:
		return "Light your hearth first"
	if id not in Tech.NODES:
		return "Unknown research"
	if id in s.tech:
		return "Learned"
	var issue := prerequisites(s, id)
	if issue:
		return issue
	if id == Tech.QUARRYING and "mountain" not in s.map.tiles:
		return "No mountains in this valley"
	if s.hearth.has("research"):
		return "Researching " + tech_data(s, s.hearth.research.id).name
	return missing(s, tech_data(s, id).cost)


static func research(s: Dictionary, id: int) -> String:
	var issue := tech_error(s, id)
	if issue:
		return issue
	_pay(s, tech_data(s, id).cost)
	s.hearth.research = {"id": id, "remaining": float(Tech.NODES[id].seconds)}
	return ""


static func unlock_all_research(s: Dictionary) -> void:
	s.hearth.erase("research")
	# Retry keeps the first arrival.techCount entries in their original order.
	for id: int in Tech.NODES:
		if id not in s.tech:
			s.tech.append(id)


static func advance_research(s: Dictionary) -> void:
	if not s.hearth.has("research"):
		return
	var project: Dictionary = s.hearth.research
	project.remaining -= STEP
	if project.remaining > 0.000001:
		return
	s.tech.append(project.id)
	s.hearth.erase("research")
	announce(s, tech_data(s, project.id).name + " learned", "research")


static func repair_amount(s: Dictionary) -> int:
	return 70 + bonus(s, Tech.MASONRY)


static func repair(s: Dictionary) -> String:
	if s.hearth.hp == s.hearth.maxHp:
		return "Hearth at full health"
	var issue := missing(s, REPAIR)
	if issue:
		return issue
	_pay(s, REPAIR)
	heal(s.hearth, repair_amount(s))
	announce(s, "Hearth mended", "build")
	return ""


static func _resolve_visit(s: Dictionary, visitor: Dictionary) -> void:
	s.visitors.erase(visitor)
	if visitor.has("hunter") or visitor.has("brotherId"):
		s.erase("visitorsLeaveAt")
		return
	s.visitorsResolved += 1
	if not s.visitors:
		s.erase("visitorsLeaveAt")
		s.nextVisitor = s.elapsed + CYCLE * (1.0 + random(s))


static func enlist_error(s: Dictionary, visitor: Dictionary) -> String:
	if visitor.has("brotherId") or visitor not in s.visitors or not visitor.waiting or visitor.role not in ["guard", "archer"]:
		return "No veteran waiting"
	if free_beds(s) <= 0:
		return "Build a cottage first"
	return missing(s, ENLIST_COST)


static func _veteran(p: Dictionary, role: String) -> void:
	_equip(p, role)
	p.veteran = true


static func enlist(s: Dictionary, visitor: Dictionary) -> String:
	var issue := enlist_error(s, visitor)
	if issue:
		return issue
	_pay(s, ENLIST_COST)
	var p := add_settler(s, visitor, visitor.id)
	_veteran(p, visitor.role)
	announce(s, p.name + " enlisted  ·  " + UNITS[p.kind].name, "train")
	_resolve_visit(s, visitor)
	return ""


static func welcome(s: Dictionary, visitor: Dictionary, accept: bool) -> String:
	if visitor.has("brotherId") or visitor not in s.visitors or not visitor.waiting:
		return "No traveler waiting"
	if visitor.role in ["bard", "merchant"] and accept:
		return "The %s is only visiting" % visitor.role
	if accept:
		if free_beds(s) <= 0:
			return "Build a cottage first"
		var p := add_settler(s, visitor, visitor.id)
		announce(s, p.name + " joined", "arrival")
	elif visitor.has("hunter"):
		s.watchOwed = {"id": visitor.id, "due": s.elapsed + WATCH_DELAY}
		announce(s, "%s tests the binding. “I’ll come back with a sound bow.”" % settler_name(visitor.id), "back", 5)
	elif visitor.role == "merchant":
		announce(s, "The merchant folds the awning", "back")
	else:
		announce(s, "The bard packs up the lute" if visitor.role == "bard" else "The traveler heads into the wilds", "back")
	_resolve_visit(s, visitor)
	return ""


static func watch_error(s: Dictionary, visitor: Dictionary, choice: String, pupil := {}) -> String:
	if not visitor.has("brotherId") or s.visitors.size() != 1 or not is_same(s.visitors[0], visitor) or not visitor.waiting:
		return "No watch owed"
	match choice:
		"take_both":
			if free_beds(s) < 2:
				return "Need 2 free beds · %d free" % free_beds(s)
			return missing(s, HOUSEHOLD_COST)
		"teach":
			if not pupil:
				return "Need an idle settler"
			if not is_same(idle_person(s, pupil.get("id", -1)), pupil) or not pupil.hp:
				return "Settler unavailable"
			return missing(s, TEACH_COST)
		"release_debt":
			return ""
	return "Unknown offer"


static func settle_watch(s: Dictionary, visitor: Dictionary, choice: String, pupil := {}) -> String:
	var issue := watch_error(s, visitor, choice, pupil)
	if issue:
		return issue
	var name := settler_name(visitor.id)
	match choice:
		"take_both":
			_pay(s, HOUSEHOLD_COST)
			var hunter := add_settler(s, visitor, visitor.id)
			_veteran(hunter, "archer")
			var brother := add_settler(s, visitor, visitor.brotherId)
			announce(s, "%s takes the watch · %s joins as a %s" % [name, brother.name, trade_name(brother).to_lower()], "train", 5)
		"teach":
			_pay(s, TEACH_COST)
			_veteran(pupil, "archer")
			effect(s, "ring", pupil, pupil, "#ffda80")
			announce(s, "%s leaves the bow · %s is a veteran archer" % [name, pupil.name], "train", 5)
		"release_debt":
			announce(s, "%s shoulders both bows. “May your watch be quiet.”" % name, "back", 5)
	_resolve_visit(s, visitor)
	return ""


static func _stall(s: Dictionary, inn: Dictionary) -> int:
	# Check the awning like a building, but never reserve the ground.
	for i in range(FIRST_STALL, VISITOR_SPOTS.size()):
		var spot: Vector2i = VISITOR_SPOTS[i]
		var pos := {"x": inn.x + spot.x, "y": inn.y + spot.y}
		if not site_error(s, pos, "tavern"):
			return i
	return -1


static func _clear_stall(s: Dictionary, site: Dictionary) -> void:
	for guest in s.visitors:
		if guest.role != "merchant":
			continue
		var inn := Tavern.find(s)
		var spot: Vector2i = VISITOR_SPOTS[guest.variant]
		var stall := {"x": inn.x + spot.x, "y": inn.y + spot.y}
		if not site_rect(site).intersects(site_rect(stall)):
			return
		var next := _stall(s, inn)
		if next < 0:
			_resolve_visit(s, guest)
			return
		guest.variant = next
		guest.waiting = false
		guest.cooldown = Tavern.UNFOLD
		return


static func barter_error(s: Dictionary, guest: Dictionary) -> String:
	if not s.visitors.any(func(v): return is_same(v, guest)) or not guest.waiting or guest.role != "merchant":
		return "No merchant waiting"
	if not Tavern.find(s) or not Tavern.valid_offer(guest):
		return "No trade available"
	return missing(s, {guest.give: Tavern.LOTS[guest.give]})


static func barter(s: Dictionary, guest: Dictionary) -> String:
	var issue := barter_error(s, guest)
	if issue:
		return issue
	s.stock[guest.give] -= Tavern.LOTS[guest.give]
	s.stock[guest.receive] += Tavern.LOTS[guest.receive]
	_resolve_visit(s, guest)
	announce(s, "Traded %s for %s" % [Tavern.lot(guest.give), Tavern.lot(guest.receive)], "gather")
	return ""


static func hire_bard(s: Dictionary, visitor: Dictionary) -> String:
	var inn := Tavern.find(s)
	if not inn or visitor not in s.visitors or not visitor.waiting or visitor.role != "bard":
		return "No bard waiting"
	var issue := missing(s, Tavern.SONG_COST)
	if issue:
		return issue
	_pay(s, Tavern.SONG_COST)
	# The song belongs to this visit. Waiting or reloading cannot reroll it.
	var draw := random_stream(hash([s.seed, visitor.id]))
	var roll: float = draw.call()
	inn.song = "chorus"
	if roll >= 0.6:
		inn.song = "brawl" if roll < 0.8 else "theft"
	inn.cooldown = Tavern.SONG_LENGTH
	_resolve_visit(s, visitor)
	var message := "The bard strikes up a tune"
	if s.visitors:
		s.visitorsLeaveAt += Tavern.EXTRA_STAY
		message += "  ·  Guests stay %ds longer" % Tavern.EXTRA_STAY
	announce(s, message, "arrival", 5)
	return ""


static func find_work(s: Dictionary, kind: String, origin: Dictionary = {}) -> Variant:
	return work_targets(s, [kind], origin)[kind]


static func work_targets(s: Dictionary, kinds: Array, origin: Dictionary = {}) -> Dictionary:
	var assigned := {}
	for person: Dictionary in s.people:
		if person.job:
			assigned[person.get("fishery", person.job)] = true
	var start: Dictionary = origin if origin else s.hearth
	var targets := {}
	var gather: Array[String] = []
	for kind: String in kinds:
		if kind not in BUILDINGS:
			gather.append(kind)
			continue
		var open := []
		for b: Dictionary in s.buildings:
			if b.kind == kind and b.get("amount", 1) and b.id not in assigned:
				open.append(b)
		targets[kind] = nearest(start, open)

	if not gather:
		return targets
	# Only a hit inside the inscribed circle rules out a closer site beyond the box.
	var area := Rect2(start.x, start.y, 0, 0).grow(LOCAL_WORK_RADIUS)
	var local := _work_resources(resources_in(s.map, area), gather, assigned)
	var missing: Array[String] = []
	for kind in gather:
		if kind not in SALVAGE:
			targets[kind] = nearest(start, local[kind], LOCAL_WORK_RADIUS)
		if not targets.get(kind):
			missing.append(kind)
	if missing:
		var all := _work_resources(s.map.nodes, missing, assigned)
		for kind in missing:
			targets[kind] = _salvage_target(s.map, start, all[kind]) if kind in SALVAGE else nearest(start, all[kind])
	return targets


static func _work_resources(nodes: Array, kinds: Array[String], assigned: Dictionary) -> Dictionary:
	var open := {}
	for kind in kinds:
		open[kind] = []
	for node: Dictionary in nodes:
		var kind: String = node.kind
		var forage := "forage" in open and kind in PLANTS
		if not forage and kind not in open:
			continue
		if not node.amount or node.id in assigned:
			continue
		if kind in open:
			open[kind].append(node)
		if forage:
			open.forage.append(node)
	return open


static func _salvage_target(map: Dictionary, start: Dictionary, open: Array) -> Variant:
	# The far tip of the strand can look closer across the water.
	var best: Variant = null
	var shortest := INF
	for site: Dictionary in open:
		var trip := _trip_length(map, start, site)
		if trip < shortest:
			shortest = trip
			best = site
	return best


static func fall_back(s: Dictionary, p: Dictionary, dt: float, origin: Dictionary) -> void:
	var angle: float = p.id * 2.4
	var patrol: bool = p.kind == "guard" and on_post_duty(s, p)
	if patrol:
		angle += floorf(s.elapsed / 3) * PI / 2
	var pos := {"x": origin.x + 30 * cos(angle), "y": origin.y + 30 * sin(angle)}
	if not land(s.map, pos.x, pos.y) or (patrol and not _clear(s.map, p, pos)):
		pos = origin
	walk(s.map, p, pos, 55 * dt, 7)


static func select_crop(s: Dictionary, plot: Dictionary, crop: String) -> String:
	if plot.get("kind") != "farm" or not s.buildings.any(func(b): return is_same(b, plot)):
		return "Choose a Plantation"
	if crop not in CROPS:
		return "Unknown crop"
	plot.crop = crop
	announce(s, "Plantation  ·  " + crop.capitalize())
	return ""


static func _shares_edge(a: Dictionary, b: Dictionary) -> bool:
	return (a.x == b.x and absf(a.y - b.y) == 2 * TILE) or (a.y == b.y and absf(a.x - b.x) == 2 * TILE)


static func windmill_for(s: Dictionary, plot: Dictionary) -> Dictionary:
	for b in s.buildings:
		if b.kind == "windmill" and _shares_edge(b, plot):
			return b
	return {}


static func windmill_plots(s: Dictionary, mill: Dictionary) -> Array:
	var plots := []
	for b in s.buildings:
		if b.kind != "farm" or b.get("crop", "wheat") != "wheat" or not _shares_edge(mill, b):
			continue
		# The first completed mill keeps the field. A preview only claims unserved wheat.
		var existing := windmill_for(s, b)
		if not existing or is_same(existing, mill):
			plots.append(b)
	return plots


static func windmill_pairs(s: Dictionary, mill: Dictionary, staffed := true, planned: Dictionary = {}) -> Array:
	var plots := windmill_plots(s, mill)
	if planned and planned not in plots:
		plots.append(planned)
	var row := []
	var column := []
	for plot in plots:
		if staffed and (not plot.has("id") or not worker(s, plot)):
			continue
		if plot.y == mill.y:
			row.append(plot)
		else:
			column.append(plot)
	if row.size() == 2 and column.size() == 2:
		return row + column
	if row.size() == 2:
		return row
	return column if column.size() == 2 else []


static func windmill_bonus(pairs: Array) -> int:
	if pairs.size() == 4:
		return FULL_WINDMILL_BONUS
	return WINDMILL_BONUS if pairs else 0


static func windmill_preview(s: Dictionary, site: Dictionary) -> Array:
	if site.kind == "windmill":
		return windmill_pairs(s, site, false)
	var mill := windmill_for(s, site)
	if not mill:
		return []
	var pairs := windmill_pairs(s, mill, false, site)
	return pairs if site in pairs else []


static func _wheat_fit(s: Dictionary, pos: Dictionary, kind: String) -> int:
	# Prefer a complete layout, then an opposite pair, then room to start one.
	var site := {"kind": kind, "x": pos.x, "y": pos.y}
	var matched := windmill_preview(s, site)
	if matched:
		return matched.size()
	if kind == "farm":
		return 1 if windmill_for(s, site) else 0
	return 1 if windmill_plots(s, site) else 0


static func windmill_active(s: Dictionary, mill: Dictionary) -> bool:
	return not windmill_pairs(s, mill).is_empty()


static func wheat_bonus(s: Dictionary, plot: Dictionary) -> int:
	var mill := windmill_for(s, plot)
	if not mill:
		return 0
	var pairs := windmill_pairs(s, mill)
	return windmill_bonus(pairs) if plot in pairs else 0


static func _growth_rate(s: Dictionary, plot: Dictionary) -> float:
	var growth := multiplier(s, Tech.IRRIGATION)
	if plot.crop == "wheat":
		growth *= 1.0 + wheat_bonus(s, plot) / 100.0
	if s.weather == "rain":
		growth *= RAIN_GROWTH
	return growth * (2.0 if plot.boost > 0 else 1.0)


static func harvest(s: Dictionary) -> float:
	var base := 3.0 + bonus(s, Tech.SOWING)
	return base * 1.5 if s.hero.kind == "warden" and Tech.TALENT in s.tech else base


static func food_balance(s: Dictionary) -> float:
	if not s.hearth:
		return 0.0
	# Catches vary, so combine the last meal interval's deliveries with current farm output.
	var balance: float = -s.people.size()
	var inn := Tavern.find(s)
	for plot: Dictionary in s.buildings:
		if plot.kind == "farm" and worker(s, plot):
			balance += MEAL * _growth_rate(s, plot) / HARVEST_TIME * harvest(s)
			if Tavern.will_brew(inn, plot):
				balance -= harvest(s)
				inn = {} # Only the first rye delivery fills the keg.
		elif plot.kind == "fishery":
			for catch_data: Dictionary in plot.get("catches", []):
				if s.elapsed - catch_data.time < MEAL:
					balance += catch_data.food
	return balance


static func _farm(s: Dictionary, p: Dictionary, plot: Dictionary, dt: float) -> void:
	if not walk(s.map, p, {"x": plot.x + 12, "y": plot.y + 10}, 48 * dt):
		return
	p.work += dt * _growth_rate(s, plot)
	if p.work < HARVEST_TIME:
		return
	p.work -= HARVEST_TIME
	var inn := Tavern.find(s)
	if Tavern.will_brew(inn, plot):
		inn.brew = "beer"
		effect(s, "ring", inn, inn, "#ffda80")
		announce(s, "Rye beer ready  ·  A bard will join the next party", "gather", 5)
		return
	Tavern.serve(inn, "cabbage" if plot.crop == "cabbage" else "farm")
	var yield_amount := harvest(s)
	s.stock.food += yield_amount
	post_news(s, RESOURCES.food.name, "food", yield_amount)
	s.sounds.append("gather")


static func _trip_length(map: Dictionary, start: Dictionary, end: Dictionary) -> float:
	if _clear(map, start, end):
		return distance(start, end)
	var route := _route(map, _index(map, start.x, start.y), _index(map, end.x, end.y))
	if not route:
		return INF
	return distance(start, route.back()) + (route.size() - 1) * TILE


static func timber_in_range(s: Dictionary, hut: Dictionary) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	var area := Rect2(Vector2(hut.x, hut.y), Vector2.ZERO).grow(WOODCUTTER_RADIUS)
	for node in resources_in(s.map, area):
		if node.kind == "wood" and node.amount and distance(hut, node) <= WOODCUTTER_RADIUS:
			trees.append(node)
	return trees


static func woodcutter_bonus(s: Dictionary, tree: Dictionary) -> int:
	for b in s.buildings:
		if b.kind == "woodcutter_hut" and distance(b, tree) <= WOODCUTTER_RADIUS:
			return WOODCUTTER_BONUS
	return 0


static func accepts_delivery(kind: String, cargo: String) -> bool:
	return kind == "campfire" or (cargo == "wood" and kind in ["mill", "woodcutter_hut"])


static func delivery_destination(s: Dictionary, start: Dictionary, cargo: String) -> Dictionary:
	var best: Dictionary = s.hearth
	var shortest := INF
	for b in s.buildings:
		if not accepts_delivery(b.kind, cargo):
			continue
		if shortest == INF:
			shortest = _trip_length(s.map, start, s.hearth)
		if distance(start, b) >= shortest:
			continue
		var trip := _trip_length(s.map, start, b)
		if trip < shortest:
			shortest = trip
			best = b
	return best


static func _choose_dropoff(s: Dictionary, p: Dictionary) -> void:
	if p.has("storage"):
		return
	var destination := delivery_destination(s, p, p.carrying)
	if not is_same(destination, s.hearth):
		p.dropoff = s.buildings.find(destination)


static func _handle_full_hut(s: Dictionary, p: Dictionary, hut: Dictionary, dt: float) -> bool:
	var loads := hut_loads(s, hut)
	if loads.size() < storage_capacity(s):
		return false

	# Settlers walking to a pickup are still idle. A load in transit will free a slot on arrival.
	if not hunting_safe(s) or idle_person(s) or loads.any(func(cargo: Dictionary) -> bool: return worker(s, cargo) != null):
		fall_back(s, p, dt, hut)
		return true

	var cargo: Dictionary = loads[0]
	var pickup := {"id": cargo.id, "x": hut.x, "y": hut.y}
	fetch_cargo(s, p, pickup, "food", cargo.food, dt)
	if p.carrying:
		if hut.kind == "fishery":
			p.fishery = hut.id
			p.erase("bank")
		_choose_dropoff(s, p)
	return true


# Whole numbers mark contact after the initial windup.
static func tool_swing(resource: String, work: float) -> float:
	return work / (AXE_INTERVAL if resource == "wood" else 1.5) - 0.6


static func _tool_strike(s: Dictionary, p: Dictionary, node: Dictionary, previous: float, duration: float) -> void:
	var swing := floori(tool_swing(node.kind, p.work))
	if swing == floori(tool_swing(node.kind, previous)):
		return
	var nearby := distance(s.hero, p) <= 12 * TILE
	if nearby:
		s.sounds.append("chop" if node.kind == "wood" else "mine")
	if node.kind != "wood" or node.has("felledAt"):
		return

	var halfway := floori(tool_swing(node.kind, duration * 0.5))
	if swing >= halfway:
		node.felledAt = s.elapsed
		# Older saves and tools researched mid-job can already be past the felling strike.
		p.work -= (swing - halfway) * AXE_INTERVAL
		if nearby:
			s.sounds.append("tree-fall")


static func _haul(s: Dictionary, p: Dictionary, node: Dictionary, dt: float) -> void:
	if p.carrying:
		var speed := 50.0 if p.carrying == "relic" and trade(p) == "relic" else 35.0
		speed *= multiplier(s, Tech.PACKS)
		var destination: Dictionary = s.buildings[p.dropoff] if p.has("dropoff") else s.hearth
		if p.has("storage"):
			destination = Depot.station(s, p)
		if not walk(s.map, p, destination, speed * dt, 19):
			return
		p.erase("dropoff")
		if destination.kind == "mill":
			# Small loads earn the mill bonus over multiple deliveries.
			var extra: int = destination.get("offcuts", 0) + p.load * bonus(s, Tech.MILLING)
			p.load += floori(extra / 100.0)
			destination.offcuts = extra % 100
		if destination.kind == "storage":
			destination.loads.append({"kind": p.carrying, "amount": p.load})
			destination.wait = 0.0
		elif destination.kind == "woodcutter_hut":
			destination.amount += p.load
		else:
			s.stock[p.carrying] += p.load
			if node.kind != "fishery" and node.kind not in WILDLIFE:
				post_news(s, RESOURCES[p.carrying].name, p.carrying, p.load)
		if p.carrying == "food" and destination.kind != "storage":
			Tavern.serve(Tavern.find(s), node.kind)
		s.sounds.append("research" if p.carrying == "relic" else "gather")
		if destination.kind != "storage":
			effect(s, "ring", p, p, "#ffda80")
		if node.kind == "fishery":
			Fishing.delivered(s, p, node)
		elif node.kind in WILDLIFE:
			s.wildlife.erase(node.id)
			p.job = null
			post_news(s, Tavern.DISHES[node.kind], "food", p.load)
		elif node.kind == "woodcutter_hut" or not node.amount:
			p.job = p.get("storage")
			p.erase("dig")
			if node.kind == "quarry" and not p.has("storage"):
				announce(s, "Quarry exhausted  ·  " + p.name + " is free")
		p.carrying = null
		p.load = 0
		return
	var approach := 46 * multiplier(s, Tech.BOOTS)
	if not walk(s.map, p, node, approach * dt, HAUL_REACH):
		return
	var resource: String = "stone" if node.kind == "quarry" else node.kind
	var previous: float = p.work
	var uses_tool := resource in ["wood", "stone"]
	var rate := multiplier(s, Tech.TOOLCRAFT) * tool_speed(s) if uses_tool else 1.0
	if resource == "wood":
		rate *= 1.0 + woodcutter_bonus(s, node) / 100.0
	p.work += dt * rate

	var duration: float = Tech.NODES[Tech.TOOLS].gather if Tech.TOOLS in s.tech else 2.3
	if resource in GATHER_SCALE:
		duration *= GATHER_SCALE[resource]
	var standing := resource == "wood" and not node.has("felledAt")
	if standing or p.work + 0.000001 < duration:
		if uses_tool:
			_tool_strike(s, p, node, previous, duration)
		return

	p.work = 0.0
	p.carrying = cargo_kind(resource)
	p.load = mini(node.amount, load_limit(p, resource))
	node.amount -= p.load
	_choose_dropoff(s, p)
	if p.has("dig"):
		p.load = ROOT_FOOD
	elif not node.amount and node.kind in PLANTS:
		start_growth(s, node)


static func feed_and_work(s: Dictionary, p: Dictionary, dt: float, trips: Dictionary = {}) -> void:
	if not s.hearth:
		fall_back(s, p, dt, s.hero)
		return
	p.hunger += dt
	if p.hunger >= MEAL and s.stock.food >= 1:
		s.stock.food -= 1
		p.hunger -= MEAL
		heal(p, 8 + bonus(s, Tech.STEW))
	elif p.hunger >= MEAL * 2:
		p.hp = 0
	if not p.hp or p.kind != "settler":
		return
	if not p.job:
		if not trips.has(p.id):
			fall_back(s, p, dt, s.hearth)
			return
		var pickup: Dictionary = trips[p.id]
		if pickup.get("kind") == "woodcutter_hut":
			# Go straight to the hearth. The nearest timber drop-off is this hut.
			fetch_cargo(s, p, pickup, "wood", mini(pickup.amount, TIMBER_BUNDLE), dt)
			if p.carrying:
				pickup.amount -= p.load
		else:
			fetch_cargo(s, p, pickup, "food", pickup.get("food", Hunting.yield_food(s)), dt)
			if p.carrying:
				_choose_dropoff(s, p)
		return
	var target: Dictionary = employed_at(s, p)
	if p.has("storage"):
		var depot := Depot.station(s, p)
		if depot.has("cart"):
			return
		if target.kind == "storage" and not target.has("remaining"):
			Depot.stand_by(s, depot, p, dt)
			return
		if target.kind != "storage" and not Depot.can_collect(s, depot, p):
			p.moving = false
			return
	if s.sites.has(p.job):
		_construct(s, p, target, dt)
	elif target.kind == "farm":
		_farm(s, p, target, dt)
	elif target.kind == "fishery" and p.job == target.id:
		if not _handle_full_hut(s, p, target, dt):
			Fishing.work(s, p, target, dt)
	elif target.kind != "cart":
		_haul(s, p, target, dt)


static func send_error(s: Dictionary, depot: Dictionary) -> String:
	var team := Depot.crew(s, depot)
	if team.size() < 2:
		return "Staff Storage first"
	if depot.has("cart"):
		return "Cart on the road"
	if not depot.loads:
		return "Storage is empty"
	if team.any(func(p): return p.job != depot.id):
		return "Finish gathering first"
	return ""


static func send_storage(s: Dictionary, depot: Dictionary) -> String:
	var issue := send_error(s, depot)
	if issue:
		return issue
	Depot.dispatch(s, depot, delivery_destination(s, depot, "cart"))
	return ""


static func advance_storage(s: Dictionary, depot: Dictionary, dt: float) -> void:
	if depot.has("paused"):
		return
	var team := Depot.crew(s, depot)
	if team.size() != 2 or not team[0].hp or not team[1].hp:
		return
	if depot.has("cart"):
		Depot.move_cart(s, depot, team, dt, tool_speed(s))
		return
	if depot.has("remaining") or not depot.loads:
		return
	if team[0].job == depot.id and team[1].job == depot.id:
		depot.wait += dt
	else:
		depot.wait = 0.0
	if depot.loads.size() >= Depot.LOADS or depot.wait >= Depot.IDLE_WAIT:
		var fire := delivery_destination(s, depot, "cart")
		Depot.dispatch(s, depot, fire)


static func return_cargo(s: Dictionary, p: Dictionary) -> void:
	if not p.carrying:
		return
	if p.kind == "archer":
		Hunting.drop_kill(s, p)
		return
	var node: Dictionary = employed_at(s, p)
	if node.kind == "bloom" and not bloom_time(s):
		return
	if node.has("amount"):
		node.amount += PLANTS.ashroot.food if p.has("dig") else p.load
		node.erase("ripeAt")
