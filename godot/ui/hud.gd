extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Menus = preload("res://ui/menus.gd")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const WIDE_SCALE := 0.625
const MID := Vector2(640, 360)
const STOCK_X := {"wood": 366, "stone": 452, "food": 538, "relic": 676}


static func inventory(c: Paint, s: Dictionary, y := 28) -> void:
	c.frame(340, y, 600, 66)
	for kind: String in STOCK_X:
		var x: int = STOCK_X[kind]
		var value := str(floori(s.stock[kind]))
		var low: bool = kind == "food" and s.stock.food < s.people.size()
		if kind != "wood":
			c.box(x - 24, y + 16, 2, 34, Color("685746"))
		c.icon(kind, x, y + 33)
		c.text(value, x + 21, y + 35, 33, Paint.CORAL if low else Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, 36)
		if kind == "food":
			var balance := Rules.food_balance(s)
			var trend := "(%s%s)" % ["+" if balance > 0 else "", String.num(balance).trim_suffix(".0")]
			var color := Paint.MINT if balance > 0 else Paint.CORAL if balance < 0 else Paint.MUTED
			var left := x + 27 + minf(c.width(value, 33), 36)
			c.text(trend, left, y + 35, 30, color, HORIZONTAL_ALIGNMENT_LEFT, false, STOCK_X.relic - 30 - left)

	c.box(722, y + 16, 2, 34, Color("685746"))
	var working: int = s.people.filter(func(p): return p.kind == "settler" and p.job).size()
	var beds := "%d/%d" % [s.people.size(), Rules.capacity(s)]
	var counters := {"idle": Rules.idle(s).size(), "working": working, "beds": beds}
	var counter_x := 746
	for kind: String in counters:
		var limit := 46 if kind == "beds" else 21
		c.icon(kind, counter_x, y + 33)
		c.text(str(counters[kind]), counter_x + 20, y + 35, 33, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, limit)
		counter_x += 58


static func vitals(c: Paint, s: Dictionary) -> void:
	var hero: Dictionary = s.hero
	c.frame(38, 28, 284, 92)
	c.box(47, 37, 74, 74, Color("917654"))
	c.portrait(hero.kind, Rect2(49, 39, 70, 70))
	c.text(Rules.hero_data(s).name, 135, 53, 21, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
	c.box(137, 71, 156, 12, Color("090606"))
	c.box(139, 73, 152.0 * hero.hp / hero.maxHp, 8, Color("bd3f32"))
	c.box(139, 73, 152.0 * hero.hp / hero.maxHp, 2, Color("fff3dd7a"))
	if s.hearth:
		c.icon("fire", 143, 99, 2)
		c.box(161, 95, 132, 9, Color("0a0808"))
		c.box(163, 97, 128.0 * s.hearth.hp / s.hearth.maxHp, 5, Color("e49742"))
	else:
		c.text("Unsettled", 137, 101, 22, Paint.MUTED)


static func travelers(c: Paint, s: Dictionary) -> void:
	var guests := Rules.waiting(s)
	if not guests:
		return
	var role: String = guests[0].role
	var title := "1 traveler" if guests.size() == 1 else "%d travelers" % guests.size()
	if guests[0].has("hunter"):
		title = "Hunter"
	var y := 178 if c.ui.options.showFps else 130
	var detail := Menus.departure(s)
	var color := Paint.GOLD if role else Paint.MINT
	var width := 234
	if role:
		detail = role.capitalize() + "  ·  " + detail
		width = 312 if role == "merchant" else 284
	if s.get("visitorsLeaveAt", INF) - s.elapsed <= 30:
		color = Paint.CORAL
	c.frame(38, y, width, 68, not role.is_empty())
	if role in ["bard", "merchant"]:
		c.draw_texture_rect_region(Paint.Sprites.ACTOR_STRIPS[role], Rect2(42, y + 4, 58, 60), Rect2(20, 24, 29, 30))
	else:
		var row: int = Paint.ROWS[role if role else "visitor"]
		c.draw_texture_rect_region(Paint.ACTORS, Rect2(46, y + 9, 52, 52), Rect2(19, row * 72 + 31, 26, 26))
	c.hint("visitor", title, 103, y + 22)
	c.text(detail, 103, y + 50, 24, color)
	c.action_target(Rect2(38, y, width, 68), "visitor")


static func clock(c: Paint, s: Dictionary) -> void:
	var dark := Rules.night(s)
	var left := ceili((Rules.CYCLE if dark else Rules.DUSK) - s.clock)
	var until := "Dawn" if dark else "Dusk"
	c.frame(958, 28, 284, 92)
	c.icon("moon" if dark else "sun", 1002, 66, 5)
	var label := "%s %d   /   %s" % ["Night" if dark else "Day", s.day, s.weather.capitalize()]
	if Rules.bloom_time(s):
		label = "%s %d  /  Blooms %ds" % ["Night" if dark else "Day", s.day, Rules.bloom_time(s)]
	c.text(label, 1045, 58, 28, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, 180)
	c.text("%s in %d:%02d" % [until, floori(left / 60.0), left % 60] if s.hearth else "Morning", 1045, 87, 24, Paint.CORAL if left <= 10 else Paint.MUTED)
	var progress: float = (s.clock - Rules.DUSK) / (Rules.CYCLE - Rules.DUSK) if dark else s.clock / float(Rules.DUSK)
	c.box(976, 105, 248, 4, Color("514c44"))
	c.box(976, 105, progress * 248, 4, Color("9ab9ce") if dark else Paint.GOLD)
	c.diamond(976 + progress * 248, 107, 5, Color("bde0ff") if dark else Paint.GOLD)
	if c.ui.speed == 2:
		c.frame(1167, 129, 75, 38)
		c.text("2x", 1205, 150, 26, Paint.GOLD, CENTER)
	if s.hearth and s.hearth.has("research"):
		var project: Dictionary = s.hearth.research
		var y := 175 if c.ui.speed == 2 else 129
		var fraction: float = 1.0 - project.remaining / Rules.Tech.NODES[project.id].seconds
		c.frame(958, y, 284, 54)
		c.icon("working", 982, y + 22, 2)
		c.text(Rules.tech_data(s, project.id).name, 1002, y + 23, 26, Paint.GOLD, HORIZONTAL_ALIGNMENT_LEFT, false, 157)
		c.text("%ds" % ceili(project.remaining), 1226, y + 23, 25, Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		c.box(976, y + 39, 248, 4, Color("514c44"))
		c.box(976, y + 39, 248 * fraction, 4, Paint.GOLD)
	if not c.ui.panel:
		c.action_target(Rect2(958, 28, 284, 92), "speed")


static func controls(c: Paint, s: Dictionary, scale_by: float) -> void:
	var width := 1280 / scale_by
	c.gradient(Rect2(640 - width / 2, 599, width, 51), Color("0d0b0b00"), Color("0d0b0bc5"))
	c.gradient(Rect2(640 - width / 2, 650, width, 70), Color("0d0b0bc5"), Color("090808fa"))
	if c.ui.error_time:
		c.notice(c.ui.error_text, 576, Paint.CORAL)
	if c.ui.panel == "place":
		var repeat: bool = c.ui.cursor.kind in Rules.FORTIFICATIONS
		var issue := Rules.site_error(s, c.ui.cursor)
		if not c.ui.error_time:
			var kind: String = c.ui.cursor.kind
			var label: String = Rules.PLANTS[kind].name if kind in Rules.PLANTS else Rules.BUILDINGS[kind].name
			if repeat:
				if c.ui.cursor.get("queued", false):
					issue = ""
					label += " queued  ·  Move to place another"
				elif not issue:
					issue = Rules.missing(s, Rules.BUILDINGS[kind].cost)
			elif kind == "campfire":
				label += "  ·  Up to %d tiles past the mint line  ·  Gold shows new ground" % (Rules.CAMPFIRE_MARGIN / Rules.TILE)
			elif kind == "rune_tower":
				label += "  ·  Night sight  %d  ·  Spell range  %d" % [Rules.sight_radius(s, c.ui.cursor), Rules.post_radius(s, "priest", kind)]
			elif kind in Rules.ARCHER_TOWERS or kind == "hunting_hut":
				if kind in Rules.ARCHER_TOWERS:
					label += "  ·  Night sight  %d  ·  Bow range  %d" % [Rules.sight_radius(s, c.ui.cursor), Rules.post_radius(s, "archer")]
				else:
					label += "  ·  Hunting radius  %d" % Rules.Hunting.hut_radius(s)
				var count := Rules.prey_in_range(s, c.ui.cursor).size()
				var prey := "deer"
				if Rules.is_ashlands(s.map):
					prey = "lizard" if count == 1 else "lizards"
				label += "  ·  %d %s in range" % [count, prey]
			elif kind == "ashroot" and not issue:
				label += "  ·  Lures magma crabs" if Rules.Crab.shore(s.map, c.ui.cursor) else "  ·  Beyond the crabs' reach"
			elif kind == "forge" and Rules.is_ashlands(s.map):
				if Rules.magma_forge(s.map, c.ui.cursor):
					label += "  ·  Magma  ·  Fires %d%% faster" % Rules.MAGMA_HASTE
				else:
					label += "  ·  Place beside magma for faster fire"
			elif kind == "windmill" or (kind == "farm" and Rules.windmill_for(s, c.ui.cursor)):
				var pairs := Rules.windmill_preview(s, c.ui.cursor)
				if pairs:
					label += "  ·  +%d%% wheat growth with %d farmers" % [Rules.windmill_bonus(pairs), pairs.size()]
				else:
					label += "  ·  Plant wheat on opposite sides of the mill"
			elif kind == "mill":
				label += "  ·  +%d%% timber" % Rules.bonus(s, Rules.Tech.MILLING)
			elif kind == "woodcutter_hut":
				var count := Rules.timber_in_range(s, c.ui.cursor).size()
				label += "  ·  %d %s in range  ·  +%d%% chopping speed" % [count, "tree" if count == 1 else "trees", Rules.WOODCUTTER_BONUS]
			elif kind == "quarry":
				label += "  ·  %d stone" % Rules.bonus(s, Rules.Tech.QUARRYING)
			c.notice(issue if issue else label, 590, Paint.CORAL if issue else Paint.CREAM)
		if c.ui.cursor.has("mouse_camera"):
			var hint := "Left-click to place    ·    Right-click to finish" if repeat else "Left-click to place    ·    Right-click to cancel"
			c.text(hint, 640, 669, 26, Paint.CREAM, CENTER)
		else:
			c.hint("move", "Move site", 317, 667)
			c.hint("accept", "Place", 573, 667)
			c.hint("back", "Done" if repeat else "Cancel", 806, 667)
		return
	var h: Dictionary = s.hero
	var power: String = "%ds" % ceili(h.power) if h.power else Rules.hero_data(s).power
	var dodge := "%ds" % ceili(h.dodge) if h.dodge > 0 else "Dodge"
	var shortcuts := [["move", "Move"], ["map", "Map"], ["dodge", "Dodge"], ["pause", "Pause"]]
	var positions := [169, 460, 704, 952]
	if s.hearth:
		shortcuts = [
			["build", "Build"], ["council", "Council"], ["map", "Map"],
			["power", power], ["dodge", dodge], ["pause", "Pause"]
		]
		positions = [66, 242, 451, 625, 858, 1059]
		var troops := Rules.mobile_troops(s)
		if troops:
			var order := "Send home" if s.rally else "Rally"
			if s.people.any(func(p): return p.has("post")):
				order += " (%d)" % troops
			shortcuts.insert(5, ["rally", order])
			positions = [48, 196, 373, 504, 699, 869, 1074]
	for i in shortcuts.size():
		var action: String = shortcuts[i][0]
		c.hint(action, shortcuts[i][1], positions[i], 667, action != "move")


static func _arrow(c: Paint, screen: Vector2, color: Color, limit: Vector2, arrows: Array[Vector2] = []) -> Vector2:
	var delta := screen - MID
	var ratio := minf(limit.x / maxf(absf(delta.x), 0.001), limit.y / maxf(absf(delta.y), 0.001))
	var p := MID + delta * ratio
	# Raiders in the same file can share an arrow until their paths diverge.
	for marked in arrows:
		if marked.distance_to(p) < 28:
			return marked
	arrows.append(p)
	var points := PackedVector2Array()
	for offset: Vector2 in [Vector2(15, 0), Vector2(-9, 11), Vector2(-5, 0), Vector2(-9, -11)]:
		points.append(p + offset.rotated(delta.angle()))
	c.draw_colored_polygon(points, color)
	points.append(points[0])
	c.draw_polyline(points, Color("081621"), 3)
	return p


static func _crown(c: Paint, p: Vector2) -> void:
	var points := PackedVector2Array()
	for offset: Vector2 in [Vector2(-16, -8), Vector2(-7, 0), Vector2(0, -13),
			Vector2(7, 0), Vector2(16, -8), Vector2(12, 9), Vector2(-12, 9)]:
		points.append(p + offset)
	c.draw_colored_polygon(points, Paint.GOLD)
	points.append(points[0])
	c.draw_polyline(points, Paint.INK, 3)
	c.diamond(p.x, p.y + 2, 4, Color("9c2c22"))


static func indicator(c: Paint, target: Dictionary, color: Color, label := "", arrows: Array[Vector2] = []) -> void:
	# Keep markers aligned with world positions while reserving space in HUD pixels.
	var zoom := c.ui.world_scale()
	var point := (Vector2(target.x, target.y) - c.ui.camera) * zoom
	var to_hud := c.layout.affine_inverse()
	var screen := to_hud * point
	var bounds := to_hud * Rect2(Vector2.ZERO, MID * 2)
	var half := bounds.size * 0.5
	# Reserve space above the interaction prompt for the Herald's label.
	var limit := half - Vector2(70, 230 if screen.y < MID.y else 220)
	if target.get("kind") != "brute":
		if bounds.grow_individual(-40, -115, -40, -88).has_point(screen):
			return
		var arrow := _arrow(c, screen, color, limit, arrows)
		if label:
			c.box(arrow.x - 37, arrow.y + 14, 74, 25, Color("141415df"))
			c.text(label, arrow.x, arrow.y + 29, 21, Paint.CREAM, CENTER)
		return

	var p := to_hud * (point - Vector2(0, 47 * zoom))
	var safe := bounds.grow_individual(-40, -170, -40, -195)
	if not safe.has_point(p):
		var arrow := _arrow(c, screen, color, limit, arrows)
		var inward := MID - arrow
		p = arrow + Vector2(33, 0).rotated(inward.angle())
		# Keep the edge crown beside its arrow, clear of the escort below it.
		if absf(inward.y) >= limit.y - 1:
			p = arrow + Vector2(38 if arrow.x < MID.x else -38, 0)
	arrows.append(p)
	_crown(c, p)


static func lookout_label(c: Paint, scene: Dictionary) -> void:
	var report := Rules.lookout_report(scene)
	if not report:
		return
	var lookout: Dictionary = report.lookout
	var tower := Rules.assigned_post(scene, lookout)
	var zoom := c.ui.world_scale()
	var view := Rect2(c.ui.camera, MID * 2 / zoom)
	if not view.has_point(Vector2(tower.x, tower.y)) or not view.has_point(Vector2(lookout.x, lookout.y)):
		return

	var wide: bool = c.ui.options.wide
	var size := 20 if wide else 22
	var half := ceilf(c.width(report.text, size) / 2) + 5
	var camera := c.ui.camera * zoom
	var x := roundf(lookout.x * zoom)
	if x < camera.x + half or x > camera.x + 1280 - half:
		return

	# Clear the deck even when the guard walks in front.
	var top := minf(lookout.y - 50, tower.y - Rules.DECK_HEIGHT - 40)
	var y := roundf(top * zoom) - 15
	var min_y := camera.y + (120 if wide else 182)
	if y < min_y:
		var bottom := maxf(lookout.y, tower.y)
		y = roundf(bottom * zoom) + 28
	if y < min_y or y > camera.y + (590 if wide else 524):
		return

	const SHADE := Color("201b2066")
	const CLEAR := Color(SHADE, 0.0)
	c.gradient(Rect2(x - half - 24, y - 13, 24, 26), CLEAR, SHADE, true)
	c.box(x - half, y - 13, half * 2, 26, SHADE)
	c.gradient(Rect2(x + half, y - 13, 24, 26), SHADE, CLEAR, true)
	c.text(report.text, x, y + 1, size, Color("ff9686") if report.raid else Paint.MINT, CENTER, false, 0, 1)


static func troop_limits(c: Paint, s: Dictionary) -> void:
	var zoom := c.ui.world_scale()
	var size := 20 if c.ui.options.wide else 26
	for kind: String in Rules.TROOPS:
		var site := Rules.training_site(s, kind)
		if not site:
			continue
		var roof := (Paint.Sprites.building_position(site) - Vector2(0, 33)) * zoom
		var count := Rules.trained_count(s, kind)
		var limit := Rules.troop_limit(s, kind)
		var color := Paint.MUTED if count >= limit else Paint.CREAM
		c.text("%d/%d" % [count, limit], roof.x, roof.y, size, color, CENTER, false, 40 * zoom, 2)


static func construction(c: Paint, s: Dictionary) -> void:
	var zoom := c.ui.world_scale()
	for site: Dictionary in s.sites.values():
		var base := Rules.site_rect(site)
		var center := base.get_center() * zoom
		var width := base.size.x * zoom
		var height := 4 if c.ui.options.wide else 6
		var top := center.y - (48 if base.size.y > Rules.TILE else 38) * zoom
		if top - c.ui.camera.y * zoom < (102 if c.ui.options.wide else 164):
			top = center.y + (20 if base.size.y > Rules.TILE else 14) * zoom
		var left := center.x - width * 0.5
		var fraction: float = 1.0 - site.remaining / Rules.build_seconds(site.kind)
		var label := ""
		var color := Color("ffbf58")
		if site.has("paused"):
			label = "II"
			color = Paint.CREAM
		elif Rules.waiting_for_bridge(s, site):
			label = "..."
		elif not Rules.worker(s, site):
			label = "!"
			color = Paint.CORAL
		c.box(left, top, width, height, Color("1c1514"))
		c.box(left + 1, top + 1, roundf((width - 2) * fraction), height - 2, color)
		if label:
			c.text(label, center.x, top + height + 7 * zoom, 20 if c.ui.options.wide else 29, color, CENTER, false, width, 2)


static func draw(c: Paint, scene: Dictionary) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game

	# Paint rounds text and bars to HUD units. Apply the camera after that rounding.
	var offset := Paint.Sprites.sampling_offset(Paint.Sprites.pixel_scale(c))
	c.draw_set_transform(offset - ui.camera * ui.world_scale())
	construction(c, s)
	troop_limits(c, s)
	if not ui.panel:
		lookout_label(c, scene)

	var scale_by := WIDE_SCALE if ui.options.wide else 1.0
	c.scale_around(Vector2(640, 0), scale_by)
	inventory(c, s)
	c.scale_around(Vector2.ZERO, scale_by)
	vitals(c, s)
	if ui.options.showFps:
		c.frame(38, 129, 112, 38)
		c.text("%d FPS" % Engine.get_frames_per_second(), 94, 150, 26, Paint.MINT, CENTER)
	if not ui.panel and s.visitors:
		travelers(c, s)
	c.scale_around(Vector2(1280, 0), scale_by)
	clock(c, s)
	c.scale_around(Vector2(640, 720), scale_by)
	controls(c, s, scale_by)
	if ui.panel == "place":
		return

	c.scale_around(MID, scale_by)
	var in_combat := false
	if s.hearth:
		indicator(c, s.hearth, Paint.GOLD, "Hearth")
		var arrows: Array[Vector2] = []
		# Daylight reveals the whole map. Only mark raiders within friendly sight.
		var daylight := not Rules.night(s)
		for enemy: Dictionary in scene.enemies:
			if enemy.kind in ["boar", "crab"]:
				in_combat = true
				indicator(c, enemy, Paint.CORAL, enemy.kind.capitalize(), arrows)
				continue
			if daylight and not Rules.within_sight_range(scene, enemy):
				continue
			in_combat = true
			indicator(c, enemy, Paint.CORAL, "Herald" if enemy.kind == "herald" else "", arrows)

	c.scale_around(Vector2(640, 0), scale_by)
	var hungry := Menus.hungry(s)
	if s.messageTime and not ui.error_time:
		c.notice(s.message, 129, Paint.GOLD)
	elif s.hearth and (hungry or (ui.options.hints and not in_combat)):
		c.notice(Menus.objective(s), 129, Paint.CORAL if hungry else Paint.CREAM)
	if ui.error_time:
		return
	c.scale_around(Vector2(640, 720), scale_by)
	if not s.hearth:
		var issue := Rules.site_error(s, {"x": Rules.center(s.hero.x), "y": Rules.center(s.hero.y)})
		if issue:
			c.notice(issue, 570, Paint.CORAL)
			return
	if ui.context:
		var label: String = ui.context.label
		var w := ceilf(c.width(label, 26) + c.key_width("accept") + 52)
		c.frame(640 - w / 2, 545, w, 51, true)
		c.hint("accept", label, 660 - w / 2, 570, true)
	elif ui.options.hints and not in_combat:
		var count := Rules.idle(s).size()
		if count:
			c.notice("%d idle  ·  Assign work in Council" % count, 570, Paint.MINT)
