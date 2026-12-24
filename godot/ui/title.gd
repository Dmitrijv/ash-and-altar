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
	var x := 248
	for sign_x: int in [-1, 1]:
		var start := x + sign_x * 36
		c.box(start, 188, sign_x * 111, 1, Color("b17a43"))
		c.box(start + sign_x * 10, 184, sign_x * 62, 1, Color("805132"))
		c.diamond(start, 189, 5, Paint.GOLD)
		c.diamond(x + sign_x * 138, 189, 7, Paint.GOLD)
		c.diamond(x + sign_x * 138, 189, 4, Color("8e4924"))
		c.diamond(x + sign_x * 161, 189, 3, Paint.GOLD)
	var ui := c.ui
	for i in ui.rows.size():
		var y := 361 + i * 56
		var active: bool = ui.index == i
		if active:
			selection(c, x, y)
		var label: String = ui.rows[i].name
		c.text(label, x, y + 4, 30, Color("050303"), CENTER, true)
		c.text(label, x, y + 1, 30, Paint.GOLD if active else Paint.CREAM, CENTER, true)
		ui.targets.append({"index": i, "rect": Rect2(x - 154, y - 25, 308, 50)})
	var edge := c.hint("move" if ui.pad else "W/S", "Navigate", 43, 670)
	c.hint("choose", "Select", edge + 30, 670, true)
	if not ui.pad:
		c.hint("full", "Windowed" if ui.options.fullscreen else "Full screen", 1085, 670, true)


static func selection(c: Paint, x: int, y: int) -> void:
	c.gradient(Rect2(x - 174, y - 24, 174, 48), Color("932e1900"), Color("932e19a8"), true)
	c.gradient(Rect2(x, y - 24, 174, 48), Color("932e19a8"), Color("932e1900"), true)
	for direction: int in [-1, 1]:
		var tip := x + direction * (154 + 3 * cos(c.time * 3))
		c.box(x - 128, y + direction * 24, 256, 1, Color("c7935bbd"))
		c.diamond(x + direction * 128, y - 24, 3, Paint.GOLD)
		c.diamond(x + direction * 128, y + 24, 3, Paint.GOLD)
		c.diamond(tip, y, 9, Paint.GOLD)
		c.diamond(tip, y, 5, Color("914a21"))
		c.diamond(tip + direction * 18, y, 3, Paint.GOLD)


static func _size_name(size: Vector2i) -> String:
	return "Large" if size == Data.LARGE_MAP else "Small"


static func journeys(c: Paint) -> void:
	var ui := c.ui
	var count := ui.rows.size()
	var shown := clampi(count, 1, ui.VISIBLE_JOURNEYS)
	var h := 184 + shown * 68
	var top := 360 - h / 2
	c.box(0, 0, 1280, 720, Color("090707ae"))
	c.frame(190, top, 900, h, true)
	c.text("Load Journey", 640, top + 48, 36, Paint.CREAM, CENTER, true)
	c.rule(242, top + 82, 796)
	c.hint("back", "Back", 233, top + h - 43, true)
	if not count:
		c.text("No saved journeys yet", 640, top + 130, 30, Paint.MUTED, CENTER)
		return
	c.text("%d / %d" % [ui.index + 1, count], 640, top + h - 41, 26, Paint.MUTED, CENTER)
	c.hint("choose", "Load", 900, top + h - 43, true)
	if count > shown:
		c.box(1067, top + 104, 4, 468, Color("504641"))
		c.box(1067, top + 104 + 438.0 * ui.index / (count - 1), 4, 30, Paint.GOLD)
	for i in range(ui.first_journey, ui.first_journey + shown):
		var row: Dictionary = ui.rows[i]
		var active := i == ui.index
		var y := top + 104 + (i - ui.first_journey) * 68
		if active:
			c.frame(222, y, 836, 60, true, Color("532820"))
			c.diamond(242, y + 30, 7, Paint.GOLD)
		else:
			c.box(228, y + 2, 824, 57, Color("292727"))
		c.portrait(row.hero, Rect2(260, y + 6, 48, 48))
		c.text(row.name, 324, y + 18, 30, Paint.GOLD if active else Paint.CREAM)
		var details := "Journey %d  ·  %s %d  ·  %s" % [row.slot, row.region, row.seed, _size_name(row.map_size)]
		c.text(details, 324, y + 43, 24, Paint.MUTED)
		var day := "Map %d  ·  Day %d" % [row.mapNumber, row.day]
		if row.endless:
			day += "  ·  Endless"
		c.text(day, 875, y + 18, 28, Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		c.text(row.date, 875, y + 43, 24, Paint.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		if active:
			c.hint("build", "Delete", 925, y + 30)
		else:
			c.text("Delete", 964, y + 32, 26, Paint.MUTED)
		ui.targets.append({"index": i, "rect": Rect2(222, y, 680, 60)})
		ui.targets.append({"index": i, "rect": Rect2(902, y, 156, 60), "action": "build"})


static func select(c: Paint) -> void:
	c.box(0, 0, 1280, 720, Color("090707af"))
	c.text("Choose your hero", 640, 61, 43, Paint.CREAM, CENTER, true)
	c.rule(459, 103, 362)
	var ui := c.ui
	for i in ui.rows.size():
		var chosen: bool = ui.index == i
		var kind: String = ui.rows[i].kind
		var h: Dictionary = Data.HEROES[kind]
		var x := 640 + (i - 1) * 396
		var y := 138 if chosen else 148
		c.frame(x - 186, y, 372, 454, chosen, Color("28221e") if chosen else Paint.INK)
		c.portrait(kind, Rect2(x - 176, y + 10, 352, 246), true)
		c.gradient(Rect2(x - 176, y + 156, 352, 101), Color("0d0b0a00"), Color("0d0b0a"))
		c.box(x - 176, y + 257, 352, 1, Color("b88450") if chosen else Color("604935"))
		if chosen:
			c.diamond(x, y, 12, Paint.GOLD)
			c.diamond(x, y, 7, Paint.INK)
			c.diamond(x, y, 4, Paint.GOLD)
		c.text(h.name, x, y + 226, 35, Paint.GOLD if chosen else Paint.CREAM, CENTER, true)
		c.paragraph(h.description, x, y + 286, 326, 26, true)
		for slot: int in h.skills.size():
			var left := x - 144 + slot % 2 * 162
			var top := y + (365 if slot < 2 else 414)
			var color := Paint.GOLD if slot == 3 else Color(h.color)
			c.icon(Paint.SKILL_ICONS[kind][slot], left, top)
			c.text(h.skills[slot].name, left + 24, top + 1, 26, color)
		if not chosen:
			c.box(x - 182, y + 5, 364, 444, Color("08070746"))
		ui.targets.append({"index": i, "rect": Rect2(x - 186, y, 372, 454)})
	var region: String = Data.REGIONS[ui.region]
	var features := "Green meadows, deer and fishing"
	var color := Paint.MINT
	match ui.region:
		"ashlands":
			features = "Magma rifts, ash lizards and cinders"
			color = Color("ffac72")
		"salt_coast":
			features = "Fish the inlet or salvage wrecks after a gale"
			color = Color("8edee1")
		"frostmere":
			features = "Defend three crossings. Fish bite twice as fast in snow."
			color = Color("b1e6ff")
		"riverlands":
			features = "Hold the fords or fish the salmon run in a cloudburst"
			color = Color("87e4c8")
	var size := "%s  %d × %d" % [_size_name(ui.map_size), ui.map_size.x, ui.map_size.y]
	c.text("%s  %d   ·   %s   ·   %s" % [region, ui.seed, size, features], 640, 627, 27, color, CENTER)
	c.hint("back", "Back", 98, 674, true)
	c.hint("build", "Reroll seed", 258, 674, true)
	c.hint("council", "Change size", 456, 674, true)
	c.hint("map", "Switch to " + Data.REGIONS[ui.next_region()], 660, 674, true)
	c.hint("choose", "Begin journey", 974, 674, true)
