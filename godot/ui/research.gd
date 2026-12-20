extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Tech = Rules.Tech
const Map = preload("res://ui/research_map.gd")
const SKY = preload("res://art/research-sky.png")
const ICONS = preload("res://art/research-icons.png")
const FISHING_ICONS = preload("res://art/fishing-icons.svg")
const ASHLANDS_ICONS = preload("res://art/ashlands-icons.svg")
const INDUSTRY_ICONS = preload("res://art/industry-icons.svg")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const GOLD = Color("ffda91")
const PEARL = Color("e6eaf0")
const LEARNED = Color("7fe3ab")
const LOCKED = Color("a6b5c5")
const INK = Color("081422")
const DIVIDER = Color("36516a")
const BLUE = Color("82d5ff")
static var _face := _frame(Color("0b1a2b"), DIVIDER)
static var _focus := _frame(Color("342a1d"), GOLD, 2, 10)
static var _learned := _frame(Color("113c35"), Color("51bc89"))
static var _active := _frame(Color("123855"), BLUE, 2, 6)


static func _frame(fill: Color, rim: Color, width := 1, glow := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(width)
	style.set_corner_radius_all(5)
	style.shadow_size = glow
	style.shadow_color = Color(rim, 0.24)
	return style


static func draw(c: Paint) -> void:
	var ui := c.ui
	var s := ui.game
	var selected: Dictionary = ui.rows[ui.index]
	var project: Dictionary = s.hearth.get("research", {})
	var route := {}
	_trace(selected.tech, route)
	_background(c, ui.research_map.offset.round())

	# Draw the selected path last where branches share a stretch of wire.
	for row: Dictionary in ui.rows:
		if route.has(row.tech):
			continue
		var tint := _tint(s, row.tech)
		for parent: int in Tech.NODES[row.tech].needs:
			var color := tint if parent in s.tech else tint.lerp(DIVIDER, 0.68)
			_link(c, parent, row.tech, color)
	for id: int in route:
		for parent: int in Tech.NODES[id].needs:
			_link(c, parent, id, GOLD)
	for i in ui.rows.size():
		_node(c, i, project)
	_edges(c, ui.research_map.offset)
	_header(c, s)
	_details(c, selected, project)


static func _background(c: Paint, offset: Vector2) -> void:
	c.draw_texture_rect(SKY, Rect2(0, 0, 1280, 720), false)
	c.gradient(Map.VIEW, Color("0d263ec9"), Color("081b30bc"), true)
	for x in range(-int(offset.x) % 32, 1280, 32):
		var major := (x + int(offset.x)) % 128 == 0
		c.box(x, 60, 1, 520, Color("8dcbef21") if major else Color("8dcbef0e"))
	for y in range(-int(offset.y) % 32, 520, 32):
		var major := (y + int(offset.y)) % 128 == 0
		c.box(0, y + 60, 1280, 1, Color("8dcbef21") if major else Color("8dcbef0e"))


static func _edges(c: Paint, offset: Vector2) -> void:
	var fade := Color("061221bc")
	var clear := Color(fade, 0)
	c.gradient(Rect2(0, 60, 1280, 24), fade, clear)
	c.gradient(Rect2(0, 556, 1280, 24), clear, fade)
	c.gradient(Rect2(0, 60, 32, 520), fade, clear, true)
	c.gradient(Rect2(1248, 60, 32, 520), clear, fade, true)
	var scale := (Map.VIEW.size - Vector2(24, 24)) / Map.EXTENT
	var thumb := Map.VIEW.size * scale
	var pos := offset * scale
	c.box(12 + pos.x, 576, thumb.x, 2, Color("85a6c4"))
	c.box(1275, 72 + pos.y, 2, thumb.y, Color("85a6c4"))


static func _tint(s: Dictionary, id: int) -> Color:
	var node: Dictionary = Map.NODES[id]
	return Map.COLORS[node.branch] if node.has("branch") else Color(Rules.hero_data(s).color)


static func _trace(id: int, route: Dictionary) -> void:
	if route.has(id):
		return
	route[id] = true
	for parent: int in Tech.NODES[id].needs:
		_trace(parent, route)


static func _link(c: Paint, parent: int, id: int, color: Color) -> void:
	var a := c.ui.research_map.screen_rect(parent)
	var b := c.ui.research_map.screen_rect(id)
	var start := Vector2(a.end.x, a.get_center().y)
	var end := Vector2(b.position.x, b.get_center().y)
	var node: Dictionary = Map.NODES[id]
	var turn := start.x + (Map.PITCH - Map.SIZE.x) / 2
	if parent == Tech.ORIGIN:
		# Peel the longest routes off the trunk first.
		var span := absf(node.get("via", node.row) - Map.NODES[parent].row)
		turn += 24 - span * 9
	elif parent == Tech.TOOLCRAFT:
		start.y += 14
		turn = start.x + 14
	if node.has("via"):
		var gap := Vector2((start.x + end.x) / 2, end.y + (node.via - node.row) * Map.ROW)
		_wire(c, start, gap, turn, color)
		start = gap
		turn = end.x - (Map.PITCH - Map.SIZE.x) / 2
	_wire(c, start, end, turn, color)


static func _wire(c: Paint, a: Vector2, b: Vector2, turn: float, color: Color) -> void:
	var points := PackedVector2Array([a])
	var radius := minf(16, minf(turn - a.x, b.x - turn))
	if a.y != b.y:
		var dx := Vector2(radius, 0)
		var dy := Vector2(0, radius * signf(b.y - a.y))
		var top := Vector2(turn, a.y)
		var bottom := Vector2(turn, b.y)
		for i in 9:
			points.append((top - dx).bezier_interpolate(top - dx * 0.4, top + dy * 0.4, top + dy, i / 8.0))
		for i in 9:
			points.append((bottom - dy).bezier_interpolate(bottom - dy * 0.4, bottom + dx * 0.4, bottom + dx, i / 8.0))
	points.append(b)
	if color == GOLD:
		c.draw_polyline(points, Color(GOLD, 0.16), 7, true)
	c.draw_polyline(points, color, 2.5 if color == GOLD else 1.5, true)


static func _node(c: Paint, index: int, project: Dictionary) -> void:
	var ui := c.ui
	var row: Dictionary = ui.rows[index]
	var id: int = row.tech
	var rect := ui.research_map.screen_rect(id)
	if not rect.intersects(Map.VIEW):
		return
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var mid := rect.get_center().y
	var focused := index == ui.index
	var learned: bool = id in ui.game.tech
	var active: bool = project.get("id") == id
	var tint := _tint(ui.game, id)
	var frame := _face
	var label := PEARL
	if focused:
		frame = _focus
		label = GOLD
	elif learned:
		frame = _learned
		label = LEARNED
	elif active:
		frame = _active
		label = BLUE
	else:
		frame.border_color = tint.lerp(INK, 0.48) if row.locked else tint
		frame.bg_color = INK if row.locked else INK.lerp(tint, 0.11)
		if row.locked:
			label = LOCKED

	c.draw_style_box(frame, rect)
	c.gradient(rect.grow(-3), Color(frame.border_color, 0.14), Color(frame.border_color, 0), true)
	var picture := Rect2(x + 6, y + 6, h - 12, h - 12)
	var modulate := Color("aab6c6") if row.locked and not focused else Color.WHITE
	c.draw_texture_rect_region(_icons(ui.game, id), picture, Map.icon(ui.game.hero.kind, id), modulate)
	c.draw_rect(picture, Color(frame.border_color, 0.65), false)
	c.text(row.name, x + 61, mid, 29, label, HORIZONTAL_ALIGNMENT_LEFT, false, w - 99)
	var p := Vector2(rect.end.x - 22, mid)
	if learned:
		var tick := PackedVector2Array([p + Vector2(-7, 0), p + Vector2(-2, 5), p + Vector2(7, -6)])
		c.draw_polyline(tick, LEARNED, 3, true)
	elif active:
		c.icon("fire", p.x, p.y, 2)
		var fraction: float = 1.0 - project.remaining / Tech.NODES[id].seconds
		c.box(x + 4, rect.end.y - 5, (w - 8) * fraction, 3, BLUE)
	elif row.locked:
		var metal := GOLD if focused else tint.lerp(LOCKED, 0.5)
		c.draw_arc(p + Vector2.UP, 4, PI, TAU, 12, metal, 2, true)
		c.box(p.x - 6, p.y - 1, 12, 9, metal)
		c.box(p.x - 1, p.y + 1, 2, 4, frame.bg_color)
	else:
		c.diamond(p.x, p.y, 7, GOLD if focused else tint)
		c.diamond(p.x, p.y, 4, frame.bg_color)
	if focused:
		c.diamond(x, mid, 6, GOLD)
		c.diamond(x + w, mid, 6, GOLD)
	ui.targets.append({"index": index, "rect": rect.intersection(Map.VIEW)})


static func _icons(s: Dictionary, id: int) -> Texture2D:
	if Map.NODES[id].has("industry"):
		return INDUSTRY_ICONS
	if Map.NODES[id].has("fishing"):
		return ASHLANDS_ICONS if Rules.is_ashlands(s.map) else FISHING_ICONS
	return ICONS


static func _header(c: Paint, s: Dictionary) -> void:
	c.box(0, 0, 1280, 60, INK)
	c.box(0, 59, 1280, 1, DIVIDER)
	c.hint("council", "", 33, 30, true)
	c.hint("map", "", 465, 30, true)
	c.text("Research", 156, 31, 26, GOLD, CENTER, true)
	c.text("Work", 282, 31, 22, Paint.MUTED, CENTER, true)
	c.text("People", 394, 31, 22, Paint.MUTED, CENTER, true)
	c.action_target(Rect2(231, 7, 102, 48), "map")
	c.action_target(Rect2(334, 7, 120, 48), "council")
	c.box(84, 57, 144, 3, GOLD)
	c.text("%d / %d learned" % [s.tech.size(), Tech.NODES.size()], 656, 24, 26, PEARL, CENTER)
	c.box(563, 43, 186, 3, DIVIDER)
	c.box(563, 43, 186.0 * s.tech.size() / Tech.NODES.size(), 3, LEARNED)
	var x := 860
	for kind: String in ["wood", "stone", "food", "relic"]:
		c.icon(kind, x, 30)
		c.text(str(floori(s.stock[kind])), x + 23, 31, 31, PEARL, HORIZONTAL_ALIGNMENT_LEFT, false, 60)
		x += 104


static func _details(c: Paint, row: Dictionary, project: Dictionary) -> void:
	var s := c.ui.game
	var id: int = row.tech
	var branch: String = Map.NODES[id].get("branch", Rules.hero_data(s).name)
	var tint := _tint(s, id)
	c.box(0, 580, 1280, 140, INK)
	c.gradient(Rect2(0, 581, 854, 79), Color(tint, 0.1), Color(tint, 0), true)
	c.box(0, 580, 1280, 1, DIVIDER)
	c.box(32, 660, 1216, 1, Color("233749"))
	c.draw_texture_rect_region(_icons(s, id), Rect2(32, 592, 56, 56), Map.icon(s.hero.kind, id))
	c.text(row.name, 108, 605, 26, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var edge := 108 + c.serif.get_string_size(row.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	c.diamond(edge + 20, 604, 4, tint)
	c.text(branch, edge + 34, 605, 25, tint)
	c.text(row.detail, 108, 637, 26, PEARL, HORIZONTAL_ALIGNMENT_LEFT, false, 722)
	c.box(854, 592, 1, 56, DIVIDER)
	var studying: bool = project.get("id") == id
	if id in s.tech:
		c.text("Learned", 1051, 619, 31, LEARNED, CENTER)
	elif studying:
		c.text("Researching   ·   %ds left" % ceili(project.remaining), 1051, 605, 29, GOLD, CENTER)
		c.text("Paused in menus", 1051, 637, 25, Paint.MUTED, CENTER)
	else:
		var x: int = 1050 - row.cost.size() * 69
		for kind: String in row.cost:
			c.icon(kind, x, 603)
			var color := PEARL if s.stock[kind] >= row.cost[kind] else Paint.CORAL
			c.text("%d %s" % [row.cost[kind], Rules.RESOURCES[kind].name], x + 20, 605, 26, color)
			x += 126
		c.icon("idle", x, 603)
		c.text("%ds" % Tech.NODES[id].seconds, x + 21, 605, 26, PEARL)
		c.text(row.issue if row.issue else "Ready to research", 1051, 637, 27,
			Paint.CORAL if row.issue else LEARNED, CENTER, false, 380)
	c.hint("move", "Navigate", 32, 688)
	if not c.ui.pad:
		c.text("Drag to pan", 218, 690, 25, LOCKED)
	if project and not studying:
		var title: String = Rules.tech_data(s, project.id).name
		c.text("%s   ·   %ds left" % [title, ceili(project.remaining)], 640, 689, 26, GOLD, CENTER)
	elif not row.issue:
		c.hint("choose", "Research", 555, 688, true)
	c.hint("back", "Back", 1120, 688, true)
