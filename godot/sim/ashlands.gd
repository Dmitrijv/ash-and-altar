extends "res://sim/valley.gd"


func _shape(seed: int) -> void:
	var rock := _perlin(seed, 0.048)
	var seams := _perlin(seed ^ 7351, 0.065)
	_origin = _offset + Vector2i(43 + _pick(35), 30 + _pick(21))
	_along = Vector2i.RIGHT if _pick(2) else Vector2i.DOWN
	_inland = Vector2i(_along.y, _along.x) * (1 if _pick(2) else -1)
	var slope := random(_stream) * 0.6 - 0.3
	var phase := random(_stream) * TAU
	var span := 8 + _pick(4)
	_height.resize(_tiles.size())
	_moisture.resize(_tiles.size())
	for u in range(-_size.x, _size.x):
		_bank[u] = slope * u + 2.8 * sin(u * 0.25 + phase) + sin(u * 0.57 - phase)

	for y in _size.y:
		for x in _size.x:
			var p := Vector2i(x, y)
			var i := _cell(p)
			var offset := p - _origin
			var u := offset.x * _along.x + offset.y * _along.y
			var v := offset.x * _inland.x + offset.y * _inland.y - float(_bank[u])
			var h := rock.get_noise_2d(x, y)
			var seam := seams.get_noise_2d(x, y)
			# Leave basalt crossings through the rift, with open ground on both banks.
			var crossing := absi(posmod(u, span * 2) - span) <= 1
			var width := 4.5 + 2.0 * cos(u * 0.31) + seam * 4
			var depth := v + h * 2
			if not crossing and depth <= 0 and depth >= -width:
				h = -0.4
			elif absf(v) < 14 and absi(u) < 15:
				h *= 0.15
			elif absf(seam) < 0.035 and h < -0.05:
				h = -0.3
			_height[i] = h
			_moisture[i] = seam
			_classify(i)


func _wilds() -> void:
	for i in 550 * _area_scale:
		var x := _pick(_size.x)
		var y := _pick(_size.y)
		var cell := y * _size.x + x
		if not walkable(_tiles[cell]) or (absi(x - _start_x) < 10 and absi(y - _start_y) < 7):
			continue
		if i < 22 * _area_scale:
			_place(x, y, "relic")
		elif i < 40 * _area_scale:
			_place(x, y, "ashroot")
		elif _height[cell] > 0.08:
			_patch(x, y, 2, 1, "stone")
		elif _moisture[cell] > 0.03:
			_patch(x, y, 2, 2, "wood")

	for site: Vector2i in [_shelter, _open]:
		_supply(site, "bloom")
	for i in 28 * _area_scale:
		_patch(_pick(_size.x), _pick(_size.y), 1, 1, "bloom")

	# Leave bait along the main rift, beyond the starting building plots.
	for u in range(-32, 33, 8):
		if not u:
			continue
		for depth in range(-2, 5):
			var p := _at(u, depth)
			if _dry(p) and _tiles[_cell(p - _inland)] == "water":
				_place(p.x, p.y, "ashroot")
				break


func generate(seed: int) -> Dictionary:
	var map := super.generate(seed)
	map.biome = "ashlands"
	# Both the shared clearing supplies and the fallback map start with berries.
	for node: Dictionary in map.nodes:
		if node.kind == "berries":
			node.kind = "ashroot"
			node.amount = PLANTS.ashroot.food
		elif node.kind == "bloom":
			node.amount = 0
	if map.has("generator"):
		map.layout = "Ember Rift"
		# Begin beside the rift, with the second clearing further inland.
		if map.sites[0] != _position(_shelter):
			map.sites.reverse()
	# The shared flood fill uses water for enclosed hollows, including on fallback maps.
	for i in map.tiles.size():
		match map.tiles[i]:
			"water": map.tiles[i] = "magma"
			"grass": map.tiles[i] = "ash"
			"meadow": map.tiles[i] = "scoria"
	return map
