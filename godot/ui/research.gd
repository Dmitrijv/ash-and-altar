extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Menus = preload("res://ui/menus.gd")
const Hud = preload("res://ui/hud.gd")
const Tech = Rules.Tech
const Map = preload("res://ui/research_map.gd")
const SKY = preload("res://art/research-sky.png")
const ICONS = preload("res://art/research-icons.png")
const FISHING_ICONS = preload("res://art/fishing-icons.svg")
const ASHLANDS_ICONS = preload("res://art/ashlands-icons.svg")
const INDUSTRY_ICONS = preload("res://art/industry-icons.svg")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const LEARNED = Color("7fe3ab")
const BLUE = Color("82d5ff")


static func draw(c: Paint) -> void:
	var ui := c.ui
	var s := ui.game
	var selected: Dictionary = ui.rows[ui.index]
	var project: Dictionary = s.hearth.get("research", {})
	var route := {}
	_trace(selected.tech, route)
	c.draw_texture_rect(SKY, Rect2(0, 0, 1280, 720), false)
	c.draw_rect(Map.VIEW, Color(Paint.INK, 0.7))

	# Draw the selected path last where branches share a stretch of wire.
	for row: Dictionary in ui.rows:
		if route.has(row.tech):
			continue
		var tint := _tint(s, row.tech)
		for parent: int in Tech.NODES[row.tech].needs:
			var color := tint if parent in s.tech else tint.lerp(Paint.LINE, 0.68)
			_link(c, parent, row.tech, color)
	for id: int in route:
		for parent: int in Tech.NODES[id].needs:
			_link(c, parent, id, Paint.GOLD)
	for i in ui.rows.size():
		_node(c, i, project)
	_edges(c, ui.research_map.offset)
	_header(c, s)
	_details(c, selected, project)


static func _edges(c: Paint, offset: Vector2) -> void:
	var fade := Color(Paint.INK, 0.75)
	var clear := Color(fade, 0)
	c.gradient(Rect2(0, 60, 1280, 24), fade, clear)
	c.gradient(Rect2(0, 556, 1280, 24), clear, fade)
	c.gradient(Rect2(0, 60, 32, 520), fade, clear, true)
	c.gradient(Rect2(1248, 60, 32, 520), clear, fade, true)
	var scale := (Map.VIEW.size - Vector2(24, 24)) / Map.EXTENT
	var thumb := Map.VIEW.size * scale
	var pos := offset * scale
	c.box(12 + pos.x, 576, thumb.x, 2, Color("85a6c4"))
	c.box(Paint.RIGHT_EDGE - 2, 72 + pos.y, 2, thumb.y, Color("85a6c4"))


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
		turn += 24 - span * 6
	elif parent == Tech.TOOLCRAFT or parent == Tech.SUSTAINABLE_LIVING:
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
	c.draw_polyline(points, color, 3 if color == Paint.GOLD else 1.5, true)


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
	var fill := Paint.SURFACE
	var border := tint
	var label := Paint.CREAM
	if focused:
		fill = Paint.FOCUS
		border = Paint.GOLD
		label = Paint.GOLD
	elif learned:
		fill = Color("16332b")
		border = LEARNED
		label = LEARNED
	elif active:
		fill = Color("152f3d")
		border = BLUE
		label = BLUE
	elif row.locked:
		fill = Paint.INK
		border = Paint.LINE
		label = Paint.MUTED

	c.draw_rect(rect, border)
	c.draw_rect(rect.grow(-1), fill)
	if focused:
		c.box(x, y, 4, h, Paint.GOLD)
	var picture := Rect2(x + 8, y + 7, 40, 40)
	var modulate := Color("aab6c6") if row.locked and not focused else Color.WHITE
	c.draw_texture_rect_region(_icons(ui.game, id), picture, Map.icon(ui.game.hero.kind, id), modulate)
	c.text(row.name, x + 56, mid, Paint.BODY, label, HORIZONTAL_ALIGNMENT_LEFT, w - 88)
	var p := Vector2(rect.end.x - 16, mid)
	if learned:
		var tick := PackedVector2Array([p + Vector2(-7, 0), p + Vector2(-2, 5), p + Vector2(7, -6)])
		c.draw_polyline(tick, LEARNED, 3, true)
	elif active:
		c.icon("fire", p.x, p.y, 18)
		var fraction: float = 1.0 - project.remaining / Tech.NODES[id].seconds
		c.box(x + 4, rect.end.y - 5, (w - 8) * fraction, 3, BLUE)
	elif row.locked:
		var metal := Paint.GOLD if focused else tint.lerp(Paint.MUTED, 0.5)
		c.draw_arc(p + Vector2.UP, 4, PI, TAU, 12, metal, 2, true)
		c.box(p.x - 6, p.y - 1, 12, 9, metal)
		c.box(p.x - 1, p.y + 1, 2, 4, fill)
	else:
		c.diamond(p.x, p.y, 7, border)
		c.diamond(p.x, p.y, 4, fill)
	ui.targets.append({"index": index, "rect": rect.intersection(Map.VIEW)})


static func _icons(s: Dictionary, id: int) -> Texture2D:
	if Map.NODES[id].has("industry"):
		return INDUSTRY_ICONS
	if Map.NODES[id].has("fishing"):
		return ASHLANDS_ICONS if Rules.is_ashlands(s.map) else FISHING_ICONS
	return ICONS


static func _header(c: Paint, s: Dictionary) -> void:
	c.box(0, 0, 1280, 60, Paint.INK)
	c.box(0, 59, 1280, 1, Paint.LINE)
	c.hint("council", "", Paint.EDGE_PADDING, Paint.HEADER_Y, true)
	c.hint("map", "", 480, Paint.HEADER_Y, true)
	for i in Menus.TABS.size():
		var left := 96 + i * 120
		var active := i == c.ui.tab
		c.text(Menus.TABS[i], left + 60, Paint.HEADER_Y, Paint.LABEL, Paint.GOLD if active else Paint.MUTED, CENTER)
		if active:
			c.box(left, 57, 120, 3, Paint.GOLD)
		else:
			c.ui.targets.append({"rect": Rect2(left, 0, 120, 60), "tab": i})
	c.text("%d / %d learned" % [s.tech.size(), Tech.NODES.size()], 656, Paint.HEADER_Y, Paint.BODY, Paint.CREAM, CENTER)
	c.box(568, Paint.HEADER_Y + 20, 176, 3, Paint.LINE)
	c.box(568, Paint.HEADER_Y + 20, 176.0 * s.tech.size() / Tech.NODES.size(), 3, LEARNED)
	var last := str(floori(s.stock[Hud.STOCK.back()]))
	var x := Paint.RIGHT_EDGE - mini(56, ceili(c.width(last, Paint.BODY))) - 24 - (Hud.STOCK.size() - 1) * 84
	var y := Paint.EDGE_PADDING + Paint.HUD_ICON_SIZE / 2
	for kind: String in Hud.STOCK:
		c.icon(kind, x, y)
		c.text(str(floori(s.stock[kind])), x + 24, y, Paint.BODY, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 56)
		x += 84


static func _details(c: Paint, row: Dictionary, project: Dictionary) -> void:
	var s := c.ui.game
	var id: int = row.tech
	var branch: String = Map.NODES[id].get("branch", Rules.hero_data(s).name)
	var tint := _tint(s, id)
	c.box(0, 580, 1280, 140, Paint.INK)
	c.box(0, 580, 1280, 1, Paint.LINE)
	c.rule(Paint.EDGE_PADDING, 660, Paint.RIGHT_EDGE - Paint.EDGE_PADDING)
	c.draw_texture_rect_region(_icons(s, id), Rect2(Paint.EDGE_PADDING, 592, 56, 56), Map.icon(s.hero.kind, id))
	var left := Paint.EDGE_PADDING + 72
	c.text(row.name, left, 604, Paint.LABEL, Paint.GOLD)
	var edge := left + c.width(row.name, Paint.LABEL)
	c.box(edge + 16, 596, 1, 16, Paint.LINE)
	c.text(branch, edge + 32, 604, Paint.BODY, tint)
	c.text(row.detail, left, 636, Paint.BODY, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 736)
	c.box(864, 592, 1, 56, Paint.LINE)
	var studying: bool = project.get("id") == id
	if id in s.tech:
		c.text("Learned", 1056, 620, Paint.LABEL, LEARNED, CENTER)
	elif studying:
		c.text("Researching   ·   %ds left" % ceili(project.remaining), 1056, 604, Paint.LABEL, Paint.GOLD, CENTER)
		c.text("Paused in menus", 1056, 636, Paint.BODY, Paint.MUTED, CENTER)
	else:
		var x: int = 1032 - row.cost.size() * 64
		for kind: String in row.cost:
			c.icon(kind, x, 604)
			var color := Paint.CREAM if s.stock[kind] >= row.cost[kind] else Paint.CORAL
			c.text("%d %s" % [row.cost[kind], Rules.RESOURCES[kind].name], x + 20, 604, Paint.BODY, color)
			x += 128
		c.icon("idle", x, 604)
		c.text("%ds" % Tech.NODES[id].seconds, x + 20, 604, Paint.BODY)
		c.text(row.issue if row.issue else "Ready to research", 1056, 636, Paint.BODY,
			Paint.CORAL if row.issue else LEARNED, CENTER, 368)
	var hint_end := c.hint("move", "Navigate", Paint.EDGE_PADDING, Paint.FOOTER_Y)
	if not c.ui.pad:
		c.text("Drag to pan", hint_end + 32, Paint.FOOTER_Y, Paint.BODY, Paint.MUTED)
	if project and not studying:
		var title: String = Rules.tech_data(s, project.id).name
		c.text("%s   ·   %ds left" % [title, ceili(project.remaining)], 640, Paint.FOOTER_Y, Paint.BODY, Paint.GOLD, CENTER)
	elif not row.issue:
		c.hint("choose", "Research", 640 - c.hint_width("choose", "Research") / 2, Paint.FOOTER_Y, true)
	c.right_hint("back", "Back", Paint.FOOTER_Y, true)
