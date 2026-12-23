extends RefCounted

const Data = preload("res://sim/data.gd")
const TILE = Data.TILE
const ROCK = 255
const CLIFF := [
	Color("1c1e23"), Color("28292d"), Color("353639"), Color("464646"), Color("545557"),
	Color("696967"), Color("7a7b74"), Color("969383"), Color("b4ad97"),
]
const SNOW := [
	Color("3b414a"), Color("474f59"), Color("596675"), Color("707b87"), Color("89969d"),
	Color("9da9ad"), Color("b8c2c2"), Color("d0d7cf"), Color("e6e5d7"),
]
const BASALT := [
	Color("090c15"), Color("101420"), Color("171b27"), Color("1d2431"), Color("29313f"),
	Color("35404f"), Color("485564"), Color("606e7b"), Color("879298"),
]


# Count rings of rock around each tile. Narrow spurs stay low along the paths.
static func _levels(map: Dictionary) -> PackedFloat32Array:
	var cols: int = map.cols
	var levels := PackedFloat32Array()
	levels.resize(map.tiles.size())
	for i in levels.size():
		if map.tiles[i] == "mountain":
			levels[i] = 1
	for ring in range(1, 7):
		for i in range(cols, levels.size() - cols):
			if levels[i] == ring and minf(levels[i - 1], levels[i + 1]) >= ring \
					and minf(levels[i - cols], levels[i + cols]) >= ring:
				levels[i] += 1
	return levels


static func paint(image: Image, indices: PackedByteArray, map: Dictionary, magma: Image = null) -> void:
	var cols: int = map.cols
	var width := image.get_width()
	var levels := _levels(map)
	var stone := BASALT if magma else CLIFF
	var snow_line := 14 if Data.is_frostmere(map) else 53
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = map.seed ^ 2143
	noise.frequency = 0.015
	noise.fractal_octaves = 4
	var previous := PackedFloat32Array()
	previous.resize(width)
	# Project each height column north, painting the exposed faces back to front.
	for y in range(TILE >> 1, image.get_height() - (TILE >> 1)):
		var v := float(y) / TILE - 0.5
		var row := floori(v) * cols
		var left := 0.0
		for col in cols - 1:
			var i := row + col
			var a := lerpf(levels[i], levels[i + cols], v - floorf(v))
			var b := lerpf(levels[i + 1], levels[i + cols + 1], v - floorf(v))
			if a == 0 and b == 0:
				left = 0
				continue
			for dx in TILE:
				var x := col * TILE + (TILE >> 1) + dx
				var depth := lerpf(a, b, float(dx) / TILE) - 0.46
				var north := previous[x]
				var grain := noise.get_noise_2d(x * 6, y * 8)
				depth += grain * 0.21
				if depth <= 0 and north == 0:
					left = 0
					continue
				if depth > 0 and depth < 1:
					var shadow := image.get_pixel(x + 12, y + 7).blend(Color("16191f72"))
					image.set_pixel(x + 12, y + 7, shadow)
				var seam := absf(noise.get_noise_2d(x, y))
				var h := (depth * 20 + 4) * (1.12 - seam * 0.85) if depth > 0 else 0.0
				if magma and h > 0:
					# Broken shelves of basalt, with flat wind-scoured tops.
					h = floorf(h * 0.125 + seam * 3.0) * 2.0 + h * 0.75
				var sx := h - left
				var sy := h - north
				var light := (sx * 0.85 + sy * 0.4) / sqrt(1 + sx * sx + sy * sy)
				var shade := clampi(floori(3.9 + light * 4.5 + sin(depth * 11 + seam * 9) * 0.8 + grain), 0, 8)
				var snowy := not magma and h > snow_line + 20 * seam and sy > -1.35
				var color: Color = SNOW[shade] if snowy else stone[shade]
				for py in range(maxi(0, y - maxi(roundi(h), roundi(north))), y - roundi(h) + 1):
					image.set_pixel(x, py, color)
					if magma:
						magma.set_pixel(x, py, Color.BLACK)
					indices[py * width + x] = ROCK
				previous[x] = h
				left = h
