extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Menus = preload("res://ui/menus.gd")
const MAX_ROWS := 6
const DURATION := 7.0
const FADE_IN := 0.70
const FADE_OUT := 0.65
const MOVE := 0.25
const RIGHT := 1280 - Paint.HUD_EDGE_PADDING
const CONTENT_RIGHT := RIGHT - Paint.HUD_GAP
const TEXT_WIDTH := 264
const FONT := 21
const SMALL := 19

enum Priority { ROUTINE, EVENT, ALERT, STATUS }


class Row:
	var key: String
	var title := ""
	var detail := ""
	var icon := ""
	var accent := ""
	var color := Paint.CREAM
	var amount := 0.0
	var count := 0
	var priority := Priority.EVENT
	var age := 0.0
	var remaining := DURATION
	var y := 0.0
	var start := 0.0
	var target := 0.0
	var moving := 0.0

	func _init(id: String) -> void:
		key = id

	func height() -> int:
		return 44 if detail else 30


var rows: Array[Row] = []
var _objective := ""
var _combat := false
var _error_time := 0.0


func _find(key: String) -> Row:
	for row in rows:
		if row.key == key:
			return row
	return null


func _entry(key: String) -> Row:
	var row := _find(key)
	if row == null:
		row = Row.new(key)
		rows.append(row)
	return row


func _format(c: Paint, row: Row, text: String) -> void:
	var parts := text.split("  ·  ", false, 1)
	row.title = parts[0]
	row.detail = parts[1] if parts.size() > 1 else ""
	if c.width(row.title, FONT, c.pixel_font) <= TEXT_WIDTH and c.width(row.detail, SMALL, c.pixel_font) <= TEXT_WIDTH:
		return
	# Balance long phrases before Paint fits the text to each line.
	var middle := text.length() / 2
	var space := text.rfind(" ", middle)
	if space > 0:
		row.title = text.left(space).trim_suffix("  ·")
		row.detail = text.substr(space + 1).strip_edges().trim_prefix("·  ")


func _announce(c: Paint, event: Dictionary) -> void:
	if event.amount and event.kind not in Rules.PLANTS:
		return
	var row := _entry(event.text)
	row.remaining = DURATION
	row.count += 1
	if row.count == 1:
		_format(c, row, event.text)
	if event.amount:
		row.amount += event.amount
		row.accent = "+" + String.num(row.amount).trim_suffix(".0")
		row.color = Paint.MINT
		row.icon = event.kind
		return
	if row.count > 1:
		row.accent = "×%d" % row.count
	match event.kind:
		"hurt", "crash", "boar", "spark":
			row.priority = Priority.ALERT
			row.color = Paint.CORAL
			row.icon = "warning"
		"build", "train":
			row.priority = Priority.ROUTINE
			row.color = Paint.GOLD
			row.icon = "hammer" if event.kind == "build" else "strike"
		"research":
			row.color = Color("e1b4f3")
			row.icon = "relic"
		"arrival", "gather":
			row.color = Paint.MINT
		"dawn":
			row.color = Paint.GOLD
			row.icon = "fire"
		"move":
			row.color = Color("b0daed")


func _status(key: String, title: String, detail := "", icon := "", color := Paint.CORAL) -> void:
	if not title:
		var old := _find(key)
		if old:
			rows.erase(old)
		return
	var row := _entry(key)
	row.title = title
	row.detail = detail
	row.color = color
	row.icon = icon
	row.priority = Priority.STATUS
	row.remaining = INF


func _travelers(s: Dictionary) -> void:
	var guests := Rules.waiting(s)
	if not guests:
		_status("visitor", "")
		return
	var role: String = guests[0].role
	var title := "1 traveler" if guests.size() == 1 else "%d travelers" % guests.size()
	if guests[0].has("brotherId"):
		title = Rules.settler_name(guests[0].id) + "  ·  A watch owed"
	elif guests[0].has("hunter"):
		title = "Hunter"
	elif role:
		title += "  ·  " + role.capitalize()
	var urgent: bool = s.get("visitorsLeaveAt", INF) - s.elapsed <= 30
	_status("visitor", title, Menus.departure(s), "", Paint.CORAL if urgent else Paint.GOLD)


func _warnings(c: Paint, s: Dictionary, combat: bool) -> void:
	var report := Rules.lookout_report(s)
	if report:
		var detail: String = report.lookout.name + " on watch"
		if report.raid:
			detail += "  ·  %ds" % ceili(s.waves[0].time - s.clock)
		_status("lookout", report.text, detail, "warning", Paint.CORAL if report.raid else Paint.MINT)
	else:
		_status("lookout", "")

	if s.hearth.get("hit", 0) > 0:
		var fire := _entry("hearth")
		fire.priority = Priority.ALERT
		fire.title = "Hearth under attack"
		fire.icon = "fire"
		fire.color = Paint.CORAL
		fire.remaining = 5.0

	var warned: bool = report.get("raid", false) or _find("hearth")
	if warned:
		_status("raid", "")
	elif combat and not _combat:
		var raid := _entry("raid")
		raid.priority = Priority.ALERT
		raid.title = "Raiders in sight"
		if c.ui.options.hints:
			var button := c.key_name("attack") if c.ui.pad else "Left click / J"
			raid.detail = "%s to attack  ·  Hold to charge" % button
		raid.color = Paint.CORAL
		raid.icon = "warning"
		raid.remaining = 4.0
	_combat = combat
	if combat or warned:
		for i in range(rows.size() - 1, -1, -1):
			if rows[i].priority == Priority.ROUTINE:
				rows.remove_at(i)


func _guidance(c: Paint, combat: bool) -> void:
	if not c.ui.options.hints:
		_objective = ""
	if not c.ui.options.hints or combat or rows.any(func(row: Row): return row.key != "objective"):
		_status("objective", "")
		return
	var objective := Menus.objective(c.ui.game)
	if objective == _objective:
		return
	_objective = objective
	_status("objective", "")
	if objective:
		var hint := _entry("objective")
		_format(c, hint, objective)
		hint.color = Paint.GOLD


func update(c: Paint, dt: float, combat: bool) -> void:
	var ui := c.ui
	var s := ui.game
	for row in rows:
		row.age += dt
		row.remaining -= dt
	for i in range(rows.size() - 1, -1, -1):
		if rows[i].remaining <= 0:
			rows.remove_at(i)
	for event: Dictionary in s.news:
		_announce(c, event)
	s.news.clear()
	if s.hearth:
		_travelers(s)
		_warnings(c, s, combat)
		var warning := "Out of food" if s.stock.food < 1 else ""
		if Menus.hungry(s):
			warning = "Settlers are starving"
		_status("hunger", warning, "", "food")
	if ui.error_time > _error_time:
		var error := _entry("error")
		error.priority = Priority.ALERT
		_format(c, error, ui.error_text)
		error.color = Paint.CORAL
		error.icon = "warning"
		error.remaining = ui.error_time
	_error_time = ui.error_time
	if s.hearth:
		_guidance(c, combat)
	_layout(dt)


func _layout(dt: float) -> void:
	while rows.size() > MAX_ROWS:
		var oldest := 0
		for i in range(1, rows.size()):
			if rows[i].priority < rows[oldest].priority:
				oldest = i
		rows.remove_at(oldest)
	var y := 0
	for i in range(rows.size() - 1, -1, -1):
		var row := rows[i]
		y -= row.height()
		if row.target != y:
			row.start = row.y if row.target else y
			row.target = y
			row.moving = MOVE
		row.moving = maxf(0, row.moving - dt)
		row.y = lerpf(row.target, row.start, smoothstep(0, MOVE, row.moving))
		y -= 2


func draw(c: Paint, bottom: float) -> Rect2:
	var bounds := Rect2(RIGHT, bottom, 0, 0)
	var next_y := roundf(bottom)
	for i in range(rows.size() - 1, -1, -1):
		var row := rows[i]
		var fade := 0.16 if row.color == Paint.CORAL else FADE_IN
		var alpha := minf(1, minf(row.age / fade, row.remaining / FADE_OUT))
		var visitor := row.key == "visitor"
		var x := CONTENT_RIGHT
		var h := row.height()
		var y := minf(roundf(bottom + row.y), next_y - h)
		next_y = y - 2
		var middle := y + h / 2.0
		if not alpha:
			continue
		if visitor:
			x -= c.key_width("visitor") + Paint.HUD_GAP
		elif row.icon:
			x -= Paint.HUD_ICON_SLOT + Paint.HUD_GAP
		var accent_w := c.width(row.accent, FONT, c.pixel_font) + 7 if row.accent else 0.0
		var title_w := minf(TEXT_WIDTH - accent_w, c.width(row.title, FONT, c.pixel_font))
		var width := maxf(title_w + accent_w, minf(TEXT_WIDTH, c.width(row.detail, SMALL, c.pixel_font)))
		var left := x - width - Paint.HUD_GAP
		bounds = bounds.expand(Vector2(left, y)).expand(Vector2(RIGHT, y + h))
		var bg := Color(0.035, 0.03, 0.04, 0.48 * alpha)
		c.box(left, y, RIGHT - left, h, bg)
		c.gradient(Rect2(left - 40, y, 40, h), Color(bg, 0), bg, true)
		var top := middle - 9 if row.detail else middle
		var color := Paint.CREAM if row.accent else row.color
		c.text(row.title, x, top, FONT, Color(color, alpha), HORIZONTAL_ALIGNMENT_RIGHT, TEXT_WIDTH - accent_w, 2, c.pixel_font)
		if row.accent:
			c.text(row.accent, x - title_w - 7, top, FONT, Color(row.color, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 0, 2, c.pixel_font)
		if row.detail:
			var detail_color := Paint.CORAL if visitor and color == Paint.CORAL else Paint.CREAM
			c.text(row.detail, x, middle + 10, SMALL, Color(detail_color, alpha), HORIZONTAL_ALIGNMENT_RIGHT, TEXT_WIDTH, 2, c.pixel_font)
		if visitor:
			c.hint("visitor", "", x + Paint.HUD_GAP, middle)
			c.action_target(Rect2(left, y, RIGHT - left, h), "visitor")
		elif row.icon:
			c.icon(row.icon, CONTENT_RIGHT - Paint.HUD_ICON_SLOT * 0.5, middle, Paint.HUD_ICON_SIZE, Color(Color.WHITE, alpha))
	return bounds
