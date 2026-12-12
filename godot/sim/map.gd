extends "res://sim/data.gd"

const COLS = 80
const ROWS = 60
const AMOUNTS = {"wood": 10, "berries": 8, "stone": 8, "relic": 1}

var _start_x := floori(START.x / float(TILE))
var _start_y := floori(START.y / float(TILE))
var _altar_x := floori(ALTAR.x / float(TILE))
var _altar_y := floori(ALTAR.y / float(TILE))
var _stream: Dictionary
var _tiles: Array = []
var _resources: Array = []


func _pick(n: int) -> int:
	return floori(random(_stream) * n)


func _overlaps(a: Dictionary, b: Dictionary) -> bool:
	return absi(a.x - b.x) <= a.w + b.w + 2 and absi(a.y - b.y) <= a.h + b.h + 2


func _lakes() -> void:
	var ponds := [{"x": _start_x - 14, "y": _start_y - 4 + _pick(9), "w": 5, "h": 4}]
	var meadow := {"x": _start_x + 1, "y": _start_y, "w": 9, "h": 7}
	for i in 160:
		if ponds.size() == 15:
			break
		var w := 3 + _pick(5)
		var h := 2 + _pick(4)
		var x := w + 3 + _pick(COLS - 2 * w - 6)
		var y := h + 3 + _pick(ROWS - 2 * h - 6)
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
				_tiles[(p.y + dy) * COLS + p.x + dx] = "water"


func _place(x: int, y: int, kind: String) -> void:
	if x < 0 or y < 0 or x >= COLS or y >= ROWS:
		return
	if (x - _start_x) ** 2 + (y - _start_y) ** 2 < 20:
		return
	if (x - _altar_x) ** 2 + (y - _altar_y) ** 2 < 6:
		return
	var i := y * COLS + x
	if _tiles[i] == "water" or _resources[i]:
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
		"kind": kind, "amount": AMOUNTS[kind],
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


func generate(seed: int) -> Dictionary:
	_stream = {"rng": seed & 0xffffffff}
	_tiles.resize(COLS * ROWS)
	_tiles.fill("grass")
	_resources.resize(_tiles.size())
	_lakes()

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

	for i in 155:
		var x := _pick(COLS)
		var y := _pick(ROWS)
		if absi(x - _start_x) < 14 and absi(y - _start_y) < 10:
			continue
		if i < 10:
			_place(x, y, "relic")
		elif i < 70:
			_patch(x, y, 1 + _pick(2), 1, "berries" if i % 2 else "stone")
		else:
			_patch(x, y, 2 + _pick(3), 2 + _pick(2), "wood")
	for y in ROWS:
		for x in COLS:
			var edge := mini(mini(x, COLS - x - 1), mini(y, ROWS - y - 1))
			if edge < 3 and random(_stream) < 0.8 - edge * 0.27:
				_place(x, y, "wood")

	var nodes: Array = []
	for n in _resources:
		if n:
			nodes.append(n)
	return {"seed": seed, "cols": COLS, "rows": ROWS, "tiles": _tiles, "nodes": nodes}
