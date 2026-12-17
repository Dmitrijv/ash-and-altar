extends "res://sim/data.gd"


static func _length(x: float, y: float) -> float:
	# Match Math.hypot's scaling before comparing equal-distance candidates.
	var scale := maxf(absf(x), absf(y))
	if not scale:
		return 0.0
	x /= scale
	y /= scale
	return scale * sqrt(x * x + y * y)


static func distance(a: Dictionary, b: Dictionary) -> float:
	return _length(a.x - b.x, a.y - b.y)


static func nearest(origin: Dictionary, list: Array, radius: float = INF) -> Variant:
	var target: Variant = null
	var x: float = origin.x
	var y: float = origin.y
	for item: Dictionary in list:
		var dx: float = x - item.x
		if absf(dx) > radius:
			continue
		var dy: float = y - item.y
		if absf(dy) > radius:
			continue
		var d := _length(dx, dy)
		if d <= radius and item.get("hp", 1) != 0:
			radius = d
			target = item
	return target


static func _index(map: Dictionary, x: float, y: float) -> int:
	var col := floori(x / TILE)
	var row := floori(y / TILE)
	if col < 0 or col >= map.cols or row < 0 or row >= map.rows:
		return -1
	return row * map.cols + col


static func land(map: Dictionary, x: float, y: float) -> bool:
	var i := _index(map, x, y)
	return i >= 0 and walkable(map.tiles[i])


static func center(value: float) -> float:
	return floori(value / TILE) * TILE + TILE * 0.5


static func slide(map: Dictionary, a: Dictionary, dx: float, dy: float) -> void:
	if absf(dx) > 0.01:
		a.facing = 1 if dx > 0 else -1
	var x: float = a.x
	var y: float = a.y
	if land(map, x + dx, y):
		a.x += dx
	if land(map, a.x, y + dy):
		a.y += dy
	a.moving = x != a.x or y != a.y


static func _clear(map: Dictionary, a: Dictionary, b: Dictionary) -> bool:
	var steps := ceilf(distance(a, b) / 5.0)
	var x: float = a.x
	var y: float = a.y
	var dx: float = b.x - x
	var dy: float = b.y - y
	var cols: int = map.cols
	var rows: int = map.rows
	var tiles: Array = map.tiles
	var last := -1
	for i: int in range(1, int(steps)):
		var col := floori((x + dx * i / steps) / TILE)
		var row := floori((y + dy * i / steps) / TILE)
		if col < 0 or col >= cols or row < 0 or row >= rows:
			return false
		var cell := row * cols + col
		if cell != last and not walkable(tiles[cell]):
			return false
		last = cell
	return true


static func landmark_site(map: Dictionary, origin: Dictionary, accepts: Callable, rotation: int = 0, toward := Vector2.ZERO) -> Dictionary:
	var cols: int = map.cols
	var occupied := {}
	for node in map.nodes:
		occupied[node.id] = true
	var start := _index(map, origin.x, origin.y)
	var queue := [start]
	var seen := PackedByteArray()
	seen.resize(map.tiles.size())
	seen[start] = 1
	# Rotate equal-length choices without consuming a raid or weather roll.
	var offsets := [-1, 1, -cols, cols]
	var first := posmod(rotation, 4)
	offsets = offsets.slice(first) + offsets.slice(0, first)
	var best := {}
	var score := -INF
	var depth := 0
	var next_layer := 1
	var limit: int = map.tiles.size()
	var i := 0
	while i < queue.size():
		if i == next_layer:
			depth += 1
			next_layer = queue.size()
			if depth > limit:
				break
		var here: int = queue[i]
		i += 1
		var x := (here % cols + 0.5) * TILE
		var y := (floori(here / float(cols)) + 0.5) * TILE
		if not occupied.has("n" + str(here)) and accepts.call(x, y):
			if toward == Vector2.ZERO:
				return {"x": x, "y": y}
			# Allow a few more steps for a better direction without stranding a carrier.
			if not best:
				limit = depth + 5
			var bearing := Vector2(x - origin.x, y - origin.y).normalized()
			var value := toward.dot(bearing) - 0.015 * depth
			if value > score:
				score = value
				best = {"x": x, "y": y}
		for offset: int in offsets:
			var next := here + offset
			if next < 0 or next >= seen.size() or seen[next] or not walkable(map.tiles[next]):
				continue
			if absi(here % cols - next % cols) <= 1:
				seen[next] = 1
				queue.append(next)
	return best


static func cell_center(map: Dictionary, cell: int) -> Dictionary:
	return {"x": (cell % map.cols + 0.5) * TILE, "y": (floori(cell / float(map.cols)) + 0.5) * TILE}


static func neighbors(map: Dictionary, cell: int) -> Array[int]:
	var result: Array[int] = []
	for next: int in [cell - 1, cell + 1, cell - map.cols, cell + map.cols]:
		if next >= 0 and next < map.tiles.size() and absi(next % map.cols - cell % map.cols) <= 1:
			result.append(next)
	return result


static func near_shore(map: Dictionary, cell: int) -> bool:
	for next in neighbors(map, cell):
		if walkable(map.tiles[next]):
			return true
	return false


static func _paths(map: Dictionary, start: int, end := -1, water := false,
		distances := PackedInt32Array()) -> PackedInt32Array:
	var cols: int = map.cols
	var tiles: Array = map.tiles
	var queue: Array[int] = [start]
	var parent := PackedInt32Array()
	parent.resize(tiles.size())
	parent.fill(-1)
	parent[start] = start
	var i := 0
	while i < queue.size():
		var here: int = queue[i]
		i += 1
		if here == end:
			break
		for next: int in [here - 1, here + 1, here - cols, here + cols]:
			if next < 0 or next >= parent.size():
				continue
			if parent[next] != -1:
				continue
			var passable: bool = tiles[next] == "water" if water else walkable(tiles[next])
			if not passable:
				continue
			if absi(here % cols - next % cols) > 1:
				continue
			parent[next] = here
			if distances:
				distances[next] = distances[here] + 1
			queue.append(next)

	return parent


static func _route(map: Dictionary, start: int, end: int) -> Array:
	if start < 0 or end < 0:
		return []
	var parent := _paths(map, start, end)
	var path: Array = []
	if parent[end] < 0:
		return path
	var i := end
	while i != start:
		path.append(cell_center(map, i))
		i = parent[i]
	return path


static func _hearth_paths(s: Dictionary) -> Dictionary:
	# Terrain and the hearth are fixed for the lifetime of a settlement.
	if not s.has("raidPaths"):
		var home := _index(s.map, s.hearth.x, s.hearth.y)
		var distances := PackedInt32Array()
		distances.resize(s.map.tiles.size())
		distances.fill(-1)
		distances[home] = 0
		var parents := _paths(s.map, home, -1, false, distances)
		s.raidPaths = {"parents": parents, "distances": distances}
	return s.raidPaths


static func _prepare_march(s: Dictionary, positions: Array) -> void:
	# Check one line per warning tick. Walking still decides the actual target
	# and handles any unchecked ranks after a late reroute or reload.
	var paths := _hearth_paths(s)
	if not is_same(paths.get("formation"), positions):
		paths.formation = positions
		paths.checked = 0
		paths.lines = {}
	if paths.checked < positions.size():
		var p: Dictionary = positions[paths.checked]
		var cell := _index(s.map, p.x, p.y)
		paths.lines[cell] = {"x": p.x, "y": p.y, "direct": _clear(s.map, p, s.hearth)}
		paths.checked += 1


static func _direct(map: Dictionary, a: Dictionary, goal: Dictionary, raid: Dictionary) -> bool:
	if raid.has("raidPaths") and is_same(goal, raid.hearth) and raid.raidPaths.has("lines"):
		var line: Variant = raid.raidPaths.lines.get(_index(map, a.x, a.y))
		if line and line.x == a.x and line.y == a.y:
			return line.direct
	return _clear(map, a, goal)


static func _hearth_route(map: Dictionary, cell: int, distances: PackedInt32Array) -> Array:
	# Walk downhill in the attacker's search order. Reversing the hearth's
	# parent chain would choose different paths on equal-length detours.
	if cell < 0 or distances[cell] < 0:
		return []
	var path := []
	var cols: int = map.cols
	for step: int in range(distances[cell] - 1, -1, -1):
		if cell % cols > 0 and distances[cell - 1] == step:
			cell -= 1
		elif cell % cols < cols - 1 and distances[cell + 1] == step:
			cell += 1
		elif cell >= cols and distances[cell - cols] == step:
			cell -= cols
		else:
			cell += cols
		path.append(cell_center(map, cell))
	path.reverse()
	return path


static func walk(map: Dictionary, a: Dictionary, goal: Dictionary, stride: float, reach: float = 4,
		raid: Dictionary = {}) -> bool:
	if distance(a, goal) <= reach:
		a.moving = false
		return true
	if not land(map, goal.x, goal.y):
		return false
	var end := _index(map, goal.x, goal.y)
	var stuck: bool = a.get("stuck", false)
	if a.get("dest", -1) != end or stuck:
		a.dest = end
		if not stuck and _direct(map, a, goal, raid):
			a.path = []
		elif raid and is_same(goal, raid.hearth) and map.has("generator"):
			a.path = _hearth_route(map, _index(map, a.x, a.y), _hearth_paths(raid).distances)
		else:
			a.path = _route(map, _index(map, a.x, a.y), end)
	var path: Array = a.path
	if path and distance(a, path.back()) <= stride:
		path.pop_back()
	var next: Dictionary = path.back() if path else goal
	var d := distance(a, next)
	var scale := stride / d if d > stride else 1.0
	slide(map, a, (next.x - a.x) * scale, (next.y - a.y) * scale)
	a.stuck = not a.moving
	return false
