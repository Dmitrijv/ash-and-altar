extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Feed = preload("res://ui/feed.gd")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const SCALE := 0.825
const MID := Vector2(640, 360)
const STOCK := ["wood", "stone", "food", "relic"]
const SKILL_Y := 606
const RALLY_RECT := Rect2(194, 570, 244, 54)


static func stock(s: Dictionary) -> Array:
	return STOCK.filter(func(kind: String): return floori(s.stock[kind]) > 0)


static func side_items(s: Dictionary) -> Dictionary:
	var items := {}
	for kind: String in stock(s):
		items[kind] = str(floori(s.stock[kind]))
	if not s.hearth:
		return items

	if s.hearth.has("saplings"):
		for kind: String in Rules.PLANTS:
			var count: int = s.hearth.saplings.get(kind, 0)
			if count > 0:
				items[kind] = str(count)
	if Rules.perch_available(s):
		items.cart = "1"
	return items


static func workforce(s: Dictionary) -> Dictionary:
	var working: int = s.people.filter(func(p): return p.kind == "settler" and p.job).size()
	var beds := "%d/%d" % [s.people.size(), Rules.capacity(s)]
	return {"idle": str(Rules.idle(s).size()), "working": str(working), "beds": beds}


static func food_trend(s: Dictionary) -> Dictionary:
	var balance := Rules.food_balance(s)
	return {
		"text": "(%s%s)" % ["+" if balance > 0 else "", String.num(balance).trim_suffix(".0")],
		"color": Paint.MINT if balance > 0 else Paint.CORAL if balance < 0 else Paint.MUTED
	}


static func inventory(c: Paint, s: Dictionary, y: int) -> void:
	var counters := workforce(s)
	var items := stock(s) + counters.keys()
	var trend := food_trend(s)
	var values := {}
	var total := 0.0
	for kind: String in items:
		var value: String = counters[kind] if counters.has(kind) else str(floori(s.stock[kind]))
		values[kind] = value
		total += 57 + c.width(value, 31)
		if kind == "food":
			total += 7 + c.width(trend.text, 28)
	var x := roundf(640 - total / 2)
	c.frame(x - 9, y, total + 18, 66)
	for kind: String in items:
		if kind == "idle" and items.size() > counters.size():
			c.box(x, y + 16, 2, 34, Color("685746"))
		c.icon(kind, x + 26, y + 33)
		var color := Paint.CORAL if kind == "food" and s.stock.food < s.people.size() else Paint.CREAM
		c.text(values[kind], x + 46, y + 35, 31, color)
		x += 57 + c.width(values[kind], 31)
		if kind == "food":
			c.text(trend.text, x - 4, y + 35, 28, trend.color)
			x += 7 + c.width(trend.text, 28)


static func resources(c: Paint, s: Dictionary) -> Rect2:
	var items := side_items(s)
	var y := 360 - (items.size() - 1) * 19
	var bounds := Rect2(0, y - 19, 0, items.size() * 38)
	var shade := Color("100f1480")
	var icon_x := Paint.HUD_EDGE_PADDING + Paint.HUD_ICON_SIZE * 0.5
	var value_x := Paint.HUD_EDGE_PADDING + Paint.HUD_ICON_SIZE + Paint.HUD_GAP
	var end := value_x + c.width("00", 32)
	for value: String in items.values():
		end = maxf(end, value_x + c.width(value, 32))
	for kind: String in items:
		var trend := food_trend(s) if kind == "food" else {}
		var edge := end + Paint.HUD_GAP
		if trend:
			edge += c.width(trend.text, 27) + Paint.HUD_GAP
		bounds.size.x = maxf(bounds.size.x, edge)
		c.box(0, y - 19, edge, 38, shade)
		c.gradient(Rect2(edge, y - 19, 32, 38), shade, Color(shade, 0), true)
		c.icon(kind, icon_x, y)
		var low: bool = kind == "food" and s.stock.food < s.people.size()
		c.text(items[kind], end, y + 1, 32, Paint.CORAL if low else Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, false, 0, 2)
		if trend:
			c.text(trend.text, end + Paint.HUD_GAP, y + 1, 27, trend.color, HORIZONTAL_ALIGNMENT_LEFT, false, 0, 2)
		y += 38
	return c.layout * bounds


static func population(c: Paint, s: Dictionary) -> void:
	var counters := workforce(s)
	var width := 28.0
	for kind: String in counters:
		width += 54 + c.width(counters[kind], 30)
	c.frame(38, 28, width, 54)
	var x := 68.0
	for kind: String in counters:
		c.icon(kind, x, 55)
		c.text(counters[kind], x + 20, 57, 30)
		x += 54 + c.width(counters[kind], 30)
	if s.hearth and not c.ui.panel:
		c.action_target(Rect2(38, 28, width, 54), "council")
	if c.ui.options.showFps:
		c.text("%d FPS" % Engine.get_frames_per_second(), 44, 104, 24, Paint.MINT, HORIZONTAL_ALIGNMENT_LEFT, false, 0, 2)


static func _skill(c: Paint, x: int, icon: String, action: String, cooldown: float, duration: float, flash: float) -> void:
	var h: Dictionary = c.ui.game.hero
	var locked: bool = action != "dodge" and not c.ui.game.hearth
	var ultimate := action == "ultimate"
	var ready: bool = not locked and cooldown <= 0
	if ultimate:
		ready = ready and h.charge >= Rules.ULTIMATE_KILLS and not h.has("ultimate")
		if ready:
			flash = 0.5 + 0.32 * sin(c.time * 5)
	var rim := Paint.GOLD if ready else Color("736858")
	var y := SKILL_Y
	c.cut(x - 2, y - 2, 64, 64, Color("080709ef"), 5)
	c.cut(x, y, 60, 60, rim.lerp(Color.WHITE, flash), 4)
	c.cut(x + 2, y + 2, 56, 56, Color("151318"), 3)
	c.gradient(Rect2(x + 4, y + 4, 52, 52), Color("82664755"), Color("21182300"))
	var tint := Color(1, 1, 1, 0.5) if locked or (ultimate and not ready) else Color.WHITE
	c.icon(icon, x + 30, y + (25 if ultimate else 29), 5, tint)
	if locked:
		return
	if ultimate:
		var pitch := 54.0 / Rules.ULTIMATE_KILLS
		for i in Rules.ULTIMATE_KILLS:
			c.box(x + 4 + i * pitch, y + 50, pitch - 2, 5, Paint.GOLD if i < h.charge else Color("534638"))
		if not ready:
			var progress := "%d/%d" % [h.charge, Rules.ULTIMATE_KILLS]
			c.text(progress, x + 30, y + 35, 29, Paint.CREAM, CENTER, false, 0, 4)
		else:
			for edge in [x, x + 60]:
				c.diamond(edge, y + 30, 7, Paint.INK)
				c.diamond(edge, y + 30, 5, Paint.GOLD)
	elif cooldown > 0:
		var shade := roundf(54 * minf(1, cooldown / duration))
		c.box(x + 3, y + 3, 54, shade, Color("08090eaa"))
		c.box(x + 3, y + 3 + shade, 54, 2, Paint.MUTED)
		c.text(str(ceili(cooldown)), x + 30, y + 30, 35, Paint.CREAM, CENTER, false, 0, 4)
	if flash > 0:
		c.cut(x + 2, y + 2, 56, 56, Color(Paint.GOLD, flash * 0.4), 3)
	c.skill_hint(action, x + 30, y + 76)
	c.action_target(Rect2(x, y, 60, 92), action)


static func hero(c: Paint, s: Dictionary, ready: Vector4) -> void:
	var h: Dictionary = s.hero
	c.cut(458, 570, 364, 32, Color("0d0b10"), 5)
	c.cut(460, 572, 360, 28, Color("b18d61"), 4)
	c.box(462, 574, 356, 24, Color("38191b"))
	var fill := roundf(356.0 * h.hp / h.maxHp)
	c.gradient(Rect2(462, 574, fill, 24), Color("e85844"), Color("ad2c2d"))
	c.box(462, 574, fill, 2, Color("ffac73"))
	c.text("%d / %d" % [ceili(h.hp), h.maxHp], 640, 587, 27, Paint.CREAM, CENTER, false, 0, 3)
	var skills: Array = Rules.hero_data(s).skills
	var icons: Array = Paint.SKILL_ICONS[h.kind]
	_skill(c, 462, "dodge", "dodge", h.dodge, Rules.dodge_cooldown(s), ready.x)
	_skill(c, 538, icons[0], "skill_one", h.skillOne, skills[0].cooldown, ready.y)
	_skill(c, 610, icons[1], "skill_two", h.skillTwo, skills[1].cooldown, ready.z)
	_skill(c, 682, icons[2], "power", h.power, skills[2].cooldown, ready.w)
	_skill(c, 758, icons[3], "ultimate", 0, 0, 0)


static func rally(c: Paint, s: Dictionary, troops: Dictionary) -> Rect2:
	var total: int = troops.total
	if not total:
		return Rect2()
	var free: int = troops.free
	var action := "Send %d home" % free if s.rally else "Tap to rally %d" % free
	var detail := ""
	if s.rallyAll:
		action = "%d rallied" % total
		detail = "Hold to send back"
		if s.rally:
			action = "Hold to restore"
			detail = "1 stays with you" if free == 1 else "%d stay with you" % free
	elif not free:
		action = "Hold to rally"
		detail = "%d posted" % total
	elif free < total:
		detail = "Hold for both" if total == 2 else "Hold for all %d" % total

	var x := RALLY_RECT.position.x
	var y := RALLY_RECT.position.y
	var w := RALLY_RECT.size.x
	var active: bool = s.rallyAll or s.rally
	c.frame(x, y, w, RALLY_RECT.size.y, active)
	c.icon("rally", x + 23, y + 26)
	c.hint("rally", "", x + 61 - c.key_width("rally") / 2, y + 26)
	c.text(action, x + 91, y + (17 if detail else 28), 26, Paint.GOLD if active else Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, w - 102)
	if detail:
		c.text(detail, x + 91, y + 37, 22, Paint.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false, w - 102)
	if c.ui.rally_time:
		var progress := minf(1, c.ui.rally_time / c.ui.RALLY_HOLD)
		c.box(x + 7, y + 48, (w - 14) * progress, 3, Paint.GOLD)
	c.action_target(RALLY_RECT, "rally")
	return c.layout * RALLY_RECT


static func clock(c: Paint, s: Dictionary) -> void:
	var dark := Rules.night(s)
	var left := ceili((Rules.CYCLE if dark else Rules.DUSK) - s.clock)
	var until := "Dawn" if dark else "Dusk"
	var blooms := Rules.bloom_time(s)
	var weather: String = "Blooms %ds" % blooms if blooms else s.weather.capitalize()
	if Rules.gale_soon(s):
		weather = "Gale soon"
	elif Rules.salmon_soon(s):
		weather = "Salmon soon"
	elif Rules.is_riverlands(s.map) and s.weather == "storm":
		weather = "Salmon run"
	var label := "%s %d · %s" % ["Night" if dark else "Day", s.day, weather]
	var countdown := "%s in %d:%02d" % [until, floori(left / 60.0), left % 60] if s.hearth else "Morning"
	c.frame(1030, 28, 212, 54)
	c.icon("moon" if dark else "sun", 1057, 52)
	c.text(label, 1080, 44, 25, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, 148)
	c.text(countdown, 1080, 63, 23, Paint.CORAL if left <= 10 else Paint.MUTED)
	if c.ui.speed == 2:
		c.text("2x", 1228, 63, 23, Paint.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var progress: float = (s.clock - Rules.DUSK) / (Rules.CYCLE - Rules.DUSK) if dark else s.clock / float(Rules.DUSK)
	c.box(1044, 74, 184, 2, Color("514c44"))
	c.box(1044, 74, progress * 184, 2, Color("9ab9ce") if dark else Paint.GOLD)
	c.diamond(1044 + progress * 184, 75, 3, Color("bde0ff") if dark else Paint.GOLD)
	if not c.ui.panel:
		c.action_target(Rect2(1030, 28, 212, 54), "speed")
	if s.hearth and s.hearth.has("research"):
		var project: Dictionary = s.hearth.research
		var fraction: float = 1.0 - project.remaining / Rules.Tech.NODES[project.id].seconds
		c.frame(1030, 92, 212, 42)
		c.text(Rules.tech_data(s, project.id).name, 1044, 110, 24, Paint.GOLD, HORIZONTAL_ALIGNMENT_LEFT, false, 136)
		c.text("%ds" % ceili(project.remaining), 1228, 110, 23, Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		c.box(1044, 123, 184, 3, Color("514c44"))
		c.box(1044, 123, 184 * fraction, 3, Paint.GOLD)


static func placement(c: Paint, s: Dictionary) -> void:
	c.gradient(Rect2(-160, 606, 1600, 114), Color("0d0b0b00"), Color("090808d9"))
	if c.ui.error_time:
		c.notice(c.ui.error_text, 576, Paint.CORAL)
	var repeat: bool = c.ui.cursor.kind in Rules.FORTIFICATIONS
	var issue := Rules.site_error(s, c.ui.cursor)
	if not c.ui.error_time:
		var kind: String = c.ui.cursor.kind
		var label: String = Rules.PLANTS[kind].name if kind in Rules.PLANTS else Rules.BUILDINGS[kind].name
		if c.ui.free_build:
			label = "Free build  ·  " + label
		if repeat:
			if c.ui.cursor.get("queued", false):
				issue = ""
				label += " built" if c.ui.free_build else " queued"
				label += "  ·  Move to place another"
			elif not issue:
				issue = Rules.missing(s, Rules.build_cost(kind, c.ui.free_build))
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
			var prey := "prey" if Rules.is_coast(s.map) else "deer"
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


static func mouse_menu(c: Paint, s: Dictionary, troops: Dictionary) -> void:
	var mouse := c.ui.pointer_pos
	if not Rect2(0, 616, 454, 104).has_point(mouse):
		return
	var actions := {"map": "Map", "pause": "Pause"}
	if s.hearth:
		actions = {"build": "Build", "council": "Council", "map": "Map"}
		if troops.free and not s.rallyAll:
			actions.rally = "Send home" if s.rally else "Rally"
		actions.pause = "Pause"
	var x := 16.0
	for action: String in actions:
		var w := ceilf(c.width(actions[action], 24)) + 24
		var rect := Rect2(x, 650, w, 42)
		c.frame(x, 650, w, 42, rect.has_point(mouse))
		c.text(actions[action], x + w / 2, 672, 24, Paint.CREAM, CENTER)
		c.action_target(rect, action)
		x += w + 7


static func _edge(delta: Vector2, limit: Vector2) -> Vector2:
	var ratio := minf(limit.x / maxf(absf(delta.x), 0.001), limit.y / maxf(absf(delta.y), 0.001))
	return MID + delta * ratio


static func _arrow(c: Paint, screen: Vector2, color: Color, limit: Vector2, arrows: Array[Vector2]) -> Vector2:
	var delta := screen - MID
	var p := _edge(delta, limit)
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


static func _indicators(c: Paint, enemies: Array, sides: Array[Rect2], rally_bounds: Rect2) -> void:
	# Keep markers aligned with world positions while reserving space in HUD pixels.
	var zoom := c.ui.world_scale()
	var to_hud := c.layout.affine_inverse()
	var bounds := to_hud * Rect2(Vector2.ZERO, MID * 2)
	var safe := bounds.grow_individual(-40, -115, -40, -88)
	var panels: Array[Rect2] = [to_hud * sides[0], to_hud * sides[1]]
	var arrows: Array[Vector2] = []
	for target: Dictionary in enemies:
		var point := (Vector2(target.x, target.y) - c.ui.camera) * zoom
		var screen := to_hud * point
		var side := panels[0 if screen.x < MID.x else 1]
		var hidden := absf(screen.x - MID.x) < 200 and screen.y > bounds.end.y - 164
		hidden = hidden or (rally_bounds.has_area() and rally_bounds.grow(12).has_point(point))
		hidden = hidden or (side.has_area() and side.grow(12).has_point(screen))
		if not hidden and target.kind != "brute" and safe.has_point(screen):
			continue
		_indicator(c, target, screen, bounds, side, hidden, arrows)


static func _indicator(c: Paint, target: Dictionary, screen: Vector2, bounds: Rect2, side: Rect2,
		hidden: bool, arrows: Array[Vector2]) -> void:
	# Reserve space above the interaction prompt for the Herald's label.
	var limit := bounds.size * 0.5 - Vector2(70, 230 if screen.y < MID.y else 260)
	if side.has_area():
		var delta := screen - MID
		if side.grow(42).has_point(_edge(delta, limit)):
			limit.x = (MID.x - side.end.x if delta.x < 0 else side.position.x - MID.x) - 46
	if target.kind != "brute":
		var arrow := _arrow(c, screen, Paint.CORAL, limit, arrows)
		if target.kind in ["boar", "crab", "herald"]:
			var label := String(target.kind).capitalize()
			c.box(arrow.x - 37, arrow.y + 14, 74, 25, Color("141415df"))
			c.text(label, arrow.x, arrow.y + 29, 21, Paint.CREAM, CENTER)
		return

	var zoom := c.ui.world_scale()
	var point := (Vector2(target.x, target.y) - c.ui.camera) * zoom
	var p := c.layout.affine_inverse() * (point - Vector2(0, 47 * zoom))
	var safe := bounds.grow_individual(-40, -170, -40, -195)
	if hidden or not safe.has_point(p):
		var arrow := _arrow(c, screen, Paint.CORAL, limit, arrows)
		var inward := MID - arrow
		p = arrow + Vector2(33, 0).rotated(inward.angle())
		# Keep the edge crown beside its arrow, clear of the escort below it.
		if absf(inward.y) >= limit.y - 1:
			p = arrow + Vector2(38 if arrow.x < MID.x else -38, 0)
	arrows.append(p)
	_crown(c, p)


static func troop_limits(c: Paint, s: Dictionary) -> void:
	var zoom := c.ui.world_scale()
	for kind: String in Rules.TROOPS:
		var site := Rules.training_site(s, kind)
		if not site:
			continue
		var roof := (Paint.Sprites.building_position(site) - Vector2(0, 33)) * zoom
		var count := Rules.trained_count(s, kind)
		var limit := Rules.troop_limit(s, kind)
		var color := Paint.MUTED if count >= limit else Paint.CREAM
		c.text("%d/%d" % [count, limit], roof.x, roof.y, 20, color, CENTER, false, 40, 2)


static func construction(c: Paint, s: Dictionary) -> void:
	var zoom := c.ui.world_scale()
	for site: Dictionary in s.sites.values():
		var base := Rules.site_rect(site)
		var center := base.get_center() * zoom
		var width := base.size.x * zoom
		const HEIGHT := 4
		var top := center.y - (48 if base.size.y > Rules.TILE else 38) * zoom
		if top - c.ui.camera.y * zoom < 102:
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
		c.box(left, top, width, HEIGHT, Color("1c1514"))
		c.box(left + 1, top + 1, roundf((width - 2) * fraction), HEIGHT - 2, color)
		if label:
			c.text(label, center.x, top + HEIGHT + 7, 20, color, CENTER, false, width, 2)


static func threats(scene: Dictionary) -> Array:
	if not scene.hearth:
		return []
	if Rules.night(scene):
		return scene.enemies
	# Daylight reveals the whole map. Only mark raiders within friendly sight.
	return Rules.sighted_enemies(scene, true)


static func draw(c: Paint, enemies: Array, ready: Vector4, feed: Feed) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game

	# Apply the camera after rounding bars and labels to display pixels.
	var offset := Paint.Sprites.sampling_offset(Paint.Sprites.pixel_scale(c))
	c.draw_set_transform(offset - ui.camera * ui.world_scale())
	construction(c, s)
	troop_limits(c, s)

	c.scale_around(Vector2.ZERO, SCALE)
	population(c, s)
	c.scale_around(Vector2(0, 360), SCALE)
	var left := resources(c, s)
	c.scale_around(Vector2(1280, 0), SCALE)
	clock(c, s)
	if ui.panel == "place":
		c.scale_around(Vector2(640, 720), SCALE)
		placement(c, s)
		return

	c.scale_around(Vector2(1280, 720), SCALE)
	var sides: Array[Rect2] = [left, feed.draw(c)]
	c.scale_around(Vector2(640, 720), SCALE)
	var troops := Rules.troop_counts(s)
	var rally_bounds := rally(c, s, troops)
	c.scale_around(MID, SCALE)
	if s.hearth and enemies:
		_indicators(c, enemies, sides, rally_bounds)

	c.scale_around(Vector2.ZERO, 1)
	mouse_menu(c, s, troops)
	c.scale_around(Vector2(640, 720), SCALE)
	hero(c, s, ready)
	if not s.hearth and not ui.context.has("target"):
		var issue := Rules.site_error(s, {"x": Rules.center(s.hero.x), "y": Rules.center(s.hero.y)})
		if issue:
			c.notice(issue, 534, Paint.CORAL)
			return
	if ui.context:
		var label: String = ui.context.label
		var w := ceilf(c.width(label, 26) + c.key_width("accept") + 48)
		c.frame(640 - w / 2, 511, w, 46, true)
		c.hint("accept", label, 658 - w / 2, 534, true)
