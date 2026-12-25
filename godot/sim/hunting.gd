extends "res://sim/state.gd"

const FOOD = 4
const NIGHT_RADIUS = 13 * TILE
const DAY_RADIUS = 3 * NIGHT_RADIUS
const SPOT_RADIUS = 10 * TILE
const LIZARD_FOOD = 5
const CRAB_FOOD = 12
const SPEED = 16.0
const STRIDE = SPEED * STEP
const CLEARANCE = 29
const HABITAT_BONUS = {"beaver": 8.0, "puffin": 8.0, "lizard": 6.0}


static func hut_radius(s: Dictionary) -> int:
	return NIGHT_RADIUS if night(s) else DAY_RADIUS


static func _search_goal(s: Dictionary, hunter: Dictionary, hut: Dictionary) -> Dictionary:
	var draw := random_stream(hash([s.seed, hut.id, roundi(s.elapsed / STEP)]))
	var goal := {"x": hut.x, "y": hut.y}
	var local: String = REGIONAL_GAME[s.map.get("biome", "valley")]
	for attempt in 12:
		var direction := Vector2.from_angle(draw.call() * TAU)
		var offset: Vector2 = direction * (1.0 + draw.call()) * SPOT_RADIUS
		var cell := _index(s.map, hunter.x + offset.x, hunter.y + offset.y)
		if not pasture(s, cell):
			continue
		var point := cell_center(s.map, cell)
		if distance(hut, point) > DAY_RADIUS or not _clear(s.map, hunter, point):
			continue
		goal = point
		if preferred_habitat(s.map, cell) or preferred_habitat(s.map, cell, local):
			break
	return goal


static func search(s: Dictionary, hunter: Dictionary, hut: Dictionary, dt: float) -> void:
	if not hut.has("search"):
		hut.search = _search_goal(s, hunter, hut)
	if walk(s.map, hunter, hut.search, 55 * dt):
		hut.erase("search")


static func _building_ahead(buildings: Array, point: Vector2, start: Vector2) -> bool:
	for b: Dictionary in buildings:
		if absf(b.x - point.x) >= CLEARANCE + TILE or absf(b.y - point.y) >= CLEARANCE + TILE:
			continue
		var base := Vector2(b.x, b.y)
		var closest := Geometry2D.get_closest_point_to_segment(base, start, point)
		var gap := closest.distance_squared_to(base)
		if gap < CLEARANCE * CLEARANCE and gap < start.distance_squared_to(base):
			return true
	return false


static func _route_goal(s: Dictionary, animal: Dictionary) -> Dictionary:
	# Look along clear stretches of pasture. Favor continuing the previous heading.
	var best := {}
	var score := -INF
	var start := Vector2(animal.x, animal.y)
	var origin := _index(s.map, start.x, start.y)
	var nearby := []
	for b: Dictionary in s.buildings:
		if distance(b, animal) < 9 * TILE:
			nearby.append(b)
	var heading: float = animal.heading + (random(animal) - 0.5) * 0.7
	for i in 8:
		var angle := heading + i * TAU / 8
		var direction := Vector2.from_angle(angle)
		var forward := 2.5 * cos(angle - animal.heading)
		var length := 3 + floori(random(animal) * 5)
		var previous := origin
		var from := start
		for step in range(1, length + 1):
			var point := start + direction * (step * TILE)
			var cell := _index(s.map, point.x, point.y)
			if not pasture(s, cell, animal.kind) or (nearby and _building_ahead(nearby, point, from)):
				break
			# A diagonal step can clip a blocked corner between two open cells.
			var change := absi(cell - previous)
			if change > 1 and change != s.map.cols:
				var dx := 1 if direction.x > 0 else -1
				if not pasture(s, previous + dx, animal.kind) or not pasture(s, cell - dx, animal.kind):
					break
			previous = cell
			from = point
			if step < 2:
				continue
			var value := step + forward
			if preferred_habitat(s.map, cell, animal.kind):
				value += HABITAT_BONUS.get(animal.kind, 2.5)
			if value > score:
				score = value
				best = {"x": point.x, "y": point.y}
	return best


static func _roam(s: Dictionary, animal: Dictionary) -> void:
	if animal.has("fleeing"):
		if not walk(s.map, animal, s.hearth, 72 * STEP, 64 + (animal.variant % 2) * 52, s):
			return
		animal.erase("fleeing")
		animal.graze = 0.0
	if not animal.has("goal"):
		animal.graze = maxf(0, animal.graze - STEP)
		if animal.graze:
			return
		var goal := _route_goal(s, animal)
		if not goal:
			animal.rest = 2.0
			animal.graze = animal.rest
			return
		animal.goal = goal
		animal.heading = atan2(goal.y - animal.y, goal.x - animal.x)
		if absf(goal.x - animal.x) > TILE / 2.0:
			animal.facing = -1 if goal.x < animal.x else 1

	var delta := Vector2(animal.goal.x - animal.x, animal.goal.y - animal.y)
	var stride := STRIDE * 2 if animal.kind == "lizard" else STRIDE
	var offset := delta.limit_length(stride)
	var cell := _index(s.map, animal.x + offset.x, animal.y + offset.y)
	var start := Vector2(animal.x, animal.y)
	if pasture(s, cell, animal.kind) and not _building_ahead(s.buildings, start + offset, start):
		animal.x += offset.x
		animal.y += offset.y
		if delta.length_squared() > stride * stride:
			animal.moving = true
			return

	animal.moving = false
	animal.erase("goal")
	animal.rest = 5.0 + random(animal) * 6.0
	if preferred_habitat(s.map, _index(s.map, animal.x, animal.y), animal.kind):
		animal.rest += 4.0
	animal.graze = animal.rest


static func needs_hunter(animal: Dictionary) -> bool:
	return (animal.has("hut") or animal.kind == "crab") and not animal.has("food")


static func update(s: Dictionary, safe: bool) -> Array:
	var pickups := []
	for animal: Dictionary in s.wildlife.values():
		if animal.hp:
			_roam(s, animal)
			continue
		if animal.kind != "crab" and animal.hit > HIT_FLASH and animal.hit - STEP <= HIT_FLASH:
			var prey := "Ash lizard" if animal.kind == "lizard" else String(animal.kind).capitalize()
			var trip := "Hunter returning to the hut" if needs_hunter(animal) else "Idle settlers will bring it home"
			announce(s, prey + " down  ·  " + trip, "")
		animal.hit = maxf(0, animal.hit - STEP)
		if safe and not needs_hunter(animal) and not worker(s, animal):
			pickups.append(animal)
	return pickups


static func yield_food(s: Dictionary, kind := "") -> int:
	if kind == "crab":
		return Tech.ASHLANDS[Tech.SMOKING].crab if Tech.SMOKING in s.tech else CRAB_FOOD
	if not is_ashlands(s.map):
		return FOOD
	return Tech.ASHLANDS[Tech.SMOKING].food if Tech.SMOKING in s.tech else LIZARD_FOOD


static func drop_kill(s: Dictionary, hunter: Dictionary, hut: Dictionary = {}) -> void:
	var animal: Dictionary = s.wildlife[hunter.job]
	# Interrupted deliveries stay on the rack. Only unprocessed kills drop in the field.
	if not animal.has("food"):
		var spot := hut if hut else hunter
		animal.x = spot.x
		animal.y = spot.y
		if hut:
			animal.food = hunter.load
	hunter.erase("dropoff")
	hunter.job = null
	hunter.carrying = null
	hunter.load = 0


static func retrieve(s: Dictionary, hunter: Dictionary, hut: Dictionary, dt: float) -> bool:
	if hunter.carrying:
		if walk(s.map, hunter, hut, 35 * multiplier(s, Tech.PACKS) * dt, 12):
			drop_kill(s, hunter, hut)
		return true

	var catch_site := {}
	var nearest_crab := float(DAY_RADIUS)
	for animal: Dictionary in s.wildlife.values():
		if animal.has("food"):
			continue
		if animal.get("hut") == hut.id:
			catch_site = animal
			break
		if animal.kind != "crab" or animal.has("hut"):
			continue
		var gap := distance(hut, animal)
		if gap <= nearest_crab:
			catch_site = animal
			nearest_crab = gap
	if not catch_site:
		return false
	catch_site.hut = hut.id
	if catch_site.hit <= HIT_FLASH:
		fetch_cargo(s, hunter, catch_site, "food", yield_food(s, catch_site.kind), dt)
	return true
