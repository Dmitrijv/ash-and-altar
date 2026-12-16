extends "res://sim/map.gd"

const WOODLAND_PLANTS = ["bilberries", "hazel"]

# A local coordinate system along a shoreline or a ridge, facing the settlement.
var _origin: Vector2i
var _along: Vector2i
var _inland: Vector2i
var _bank: Dictionary
var _ridge: bool
var _shelter: Vector2i
var _open: Vector2i


func _cell(p: Vector2i) -> int:
	return p.y * _cols + p.x


func _position(p: Vector2i) -> Dictionary:
	return {"x": p.x * TILE + TILE / 2.0, "y": p.y * TILE + TILE / 2.0}


func _at(u: int, depth: int) -> Vector2i:
	return _origin + _along * u + _inland * (roundi(_bank[u]) + depth)


func _shape(seed: int) -> void:
	var elevation := _perlin(seed, 0.035)
	var moisture := _perlin(seed ^ 7351, 0.056)
	_ridge = _pick(2) == 1
	_origin = Vector2i(43 + _pick(35), 30 + _pick(21))
	_along = Vector2i.RIGHT if _pick(2) else Vector2i.DOWN
	_inland = Vector2i(_along.y, _along.x) * (1 if _pick(2) else -1)
	var slope := random(_stream) * 0.7 - 0.35
	var phase := random(_stream) * TAU
	var left := -6 - _pick(5)
	var right := 6 + _pick(5)
	var left_width := 1 + _pick(2)
	var right_width := 1 + _pick(2)
	var span := 17 + _pick(14)
	var thickness := 4 + _pick(4) if _ridge else 10 + _pick(9)
	_height.resize(_tiles.size())
	_moisture.resize(_tiles.size())
	for u in range(-_cols, _cols):
		_bank[u] = slope * u + 2.3 * sin(u * 0.19 + phase) + sin(u * 0.39 - phase)

	for y in _rows:
		for x in _cols:
			var p := Vector2i(x, y)
			var i := _cell(p)
			var offset := p - _origin
			var u := offset.x * _along.x + offset.y * _along.y
			var h := elevation.get_noise_2d(x, y)
			var v := offset.x * _inland.x + offset.y * _inland.y - float(_bank[u]) + h * 2.5
			var width := thickness + sin(phase + u * 0.23) * 1.6
			var gap := _ridge and (absi(u - left) <= left_width or absi(u - right) <= right_width)
			if not _ridge:
				width *= 1.0 - (u / float(span)) ** 2

			# Join the far mouths so noise cannot turn either pass into a dead end.
			var plain := (1.0 - smoothstep(13, 23, absf(u))) * (1.0 - smoothstep(11, 19, v))
			if v <= 0 and v >= -width and not gap:
				h = 0.36 if _ridge else -0.36
			elif _ridge and v < -width:
				var foothills := (1.0 - smoothstep(13, 19, absf(u))) * (1.0 - smoothstep(6, 12, -v - width))
				h *= 1.0 - foothills * 0.88
			elif gap and v <= 6:
				h *= 0.15
			elif v > 0:
				h *= 1.0 - plain * 0.88
			_height[i] = h
			_moisture[i] = moisture.get_noise_2d(x, y) - (0.0 if _ridge else 0.15 * plain)
			_classify(i)


func _dry(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < _cols and p.y >= 0 and p.y < _rows and walkable(_tiles[_cell(p)])


func _plot(p: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not _dry(p + Vector2i(x, y)):
				return false
	return true


func _clear_line(a: Vector2i, b: Vector2i) -> bool:
	var steps := ceili(a.distance_to(b) * 3)
	for i in range(1, steps):
		var point := Vector2(a).lerp(Vector2(b), i / float(steps))
		if not _dry(Vector2i(point.round())):
			return false
	return true


func _room(p: Vector2i) -> bool:
	if not _plot(p):
		return false
	# Two large plots and a third direction for a single-tile tower.
	var plots := 0
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if _plot(p + direction * 2):
			plots += 1
	return plots >= 3


func _choose_sites() -> bool:
	var best := -INF
	for u in range(-4, 5):
		for depth in range(2, 6):
			var p := _at(u, depth)
			if not _room(p):
				continue
			var score := random(_stream) - depth
			for i in range(-4, 5):
				if not _dry(p + _along * i - _inland * 4):
					score += 1.0
			if score > best:
				best = score
				_shelter = p
	if best == -INF:
		return false

	best = -INF
	for u in range(-12, 13):
		for depth in range(6, 13):
			var p := _at(u, depth)
			var delta := (p - _shelter).abs()
			if delta.x > 11 or delta.y > 6 or delta.length_squared() < 81:
				continue
			if not _room(p) or not _clear_line(_shelter, p):
				continue
			var score := random(_stream)
			for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if _plot(p + offset * 5):
					score += 1.0
			if score > best:
				best = score
				_open = p
	return best != -INF


func _choose_altar(start: Vector2i) -> bool:
	var angle := random(_stream) * TAU
	for i in 48:
		var offset := Vector2.from_angle(angle + i * TAU * 13 / 48) * (10 + _pick(7))
		var p := start + Vector2i(offset.round())
		if p.distance_squared_to(_open) < 64 or p.distance_squared_to(_shelter) < 64:
			continue
		if _plot(p) and _clear_line(start, p):
			_altar_x = p.x
			_altar_y = p.y
			return true
	return false


func _place(x: int, y: int, kind: String) -> void:
	var p := Vector2i(x, y)
	if kind in WOODLAND_PLANTS and _plant_site_score(p) < 0:
		return
	for site: Vector2i in [_shelter, _open]:
		var d := p.distance_squared_to(site)
		if d < 20:
			return
		# Work chooses by straight-line distance. Avoid tempting detours across the bank.
		var nearby := 144 if kind in ["stone", "relic"] else 36
		if d <= nearby and not _clear_line(site, p):
			return
	super._place(x, y, kind)


func _plant_site_score(p: Vector2i) -> int:
	# Favor the visible edge of a wood, keeping chest sites clear after delivery.
	var score := 0
	for y in range(-1, 2):
		for x in range(-1, 2):
			var neighbor := p + Vector2i(x, y)
			if not _dry(neighbor):
				continue
			var resource: Variant = _resources[_cell(neighbor)]
			if not resource:
				continue
			if resource.kind == "relic" or (y == 1 and resource.kind == "wood"):
				return -1
			if resource.kind == "wood":
				score = 1
	return score


func _supply(site: Vector2i, kind: String) -> bool:
	var other := _shelter if site == _open else _open
	var target := Vector2i(-1, -1)
	var best := -INF
	for y in range(-6, 7):
		for x in range(-6, 7):
			var p := site + Vector2i(x, y)
			var d := p.distance_squared_to(site)
			if d < 20 or d > 36 or not _dry(p) or _resources[_cell(p)]:
				continue
			if p.distance_squared_to(_shelter) < 20 or p.distance_squared_to(_open) < 20:
				continue
			if p.distance_squared_to(Vector2i(_altar_x, _altar_y)) < 9 or not _clear_line(site, p):
				continue
			var edge := _plant_site_score(p) if kind in WOODLAND_PLANTS else 0
			if edge < 0:
				continue
			var score := random(_stream) + edge
			if kind in ["stone", "relic"]:
				if not _clear_line(other, p):
					continue
				score -= absf(p.distance_to(other) - 10.0)
			if score > best:
				best = score
				target = p
	if target.x < 0:
		return false
	if kind == "relic":
		_place(target.x, target.y, kind)
	else:
		_patch(target.x, target.y, 2 if kind == "wood" else 1, 1, kind)
	return _resources[_cell(target)] != null


func _wild_plants() -> void:
	# Add plants after existing supplies so the two clearings keep their original jobs.
	for kind: String in WOODLAND_PLANTS:
		for site: Vector2i in [_shelter, _open]:
			_supply(site, kind)
		for i in 24:
			var x := _pick(_cols)
			var y := _pick(_rows)
			if _plant_site_score(Vector2i(x, y)) > 0:
				_patch(x, y, 1, 1, kind)
			else:
				_place(x, y, kind)


func generate(seed: int, size := VALLEY_SIZE) -> Dictionary:
	for attempt in 6:
		var candidate := seed ^ (attempt * 7919)
		_prepare(candidate, size)
		_shape(candidate)
		if not _choose_sites():
			continue
		var sites := [_position(_shelter), _position(_open)]
		if _pick(2):
			sites.reverse()
		_start_x = floori(sites[0].x / TILE)
		_start_y = floori(sites[0].y / TILE)
		if not _choose_altar(Vector2i(_start_x, _start_y)):
			continue
		_fill_pockets()
		if not _dry(_shelter) or not _dry(_open) or not _dry(Vector2i(_altar_x, _altar_y)):
			continue
		var stone := _pick(2) == 1
		if not _supply(_open, "stone" if stone else "relic"):
			continue
		if not _supply(_shelter, "relic" if stone else "stone"):
			continue
		if not _supply(_shelter, "berries") or not _supply(_open, "berries"):
			continue
		if not _supply(_shelter, "wood") or not _supply(_open, "wood"):
			continue
		_wilds()
		_wild_plants()
		var map := _finish(seed)
		map.generator = VALLEY_VERSION
		map.layout = "Two Passes" if _ridge else "Lakeside Meadow"
		map.sites = sites
		map.altar = _position(Vector2i(_altar_x, _altar_y))
		return map
	# Use a clean instance so the last candidate's site restrictions cannot affect retries.
	return preload("res://sim/map.gd").new().generate(seed, size)
