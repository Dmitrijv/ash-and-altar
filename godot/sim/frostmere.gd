extends "res://sim/valley.gd"


func _shape(seed: int) -> void:
	var elevation := _perlin(seed, 0.045)
	var moisture := _perlin(seed ^ 7351, 0.06)
	_origin = _offset + Vector2i(44 + _pick(32), 32 + _pick(16))
	_inland = Vector2i.DOWN if _pick(2) else Vector2i.UP
	var phase := random(_stream) * TAU
	var turn := random(_stream) * 0.5 - 0.25
	var span := 1.15 + random(_stream) * 0.25
	_height.resize(_tiles.size())
	_moisture.resize(_tiles.size())
	for y in _size.y:
		for x in _size.x:
			var i := y * _size.x + x
			var h := elevation.get_noise_2d(x, y)
			var p := Vector2((x - _origin.x) / span, (y - _origin.y) * _inland.y)
			var angle := p.angle()
			var radius := p.length() + 2.8 * h + sin(5 * angle + phase)
			# Three spokes of high ground join the island to the outer forest.
			var crossing := absf(wrapf(angle - turn - PI / 2, -PI / 3, PI / 3)) * p.length()
			var width := 8.0 + 2.0 * sin(4 * angle - phase) + 3.0 * h
			if radius >= 13 and radius < 13 + width and crossing > 2.0 + h:
				_height[i] = -0.36
			else:
				_height[i] = h * smoothstep(23, 31, radius)
			_moisture[i] = moisture.get_noise_2d(x, y)
			_classify(i)


func _choose_sites() -> bool:
	var shore := _origin - _inland * 8
	_shelter = shore + Vector2i.LEFT * 5
	_open = shore + Vector2i.RIGHT * 5
	return _room(_shelter) and _room(_open) and _clear_line(_shelter, _open)


func generate(seed: int) -> Dictionary:
	var map := super.generate(seed)
	if not map.has("generator"):
		map = super.generate(471064)
		map.seed = seed
	map.biome = "frostmere"
	map.layout = "Three Narrows"
	return map
