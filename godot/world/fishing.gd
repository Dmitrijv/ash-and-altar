extends RefCounted

const Rules = preload("res://sim/rules.gd")
const BOAT = preload("res://art/rowboat.png")
const BOAT_ENDS = preload("res://art/rowboat-ends.svg")
const SLIPWAY = preload("res://art/slipway.png")
const SLIPWAY_FRAME = {Vector2.LEFT: 0, Vector2.RIGHT: 1, Vector2.UP: 2, Vector2.DOWN: 3}
const FOAM = Color("d7fff1")
const SILVER = Color("87d9d4")
const SALMON = Color("ff9655")
const SCHOOL_FADE = 1.0
const FIN_ORBIT = Vector2(12, 6)
const STRUGGLE_START = Rules.CAST_TIME - 3.0
const BOBBER_LEAD = 12.0

const SCHOOL_FISH = preload("res://art/fish-schools.svg")
const FISH_FRAME := Vector2(14, 8)
enum Species { MINNOW, SHINER, PERCH, MACKEREL, CHAR, GRAYLING, SAND_LANCE, HERRING, STICKLEBACK, CISCO, TROUT }
const HABITATS := {
	"valley": {
		"bank": [Species.MINNOW, Species.PERCH], "open": [Species.SHINER, Species.PERCH],
	},
	"salt_coast": {
		"bank": [Species.SAND_LANCE, Species.HERRING], "open": [Species.HERRING, Species.MACKEREL],
	},
	"frostmere": {
		"bank": [Species.STICKLEBACK, Species.CHAR], "open": [Species.CISCO, Species.CHAR],
	},
	"riverlands": {
		"bank": [Species.MINNOW, Species.GRAYLING], "open": [Species.TROUT, Species.GRAYLING],
	},
}
const MINNOW_OFFSETS := [Vector2(-6, -5), Vector2(5, -5), Vector2.ZERO, Vector2(-7, 5), Vector2(4, 5)]
const HERRING_OFFSETS := [Vector2(-2, -6), Vector2(-7, 0), Vector2(6, 0), Vector2(2, 6)]

static var _fin_shape := PackedVector2Array([
	Vector2(-8, 0), Vector2(-5, -4), Vector2(-4, -8), Vector2(-5, -14),
	Vector2(0, -12), Vector2(4, -9), Vector2(7, -5), Vector2(9, 0),
])
static var _fin_edge := _fin_shape.slice(3)
static var _fin_highlight := PackedVector2Array([
	Vector2(-2, -11), Vector2(3, -8), Vector2(7, -1), Vector2(1, -3),
])
static var _sturgeon := PackedVector2Array([
	Vector2(-12, 0), Vector2(-8, -4), Vector2(-11, -11), Vector2(-6, -10),
	Vector2(0, -6), Vector2(8, -5), Vector2(13, -2), Vector2(13, 0),
])
static var _ridge := PackedVector2Array([
	Vector2(-10, -10), Vector2(-6, -9), Vector2(-1, -5), Vector2(1, -7),
	Vector2(3, -5), Vector2(5, -6), Vector2(7, -4), Vector2(9, -5), Vector2(12, -2),
])


static func _fish(c: CanvasItem, at: Vector2, facing: int, color: Color, alpha := 1.0) -> void:
	var p := at.round()
	var dark := Color("14364a", alpha)
	color.a = alpha
	c.draw_rect(Rect2(p - Vector2(3, 1), Vector2(7, 4)), dark)
	c.draw_rect(Rect2(p - Vector2(3, 0), Vector2(7, 1)), color)
	c.draw_rect(Rect2(p - Vector2(2, 1), Vector2(5, 3)), color)
	c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 1)), Color(FOAM, alpha))
	c.draw_rect(Rect2(p + Vector2(2 * facing, 0), Vector2.ONE), dark)
	c.draw_rect(Rect2(p + Vector2(-5 * facing, -2), Vector2(1, 5)), color)
	c.draw_rect(Rect2(p + Vector2(-4 * facing, -1), Vector2(1, 3)), color)


static func schools(c: CanvasItem, run: Dictionary, view: Rect2, time: float) -> void:
	var map: Dictionary = run.map
	var bounds := view.grow(Rules.TILE)
	var fork := Rules.Riverlands.salmon_run(run, Rules.salmon_soon(run))
	if fork:
		_salmon(c, map, fork, bounds, view.position, time)
	var change: Dictionary = map.schoolChange
	var fade := 1.0
	var incoming := -1
	if change:
		incoming = change.to
		fade = smoothstep(0, minf(SCHOOL_FADE, change.interval), run.elapsed - change.at)
		if fade < 1 and change.from >= 0:
			_school(c, run, change.from, bounds, view.position, time, 1 - fade)
	for cell: int in map.schools:
		if cell not in fork:
			_school(c, run, cell, bounds, view.position, time, fade if cell == incoming else 1.0)


static func _salmon(c: CanvasItem, map: Dictionary, fork: PackedInt32Array, bounds: Rect2,
		origin: Vector2, time: float) -> void:
	var cols: int = map.cols
	for cell in Rules.Riverlands.midstream(fork, cols):
		var x := cell % cols
		var center := (Vector2(x, cell / cols) + Vector2(0.5, 0.5)) * Rules.TILE
		if not bounds.has_point(center):
			continue
		var phase := fposmod(time * 0.85 + x * 0.38, 1.0)
		var t := minf(phase / 0.68, 1.0)
		var pos := center + Vector2(9 - 18 * t, 5 * sin(x * 2))
		var splash := 1.0 - smoothstep(0.68, 1.0, phase)
		c.draw_set_transform(pos - origin, 0, Vector2(1, 0.35))
		c.draw_arc(Vector2.ZERO, 6 + 12 * (1 - splash), 0, TAU, 15, Color(FOAM, 0.8 * splash), 2)
		if t < 1:
			var height := 4 * t * (1 - t) * (13 + x % 5)
			c.draw_set_transform(pos - origin - Vector2(0, height), (0.5 - t) * 1.7, Vector2(1.7, 1.5))
			_fish(c, Vector2.ZERO, -1, SALMON)
		else:
			for i in 4:
				var spray := Vector2((i - 1.5) * 10, -(i % 2 + 1) * 21 * splash) * (1 - splash)
				c.draw_rect(Rect2(spray, Vector2(2, 5)), Color(FOAM, splash))
	c.draw_set_transform(-origin)


static func school_species(map: Dictionary, cell: int) -> Species:
	var habitat: Dictionary = HABITATS[map.get("biome", "valley")]
	var choices: Array = habitat.bank if Rules.near_shore(map, cell) else habitat.open
	return choices[absi(hash(Vector2i(map.seed, cell))) % choices.size()]


static func _school(c: CanvasItem, run: Dictionary, cell: int, bounds: Rect2,
		origin: Vector2, time: float, alpha: float) -> void:
	var map: Dictionary = run.map
	var cols: int = map.cols
	var center := (Vector2(cell % cols, cell / cols) + Vector2(0.5, 0.5)) * Rules.TILE
	if not bounds.has_point(center) or alpha <= 0:
		return
	if cell in map.finCells:
		for p: Dictionary in run.people:
			if p.get("spot") == cell and p.work > STRUGGLE_START:
				center = _hooked_center(center, p)
				break
		_fin(c, center - origin, _fin_angle(time, cell), alpha, Rules.is_coast(map))
		return

	# Bias the animation toward open water without moving the fishing spot.
	var offset := Vector2.ZERO
	for next in Rules.neighbors(map, cell):
		if map.tiles[next] == "water":
			var water := Rules.cell_center(map, next)
			offset += Vector2(water.x, water.y) - center

	var species := school_species(map, cell)
	var speed := 1.0 + (cell % 7) * 0.05
	var t := time * speed + cell % 97
	var direction := -1 if cell & 1 else 1
	_shoal(c, center + offset * 0.25 - origin, species, t, direction, Color(Color.WHITE, alpha))


static func _shoal(c: CanvasItem, center: Vector2, species: Species, t: float, direction: int, tint: Color) -> void:
	var leaping := species in [Species.SHINER, Species.TROUT]
	var count := 3 if leaping or species == Species.CISCO else 2
	c.draw_set_transform(center, 0, Vector2(1, 0.55))
	for i in count:
		var start := direction * t * 0.8 + i * TAU / count
		var radius := 14.0 + 1.5 * sin(t * 2 + i)
		c.draw_arc(Vector2.ZERO, radius, start, start + 1.4, 12, Color("9ae6e29c") * tint, 1.6, true)
		c.draw_arc(Vector2.ZERO, radius + 3, start + 0.4, start + 1.2, 8, Color("d0fff681") * tint, 1, true)

	if species in [Species.MINNOW, Species.STICKLEBACK, Species.HERRING, Species.SAND_LANCE]:
		var offsets := HERRING_OFFSETS if species in [Species.HERRING, Species.SAND_LANCE] else MINNOW_OFFSETS
		for i in offsets.size():
			var phase := t * 1.9 - i * 0.12
			var drift := Vector2(5 * sin(phase), 1.2 * sin(phase * 2 + i * 0.6))
			_swim(c, species, center + offsets[i] + drift, cos(phase), phase, tint)
		return

	for i in count:
		var angle := t * (1.45 if leaping else 1.0) + i * TAU / count
		var orbit := Vector2.from_angle(angle)
		var pos := center + Vector2(9 * direction, 5) * orbit
		if leaping and orbit.y < -0.8:
			c.draw_set_transform(pos.round(), 0)
			c.draw_rect(Rect2(-2, 1, 4, 1), FOAM * tint)
			pos.y -= (-orbit.y - 0.8) * 30
		_swim(c, species, pos, -orbit.y * direction, angle, tint)


static func _swim(c: CanvasItem, species: Species, pos: Vector2, heading: float, phase: float, tint: Color) -> void:
	var tail := floori(phase * 5) & 1
	var source := Rect2(Vector2(species, tail) * FISH_FRAME, FISH_FRAME)
	c.draw_set_transform(pos.round(), 0, Vector2(-1 if heading < 0 else 1, 1))
	c.draw_texture_rect_region(SCHOOL_FISH, Rect2(-FISH_FRAME / 2, FISH_FRAME), source, tint)


static func _fin_angle(time: float, cell: int) -> float:
	return time * 1.35 + cell


static func _hooked_center(center: Vector2, p: Dictionary) -> Vector2:
	# Pull away from the boat so the bobber clears the rower on the near turn.
	var away := (center - Vector2(p.x, p.y)).normalized()
	return center + away * 8 * smoothstep(0, 0.4, p.work - STRUGGLE_START)


static func _fin(c: CanvasItem, center: Vector2, angle: float, alpha: float, coastal: bool) -> void:
	var tint := Color(1, 1, 1, alpha)
	var radius := FIN_ORBIT.x
	c.draw_set_transform(center, 0, Vector2(1, FIN_ORBIT.y / radius))
	c.draw_arc(Vector2.ZERO, radius, angle - 1.2, angle + 0.6, 14, Color("091829b0") * tint, 9, true)
	for side in [-1, 1]:
		c.draw_arc(Vector2.ZERO, radius + side * 4, angle - 2.4, angle, 16, Color("87d9d499") * tint, 1.5, true)
		c.draw_arc(Vector2.ZERO, radius + side * 3, angle - 1, angle + 0.2, 10, FOAM * tint, 1.5, true)

	var heading := -sin(angle)
	var width := lerpf(0.35, 1.0, absf(heading))
	var pos := center + FIN_ORBIT * Vector2.from_angle(angle)
	c.draw_set_transform(pos.round(), 0, Vector2(-width if heading < 0 else width, 1) * 0.8)
	if coastal:
		c.draw_colored_polygon(_fin_shape, Color("0d1928") * tint)
		c.draw_colored_polygon(_fin_highlight, Color("487791") * tint)
		c.draw_polyline(_fin_edge, Color("bdeae6") * tint, 1.5)
	else:
		c.draw_colored_polygon(_sturgeon, Color("16232a") * tint)
		c.draw_polyline(_ridge, Color("e4d7a6") * tint, 2)
	c.draw_rect(Rect2(-10, -1, 21, 2), SILVER * tint)
	c.draw_rect(Rect2(3, -2, 7, 2), FOAM * tint)
	c.draw_rect(Rect2(-7, 1, 10, 1), FOAM * tint)


static func _pull(map: Dictionary, p: Dictionary) -> float:
	var struggle: float = p.work - STRUGGLE_START
	if struggle <= 0 or p.spot not in map.finCells or p.spot not in map.schools:
		return 0.0
	return smoothstep(0, 0.3, struggle) * (0.65 + 0.35 * sin(struggle * 12))


static func boat(c: CanvasItem, pos: Vector2, frame: int, front: bool) -> void:
	var source := Rect2(frame * 64, 72 if front else 0, 64, 72)
	c.draw_texture_rect_region(BOAT, Rect2(pos - Vector2(32, 54), source.size), source)


static func heading(map: Dictionary, p: Dictionary) -> Vector2:
	if not p.moving:
		return Vector2.ZERO
	var goal := Rules.cell_center(map, p.voyage[p.leg])
	var delta := Vector2(goal.x - p.x, goal.y - p.y)
	# The interpolated position can still be on the previous leg at a turn.
	if absf(delta.x) > absf(delta.y):
		return Vector2(signf(delta.x), 0)
	return Vector2(0, signf(delta.y))


static func _oars(c: CanvasItem, reach: float, pulling: bool) -> void:
	for side: int in [-1, 1]:
		var lock := Vector2(9 * side, -5)
		var blade := Vector2(20 * side, -1 + roundf(6 * reach))
		if not pulling:
			blade.y -= 2
		var hand := (lock + (lock - blade) * 0.5).round()
		c.draw_line(hand, blade, Color("291b20"), 3)
		c.draw_line(hand, blade, Color("edb563"), 1)
		c.draw_rect(Rect2(hand - Vector2.ONE, Vector2(2, 2)), Color("f5bd83"))
		var depth := 4 if pulling else 3
		c.draw_rect(Rect2(blade - Vector2(3, 2), Vector2(6, depth)), Color("4a2929"))
		c.draw_rect(Rect2(blade - Vector2(2, 1), Vector2(4, depth - 2)), Color("c18043"))
		if pulling:
			c.draw_rect(Rect2(blade + Vector2(-4, 1), Vector2(8, 1)), SILVER)
			c.draw_rect(Rect2(blade + Vector2(4 * side, -1), Vector2.ONE), FOAM)


static func rowboat(c: CanvasItem, run: Dictionary, p: Dictionary, pos: Vector2,
		sheet: Texture2D, body: Rect2, food: Rect2) -> void:
	var dir := heading(run.map, p)
	var frame := floori(run.elapsed * 8) % 8 if p.moving else 0
	var reach := cos(frame * TAU / 8)
	var dest := Rect2(-32, -54, 64, 72)
	if dir.y:
		c.draw_set_transform(pos)
		var hull := Rect2(0 if dir.y < 0 else 64, 0, 64, 72)
		c.draw_texture_rect_region(BOAT_ENDS, dest, hull)
		body.size.y = 50 # Hide the settler's legs below the bench.
		var seat := Vector2(0, 3 - roundf(dir.y * reach))
		c.draw_texture_rect_region(sheet, Rect2(dest.position + seat, body.size), body)
		if p.carrying:
			c.draw_texture_rect_region(sheet, Rect2(dest.position + Vector2(-7, 11), food.size), food)
		_oars(c, dir.y * reach, frame > 0 and frame <= 4)
		return

	# The painted blades sweep left on the drive. Mirror the whole boat going west.
	var scale := Vector2(-1 if dir.x < 0 else 1, 1)
	c.draw_set_transform(pos, 0, scale)
	boat(c, Vector2.ZERO, frame, false)
	if p.carrying:
		c.draw_texture_rect_region(sheet, Rect2(dest.position + Vector2(-14, 2), food.size), food)
	if dir.x:
		c.draw_set_transform(pos + Vector2(6 * dir.x, 2), -0.16 * dir.x * reach, Vector2(-dir.x, 1))
	else:
		c.draw_set_transform(pos, -0.24 * p.facing * _pull(run.map, p), Vector2(p.facing, 1))
	c.draw_texture_rect_region(sheet, dest, body)
	c.draw_set_transform(pos, 0, scale)
	boat(c, Vector2.ZERO, frame, true)
	if dir.x:
		var hand := Vector2(6 - roundf(2 * reach), -9)
		c.draw_line(Vector2(5, -5), hand, Color("edb563"), 1)
		c.draw_rect(Rect2(hand - Vector2.ONE, Vector2(2, 2)), Color("f5bd83"))


static func slipway(c: CanvasItem, pos: Vector2, side: Vector2, scale_by := 1.0) -> void:
	var source := Rect2(SLIPWAY_FRAME[side] * 64, 0, 64, 72)
	var dst := Rect2(pos - Vector2(32, 54) * scale_by, source.size * scale_by)
	c.draw_texture_rect_region(SLIPWAY, dst, source)


static func docks(c: CanvasItem, s: Dictionary, time: float) -> void:
	for hut: Dictionary in s.buildings:
		if hut.kind != "fishery" or hut.level < 2:
			continue
		var dock := Rules.Fishing.landing(s.map, hut)
		var bank := Rules.cell_center(s.map, dock.bank)
		var berth := Rules.cell_center(s.map, dock.spot)
		var pos := Vector2(berth.x, berth.y)
		var side := (pos - Vector2(bank.x, bank.y)) / Rules.TILE
		slipway(c, pos, side)
		if not hut.get("boat", false):
			continue
		var p: Variant = Rules.worker(s, hut)
		if p and p.has("voyage"):
			continue
		# Moor alongside the angled ramp when the roof hides the north bank.
		if side == Vector2.UP:
			pos += Vector2(8, -6)
		pos.y += roundf(sin(time * 2))
		boat(c, pos, 0, false)
		boat(c, pos, 0, true)


static func cast(c: CanvasItem, map: Dictionary, p: Dictionary, time: float) -> void:
	var point := Rules.cell_center(map, p.spot)
	var at := Vector2(p.x, p.y).round()
	var float_pos := Vector2(point.x, point.y)
	var hand := at + Vector2(p.facing * 4, -10)
	var pull := _pull(map, p)
	if pull:
		hand.x -= p.facing * 2 * pull
		float_pos = _hooked_center(float_pos, p)
		# Follow the mouth along the tangent of the fin's elliptical path.
		var phase := _fin_angle(time, p.spot)
		var fin := FIN_ORBIT * Vector2.from_angle(phase)
		var forward := (FIN_ORBIT * Vector2.from_angle(phase + PI / 2)).normalized()
		float_pos += (fin + forward * BOBBER_LEAD) * smoothstep(0, 0.3, p.work - STRUGGLE_START)
	var progress := smoothstep(0.0, 0.38, p.work)
	var lift := smoothstep(Rules.CAST_TIME - 0.4, Rules.CAST_TIME, p.work)
	var angle := lerpf(-1.85, -0.75, progress) - maxf(lift, pull) * 0.6
	var tip := hand + Vector2(p.facing * 17 * cos(angle), 17 * sin(angle))
	var curve := Vector2(-p.facing * 3 * pull, -1.5 - 1.5 * pull)
	var rod := PackedVector2Array([hand, hand.lerp(tip, 0.7) + curve, tip])
	c.draw_polyline(rod, Color("321b14"), 2.5)
	c.draw_polyline(rod, Color("f6c171"), 1.1)
	float_pos = tip.lerp(float_pos, progress) - Vector2.UP * sin(time * 4)
	var bend := tip.lerp(float_pos, 0.5) + Vector2.DOWN * 2 * (1 - pull)
	c.draw_polyline(PackedVector2Array([tip, bend, float_pos]), Color("e4f9efcb"), 1, true)
	var bob := float_pos.round()
	c.draw_rect(Rect2(bob + Vector2(-4, 0), Vector2(8, 1)), SILVER)
	c.draw_rect(Rect2(bob + Vector2(-2, -4), Vector2(4, 4)), Color("481d23"))
	c.draw_rect(Rect2(bob + Vector2(-1, -3), Vector2(2, 3)), Color("ff5834"))
	c.draw_rect(Rect2(bob + Vector2(-1, -4), Vector2(2, 1)), FOAM)


static func landed(c: CanvasItem, start: Vector2, end: Vector2, fraction: float, color: Color) -> void:
	var at := start.lerp(end, fraction) + Vector2.UP * (sin(PI * fraction) * 23 + fraction * 10)
	_fish(c, at, -1 if end.x < start.x else 1, color)
	for i in 5:
		var offset := Vector2((i - 2) * fraction * 8, -sin(fraction * PI) * (4 + i % 2 * 4))
		c.draw_rect(Rect2((start + offset).round(), Vector2(2, 2)), FOAM)
