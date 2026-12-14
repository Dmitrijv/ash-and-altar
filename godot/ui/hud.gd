extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Menus = preload("res://ui/menus.gd")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER


static func inventory(c: Paint, s: Dictionary, y := 28) -> void:
	c.frame(360, y, 560, 60)
	var resources := ["wood", "stone", "food", "relic", "people"]
	for i in resources.size():
		var kind: String = resources[i]
		var value := "%d/%d" % [s.people.size(), Rules.capacity(s)] if kind == "people" else str(floori(s.stock[kind]))
		var empty: bool = kind == "food" and s.stock.food < s.people.size()
		var x := 393 + i * 106
		c.icon(kind, x, y + 30)
		c.text(value, x + 24, y + 32, 33, Paint.CORAL if empty else Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, 70 if kind == "people" else 45)
		if i:
			c.box(x - 33, y + 15, 1, 30, Color("685746"))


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


static func clock(c: Paint, s: Dictionary) -> void:
	var dark := Rules.night(s)
	var left := ceili((Rules.CYCLE if dark else Rules.DUSK) - s.clock)
	var until := "Dawn" if dark else "Dusk"
	c.frame(958, 28, 284, 92)
	c.icon("moon" if dark else "sun", 1002, 66, 5)
	var label := "%s %d   /   %s" % ["Night" if dark else "Day", s.day, s.weather.capitalize()]
	c.text(label, 1045, 58, 28, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, 180)
	c.text("%s in %ds" % [until, left] if s.hearth else "Morning", 1045, 87, 24, Paint.CORAL if left <= 10 else Paint.MUTED)
	var progress: float = (s.clock - Rules.DUSK) / (Rules.CYCLE - Rules.DUSK) if dark else s.clock / float(Rules.DUSK)
	c.box(976, 105, 248, 4, Color("514c44"))
	c.box(976, 105, progress * 248, 4, Color("9ab9ce") if dark else Paint.GOLD)
	c.diamond(976 + progress * 248, 107, 5, Color("bde0ff") if dark else Paint.GOLD)
	if c.ui.speed == 2:
		c.frame(1167, 129, 75, 38)
		c.text("2x", 1205, 150, 26, Paint.GOLD, CENTER)
	if not c.ui.panel:
		c.ui.targets.append({"rect": Rect2(958, 28, 284, 92), "action": "speed"})


static func controls(c: Paint, s: Dictionary) -> void:
	c.gradient(Rect2(0, 599, 1280, 51), Color("0d0b0b00"), Color("0d0b0bc5"))
	c.gradient(Rect2(0, 650, 1280, 70), Color("0d0b0bc5"), Color("090808fa"))
	if c.ui.panel == "place":
		var issue := Rules.site_error(s, c.ui.cursor)
		if not c.ui.error_time:
			var label: String = Rules.BUILDINGS[c.ui.cursor.kind].name
			if c.ui.cursor.kind == "tower":
				label += "  ·  Night sight  %d" % Rules.sight_radius(s, c.ui.cursor)
			c.notice(issue if issue else label, 590, Paint.CORAL if issue else Paint.CREAM)
		if c.ui.cursor.has("mouse_camera"):
			c.text("Left-click to place    ·    Right-click to cancel", 640, 669, 26, Paint.CREAM, CENTER)
		else:
			c.hint("move", "Move site", 317, 667)
			c.hint("accept", "Place", 573, 667)
			c.hint("back", "Cancel", 806, 667)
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


static func _arrow(c: Paint, screen: Vector2, color: Color, vertical: int, arrows: Array[Vector2] = []) -> Vector2:
	var delta := screen - Vector2(640, 360)
	var ratio := minf(570 / maxf(absf(delta.x), 0.001), vertical / maxf(absf(delta.y), 0.001))
	var p := Vector2(640, 360) + delta * ratio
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


static func indicator(c: Paint, target: Dictionary, color: Color, label := "", raiders := 0, arrows: Array[Vector2] = []) -> void:
	var screen: Vector2 = (Vector2(target.x, target.y) - c.ui.camera) * 2
	var king: bool = target.get("kind") == "brute"
	# Reserve space above the interaction prompt for the Herald's label.
	var vertical := 130 if screen.y < 360 else 140
	if not king and not raiders:
		if Rect2(40, 115, 1200, 517).has_point(screen):
			return
		var arrow := _arrow(c, screen, color, vertical, arrows)
		if label:
			c.box(arrow.x - 37, arrow.y + 14, 74, 25, Color("141415df"))
			c.text(label, arrow.x, arrow.y + 29, 21, Paint.CREAM, CENTER)
		return

	# Keep the entire badge between the notices and the interaction prompt.
	var p := screen - Vector2(0, 94) if king else screen
	var safe := Rect2(40, 170, 1200, 355) if king else Rect2(40, 235, 1200, 275)
	if not safe.has_point(p):
		var arrow := _arrow(c, screen, color, vertical, arrows)
		var inward := Vector2(640, 360) - arrow
		p = arrow + Vector2(33 if king else 42, 0).rotated(inward.angle())
		# Keep the edge crown beside its arrow, clear of the escort below it.
		if king and absf(inward.y) >= vertical - 1:
			p = arrow + Vector2(38 if arrow.x < 640 else -38, 0)
	if king:
		arrows.append(p)
		_crown(c, p)
	else:
		c.diamond(p.x, p.y, 26, Paint.INK)
		c.diamond(p.x, p.y, 23, color)
		c.diamond(p.x, p.y, 19, Color("56231e"))
		c.text(str(raiders), p.x, p.y + 2, 26, Paint.CREAM, CENTER)


static func prayer_label(c: Paint, s: Dictionary) -> void:
	var chapel := Rules.chapel(s)
	if not chapel:
		return
	var roof := (Vector2(chapel.x, chapel.y - 54) - c.ui.camera) * 2
	var y := roof.y - 15
	var count := Rules.prayer_slots(s).size()
	var color := Color("acdfff") if count else Paint.CREAM
	c.cut(roof.x - 26, y - 12, 52, 24, Color("101825ec"), 3)
	c.text("%d / %d" % [count, chapel.level], roof.x, y + 1, 23, color, CENTER)


static func draw(c: Paint, scene: Dictionary) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game
	prayer_label(c, s)
	inventory(c, s)
	vitals(c, s)
	if ui.options.showFps:
		c.frame(38, 129, 112, 38)
		c.text("%d FPS" % Engine.get_frames_per_second(), 94, 150, 26, Paint.MINT, CENTER)
	clock(c, s)
	controls(c, s)
	if ui.panel == "place":
		return
	if s.hearth:
		indicator(c, s.hearth, Paint.GOLD, "Hearth")
		var arrows: Array[Vector2] = []
		for enemy: Dictionary in scene.enemies:
			indicator(c, enemy, Paint.CORAL, "Herald" if enemy.kind == "herald" else "", 0, arrows)
	var warning := Rules.raid_warning(s)
	var notice_y := 129
	if warning:
		var title := "Next raid in %ds" if Rules.night(s) else "Raid in %ds  ·  Watch your workers"
		if s.waves[0].time == Rules.DUSK:
			title = "Dusk in %ds  ·  Guard the hearth"
		if warning.positions:
			indicator(c, warning.positions[0], Paint.CORAL, "", warning.count)
		c.notice(title % warning.seconds, notice_y, Paint.CORAL)
		notice_y += 52
	var alert: bool = Menus.hungry(s) or not s.enemies.is_empty()
	if s.messageTime and not ui.error_time:
		c.notice(s.message, notice_y, Paint.GOLD)
	elif ui.options.hints or alert:
		c.notice(Menus.objective(s), notice_y, Paint.CORAL if alert else Paint.CREAM)
	if ui.error_time:
		return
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
	elif ui.options.hints and not s.enemies:
		var count := Rules.idle(s).size()
		if count:
			c.notice("%d idle  ·  Assign work in Council" % count, 570, Paint.MINT)
