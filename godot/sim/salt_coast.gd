extends "res://sim/valley.gd"

const Movement = preload("res://sim/movement.gd")

var _salvage: Array[Vector2i] = []


func _shape(seed: int) -> void:
	var elevation := _perlin(seed, 0.042)
	var moisture := _perlin(seed ^ 7351, 0.056)
	_origin = _offset + Vector2i(44 + _pick(32), 26 + _pick(9))
	_along = Vector2i.RIGHT if _pick(2) else Vector2i.LEFT
	_inland = Vector2i.DOWN
	var phase := random(_stream) * TAU
	var inlet := 10 + _pick(4)
	var reach := 15 + _pick(3)
	var span := 40 + _pick(22)
	var bend := 6 + _pick(5)
	var point := inlet - bend
	var shoulder := inlet + 6 + _pick(9)

	_height.resize(_tiles.size())
	_moisture.resize(_tiles.size())
	for x in _size.x:
		var u := (x - _origin.x) * _along.x
		var swell := sin(u * 0.13 + phase) + 0.4 * sin(u * 0.38 - phase)
		var coves := 10.0 * elevation.get_noise_2d(x * 1.7 - _offset.x * 0.7, _offset.y - 100.0)
		var bank := lerpf(swell, 4.0 * swell + coves - 5.0, smoothstep(9, 24, absf(u)))
		_bank[u] = bank

		var cape := -reach + coves * 0.5
		cape += 3.0 * (1.0 - smoothstep(point - 1, point + 6, u))
		var outer := lerpf(cape, bank, smoothstep(shoulder, span, u))

		for y in _size.y:
			var i := y * _size.x + x
			var v := y - _origin.y
			var h := elevation.get_noise_2d(x, y)
			# Cut the fishing inlet into the sheltered side of a broad headland.
			var inner := inlet - 5.0 * smoothstep(-5, 2, v) - bend * smoothstep(5, reach - 3, -v)
			var shore := maxf(v - bank, minf(v - outer, u - inner)) + h * 2.0
			shore += 3.0 * elevation.get_noise_2d(x * 3 - _offset.x * 2, y * 3 - _offset.y * 2)
			# Terrain tiles the northern strip beyond the map edges.
			shore = minf(shore, y - 8.0)

			if shore < 0:
				_tiles[i] = "water"
			elif shore < 2.6 + h * 3.0 + 2.0 * smoothstep(0, 6, -v):
				_tiles[i] = "sand"
			else:
				var hills := smoothstep(9, 22, maxf(shore, absf(u) - 7))
				_height[i] = maxf(-0.2, h * hills)
				_moisture[i] = moisture.get_noise_2d(x, y)
				_classify(i)

	_salvage.clear()
	_strand(_origin - _inland * 4, _along, "planks", true)
	_strand(_origin - _inland * 7, _along, "mussels", true)
	for u: int in [inlet + 5, point + 4]:
		var beach := Vector2i(_origin.x + _along.x * u, 0)
		_strand(beach + _along * 2, _inland, "planks")
		_strand(beach - _along, _inland, "mussels")


func _strand(start: Vector2i, direction: Vector2i, kind: String, stocked := false) -> void:
	# Approach from the sea or the inlet. Never cross the bay to find a missing beach.
	var limit := _origin.y - 9 if direction == _inland else 18
	for i in limit:
		var edge := start + direction * i
		if _tiles[_cell(edge)] == "water":
			continue
		var p := edge + direction
		var cell := _cell(p)
		if _tiles[cell] != "sand" or _resources[cell]:
			return
		_salvage.append(p)
		_resources[cell] = _position(p).merged({
			"id": "n" + str(cell), "kind": kind, "amount": SALVAGE[kind] if stocked else 0,
		})
		return


func _choose_sites() -> bool:
	if _salvage.size() != 6:
		return false
	_shelter = _at(0, 3)
	_open = _at(9 + _pick(3), 6)
	return _room(_shelter) and _room(_open) and _clear_line(_shelter, _open)


func _place(x: int, y: int, kind: String) -> void:
	if y < _origin.y - 2 and kind != "wood":
		return
	# Pine crowns can hide the wreck or mussels two rows behind them.
	if kind == "wood" and y < _origin.y:
		var tree := Vector2i(x, y)
		for p in _salvage:
			if p.distance_squared_to(tree) <= 5:
				return
	super._place(x, y, kind)


func generate(seed: int) -> Dictionary:
	var map := super.generate(seed)
	if not map.has("generator"):
		# The shared fallback is landlocked. Keep the inlet even after six failed openings.
		map = super.generate(471064)
		map.seed = seed
	map.biome = "salt_coast"
	map.layout = "Wreck Strand"
	if map.sites[0] != _position(_shelter):
		map.sites.reverse()
	return map


static func valid_beacon(map: Dictionary, cell: int) -> bool:
	var cols: int = map.cols
	if cell < 8 * cols or cell >= map.tiles.size() - 2 * cols:
		return false
	if not walkable(map.tiles[cell]) or not walkable(map.tiles[cell + cols]):
		return false
	# All skiffs leave due north, along an uninterrupted lane to open sea.
	for i in range(cell - cols, -1, -cols):
		if map.tiles[i] != "water":
			return false
	return true


static func campfire_chain(map: Dictionary, site: Dictionary, cell: int, parents := PackedInt32Array()) -> Array[Dictionary]:
	if not parents:
		parents = AshKernels.hearth_paths(map.routeMask, map.cols, cell).parents
	var home := Movement._index(map, site.x, site.y)
	if parents[home] < 0:
		return []
	var cols: int = map.cols
	var source := Vector2i(home % cols, floori(home / float(cols)))
	var light := Vector2i(cell % cols, floori(cell / float(cols)))
	var chain: Array[Dictionary] = []
	# Check distance and walking access separately. The shortest path often runs through pines.
	for radius: int in [BUILD_RADII.fire, BUILD_RADII.campfire]:
		var reach := radius + CAMPFIRE_MARGIN
		var extent := floori(reach / float(TILE))
		var best := source
		var distance := source.distance_squared_to(light)
		for y in range(maxi(0, source.y - extent), mini(map.rows, source.y + extent + 1)):
			for x in range(maxi(0, source.x - extent), mini(cols, source.x + extent + 1)):
				var i := y * cols + x
				if parents[i] < 0 or map.nodeByCell[i] != -1:
					continue
				var pos := Vector2i(x, y)
				var d := pos.distance_squared_to(light)
				if d < 4 or d >= distance:
					continue
				var span := pos.distance_squared_to(source)
				if span >= 4 and span * TILE * TILE <= reach * reach:
					best = pos
					distance = d
		if source == best:
			return []
		source = best
		chain.append(Movement.cell_center(map, best.y * cols + best.x))
		if distance * TILE * TILE <= BUILD_RADII.campfire * BUILD_RADII.campfire:
			return chain
	return []


static func beacon_cell(map: Dictionary) -> int:
	var inlet: Dictionary = map.sites[0]
	var point: Dictionary = map.sites[1]
	var along := signi(int(point.x - inlet.x))
	var cols: int = map.cols
	var candidates: Array[Dictionary] = []
	# Scan the seaward edge of the headland, keeping the inlet bank free.
	for offset in range(-24, 32):
		var cell := floori(inlet.x / TILE) + along * offset
		while cell < map.tiles.size() and map.tiles[cell] == "water":
			cell += cols
		if not valid_beacon(map, cell) or map.nodeByCell[cell] != -1:
			continue
		var pos := Movement.cell_center(map, cell)
		if Movement.distance(pos, map.altar) < 2 * TILE:
			continue
		var value: float = pos.y + absf(pos.x - point.x) * 0.4
		var penalty: int = map.rows * TILE
		if offset < 3:
			value += 4 * penalty
		if Movement.distance(inlet, pos) <= BUILD_RADIUS or Movement.distance(point, pos) <= BUILD_RADIUS:
			value += 2 * penalty
		var clear := true
		for row: int in [cell, cell + cols, cell + 2 * cols]:
			for i in range(row - 1, row + 2):
				if map.nodeByCell[i] != -1:
					clear = false
		if not clear:
			value += penalty
		candidates.append({"cell": cell, "value": value})
	candidates.sort_custom(func(a, b): return a.value < b.value if a.value != b.value else a.cell < b.cell)
	for candidate in candidates:
		var cell: int = candidate.cell
		var parents: PackedInt32Array = AshKernels.hearth_paths(map.routeMask, cols, cell).parents
		if campfire_chain(map, inlet, cell, parents) and campfire_chain(map, point, cell, parents):
			return cell
	return -1
