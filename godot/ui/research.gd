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
static var _ready_box := _frame(Color("0a1929"), Color("7fa4c4"))
static var _locked_box := _frame(Color("0a1929"), Color("445e74"))
static var _learned_box := _frame(Color("123933"), Color("459773"))
static var _active_box := _frame(Color("153550"), Color("7bc8ff"))
static var _focus_box := _frame(Color("362e23"), GOLD)


static func _frame(fill: Color, rim: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	return style


static func draw(c: Paint) -> void:
	var ui := c.ui
	var s := ui.game
	var selected: Dictionary = ui.rows[ui.index]
	var project: Dictionary = s.hearth.get("research", {})
	var route := {}
	_trace(selected.tech, route)
	c.draw_texture_rect(SKY, Rect2(0, 0, 1280, 720), false)
	c.box(0, 0, 1280, 720, Color("0a1c308c"))

	# Shared stretches of a path should keep the selected color.
	for id: int in Tech.NODES:
		if route.has(id):
			continue
		for parent: int in Tech.NODES[id].needs:
			var learned: bool = parent in s.tech
			_link(c, parent, id, Color("589879") if learned else Color("506477"))
	for id: int in route:
		for parent: int in Tech.NODES[id].needs:
			_link(c, parent, id, GOLD)
	for i in ui.rows.size():
		_node(c, i, project)
	_header(c, s)
	_details(c, selected, project)


static func _trace(id: int, route: Dictionary) -> void:
	if route.has(id):
		return
	route[id] = true
	for parent: int in Tech.NODES[id].needs:
		_trace(parent, route)


static func _link(c: Paint, parent: int, id: int, color: Color) -> void:
	var a := Map.bounds(parent)
	var b := Map.bounds(id)
	var start := Vector2(a.end.x, a.get_center().y)
	var end := Vector2(b.position.x, b.get_center().y)
	var gutter := (Map.PITCH - Map.SIZE.x) / 2
	var turn := start.x + gutter if Map.NODES[id].has("via_y") else end.x - gutter
	if parent == Tech.ORIGIN:
		# Let the longest routes turn first as the branches spread out.
		var span := absf(Map.NODES[id].get("via_y", end.y) - start.y)
		turn += clampf((100 - span) * 0.16, -14, 14)
	if Map.NODES[id].has("via_y"):
		var gap := Vector2((start.x + end.x) / 2, Map.NODES[id].via_y)
		_wire(c, start, gap, turn, color)
		start = gap
		turn = end.x - gutter
	_wire(c, start, end, turn, color)


static func _wire(c: Paint, a: Vector2, b: Vector2, turn: float, color: Color) -> void:
	var width := 2.5 if color == GOLD else 1.5
	if a.y == b.y:
		c.draw_line(a, b, color, width, true)
		return
	var left := Vector2(turn - 16, a.y)
	var right := Vector2(turn + 16, b.y)
	var dx := Vector2(16, 0)
	var points := PackedVector2Array([a])
	for i in 17:
		points.append(left.bezier_interpolate(left + dx, right - dx, right, i / 16.0))
	points.append(b)
	c.draw_polyline(points, color, width, true)


static func _node(c: Paint, index: int, project: Dictionary) -> void:
	var ui := c.ui
	var row: Dictionary = ui.rows[index]
	var id: int = row.tech
	var rect := Map.bounds(id)
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var focused := index == ui.index
	var learned: bool = id in ui.game.tech
	var active: bool = project.get("id") == id
	var frame := _ready_box
	var label := PEARL
	if focused:
		frame = _focus_box
		label = GOLD
	elif learned:
		frame = _learned_box
		label = LEARNED
	elif active:
		frame = _active_box
	elif row.locked:
		frame = _locked_box
		label = LOCKED

	c.draw_style_box(frame, rect)
	var picture := Rect2(x + 5, y + 5, h - 10, h - 10)
	var tint := Color("b4bdc9") if row.locked and not focused else Color.WHITE
	c.draw_texture_rect_region(_icons(ui.game, id), picture, Map.icon(ui.game.hero.kind, id), tint)
	var mid := rect.get_center().y
	if id == Tech.SUSTAINABLE_LIVING:
		c.text("Sustainable", x + 47, mid - 8, 22, label)
		c.text("living", x + 47, mid + 8, 22, label)
	else:
		c.text(row.name, x + 47, mid, 25, label, HORIZONTAL_ALIGNMENT_LEFT, false, w - 74)
	var p := Vector2(rect.end.x - 17, mid)
	if learned:
		var tick := PackedVector2Array([p + Vector2(-6, 0), p + Vector2(-2, 4), p + Vector2(6, -5)])
		c.draw_polyline(tick, label, 2.5, true)
	elif active:
		c.icon("fire", p.x, p.y, 2)
		var fraction: float = 1.0 - project.remaining / Tech.NODES[id].seconds
		c.box(x + 3, rect.end.y - 4, (w - 6) * fraction, 2, Color("78c5ff"))
	elif row.locked:
		var metal := GOLD if focused else Color("73889d")
		c.draw_arc(p + Vector2.UP, 3, PI, TAU, 12, metal, 2, true)
		c.box(p.x - 5, p.y - 1, 10, 7, metal)
		c.box(p.x - 1, p.y + 1, 2, 3, frame.bg_color)
	ui.targets.append({"index": index, "rect": rect})


static func _icons(s: Dictionary, id: int) -> Texture2D:
	if Map.NODES[id].has("industry"):
		return INDUSTRY_ICONS
	if Map.NODES[id].has("fishing"):
		return ASHLANDS_ICONS if Rules.is_ashlands(s.map) else FISHING_ICONS
	return ICONS


static func _header(c: Paint, s: Dictionary) -> void:
	c.box(0, 0, 1280, 60, Color("071321f7"))
	c.box(0, 59, 1280, 1, Color("38546b"))
	c.hint("council", "", 33, 30, true)
	c.hint("map", "", 465, 30, true)
	c.text("Research", 156, 31, 26, GOLD, CENTER, true)
	c.text("Work", 282, 31, 22, Paint.MUTED, CENTER, true)
	c.text("People", 394, 31, 22, Paint.MUTED, CENTER, true)
	c.action_target(Rect2(231, 7, 102, 48), "map")
	c.action_target(Rect2(334, 7, 120, 48), "council")
	c.box(84, 57, 144, 3, GOLD)
	c.text("%d / %d learned" % [s.tech.size(), Tech.NODES.size()], 640, 31, 26, PEARL, CENTER)
	var x := 860
	for kind: String in ["wood", "stone", "food", "relic"]:
		c.icon(kind, x, 30)
		c.text(str(floori(s.stock[kind])), x + 23, 31, 31, PEARL, HORIZONTAL_ALIGNMENT_LEFT, false, 60)
		x += 104


static func _details(c: Paint, row: Dictionary, project: Dictionary) -> void:
	var s := c.ui.game
	var id: int = row.tech
	var branch: String = Map.NODES[id].get("branch", Rules.hero_data(s).name)
	var tint: Color = Map.COLORS.get(branch, Color(Rules.hero_data(s).color))
	c.box(0, 580, 1280, 140, Color("071321f7"))
	c.box(0, 580, 1280, 1, Color("38546b"))
	c.box(32, 660, 1216, 1, Color("233749"))
	c.draw_texture_rect_region(_icons(s, id), Rect2(32, 592, 56, 56), Map.icon(s.hero.kind, id))
	c.text(row.name, 108, 605, 26, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var edge := 108 + c.serif.get_string_size(row.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	c.text(branch, edge + 24, 605, 25, tint)
	c.text(row.detail, 108, 637, 26, PEARL, HORIZONTAL_ALIGNMENT_LEFT, false, 722)
	c.box(854, 592, 1, 56, Color("38546b"))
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
	if project and not studying:
		var title: String = Rules.tech_data(s, project.id).name
		c.text("%s   ·   %ds left" % [title, ceili(project.remaining)], 640, 689, 26, GOLD, CENTER)
	elif not row.issue:
		c.hint("choose", "Research", 555, 688, true)
	c.hint("back", "Back", 1120, 688, true)
