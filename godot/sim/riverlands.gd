extends "res://sim/valley.gd"

const FORECASTS = {
	"clear": "Sunlight on the fords", "scattered": "Clouds drift over the willows",
	"rain": "Rain quickens the harvest", "storm": "Cloudburst  ·  Fish the marked fork for %d food per cast" % SALMON_FOOD,
}
const SITE_OFFSET := 5
const MEADOW_FORD := 15

var _landings: Array[Vector2i] = []


# Keep the bend's orientation independent of generation retries so a save needs only its seed.
static func _meadow_side(seed: int) -> int:
	var draw := random_stream(seed ^ 0x464f5244)
	return -1 if draw.call() < 0.5 else 1


func _shape(seed: int) -> void:
	var elevation := _perlin(seed, 0.04)
	var moisture := _perlin(seed ^ 7351, 0.055)
	_origin = _offset + Vector2i(44 + _pick(32), 30 + _pick(21))
	var breadth := 4.4 + _pick(2) * 0.5
	_inland = Vector2i.DOWN if _pick(2) else Vector2i.UP
	var phase := random(_stream) * TAU
	var length := 21 + _pick(7)
	var slope := random(_stream) * 0.4 - 0.2
	_height.resize(_tiles.size())
	_moisture.resize(_tiles.size())
	for x in _size.x:
		var u := (x - _origin.x) * _along.x
		var bend := sin(u * 0.16 + phase) * 4.0 + u * slope
		bend *= smoothstep(10, 32, absi(u))
		var island := 4.0 + 2.8 * smoothstep(-4, 5, u)
		island *= 1.0 - smoothstep(12, length, absi(u))
		for y in _size.y:
			var i := y * _size.x + x
			var v := (y - _origin.y) * _inland.y - bend
			var h := elevation.get_noise_2d(x, y)
			var bank := absf(v) - island * (1.0 + 0.3 * h)
			var width := breadth + sin(phase + u * 0.32 + signf(v)) + h
			# The paired fords share a lookout. Only one bank opens onto the meadow.
			var ford := absi(u + 7) <= 1 or (v > 0 and absi(u - MEADOW_FORD) <= 2)
			var floodplain := smoothstep(width + 4, width + 11, bank)
			if not ford and bank >= 0 and bank < width:
				_height[i] = -0.36
			else:
				_height[i] = h * floodplain
			_moisture[i] = moisture.get_noise_2d(x, y) - 0.17 * (1.0 - floodplain)
			_classify(i)


func _choose_sites() -> bool:
	_shelter = _origin - _along * SITE_OFFSET
	_open = _origin + _along * SITE_OFFSET
	_landings.clear()
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN]:
		var bank := _open + _along
		while _dry(bank + side):
			bank += side
		_landings.append(bank)
	return _room(_shelter) and _room(_open) and _clear_line(_shelter, _open)


func _place(x: int, y: int, kind: String) -> void:
	if Vector2i(x, y) not in _landings:
		super._place(x, y, kind)


func generate(seed: int) -> Dictionary:
	_along = Vector2i.RIGHT * _meadow_side(seed)
	var map := super.generate(seed)
	if not map.has("generator"):
		map = super.generate(471064)
		map.seed = seed
	map.biome = "riverlands"
	map.layout = "Three Fords"
	return map


# The spawning beds start at the meadow and run to the lip of the third ford.
static func forks(map: Dictionary) -> Array[PackedInt32Array]:
	var a: Dictionary = map.sites[0]
	var b: Dictionary = map.sites[1]
	var middle := floori((a.x + b.x) / (2 * TILE))
	var row := floori(a.y / TILE)
	var along := _meadow_side(map.seed)
	var beds: Array[PackedInt32Array] = []
	for side: int in [-1, 1]:
		var cells := PackedInt32Array()
		for u in range(SITE_OFFSET, MEADOW_FORD - 2):
			var x := middle + u * along
			if x < 0 or x >= map.cols:
				continue
			var y := row
			while y >= 0 and y < map.rows and map.tiles[y * map.cols + x] != "water":
				y += side
			while y >= 0 and y < map.rows and map.tiles[y * map.cols + x] == "water":
				cells.append(y * map.cols + x)
				y += side
		beds.append(cells)
	return beds


static func salmon_run(s: Dictionary, upcoming := false) -> PackedInt32Array:
	if not is_riverlands(s.map) or (not upcoming and s.weather != "storm"):
		return PackedInt32Array()
	# Each shuffled forecast has one cloudburst. Alternate forks across successive batches.
	var front: int = s.front if upcoming else s.front - 1
	return s.map.forks[(s.seed + front / FORECASTS.size()) & 1]


static func midstream(fork: PackedInt32Array, cols: int) -> PackedInt32Array:
	var trail := PackedInt32Array()
	var start := 0
	for i in fork.size():
		if i + 1 < fork.size() and fork[i] % cols == fork[i + 1] % cols:
			continue
		trail.append(fork[(start + i) / 2])
		start = i + 1
	return trail
