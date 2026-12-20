extends "res://sim/state.gd"

const FOOD = 4
const HUT_RADIUS = 13 * TILE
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


static func _route_goal(s: Dictionary, deer: Dictionary) -> Dictionary:
	# Look along clear stretches of pasture. Favor continuing the previous heading.
	var best := {}
	var score := -INF
	var start := Vector2(deer.x, deer.y)
	var origin := _index(s.map, start.x, start.y)
	var nearby := []
	for b: Dictionary in s.buildings:
		if distance(b, deer) < 9 * TILE:
			nearby.append(b)
	var heading: float = deer.heading + (random(deer) - 0.5) * 0.7
	for i in 8:
		var angle := heading + i * TAU / 8
		var direction := Vector2.from_angle(angle)
		var forward := 2.5 * cos(angle - deer.heading)
		var length := 3 + floori(random(deer) * 5)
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
			if s.map.tiles[cell] == "meadow":
				value += 2.5
			if value > score:
				score = value
				best = {"x": point.x, "y": point.y}
	return best


static func _roam(s: Dictionary, deer: Dictionary) -> void:
	if deer.has("fleeing"):
		if not walk(s.map, deer, s.hearth, 72 * STEP, 64 + (deer.variant % 2) * 52, s):
			return
		deer.erase("fleeing")
		deer.graze = 0.0
	if not deer.has("goal"):
		deer.graze = maxf(0, deer.graze - STEP)
		if deer.graze:
			return
		var goal := _route_goal(s, deer)
		if not goal:
			deer.rest = 2.0
			deer.graze = deer.rest
			return
		deer.goal = goal
		deer.heading = atan2(goal.y - deer.y, goal.x - deer.x)
		if absf(goal.x - deer.x) > TILE / 2.0:
			deer.facing = -1 if goal.x < deer.x else 1

	var delta := Vector2(deer.goal.x - deer.x, deer.goal.y - deer.y)
	var offset := delta.limit_length(STRIDE)
	var cell := _index(s.map, deer.x + offset.x, deer.y + offset.y)
	var start := Vector2(deer.x, deer.y)
	if pasture(s, cell) and not _building_ahead(s.buildings, start + offset, start):
		deer.x += offset.x
		deer.y += offset.y
		if delta.length_squared() > STRIDE * STRIDE:
			deer.moving = true
			return

	deer.moving = false
	deer.erase("goal")
	deer.rest = 5.0 + random(deer) * 6.0
	if s.map.tiles[_index(s.map, deer.x, deer.y)] == "meadow":
		deer.rest += 4.0
	deer.graze = deer.rest


static func update(s: Dictionary, safe: bool) -> Dictionary:
	var trips := {}
	var free: Array = []
	for deer: Dictionary in s.deer.values():
		if deer.hp:
			_roam(s, deer)
			continue
		if deer.hit > HIT_FLASH and deer.hit - STEP <= HIT_FLASH and not s.messageTime:
			announce(s, "Deer down  ·  Idle settlers will bring it home", "")
		deer.hit = maxf(0, deer.hit - STEP)
		if not safe or worker(s, deer):
			continue
		# Until pickup, a player order can take any idle settler off the trip.
		if not trips:
			free = idle(s)
		var p: Variant = nearest(deer, free)
		if p:
			trips[p.id] = deer
			free.erase(p)
	return trips


static func fetch(s: Dictionary, p: Dictionary, deer: Dictionary, dt: float) -> void:
	if not walk(s.map, p, deer, 46 * multiplier(s, Tech.BOOTS) * dt, 12):
		return
	p.job = deer.id
	p.carrying = "food"
	p.load = FOOD
