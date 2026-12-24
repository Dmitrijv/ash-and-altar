extends RefCounted

const Rules = preload("res://sim/rules.gd")
const TYPE = preload("res://art/fonts/jersey10.ttf")
const GOLD := Color("ffdb79")
const INK := Color("181528")
const MINT := Color("80f6ac")
const ICE := Color("9cecff")
const FIRE := Color("ff7936")
const HAND := Vector2(0, 10)

static var _rims: Dictionary[int, ArrayMesh] = {}


# Windups share four fixed radii. Tessellate their two concentric strokes once.
static func _rim(radius: int) -> ArrayMesh:
	if _rims.has(radius):
		return _rims[radius]
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for outer in [true, false]:
		var half := 1.25 if outer else 0.6
		var color := Color("451521b0") if outer else Color("ff6552e0")
		for i in 52:
			var dir := Vector2.from_angle(TAU * i / 51.0)
			var n := vertices.size()
			vertices.append(dir * (radius - half))
			vertices.append(dir * (radius + half))
			colors.append(color)
			colors.append(color)
			if i:
				indices.append_array(PackedInt32Array([n - 2, n - 1, n, n, n - 1, n + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_rims[radius] = mesh
	return mesh


static func _star(c: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	var center := at.round()
	c.draw_rect(Rect2(center - Vector2(size, 0), Vector2(2 * size + 1, 1)), color)
	c.draw_rect(Rect2(center - Vector2(0, size), Vector2(1, 2 * size + 1)), color)


static func _spike(c: CanvasItem, at: Vector2, dir: Vector2, length: float, width: float, color: Color) -> void:
	var side := dir.orthogonal() * width
	var tip := at + dir * length
	c.draw_colored_polygon(PackedVector2Array([at - side, at + side, tip]), color)


static func threats(c: CanvasItem, enemies: Array, t: float) -> void:
	for e: Dictionary in enemies:
		var feet := Vector2(e.x, e.y)
		if e.has("snare"):
			c.draw_arc(feet, 10, 0, TAU, 22, MINT, 1.5)
			for i in 6:
				var dir := Vector2.from_angle(i * TAU / 6)
				_spike(c, feet + dir * 10, dir, 5, 2, MINT)
		if e.get("stun", 0) > 0 and e.kind != "boar":
			for i in 3:
				var a := t * 7 + TAU * i / 3
				_star(c, feet + Vector2(9 * cos(a), 3 * sin(a) - 21), 2, GOLD)
		if not e.has("windup"):
			continue
		var area: Dictionary = e.windup
		var center := Vector2(area.x, area.y)
		var radius: float = area.radius
		var progress: float = 1 - area.left / area.duration
		var danger := Color("ff5550").lerp(Color("ffd195"), progress * progress)
		c.draw_mesh(_rim(int(radius)), null, Transform2D(0.0, center))
		c.draw_arc(center, maxf(1, radius * progress), 0, TAU, 52, Color(danger, 0.8), 1.5)
		for i in 4:
			var dir := Vector2.from_angle(i * PI / 2)
			_spike(c, center + dir * (radius + 7), -dir, 6, 4, danger)
		if e.kind == "wraith":
			c.draw_dashed_line(feet - Vector2(0, 12), center, Color("ff956fbb"), 1, 4)
			var orb := center - Vector2(0, 82 * (1 - progress))
			c.draw_line(orb, orb - Vector2(0, 18), Color("ff526199"), 4)
			c.draw_circle(orb, 5, Color("c82748"))
			_star(c, orb, 5, Color("ffe6ae"))


static func _lane(c: CanvasItem, start: Vector2, end: Vector2, width: float, color: Color) -> void:
	var side := (end - start).normalized().orthogonal() * width
	for edge: Vector2 in [side, -side]:
		c.draw_dashed_line(start + edge, end + edge, Color(INK, 0.8), 3, 5)
		c.draw_dashed_line(start + edge, end + edge, color, 1, 5)


static func aim(c: CanvasItem, s: Dictionary, dir: Vector2, glow: Texture2D) -> void:
	var h: Dictionary = s.hero
	if not dir and not h.cooldown:
		return
	var stats := Rules.hero_data(s)
	var origin := Vector2(h.x, h.y)
	var start := origin - HAND
	var drawn: float = h.get("drawTime", 0.0) / Rules.DRAW_TIME
	var ready := drawn == 1.0
	var tint := GOLD if ready else Color(stats.color)
	if h.cooldown > 0.00001 or drawn:
		var bar := (origin + Vector2(-13, 6)).round()
		var fill := drawn if drawn else 1.0 - clampf(h.cooldown / stats.delay, 0, 1)
		c.draw_rect(Rect2(bar - Vector2.ONE, Vector2(28, 5)), INK)
		c.draw_rect(Rect2(bar, Vector2(26 * fill, 3)), tint if drawn else Color("b4a893"))
		if ready:
			_star(c, bar + Vector2(13, 1), 4, Color.WHITE)
	if not dir or h.dash > 0:
		return

	var reach: float = stats.chargedRange if ready else stats.range
	var end := start + dir * reach
	var a := dir.angle()
	match h.kind:
		"warden":
			var angle := Rules.CUT_ANGLE if ready else Rules.SWEEP_ANGLE
			c.draw_arc(start, reach, a - angle, a + angle, 36, INK, 3)
			c.draw_arc(start, reach, a - angle, a + angle, 36, tint, 1.5)
			for edge: float in [a - angle, a + angle]:
				c.draw_line(start + Vector2.from_angle(edge) * (reach - 10), start + Vector2.from_angle(edge) * reach, tint, 2)
		"ember":
			var foe := Rules.bolt_target(s, origin, dir, 0, reach)
			if foe:
				end = Vector2(foe.x, foe.y) - HAND
			if ready:
				c.draw_arc(end, Rules.BLAST_RADIUS, 0, TAU, 48, INK, 3)
				c.draw_arc(end, Rules.BLAST_RADIUS, 0, TAU, 48, tint, 1.5)
			if start.distance_to(end) > 20:
				c.draw_dashed_line(start + dir * 16, end, tint, 2, 5)
		"cantor":
			_lane(c, start, end, Rules.ECHO_WIDTH if ready else Rules.NOTE_WIDTH, tint)
	var tip := start + dir * 21
	_spike(c, tip - dir * 5, dir, 11, 6, INK)
	_spike(c, tip - dir * 4, dir, 8, 4, tint)
	if ready:
		c.draw_texture_rect(glow, Rect2(tip, Vector2.ZERO).grow(18), false, Color(tint, 0.6))
		_star(c, end, 5, INK)
		_star(c, end, 3, Color.WHITE)


static func _firebolt(c: CanvasItem, bolt: Dictionary, glow: Texture2D) -> void:
	var dir := Vector2(bolt.dx, bolt.dy)
	var pos: Vector2 = Vector2(bolt.x, bolt.y) - HAND + dir * bolt.travel
	var r := 6 if bolt.charged else 3
	c.draw_texture_rect(glow, Rect2(pos, Vector2.ZERO).grow(r * 4), false, FIRE)
	_spike(c, pos, -dir, r * 5, r, FIRE)
	_spike(c, pos, -dir, r * 3, r - 1, GOLD)
	c.draw_circle(pos, r, GOLD)
	_star(c, pos, r - 1, Color("fffde6"))
	for i in 6:
		var p := pos - dir * (i * 4 + r) + dir.orthogonal() * sin(i * 8 + bolt.travel) * (i + 2)
		c.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(GOLD, 1 - i * 0.15))


static func fields(c: CanvasItem, h: Dictionary, t: float, glow: Texture2D) -> void:
	if h.has("bolt"):
		_firebolt(c, h.bolt, glow)
	if h.has("echo"):
		var start := Vector2(h.echo.x, h.echo.y) - HAND
		var end := start + Vector2(h.echo.dx, h.echo.dy) * Rules.HEROES.cantor.chargedRange
		_lane(c, start, end, Rules.ECHO_WIDTH, Color(ICE, 1 - h.echo.left))
	if h.has("field"):
		var center := Vector2(h.field.x, h.field.y)
		if h.kind == "ember":
			var r := Rules.FIREBREAK_RADIUS
			c.draw_texture_rect(glow, Rect2(center, Vector2.ZERO).grow(r), false, Color(FIRE, 0.55))
			c.draw_arc(center, r, 0, TAU, 60, Color(FIRE, 0.9), 1.5)
			for i in 42:
				var f := fposmod(t * 1.9 + i * 0.751, 1)
				var base := center + Vector2.from_angle(2.4 * i) * (r - (0 if i % 3 else i))
				var dir := Vector2(sin(t * 9 + i) * 0.35, -1)
				_spike(c, base, dir, 5 + (1 - f) * 10, 3.8, Color(FIRE, 0.82))
				_spike(c, base, dir, 4 + (1 - f) * 4, 2, GOLD)
				c.draw_rect(Rect2((base + dir * (11 + f * 13)).round(), Vector2(2, 2)), Color(GOLD, 1 - f))
		else:
			var r := Rules.VORTEX_RADIUS
			c.draw_arc(center, r, 0, TAU, 64, Color(ICE, 0.5), 1)
			for i in 5:
				var path := PackedVector2Array()
				for j in 28:
					var a := t * 3 + TAU * i / 5 + j * 0.087
					path.append(center + Vector2.from_angle(a) * (r - 2.8 * j))
				c.draw_polyline(path, Color("84b9ff52"), 4)
				c.draw_polyline(path, Color(ICE, 0.72), 1)
				_star(c, path[floori(fposmod(t * 1.6 + i * 0.3, 1) * path.size())], 3, Color.WHITE)
	if h.kind != "ember" or not h.has("ultimate"):
		return
	var target := Vector2(h.ultimate.x, h.ultimate.y)
	var progress: float = 1 - h.ultimate.tick / Rules.METEOR_TIME
	var fall := Vector2(-0.43 if h.ultimate.beats % 2 else 0.43, -1).normalized()
	var rock := target + fall * (1 - progress * progress) * 172
	c.draw_arc(target, Rules.METEOR_RADIUS, 0, TAU, 48, Color(GOLD, 0.65), 1.5)
	c.draw_texture_rect(glow, Rect2(rock, Vector2.ZERO).grow(42), false, FIRE)
	_spike(c, rock, fall, 100, 11, Color("ff6223de"))
	_spike(c, rock, fall, 65, 7, GOLD)
	c.draw_circle(rock, 10, FIRE)
	c.draw_circle(rock, 7, Color("fff3bc"))
	for i in 13:
		var offset := fall * fposmod(t * 155 + i * 21, 95) + fall.orthogonal() * sin(i * 42) * 14
		c.draw_rect(Rect2((rock + offset).round(), Vector2(2, 3)), GOLD)


static func _lightning(c: CanvasItem, start: Vector2, end: Vector2, f: float, color: Color) -> void:
	var path := PackedVector2Array()
	var side := (end - start).normalized().orthogonal()
	for i in 13:
		var wobble := sin(i * 7.9 + floorf(f * 6) * 32) * sin(PI * i / 12) * 7
		path.append(start.lerp(end, i / 12.0) + side * wobble)
	c.draw_polyline(path, Color("547afa", color.a * 0.45), 6)
	c.draw_polyline(path, color, 2.5)
	c.draw_polyline(path, Color(Color.WHITE, color.a), 1)
	_star(c, end, 6, color)


static func _sear(c: CanvasItem, start: Vector2, end: Vector2, f: float, color: Color) -> void:
	var dir := (end - start).normalized()
	var tip := start.lerp(end, minf(1, f * 4))
	var tail := start.lerp(end, f * f)
	c.draw_line(tail, tip, Color(FIRE, 0.3 * color.a), Rules.SEAR_WIDTH * 2)
	c.draw_line(tail, tip, Color(FIRE, color.a), 8)
	c.draw_line(tail, tip, Color("fff9ba", color.a), 3)
	for i in 26:
		var p := start.lerp(tip, i / 26.0) + dir.orthogonal() * sin(i * 85) * (4 + 19 * f)
		c.draw_line(p, p + dir * (5 + i % 7), color, 2)


static func _briar_cut(c: CanvasItem, start: Vector2, end: Vector2, f: float, color: Color) -> void:
	var a := (end - start).angle() - Rules.CUT_ANGLE
	var stop := a + 2 * Rules.CUT_ANGLE * minf(1, f * 2.7)
	var r := Rules.CUT_RANGE * (0.72 + 0.28 * sin(f * 2.5))
	if stop <= a:
		return
	c.draw_arc(start, r - 9, a, stop, 48, Color(MINT, 0.24 * color.a), 20)
	c.draw_arc(start, r, a, stop, 48, color, 5)
	c.draw_arc(start, r + 2, a, stop, 48, Color("fffdda", color.a), 1.5)
	for i in 12:
		var dir := Vector2.from_angle(lerpf(a, stop, i / 12.0))
		_spike(c, start + dir * r, dir.rotated(0.7), 12, 3, color)


static func _burst(c: CanvasItem, center: Vector2, radius: float, f: float, color: Color, glow: Texture2D) -> void:
	var r := maxf(1, radius * (1 - pow(1 - f, 3)))
	c.draw_texture_rect(glow, Rect2(center, Vector2.ZERO).grow(r), false, Color(color, color.a * 0.58))
	c.draw_arc(center, r, 0, TAU, 64, color, 3 - f * 2)
	for i in 18:
		var dir := Vector2.from_angle(i * TAU / 18 + sin(i) * 0.12)
		var tip := center + dir * r * (0.8 + 0.28 * sin(i * 48))
		var tail := dir * ((5 + i % 5 * 2) * (1 - f))
		c.draw_line(tip, tip + tail, Color(color, color.a * 0.72), 2)
		var mote := tip + tail - Vector2(0, f * (i % 7) * 6)
		c.draw_rect(Rect2(mote.round(), Vector2(2, 2)), Color("fff5c3", color.a))


static func spell(c: CanvasItem, fx: Dictionary, start: Vector2, end: Vector2, f: float, color: Color, glow: Texture2D) -> void:
	match fx.kind:
		"sweep":
			var dir := (end - start).angle()
			var angle := Rules.CUT_ANGLE if fx.charged else Rules.SWEEP_ANGLE
			var a := dir - angle + 2 * angle * f * f
			var b := dir - angle + 2 * angle * minf(1, 0.22 + f * 2)
			var r := start.distance_to(end)
			c.draw_arc(start - HAND, r - 7, a, b, 32, Color(MINT, color.a * 0.38), 14)
			c.draw_arc(start - HAND, r - 2, a, b, 32, color, 5)
			c.draw_arc(start - HAND, r, a, b, 32, Color(GOLD if fx.charged else Color.WHITE, color.a), 2)
			_star(c, start - HAND + Vector2.from_angle(b) * r, 4, color)
		"note":
			var width := Rules.ECHO_WIDTH if fx.charged else Rules.NOTE_WIDTH
			var dir := (end - start).normalized()
			var front := start.lerp(end, minf(1, f * 2)) - HAND
			c.draw_line(start - HAND, end - HAND, Color(ICE, 0.18 * color.a), 2 * width)
			for i in 3:
				var center := front - dir * (width + 7 * i)
				c.draw_arc(center, width, dir.angle() - 1.3, dir.angle() + 1.3, 16, color, 2)
			_star(c, front, 4, Color(Color.WHITE, color.a))
		"blast", "spark":
			_burst(c, start - HAND, Rules.BLAST_RADIUS if fx.kind == "blast" else 9.0, f, color, glow)
		"briar":
			_briar_cut(c, start - Vector2(0, 7), end - Vector2(0, 7), f, color)
		"sear":
			_sear(c, start - Vector2(0, 8), end - Vector2(0, 8), f, color)
		"fork":
			_lightning(c, start - Vector2(0, 12), end - Vector2(0, 10), f, color)
		"meteor":
			_burst(c, start, Rules.METEOR_RADIUS, f, Color(FIRE, color.a), glow)
			c.draw_arc(start, 1 + 35 * f, 0, TAU, 44, Color(GOLD, color.a), 6 * (1 - f))
		"rupture":
			_burst(c, start, fx.radius, f, color, glow)
		"stampede", "snare":
			var r := Rules.STAMPEDE_RADIUS if fx.kind == "stampede" else Rules.SNARE_RADIUS
			_burst(c, start, r, f, color, glow)
			for i in 24:
				var dir := Vector2.from_angle(i * TAU / 24)
				var base := start + dir * r * (0.64 + 0.36 * sin(f * PI / 2))
				var tip := (dir - Vector2(0, 1.6)).normalized()
				var size := sin(f * PI) * (14 + i % 4 * 5)
				if size > 1:
					_spike(c, base, tip, size, 5, Color("195341", color.a))
					_spike(c, base, tip, size, 2, color)
					_spike(c, base + tip * size * 0.3, tip.rotated(0.75), size * 0.48, 2, color)
		"requiem":
			var r := Rules.REQUIEM_RADIUS
			c.draw_texture_rect(glow, Rect2(start, Vector2.ZERO).grow(r), false, Color(ICE, 0.26 * color.a))
			c.draw_arc(start, r, 0, TAU, 96, color, 1.5)
			c.draw_arc(start, r - 7, 0, TAU, 96, color, 1)
			c.draw_arc(start, 1 + f * (r - 1), 0, TAU, 80, color, 2)
			for i in 32:
				var dir := Vector2.from_angle((i + f) * TAU / 32)
				_star(c, start + dir * (r - 3.5), 3 if i % 4 else 6, Color("e6ffff", color.a))


static func label(c: CanvasItem, at: Vector2, text: String, px: int, color: Color) -> void:
	var pos := (at - Vector2(TYPE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, 0)).round()
	c.draw_string_outline(TYPE, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(INK, color.a))
	c.draw_string(TYPE, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
