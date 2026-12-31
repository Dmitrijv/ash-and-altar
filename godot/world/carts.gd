extends RefCounted

const Storage = preload("storage.gd")
const SHEET := preload("res://art/cart.png")
const LOADS := Storage.LOADS
const ENDS := preload("res://art/cart-ends.svg")
const HAULERS := preload("res://art/cart-haulers.svg")
const BOAR := preload("res://art/boar.png")
const CARCASS := Rect2(448, 0, 64, 72)
const CELL := Vector2(64, 80)
const PIVOT := Vector2(32, 70)


static func _body(c: CanvasItem, id: String, rolling: bool, tint: Color) -> void:
	if id == "boar" and not rolling:
		c.draw_rect(Rect2(-23, -2, 47, 5), Color("100f1270"))
		c.draw_texture_rect_region(BOAR, Rect2(-32, -54, 64, 72), CARCASS, tint)
		return
	var frame := Vector2.ZERO if id == "cart" else Vector2(64, 0)
	if rolling:
		# Leave the lowered shafts and the grass at the roadside.
		for part: Rect2 in [Rect2(10, 20, 45, 42), Rect2(29, 62, 20, 9)]:
			c.draw_texture_rect_region(SHEET, Rect2(part.position - PIVOT, part.size), Rect2(frame + part.position, part.size), tint)
	else:
		c.draw_texture_rect_region(SHEET, Rect2(-PIVOT, CELL), Rect2(frame, CELL), tint)
	if id == "boar":
		c.draw_texture_rect_region(BOAR, Rect2(-26, -73, 56, 72), CARCASS, tint)
	elif id not in ["cart", "empty"]:
		var offset := 0 if id == "provisions" else 64
		c.draw_texture_rect_region(LOADS, Rect2(-PIVOT, Vector2(64, 50)), Rect2(offset, 0, 64, 50), tint)


static func preview(c: CanvasItem, id: String, pos: Vector2) -> void:
	c.draw_set_transform(pos + Vector2(0, 49), 0, Vector2(2, 2))
	_body(c, id, false, Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)


static func _wheel(c: CanvasItem, angle: float, opacity: float) -> void:
	var hub := Vector2(7.5, -8.5)
	c.draw_circle(hub, 6.7, Color("21191b", opacity))
	for i in 4:
		var spoke := (Vector2.from_angle(angle + i * PI / 4) * 7).round()
		c.draw_line(hub - spoke, hub + spoke, Color("a96d40", opacity), 1)
	c.draw_rect(Rect2(6, -10, 3, 3), Color("926643", opacity))
	c.draw_rect(Rect2(6, -10, 2, 2), Color("ffdb93", opacity))


static func heading(cart: Dictionary, worker: Dictionary) -> Vector2:
	var delta := Vector2(worker.x - cart.x, worker.y - cart.y)
	if absf(delta.y) > absf(delta.x):
		return Vector2(0, signf(delta.y))
	return Vector2(signf(delta.x), 0) if delta.x else Vector2.LEFT


static func stride(worker: Dictionary, elapsed: float) -> int:
	return floori(elapsed * 7 + worker.variant) % 4 if worker.moving else 1


static func _bounce(cart: Dictionary) -> int:
	return -1 if sin(cart.rolled / 3.0) > 0.7 else 0


static func _harness_offset(dir: Vector2, step: int, moving: bool) -> Vector2:
	return Vector2(2 * dir.x if moving else 0, step % 2)


static func harness_frame(dir: Vector2, variant: int) -> Rect2:
	var column := 4 if dir.x else (2 if dir.y < 0 else 3)
	return Rect2(column * 64, variant * 72, 64, 72)


static func shoulder(dir: Vector2, side: int) -> Vector2:
	return Vector2(side * 5, -14) if dir.y else Vector2(0, -13 + side)


static func socket(dir: Vector2, side: int) -> Vector2:
	if dir.y:
		return Vector2(side * 8, -11 if dir.y > 0 else -20)
	return Vector2(dir.x * 12, -14 + side * 2)


static func shafts(c: CanvasItem, cart: Dictionary, worker: Dictionary, elapsed: float) -> void:
	var bed := Vector2(cart.x, cart.y).round() + Vector2(0, _bounce(cart))
	var feet := Vector2(worker.x, worker.y).round()
	if bed.distance_to(Vector2(worker.x, worker.y)) < 17:
		return
	var dir := heading(cart, worker)
	var harness := feet + _harness_offset(dir, stride(worker, elapsed), worker.moving)
	# Both ends extend under the sprites so depth sorting cannot separate the joints.
	for side: int in [-1, 1]:
		var hitch := bed + socket(dir, side)
		var strap := harness + shoulder(dir, side)
		c.draw_line(hitch, strap, Color("21151b"), 3)
		c.draw_line(hitch, strap, Color("996039" if dir.x and side < 0 else "dda560"), 1)


static func _push_arm(c: CanvasItem, dir: Vector2, step: int, side: int) -> void:
	var far := dir.x != 0 and side < 0
	var shoulder := Vector2(side * 4 if dir.y else 2 * dir.x, -13 + step % 2)
	var hand := Vector2(10 * dir.x, -14 + side * 2)
	if dir.y:
		hand = Vector2(side * 6, -18 if dir.y < 0 else -6)
	c.draw_line(shoulder, hand, Color("261a1b"), 4)
	c.draw_line(shoulder, hand, Color("6b3925" if far else "ad633c"), 2)
	c.draw_rect(Rect2(hand - Vector2(2, 2), Vector2(4, 4)), Color("341d1a"))
	c.draw_rect(Rect2(hand - Vector2.ONE, Vector2(2, 2)), Color("be7b4a" if far else "ecad71"))


static func hauler(c: CanvasItem, pos: Vector2, worker: Dictionary, cart: Dictionary, step: int,
		sheet: Texture2D, walk: Rect2, haulers: Texture2D) -> void:
	var pushing: bool = worker.id == cart.pusher
	var dir := heading(worker, cart) if pushing else heading(cart, worker)
	var variant := int(worker.variant) % 4
	c.draw_set_transform(pos)
	var bob := step % 2
	if dir.x:
		if pushing:
			_push_arm(c, dir, step, -1)
		var lean := (0.25 - 0.04 * bob) if worker.moving else 0.0
		c.draw_set_transform(pos, lean * dir.x, Vector2(dir.x, 1))
		c.draw_texture_rect_region(sheet, Rect2(-32, -54, 64, 72), walk)
		c.draw_set_transform(pos)
	else:
		for side: int in [-1, 1]:
			var lift := side * (1 - step) if not bob else 0
			var boot := Vector2(side * 2, -2 + lift)
			c.draw_rect(Rect2(boot - Vector2(1, 5), Vector2(3, 7)), Color("211920"))
			c.draw_rect(Rect2(boot - Vector2(1, 4), Vector2(2, 4)), Color("563d32"))
			c.draw_rect(Rect2(boot, Vector2(2, 1)), Color("966343"))
		var body := Rect2(0 if dir.y < 0 else 64, variant * 72, 64, 72)
		c.draw_texture_rect_region(haulers, Rect2(-32, -54 + bob, 64, 72), body)

	if pushing:
		if dir.y:
			_push_arm(c, dir, step, -1)
		_push_arm(c, dir, step, 1)
		return

	var offset := _harness_offset(dir, step, worker.moving)
	c.draw_set_transform(pos + offset, 0, Vector2(-1 if dir.x < 0 else 1, 1))
	c.draw_texture_rect_region(haulers, Rect2(-32, -54, 64, 72), harness_frame(dir, variant))


static func _end_view(c: CanvasItem, id: String, dir: Vector2, rolled: float, tint: Color) -> void:
	var offset := 0 if id == "provisions" else 64
	if id == "cart":
		c.draw_texture_rect_region(SHEET, Rect2(-15, -43, 30, 26), Rect2(10, 20, 40, 33), tint)
	elif id == "boar":
		c.draw_texture_rect_region(BOAR, Rect2(-26, -64, 52, 60), CARCASS, tint)
	elif id != "empty":
		c.draw_texture_rect_region(LOADS, Rect2(-15, -43, 30, 26), Rect2(offset + 10, 20, 40, 30), tint)
	c.draw_texture_rect_region(ENDS, Rect2(-PIVOT, CELL), Rect2(0 if dir.y < 0 else 64, 0, 64, 80), tint)
	var phase := posmod(floori(-dir.y * rolled), 6)
	for x: int in [-17, 13]:
		for i in 2:
			c.draw_rect(Rect2(x, -16 + phase + i * 6, 4, 1), Color("c48c55", tint.a))


static func draw(c: CanvasItem, cart: Dictionary, worker: Variant, origin: Vector2, time: float, opacity: float) -> void:
	var pos := Vector2(cart.x, cart.y).round() - origin
	var dir := Vector2.LEFT
	var cargo: String = "cart" if cart.id == "supplies" else cart.id
	if cart.has("goods"):
		cargo = "empty"

	var tint := Color(Color.WHITE, opacity)
	if worker:
		dir = heading(cart, worker)
		c.draw_set_transform(Vector2.ZERO)
		c.draw_rect(Rect2(pos - Vector2(17, 2), Vector2(34, 4)), Color("100f1270"))
		pos.y += _bounce(cart)
	if dir.y:
		c.draw_set_transform(pos)
		_end_view(c, cargo, dir, cart.rolled, tint)
	else:
		c.draw_set_transform(pos, 0, Vector2(-dir.x, 1))
		_body(c, cargo, worker != null, tint)
		if worker:
			_wheel(c, -cart.rolled / 9.0, opacity)
	if cart.has("goods"):
		Storage.draw_cargo(c, cart.goods, Storage.END_BED if dir.y else Storage.SIDE_BED, tint)
		c.draw_set_transform(-origin)
		return
	var glint := Color("f5ffc2", opacity * (0.5 + 0.5 * sin(time * 4)))
	var point := Vector2(-4, -30)
	c.draw_rect(Rect2(point - Vector2(2, 0), Vector2(5, 1)), glint)
	c.draw_rect(Rect2(point - Vector2(0, 2), Vector2(1, 5)), glint)
	c.draw_set_transform(-origin)


static func unload(c: CanvasItem, start: Vector2, end: Vector2, progress: float, tint: Color, totals: Dictionary) -> void:
	var goods := Storage.top_goods(totals)
	var count := goods.size()
	for i in count:
		var t := progress * (1.0 + (count - 1) * 0.2) - i * 0.2
		if t <= 0 or t >= 1:
			continue
		var arc := sin(t * PI)
		var point := start.lerp(end, t) + Vector2((i - (count - 1) * 0.5) * 31 * arc, -18 - 29 * arc)
		var src := Storage.cargo_region(goods[i], false)
		var at := point.round() - Vector2(src.size.x / 2, src.size.y)
		c.draw_texture_rect_region(LOADS, Rect2(at, src.size), src, Color(Color.WHITE, tint.a))
