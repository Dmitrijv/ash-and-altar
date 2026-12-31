extends Node2D

const Paint = preload("res://ui/paint.gd")
const Data = preload("res://sim/data.gd")
const BACKGROUND = preload("res://art/title.png")
const FIRE := Vector2(898, 568)
const CENTER = HORIZONTAL_ALIGNMENT_CENTER

var heavy := FontVariation.new()


func _init(grain: Texture2D) -> void:
	heavy.base_font = Paint.CINZEL
	heavy.variation_opentype = {"weight": 800}
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://ui/lettering.gdshader")
	finish.set_shader_parameter("grain", grain)
	material = finish


func _draw() -> void:
	word("ASH", 154, 120)
	word("ALTAR", 285, 103)
	word("&", 204, 48)


func word(label: String, baseline: int, px: int) -> void:
	var pos := Vector2(28, baseline)
	draw_string_outline(heavy, pos + Vector2(0, 3), label, CENTER, 440, px, 4, Color("130a08"))
	draw_string(heavy, pos + Vector2(0, 3), label, CENTER, 440, px, Color("713721"))
	draw_string(heavy, pos - Vector2(0, 1), label, CENTER, 440, px, Color("f5e3bf"))
	draw_string(heavy, pos, label, CENTER, 440, px, Color.WHITE)


static func landscape(c: Paint) -> void:
	c.draw_texture_rect(BACKGROUND, Rect2(0, 0, 1280, 720), false)
	var t := c.time
	var radius := 84 + sin(t * 9) * 5
	for i in 12:
		c.draw_circle(FIRE, radius * (i + 1) / 12, Color(1, 0.4, 0.1, 0.014))
	for i in 32:
		var f := fmod(i / 32.0 + t * (0.25 + i % 4 * 0.06), 1)
		var x := FIRE.x + sin(i * 19 + t * 3) * (12 + 16 * f) - 140 * f
		var y := FIRE.y - f * (55 + i % 9 * 7)
		c.box(x, y, 1 + i % 2, 2 + i % 3, Color(Color("ff6a1a"), (1 - f) * 0.85))
	for i in 72:
		var x := fmod(i * 591 + t * (12 + i % 17), 1280)
		var y := fmod(i * 217 + t * 11, 720) + 5 * sin(i + t)
		c.box(x, y, 2, 1 + i % 2, Color(Color("c6bdb0"), 0.26 + 0.23 * cos(i + t * 1.6)))
	c.gradient(Rect2(0, 0, 364, 720), Color("08070847"), Color("0f0b0a4d"), true)
	c.gradient(Rect2(364, 0, 156, 720), Color("0f0b0a4d"), Color("0f0b0a00"), true)
	c.gradient(Rect2(0, 610, 1280, 110), Color("09070900"), Color("090709da"))


static func title(c: Paint) -> void:
	for x: int in [88, 288]:
		c.box(x, 188, 120, 1, Color(Paint.GOLD, 0.6))
	var ui := c.ui
	for i in ui.rows.size():
		var y := 360 + i * 56
		var active := ui.index == i
		var rect := Rect2(80, y - 24, 336, 48)
		if active:
			c.gradient(rect, Color(Paint.FOCUS, 0.96), Color(Paint.FOCUS, 0.0), true)
			c.box(80, y - 24, 4, 48, Paint.GOLD)
		c.text(ui.rows[i].name, 104, y, Paint.HEADING, Paint.GOLD if active else Paint.CREAM)
		ui.targets.append({"index": i, "rect": rect})
	var edge := c.hint("move" if ui.pad else "W/S", "Navigate", Paint.EDGE_PADDING, Paint.FOOTER_Y)
	c.hint("choose", "Select", edge + 24, Paint.FOOTER_Y, true)
	if not ui.pad:
		var mode := "Windowed" if ui.options.fullscreen else "Full screen"
		c.right_hint("full", mode, Paint.FOOTER_Y, true)


static func _size_name(size: Vector2i) -> String:
	return "Large" if size == Data.LARGE_MAP else "Small"


static func journeys(c: Paint) -> void:
	var ui := c.ui
	var count := ui.rows.size()
	var shown := clampi(count, 1, ui.VISIBLE_JOURNEYS)
	var h := 176 + shown * 68
	var top := 360 - h / 2
	c.box(0, 0, 1280, 720, Color("080b0ec0"))
	c.frame(192, top, 896, h)
	c.text("Load Journey", 224, top + 44, Paint.HEADING)
	c.rule(224, top + 80, 832)
	c.hint("back", "Back", 224, top + h - 40, true)
	if not count:
		c.text("No saved journeys yet", 640, top + 128, Paint.LABEL, Paint.MUTED, CENTER)
		return
	c.text("%d / %d" % [ui.index + 1, count], 1056, top + 44, Paint.BODY, Paint.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	c.hint("choose", "Load", 1056 - c.hint_width("choose", "Load"), top + h - 40, true)
	if count > shown:
		c.box(1070, top + 96, 3, 472, Paint.LINE)
		c.box(1070, top + 96 + 440.0 * ui.index / (count - 1), 3, 32, Paint.GOLD)
	for i in range(ui.first_journey, ui.first_journey + shown):
		var row: Dictionary = ui.rows[i]
		var active := i == ui.index
		var y := top + 96 + (i - ui.first_journey) * 68
		c.box(224, y, 832, 64, Paint.FOCUS if active else Paint.SURFACE)
		if active:
			c.box(224, y, 4, 64, Paint.GOLD)
		c.portrait(row.hero, Rect2(240, y + 8, 48, 48))
		c.text(row.name, 304, y + 20, Paint.LABEL, Paint.GOLD if active else Paint.CREAM)
		var details := "Journey %d  ·  %s %d  ·  %s" % [row.slot, row.region, row.seed, _size_name(row.map_size)]
		c.text(details, 304, y + 44, Paint.SMALL, Paint.MUTED)
		var day := "Map %d  ·  Day %d" % [row.mapNumber, row.day]
		if row.endless:
			day += "  ·  Endless"
		c.text(day, 880, y + 20, Paint.BODY, Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		c.text(row.date, 880, y + 44, Paint.SMALL, Paint.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		if active:
			c.hint("build", "Delete", 928, y + 32)
		else:
			c.text("Delete", 928 + c.key_width("build") + 8, y + 32, Paint.BODY, Paint.MUTED)
		ui.targets.append({"index": i, "rect": Rect2(224, y, 680, 64)})
		ui.targets.append({"index": i, "rect": Rect2(904, y, 152, 64), "action": "build"})


static func select(c: Paint) -> void:
	var ui := c.ui
	c.box(0, 0, 1280, 720, Color("080b0ec0"))
	c.text("New Journey", Paint.EDGE_PADDING, Paint.HEADER_Y, Paint.HEADING)
	var move := "move" if ui.pad else "A/D"
	c.right_hint(move, "Choose a hero", Paint.HEADER_Y)
	for i in ui.rows.size():
		_hero(c, i, 80 + i * 376)
	_world(c)
	c.hint("back", "Back", Paint.EDGE_PADDING, Paint.FOOTER_Y, true)
	var begin := Rect2(Paint.RIGHT_EDGE - 216, Paint.BOTTOM_EDGE - 56, 216, 56)
	c.frame(begin.position.x, begin.position.y, begin.size.x, begin.size.y, true, Paint.FOCUS)
	c.hint("choose", "Begin journey", begin.get_center().x - c.hint_width("choose", "Begin journey") * 0.5, begin.get_center().y)
	c.action_target(begin, "accept")


static func _hero(c: Paint, i: int, x: int) -> void:
	var kind: String = c.ui.rows[i].kind
	var hero: Dictionary = Data.HEROES[kind]
	var active := c.ui.index == i
	var rect := Rect2(x, 104, 368, 352)
	c.portrait(kind, rect, true)
	c.gradient(Rect2(x, 176, 368, 112), Color(Paint.INK, 0), Color(Paint.INK, 0.8))
	c.gradient(Rect2(x, 288, 368, 80), Color(Paint.INK, 0.8), Paint.INK)
	c.box(x, 368, 368, 88, Paint.INK)
	if active:
		c.draw_rect(rect.grow(-1), Paint.GOLD, false, 2)
	else:
		c.draw_rect(rect, Color(Paint.INK, 0.32))
	c.text(hero.name, x + 24, 276, Paint.HEADING, Paint.GOLD if active else Paint.CREAM)
	c.paragraph(hero.description, x + 24, 316, 320, Paint.BODY)
	for slot: int in hero.skills.size():
		var left := x + 24 + slot % 2 * 168
		var y := 384 if slot < 2 else 424
		c.icon(Paint.SKILL_ICONS[kind][slot], left + 14, y)
		c.text(hero.skills[slot].name, left + 40, y, Paint.BODY, Paint.GOLD if slot == 3 else Color(hero.color))
	c.ui.targets.append({"index": i, "rect": rect})


static func _world(c: Paint) -> void:
	var ui := c.ui
	var features := "Green meadows, deer and fishing"
	match ui.region:
		"ashlands":
			features = "Magma rifts, ash lizards and cinders"
		"salt_coast":
			features = "Wreck Strand  ·  Face the King or evacuate"
		"frostmere":
			features = "Three crossings. Fish bite twice as fast in snow."
		"riverlands":
			features = "Hold the fords. Fish for salmon in a cloudburst."
	var dimensions := "%d × %d tiles" % [ui.map_size.x, ui.map_size.y]
	_setting(c, 80, 568, "map", "Switch to " + Data.REGIONS[ui.next_region()], Data.REGIONS[ui.region], features)
	_setting(c, 648, 296, "council", "Change size", _size_name(ui.map_size), dimensions)
	_setting(c, 944, 256, "build", "Reroll seed", str(ui.seed))
	for x: int in [648, 944]:
		c.box(x, 504, 1, 64, Paint.LINE)


static func _setting(c: Paint, x: int, w: int, action: String, label: String, value: String, detail := "") -> void:
	var rect := Rect2(x, 480, w, 112)
	c.draw_rect(rect, Paint.SURFACE if rect.has_point(c.ui.pointer_pos) else Paint.INK)
	c.text(value, x + 24, 512, Paint.LABEL)
	if detail:
		c.text(detail, x + 40 + c.width(value, Paint.LABEL), 512, Paint.SMALL, Paint.MUTED)
	c.hint(action, label, x + 24, 556)
	c.action_target(rect, action)
