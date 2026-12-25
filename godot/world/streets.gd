extends RefCounted

const Rules = preload("res://sim/rules.gd")
const COTTAGES := preload("res://art/cottages.png")
const SURFACES := preload("res://art/streets.png")
const SMOKE := [Vector2(39, 0), Vector2(17, 6), Vector2(45, 1)]
const DOORS := ["house", "tavern", "barracks", "archery", "chapel", "woodcutter_hut"]
const DOORSTEP := Vector2(0, 15)
const SPAN := 2 * Rules.TILE
const DECAL := Vector2(96, 96)
const FLOW_PERIOD := 2.4
const PULSE_LENGTH := 10.0

static var _glow := _make_glow()


static func cottage(map: Dictionary, site: Dictionary, clock: float) -> Vector2i:
	# A step of one full footprint changes the roof on either axis.
	var roof := posmod(floori(site.x / SPAN) + floori(site.y / SPAN) + map.seed, 3)
	var lit := clock >= Rules.DUSK - 10 + roof * 3 and clock < Rules.CYCLE - 2 - roof
	return Vector2i(roof, 2 * int(Rules.is_ashlands(map)) + int(lit))


static func _decal(canvas: CanvasItem, pos: Vector2, frame: int, ashlands: bool) -> void:
	var src := Rect2(Vector2(frame, int(ashlands)) * DECAL, DECAL)
	canvas.draw_texture_rect_region(SURFACES, Rect2(pos - DECAL * 0.5, DECAL), src)


static func ruts(canvas: CanvasItem, pos: Vector2, vertical_gate: bool, ashlands: bool) -> void:
	_decal(canvas, pos, 4 if vertical_gate else 5, ashlands)


static func _make_glow() -> GradientTexture2D:
	var glow := GradientTexture2D.new()
	glow.width = 64
	glow.height = 64
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color("ff911d"), Color("ff47006b"), Color("ff360000")])
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.36, 1.0])
	return glow


static func _heat(time: float) -> float:
	return pow(0.5 + 0.5 * cos(TAU * time / FLOW_PERIOD), 6)


static func _draw_glow(canvas: CanvasItem, center: Vector2, radius: float, opacity: float) -> void:
	canvas.draw_texture_rect(_glow, Rect2(center, Vector2.ZERO).grow(radius), false, Color(Color.WHITE, opacity))


static func firebox(canvas: CanvasItem, pos: Vector2, time: float, opacity: float) -> void:
	# The trough runs under the sprite. Its last few pixels climb the forge plinth.
	var mouth := pos + Vector2(8, 3)
	var heat := _heat(time)
	_draw_glow(canvas, mouth + Vector2(3, -2), 23 + 6 * heat, (0.32 + heat * 0.28) * opacity)
	canvas.draw_rect(Rect2(mouth, Vector2(6, 8)), Color("19141a", opacity))
	canvas.draw_rect(Rect2(mouth + Vector2(1, 0), Vector2(4, 8)), Color("ff6014", opacity))
	canvas.draw_rect(Rect2(mouth + Vector2(2, 0), Vector2(2, 8)), Color(Color("ffae28").lerp(Color("fffac7"), heat), opacity))

	var vent := pos + Vector2(12, -43)
	var draft := _heat(time - 0.24)
	_draw_glow(canvas, vent, 17 + 5 * draft, (0.38 + 0.24 * draft) * opacity)
	canvas.draw_rect(Rect2(vent + Vector2(-4, 5), Vector2(8, 4)), Color("38191b", opacity))
	for i in 2:
		var slot := vent + Vector2(-3 + 3 * i, 6)
		canvas.draw_rect(Rect2(slot, Vector2(2, 3)), Color(Color("ff7616").lerp(Color("ffdd66"), draft), opacity))

	var t := floorf(time * 10) * TAU / (10 * FLOW_PERIOD)
	for i in 9:
		var height := 5 + 4 * draft + 2.1 * sin(3 * t + i) + 1.2 * sin(5 * t - i * 0.8)
		var h := roundi(height * (1.0 - absf(i - 4.0) * 0.18))
		var foot := vent + Vector2(i - 5, 1)
		canvas.draw_rect(Rect2(foot - Vector2(0, h), Vector2(1, h)), Color("ff5a14", opacity))
		var core := ceili(h * 0.54)
		canvas.draw_rect(Rect2(foot - Vector2(0, core), Vector2(1, core)), Color("ffe97c", opacity))


static func draw(canvas: CanvasItem, run: Dictionary, view: Rect2, time: float) -> void:
	var ashlands := Rules.is_ashlands(run.map)
	var doors := {}
	var bounds := view.grow(4 * Rules.TILE)
	for building: Dictionary in run.buildings:
		var pos := Vector2(building.x, building.y)
		if not bounds.has_point(pos):
			continue
		if building.kind in DOORS:
			doors[pos] = true
		elif building.kind == "mill":
			_decal(canvas, Rules.site_rect(building).get_center(), 6, ashlands)
		elif ashlands and building.kind == "forge":
			var cell := Rules.magma_bank(run.map, building)
			if cell >= 0:
				var bank := Rules.cell_center(run.map, cell)
				_channel(canvas, pos, Vector2(bank.x, bank.y), time)

	# Start each path once, below the front step. The longer paths cross a single open tile.
	for pos: Vector2 in doors:
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			var gap := pos + axis * SPAN
			var extra := not doors.has(gap)
			if extra and (not doors.has(gap + axis * Rules.TILE) or not Rules.land(run.map, gap.x, gap.y)):
				continue
			var frame := (0 if axis == Vector2.RIGHT else 2) + int(extra)
			var center := pos + axis * (Rules.TILE + int(extra) * Rules.TILE * 0.5)
			_decal(canvas, center + DOORSTEP, frame, ashlands)


static func _channel(canvas: CanvasItem, pos: Vector2, bank: Vector2, time: float) -> void:
	# Route the trough around the walls to the mouth of the firebox.
	var offset := bank - pos
	var side := -1 if offset.x < 0 else 1
	var path := PackedVector2Array([bank])
	if offset.y < 0 or absf(offset.x) > Rules.TILE:
		if absf(offset.x) > Rules.TILE:
			path.append(pos + Vector2(35 * side, offset.y))
		elif absf(offset.x) < Rules.TILE:
			path.append(pos + Vector2(0, -42))
		if offset.y < 0:
			path.append(pos + Vector2(27 * side, offset.y + 9))
		if offset.y <= 0:
			path.append(pos + Vector2(27 * side, 8))
		path.append(pos + Vector2(21 * side, 14))
		path.append(pos + Vector2(11, 14))
	else:
		path.append(pos + Vector2(offset.x, 37))
		path.append(pos + Vector2(11, 22))
	path.append(pos + Vector2(11, 9))

	canvas.draw_polyline(path, Color("ff59171a"), 18)
	canvas.draw_polyline(path, Color("1b141d"), 9)
	var length := 0.0
	for i in range(1, path.size()):
		_lining(canvas, path[i - 1], path[i])
		length += path[i - 1].distance_to(path[i])
	canvas.draw_polyline(path, Color("ae3517"), 5)
	canvas.draw_polyline(path, Color("ff6819"), 3)
	canvas.draw_polyline(path, Color("ffb735"), 1)
	_intake(canvas, bank, bank.direction_to(path[1]), time)

	# Let the tail clear the firebox before the next pulse leaves the bank.
	var distance := fposmod(time / FLOW_PERIOD, 1.0) * (length + PULSE_LENGTH)
	for i in range(1, path.size()):
		var start := path[i - 1]
		var end := path[i]
		var span := start.distance_to(end)
		var along := start.direction_to(end)
		if distance > 0 and distance < span + PULSE_LENGTH:
			var tail := start + along * maxf(distance - PULSE_LENGTH, 0)
			var head := start + along * minf(distance, span)
			canvas.draw_line(tail, head, Color("ffcf55"), 3)
			canvas.draw_line(tail, head, Color("ffffcd"), 1)
		if distance >= 0 and distance < span:
			_draw_glow(canvas, start + along * distance, 13, 0.42)
		distance -= span


static func _intake(canvas: CanvasItem, bank: Vector2, along: Vector2, time: float) -> void:
	var heat := _heat(time)
	var across := along.orthogonal()
	_draw_glow(canvas, bank, 18 + heat * 4, 0.5)
	for side: int in [-1, 1]:
		var post := bank + across * side * 5
		canvas.draw_rect(Rect2(post - Vector2(2, 3), Vector2(5, 6)), Color("20171f"))
		canvas.draw_rect(Rect2(post - Vector2(1, 2), Vector2(3, 4)), Color("68403b"))
		canvas.draw_rect(Rect2(post - Vector2(1, 2), Vector2(3, 1)), Color("dc8846"))

	var pool := bank - along * 2
	canvas.draw_circle(pool, 3.5, Color("eb511b"))
	canvas.draw_circle(pool, 2.2, Color("ffae31"))
	canvas.draw_line(pool - along * 3, bank + along * 2, Color("ffdd75").lerp(Color("ffffe0"), heat), 1)


static func _lining(canvas: CanvasItem, start: Vector2, end: Vector2) -> void:
	var along := start.direction_to(end)
	var edge := along.orthogonal() * 4
	for j in range(2, int(start.distance_to(end)), 5):
		var point := start + along * j
		for side: int in [-1, 1]:
			var stone := (point + edge * side - Vector2.ONE).round()
			canvas.draw_rect(Rect2(stone, Vector2(3, 3)), Color("302736"))
			canvas.draw_rect(Rect2(stone, Vector2(2, 1)), Color("a16a50"))
