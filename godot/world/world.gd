extends Node2D

const Rules = preload("res://sim/rules.gd")
const Terrain = preload("terrain.gd")
const Carts = preload("carts.gd")
const Sprites = preload("sprites.gd")
const Streets = preload("streets.gd")
const Fishing = preload("fishing.gd")
const Lighting = preload("lighting.gd")
const Precipitation = preload("precipitation.gd")
const Overlay = preload("overlay.gd")
const Placement = preload("placement.gd")
const FADE_HEIGHT := 45
const HUT_FADE_HEIGHT := FADE_HEIGHT + Rules.TILE
const WIDE_BUILDING_REACH := 38

var _terrain := Terrain.new()
var _ground := Node2D.new()
var _magma := Sprite2D.new()
var _surf := Sprite2D.new()
var _schools := Node2D.new()
var _school_shader := ShaderMaterial.new()
var _objects := Node2D.new()
var _sprites := Sprites.new()
var _lights := Lighting.new()
var _rain := Precipitation.new()
var _snow := Precipitation.new(true)
var _overlay := Overlay.new()
var _placement := Placement.new()
var _run: Dictionary
var _structures: Dictionary
var _ui: Dictionary
var view: Rect2
var _time: float


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	_magma.centered = false
	_magma.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_magma.material = ShaderMaterial.new()
	_magma.material.shader = preload("magma.gdshader")
	_ground.add_child(_magma)
	_surf.centered = false
	_surf.material = ShaderMaterial.new()
	_surf.material.shader = preload("surf.gdshader")
	_ground.add_child(_surf)
	_ground.add_child(_rain.impacts)
	_ground.add_child(_snow.impacts)
	_school_shader.shader = preload("schools.gdshader")
	_schools.material = _school_shader
	_schools.draw.connect(_draw_schools)
	_ground.add_child(_schools)
	add_child(_overlay.ground_rings)
	_objects.draw.connect(_draw_objects)
	add_child(_objects)
	add_child(_lights)
	add_child(_placement)
	add_child(_rain)
	add_child(_snow)
	add_child(_overlay)
	# After the weather tint and vignette, below markers and prompts.
	_overlay.add_child(_lights.firelight)


static func camera(run: Dictionary, ui: Dictionary = {}, size := Vector2(640, 360),
		pixels := Vector2.ONE) -> Vector2:
	const MINIMUM := Vector2(-48, -135)
	var limit := Vector2(run.map.cols * Rules.TILE + 48, run.map.rows * Rules.TILE + 100) - size
	var half := size * 0.5
	var cx: float = run.hero.x
	var cy: float = run.hero.y
	if ui.get("panel") == "place":
		if ui.cursor.has("mouse_camera"):
			return ui.cursor.mouse_camera.clamp(MINIMUM, limit)
		var reach := half - Vector2(140, 112)
		cx = clampf(run.hearth.x, ui.cursor.x - reach.x, ui.cursor.x + reach.x)
		cy = clampf(run.hearth.y, ui.cursor.y - reach.y, ui.cursor.y + reach.y)
	# Snap the anchor separately so an odd window size can't move the hero by a pixel.
	var focus := Sprites.snap_to_pixel(cx, cy, pixels)
	var anchor := Sprites.snap_to_pixel(half.x, half.y + 10, pixels)
	return (focus - anchor).clamp(MINIMUM, limit)


# The world and HUD share the same sightings. Keep every raider in the simulation.
static func visible_state(run: Dictionary) -> Dictionary:
	if not Rules.night(run) or not run.enemies:
		return run
	# Most of an approaching wave is outside every light. Keep the inclusive
	# distance check for enemies inside or on the edge of the combined bounds.
	var bounds := Rect2(Vector2(run.hero.x, run.hero.y), Vector2.ZERO)
	for source: Dictionary in [run.hero] + run.people + run.buildings:
		var point := Rect2(Vector2(source.x, source.y), Vector2.ZERO)
		bounds = bounds.merge(point.grow(Rules.sight_radius(run, source)))
	bounds = bounds.grow(1)
	var scene := run.duplicate()
	scene.enemies = run.enemies.filter(func(e: Dictionary) -> bool:
		return bounds.has_point(Vector2(e.x, e.y)) and Rules.in_sight(run, e)
	)
	return scene


func _gathering_poses(run: Dictionary) -> Dictionary:
	var scene := run
	for i in run.people.size():
		var worker: Dictionary = run.people[i]
		if worker.kind != "settler" or not worker.job or run.sites.has(worker.job) or not _in_view(worker):
			continue
		var target: Dictionary = Rules.employed_at(run, worker)
		var pose: Dictionary
		if target.kind == "farm" and worker.work > 0:
			pose = Sprites.farmer_pose(worker, target.crop)
		elif target.kind in ["wood", "stone", "quarry"]:
			var distance := Rules.distance(worker, target)
			if distance >= Rules.HAUL_REACH + Rules.TILE:
				continue

			# Line up with the drawn trunk or rock without changing the route or delivery time.
			var foot := Vector2(target.x, target.y) if target.kind == "quarry" else _terrain.node_position(target)
			var blend := smoothstep(Rules.HAUL_REACH, Rules.HAUL_REACH + Rules.TILE, distance)
			pose = Sprites.gathering_pose(run, worker, target, foot, blend)
		else:
			continue

		if is_same(scene, run):
			scene = run.duplicate()
			scene.people = run.people.duplicate()
		scene.people[i] = pose
	return scene


func update_view(run: Dictionary, ui: Dictionary, settings: Dictionary) -> void:
	visible = not run.is_empty()
	if not visible:
		return
	_ui = ui
	var size := get_viewport_rect().size / scale
	var pixels := Sprites.pixel_scale(self)
	position = scale * Sprites.sampling_offset(pixels)
	view = Rect2(camera(run, ui, size, pixels), size)
	_time = ui.time
	_terrain.prepare(run.map, view)
	run = _gathering_poses(run)
	_run = run
	_magma.visible = Rules.is_ashlands(run.map)
	if _magma.visible:
		_magma.texture = _terrain.water_mask
		_magma.position = -view.position
		_magma.material.set_shader_parameter("seconds", _time)
	_surf.visible = Rules.is_coast(run.map)
	if _surf.visible:
		_surf.texture = _terrain.water_mask
		_surf.position = -view.position
		_surf.material.set_shader_parameter("seconds", _time)
		var gale := lerpf(float(run.previousWeather == "gale"), float(run.weather == "gale"), Rules.weather_blend(run))
		_surf.material.set_shader_parameter("gale", gale)
	var dusk: float = (run.clock - Rules.DUSK + 12) / 13.0
	var dawn: float = (Rules.CYCLE - run.clock) / 8.0
	var dark := clampf(minf(dusk, dawn), 0, 1)
	_lights.illuminate(run, view, _time, dark, _magma.texture if _magma.visible else null)
	_rain.update_view(run, view, _time)
	_snow.update_view(run, view, _time)
	_placement.update_view(run, ui, view)
	_overlay.update_view(run, ui, settings, view, dark, _terrain.nodes)
	_structures = Sprites.structure_tiles(run, _overlay.structure_preview)
	_ground.queue_redraw()
	_schools.queue_redraw()
	_objects.queue_redraw()
	queue_redraw()


func _range() -> void:
	var pos := Vector2(_ui.cursor.x, _ui.cursor.y)
	var kind: String = _ui.cursor.kind
	var radius := 0 if kind in Rules.PLANTS else Rules.defense_range(_run, kind)
	if kind in Rules.HERO_ALTARS:
		radius = Rules.toll_radius(_run) if _run.hero.kind == "cantor" else Rules.POWER_RADIUS
	elif kind in Rules.COMMON_ALTARS:
		radius = Rules.COMMON_ALTAR_RADIUS
	elif kind in Rules.TOWERS:
		radius = Rules.sight_radius(_run, _ui.cursor)
		var crew := "priest" if kind == "rune_tower" else "archer"
		Overlay.post_ring(self, pos, Rules.post_radius(_run, crew, kind), Color("addec6"))
	elif kind == "hunting_hut":
		Overlay.post_ring(self, pos, Rules.Hunting.hut_radius(_run), Color("addec6"))
	elif kind == "woodcutter_hut":
		radius = Rules.WOODCUTTER_RADIUS
	if radius:
		var step := 1.0 / radius
		var angle := 0.0
		while angle < TAU:
			draw_arc(pos, radius, angle, minf(TAU, angle + 5 * step), 3, Color("ffec9b"), 1, true)
			angle += 9 * step


static func _obscures(object: Dictionary, targets: Array) -> bool:
	var x: float = Rules.site_rect(object).get_center().x if object.kind == "mill" else object.x
	var reach := 31 if object.kind == "mill" else 20
	var height := FADE_HEIGHT
	if object.kind in Rules.FORTIFICATIONS:
		height = 27 if object.kind in Rules.GATES else 20
	for p in targets:
		if object.y < p.y or object.y - p.y >= (HUT_FADE_HEIGHT if p.kind == "woodcutter_hut" else height):
			continue
		if object.kind == "cart" and p.get("job") == object.id:
			# The rear worker leans over the load when travelling south.
			var clearance := 22 if object.get("pusher") == p.id else 34
			if object.y - p.y >= clearance:
				continue
		var target_x: float = Rules.site_rect(p).get_center().x if p.kind == "mill" else p.x
		var width := 28 if p.kind == "quarry" else reach
		if p.kind in ["mill", "woodcutter_hut"]:
			width = WIDE_BUILDING_REACH
		if absf(x - target_x) < width:
			return true
	return false


static func _faded_trees(map: Dictionary, targets: Array) -> Dictionary:
	var faded := {}
	for target: Dictionary in targets:
		var x: float = Rules.site_rect(target).get_center().x if target.kind == "mill" else target.x
		# The fenced yard extends below the hut's pivot.
		var height := HUT_FADE_HEIGHT if target.kind == "woodcutter_hut" else FADE_HEIGHT
		var area := Rect2(x - WIDE_BUILDING_REACH, target.y, 2 * WIDE_BUILDING_REACH, height).grow(1)
		for node in Rules.resources_in(map, area):
			if node.kind == "wood" and not node.has("felledAt") and not is_same(node, target) and _obscures(node, [target]):
				faded[node.id] = true
	return faded


func _in_view(a: Dictionary) -> bool:
	var left := 44 if a.kind == "mill" else 36
	return a.x > view.position.x - left and a.x < view.end.x + 36 \
		and a.y > view.position.y - Rules.TILE and a.y < view.end.y + 71


func _draw_ground() -> void:
	if _run:
		_ground.draw_set_transform(-view.position)
		_terrain.draw_ground(_ground, view, _time, _run.elapsed)
		for piece: Dictionary in _run.map.structures.values():
			if piece.kind in Rules.GATES and _in_view(piece):
				var vertical := Sprites.gate_vertical(_run.map, piece, _structures)
				Streets.ruts(_ground, Vector2(piece.x, piece.y), vertical, Rules.is_ashlands(_run.map))


func _draw_schools() -> void:
	if _run:
		_school_shader.set_shader_parameter("water_mask", _terrain.water_mask)
		_school_shader.set_shader_parameter("origin", view.position)
		_school_shader.set_shader_parameter("view_size", view.size)
		Fishing.schools(_schools, _run, view, _time)


func _draw() -> void:
	if not _run:
		return
	draw_set_transform(-view.position)
	Streets.draw(self, _run, view)
	# Decks stay above water and magma, underneath every crossing actor.
	for piece: Dictionary in _run.map.structures.values():
		if piece.kind in Rules.BRIDGES and _in_view(piece):
			Sprites.draw_building(self, piece, _time, 1.0, _run, _structures)
	if _ui.panel == "place":
		_range()
	elif _ui.context.get("target"):
		var target: Dictionary = _ui.context.target
		if target.kind == "mill":
			Overlay.ellipse(self, Rules.site_rect(target).get_center(), 29, Color("ffeda9"), 0.4)
		else:
			Overlay.ellipse(self, Vector2(target.x, target.y), 17, Color("ffeda9"), 0.6)
	Fishing.docks(self, _run, _time)
	for e: Dictionary in _run.enemies:
		if e.has("windup"):
			var area: Dictionary = e.windup
			var alpha: float = 0.14 + 0.18 * (1 - area.left / area.duration)
			draw_circle(Vector2(area.x, area.y), area.radius, Color("ff2638", alpha))
	if Rules.Boar.active(_run) and _run.enemies[0].attack > 0:
		Overlay.charge_path(self, _run.enemies[0])


func _draw_objects() -> void:
	if not _run:
		return
	_objects.draw_set_transform(-view.position)
	var priority_actors: Array = [_run.hero] + _run.enemies
	var objects: Array = _run.buildings + _run.sites.values() + [_run.altar] + _run.people + priority_actors
	# A fatal shot removes the raider from combat before its death ring starts.
	for fx: Dictionary in _run.effects:
		if fx.has("fallen") and fx.life > fx.duration:
			objects.append(fx.fallen)
	for visitor in _run.visitors:
		if visitor.has("hunter"):
			priority_actors.append(visitor)
	var visible_through_trees := []
	for person in _run.people:
		if Rules.rallied(_run, person) or person.job in Rules.Cart.LOADS or person.has("spot") or person.has("bank") \
				or person.carrying in ["food", "wood"] or person.has("gathering") or _run.sites.has(person.job):
			priority_actors.append(person)
		if person.has("chopping"):
			visible_through_trees.append(person.chopping)
	visible_through_trees.append_array(priority_actors)
	visible_through_trees.append_array(_run.sites.values())
	var preview := _overlay.structure_preview
	var draw_run := _run
	if preview:
		objects.append(preview)
		visible_through_trees.append(preview)
		if preview.kind in ["farm", "windmill"]:
			# Let adjoining fields join the preview without reserving the site.
			draw_run = _run.duplicate()
			draw_run.buildings = _run.buildings + [preview]
	for piece: Dictionary in _run.map.structures.values():
		if piece.kind not in Rules.BRIDGES and _in_view(piece):
			objects.append(piece)
			visible_through_trees.append(piece)
	for animal: Dictionary in _run.wildlife.values():
		if _in_view(animal) and (animal.hp or (not animal.has("food") and not Rules.worker(_run, animal))):
			objects.append(animal)
			visible_through_trees.append(animal)
	for building in _run.buildings:
		if building.kind in Rules.TOWERS or building.kind in ["mill", "woodcutter_hut", "windmill", "quarry", "campfire", "shrine"]:
			visible_through_trees.append(building)
	for cart in _run.map.get("carts", {}).values():
		if cart.amount or cart.has("trail"):
			objects.append(cart)
			visible_through_trees.append(cart)
		if cart.has("trail"):
			Carts.shafts(_objects, cart, Rules.worker(_run, cart), _run.elapsed)
	var faded := _faded_trees(_run.map, visible_through_trees)
	objects.append_array(_run.visitors)
	for node in _terrain.nodes:
		if Rules.node_present(node) and _in_view(node):
			objects.append(node)
	# Sort native pairs once per frame. The index breaks ties in layer order.
	var order: Array[Array] = []
	for i in objects.size():
		order.append([objects[i].y, i])
	order.sort()
	for entry in order:
		var object: Dictionary = objects[entry[1]]
		if not _in_view(object):
			continue
		var opacity := 1.0
		if object.kind == "wood" and faded.has(object.id):
			opacity = 0.47
		elif object.kind in ["cart", "planks"] or object.has("level") or object.has("remaining") or object.kind in Rules.FORTIFICATIONS:
			if _obscures(object, priority_actors):
				opacity = 0.47
		if is_same(object, preview):
			Sprites.draw_building(_objects, object, _time, 0.8, draw_run, _structures)
		elif object.kind == "cart":
			var worker: Variant = Rules.worker(_run, object) if object.has("trail") else null
			Carts.draw(_objects, object, worker, view.position, _time, opacity)
		elif object.has("remaining"):
			Sprites.draw_site(_objects, object, opacity)
		elif object.has("level") or object.kind in Rules.FORTIFICATIONS:
			Sprites.draw_building(_objects, object, _time, opacity, draw_run, _structures)
		elif object.has("felledAt"):
			var foot := _terrain.node_position(object)
			var facing := Sprites.gathering_facing(_run, object, foot)
			_terrain.draw_felled(_objects, object, view.position, facing, _run.elapsed - object.felledAt)
		elif object.has("amount"):
			_terrain.draw_node(_objects, object, _time, opacity)
		else:
			if Rules.rallied(_run, object) and not object.has("prayerSlot"):
				var feet := Sprites.actor_position(_objects, object)
				Overlay.ellipse(_objects, feet, 10, Color("23140f"), 0.45)
				Overlay.ellipse(_objects, feet, 9, Color("ffda80"), 0.4)
			_sprites.draw_actor(_objects, object, view.position, _time, _run)
			if object.has("spot") and object.work > 0:
				Fishing.cast(_objects, _run.map, object, _time)
	if Rules.gale_soon(_run):
		_terrain.draw_gulls(_objects, _time)
