extends "res://sim/state.gd"

const FOOD = 4
const HUT_RADIUS = 13 * TILE
const LIZARD_FOOD = 5
const SPEED = 16.0
const STRIDE = SPEED * STEP
const CLEARANCE = 29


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
			if not pasture(s, cell) or (nearby and _building_ahead(nearby, point, from)):
				break
			# A diagonal step can clip a blocked corner between two open cells.
			var change := absi(cell - previous)
			if change > 1 and change != s.map.cols:
				var dx := 1 if direction.x > 0 else -1
				if not pasture(s, previous + dx) or not pasture(s, cell - dx):
					break
			previous = cell
			from = point
			if step < 2:
				continue
			var value := step + forward
			if preferred_habitat(s.map, cell):
				value += 6.0 if animal.kind == "lizard" else 2.5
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
	if pasture(s, cell) and not _building_ahead(s.buildings, start + offset, start):
		animal.x += offset.x
		animal.y += offset.y
		if delta.length_squared() > stride * stride:
			animal.moving = true
			return

	animal.moving = false
	animal.erase("goal")
	animal.rest = 5.0 + random(animal) * 6.0
	if preferred_habitat(s.map, _index(s.map, animal.x, animal.y)):
		animal.rest += 4.0
	animal.graze = animal.rest


static func update(s: Dictionary, safe: bool) -> Dictionary:
	var trips := {}
	var free: Array = []
	for animal: Dictionary in s.wildlife.values():
		if animal.hp:
			_roam(s, animal)
			continue
		if animal.hit > HIT_FLASH and animal.hit - STEP <= HIT_FLASH and not s.messageTime:
			var prey := "Ash lizard" if animal.kind == "lizard" else "Deer"
			announce(s, prey + " down  ·  Idle settlers will bring it home", "")
		animal.hit = maxf(0, animal.hit - STEP)
		if not safe or worker(s, animal):
			continue
		# Until pickup, a player order can take any idle settler off the trip.
		if not trips:
			free = idle(s)
		var p: Variant = nearest(animal, free)
		if p:
			trips[p.id] = animal
			free.erase(p)
	return trips


static func yield_food(s: Dictionary) -> int:
	if not is_ashlands(s.map):
		return FOOD
	return Tech.ASHLANDS[Tech.SMOKING].food if Tech.SMOKING in s.tech else LIZARD_FOOD


static func fetch(s: Dictionary, p: Dictionary, animal: Dictionary, dt: float) -> void:
	if not walk(s.map, p, animal, 46 * multiplier(s, Tech.BOOTS) * dt, 12):
		return
	p.job = animal.id
	p.carrying = "food"
	p.load = yield_food(s)
