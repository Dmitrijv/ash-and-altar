extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Feed = preload("res://ui/feed.gd")
const SKY = preload("res://art/sky-clock.png")
const SKY_FRAME := Vector2(120, 30)
const HALF_TURN := 128
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const SIDE_SCALE := 0.825
const MID := Vector2(640, 360)
const STOCK := ["wood", "stone", "food", "relic", "cart"]
const EDGE := Paint.EDGE_PADDING
const BAR_HEIGHT := 48
const GATHER_BAR_DELAY := 0.15
const HOTBAR_GAP := 2
const SKILL_WIDTH := 58
const SKILL_PITCH := SKILL_WIDTH + HOTBAR_GAP
const SKILL_HEIGHT := 72
const HOTBAR_WIDTH := 4 * SKILL_PITCH + HOTBAR_GAP
const HOTBAR_X := 640 - HOTBAR_WIDTH / 2
const HOTBAR_BOTTOM := Paint.BOTTOM_EDGE
const SKILL_Y := HOTBAR_BOTTOM - SKILL_HEIGHT
const HEALTH_HEIGHT := 18
const HEALTH_Y := SKILL_Y - HEALTH_HEIGHT - 2 * HOTBAR_GAP
const HOTBAR_RECT := Rect2(HOTBAR_X, HEALTH_Y, HOTBAR_WIDTH, HOTBAR_BOTTOM - HEALTH_Y)
const ICON_PITCH := Paint.HUD_ICON_SIZE + EDGE
const POPULATION_RECT := Rect2(EDGE, HOTBAR_BOTTOM - 44, 244, 44)
const CLOCK_WIDTH := int(SKY_FRAME.x) * 2 + 2 * EDGE
const CLOCK_RECT := Rect2(Paint.RIGHT_EDGE - CLOCK_WIDTH, HEALTH_Y, CLOCK_WIDTH, HOTBAR_RECT.size.y)

var _cooldown := Vector4.ZERO
var _substep := 0.0
var _ready_flash := Vector4.ZERO
var _charge: float
var _ultimate_ready_time := 0.0


func _init(charge := 0) -> void:
	_charge = charge


func update(h: Dictionary, dt: float, substep: float) -> void:
	_substep = substep
	var cooldown := Vector4(h.dodge, h.skillOne, h.skillTwo, h.power)
	for i in 4:
		_ready_flash[i] = 1.0 if _cooldown[i] > 0 and not cooldown[i] else maxf(0, _ready_flash[i] - dt * 4)
	_cooldown = cooldown

	# Fade in faster for simultaneous kills and clear immediately on cast.
	var rate := maxf(1.0, h.charge - _charge) / 0.16
	_charge = minf(h.charge, _charge + rate * dt)
	var ready: bool = h.charge >= Rules.ULTIMATE_KILLS and not h.has("ultimate")
	_ultimate_ready_time = _ultimate_ready_time + dt if ready else 0.0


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
	return items


static func workforce(s: Dictionary) -> Dictionary:
	var working: int = s.people.filter(func(p): return p.kind == "settler" and p.job).size()
	var beds := "%d/%d" % [Rules.occupied_beds(s), Rules.capacity(s)]
	return {"idle": str(Rules.idle(s).size()), "working": str(working), "beds": beds}


static func bed_summary(s: Dictionary) -> String:
	var guests := Rules.guest_beds(s)
	return "%d settlers  ·  %d guests  ·  %d/%d beds" % [s.people.size(), guests, Rules.occupied_beds(s), Rules.capacity(s)]


static func _crossing(c: Paint, s: Dictionary) -> void:
	if not s.has("beacon") or s.endless:
		return
	var pending: Dictionary = s.beacon.pending
	var decision: bool = s.day == Rules.NIGHTS and Rules.beacon_action(s) == "prepare"
	if not pending and not decision and not Rules.crossing_tonight(s) and not Rules.Cart.outbound(s):
		return

	var title := Rules.beacon_objective(s)
	if Rules.crossing_tonight(s):
		title += "   ·   Hearth %d/%d" % [ceili(s.hearth.hp), s.hearth.maxHp]
	var width := mini(660, ceili(c.width(title, Paint.BODY, c.pixel_font)) + 36)
	var left := 640 - (width >> 1)
	c.frame(left, EDGE, width, BAR_HEIGHT)
	c.text(title, 640, EDGE + 24, Paint.BODY, Paint.GOLD, CENTER, width - 32, 0, c.pixel_font)
	var progress: float = pending.progress / Rules.RESCUE_SECONDS if pending else s.beacon.boarding / Rules.BOARD_SECONDS
	if progress > 0:
		c.box(left, EDGE + BAR_HEIGHT - 3, roundf(width * progress), 3, Paint.MINT)


static func food_trend(c: Paint, s: Dictionary) -> Dictionary:
	if not c.ui.options.showNetFood:
		return {}

	var balance := Rules.food_balance(s)
	return {
		"text": "(%s%s)" % ["+" if balance > 0 else "", String.num(balance).trim_suffix(".0")],
		"color": Paint.MINT if balance > 0 else Paint.CORAL if balance < 0 else Paint.MUTED
	}


static func inventory(c: Paint, s: Dictionary) -> void:
	var values := {}
	for kind: String in STOCK:
		values[kind] = str(floori(s.stock[kind]))
	values.merge(workforce(s))
	var trend := food_trend(c, s)
	var width := 8.0
	for value: String in values.values():
		width += Paint.HUD_ICON_SLOT + 8 + c.width(value, Paint.BODY) + 16
	if trend:
		width += 8 + c.width(trend.text, Paint.SMALL)
	var left := roundf(640 - width / 2)
	c.frame(left, EDGE, width, BAR_HEIGHT)
	var x := left + 12
	var middle := EDGE + BAR_HEIGHT / 2
	for kind: String in values:
		if kind == "idle":
			c.box(x - 8, EDGE + 12, 1, BAR_HEIGHT - 24, Paint.LINE)
		c.icon(kind, x + Paint.HUD_ICON_SLOT * 0.5, middle)
		x += Paint.HUD_ICON_SLOT + 8
		var color := Paint.CORAL if kind == "food" and s.stock.food < s.people.size() else Paint.CREAM
		c.text(values[kind], x, middle, Paint.BODY, color)
		x += c.width(values[kind], Paint.BODY) + 16
		if kind == "food" and trend:
			c.text(trend.text, x - 8, middle, Paint.SMALL, trend.color)
			x += 8 + c.width(trend.text, Paint.SMALL)


static func population(c: Paint, s: Dictionary) -> void:
	var values := workforce(s)
	var x := POPULATION_RECT.position.x
	var y := POPULATION_RECT.get_center().y
	c.frame(x, POPULATION_RECT.position.y, POPULATION_RECT.size.x, POPULATION_RECT.size.y)
	for kind: String in Paint.WORKFORCE_ICONS:
		var width := POPULATION_RECT.end.x - x if kind == "beds" else 70.0
		if kind != "idle":
			c.box(x, y - 12, 1, 24, Paint.LINE)
		c.icon(kind, x + 23, y)
		var full := kind == "beds" and Rules.free_beds(s) <= 0
		c.text(values[kind], x + 44, y, Paint.BODY, Paint.GOLD if full else Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, width - 49, 0, c.pixel_font)
		x += width
	if s.hearth and not c.ui.panel:
		c.action_target(POPULATION_RECT, "council")
	if c.ui.options.showFps:
		c.text("%d FPS" % Engine.get_frames_per_second(), EDGE, EDGE + 10, Paint.SMALL, Paint.MINT, HORIZONTAL_ALIGNMENT_LEFT, 0, 2, c.pixel_font)


static func resources(c: Paint, s: Dictionary) -> Rect2:
	const FONT := 26
	const SHADE := Color(Paint.INK, 0.72)
	var items := side_items(s)
	if not items:
		return Rect2()
	var count_width := 0.0
	for value: String in items.values():
		count_width = maxf(count_width, c.width(value, FONT, c.pixel_font))
	var height := items.size() * ICON_PITCH + EDGE
	var bounds := Rect2(EDGE, POPULATION_RECT.position.y - EDGE - height, ICON_PITCH + count_width + 2 * EDGE, height)
	c.draw_rect(bounds, SHADE)
	var x := bounds.position.x + EDGE
	var middle := bounds.position.y + EDGE + Paint.HUD_ICON_SIZE / 2
	for kind: String in items:
		c.icon(kind, x + Paint.HUD_ICON_SIZE / 2, middle)
		var low: bool = kind == "food" and s.stock.food < s.people.size()
		c.text(items[kind], x + ICON_PITCH + count_width / 2, middle, FONT, Paint.CORAL if low else Paint.CREAM, CENTER, 0, 2, c.pixel_font)
		var trend := food_trend(c, s) if kind == "food" else {}
		if trend:
			var w := c.width(trend.text, Paint.SMALL, c.pixel_font) + EDGE
			c.box(bounds.end.x, middle - Paint.HUD_ROW_HEIGHT / 2, w, Paint.HUD_ROW_HEIGHT, SHADE)
			c.text(trend.text, bounds.end.x, middle, Paint.SMALL, trend.color, HORIZONTAL_ALIGNMENT_LEFT, 0, 2, c.pixel_font)
			bounds.size.x += w
		middle += ICON_PITCH
	return bounds


func _ultimate_border(c: Paint, face: Rect2) -> void:
	const TRAIL := 16
	var fade := smoothstep(0.0, 0.4, _ultimate_ready_time)
	var edge := face.grow(-1)
	c.draw_rect(edge, Paint.SURFACE.lerp(Paint.GOLD, 0.28 * fade), false, 2)

	# Mirror the top and right edges to keep the two trails opposite each other.
	var width := int(edge.size.x)
	var half_perimeter := width + int(edge.size.y)
	var phase := c.time * 40
	var head := floori(phase)
	for i in TRAIL:
		var distance := posmod(head - i * 2, half_perimeter)
		var offset := Vector2(mini(distance, width), maxi(distance - width, 0))
		var age := i + (phase - head) * 0.5
		var strength := minf(age / 2.0, (TRAIL - age) / (TRAIL - 2))
		var color := Color(Paint.GOLD, 0.85 * strength * fade)
		c.draw_rect(Rect2(face.position + offset, Vector2(2, 2)), color)
		c.draw_rect(Rect2(face.position + edge.size - offset, Vector2(2, 2)), color)


func _cooldown_bar(c: Paint, rect: Rect2, remaining: float, duration: float) -> void:
	var fill := rect.size.x * (1.0 - clampf((remaining - _substep) / duration, 0, 1))
	rect.size.x = floorf(fill)
	c.draw_rect(rect, Paint.MUTED)
	rect.position.x += rect.size.x
	rect.size.x = 1
	c.draw_rect(rect, Color(Paint.MUTED, fill - floorf(fill)))


func _skill(c: Paint, slot: int, icon: String, action: String, cooldown: float, duration: float, flash: float) -> void:
	var locked: bool = not c.ui.game.hearth
	var x := HOTBAR_X + HOTBAR_GAP + slot * SKILL_PITCH
	var center := x + SKILL_WIDTH / 2
	var y := SKILL_Y
	var face := Rect2(x, y, SKILL_WIDTH, 42)
	c.draw_rect(face, Paint.SURFACE)
	var opacity := 0.35 if locked or cooldown > 0 else 1.0
	if action == "ultimate" and not locked:
		opacity = lerpf(0.25, 1.0, _charge / Rules.ULTIMATE_KILLS)
		if _ultimate_ready_time > 0:
			_ultimate_border(c, face)
	c.icon(icon, center, y + 21, Paint.HOTBAR_ICON_SIZE, Color(Color.WHITE, opacity))
	if locked:
		c.box(center - 4, y + 56, 8, 2, Paint.LINE)
		return
	if cooldown > 0:
		c.box(x, y + 39, SKILL_WIDTH, 3, Paint.LINE)
		_cooldown_bar(c, Rect2(x, y + 39, SKILL_WIDTH, 3), cooldown, duration)
		c.text(str(ceili(cooldown)), center, y + 21, Paint.LABEL, Paint.CREAM, CENTER, 0, 3)
	if flash > 0:
		c.draw_rect(face, Color(Paint.GOLD, flash * 0.4))
	if c.ui.pad:
		c.skill_hint(action, center, y + 57)
	else:
		c.text(c.key_name(action), center, y + 57, Paint.SMALL, Paint.CREAM, CENTER)
	c.action_target(Rect2(x - HOTBAR_GAP / 2, y, SKILL_PITCH, SKILL_HEIGHT), action)


func hero(c: Paint, s: Dictionary) -> void:
	var h: Dictionary = s.hero
	var width := HOTBAR_WIDTH - 2 * HOTBAR_GAP
	var fill := roundf(width * clampf(float(h.hp) / h.maxHp, 0, 1))
	c.draw_rect(HOTBAR_RECT, Paint.INK)
	c.box(HOTBAR_X + HOTBAR_GAP, HEALTH_Y + HOTBAR_GAP, width, HEALTH_HEIGHT, Color("361b1f"))
	c.box(HOTBAR_X + HOTBAR_GAP, HEALTH_Y + HOTBAR_GAP, fill, HEALTH_HEIGHT, Color("c64339"))
	c.text(str(ceili(h.hp)), 640, HEALTH_Y + 11, 23, Paint.CREAM, CENTER, 0, 2, c.pixel_font)
	if c.ui.rally_time:
		var progress := c.ui.rally_time / c.ui.RALLY_HOLD
		c.box(HOTBAR_X + HOTBAR_GAP, SKILL_Y - HOTBAR_GAP, width * progress, HOTBAR_GAP, Paint.GOLD)
	var skills: Array = Rules.hero_data(s).skills
	var icons: Array = Paint.SKILL_ICONS[h.kind]
	_skill(c, 0, icons[0], "skill_one", h.skillOne, skills[0].cooldown, _ready_flash.y)
	_skill(c, 1, icons[1], "skill_two", h.skillTwo, skills[1].cooldown, _ready_flash.z)
	_skill(c, 2, icons[2], "power", h.power, skills[2].cooldown, _ready_flash.w)
	_skill(c, 3, icons[3], "ultimate", 0, 0, 0)


static func sky_frame(seconds: float) -> float:
	# Each half-turn takes a different amount of colony time.
	if seconds < Rules.DUSK:
		return HALF_TURN * seconds / Rules.DUSK
	if seconds >= Rules.CYCLE:
		return 0.0
	return HALF_TURN * (1.0 + inverse_lerp(Rules.DUSK, Rules.CYCLE, seconds))


static func _sky_tile(frame: int) -> Rect2:
	return Rect2(Vector2(frame % 16, frame / 16) * SKY_FRAME, SKY_FRAME)


static func clock(c: Paint, s: Dictionary, substep := 0.0) -> Rect2:
	var dark := Rules.night(s)
	var left := ceili((Rules.CYCLE if dark else Rules.DUSK) - s.clock)
	var until := "Dawn" if dark else "Dusk"
	var label := "%s %d" % ["Night" if dark else "Day", s.day]
	var countdown := "%s %d:%02d" % [until, floori(left / 60.0), left % 60] if s.hearth else "Morning"

	var x := CLOCK_RECT.position.x
	var y := CLOCK_RECT.position.y
	var w := CLOCK_RECT.size.x
	c.frame(x, y, w, CLOCK_RECT.size.y)

	var phase := sky_frame(s.clock + substep) if s.hearth else 0.0
	var frame := floori(phase)
	var sky := Rect2(CLOCK_RECT.position + Vector2.ONE * EDGE, SKY_FRAME * 2)
	c.draw_texture_rect_region(SKY, sky, _sky_tile(frame))
	c.draw_texture_rect_region(SKY, sky, _sky_tile((frame + 1) % (2 * HALF_TURN)), Color(1, 1, 1, phase - frame))

	var middle := (sky.end.y + CLOCK_RECT.end.y) / 2
	c.text(label, sky.position.x, middle, Paint.SMALL, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0, 0, c.pixel_font)
	var tint := Paint.CORAL if left <= 10 else Color("acd9ff") if dark else Paint.GOLD
	c.text(countdown, sky.end.x, middle, Paint.SMALL, tint, HORIZONTAL_ALIGNMENT_RIGHT, 0, 0, c.pixel_font)
	if c.ui.speed == 2:
		c.box(sky.end.x - 30, sky.position.y, 30, 20, Color(Paint.INK, 0.88))
		c.text("2x", sky.end.x - 15, sky.position.y + 10, 20, Paint.GOLD, CENTER, 0, 0, c.pixel_font)
	if not c.ui.panel:
		c.action_target(CLOCK_RECT, "speed")

	if not s.hearth or not s.hearth.has("research"):
		return CLOCK_RECT
	return CLOCK_RECT.merge(_research(c, s, substep))


static func _research(c: Paint, s: Dictionary, substep: float) -> Rect2:
	const ICON := 40
	const HEIGHT := ICON + 2 * EDGE
	var project: Dictionary = s.hearth.research
	var rect := Rect2(CLOCK_RECT.position - Vector2(0, HEIGHT + EDGE), Vector2(CLOCK_WIDTH, HEIGHT))
	c.gradient(rect, Color(Paint.INK, 0.88), Color(Paint.INK, 0.64), true)
	var picture := Rect2(rect.position + Vector2.ONE * EDGE, Vector2.ONE * ICON)
	c.gradient(picture.grow(1), Color(Paint.GOLD, 0.8), Color(Paint.GOLD, 0.25))
	c.research_icon(project.id, picture)

	var left := picture.end.x + 8
	var right := rect.end.x - 8
	var middle := rect.position.y + 16
	var timer := "%ds" % ceili(project.remaining)
	var available := right - left - 8 - c.width(timer, Paint.SMALL, c.pixel_font)
	c.text(Rules.tech_data(s, project.id).name, left, middle, Paint.BODY, Paint.GOLD, HORIZONTAL_ALIGNMENT_LEFT, available, 2, c.pixel_font)
	c.text(timer, right, middle, Paint.SMALL, Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 0, 2, c.pixel_font)

	var track := Rect2(left, rect.end.y - 15, right - left, 6)
	c.draw_rect(track.grow(1), Paint.INK)
	c.draw_rect(track, Paint.LINE)
	var fraction: float = 1.0 - maxf(0, project.remaining - substep) / Rules.Tech.NODES[project.id].seconds
	var fill := track
	fill.size.x = roundf(track.size.x * fraction)
	if fill.size.x > 0:
		c.gradient(fill, Color("b35028"), Paint.GOLD, true)
		c.box(left, fill.position.y, fill.size.x, 1, Color(Paint.CREAM, 0.45))
		c.box(left, fill.end.y - 1, fill.size.x, 1, Color(Paint.FOCUS, 0.5))
	var tip := Vector2(fill.end.x, track.get_center().y)
	c.diamond(tip.x, tip.y, 6, Color(Paint.INK, 0.8))
	c.diamond(tip.x, tip.y, 5, Paint.GOLD)
	c.diamond(tip.x, tip.y, 3, Paint.CREAM)
	return rect


static func placement(c: Paint, s: Dictionary) -> void:
	var kind: String = c.ui.cursor.kind
	var repeat: bool = kind in Rules.FORTIFICATIONS
	var issue := c.ui.error_text if c.ui.error_time else Rules.site_error(s, c.ui.cursor, kind, c.ui.storage_plan)
	var label: String = Rules.PLANTS[kind].name if kind in Rules.PLANTS else Rules.BUILDINGS[kind].name
	if not c.ui.error_time:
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
			label += "  ·  Up to %d tiles past the green line  ·  Gold shows new ground" % (Rules.CAMPFIRE_MARGIN / Rules.TILE)
		elif kind == "storage":
			label += "  ·  Gather within %d tiles  ·  Escort carts on long routes" % (Rules.Depot.RADIUS / Rules.TILE)
		elif kind == "rune_tower":
			label += "  ·  Night sight  %d  ·  Spell range  %d" % [Rules.sight_radius(s, c.ui.cursor), Rules.post_radius(s, "priest", kind)]
		elif kind in Rules.ARCHER_TOWERS or kind == "hunting_hut":
			if kind in Rules.ARCHER_TOWERS:
				label += "  ·  Night sight  %d  ·  Bow range  %d" % [Rules.sight_radius(s, c.ui.cursor), Rules.post_radius(s, "archer")]
			else:
				label += "  ·  Hunting radius  %d" % Rules.Hunting.hut_radius(s)
			var count := Rules.prey_in_range(s, c.ui.cursor).size()
			label += "  ·  %d prey in range" % count
		elif kind == "ashroot" and not issue:
			label += "  ·  Lures magma crabs" if Rules.Crab.shore(s.map, c.ui.cursor) else "  ·  Beyond the crabs' reach"
		elif kind == "forge" and Rules.is_ashlands(s.map):
			if Rules.magma_forge(s.map, c.ui.cursor):
				label += "  ·  Magma  ·  Tools and carts +%d%%" % Rules.MAGMA_BONUS
			else:
				label += "  ·  Place beside magma for faster tools and carts"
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

	var message := issue if issue else label
	var width := clampf(ceilf(c.width(message, Paint.BODY, c.pixel_font)) + 32, 416, 2 * (CLOCK_RECT.position.x - MID.x - EDGE))
	var y := Paint.BOTTOM_EDGE - 80
	c.frame(640 - width / 2, y, width, 80)
	c.text(message, 640, y + 20, Paint.BODY, Paint.CORAL if issue else Paint.CREAM, CENTER, width - 32, 0, c.pixel_font)
	var cancel := "Done" if repeat else "Cancel"
	if c.ui.cursor.has("mouse_camera"):
		c.text("Left-click to place    ·    Right-click to " + ("finish" if repeat else "cancel"), 640, y + 54, Paint.SMALL, Paint.MUTED, CENTER)
	else:
		var hints := c.hint_width("move", "Move site") + c.hint_width("accept", "Place") + c.hint_width("back", cancel)
		var x := c.hint("move", "Move site", 640 - hints / 2 - 24, y + 54)
		x = c.hint("accept", "Place", x + 24, y + 54)
		c.hint("back", cancel, x + 24, y + 54)


func mouse_menu(c: Paint, s: Dictionary, dodge_flash: float) -> void:
	var mouse := c.ui.pointer_pos
	if not Rect2(0, 616, HOTBAR_X, 104).has_point(mouse):
		return
	var actions := {"map": "Map"}
	if s.hearth:
		actions = {"build": "Build", "council": "Council", "map": "Map"}
		if Rules.troop_counts(s).total:
			actions.rally = "Restore" if s.rallyAll else "Send home" if s.rally else "Rally"
	actions.dodge = "Dodge"
	actions.pause = "Pause"
	var left := POPULATION_RECT.end.x + EDGE
	var pitch := (HOTBAR_X - left) / 3.0
	var height := POPULATION_RECT.size.y
	var row_pitch := height + EDGE
	var top := POPULATION_RECT.position.y - (row_pitch if actions.size() > 3 else 0.0)
	var i := 0
	for action: String in actions:
		var column := i % 3
		var x := left + roundf(column * pitch)
		var w := left + roundf((column + 1) * pitch) - EDGE - x
		var y := top + (i / 3) * row_pitch
		var rect := Rect2(x, y, w, height)
		var active := rect.has_point(mouse)
		c.frame(x, y, w, height, active, Paint.FOCUS if active else Paint.INK)
		c.text(actions[action], x + w / 2, y + height / 2, Paint.SMALL, Paint.GOLD if active else Paint.CREAM, CENTER, w - 2 * EDGE, 0, c.pixel_font)
		if action == "dodge":
			if s.hero.dodge > 0:
				_cooldown_bar(c, Rect2(x, rect.end.y - 2, w, 2), s.hero.dodge, Rules.dodge_cooldown(s))
			elif dodge_flash > 0:
				c.draw_rect(rect, Color(Paint.GOLD, dodge_flash * 0.4))
		c.action_target(rect, action)
		i += 1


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


static func _indicators(c: Paint, enemies: Array, sides: Array[Rect2], prompt: Rect2) -> void:
	# Keep markers aligned with world positions while reserving space in HUD pixels.
	var zoom := c.ui.world_scale()
	var to_hud := c.layout.affine_inverse()
	var bounds := to_hud * Rect2(Vector2.ZERO, MID * 2)
	var safe := bounds.grow_individual(-40, -136, -40, -88)
	var panels: Array[Rect2] = [to_hud * sides[0], to_hud * sides[1]]
	var arrows: Array[Vector2] = []
	for target: Dictionary in enemies:
		var point := (Vector2(target.x, target.y) - c.ui.camera) * zoom
		var screen := to_hud * point
		var side := panels[0 if screen.x < MID.x else 1]
		var hidden := HOTBAR_RECT.grow(12).has_point(point) or (prompt.has_area() and prompt.grow(12).has_point(point))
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
		c.text("%d/%d" % [count, limit], roof.x, roof.y, 20, color, CENTER, 40, 2)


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
			c.text(label, center.x, top + HEIGHT + 7, 20, color, CENTER, width, 2)


static func threats(scene: Dictionary) -> Array:
	if not scene.hearth:
		return []
	if Rules.night(scene):
		return scene.enemies
	# Daylight reveals the whole map. Only mark raiders within friendly sight.
	return Rules.sighted_enemies(scene, true)


static func _interaction(c: Paint, s: Dictionary) -> Rect2:
	var y := HEALTH_Y - 28
	if not s.hearth and not c.ui.context.has("target"):
		var issue := Rules.site_error(s, {"x": Rules.center(s.hero.x), "y": Rules.center(s.hero.y)})
		if issue:
			c.notice(issue, y, Paint.CORAL)
			return Rect2()
	if not c.ui.context:
		return Rect2()
	var label: String = c.ui.context.label
	var w := c.hint_width("accept", label) + 24
	var x := roundf(640 - w / 2)
	var bounds := Rect2(x, y - 20, w, 40)
	c.frame(x, y - 20, w, 40)
	c.hint("accept", label, x + 12, y)
	if c.ui.gather_time > GATHER_BAR_DELAY and is_same(c.ui.gather_target, c.ui.context.get("target")):
		var progress := inverse_lerp(GATHER_BAR_DELAY, c.ui.GATHER_HOLD, c.ui.gather_time)
		c.box(x, y + 17, roundf(w * progress), 3, Paint.GOLD)
	c.action_target(bounds, "accept")
	return bounds


func draw(c: Paint, enemies: Array, feed: Feed) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game

	# Apply the camera after rounding bars and labels to display pixels.
	var offset := Paint.Sprites.sampling_offset(Paint.Sprites.pixel_scale(c))
	c.draw_set_transform(offset - ui.camera * ui.world_scale())
	construction(c, s)
	troop_limits(c, s)

	c.scale_around(Vector2.ZERO, 1)
	population(c, s)
	var left := resources(c, s)
	var right := clock(c, s, _substep)
	_crossing(c, s)
	if ui.panel == "place":
		placement(c, s)
		return

	var events := feed.draw(c, right.position.y - EDGE)
	var sides: Array[Rect2] = [left, right.merge(events)]
	mouse_menu(c, s, _ready_flash.x)
	hero(c, s)
	var prompt := _interaction(c, s)
	if s.hearth and enemies:
		c.scale_around(MID, SIDE_SCALE)
		_indicators(c, enemies, sides, prompt)
