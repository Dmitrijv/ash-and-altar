extends RefCounted

const STRIP_HEIGHT := 120
# Signed shore depth fits in one byte per pixel on either side of this value.
const WATERLINE := 128
const Data = preload("res://sim/data.gd")
const Kernels = preload("res://sim/kernels.gd")
const Mountains = preload("mountains.gd")

# Cosmetic fields and details share their own stream, independent of simulation.
const GRASS := [
	Color("353e3a"), Color("404a41"), Color("495344"), Color("545b47"), Color("60654b"),
	Color("6c6d50"), Color("777654"), Color("85805c"), Color("958967"),
]
const EARTH := [
	Color("393838"), Color("47413c"), Color("524939"), Color("5c503f"), Color("685946"),
	Color("75644f"), Color("806e56"), Color("8b795e"), Color("978768"),
]
const MEADOW := [
	Color("354539"), Color("424f38"), Color("505e3c"), Color("5e713f"), Color("728248"),
	Color("84914f"), Color("999f5d"), Color("acaa6c"), Color("bdb77c"),
]
const BLOOMS := [Color("f1dfab"), Color("e5b35d"), Color("bba5d6")]
const MEADOW_OFFSET := 18
const POND := [
	Color("182c36"), Color("203740"), Color("29424a"), Color("354e54"),
	Color("435d61"), Color("577072"), Color("83918a"),
]
const BANK := [
	Color("70664c"), Color("8d805f"), Color("65543f"),
	Color("4d4438"), Color("392f2a"), Color("20272b"),
]
const SAND_OFFSET := 27
const SAND := [
	Color("6a5546"), Color("79614e"), Color("886e55"), Color("967c5f"), Color("a38b69"),
	Color("b09a76"), Color("bca981"), Color("cab98d"), Color("d8c99e"),
]
const SEA := [
	Color("113343"), Color("163f50"), Color("1a4c5a"), Color("235968"),
	Color("2d6c73"), Color("40888a"), Color("6bafa5"), Color("93c8b6"),
]
const SNOW := [
	Color("52637c"), Color("61748c"), Color("73879c"), Color("8298ab"), Color("93a9b9"),
	Color("a4b7c5"), Color("b4c6cf"), Color("c2d1d6"), Color("cedcde"),
	Color("414d64"), Color("505e74"), Color("5e7086"), Color("6c8298"), Color("7c92a5"),
	Color("8ea4b7"), Color("a1b6c4"), Color("b4c4cf"), Color("c5d4db"),
	Color("74849c"), Color("8193a9"), Color("93a5b9"), Color("a4b6c7"), Color("b6c6d3"),
	Color("c5d2dd"), Color("d3dfe4"), Color("dfe9eb"), Color("eaf1ee"),
]
const ICE := [
	Color("cce8eb"), Color("e5f7f4"), Color("8ecbd6"),
	Color("699bb9"), Color("3c6b8b"), Color("204565"),
]
const SPRING := [
	Color("103552"), Color("144762"), Color("175a72"), Color("207485"),
	Color("308d97"), Color("54adb1"), Color("90d5d0"),
]
const PASTURE := [
	Color("243c36"), Color("2c483a"), Color("34533f"), Color("416047"), Color("526e49"),
	Color("647c51"), Color("758957"), Color("88995f"), Color("a5ab70"),
]
const FLOODPLAIN := [
	Color("304838"), Color("39573b"), Color("46663e"), Color("537944"), Color("6b8c48"),
	Color("819e50"), Color("9bb05d"), Color("adba6b"), Color("cbc77d"),
]
const RIVER := [
	Color("103c49"), Color("144957"), Color("185965"), Color("226975"),
	Color("337d7e"), Color("519e91"), Color("93cdb0"),
]
const SCORIA_OFFSET := 18
const ASHLANDS := [
	Color("212735"), Color("282f3e"), Color("303949"), Color("374151"), Color("3e4a5b"),
	Color("465364"), Color("4e5e6f"), Color("5b6b7b"), Color("6b7c88"),
	Color("1b212d"), Color("212936"), Color("27303e"), Color("2e3746"), Color("35404f"),
	Color("3d4859"), Color("455262"), Color("4d5c6e"), Color("58697a"),
	Color("161821"), Color("1d202c"), Color("232634"), Color("2a2e3b"), Color("323745"),
	Color("393f4e"), Color("424958"), Color("4c5462"), Color("555f70"),
]
const LIP := [
	Color("141724"), Color("45424b"), Color("211922"),
	Color("120f19"), Color("461d23"), Color("812f20"),
]
enum { WAVE, TUFT, LEAF, SPARK, GLINT }

var image: Image
var water_mask: Image
var motes := PackedVector4Array()
var _rng: int
var _width: int
var _height: int
var _depth := PackedByteArray()
var _indices := PackedByteArray()
var _ashlands := false
var _coast := false
var _frostmere := false
var _riverlands := false


func _random() -> float:
	_rng = (_rng * 1664525 + 1013904223) & 0xffffffff
	return _rng / 4294967296.0


func _roll(n: int) -> int:
	return floori(_random() * n)


# Expand horizontal interpolation at lattice rows. The hot pixel loop then
# only needs to interpolate between two rows per field.
func _field(scale: int, stretch := 1, tiles: Array = [], kind := "") -> PackedFloat64Array:
	var spacing := scale * stretch
	var stride := 2 + ceili(float(_width) / spacing)
	var rows := 2 + ceili(float(_height) / scale)
	var grid := PackedFloat32Array()
	grid.resize(stride)
	var values := PackedFloat64Array()
	values.resize(_width * rows)
	for y in rows:
		for x in stride:
			if tiles.is_empty():
				grid[x] = _random()
			elif (_coast or _riverlands) and kind == "water":
				# Extend open water past the map edge so it doesn't end in a false bank.
				var col := clampi(x - 1, 0, stride - 3)
				var row := clampi(y - 1, 0, rows - 3)
				grid[x] = float(tiles[row * (stride - 2) + col] == kind)
			else:
				var i := (y - 1) * (stride - 2) + x - 1
				grid[x] = 1.0 if x > 0 and x < stride - 1 and i >= 0 and i < tiles.size() and tiles[i] == kind else 0.0
		for x in _width:
			var u := float(x) / spacing + (0.0 if tiles.is_empty() else 0.5)
			var ix := floori(u)
			values[y * _width + x] = lerpf(grid[ix], grid[ix + 1], u - ix)
	return values


func _native_base(map: Dictionary, palette: PackedColorArray) -> bool:
	var tiles: Array = map.tiles
	var kinds := {"magma": 1, "scoria": 2} if _ashlands else {"water": 1, "meadow": 2}
	if _coast:
		kinds.sand = 3
	var cells := PackedByteArray()
	cells.resize(tiles.size())
	for i in tiles.size():
		cells[i] = kinds.get(tiles[i], 0)
	var pixels: Dictionary = Kernels.native.paint_ground(Vector2i(_width, _height), _rng,
		map.get("biome", "valley"), cells, palette)
	if pixels.is_empty():
		return false
	image = Image.create_from_data(_width, _height, false, Image.FORMAT_RGBA8, pixels.rgba)
	water_mask = Image.create_from_data(_width, _height, false, Image.FORMAT_R8, pixels.mask)
	_depth = pixels.depth
	_indices = pixels.indices
	_rng = pixels.rng
	return true


func _base(map: Dictionary) -> void:
	var land := ASHLANDS if _ashlands else GRASS + EARTH + MEADOW
	var bank := LIP if _ashlands else BANK
	var lake := [Color("c23a1c")] if _ashlands else POND
	if _coast:
		land += SAND
		lake = SEA
	elif _frostmere:
		land = SNOW
		bank = ICE
		lake = SPRING
	elif _riverlands:
		land = PASTURE + EARTH + FLOODPLAIN
		lake = RIVER

	if Kernels.native and _native_base(map, PackedColorArray(land + bank + lake)):
		return

	var tiles: Array = map.tiles
	# Wind stretches ash into low drifts across the underlying tile boundaries.
	var broad := _field(119)
	var medium := _field(39, 2 if _ashlands or _frostmere else 1)
	var fine := _field(8, 3 if _ashlands or _frostmere else 1)
	var shore := _field(Data.TILE, 1, tiles, "magma" if _ashlands else "water")
	var cover := _field(Data.TILE, 1, tiles, "scoria" if _ashlands else "meadow")
	var beach := _field(Data.TILE, 1, tiles, "sand") if _coast else PackedFloat64Array()
	# Resolve random draws in order, then shade independent row strips.
	var noise := PackedFloat64Array()
	noise.resize(ceili(_width / 3.0) * _height)
	for i in noise.size():
		noise[i] = _random() - 0.5
	var strips: Array[Dictionary] = []
	strips.resize(ceili(_height / float(STRIP_HEIGHT)))
	var paint_strip := _paint_strip.bind(strips, broad, medium, fine, shore, cover, beach, noise, land, bank, lake)
	var task := WorkerThreadPool.add_group_task(paint_strip, strips.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	image = Image.create_empty(_width, _height, false, Image.FORMAT_RGBA8)
	water_mask = Image.create_empty(_width, _height, false, Image.FORMAT_R8)
	for part in strips:
		var rect := Rect2i(Vector2i.ZERO, part.image.get_size())
		image.blit_rect(part.image, rect, Vector2i(0, part.top))
		water_mask.blit_rect(part.water, rect, Vector2i(0, part.top))
		_depth.append_array(part.depth)
		_indices.append_array(part.indices)


func _paint_strip(index: int, strips: Array[Dictionary], broad: PackedFloat64Array,
		medium: PackedFloat64Array, fine: PackedFloat64Array, shore: PackedFloat64Array,
		cover: PackedFloat64Array, beach: PackedFloat64Array, noise: PackedFloat64Array,
		land: Array, bank: Array, lake: Array) -> void:
	var width := _width
	var top := index * STRIP_HEIGHT
	var end := mini(top + STRIP_HEIGHT, _height)
	# Bank shading looks up to seven rows north. Recompute just that overlap.
	var first := maxi(0, top - 7)
	var strip := Image.create_empty(width, end - top, false, Image.FORMAT_RGBA8)
	var mask := Image.create_empty(width, end - top, false, Image.FORMAT_R8)
	var depth := PackedByteArray()
	var indices := PackedByteArray()
	depth.resize(width * (end - first))
	indices.resize(depth.size())
	var sample_index := first * ceili(width / 3.0)
	var jitter := 0.0
	for y in range(first, end):
		var b := y / 119.0
		var m := y / 39.0
		var f := y / 8.0
		var s := float(y) / Data.TILE + 0.5
		var ib := floori(b) * width
		var im := floori(m) * width
		var ifine := floori(f) * width
		var ishore := floori(s) * width
		b -= floorf(b)
		m -= floorf(m)
		f -= floorf(f)
		s -= floorf(s)
		for x in width:
			if x % 3 == 0:
				jitter = noise[sample_index]
				sample_index += 1
			var i := (y - first) * width + x
			var light := lerpf(broad[ib + x], broad[ib + x + width], b)
			var patch := lerpf(medium[im + x], medium[im + x + width], m)
			var edge := lerpf(fine[ifine + x], fine[ifine + x + width], f)
			var water := lerpf(shore[ishore + x], shore[ishore + x + width], s)
			var d := floori(Data.TILE * (water - 0.5) + 4 * (patch - 0.5) + 3 * (edge - 0.5) + jitter + 0.5)
			depth[i] = d + WATERLINE
			if y < top:
				continue
			var color: Color
			if d < -2:
				var amount := lerpf(cover[ishore + x], cover[ishore + x + width], s)
				var shade: int
				var palette: int
				if _ashlands:
					var drift := patch * 0.43 + edge * 0.57 + jitter * 0.12 - amount * 0.46
					shade = floori(light * 4 + patch * 3 + edge * 2 + jitter * 0.75 - amount * 0.95)
					palette = 9 if drift < 0.38 else 0
					if drift < 0.14:
						palette = SCORIA_OFFSET
				else:
					shade = floori(light * 5 + patch * 2.5 + edge * 2 + jitter)
					var dirt := patch * 0.6 + edge * 0.4 + jitter * 0.16 < 0.42
					palette = GRASS.size() if dirt else 0
					if amount + patch * 0.35 + edge * 0.3 + jitter * 0.13 > 0.85:
						palette = MEADOW_OFFSET
					if _coast:
						var sand := lerpf(beach[ishore + x], beach[ishore + x + width], s)
						if sand + water + 0.36 * edge + 0.25 * patch + jitter * 0.14 > 0.72:
							palette = SAND_OFFSET
							shade = floori(light * 2 + patch * 3 + edge * 2 + jitter + 1.0 - 6 * water)
				indices[i] = clampi(shade, 0, 8) + palette
				color = land[indices[i]]
			elif _coast:
				if d <= 0:
					color = SAND[1 if d < 0 else 0]
				else:
					var shade := floori(light * 2 + patch * 1.6 + edge + jitter * 0.35)
					color = lake[clampi(maxi(shade, 8 - d), 0, lake.size() - 1)]
					# Encode the shallows in the upper half so fishing silhouettes stay visible.
					mask.set_pixel(x, y - top, Color(0.5 + minf(d, 12) / 24, 0, 0))
			elif d <= 0:
				color = bank[d + 2]
			elif y >= 4 and depth[i - width * 4] <= WATERLINE:
				color = bank[3] if depth[i - width * 2] <= WATERLINE else bank[4]
			elif y >= 7 and depth[i - width * 7] <= WATERLINE:
				color = bank[5]
				if _ashlands:
					mask.set_pixel(x, y - top, Color(0.6, 0, 0))
			elif _ashlands:
				# Reserve the bright end of the mask for liquid, the rest for reflected heat.
				mask.set_pixel(x, y - top, Color(0.75 + minf(d, 12) / 48, 0, 0))
				color = lake[0]
			else:
				mask.set_pixel(x, y - top, Color.WHITE)
				var shade := floori(2.2 * light + 1.4 * patch + edge + jitter * 0.3 + 0.5)
				color = lake[7 - d if d < 4 else shade]
			if _ashlands and water > 0.0 and d > -11 and d <= 0:
				mask.set_pixel(x, y - top, Color((d + 11) * 0.045, 0, 0))
			strip.set_pixel(x, y - top, color)
	var skip := (top - first) * width
	strips[index] = {
		"image": strip, "water": mask, "top": top,
		"depth": depth.slice(skip), "indices": indices.slice(skip),
	}


func _rect(c: Color, x: int, y: int, w := 1, h := 1) -> void:
	if c.a == 1.0:
		image.fill_rect(Rect2i(x, y, w, h), c)
	else:
		for py in range(maxi(0, y), mini(y + h, _height)):
			for px in range(maxi(0, x), mini(x + w, _width)):
				image.set_pixel(px, py, image.get_pixel(px, py).blend(c))


func _line(x: int, y: int, dx: int, dy: int, c: Color) -> void:
	var steps := float(maxi(absi(dx), absi(dy)))
	for i in int(steps) + 1:
		_rect(c, x + floori(dx * i / steps + 0.5), y + floori(dy * i / steps + 0.5))


func _oval(c: Color, x: int, y: int, rx: int, ry: int) -> void:
	for i in range(-ry, ry + 1):
		var span := roundi(rx * sqrt(1 - (i / (ry + 0.4)) ** 2))
		_rect(c, x - span, y + i, span * 2 + 1)


func _flagstone(x: int, y: int, w: int, h: int) -> void:
	var face := Color("797467") if _roll(2) else Color("676661")
	for offset in [1, 0]:
		var c := Color("393739") if offset else face
		_rect(c, x - w + 2, y - h + offset, 2 * w - 2)
		_rect(c, x - w, y - h + 1 + offset, 2 * w + 1, 2 * h - 1)
	_rect(Color("a99d81"), x - w + 2, y - h, w + _roll(w))
	_rect(Color("494946"), x + _roll(w) - 1, y + h - 1, 2)


func _altar_base(altar: Dictionary) -> void:
	_oval(Color("332e2ec2"), altar.x, altar.y, 33, 18)
	_oval(Color("5f524a"), altar.x, altar.y, 27, 14)
	for i in 22:
		if _roll(10):
			var a := i * PI / 11
			_flagstone(altar.x + roundi(cos(a) * 31), altar.y + roundi(sin(a) * 17), 4 + _roll(2), 3)


func _tuft(x: int, y: int, shade: int, lean: int) -> void:
	var low: Color = GRASS[maxi(0, shade - 2)]
	var high: Color = GRASS[mini(8, shade + 2)]
	_rect(low, x, y, 5)
	_line(x + 2, y, lean, -4, low)
	_line(x + 1, y, -2, -2, low)
	_line(x + 3, y, 2, -3, low)
	_rect(high, x + lean + 1, y - 4, 1, 2)
	_rect(high, x + 4, y - 3)
	_rect(high, x - 1, y - 3)


func _flowers(x: int, y: int) -> void:
	var color: Color = BLOOMS[_roll(BLOOMS.size())]
	for i in 3 + _roll(5):
		var px := x + _roll(21) - 10
		var py := y + _roll(11) - 5
		var h := 2 + _roll(4)
		_rect(Color("374637"), px, py - h, 1, h)
		_rect(Color("a0a65e"), px - 1, py - 2)
		_rect(Color("675140"), px - 1, py - h, 3)
		_rect(color, px - 1, py - h - 1, 2 + _roll(2))
		_rect(Color("f9ebc6"), px, py - h - 2)


func _shingle(x: int, y: int) -> void:
	for i in 6:
		var px := x + _roll(14) - 7
		var py := y + _roll(7) - 3
		var w := 1 + _roll(4)
		_rect(Color("29292380"), px - 1, py, w + 2, 2)
		_rect(Color("827962"), px, py - 1, w, 2)
		_rect(Color("aba083"), px, py - 1, 1 + _roll(w))


func _deadwood(x: int, y: int) -> void:
	var dx := 1 if _roll(2) else -1
	var dy := 1 + _roll(5)
	_line(x, y, 10 * dx, dy, Color("352f2ac0"))
	_line(x, y - 1, 10 * dx, dy, Color("887055"))
	_line(x, y, -6 * dx, 1, Color("40342a"))
	_line(x - dx, y, -3 * dx, -3, Color("4d3e2e"))
	_rect(Color("ad9369"), x, y - 1, 2)


func _beach(x: int, y: int) -> void:
	_rect(Color("fff3bc3b") if _roll(2) else Color("62483655"), x, y, 1 + _roll(5))
	match _roll(48):
		0:
			_deadwood(x, y)
		1, 2:
			_shingle(x, y)
		3, 4, 5:
			_rect(Color("503c35"), x, y, 4, 2)
			_rect(Color("dfb99b"), x, y - 1, 3, 2)
			_rect(Color("fff3cb"), x + 1, y - 2, 2)
		6, 7:
			for i in 6:
				var dx := x + _roll(9)
				var h := 2 + _roll(6)
				_line(dx, y, 3, -h, Color("565235"))
				_line(dx - 1, y - 2, 3, -h, Color("b3ad68"))


func _reeds(x: int, y: int) -> void:
	for n in 11:
		var dx := x + _roll(13) - 6
		var h := 2 + _roll(9)
		var bend := _roll(7) - 3
		_line(dx, y, bend, -h, Color("393929"))
		_line(dx - 1, y, bend, -h, Color("94814e") if _roll(2) else Color("6c673e"))
		if h > 7:
			_rect(Color("543424"), dx + bend - 1, y - h - 4, 2, 4)
			_rect(Color("c7a466"), dx + bend - 1, y - h - 4, 1, 2)


func _scree(x: int, y: int) -> void:
	var size := 1 + _roll(4)
	_rect(Color("10142369"), x - size - 2, y + 1, size * 4 + 3)
	for i in 2 + _roll(4):
		var px := x + _roll(17) - 8
		var py := y + _roll(5) - 2
		var w := 2 + _roll(size * 2)
		var h := 1 + _roll(w >> 1)
		_rect(Color("11141f"), px, py, w + 1)
		for row in h:
			var span := w - row * 2
			_rect(Color("191f2b"), px + row, py - row - 1, span)
			if row == h - 1:
				_rect(Color("485567"), px + row, py - h, 1 + _roll(span))
			else:
				_rect(Color("343f50"), px + row, py - row - 1)


func _coals(x: int, y: int) -> void:
	var span := 4 + _roll(18)
	for i in 3 + _roll(10):
		var px := x + _roll(span) - _roll(span)
		var py := y + _roll(5) - 2
		_rect(Color("110d1870"), px - 4, py, 4 + _roll(9))
		_oval(Color("e1421713"), px, py, 5, 2)
		_rect(Color("a33a25"), px - 1, py, 2)
		_rect(Color("fa7341") if _roll(3) else Color("ffcc8d"), px, py)
	motes.append(Vector4(x, y, SPARK, _random()))


func _ash_details(x: int, y: int, depth: int, scoria: bool) -> void:
	if depth > 0:
		return
	if depth >= -4:
		if not _roll(6):
			motes.append(Vector4(x, y, SPARK, _random()))
		if not _roll(3):
			_scree(x, y)
		return
	var fleck := Color("a1b9ca27") if _roll(3) else Color("070c195c")
	_rect(fleck, x, y, 1 + _roll(4))
	if not _roll(9):
		_rect(Color("8ba3b71c"), x - 5, y - 1, 6 + _roll(15))
		_rect(Color("14182736"), x - 1, y + 1, 2 + _roll(9))
	if not _roll(130 if scoria else 480):
		_coals(x, y)
	elif not _roll(17 if scoria else 38):
		_scree(x, y)
	elif not _roll(120):
		for i in 4 + _roll(5):
			var px := x + _roll(11)
			var h := 1 + _roll(5)
			_line(px, y, _roll(4) - 1, -h, Color("101521"))
			_rect(Color("191e2a"), px - 1, y, 3)


func _snow_details(x: int, y: int, depth: int) -> void:
	if depth > -3:
		if not _roll(5):
			_rect(Color("c5fff3ae"), x, y, 2 + _roll(8))
		return
	_rect(Color("f3fbff55") if _roll(2) else Color("4b658438"), x, y, 1 + _roll(6))
	if not _roll(36):
		motes.append(Vector4(x, y, GLINT, _roll(30)))
	if not _roll(40):
		_oval(Color("56738c70"), x + 1, y + 1, 5, 1)
		for i in 4:
			var px := x + _roll(7) - 3
			var h := 2 + _roll(5)
			_line(px, y, _roll(4) - 1, -h, Color("475c71"))
		_rect(Color("d4e4ee"), x - 3, y, 5)


func _details() -> void:
	for n in ceili(_width * _height / 41.0):
		var x := _roll(_width)
		var y := _roll(_height)
		var index := y * _width + x
		var d := _depth[index] - WATERLINE
		if _indices[index] == Mountains.ROCK:
			if _indices[index + _width * 6] != Mountains.ROCK or _indices[index + 5] != Mountains.ROCK \
					or _indices[index - 5] != Mountains.ROCK:
				if _ashlands:
					_scree(x, y + 2)
				else:
					_shingle(x, y + 2)
			continue
		if _ashlands:
			_ash_details(x, y, d, _indices[index] >= SCORIA_OFFSET)
		elif _coast and d <= 0 and (_indices[index] >= SAND_OFFSET or d >= -2):
			_beach(x, y)
		elif d > 4:
			if _riverlands and not _roll(5):
				_rect(Color("b4fbe44a"), x, y, 4 + _roll(17))
				_rect(Color("c9ffef60"), x + 5, y - 2, 1 + _roll(7))
			elif not _roll(4):
				_rect(Color("b7c5bb3b"), x, y, 2 + _roll(11))
				_rect(Color("14283169"), x - 1, y + 1, 1 + _roll(7))
			if not _roll(18):
				motes.append(Vector4(x, y, WAVE, _roll(30)))
		elif _frostmere:
			_snow_details(x, y, d)
		elif _coast and d > 0:
			continue
		elif d > -5:
			if not _roll(8):
				_shingle(x, y)
			if not _roll(10):
				_reeds(x, y)
		else:
			var shade := _indices[index]
			_rect(Color("e2cc932a") if _roll(2) else Color("211d1938"), x, y, 1 + _roll(4))
			if shade >= MEADOW_OFFSET:
				if not _roll(5):
					_tuft(x, y, shade - MEADOW_OFFSET, 1 if _roll(2) else -1)
				if not _roll(32):
					_flowers(x, y)
				continue
			if shade < GRASS.size():
				if not _roll(8):
					_tuft(x, y, shade, 1 if _roll(2) else -1)
				if not _roll(27):
					motes.append(Vector4(x, y, TUFT, shade))
			elif not _roll(32):
				_shingle(x, y)
			if not _roll(360):
				_deadwood(x, y)
			if not _roll(86):
				for i in 8:
					var px := x + _roll(26) - 13
					var py := y + _roll(12) - 6
					_rect(Color("43322389"), px - 1, py + 1, 3)
					_rect(Color("976139") if _roll(2) else Color("b38b51"), px, py, 1 + _roll(3))
				if not _roll(7):
					motes.append(Vector4(x, y, LEAF, _roll(30)))


func paint(map: Dictionary) -> void:
	_width = map.cols * Data.TILE
	_height = map.rows * Data.TILE
	_rng = int(map.seed) ^ 4171
	_ashlands = Data.is_ashlands(map)
	_coast = Data.is_coast(map)
	_frostmere = Data.is_frostmere(map)
	_riverlands = Data.is_riverlands(map)
	motes.clear()
	_base(map)
	if map.cols == Data.VALLEY_SIZE.x:
		Mountains.paint(image, _indices, map, water_mask if _ashlands else null)
		if map.has("altar"):
			_altar_base(map.altar)
	if _ashlands:
		water_mask.generate_mipmaps()
	_details()
	_depth.clear()
	_indices.clear()


func grass_sheet() -> Image:
	image = Image.create_empty(8 * GRASS.size(), 10, false, Image.FORMAT_RGBA8)
	for shade in GRASS.size():
		_tuft(1 + 8 * shade, 4, shade, -1)
		_tuft(1 + 8 * shade, 9, shade, 1)
	return image
