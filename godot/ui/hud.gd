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
			c.notice(issue if issue else Rules.BUILDINGS[c.ui.cursor.kind].name, 590, Paint.CORAL if issue else Paint.CREAM)
		c.hint("move", "Move site", 317, 667)
		c.hint("accept", "Place", 573, 667, true)
		c.hint("back", "Cancel", 806, 667, true)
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
		if Menus.has_troops(s):
			shortcuts.insert(5, ["rally", "Send home" if s.rally else "Rally"])
			positions = [48, 196, 373, 504, 699, 869, 1074]
	for i in shortcuts.size():
		var action: String = shortcuts[i][0]
		c.hint(action, shortcuts[i][1], positions[i], 667, action != "move")


static func indicator(c: Paint, target: Dictionary, color: Color, label := "") -> void:
	var screen: Vector2 = (Vector2(target.x, target.y) - c.ui.camera) * 2
	if Rect2(40, 115, 1200, 517).has_point(screen):
		return
	var delta := screen - Vector2(640, 360)
	var ratio := minf(570 / maxf(absf(delta.x), 0.001), 202 / maxf(absf(delta.y), 0.001))
	var p := Vector2(640, 360) + delta * ratio
	var points := PackedVector2Array()
	for offset: Vector2 in [Vector2(15, 0), Vector2(-9, 11), Vector2(-5, 0), Vector2(-9, -11)]:
		points.append(p + offset.rotated(delta.angle()))
	c.draw_colored_polygon(points, color)
	points.append(points[0])
	c.draw_polyline(points, Color("081621"), 3)
	if label:
		c.box(p.x - 37, p.y + 14, 74, 25, Color("141415df"))
		c.text(label, p.x, p.y + 29, 21, Paint.CREAM, CENTER)


static func draw(c: Paint) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game
	inventory(c, s)
	vitals(c, s)
	clock(c, s)
	controls(c, s)
	if ui.panel == "place":
		return
	if s.hearth:
		indicator(c, s.hearth, Paint.GOLD, "Hearth")
		for enemy: Dictionary in s.enemies:
			indicator(c, enemy, Paint.CORAL)
	var alert: bool = Menus.hungry(s) or not s.enemies.is_empty()
	if s.messageTime and not ui.error_time:
		c.notice(s.message, 129, Paint.GOLD)
	elif ui.options.hints or alert:
		c.notice(Menus.objective(s), 129, Paint.CORAL if alert else Paint.CREAM)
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
