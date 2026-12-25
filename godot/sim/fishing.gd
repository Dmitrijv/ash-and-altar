extends "res://sim/state.gd"

const BANK_RADIUS = 4
const ROW_SPEED = 56.0
const SNAP_PAUSE = 0.75


static func landing(map: Dictionary, hut: Dictionary) -> Dictionary:
	var origin := _index(map, hut.x, hut.y)
	if origin < 0:
		return {}
	var banks := neighbors(map, origin)
	# Check the hut first so existing boats keep their original berth on reload.
	banks.push_front(origin)
	for bank in banks:
		if not walkable(map.tiles[bank]):
			continue
		for spot in neighbors(map, bank):
			if map.tiles[spot] == "water":
				return {"bank": bank, "spot": spot}
	return {}


static func berth(map: Dictionary, hut: Dictionary) -> int:
	return landing(map, hut).get("spot", -1)


static func update_schools(s: Dictionary) -> void:
	var map: Dictionary = s.map
	var count: int = map.schoolPools.size()
	# Let the opening schools settle for one cast.
	if not count or s.elapsed < CAST_TIME:
		return

	# Keep the old average turnover without a valley-wide refresh.
	var interval := SCHOOL_INTERVAL / count
	var turn := floori(s.elapsed / interval)
	if turn == floori((s.elapsed - STEP) / interval):
		return

	var draw := school_stream(map, turn)
	var pool: PackedInt32Array = map.schoolPools[floori(draw.call() * count)]
	var next: int = pool[floori(draw.call() * pool.size())]
	var previous := -1
	for cell: int in map.schools:
		if cell in pool:
			previous = cell
			break

	if previous >= 0:
		if previous == next or school_reserved(s, previous):
			return
		map.schools.erase(previous)
	map.schools.append(next)
	map.schoolChange = {"from": previous, "to": next, "at": s.elapsed, "interval": interval}


static func school_reserved(s: Dictionary, spot: int) -> bool:
	for person in s.people:
		if person.get("spot") == spot:
			return true
	return false


static func _shore(s: Dictionary, p: Dictionary, hut: Dictionary, dock: Dictionary, lake: PackedInt32Array) -> void:
	var banks := []
	var schools := []
	var salmon := []
	var run := Riverlands.salmon_run(s)
	var occupied := {}
	for b in s.buildings:
		occupied[_index(s.map, b.x, b.y)] = true
		if b.kind == "mill":
			occupied[_index(s.map, b.x + TILE, b.y)] = true
	for y in range(-BANK_RADIUS, BANK_RADIUS + 1):
		for x in range(-BANK_RADIUS, BANK_RADIUS + 1):
			if x * x + y * y > BANK_RADIUS * BANK_RADIUS or (not x and not y):
				continue
			var pos := {"x": hut.x + x * TILE, "y": hut.y + y * TILE}
			if not land(s.map, pos.x, pos.y) or not _clear(s.map, hut, pos):
				continue
			var bank := _index(s.map, pos.x, pos.y)
			var resource: int = s.map.nodeByCell[bank]
			if occupied.has(bank) or s.map.structures.has(bank) or (resource >= 0 and node_present(s.map.nodes[resource])):
				continue
			for spot in neighbors(s.map, bank):
				if lake[spot] < 0:
					continue
				var choice := {"bank": bank, "spot": spot}
				if spot in run and not school_reserved(s, spot):
					salmon.append(choice)
				elif bank == p.get("bank"):
					continue
				elif spot in s.map.schools and not school_reserved(s, spot):
					schools.append(choice)
				else:
					banks.append(choice)
	if not salmon and dock.spot in run and not school_reserved(s, dock.spot):
		p.merge(dock, true)
		return
	var choices: Array = schools if schools else banks
	if salmon:
		choices = salmon
	if not choices:
		choices.append(dock)
	p.merge(choices[floori(random(s) * choices.size())], true)


static func _boat_target(s: Dictionary, p: Dictionary, lake: PackedInt32Array, spots: Array) -> int:
	var best := INF
	var target := -1
	for cell: int in spots:
		if lake[cell] < 0 or school_reserved(s, cell):
			continue
		var distance_to := distance(p, cell_center(s.map, cell))
		var score := distance_to + (6 * TILE if near_shore(s.map, cell) else 0)
		if score < best:
			best = score
			target = cell
	return target


static func _launch(s: Dictionary, p: Dictionary, dock: int, lake: PackedInt32Array) -> void:
	var run := Riverlands.salmon_run(s)
	var target := _boat_target(s, p, lake, Array(run)) if run else -1
	if target < 0:
		target = _boat_target(s, p, lake, s.map.schools)
	if target < 0:
		var open := []
		for cell in lake.size():
			if lake[cell] >= 0 and distance(p, cell_center(s.map, cell)) <= TILE * 7:
				open.append(cell)
		target = open[floori(random(s) * open.size())]
	# Stop one tile short of the school and cast into it. Retrace the route home.
	p.spot = target
	p.voyage = []
	var step := target
	while step != dock:
		step = lake[step]
		p.voyage.append(step)
	if not p.voyage:
		p.voyage.append(dock)
	p.leg = p.voyage.size() - 1
	p.erase("bank")
	p.erase("dest")
	p.erase("path")
	var start := cell_center(s.map, dock)
	p.x = start.x
	p.y = start.y


static func _row(map: Dictionary, p: Dictionary, hut: Dictionary, dt: float) -> bool:
	if p.has("brokenRod") and p.cooldown > 0:
		return false
	var goal := cell_center(map, p.voyage[p.leg])
	var delta := Vector2(goal.x - p.x, goal.y - p.y)
	var move := delta.limit_length(ROW_SPEED * dt)
	p.moving = not delta.is_zero_approx()
	if move.x:
		p.facing = -1 if move.x < 0 else 1
	if delta.length() > ROW_SPEED * dt:
		p.x += move.x
		p.y += move.y
		return false
	p.x = goal.x
	p.y = goal.y
	if p.carrying or p.has("recall") or p.has("brokenRod"):
		p.leg += 1
		if p.leg == p.voyage.size():
			p.x = hut.x
			p.y = hut.y
			p.erase("voyage")
			p.erase("leg")
			p.erase("spot")
			p.erase("brokenRod")
			if p.erase("recall"):
				p.job = null
		return false
	if p.leg > 0:
		p.leg -= 1
		return false
	p.moving = false
	return true


static func catch_id(hut: Dictionary, slot: int) -> String:
	return hut.id + "_fish" + str(slot)


static func add_pickups(s: Dictionary, pickups: Array) -> void:
	for hut: Dictionary in s.buildings:
		if not hut.has("fish"):
			continue
		for cargo: Dictionary in hut.fish.values():
			if not worker(s, cargo):
				pickups.append({"id": cargo.id, "food": cargo.food, "x": hut.x, "y": hut.y})


static func _unload(s: Dictionary, p: Dictionary, hut: Dictionary) -> void:
	if not hut.has("fish"):
		hut.fish = {}
	for slot in storage_capacity(s):
		var id := catch_id(hut, slot)
		if hut.fish.has(id):
			continue
		var cargo := {"id": id, "food": p.load}
		if p.erase("driftwood"):
			cargo.driftwood = true
		hut.fish[id] = cargo
		p.carrying = null
		p.load = 0
		return


static func work(s: Dictionary, p: Dictionary, hut: Dictionary, dt: float) -> void:
	if p.carrying and not p.has("voyage"):
		if walk(s.map, p, hut, 35 * multiplier(s, Tech.PACKS) * dt, 12):
			_unload(s, p, hut)
		return
	var speed := 46 * multiplier(s, Tech.BOOTS)
	if not p.has("spot"):
		var boat: bool = hut.get("boat", false)
		if boat and not walk(s.map, p, hut, speed * dt):
			return
		var dock := landing(s.map, hut)
		var lake := _paths(s.map, dock.spot, -1, true)
		if boat:
			_launch(s, p, dock.spot, lake)
		else:
			_shore(s, p, hut, dock, lake)
	if p.has("voyage"):
		if not _row(s.map, p, hut, dt):
			return
	else:
		var bank := cell_center(s.map, p.bank)
		if bank.x == hut.x and bank.y == hut.y:
			var edge := cell_center(s.map, p.spot)
			bank.x = lerpf(bank.x, edge.x, 0.4)
			bank.y = lerpf(bank.y, edge.y, 0.4)
		if not walk(s.map, p, bank, speed * dt, 1):
			return
	var spot := cell_center(s.map, p.spot)
	p.facing = -1 if spot.x < p.x else 1
	p.work += dt * (2.0 if s.weather == "snow" and is_frostmere(s.map) else 1.0)
	if p.work < CAST_TIME:
		return
	p.work = 0.0
	var salmon: bool = p.spot in Riverlands.salmon_run(s)
	var school: bool = p.spot in s.map.schools
	if school and not salmon:
		s.map.schools.erase(p.spot)
		if p.spot in s.map.finCells and random(s) < BIG_FISH_ESCAPE:
			p.brokenRod = true
			p.cooldown = SNAP_PAUSE
			effect(s, "ring", spot, spot, "#c6fffa", 0.6)
			announce(s, "Rod snapped  ·  Rowing back for a new one", "")
			return
	if not p.has("voyage"):
		p.erase("spot")
	if not salmon and not school and random(s) >= CATCH_CHANCE:
		effect(s, "ring", spot, spot, "#93c6d9")
		return
	p.carrying = "food"
	if salmon:
		p.load = SALMON_FOOD
		effect(s, "catch", spot, p, "#ff9655", 0.5)
		return
	p.load = SCHOOL_FOOD if school else CATCH_FOOD
	if school and random(s) < SCHOOL_BONUS_CHANCE:
		p.driftwood = true
	effect(s, "catch", spot, p, "#ffd782" if school else "#97ffe4", 0.5)


static func delivered(s: Dictionary, p: Dictionary, hut: Dictionary) -> void:
	var cargo: Dictionary = hut.fish[p.job]
	hut.fish.erase(p.job)
	p.job = p.get("fishery")
	p.erase("fishery")
	# The food trend counts actual deliveries over the last meal interval.
	var recent: Array = hut.get("catches", [])
	hut.catches = recent.filter(func(item): return s.elapsed - item.time < MEAL)
	hut.catches.append({"food": p.load, "time": s.elapsed})
	if cargo.has("driftwood"):
		s.stock.wood += 2
		announce(s, "Driftwood in the catch  ·  +%d food  ·  +2 timber" % p.load, "")
	else:
		post_news(s, "Salmon" if p.load == SALMON_FOOD else "Fish", "food", p.load)
