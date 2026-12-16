extends "res://sim/data.gd"

const AMOUNTS = {"wood": 10, "stone": 8, "relic": 1}

var _cols: int
var _rows: int
var _start_x: int
var _start_y: int
var _altar_x: int
var _altar_y: int
var _stream: Dictionary
var _tiles: Array = []
var _resources: Array = []
var _height := PackedFloat32Array()
var _moisture := PackedFloat32Array()


func _pick(n: int) -> int:
	return floori(random(_stream) * n)


func _perlin(seed: int, frequency: float) -> FastNoiseLite:
	var field := FastNoiseLite.new()
	field.noise_type = FastNoiseLite.TYPE_PERLIN
	field.seed = seed
	field.frequency = frequency
	field.fractal_type = FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves = 3
	field.fractal_gain = 0.45
	field.offset = Vector3(_pick(2048), _pick(2048), 0)
	return field


func _landscape(seed: int) -> void:
	var elevation := _perlin(seed, 0.038)
	var moisture := _perlin(seed ^ 7351, 0.056)
	_height.resize(_tiles.size())
	_moisture.resize(_tiles.size())
	for y in _rows:
		for x in _cols:
			var i := y * _cols + x
			# Ease the slopes into the starting clearing and the altar road.
			var home := Vector2(x - _start_x, y - _start_y).length()
			var altar := Vector2(x - _altar_x, y - _altar_y).length()
			var edge := mini(mini(x, _cols - x - 1), mini(y, _rows - y - 1))
			var relief := minf(smoothstep(7, 13, home), smoothstep(2, 6, altar))
			_height[i] = elevation.get_noise_2d(x, y) * relief * smoothstep(1, 4, edge)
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
	var first := _start_y * _cols + _start_x
	var seen := PackedByteArray()
	seen.resize(_tiles.size())
	seen[first] = 1
	var queue: Array[int] = [first]
	var head := 0
	while head < queue.size():
		var here := queue[head]
		head += 1
		for next: int in [here - 1, here + 1, here - _cols, here + _cols]:
			if next < 0 or next >= seen.size() or seen[next] or absi(here % _cols - next % _cols) > 1:
				continue
			if walkable(_tiles[next]):
				seen[next] = 1
				queue.append(next)
	for i in seen.size():
		if not seen[i] and walkable(_tiles[i]):
			_tiles[i] = "mountain" if _height[i] > 0 else "water"


# Keep the original layout and draw order for retries of 80 × 60 journeys.
func _overlaps(a: Dictionary, b: Dictionary) -> bool:
	return absi(a.x - b.x) <= a.w + b.w + 2 and absi(a.y - b.y) <= a.h + b.h + 2


func _legacy_lakes() -> void:
	var ponds := [{"x": _start_x - 14, "y": _start_y - 4 + _pick(9), "w": 5, "h": 4}]
	var meadow := {"x": _start_x + 1, "y": _start_y, "w": 9, "h": 7}
	for i in 160:
		if ponds.size() == 15:
			break
		var w := 3 + _pick(5)
		var h := 2 + _pick(4)
		var x := w + 3 + _pick(_cols - 2 * w - 6)
		var y := h + 3 + _pick(_rows - 2 * h - 6)
		var pond := {"x": x, "y": y, "w": w, "h": h}
		if not _overlaps(pond, meadow) and not ponds.any(_overlaps.bind(pond)):
			ponds.append(pond)

	for p in ponds:
		var bend := random(_stream) * TAU
		for dy in range(-p.h, p.h + 1):
			var ratio: float = dy / (p.h + 0.3)
			var width: float = p.w * sqrt(1 - ratio * ratio)
			var shift := sin(dy * 0.9 + bend) * 0.95
			var west := clampi(floori(width - shift - random(_stream) + 0.5), 1, p.w)
			var east := clampi(floori(width + shift - random(_stream) + 0.5), 1, p.w)
			for dx in range(-west, east + 1):
				_tiles[(p.y + dy) * _cols + p.x + dx] = "water"


func _place(x: int, y: int, kind: String) -> void:
	if x < 0 or y < 0 or x >= _cols or y >= _rows:
		return
	if (x - _start_x) ** 2 + (y - _start_y) ** 2 < 20:
		return
	if (x - _altar_x) ** 2 + (y - _altar_y) ** 2 < 6:
		return
	var i := y * _cols + x
	if not walkable(_tiles[i]) or _resources[i]:
		return
	if kind == "wood":
		for dx in range(-1, 2):
			# Preserve the reference's linear indexing at the side edges.
			var behind := i - _cols + dx
			if behind >= 0 and _resources[behind] and _resources[behind].kind != "wood":
				return
			behind -= _cols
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


func _legacy_patches() -> void:
	for i in 155:
		var x := _pick(_cols)
		var y := _pick(_rows)
		if absi(x - _start_x) < 14 and absi(y - _start_y) < 10:
			continue
		if i < 10:
			_place(x, y, "relic")
		elif i < 70:
			_patch(x, y, 1 + _pick(2), 1, "berries" if i % 2 else "stone")
		else:
			_patch(x, y, 2 + _pick(3), 2 + _pick(2), "wood")


func _wilds() -> void:
	# Stone follows the foothills. Foraging favors open meadow.
	for attempt in 420:
		var x := _pick(_cols)
		var y := _pick(_rows)
		var i := y * _cols + x
		if not walkable(_tiles[i]) or (absi(x - _start_x) < 14 and absi(y - _start_y) < 10):
			continue
		if attempt < 22:
			_place(x, y, "relic")
		elif _height[i] > 0.09:
			_patch(x, y, 1 + _pick(2), 1, "stone")
		elif _tiles[i] == "meadow" and _pick(2):
			_patch(x, y, 1 + _pick(2), 1, "berries")

	for y in _rows:
		for x in _cols:
			var i := y * _cols + x
			if _tiles[i] != "grass" or (absi(x - _start_x) < 10 and absi(y - _start_y) < 7):
				continue
			if random(_stream) < 0.85 * smoothstep(0.01, 0.24, _moisture[i]):
				_place(x, y, "wood")


func _prepare(seed: int, size: Vector2i) -> void:
	_cols = size.x
	_rows = size.y
	_stream = {"rng": seed & 0xffffffff}
	_tiles.resize(_cols * _rows)
	_tiles.fill("grass")
	_resources.resize(_tiles.size())
	_resources.fill(null)


func generate(seed: int, size := VALLEY_SIZE) -> Dictionary:
	_prepare(seed, size)
	var start := LEGACY_START if size == LEGACY_SIZE else START
	var altar := LEGACY_ALTAR if size == LEGACY_SIZE else ALTAR
	_start_x = floori(start.x / float(TILE))
	_start_y = floori(start.y / float(TILE))
	_altar_x = floori(altar.x / float(TILE))
	_altar_y = floori(altar.y / float(TILE))
	if size == LEGACY_SIZE:
		_legacy_lakes()
		_starting_supplies()
		_legacy_patches()
	else:
		_landscape(seed)
		_starting_supplies()
		_wilds()
	return _finish(seed)


func _finish(seed: int) -> Dictionary:
	for y in _rows:
		for x in _cols:
			var edge := mini(mini(x, _cols - x - 1), mini(y, _rows - y - 1))
			if edge < 3 and random(_stream) < 0.8 - edge * 0.27:
				_place(x, y, "wood")

	var nodes: Array = []
	for n in _resources:
		if n:
			nodes.append(n)
	return {"seed": seed, "cols": _cols, "rows": _rows, "tiles": _tiles, "nodes": nodes}
