extends Node2D

const Rules = preload("res://sim/rules.gd")
const CombatArt = preload("combat_art.gd")
const Sprites = preload("sprites.gd")
const Carts = preload("carts.gd")
const Crossing = preload("crossing.gd")
const Terrain = preload("terrain.gd")
const ARROW := preload("res://art/arrow.svg")
const ARROW_GRAVITY := 600.0
const BASE_SIZE := Vector2(640, 360)

var _run: Dictionary
var _ui: Dictionary
var _screen: Rect2
var _origin: Vector2
var _dark: float
var _flashes: bool
var _time: float
var _aim_anchor := Vector2.ZERO
var _aim_changed := 0.0
var _aim_opacity := 0.0
var ground_rings := Node2D.new()
var structure_preview: Dictionary
var _placement_issue: String
var _sky := Node2D.new()
var _vignette := _radial(760, Color("0a0c0d00"), Color("0a0c0d82"), 130.0 / 380)
var _glow := _radial(256, Color.WHITE, Color(0, 0, 0, 0))
var _heal_glow := _radial(64, Color("65ff81"), Color("65ff8100"), 0.26)


class AssignmentRing extends Node2D:
	var radius := 16
	var foreground := false

	func _draw() -> void:
		draw_mesh(CombatArt.assignment(radius, foreground), null)


func _init() -> void:
	_sky.show_behind_parent = true
	_sky.draw.connect(_draw_sky)
	add_child(_sky)


static func _radial(size: int, center: Color, edge: Color, start := 0.0) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = size
	texture.height = size
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([start, 1.0])
	texture.gradient.colors = PackedColorArray([center, edge])
	return texture


func _update_aim(dir: Vector2, now: float) -> void:
	const ACTIVE := 0.68
	if not dir:
		_aim_anchor = Vector2.ZERO
		return
	if not _aim_anchor:
		_aim_opacity = ACTIVE

	# Measure from the last deliberate turn so stick noise doesn't keep the guide bright.
	if dir.dot(_aim_anchor) < cos(deg_to_rad(2.0)):
		_aim_anchor = dir
		_aim_changed = now

	# Thin edges need a little more contrast at Wide zoom.
	var resting := lerpf(0.34, 0.46, smoothstep(BASE_SIZE.x, BASE_SIZE.x * 2, _screen.size.x))
	var target := lerpf(ACTIVE, resting, smoothstep(0.18, 0.7, now - _aim_changed))
	_aim_opacity = move_toward(_aim_opacity, target, 4.0 * (now - _time))


func update_view(run: Dictionary, ui: Dictionary, settings: Dictionary, view: Rect2,
		dark: float, nodes: Array[Dictionary]) -> void:
	_run = run
	_ui = ui
	_screen = Rect2(Vector2.ZERO, view.size)
	_origin = view.position
	_dark = dark
	_flashes = settings.flashes
	_update_aim(ui.get("aim", Vector2.ZERO), ui.time)
	_time = ui.time

	# Connected pieces need the world's depth order. Keep blocked previews above it.
	structure_preview = {}
	if ui.get("panel") == "place" and not ui.cursor.get("queued", false):
		var kind: String = ui.cursor.kind
		var connected := Sprites.joins_walls(kind)
		_placement_issue = Rules.site_error(run, ui.cursor, kind, ui.get("storage_plan"))
		if not _placement_issue and (connected or kind in Rules.BRIDGES):
			_placement_issue = Rules.missing(run, Rules.build_cost(kind, ui.free_build))
		if not _placement_issue and (connected or kind in ["farm", "windmill"]):
			structure_preview = ui.cursor

	var assigned: Array[Dictionary] = []
	var jobs := {}
	for person in run.people:
		if person.job:
			jobs[person.job] = person
	if jobs:
		for node in nodes:
			if jobs.has(node.id) and Rules.node_present(node):
				assigned.append(node)
		for building in run.buildings:
			if building.kind == "quarry" and jobs.has(building.id):
				assigned.append(building)
		for cart in run.map.get("carts", {}).values():
			if cart.amount and jobs.has(cart.id):
				assigned.append(cart)

	_place_rings(ground_rings, assigned)
	# Keep the foreground arc off a swinging tool.
	_place_rings(_sky, assigned.filter(func(node: Dictionary) -> bool: return not jobs[node.id].has("gathering")))
	_sky.queue_redraw()
	queue_redraw()


# Keep the arcs on the ground and a faint trace above the foliage. Rotating
# cached geometry avoids tessellating nine arcs per assignment on every frame.
func _place_rings(layer: Node2D, assigned: Array[Dictionary]) -> void:
	while layer.get_child_count() < assigned.size():
		var ring := AssignmentRing.new()
		ring.foreground = layer == _sky
		layer.add_child(ring)

	var turn := Transform2D(_time * 1.4, Vector2.ZERO)
	for i in layer.get_child_count():
		var ring: AssignmentRing = layer.get_child(i)
		ring.visible = i < assigned.size()
		if not ring.visible:
			continue
		var node := assigned[i]
		var radius := 21 if is_same(_ui.context.get("target"), node) else 16
		if ring.radius != radius:
			ring.radius = radius
			ring.queue_redraw()
		var center := Vector2(node.x, node.y) - _origin
		ring.transform = Transform2D(0.0, Vector2(1, 0.6), 0.0, center) * turn


static func ellipse(canvas: CanvasItem, pos: Vector2, radius: float, color: Color, aspect: float) -> void:
	var points := PackedVector2Array()
	for i in 41:
		var angle := TAU * i / 40
		points.append(pos + Vector2(cos(angle), sin(angle) * aspect) * radius)
	canvas.draw_polyline(points, color, 1.0, true)


func _weather(kind: String, strength: float) -> void:
	if strength <= 0:
		return
	var size := _screen.size
	var area := _screen.get_area() / (BASE_SIZE.x * BASE_SIZE.y)
	if kind in ["rain", "storm", "gale"]:
		var tint := Color("0c1a2950") if kind == "storm" else Color("2638422a")
		_sky.draw_rect(_screen, Color(tint, tint.a * strength))
	elif kind == "snow":
		_sky.draw_rect(_screen, Color(Color("bfced6"), strength * 36 / 255))
	elif _dark and kind != "cinders":
		for i in ceili(36 * area):
			var x := fmod(i * 233 + _time * (8 + i % 7), size.x)
			var y := fmod(i * 79 + _time * 7 + 4 * sin(i + _time), size.y)
			var a := (0.4 + 0.3 * sin(_time * 1.6 + i)) * _dark * strength
			var c := Color("aaa9a1") if i % 5 else Color("ff9954")
			_sky.draw_rect(Rect2(floorf(x), floorf(y), 1, 1), Color(c, a))


static func _bolt(start: Vector2, end: Vector2, fraction: float) -> Vector2:
	var h := -17 + 9 * fraction - 10 * sin(PI * fraction)
	return start.lerp(end, fraction) + Vector2(0, h)


func _arrow(fx: Dictionary) -> void:
	var age: float = fx.duration - fx.life - Rules.BOW_DRAW
	if age < 0:
		return
	var bow := Vector2(fx.x + 15 * fx.facing, fx.y - 15.5)
	var target := Vector2(fx.target.x, fx.target.y - 9)
	var size := ARROW.get_size()
	if bow.distance_to(target) < size.x:
		return

	age += _run.get("remainder", 0.0)
	var flight: float = fx.duration - Rules.BOW_DRAW - Rules.ARROW_FADE
	var t := minf(age, flight)
	var velocity := (target - bow) / flight
	velocity.y -= ARROW_GRAVITY * flight * 0.5
	var tip := bow + velocity * t + Vector2.DOWN * ARROW_GRAVITY * t * t * 0.5
	velocity.y += ARROW_GRAVITY * t
	var alpha := 1.0 - clampf((age - flight) / Rules.ARROW_FADE, 0.0, 1.0)
	draw_set_transform(tip - _origin, velocity.angle())
	draw_texture(ARROW, Vector2(-size.x, -size.y * 0.5), Color(Color.WHITE, alpha))
	draw_set_transform(-_origin)


func _heal_plus(at: Vector2, f: float, size: int) -> void:
	if f <= 0 or f >= 1:
		return

	var alpha := smoothstep(0, 0.18, f) * (1.0 - smoothstep(0.42, 1.0, f))
	var color := Color("94ff91", 0.68 * alpha)
	draw_texture_rect(_heal_glow, Rect2(at, Vector2.ZERO).grow(size), false, Color(Color.WHITE, 0.16 * alpha))

	var corner := (at - Vector2.ONE * size * 0.5).round()
	var arm := roundi(size / 3.0)
	draw_rect(Rect2(corner + Vector2(arm, 0), Vector2(size - 2 * arm, size)), color)
	draw_rect(Rect2(corner + Vector2(0, arm), Vector2(size, size - 2 * arm)), color)


func _heal_aura(target: Dictionary, mint: Color, f: float) -> void:
	const ASPECT := 0.26
	var feet := Sprites.actor_position(self, target) - _origin
	feet.y -= Rules.deck_height(_run, target)
	draw_set_transform(feet)

	var alpha := 1.0 - smoothstep(0.5, 1.0, f)
	var radius := 8.0 + 7.0 * smoothstep(0, 0.24, f)
	var height := 27.0 if target.kind == "settler" else 34.0
	var rise := height * (0.25 + 0.75 * ease(f, 0.38))
	draw_texture_rect(_heal_glow, Rect2(-22, -9, 44, 18), false, Color(Color.WHITE, 0.57 * alpha))
	draw_texture_rect(_heal_glow, Rect2(-18, -rise, 36, rise + 5), false, Color(Color.WHITE, 0.17 * alpha))
	ellipse(self, Vector2.ZERO, radius, Color("9aff92", 0.63 * alpha), ASPECT)

	for i in 16:
		var angle := TAU * (i + 0.25) / 16
		var side := cos(angle)
		var base := Vector2(side, ASPECT * sin(angle)) * radius
		var top := base - Vector2(0, rise * (1.0 + 0.2 * sin(i * 5 + f * 6)))
		var edge := Vector2(0.5 + 0.5 * (i % 3), 0)
		var light := Color("60ff78", alpha * (0.15 + 0.17 * absf(side)))
		var clear := Color(light, 0)
		draw_polygon(PackedVector2Array([base - edge, base + edge, top + edge, top - edge]),
				PackedColorArray([light, light, clear, clear]))

		var t := fposmod(i * 0.38 + f, 1.0)
		var mote := base - Vector2(0, t * rise)
		draw_rect(Rect2(mote.round(), Vector2.ONE), Color(mint, alpha * sin(PI * t)))

	_heal_plus(Vector2(-11, -5 - height * f), f / 0.74, 6)
	_heal_plus(Vector2(13, -height * f), (f - 0.1) / 0.82, 8)
	_heal_plus(Vector2(-6, 4 - height * 0.73 * f), (f - 0.34) / 0.66, 5)
	draw_set_transform(-_origin)


func _healing(fx: Dictionary, f: float) -> void:
	var target: Dictionary = _run.hero
	if fx.targetId:
		target = {}
		for person in _run.people + _run.visitors:
			if person.id == fx.targetId:
				target = person
				break
		if not target:
			return

	var mint := Color(fx.color)
	if fx.kind == "heal":
		_heal_aura(target, mint, f)
		return

	var feet := Vector2(target.x, target.y - Rules.deck_height(_run, target))
	var staff := Vector2(fx.x + 13 * fx.facing, fx.y - 25)
	# The light leaves the raised staff, then blooms around the moving patient.
	if f < 0.68:
		for i in 9:
			var t := clampf((f - 0.12 - i * 0.023) / 0.36, 0, 1)
			var point := staff.lerp(feet, t) - Vector2(0, 12 * t + 14 * sin(PI * t))
			var size := 3 if i < 3 else 2
			var tint := Color("fff7ce") if i == 0 else Color(mint, 1 - i * 0.1)
			draw_rect(Rect2(point.round() - Vector2.ONE, Vector2(size, size)), tint)
			if i == 0:
				draw_texture_rect(_glow, Rect2(point, Vector2.ZERO).grow(11), false, Color(mint, 0.55))
	if f < 0.45:
		return
	var bloom := (f - 0.45) / 0.55
	var alpha := 1.0 - smoothstep(0.55, 1.0, bloom)
	draw_texture_rect(_glow, Rect2(feet - Vector2(0, 11), Vector2.ZERO).grow(23), false, Color(mint, 0.5 * alpha))
	ellipse(self, feet, 5 + bloom * 12, Color(mint, alpha), 0.42)
	for i in 8:
		var angle := TAU * i / 8 + bloom
		var mote := feet + Vector2(14 * cos(angle), 5 * sin(angle) - 25 * bloom)
		draw_rect(Rect2(mote.round(), Vector2(2, 2)), Color(mint, alpha))
	var mark := (feet - Vector2(0, (42 if not fx.targetId else 32) + 10 * bloom)).round()
	for thickness in [2, 1]:
		var color := Color("164442" if thickness == 2 else "acffcd", alpha)
		draw_rect(Rect2(mark - Vector2(3, 0), Vector2(7, 1)).grow(thickness), color)
		draw_rect(Rect2(mark - Vector2(0, 3), Vector2(1, 7)).grow(thickness), color)


func _effects() -> void:
	for fx in _run.effects:
		if fx.life > fx.duration:
			continue
		var f: float = 1 - fx.life / fx.duration
		var c := Color(fx.color, minf(1, 2 - f * 2))
		var start := Vector2(fx.x, fx.y)
		var end := Vector2(fx.endX, fx.endY)
		match fx.kind:
			"ashore", "departure":
				Crossing.voyage(self, _run, fx.kind, start, f, _time)
			"salvage":
				Carts.unload(self, start, end, f, c, fx.goods)
			"catch":
				Sprites.Fishing.landed(self, start, end, f, c)
			"heal", "hymn", "mercy":
				_healing(fx, f)
			"arrow":
				_arrow(fx)
			"bolt":
				draw_line(_bolt(start, end, maxf(0, f - 0.35)), _bolt(start, end, f), c, 2, true)
			"slash":
				CombatArt.slash(self, start, end, f, c)
			"wound", "damage", "ready", "ultimate":
				continue
			"power", "ring":
				var power: bool = fx.kind == "power"
				var r: float = (Rules.POWER_RADIUS if power else 25) * f
				if power:
					draw_arc(start, r, 0, TAU, 96, Color(c, c.a * 0.7), 2, true)
					var bounds := Rect2(start, Vector2.ZERO).grow(r + 1)
					draw_texture_rect(_glow, bounds, false, Color(c, c.a * 0.22))
				else:
					ellipse(self, start, r, c, 0.6)
				for i in 12:
					var offset := Vector2(sin(i * 3.8) * r, -f * 17 + cos(i * 3.8) * r * 0.65)
					draw_rect(Rect2(start + offset, Vector2(2, 2)), c)
			_:
				# Burst meshes share a fixed set of phases. Only advance continuous strokes between ticks.
				if fx.kind in ["sweep", "note", "briar", "sear", "fork", "requiem"]:
					f = minf(1, f + _run.get("remainder", 0.0) / fx.duration)
					c.a = minf(1, 2 - f * 2)
				CombatArt.spell(self, fx, start, end, f, c, _glow)
	var fire: Variant = _run.hearth
	if fire:
		if fire.has("research"):
			var y: float = fire.y - (36 if fire.level == 3 else 23)
			for x: float in [fire.x - 17, fire.x + 17]:
				draw_texture_rect(_glow, Rect2(x - 11, y - 11, 22, 22), false, Color("ff882780"))
		for i in 14:
			var f := fmod(i / 14.0 + _time * 0.7, 1)
			var x: float = fire.x + sin(_time * 3 + i) * (4 + 8 * f) + 10 * f
			var y: float = fire.y - 12 - f * (23 + 6 * fire.level)
			draw_rect(Rect2(floorf(x), floorf(y), 1, 2), Color("ff8b38") if i % 2 else Color("ffda89"))


func _combat_labels() -> void:
	var placed: Array[Vector2] = []
	for fx: Dictionary in _run.effects:
		if fx.kind not in ["wound", "damage", "ready", "ultimate"]:
			continue
		var f: float = 1 - maxf(0, fx.life - _run.get("remainder", 0.0)) / fx.duration
		var tint := Color(fx.color, minf(1, 3 * (1 - f)))
		var height := 64 if fx.kind == "damage" and fx.enemy in ["brute", "boar", "herald"] else 28
		var at := Vector2(fx.x, fx.y - height - 17 * f)
		if fx.kind in ["ultimate", "ready"]:
			if fx.kind == "ready" and _run.hero.has("ultimate"):
				continue
			var name: String = Rules.hero_data(_run).skills[3].name
			CombatArt.label(self, at - Vector2(0, 45), name + " ready" if fx.kind == "ready" else name, 18, tint)
			continue
		if placed.size() >= 16 and fx.kind == "damage":
			continue
		for pos in placed:
			if absf(at.x - pos.x) < 14 and absf(at.y - pos.y) < 10:
				at.y = pos.y - 11
		placed.append(at)
		var wound: bool = fx.kind == "wound"
		CombatArt.label(self, at, ("-" if wound else "") + str(fx.amount), 18 if wound else 15, tint)


func _bar(unit: Dictionary, height: int, color: Color, fraction: float) -> void:
	var pos := Sprites.actor_position(self, unit)
	var x := pos.x - 10
	var y := pos.y - height
	draw_rect(Rect2(x - 1, y - 1, 22, 4), Color("211c28"))
	draw_rect(Rect2(x, y, ceili(20.0 * fraction), 2), color)


func _prayer(unit: Dictionary) -> void:
	var feet := Vector2(unit.x, unit.y)
	ellipse(self, feet, 9, Color("85caff"), 0.4)
	for i in 5:
		var phase := fposmod(_time * 0.8 + i * 0.2, 1)
		var p := feet + Vector2(9 * cos(i * 2.4 + phase), -24 * phase)
		draw_rect(Rect2(p.round(), Vector2(2, 2)), Color("b4efff", sin(PI * phase)))


static func post_ring(canvas: CanvasItem, center: Vector2, radius: int, color: Color) -> void:
	canvas.draw_arc(center, radius, 0, TAU, 96, Color("101316af"), 3, true)
	canvas.draw_arc(center, radius, 0, TAU, 96, color, 1, true)


func _watchtower(tower: Dictionary) -> void:
	if not is_same(_ui.context.get("target"), tower):
		return
	var center := Vector2(tower.x, tower.y)
	var crew := Rules.posted_troop(_run, tower, "deck")
	if not _run.rallyAll and Rules.posted_troop(_run, tower, "guard"):
		post_ring(self, center, Rules.POST_RADIUS, Color("ffe6ad"))
	if not _run.rallyAll and crew:
		post_ring(self, center, Rules.post_radius(_run, crew.kind, tower.kind), Color("addec6"))
	else:
		post_ring(self, center, Rules.sight_radius(_run, tower), Color("b0c9df"))


func _boar(boar: Dictionary) -> void:
	var pos := Vector2(boar.x, boar.y)
	if boar.stun > 0:
		for i in 3:
			var angle := _time * 6 + TAU * i / 3
			var star := (pos + Vector2(cos(angle) * 11, -46 + sin(angle) * 3)).round()
			draw_rect(Rect2(star - Vector2(3, 1), Vector2(7, 3)), Color("443221"))
			draw_rect(Rect2(star - Vector2(2, 0), Vector2(5, 1)), Color("ffdf80"))
			draw_rect(Rect2(star - Vector2(0, 2), Vector2(1, 5)), Color("fff7c0"))
	if boar.has("charge") and boar.moving:
		var dir := Vector2(boar.charge.dx, boar.charge.dy)
		for i in 8:
			var t := fposmod(_run.elapsed * 3 + i * 0.125, 1.0)
			var dust := pos - dir * (12 + 48 * t) + dir.orthogonal() * sin(i * 23) * 14
			draw_rect(Rect2(dust.round(), Vector2.ONE * (4 - 3 * t)), Color("ffce88", 1.0 - t))


static func charge_path(canvas: CanvasItem, boar: Dictionary) -> void:
	var pos := Vector2(boar.x, boar.y)
	var dir := Vector2(boar.charge.dx, boar.charge.dy)
	var side := dir.orthogonal()
	var end: Vector2 = pos + dir * boar.charge.left
	var progress: float = 1.0 - boar.attack / Rules.Boar.WINDUP
	canvas.draw_line(pos, end, Color("f041252e"), 38)
	for sign_x: int in [-1, 1]:
		var edge := side * 19 * sign_x
		canvas.draw_line(pos + edge, end + edge, Color("6b1a1b"), 3)
		canvas.draw_line(pos + edge, end + edge, Color("ff8952"), 1)
	for i in range(1, 7):
		var tip := pos + dir * (i * Rules.Boar.RUN / 6)
		var base := tip - dir * 8
		var arrow := PackedVector2Array([base + side * 9, tip, base - side * 9])
		canvas.draw_polyline(arrow, Color("521922"), 4)
		canvas.draw_polyline(arrow, Color("ffe292") if i <= progress * 7 else Color("ff7043"), 2)


func _markers() -> void:
	for visitor in _run.visitors:
		if visitor.has("hunter") and not visitor.waiting:
			_bar(visitor, 32, Color("9dffdc"), visitor.hp / visitor.maxHp)
			_tip(visitor, 38, Color("9dffdc"), 4)
	for animal: Dictionary in _run.wildlife.values():
		if animal.hp or animal.hit > Rules.HIT_FLASH:
			continue
		var carrier: Variant = Rules.worker(_run, animal)
		if carrier:
			var top := 36 if carrier.hp < carrier.maxHp else 25
			if carrier.kind == "archer" and not animal.has("food"):
				top = 41 if carrier.hp < carrier.maxHp else 35
			_tip(carrier, top, Color("ffae85"), 4)
		elif not animal.has("food"):
			_tip(animal, 18, Color("ffae85"), 4)
	var banners := Rules.heralds(_run.enemies)
	for enemy in _run.enemies:
		if enemy.kind == "brute":
			var pos := Sprites.actor_position(self, enemy) - Vector2(26, 40)
			var fraction: float = enemy.hp / enemy.maxHp
			draw_rect(Rect2(pos - Vector2.ONE, Vector2(54, 6)), Color("211c28"))
			draw_rect(Rect2(pos, Vector2(ceili(52 * fraction), 4)), Color("ff492b") if fraction <= 0.5 else Color("ff925c"))
			for i in 5:
				draw_rect(Rect2(pos + Vector2(i * 13, -1), Vector2(1, 2)), Color("ffde89"))
			continue
		var height := 24
		if enemy.kind == "boar":
			height = 56
			_boar(enemy)
		elif enemy.kind == "herald":
			height = 55
		elif Rules.herald_near(banners, enemy):
			CombatArt.haste(self, enemy)
		_bar(enemy, height, Color("ff795e"), enemy.hp / float(enemy.maxHp))
	for unit in [_run.hero] + _run.people:
		if unit.carrying == "cart":
			_tip(unit, 36 if unit.hp < unit.maxHp else 25, Color(Rules.Cart.LOADS[unit.job].color))
		elif unit.carrying == "food" and unit.job and not _run.wildlife.has(unit.job):
			var source: Dictionary = Rules.employed_at(_run, unit)
			if source.kind == "fishery" and unit.job != source.id:
				_tip(unit, 36 if unit.hp < unit.maxHp else 25, Color("ffae85"), 4)
		var height := 26 if unit.kind == "settler" else 32 + Rules.deck_height(_run, unit)
		if unit.has("gathering"):
			height = 33
		if unit.kind == "priest":
			height += 2 # Clear the mitre.
			_bar(unit, height, Color("6ebdff"), unit.mana / float(Rules.UNITS.priest.mana))
			height += 4
			if unit.has("prayerSlot"):
				_prayer(unit)
		if unit.hp < unit.maxHp:
			_bar(unit, height, Color("94efaf"), unit.hp / float(unit.maxHp))
	for piece in _run.map.structures.values():
		if piece.kind in Rules.BRIDGES:
			continue
		var health: int = Rules.BUILDINGS[piece.kind].health
		if piece.hp < health:
			_bar(piece, 34 if piece.kind in Rules.GATES else 28, Color("ffbf58"), piece.hp / float(health))
	for building in _run.buildings:
		if building.kind in Rules.TOWERS:
			_watchtower(building)
		var vacant := false
		if building.kind == "hunting_hut":
			if is_same(_ui.context.get("target"), building):
				post_ring(self, Vector2(building.x, building.y), Rules.Hunting.hut_radius(_run), Color("addec6"))
			vacant = not Rules.posted_troop(_run, building, "hunter")
		elif building.kind in ["farm", "fishery", "quarry"]:
			vacant = building.get("amount", 1) and not Rules.worker(_run, building)
		elif building.kind == "storage":
			vacant = Rules.Depot.crew(_run, building).size() < 2
			if is_same(_ui.context.get("target"), building):
				post_ring(self, Vector2(building.x, building.y), Rules.Depot.RADIUS, Color("ffdf86"))
		var marker_height := 28
		if building.kind in ["hunting_hut", "fishery"]:
			marker_height = 65 if building.kind == "fishery" and building.level == 2 else 50
			if Rules.stored_food(_run, building):
				_tip(building, marker_height + (8 if vacant else 0), Color("ffae85"), 4)
		elif building.kind == "quarry":
			marker_height = 58
		elif building.kind == "storage":
			marker_height = 50
		if vacant:
			var top: float = building.y - marker_height
			draw_rect(Rect2(building.x - 4, top, 8, 12), Color("402132"))
			draw_rect(Rect2(building.x - 1, top + 2, 2, 5), Color("ffdd6d"))
			draw_rect(Rect2(building.x - 1, top + 8, 2, 2), Color("ffdd6d"))
		if building.boost:
			ellipse(self, Vector2(building.x, building.y), 22, Color("ffcf7e"), 0.6)


func _toll() -> void:
	var altar := Rules.hero_altar(_run)
	var radius := Rules.toll_radius(_run)
	var active := Rules.toll_active(_run)
	var color := Color(Rules.HEROES.cantor.color)
	if altar and Rules.Tech.OATH in _run.tech:
		if not active:
			draw_arc(Vector2(altar.x, altar.y), radius, 0, TAU, 96, Color(color, 0.44), 1, true)
		for person in _run.people:
			if person.kind in Rules.TROOPS and Rules.distance(altar, person) <= radius:
				var pos := Vector2(person.x, person.y - 7 - Rules.deck_height(_run, person))
				draw_arc(pos, 9, PI * 0.2, PI * 0.8, 14, color, 2, true)
	if not active:
		return
	var remaining: float = _run.hero.power - (Rules.HEROES.cantor.skills[2].cooldown - Rules.TOLL_DURATION)
	var pulse := 1.0 - fposmod(remaining, 1.0)
	for source in [_run.hero, altar, _run.hearth if Rules.Tech.LEGACY in _run.tech else null]:
		if not source:
			continue
		var center := Vector2(source.x, source.y)
		draw_arc(center, radius, 0, TAU, 96, Color("141638ad"), 3, true)
		draw_arc(center, radius, 0, TAU, 96, color, 1.5, true)
		draw_arc(center, radius * pulse, 0, TAU, 96, Color(color, (1.0 - pulse) * 0.65), 2, true)


func _brackets(base: Rect2, color: Color) -> void:
	for i: int in [-1, 1]:
		for j: int in [-1, 1]:
			var corner := base.get_center() + Vector2(i, j) * (base.size * 0.5 - Vector2.ONE)
			draw_rect(Rect2(corner, Vector2(-7 * i, -2 * j)).abs(), color)
			draw_rect(Rect2(corner, Vector2(-2 * i, -7 * j)).abs(), color)


func _tip(unit: Dictionary, offset: int, color: Color, size := 5) -> void:
	var pos := Sprites.actor_position(self, unit)
	var x := pos.x
	var y := pos.y - offset + roundi(1.5 * sin(_time * 4))
	for i in size:
		draw_rect(Rect2(x - i - 1, y - i - 1, i * 2 + 3, 3), Color("151d2b"))
	for i in size:
		draw_rect(Rect2(x - i, y - i, i * 2 + 1, 1), color)


func _draw_sky() -> void:
	if not _run:
		return
	var blend := Rules.weather_blend(_run)
	_weather(_run.previousWeather, 1 - blend)
	_weather(_run.weather, blend)
	if _flashes and _run.lightning:
		_sky.draw_rect(_screen, Color(Color("e6efff"), _run.lightning))
	_sky.draw_set_transform(Vector2.ZERO, 0, _screen.size / BASE_SIZE)
	_sky.draw_texture(_vignette, Vector2(-60, -205))


func _draw() -> void:
	if not _run:
		return
	draw_set_transform(-_origin)
	if _run.hero.kind == "cantor":
		_toll()
	if _run.has("beacon"):
		Crossing.traffic(self, _run, Rect2(_origin, _screen.size), _time)
	CombatArt.fields(self, _run.hero, _run.elapsed, _glow, _run.get("remainder", 0.0))
	_effects()
	if not _ui.panel:
		CombatArt.aim(self, _run, _ui.get("aim", Vector2.ZERO), _aim_opacity)
	CombatArt.threats(self, _run.enemies, _run.elapsed)
	_markers()
	_combat_labels()

	var hero: Dictionary = _run.hero
	if not _run.hearth:
		# The prompt and interaction use the current tick's site, even mid-stride.
		var target: Dictionary = _ui.get("hero", hero)
		var pos := {"x": Rules.center(target.x), "y": Rules.center(target.y)}
		_brackets(Rules.site_rect(pos), Color("ff7d69") if Rules.site_error(_run, pos) else Color("ffefac"))
	if _ui.panel == "place":
		var cursor: Dictionary = _ui.cursor
		if cursor.kind in Rules.ARCHER_TOWERS or cursor.kind == "hunting_hut":
			for animal: Dictionary in Rules.prey_in_range(_run, cursor):
				_tip(animal, 35, Color("addec6"))
		elif cursor.kind == "woodcutter_hut":
			for tree in Rules.timber_in_range(_run, cursor):
				_tip(tree, 14 if tree.has("felledAt") else 32, Color("ffdf86"), 3)
		var base := Rules.site_rect(cursor)
		if cursor.get("queued", false):
			_brackets(base, Color("ffdf86"))
			return
		var color := Color("ff7570") if _placement_issue else Color("a9ffb2")
		draw_rect(base.grow(-2), Color(color, 66.0 / 255))
		if cursor.kind in Rules.PLANTS:
			Terrain.preview_resource(self, cursor.kind, Vector2(cursor.x, cursor.y), false, 1)
		elif not structure_preview:
			Sprites.draw_building(self, cursor, _time, 0.8, _run)
		if not _placement_issue and cursor.kind in ["farm", "windmill"]:
			for plot in Rules.windmill_preview(_run, cursor):
				if not is_same(plot, cursor):
					_brackets(Rules.site_rect(plot).grow(-2), Color("ffdf86"))
		_brackets(base, color)
	else:
		if not _ui.has("aim") or hero.dash:
			_tip(hero, 36 if hero.hp < hero.maxHp else 30, Color("ffdf86"))
		if not _run.enemies:
			for visitor in _run.visitors:
				if visitor.waiting:
					var height := 33 if visitor.role else 25
					_tip(visitor, 55 if visitor.role == "merchant" else height, Color("9dffdc"), 3)
