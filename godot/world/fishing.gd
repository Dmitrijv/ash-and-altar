extends RefCounted

const Rules = preload("res://sim/rules.gd")
const BOAT = preload("res://art/rowboat.png")
const SLIPWAY = preload("res://art/slipway.png")
const SLIPWAY_FRAME = {Vector2.LEFT: 0, Vector2.RIGHT: 1, Vector2.UP: 2, Vector2.DOWN: 3}
const FOAM = Color("d7fff1")
const SILVER = Color("87d9d4")


static func _fish(c: CanvasItem, at: Vector2, facing: int, color: Color) -> void:
	var p := at.round()
	var dark := Color("14364a")
	c.draw_rect(Rect2(p - Vector2(3, 1), Vector2(7, 4)), dark)
	c.draw_rect(Rect2(p - Vector2(3, 0), Vector2(7, 1)), color)
	c.draw_rect(Rect2(p - Vector2(2, 1), Vector2(5, 3)), color)
	c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 1)), FOAM)
	c.draw_rect(Rect2(p + Vector2(2 * facing, 0), Vector2.ONE), dark)
	c.draw_rect(Rect2(p + Vector2(-5 * facing, -2), Vector2(1, 5)), color)
	c.draw_rect(Rect2(p + Vector2(-4 * facing, -1), Vector2(1, 3)), color)


static func schools(c: CanvasItem, map: Dictionary, view: Rect2, time: float) -> void:
	var bounds := view.grow(18)
	for cell: int in map.schools:
		var point := Rules.cell_center(map, cell)
		var center := Vector2(point.x, point.y)
		if not bounds.has_point(center):
			continue
		var t := time * 1.65 + cell
		c.draw_set_transform(center - view.position, 0, Vector2(1, 0.53))
		for i in 3:
			var start := t * 0.65 + i * TAU / 3
			var radius := 13.0 + 1.5 * sin(t * 2 + i)
			c.draw_arc(Vector2.ZERO, radius, start, start + 1.4, 12, Color("9ae6e2b9"), 1.6, true)
			c.draw_arc(Vector2.ZERO, radius + 3, start + 0.4, start + 1.2, 8, Color("d0fff695"), 1, true)
		c.draw_set_transform(-view.position)
		for i in 3:
			var angle := t + i * TAU / 3
			var leap := maxf(0.0, sin(t * 1.7 + i * 4) - 0.75) * 24
			var at := center + Vector2(8 * cos(angle), 5 * sin(angle) - leap)
			_fish(c, at, -1 if sin(angle) > 0 else 1, Color("ffe198") if leap else SILVER)
			var bubble := center + Vector2(10 * sin(angle * 2), 5 * cos(angle * 2))
			c.draw_rect(Rect2(bubble.round(), Vector2.ONE * (2 if leap else 1)), FOAM)


static func boat(c: CanvasItem, pos: Vector2, frame: int, front: bool) -> void:
	var source := Rect2(frame * 64, 72 if front else 0, 64, 72)
	c.draw_texture_rect_region(BOAT, Rect2(pos - Vector2(32, 54), source.size), source)


static func slipway(c: CanvasItem, pos: Vector2, side: Vector2, scale_by := 1.0) -> void:
	var source := Rect2(SLIPWAY_FRAME[side] * 64, 0, 64, 72)
	var dst := Rect2(pos - Vector2(32, 54) * scale_by, source.size * scale_by)
	c.draw_texture_rect_region(SLIPWAY, dst, source)


static func docks(c: CanvasItem, s: Dictionary, time: float) -> void:
	for hut: Dictionary in s.buildings:
		if hut.kind != "fishery" or hut.level < 2:
			continue
		var berth := Rules.cell_center(s.map, Rules.Fishing.berth(s.map, hut))
		var pos := Vector2(berth.x, berth.y)
		var side := (pos - Vector2(Rules.center(hut.x), Rules.center(hut.y))) / Rules.TILE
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
	var progress := smoothstep(0.0, 0.38, p.work)
	var lift := smoothstep(Rules.CAST_TIME - 0.4, Rules.CAST_TIME, p.work)
	var angle := lerpf(-1.85, -0.75, progress) - lift * 0.6
	var tip := hand + Vector2(p.facing * 17 * cos(angle), 17 * sin(angle))
	var rod := PackedVector2Array([hand, hand.lerp(tip, 0.7) + Vector2.UP * 1.5, tip])
	c.draw_polyline(rod, Color("321b14"), 2.5)
	c.draw_polyline(rod, Color("f6c171"), 1.1)
	float_pos = tip.lerp(float_pos, progress) - Vector2.UP * sin(time * 4)
	var bend := tip.lerp(float_pos, 0.5) + Vector2.DOWN * 2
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
