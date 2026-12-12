extends Node2D

const Rules = preload("res://sim/rules.gd")
const Terrain = preload("terrain.gd")
const Sprites = preload("sprites.gd")
const Lighting = preload("lighting.gd")
const Overlay = preload("overlay.gd")

var _terrain := Terrain.new()
var _sprites := Sprites.new()
var _lights := Lighting.new()
var _overlay := Overlay.new()
var _run: Dictionary
var _ui: Dictionary
var _origin: Vector2
var _time: float


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_lights)
	add_child(_overlay)


# Shared by the viewport, HUD and pointer. Keep scalar precision until the
# final round, including JS rounding toward +infinity at negative halves.
static func camera(run: Dictionary, ui: Dictionary = {}) -> Vector2:
	var cx: float = run.hero.x
	var cy: float = run.hero.y
	if ui.get("panel") == "place":
		cx = clampf(run.hearth.x, ui.cursor.x - 180, ui.cursor.x + 180)
		cy = clampf(run.hearth.y, ui.cursor.y - 68, ui.cursor.y + 68)
	var x := clampf(cx - 320, -48, run.map.cols * Rules.TILE - 592)
	var y := clampf(cy - 190, -135, run.map.rows * Rules.TILE - 260)
	return Vector2(floorf(x + 0.5), floorf(y + 0.5))


func update_view(run: Dictionary, ui: Dictionary, settings: Dictionary) -> void:
	visible = not run.is_empty()
	if not visible:
		return
	_run = run
	_ui = ui
	_origin = camera(run, ui)
	_time = ui.time
	_terrain.prepare(run.map)
	var dusk: float = (run.clock - Rules.DUSK + 12) / 13.0
	var dawn: float = (Rules.CYCLE - run.clock) / 8.0
	var dark := clampf(minf(dusk, dawn), 0, 1)
	_lights.illuminate(run, _origin, _time, dark)
	_overlay.update_view(run, ui, settings, _origin, dark)
	queue_redraw()


func _range() -> void:
	var pos := Vector2(_ui.cursor.x, _ui.cursor.y)
	var radius := Rules.toll_radius(_run) if _ui.cursor.kind == "hall" else Rules.defense_range(_run, _ui.cursor.kind)
	if radius:
		var step := 1.0 / radius
		var angle := 0.0
		while angle < TAU:
			draw_arc(pos, radius, angle, minf(TAU, angle + 5 * step), 3, Color("ffec9b"), 1, true)
			angle += 9 * step
	for i in range(-4, 5):
		for j in range(-4, 5):
			var p := pos + Vector2(i, j) * Rules.TILE - Vector2.ONE
			draw_rect(Rect2(p, Vector2(2, 2)), Color("fff8c988"))


static func _obscures(object: Dictionary, targets: Array) -> bool:
	for p in targets:
		if object.y >= p.y and object.y - p.y < 45 and absf(object.x - p.x) < 20:
			return true
	return false


func _in_view(a: Dictionary) -> bool:
	return a.x > _origin.x - 36 and a.x < _origin.x + 676 \
		and a.y > _origin.y - 22 and a.y < _origin.y + 431


func _draw() -> void:
	if not _run:
		return
	draw_set_transform(-_origin)
	_terrain.draw_ground(self, _origin, _time)
	if _ui.panel == "place":
		_range()
	elif _ui.context.get("target"):
		var target: Dictionary = _ui.context.target
		Overlay.ellipse(self, Vector2(target.x, target.y), 17, Color("ffeda9"), 0.6)

	var priority_actors: Array = [_run.hero] + _run.enemies
	var objects: Array = _run.buildings + [_run.altar] + _run.people + priority_actors
	for person in _run.people:
		if person.carrying == "cart":
			priority_actors.append(person)
			break
	var visible_through_trees := priority_actors.duplicate()
	for kind in ["bell", "cart"]:
		var landmark: Dictionary = _run.map.get(kind, {})
		if landmark:
			objects.append(landmark)
			visible_through_trees.append(landmark)
	if _run.visitor:
		objects.append(_run.visitor)
	for node in _run.map.nodes:
		if node.amount and _in_view(node):
			objects.append(node)
	# Godot's sort isn't stable. Equal foot heights retain the original layer order.
	var order := range(objects.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return a < b if objects[a].y == objects[b].y else objects[a].y < objects[b].y
	)
	for index in order:
		var object: Dictionary = objects[index]
		if not _in_view(object):
			continue
		var opacity := 1.0
		var targets: Array = visible_through_trees if object.kind == "wood" else priority_actors
		if (object.kind in ["wood", "bell", "cart"] or object.has("level")) and _obscures(object, targets):
			opacity = 0.47
		if object.kind == "bell":
			Terrain.draw_bell(self, object, _time, opacity)
		elif object.kind == "cart":
			Terrain.draw_cart(self, object, _time, opacity)
		elif object.has("amount"):
			_terrain.draw_node(self, object, _time, opacity)
		elif object.has("level"):
			Sprites.draw_building(self, object, _time, opacity)
		else:
			_sprites.draw_actor(self, object, _origin, _time)
