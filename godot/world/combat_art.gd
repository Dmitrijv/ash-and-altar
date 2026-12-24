extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Sprites = preload("sprites.gd")
const TYPE = preload("res://art/fonts/jersey10.ttf")
const GOLD := Color("ffdb79")
const INK := Color("181528")
const MINT := Color("80f6ac")
const ICE := Color("9cecff")
const FIRE := Color("ff7936")
const HAND := Vector2(0, 10)
const IVORY := Color("fff7cf")
const GUIDE_INK := Color("111518")
const GUIDE_FILL := Color(GUIDE_INK, 0.36)
const GUIDE_MARK := Color("f1eee6")

static var _warnings: Dictionary[Vector3i, ArrayMesh] = {}
static var _bursts: Dictionary[Vector3i, ArrayMesh] = {}
static var _disc: ArrayMesh
static var _spike_mesh: ArrayMesh
static var _haste: ArrayMesh
static var _rally: ArrayMesh
static var _snare: ArrayMesh
static var _assignments: Dictionary[Vector2i, ArrayMesh] = {}
static var _slashes: Dictionary[int, ArrayMesh] = {}
static var _sweeps: Dictionary[bool, ArrayMesh] = {}
static var _lanes: Dictionary[bool, ArrayMesh] = {}
static var _circles: Dictionary[Vector2i, ArrayMesh] = {}
static var _shaft: ArrayMesh
static var _vortex: ArrayMesh


# Feather narrow strokes in mesh space so the edges survive rotation at Wide zoom.
class Shapes:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func ring(radius: float, width: float, color: Color, segments: int) -> void:
		band(radius - width * 0.5, radius + width * 0.5, color, color, segments, 0, TAU)

	func arc(radius: float, width: float, color: Color, segments: int, start: float, angle: float) -> void:
		var half := (width - 1) * 0.5
		var inner := radius - half
		var outer := radius + half
		var clear := Color(color, 0.0)
		band(inner, outer, color, color, segments, start, angle)
		band(inner - 1.25, inner, clear, color, segments, start, angle)
		band(outer, outer + 1.25, color, clear, segments, start, angle)

	func band(inner: float, outer: float, a: Color, b: Color, segments: int, start: float, angle: float) -> void:
		for i in segments + 1:
			var dir := Vector2.from_angle(start + angle * i / segments)
			_pair(dir * inner, dir * outer, a, b, i)

	func _pair(inner: Vector2, outer: Vector2, a: Color, b: Color, i: int) -> void:
		var n := vertices.size()
		vertices.append(inner)
		vertices.append(outer)
		colors.append(a)
		colors.append(b)
		if i:
			indices.append_array(PackedInt32Array([n - 2, n - 1, n, n, n - 1, n + 1]))

	func stroke(a: Vector2, b: Vector2, color: Color) -> void:
		var normal := (b - a).normalized().orthogonal()
		_line(a, b, normal, 3, GUIDE_INK)
		_line(a, b, normal, 1.2, color)

	func _line(a: Vector2, b: Vector2, normal: Vector2, width: float, color: Color) -> void:
		var side := normal * (width - 1) * 0.5
		_pair(a - side, a + side, color, color, 0)
		_pair(b - side, b + side, color, color, 1)
		for edge: int in [-1, 1]:
			var inner := side * edge
			var outer := inner + normal * edge
			_pair(a + inner, a + outer, color, Color(color, 0), 0)
			_pair(b + inner, b + outer, color, Color(color, 0), 1)

	func sector(radius: float, angle: float, color: Color) -> void:
		var segments := 72 if angle == PI else 48
		band(0, radius, GUIDE_FILL, GUIDE_FILL, segments, -angle, 2 * angle)
		arc(radius, 3, GUIDE_INK, segments, -angle, 2 * angle)
		arc(radius, 1.2, color, segments, -angle, 2 * angle)

	func range_mark(end: Vector2) -> void:
		stroke(end - Vector2(6, 0), end, GUIDE_MARK)

	func ellipse(radius: float, aspect: float, color: Color) -> void:
		for side: int in [-1, 1]:
			for i in 41:
				var dir := Vector2.from_angle(TAU * i / 40)
				var p := dir * radius * Vector2(1, aspect)
				var normal := (dir * Vector2(aspect, 1)).normalized()
				_pair(p, p + normal * side * 1.25, color, Color(color, 0), i)

	func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
		var n := vertices.size()
		vertices.append_array(PackedVector2Array([a, b, c, d]))
		colors.append_array(PackedColorArray([color, color, color, color]))
		indices.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))

	func triangle(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
		var n := vertices.size()
		vertices.append_array(PackedVector2Array([a, b, c]))
		colors.append_array(PackedColorArray([color, color, color]))
		indices.append_array(PackedInt32Array([n, n + 1, n + 2]))

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return result


static func disc(c: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	if not _disc:
		var shapes := Shapes.new()
		for i in 64:
			shapes.triangle(Vector2.ZERO, Vector2.from_angle(TAU * i / 64), Vector2.from_angle(TAU * (i + 1) / 64), Color.WHITE)
		_disc = shapes.mesh()
	c.draw_mesh(_disc, null, Transform2D(0.0, Vector2.ONE * radius, 0.0, at), color)


static func assignment(radius: int, foreground: bool) -> ArrayMesh:
	var key := Vector2i(radius, int(foreground))
	if not _assignments.has(key):
		var shapes := Shapes.new()
		var color := Color("9dffdc", 0.42 if foreground else 1.0)
		for i in 3:
			var start := i * TAU / 3
			if not foreground:
				shapes.arc(radius, 4, Color("122c2a"), 11, start, PI / 2)
			shapes.arc(radius, 2, color, 11, start, PI / 2)
		_assignments[key] = shapes.mesh()
	return _assignments[key]


static func rally(c: CanvasItem, feet: Vector2) -> void:
	if not _rally:
		var shapes := Shapes.new()
		shapes.ellipse(10, 0.45, Color("23140f"))
		shapes.ellipse(9, 0.4, Color("ffda80"))
		_rally = shapes.mesh()
	c.draw_mesh(_rally, null, Transform2D(0.0, feet))


static func _snare_ring() -> ArrayMesh:
	if not _snare:
		var shapes := Shapes.new()
		shapes.ring(10, 1.5, MINT, 21)
		for i in 6:
			var dir := Vector2.from_angle(i * TAU / 6)
			var edge := dir.orthogonal() * 2
			shapes.triangle(dir * 10 - edge, dir * 10 + edge, dir * 15, MINT)
		_snare = shapes.mesh()
	return _snare


static func haste(c: CanvasItem, wolf: Dictionary) -> void:
	if not _haste:
		var shapes := Shapes.new()
		var tip := Vector2.ZERO
		for color: Color in [Color("ffbb75"), Color("f0533b")]:
			for width: int in [2, 1]:
				var join := Vector2.RIGHT * width * sqrt(2)
				for direction: int in [-1, 1]:
					var tail := tip + Vector2(-3, direction * 3)
					var edge := Vector2(1, direction).normalized() * width
					shapes.quad(tail - edge, tail + edge, tip + join, tip - join, Color("1d1018") if width == 2 else color)
			tip.x -= 5
		_haste = shapes.mesh()
	var at := Vector2(roundi(wolf.x) - wolf.facing * 15, roundi(wolf.y) - 23)
	c.draw_mesh(_haste, null, Transform2D(0.0, Vector2(wolf.facing, 1), 0.0, at))


static func slash(c: CanvasItem, start: Vector2, end: Vector2, f: float, color: Color) -> void:
	var key := roundi(f * 1000)
	if not _slashes.has(key):
		var shapes := Shapes.new()
		shapes.arc(9 + f * 4, 3 - f * 2, Color.WHITE, 17, -1.8, 3.0)
		_slashes[key] = shapes.mesh()
	c.draw_mesh(_slashes[key], null, Transform2D((end - start).angle() + f, end - Vector2(0, 7)), color)


static func _warning(area: Dictionary, progress: float) -> ArrayMesh:
	var radius: float = area.radius
	var key := Vector3i(int(radius), roundi(area.duration / Rules.STEP), roundi(area.left / Rules.STEP))
	if _warnings.has(key):
		return _warnings[key]
	var shapes := Shapes.new()
	var danger := Color("ff5550").lerp(Color("ffd195"), progress * progress)
	shapes.ring(radius, 2.5, Color("451521b0"), 51)
	shapes.ring(radius, 1.2, Color("ff6552e0"), 51)
	shapes.ring(maxf(1, radius * progress), 1.5, Color(danger, 0.8), 51)
	for dir: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var base := dir * (radius + 7)
		var side := dir.orthogonal() * 4
		shapes.triangle(base - side, base + side, base - dir * 6, danger)
	_warnings[key] = shapes.mesh()
	return _warnings[key]


static func _star(c: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	var center := at.round()
	c.draw_rect(Rect2(center - Vector2(size, 0), Vector2(2 * size + 1, 1)), color)
	c.draw_rect(Rect2(center - Vector2(0, size), Vector2(1, 2 * size + 1)), color)


static func _spike(c: CanvasItem, at: Vector2, dir: Vector2, length: float, width: float, color: Color) -> void:
	if not _spike_mesh:
		var shapes := Shapes.new()
		shapes.triangle(Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Color.WHITE)
		_spike_mesh = shapes.mesh()
	c.draw_mesh(_spike_mesh, null, Transform2D(dir * length, dir.orthogonal() * width, at), color)


static func threats(c: CanvasItem, enemies: Array, t: float) -> void:
	for e: Dictionary in enemies:
		var feet := Vector2(e.x, e.y)
		if e.has("snare"):
			c.draw_mesh(_snare_ring(), null, Transform2D(0.0, feet))
		if e.get("stun", 0) > 0 and e.kind != "boar":
			for i in 3:
				var a := t * 7 + TAU * i / 3
				_star(c, feet + Vector2(9 * cos(a), 3 * sin(a) - 21), 2, GOLD)
		if not e.has("windup"):
			continue
		var area: Dictionary = e.windup
		var center := Vector2(area.x, area.y)
		var progress: float = 1 - area.left / area.duration
		c.draw_mesh(_warning(area, progress), null, Transform2D(0.0, center))
		if e.kind == "wraith":
			c.draw_dashed_line(feet - Vector2(0, 12), center, Color("ff956fbb"), 1, 4)
			var orb := center - Vector2(0, 82 * (1 - progress))
			c.draw_line(orb, orb - Vector2(0, 18), Color("ff526199"), 4)
			disc(c, orb, 5, Color("c82748"))
			_star(c, orb, 5, Color("ffe6ae"))


# Build in local space. Only the transform changes as the player turns or a bolt finds a closer target.
static func _sweep(ready: bool) -> ArrayMesh:
	if _sweeps.has(ready):
		return _sweeps[ready]
	var shapes := Shapes.new()
	var stats: Dictionary = Rules.HEROES.warden
	var reach: float = stats.chargedRange if ready else stats.range
	var angle := Rules.CUT_ANGLE if ready else Rules.SWEEP_ANGLE
	var color := Color(stats.color)
	shapes.sector(reach, angle, color)
	for side: int in [-1, 1]:
		var dir := Vector2.from_angle(side * angle)
		shapes.stroke(dir * 12, dir * reach, color)
	shapes.range_mark(Vector2(reach, 0))
	_sweeps[ready] = shapes.mesh()
	return _sweeps[ready]


static func _lane(ready: bool) -> ArrayMesh:
	if _lanes.has(ready):
		return _lanes[ready]
	var shapes := Shapes.new()
	var stats: Dictionary = Rules.HEROES.cantor
	var reach: float = stats.chargedRange if ready else stats.range
	var width := Rules.ECHO_WIDTH if ready else Rules.NOTE_WIDTH
	var end := Vector2(reach, 0)
	var edge := Vector2(0, width)
	var color := Color(stats.color)
	shapes.quad(-edge, end - edge, end + edge, edge, GUIDE_FILL)
	shapes.stroke(-edge, end - edge, color)
	shapes.stroke(edge, end + edge, color)
	shapes.stroke(end - edge, end + edge, color)
	shapes.range_mark(end)
	_lanes[ready] = shapes.mesh()
	return _lanes[ready]


static func _circle(radius: float, color: Color) -> ArrayMesh:
	var key := Vector2i(int(radius), color.to_rgba32())
	if not _circles.has(key):
		var shapes := Shapes.new()
		shapes.sector(radius, PI, color)
		_circles[key] = shapes.mesh()
	return _circles[key]


static func _bolt_path(c: CanvasItem, start: Vector2, end: Vector2, ready: bool, fade: Color) -> void:
	var color := Color(Rules.HEROES.ember.color)
	if not _shaft:
		var shapes := Shapes.new()
		shapes.stroke(Vector2.ZERO, Vector2.RIGHT, color)
		_shaft = shapes.mesh()
	if ready:
		c.draw_mesh(_circle(Rules.BLAST_RADIUS, color), null, Transform2D(0.0, end), fade)
	var span := end - start
	var length := span.length()
	if length > 20:
		var from := start + span * (16 / length)
		c.draw_mesh(_shaft, null, Transform2D(span.angle(), Vector2(length - 19, 1), 0.0, from), fade)
	var mark := Rect2(end.round() - Vector2(1, 1), Vector2(3, 3))
	c.draw_rect(mark.grow(1), GUIDE_INK * fade)
	c.draw_rect(mark, GUIDE_MARK * fade)


static func _meter(c: CanvasItem, at: Vector2, fill: float, tint: Color, ready: bool) -> void:
	var bar := at + Vector2(-15, 6)
	var height := 3 if ready else 2
	c.draw_rect(Rect2(bar - Vector2.ONE, Vector2(32, height + 2)), GUIDE_INK)
	c.draw_rect(Rect2(bar, Vector2(30, height)), Color("394146"))
	c.draw_rect(Rect2(bar, Vector2(30 * fill, height)), tint)


static func aim(c: CanvasItem, s: Dictionary, dir: Vector2, opacity: float) -> void:
	var h: Dictionary = s.hero
	if not dir and not h.cooldown:
		return
	var stats := Rules.hero_data(s)
	var feet := Sprites.actor_position(c, h)
	var substep: float = s.get("remainder", 0.0)
	var drawn: float = h.get("drawTime", 0.0)
	var ready := drawn == Rules.DRAW_TIME
	if dir and not h.dash:
		_guide(c, s, feet - HAND, dir, ready, Color(Color.WHITE, opacity))

	if drawn:
		var charge := minf(1, (drawn + substep) / Rules.DRAW_TIME)
		_meter(c, feet, charge, Color("ffc16c") if ready else Color(stats.color), ready)
	elif h.cooldown > 0.00001:
		var recovery := 1.0 - clampf((h.cooldown - substep) / stats.delay, 0, 1)
		_meter(c, feet, recovery, Color("b0b9ba"), false)


static func _guide(c: CanvasItem, s: Dictionary, start: Vector2, dir: Vector2, ready: bool, fade: Color) -> void:
	var h: Dictionary = s.hero
	var angle := dir.angle()
	match h.kind:
		"warden":
			c.draw_mesh(_sweep(ready), null, Transform2D(angle, start), fade)
		"ember":
			var stats := Rules.hero_data(s)
			var reach: float = stats.chargedRange if ready else stats.range
			var foe := Rules.bolt_target(s, Vector2(h.x, h.y), dir, 0, reach, true)
			var end := Vector2(foe.x, foe.y) - HAND if foe else start + dir * reach
			_bolt_path(c, start, end, ready, fade)
		"cantor":
			c.draw_mesh(_lane(ready), null, Transform2D(angle, start), fade)


static func _firebolt(c: CanvasItem, bolt: Dictionary, glow: Texture2D, substep: float) -> void:
	var dir := Vector2(bolt.dx, bolt.dy)
	var reach: float = Rules.HEROES.ember.chargedRange if bolt.charged else Rules.HEROES.ember.range
	var travel := minf(reach, bolt.travel + Rules.BOLT_SPEED * substep)
	var pos: Vector2 = Vector2(bolt.x, bolt.y) - HAND + dir * travel
	var r := 6 if bolt.charged else 3
	c.draw_texture_rect(glow, Rect2(pos, Vector2.ZERO).grow(r * 4), false, FIRE)
	_spike(c, pos, -dir, r * 5, r, FIRE)
	_spike(c, pos, -dir, r * 3, r - 1, GOLD)
	disc(c, pos, r, GOLD)
	_star(c, pos, r - 1, Color("fffde6"))
	for i in 6:
		var p := pos - dir * (i * 4 + r) + dir.orthogonal() * sin(i * 8 + travel * 0.1) * (i + 2)
		c.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(GOLD, 1 - i * 0.15))


static func _firebreak(c: CanvasItem, center: Vector2, t: float) -> void:
	var r := Rules.FIREBREAK_RADIUS
	# Stagger just the flames from the high hearth around the perimeter.
	var source := Sprites.sheet_region("fire3", 0).position + Vector2(23, 18)
	for i in 24:
		var dir := Vector2.from_angle((i + 0.5) * TAU / 24)
		var base := center + dir * (r - 3 + sin(i * 5.4) * 2)
		var height := 18 + 5 * sin(t * 6 + i * 4.7)
		var frame := floori(t * 10 + i * 3.37) % 8
		var src := Rect2(source + Vector2(frame * Sprites.CELL.x, 0), Vector2(18, 31))
		var dst := Rect2(base - Vector2(6, height), Vector2(12, height))
		c.draw_texture_rect_region(Sprites.SHEET, dst, src, Color(Color.WHITE, 0.88))
	c.draw_mesh(_circle(r, FIRE), null, Transform2D(0.0, center))


static func _whorl() -> ArrayMesh:
	if not _vortex:
		var shapes := Shapes.new()
		for i in 5:
			for j in 40:
				var f := j / 39.0
				var dir := Vector2.from_angle(TAU * i / 5 + f * 2.45)
				var p := dir * Rules.VORTEX_RADIUS * (1.0 - 0.93 * f)
				var strength := sin(PI * f)
				shapes._pair(p, p - dir * 8, Color(ICE, strength * 0.8), Color(ICE, 0), j)
		_vortex = shapes.mesh()
	return _vortex


static func fields(c: CanvasItem, h: Dictionary, t: float, glow: Texture2D, substep := 0.0) -> void:
	t += substep
	if h.has("bolt"):
		_firebolt(c, h.bolt, glow, substep)
	if h.has("echo"):
		var start := Vector2(h.echo.x, h.echo.y) - HAND
		var angle := Vector2(h.echo.dx, h.echo.dy).angle()
		var tint := Color(ICE, 1 - h.echo.left + substep)
		c.draw_mesh(_lane(true), null, Transform2D(angle, start), tint)
	if h.has("field"):
		var center := Vector2(h.field.x, h.field.y)
		if h.kind == "ember":
			_firebreak(c, center, t)
		else:
			c.draw_mesh(_circle(Rules.VORTEX_RADIUS, ICE), null, Transform2D(0.0, center))
			c.draw_mesh(_whorl(), null, Transform2D(t * 3, center))
			for i in 5:
				var f := fposmod(t * 1.6 + i * 0.3, 1)
				var dir := Vector2.from_angle(t * 3 + TAU * i / 5 + f * 2.45)
				_star(c, center + dir * Rules.VORTEX_RADIUS * (1 - 0.93 * f), 3, Color(IVORY, sin(PI * f)))
	if h.kind != "ember" or not h.has("ultimate"):
		return
	var target := Vector2(h.ultimate.x, h.ultimate.y)
	var progress := 1 - maxf(0, h.ultimate.tick - substep) / Rules.METEOR_TIME
	var fall := Vector2(-0.43 if h.ultimate.beats % 2 else 0.43, -1).normalized()
	var rock := target + fall * (1 - progress * progress) * 172
	c.draw_mesh(_circle(Rules.METEOR_RADIUS, GOLD), null, Transform2D(0.0, target), Color(Color.WHITE, 0.8))
	c.draw_texture_rect(glow, Rect2(rock, Vector2.ZERO).grow(42), false, FIRE)
	_spike(c, rock, fall, 100, 11, Color("ff6223de"))
	_spike(c, rock, fall, 65, 7, GOLD)
	disc(c, rock, 10, FIRE)
	disc(c, rock, 7, Color("fff3bc"))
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
	var key := Vector3i(int(radius), roundi(f * 1000), color.to_rgba32())
	if not _bursts.has(key):
		_bursts[key] = _burst_mesh(r, f, color)
	c.draw_mesh(_bursts[key], null, Transform2D(0.0, center))


static func _burst_mesh(r: float, f: float, color: Color) -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.ring(r, 3 - f * 2, color, 63)
	for i in 18:
		var dir := Vector2.from_angle(i * TAU / 18 + sin(i) * 0.12)
		var tip := dir * r * (0.8 + 0.28 * sin(i * 48))
		var tail := tip + dir * ((5 + i % 5 * 2) * (1 - f))
		var side := dir.orthogonal()
		shapes.quad(tip - side, tip + side, tail + side, tail - side, Color(color, color.a * 0.72))
		var mote := (tail - Vector2(0, f * (i % 7) * 6)).round()
		shapes.quad(mote, mote + Vector2(2, 0), mote + Vector2(2, 2), mote + Vector2(0, 2), Color("fff5c3", color.a))
	return shapes.mesh()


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
