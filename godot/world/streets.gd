extends RefCounted

const Rules = preload("res://sim/rules.gd")
const COTTAGES := preload("res://art/cottages.png")
const SURFACES := preload("res://art/streets.png")
const SMOKE := [Vector2(39, 0), Vector2(17, 6), Vector2(45, 1)]
const DOORS := ["house", "tavern", "barracks", "archery", "chapel", "woodcutter_hut"]
const DOORSTEP := Vector2(0, 15)
const SPAN := 2 * Rules.TILE
const DECAL := Vector2(96, 96)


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


static func firebox(canvas: CanvasItem, pos: Vector2, attack: float, opacity: float) -> void:
	# The trough runs under the sprite. Its last few pixels climb the forge plinth.
	var mouth := pos + Vector2(8, 3)
	var heat := smoothstep(0, 0.18, attack)
	canvas.draw_rect(Rect2(mouth, Vector2(6, 8)), Color("19141a", opacity))
	canvas.draw_rect(Rect2(mouth + Vector2(1, 0), Vector2(4, 8)), Color(Color("82261b").lerp(Color("ff7117"), heat), opacity))
	canvas.draw_rect(Rect2(mouth + Vector2(2, 0), Vector2(2, 8)), Color(Color("e0551b").lerp(Color("fff399"), heat), opacity))


static func draw(canvas: CanvasItem, run: Dictionary, view: Rect2) -> void:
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
				_channel(canvas, pos, Vector2(bank.x, bank.y), building.get("attack", 0))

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


static func _channel(canvas: CanvasItem, pos: Vector2, bank: Vector2, attack: float) -> void:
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
	path.append(pos + Vector2(11, 6))

	var heat := smoothstep(0, 0.18, attack)
	if heat:
		canvas.draw_polyline(path, Color("ff5917", 0.24 * heat), 14)
	canvas.draw_polyline(path, Color("1b141d"), 7)
	for i in range(1, path.size()):
		_lining(canvas, path[i - 1], path[i])
	canvas.draw_polyline(path, Color("574451").lerp(Color("b14426"), heat), 5)
	canvas.draw_polyline(path, Color("882b19").lerp(Color("ff861d"), heat), 3)
	canvas.draw_polyline(path, Color("d75822").lerp(Color("fffca5"), heat), 1)


static func _lining(canvas: CanvasItem, start: Vector2, end: Vector2) -> void:
	var along := start.direction_to(end)
	var edge := along.orthogonal() * 3
	for j in range(2, int(start.distance_to(end)), 5):
		var point := start + along * j
		for side: int in [-1, 1]:
			var stone := (point + edge * side - Vector2.ONE).round()
			canvas.draw_rect(Rect2(stone, Vector2(3, 3)), Color("302736"))
			canvas.draw_rect(Rect2(stone, Vector2(2, 1)), Color("766879"))
