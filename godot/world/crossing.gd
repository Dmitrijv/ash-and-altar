extends RefCounted

const Rules = preload("res://sim/rules.gd")
const SHEET := preload("res://art/crossing.svg")
const CELL := Vector2(64, 72)
const PIVOT := Vector2(32, 54)
const TOWER_SCALE := 2
const TOWER_HEIGHT := PIVOT.y * TOWER_SCALE
const JETTY_BASE := 12
const JETTY_STEP := 28
const COATS := [Color("56d7d2"), Color("c49eff"), Color("ffda66")]
const LAMP_HEIGHT := 38 * TOWER_SCALE
enum {
	RUIN, TOWER, JETTY, SKIFF, RAIL, MARKER,
	SAIL, FLAG, FOLDED_FLAG, ADULT, ADULT_BACK, COAT,
	CHILD, CHILD_BACK, CLOAK, SATCHEL, LEFT_BOOT, RIGHT_BOOT,
}


static func sprite(canvas: CanvasItem, frame: int, point: Vector2, opacity := 1.0, zoom := 1, tint := Color.WHITE) -> void:
	var dst := Rect2(point - PIVOT * zoom, CELL * zoom)
	var src := Rect2(Vector2(frame % 6, floori(frame / 6.0)) * CELL, CELL)
	canvas.draw_texture_rect_region(SHEET, dst, src, Color(tint, opacity))


static func tower(canvas: CanvasItem, s: Dictionary, point: Vector2, opacity := 1.0, zoom := TOWER_SCALE) -> void:
	if not Rules.beacon_built(s):
		sprite(canvas, RUIN, point, opacity, zoom)
		return
	sprite(canvas, TOWER, point, opacity, zoom)
	if not Rules.beacon_lit(s):
		canvas.draw_rect(Rect2(point + Vector2(-4, -40) * zoom, Vector2(8, 6) * zoom), Color("252331", opacity))
		for x in [-3, 0]:
			canvas.draw_rect(Rect2(point + Vector2(x, -39) * zoom, Vector2(2, 4) * zoom), Color("586478", opacity))
		return
	if s.day > Rules.NIGHTS:
		return
	for i in range(s.beacon.departed, s.beacon.rescued):
		var window := point + Vector2(-5 + 4 * i, -19) * zoom
		canvas.draw_rect(Rect2(window, Vector2(2, 4) * zoom), Color(Color("ff8e27"), opacity))
		canvas.draw_rect(Rect2(window + Vector2.DOWN * zoom, Vector2(2, 2) * zoom), Color(Color("fff7a4"), opacity))


static func _mooring(s: Dictionary) -> Vector2:
	# Berth beside the tower in open water. On a narrow inlet extend the pier past the roof.
	var cols: int = s.map.cols
	var base: int = s.beacon.cell
	var east := base % cols < cols - 1
	var west := base % cols > 0
	for row in range(1, 9):
		var cell := base - row * cols
		east = east and s.map.tiles[cell + 1] == "water"
		west = west and s.map.tiles[cell - 1] == "water"
	if east or west:
		return Vector2(34 if east else -34, JETTY_BASE - 3 * JETTY_STEP)
	return Vector2(0, JETTY_BASE - 5 * JETTY_STEP)


static func landing(canvas: CanvasItem, s: Dictionary, point: Vector2, time: float) -> void:
	var mooring := _mooring(s)
	for y in range(JETTY_BASE, int(mooring.y) + JETTY_STEP, -JETTY_STEP):
		sprite(canvas, JETTY, point + Vector2(mooring.x, y))

	var lamp := point + Vector2.UP * LAMP_HEIGHT
	var sweep := roundf(sin(time * 0.65) * 55)
	for i in range(1, 21):
		var end := lamp + Vector2(roundf(sweep * i / 20), -i * 4)
		canvas.draw_rect(Rect2(end - Vector2(i, 0), Vector2(i * 2, 4)), Color(1, 0.89, 0.48, (21 - i) * 0.014))

	var light: Dictionary = s.beacon
	var loading: bool = Rules.crossing_tonight(s) and light.departed < Rules.FAMILIES.size()
	if not light.pending and not loading:
		return
	canvas.draw_arc(point, Rules.ESCORT_RANGE, 0, TAU, 96, Color("ffe6ada8"))
	if loading and Rules.night(s):
		canvas.draw_arc(point, Rules.CONTEST_RANGE, 0, TAU, 96, Color("ff947ba8"))


static func traffic(canvas: CanvasItem, s: Dictionary, view: Rect2, time: float) -> void:
	var light: Dictionary = s.beacon
	if not light.pending and (not Rules.crossing_tonight(s) or light.departed == Rules.FAMILIES.size()):
		return
	var pos := Rules.beacon_position(s)
	var point := Vector2(pos.x, pos.y)
	if not view.grow(220).has_point(point):
		return
	var mooring := _mooring(s)
	if light.pending:
		var distance: float = 1 - light.pending.progress / Rules.RESCUE_SECONDS
		var underway := Rules.beacon_issue(s).is_empty()
		_skiff(canvas, point + mooring, light.rescued, time, distance * 88, 1.0, int(underway))
		return
	var until: float = Rules.DUSK + light.departed * Rules.BOARD_INTERVAL - s.clock
	if until > 0 and light.departed:
		if until < 6:
			_skiff(canvas, point + mooring, light.departed, time, 88 * until / 6, minf(1, 6 - until), 1, 0)
		return
	_transfer(canvas, point, mooring, time, light.departed, light.boarding / Rules.BOARD_SECONDS, true)


static func _traveler(canvas: CanvasItem, pos: Vector2, family: int, small: bool,
		back: bool, opacity: float, stride := 0.0) -> void:
	var foot := roundf(sin(stride) * 1.5)
	sprite(canvas, LEFT_BOOT, pos + Vector2(0, minf(foot, 0)), opacity)
	sprite(canvas, RIGHT_BOOT, pos + Vector2(-int(small), minf(-foot, 0)), opacity)
	pos.y -= int(absf(foot) > 0)
	if small:
		sprite(canvas, CHILD_BACK if back else CHILD, pos, opacity)
		sprite(canvas, CLOAK, pos, opacity, 1, COATS[(family + 1) % COATS.size()])
	else:
		sprite(canvas, ADULT_BACK if back else ADULT, pos, opacity)
		sprite(canvas, COAT, pos, opacity, 1, COATS[family])
		if back:
			sprite(canvas, SATCHEL, pos, opacity)


static func _wake(canvas: CanvasItem, pos: Vector2, time: float, direction: int, opacity: float) -> void:
	for side in [-1, 1]:
		for i in 9:
			var f := fposmod(time * 0.88 + i / 9.0, 1.0)
			var x: float = side * (13 + f * 13 + sin(i * 5 + time * 4) * 2)
			var y: float = -direction * (f * 28 - 3)
			var size := Vector2(2 + i % 4, 1 + i % 2)
			var color := Color("ebffdb" if i % 3 else "7de7e8", opacity * (1 - f) * 0.85)
			canvas.draw_rect(Rect2(pos + Vector2(x, y).round() - Vector2(floorf(size.x / 2), 0), size), color)


static func _skiff(canvas: CanvasItem, berth: Vector2, family: int, time: float,
		distance: float, opacity: float, direction: int, passengers := 3) -> void:
	var pos := berth + Vector2(sin(distance / 26.0) * 5, -distance + sin(time * 2.4)).round()
	if direction:
		_wake(canvas, pos, time, direction, opacity)
	sprite(canvas, SKIFF, pos, opacity)
	var rig := pos + Vector2(roundf(sin(time * 1.9)), 0)
	sprite(canvas, SAIL, rig, opacity)
	sprite(canvas, FLAG if sin(time * 7) > 0 else FOLDED_FLAG, rig, opacity)
	if passengers & 1:
		_traveler(canvas, pos + Vector2(-6, 6), family, false, false, opacity)
	if passengers & 2:
		_traveler(canvas, pos + Vector2(6, 6), family, true, false, opacity)
	sprite(canvas, RAIL, pos, opacity)


static func _transfer(canvas: CanvasItem, point: Vector2, mooring: Vector2, time: float,
		family: int, progress: float, boarding: bool) -> void:
	# Follow the saved boarding clock so a contested landing stops both walkers.
	var first := smoothstep(0.01, 0.74, progress)
	var second := smoothstep(0.26, 0.99, progress)
	var passengers := int(first >= 1.0) + 2 * int(second >= 1.0)
	var cast_off := 0.0 if boarding else 1 - smoothstep(0, 0.36, progress)
	var opacity := 1.0 - smoothstep(0.7, 1, cast_off)
	_skiff(canvas, point + mooring, family, time, 48 * cast_off, opacity, -int(cast_off > 0), passengers)
	for i in 2:
		var f := first if i == 0 else second
		if f <= 0 or f >= 1:
			continue
		var x := mooring.x * smoothstep(0.0, 0.31, f) + (6 if i else -6) * smoothstep(0.91, 1, f)
		var y := lerpf(14, mooring.y + 6, clampf((f - 0.22) / 0.78, 0, 1))
		var pos := point + Vector2(x, y).round()
		var fade := smoothstep(0, 0.12, f)
		if not mooring.x:
			fade *= smoothstep(0.90, 0.97, f) + 1 - smoothstep(0.16, 0.27, f)
		canvas.draw_rect(Rect2(pos - Vector2(5, 1), Vector2(10, 2)), Color("112033", 0.45 * fade))
		_traveler(canvas, pos, family, i == 1, boarding, fade, f * TAU * 8)


static func voyage(canvas: CanvasItem, s: Dictionary, kind: String, point: Vector2, progress: float, time: float) -> void:
	var mooring := _mooring(s)
	if kind == "departure":
		var fade := 1.0 - smoothstep(0.74, 1, progress)
		var distance := 112 * progress * (0.4 + 0.6 * progress)
		_skiff(canvas, point + mooring, s.beacon.departed - 1, time, distance, fade, -1)
	else:
		_transfer(canvas, point, mooring, time, s.beacon.rescued - 1, 1 - progress, false)
