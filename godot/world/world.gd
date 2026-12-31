extends Node2D

const Rules = preload("res://sim/rules.gd")
const CombatArt = preload("combat_art.gd")
const Terrain = preload("terrain.gd")
const Carts = preload("carts.gd")
const Crossing = preload("crossing.gd")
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
const FADE_CELL := Terrain.FADE_CELL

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
var hand: Vector2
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
	var enemies := Rules.visible_enemies(run)
	if enemies.size() == run.enemies.size():
		return run
	var scene := run.duplicate()
	scene.enemies = enemies
	return scene


func _gathering_poses(run: Dictionary) -> Dictionary:
	var scene := run
	for i in run.people.size():
		var worker: Dictionary = run.people[i]
		if worker.kind != "settler" or not worker.job or run.sites.has(worker.job) or not _in_view(worker):
			continue
		if worker.has("storage") and Rules.Depot.station(run, worker).has("cart"):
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
	# Pointer input and release both use the hand that was actually displayed.
	hand = Sprites.snap_to_pixel(run.hero.x, run.hero.y, pixels) - view.position - CombatArt.HAND
	if ui.has("aim_pointer"):
		ui.aim = ui.aim_pointer - hand
	if ui.has("aim"):
		ui.aim = Rules.primary_aim(run, ui.aim, true)
	_time = ui.time
	var previous_mask := _terrain.water_mask
	_terrain.prepare(run.map, view)
	if previous_mask != _terrain.water_mask:
		_magma.texture = _terrain.water_mask if Rules.is_ashlands(run.map) else null
		_surf.texture = _terrain.water_mask if Rules.is_coast(run.map) else null
		_lights.set_magma(_magma.texture)
		_school_shader.set_shader_parameter("water_mask", _terrain.water_mask)

	run = _gathering_poses(run)
	_run = run
	if _magma.texture:
		_magma.position = -view.position
		_magma.material.set_shader_parameter("seconds", _time)
	if _surf.texture:
		_surf.position = -view.position
		_surf.material.set_shader_parameter("seconds", _time)
		var gale := lerpf(float(run.previousWeather == "gale"), float(run.weather == "gale"), Rules.weather_blend(run))
		_surf.material.set_shader_parameter("gale", gale)
	var dusk: float = (run.clock - Rules.DUSK + 12) / 13.0
	var dawn: float = (Rules.CYCLE - run.clock) / 8.0
	var dark := clampf(minf(dusk, dawn), 0, 1)
	_lights.illuminate(run, view, _time, dark)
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
	elif kind == "storage":
		radius = Rules.Depot.RADIUS
	if radius:
		var step := 1.0 / radius
		var angle := 0.0
		while angle < TAU:
			draw_arc(pos, radius, angle, minf(TAU, angle + 5 * step), 3, Color("ffec9b"), 1, true)
			angle += 9 * step


static func _fade_x(object: Dictionary) -> float:
	return Rules.site_rect(object).get_center().x if object.kind == "mill" else object.x


# Index the small area in front of each target. Only visible scenery queries it.
static func _fade_cells(targets: Array) -> Dictionary[Vector2i, Array]:
	var cells: Dictionary[Vector2i, Array] = {}
	for target: Dictionary in targets:
		var x := _fade_x(target)
		var height := HUT_FADE_HEIGHT if target.kind == "woodcutter_hut" else FADE_HEIGHT
		var left := floori((x - WIDE_BUILDING_REACH) / FADE_CELL)
		var right := floori((x + WIDE_BUILDING_REACH) / FADE_CELL)
		for row in range(floori(target.y / FADE_CELL), floori((target.y + height) / FADE_CELL) + 1):
			for col in range(left, right + 1):
				cells.get_or_add(Vector2i(col, row), []).append(target)
	return cells


static func _obscures(object: Dictionary, cells: Dictionary[Vector2i, Array]) -> bool:
	var x := _fade_x(object)
	var cell := Vector2i(floori(x / FADE_CELL), floori(object.y / FADE_CELL))
	if not cells.has(cell):
		return false
	var reach := 31 if object.kind in ["mill", "lighthouse"] else 20
	var height := FADE_HEIGHT
	if object.kind in Rules.FORTIFICATIONS:
		height = 27 if object.kind in Rules.GATES else 20
	for p: Dictionary in cells[cell]:
		if object.y < p.y or object.y - p.y >= (HUT_FADE_HEIGHT if p.kind == "woodcutter_hut" else height):
			continue
		if object.kind == "cart" and (p.get("job") == object.id or p.get("storage") == object.id):
			# The rear worker leans over the load when travelling south.
			var clearance := 22 if object.get("pusher") == p.id else 34
			if object.y - p.y >= clearance:
				continue
		var width := 28 if p.kind == "quarry" else reach
		if p.kind in ["mill", "woodcutter_hut"]:
			width = WIDE_BUILDING_REACH
		if absf(x - _fade_x(p)) < width and not is_same(object, p):
			return true
	return false


func _in_view(a: Dictionary) -> bool:
	var left := 44 if a.kind == "mill" else 36
	var bottom := Crossing.TOWER_HEIGHT if a.kind == "lighthouse" else 71.0
	return a.x > view.position.x - left and a.x < view.end.x + 36 \
		and a.y > view.position.y - Rules.TILE and a.y < view.end.y + bottom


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
		_school_shader.set_shader_parameter("origin", view.position)
		_school_shader.set_shader_parameter("view_size", view.size)
		Fishing.schools(_schools, _run, view, _time)


func _draw() -> void:
	if not _run:
		return
	draw_set_transform(-view.position)
	Streets.draw(self, _run, view, _time)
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
			var radius := 27 if target.kind == "lighthouse" else 17
			Overlay.ellipse(self, Vector2(target.x, target.y), radius, Color("ffeda9"), 0.6)
	Fishing.docks(self, _run, _time)
	if _run.has("beacon"):
		var light := Rules.beacon_position(_run)
		var base := Vector2(light.x, light.y)
		if view.grow(220).has_point(base) and Rules.beacon_lit(_run):
			Crossing.landing(self, _run, base, _time)
	for e: Dictionary in _run.enemies:
		if e.has("windup"):
			var area: Dictionary = e.windup
			var alpha: float = 0.14 + 0.18 * (1 - area.left / area.duration)
			CombatArt.disc(self, Vector2(area.x, area.y), area.radius, Color("ff2638", alpha))
	if Rules.Boar.active(_run) and _run.enemies[0].attack > 0:
		Overlay.charge_path(self, _run.enemies[0])


static func _depth_order(objects: Array, scenery: Array[Terrain.Scenery] = []) -> PackedInt32Array:
	# Subpixel positions matter. The original index breaks exact ties in layer order.
	var depths := PackedFloat64Array()
	depths.resize(objects.size() + scenery.size())
	for i in objects.size():
		depths[i] = objects[i].y
	for i in scenery.size():
		depths[objects.size() + i] = scenery[i].center.y
	return AshKernels.depth_order(depths)


func _draw_objects() -> void:
	if not _run:
		return
	_objects.draw_set_transform(-view.position)
	var priority_actors: Array = [_run.hero] + _run.enemies
	var objects: Array = _run.buildings + _run.sites.values() + [_run.altar] + _run.people + priority_actors
	if _run.has("beacon") and not Rules.beacon_built(_run) and not Rules.beacon_site(_run):
		objects.append(Rules.beacon_position(_run))
	# A fatal shot removes the raider from combat before its death ring starts.
	for fx: Dictionary in _run.effects:
		if fx.has("fallen") and fx.life > fx.duration:
			objects.append(fx.fallen)
	for visitor in _run.visitors:
		if visitor.has("hunter"):
			priority_actors.append(visitor)
	var visible_through_trees := []
	for person in _run.people:
		if Rules.rallied(_run, person) or person.job in Rules.Cart.LOADS or person.has("storage") or person.has("spot") or person.has("bank") \
				or person.carrying in ["food", "wood"] or person.has("gathering") or _run.sites.has(person.job):
			priority_actors.append(person)
		if person.has("chopping"):
			visible_through_trees.append(person.chopping)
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
	var carts: Array = _run.map.get("carts", {}).values()
	for site in _run.sites.values():
		if site.has("cart"):
			carts.append(site.cart.merged({"goods": ["wood"]}))
	for building in _run.buildings:
		if Carts.Storage.cart_visible(building):
			carts.append(building.cart.merged({"goods": Carts.Storage.bed_goods(building)}))
		if building.kind in Rules.TOWERS or building.kind in ["mill", "woodcutter_hut", "windmill", "quarry", "campfire", "shrine", "storage"]:
			visible_through_trees.append(building)
	for cart in carts:
		if cart.get("amount", 1) or cart.has("trail"):
			objects.append(cart)
			visible_through_trees.append(cart)
		if cart.has("trail"):
			Carts.shafts(_objects, cart, Rules.worker(_run, cart), _run.elapsed)
	var actors := _fade_cells(priority_actors)
	var jobs := _fade_cells(visible_through_trees)
	objects.append_array(_run.visitors)
	var scenery := _terrain.visible_scenery
	for i in _depth_order(objects, scenery):
		if i >= objects.size():
			var sprite := scenery[i - objects.size()]
			if sprite.felled:
				var facing := Sprites.gathering_facing(_run, sprite.node, sprite.foot)
				_terrain.draw_felled(_objects, sprite, view.position, facing, _run.elapsed - sprite.node.felledAt)
				continue
			var tint := Color.WHITE
			if actors.has(sprite.fade_cell) and (sprite.tree or sprite.node.kind == "planks") and _obscures(sprite.node, actors):
				tint.a = 0.47
			elif sprite.tree and jobs.has(sprite.fade_cell) and _obscures(sprite.node, jobs):
				tint.a = 0.47
			if sprite.stocked:
				_objects.draw_texture_rect_region(sprite.texture, sprite.dest, sprite.source, tint)
				if sprite.sparkles:
					Terrain.draw_sparkles(_objects, sprite, _time)
			else:
				_terrain.draw_bare(_objects, sprite, tint.a)
			continue

		var object: Dictionary = objects[i]
		if not _in_view(object):
			continue
		if object.has("moving"):
			if Rules.rallied(_run, object) and not object.has("prayerSlot"):
				CombatArt.rally(_objects, Sprites.actor_position(_objects, object))
			_sprites.draw_actor(_objects, object, view.position, _time, _run)
			if object.has("spot") and object.work > 0:
				Fishing.cast(_objects, _run.map, object, _time)
			continue
		var opacity := 1.0
		if object.kind in ["cart", "lighthouse"] or object.has("level") or object.has("remaining") or object.kind in Rules.FORTIFICATIONS:
			if _obscures(object, actors):
				opacity = 0.47
		if object.kind == "lighthouse":
			Crossing.tower(_objects, _run, Vector2(object.x, object.y), opacity)
			if object.has("remaining"):
				Sprites.draw_site(_objects, object, opacity)
		elif is_same(object, preview):
			Sprites.draw_building(_objects, object, _time, 0.8, draw_run, _structures)
		elif object.kind == "cart":
			var worker: Variant = Rules.worker(_run, object) if object.has("trail") else null
			Carts.draw(_objects, object, worker, view.position, _time, opacity)
		elif object.has("remaining"):
			Sprites.draw_site(_objects, object, opacity)
		elif object.has("level") or object.kind in Rules.FORTIFICATIONS:
			Sprites.draw_building(_objects, object, _time, opacity, draw_run, _structures)
	if Rules.gale_soon(_run):
		_terrain.draw_gulls(_objects, _time)
