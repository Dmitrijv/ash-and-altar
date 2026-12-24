extends "res://sim/data.gd"

const AMOUNTS = {"wood": 10, "stone": 8, "relic": 1}
const COLS := VALLEY_SIZE.x
const ROWS := VALLEY_SIZE.y

var _start_x: int
var _start_y: int
var _stream: Dictionary
var _tiles: Array = []
var _resources: Array = []
var _height := PackedFloat32Array()
var _moisture := PackedFloat32Array()


func _pick(n: int) -> int:
	return floori(random(_stream) * n)


func _position(p: Vector2i) -> Dictionary:
	return {"x": p.x * TILE + TILE / 2.0, "y": p.y * TILE + TILE / 2.0}


func _perlin(seed: int, frequency: float) -> FastNoiseLite:
	var field := FastNoiseLite.new()
	field.noise_type = FastNoiseLite.TYPE_PERLIN
	field.seed = seed
	field.frequency = frequency
	field.fractal_type = FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves = 3
	field.fractal_gain = 0.45
	# Keep the same starting landscape when expanding the map in each direction.
	field.offset = Vector3(_pick(2048) - WORLD_OFFSET.x, _pick(2048) - WORLD_OFFSET.y, 0)
	return field


func _landscape(seed: int) -> void:
	var elevation := _perlin(seed, 0.038)
	var moisture := _perlin(seed ^ 7351, 0.056)
	_height.resize(_tiles.size())
	_moisture.resize(_tiles.size())
	for y in ROWS:
		for x in COLS:
			var i := y * COLS + x
			var home := Vector2(x - _start_x, y - _start_y).length()
			var edge := mini(mini(x, COLS - x - 1), mini(y, ROWS - y - 1))
			_height[i] = elevation.get_noise_2d(x, y) * smoothstep(7, 13, home) * smoothstep(1, 4, edge)
			_moisture[i] = moisture.get_noise_2d(x, y)
			_classify(i)
	_fill_pockets()


func _classify(i: int) -> void:
	if _height[i] < -0.23:
		_tiles[i] = "water"
	elif _height[i] > 0.245:
		_tiles[i] = "mountain"
	elif _moisture[i] < -0.07 and _height[i] < 0.12:
		_tiles[i] = "meadow"


# A diagonal gap is not a route. Fill isolated pockets before placing jobs.
func _fill_pockets() -> void:
	var first := _start_y * COLS + _start_x
	var seen := PackedByteArray()
	seen.resize(_tiles.size())
	seen[first] = 1
	var queue: Array[int] = [first]
	var head := 0
	while head < queue.size():
		var here := queue[head]
		head += 1
		for next: int in [here - 1, here + 1, here - COLS, here + COLS]:
			if next < 0 or next >= seen.size() or seen[next] or absi(here % COLS - next % COLS) > 1:
				continue
			if walkable(_tiles[next]):
				seen[next] = 1
				queue.append(next)
	for i in seen.size():
		if not seen[i] and walkable(_tiles[i]):
			_tiles[i] = "mountain" if _height[i] > 0 else "water"


func _place(x: int, y: int, kind: String) -> void:
	if x < 0 or y < 0 or x >= COLS or y >= ROWS:
		return
	if (x - _start_x) ** 2 + (y - _start_y) ** 2 < 20:
		return
	var i := y * COLS + x
	if not walkable(_tiles[i]) or _resources[i]:
		return
	if kind == "wood":
		for dx in range(-1, 2):
			# Preserve the reference's linear indexing at the side edges.
			var behind := i - COLS + dx
			if behind >= 0 and _resources[behind] and _resources[behind].kind != "wood":
				return
			behind -= COLS
			if behind >= 0 and _resources[behind] and _resources[behind].kind == "relic":
				return
	_resources[i] = {
		"id": "n" + str(i), "x": TILE * x + TILE * 0.5, "y": TILE * y + TILE * 0.5,
		"kind": kind, "amount": PLANTS[kind].food if kind in PLANTS else AMOUNTS[kind],
	}


func _patch(cx: int, cy: int, w: int, h: int, kind: String) -> void:
	_place(cx, cy, kind)
	var slope := 0.0
	if kind != "wood":
		slope = -0.5 if _pick(2) else 0.5
	for dy in range(-h, h + 1):
		for dx in range(-w, w + 1):
			var d := (dx / float(w)) ** 2 + (dy / float(h)) ** 2
			if random(_stream) < 0.82 - 0.57 * d:
				# JS rounds negative halves toward zero.
				_place(cx + dx, cy + dy + floori(dx * slope + 0.5), kind)


func _starting_supplies() -> void:
	var side := -1 if _pick(2) else 1
	var west := "stone" if _pick(2) else "berries"
	var east := "berries" if west == "stone" else "stone"
	_place(_start_x + side * 7, _start_y + (_pick(5) - 2 if side < 0 else _pick(3)), "relic")
	_patch(_start_x - 5, _start_y - 1 + _pick(3), 1, 1, west)
	_patch(_start_x + 5, _start_y - 1 + _pick(3), 1, 1, east)
	_patch(_start_x + 4 + _pick(2), _start_y + 4 + _pick(2), 2, 1, west)
	_patch(_start_x - 4, _start_y + 4 + _pick(2), 2, 1, east)
	_patch(_start_x - 7 + _pick(4), _start_y - 5 - _pick(2), 4, 3, "wood")
	_patch(_start_x + _pick(4), _start_y - 6 - _pick(2), 3, 2, "wood")
	_patch(_start_x - 8 + _pick(3), _start_y + 5 + _pick(3), 3, 3, "wood")
	_patch(_start_x + 7 + _pick(3), _start_y + 6 + _pick(2), 4, 3, "wood")
	_patch(_start_x + 11, _start_y - 1 + _pick(3), 2, 3, "wood")


func _wilds() -> void:
	# Stone follows the foothills. Foraging favors open meadow.
	for attempt in 420 * AREA_SCALE:
		var x := _pick(COLS)
		var y := _pick(ROWS)
		var i := y * COLS + x
		if not walkable(_tiles[i]) or (absi(x - _start_x) < 14 and absi(y - _start_y) < 10):
			continue
		if attempt < 22 * AREA_SCALE:
			_place(x, y, "relic")
		elif _height[i] > 0.09:
			_patch(x, y, 1 + _pick(2), 1, "stone")
		elif _tiles[i] == "meadow" and _pick(2):
			_patch(x, y, 1 + _pick(2), 1, "berries")

	for y in ROWS:
		for x in COLS:
			var i := y * COLS + x
			if _tiles[i] != "grass" or (absi(x - _start_x) < 10 and absi(y - _start_y) < 7):
				continue
			if random(_stream) < 0.85 * smoothstep(0.01, 0.24, _moisture[i]):
				_place(x, y, "wood")


func _prepare(seed: int) -> void:
	_stream = {"rng": seed & 0xffffffff}
	_tiles.resize(COLS * ROWS)
	_tiles.fill("grass")
	_resources.resize(_tiles.size())
	_resources.fill(null)


func generate(seed: int) -> Dictionary:
	_prepare(seed)
	_start_x = floori(START.x / float(TILE))
	_start_y = floori(START.y / float(TILE))
	_landscape(seed)
	_starting_supplies()
	_wilds()
	return _finish(seed, Vector2i(_start_x, _start_y))


func _altar_site(second_site: Vector2i) -> Dictionary:
	var start := Vector2i(_start_x, _start_y)
	var offset := _pick(_tiles.size())
	var best := -1
	var site := Vector2i.ZERO
	# A stride coprime to the map area visits every cell once, even on sparse maps.
	for i in _tiles.size():
		var cell := (offset + i * 97) % _tiles.size()
		var p := Vector2i(cell % COLS, floori(cell / float(COLS)))
		if p.x < 3 or p.y < 3 or p.x >= COLS - 3 or p.y >= ROWS - 3:
			continue
		var d := mini(p.distance_squared_to(start), p.distance_squared_to(second_site))
		if d <= best or not _altar_plot(cell):
			continue
		site = p
		best = d
		# Clear both starting views, even in Wide. Keep the farthest plot as a fallback.
		if d >= 34 * 34:
			break
	return _position(site)


func _altar_plot(cell: int) -> bool:
	for row: int in [cell - COLS, cell, cell + COLS]:
		for i in range(row - 1, row + 2):
			if _resources[i] or not walkable(_tiles[i]):
				return false
	return true


func _finish(seed: int, second_site: Vector2i) -> Dictionary:
	for y in ROWS:
		for x in COLS:
			var edge := mini(mini(x, COLS - x - 1), mini(y, ROWS - y - 1))
			if edge < 3 and random(_stream) < 0.8 - edge * 0.27:
				_place(x, y, "wood")

	var nodes: Array = []
	for n in _resources:
		if n:
			nodes.append(n)
	return {"seed": seed, "cols": COLS, "rows": ROWS, "tiles": _tiles, "nodes": nodes,
		"altar": _altar_site(second_site)}
