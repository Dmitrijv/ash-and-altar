extends RefCounted

const Tech = preload("res://sim/research.gd")
const VIEW = Rect2(0, 60, 1280, 520)
const SIZE = Vector2(244, 54)
const PITCH = 320
const ROW = 72
const MARGIN = 8
const FOCUS_RANGE = floori((VIEW.size.y - SIZE.y) / (2 * ROW))
const EXTENT = Vector2(5 * PITCH, 19 * ROW + 2 * MARGIN)
const COLORS = {
	"Harvest": Color("91df93"), "Labor": Color("55d6ca"), "Settlement": Color("f5bd68"),
	"Watch": Color("75baff"), "Warfare": Color("ff796d"), "Faith": Color("cda0ff"),
	"Survival": Color("9cdce7"), "Industry": Color("ffac72"),
}

# Roots sit together in the opening view. Aim at their children when entering a branch.
const NODES = {
	Tech.SUSTAINABLE_LIVING: {"column": 0, "row": 6, "aim": 1, "branch": "Harvest", "icon": 37},
	Tech.FARMING: {"column": 1, "row": 1, "branch": "Harvest", "icon": 30},
	Tech.GREEN_THUMB: {"column": 2, "row": 0, "branch": "Harvest", "icon": 38},
	Tech.SOWING: {"column": 2, "row": 1, "branch": "Harvest", "icon": 0},
	Tech.IRRIGATION: {"column": 3, "row": 0.5, "branch": "Harvest", "icon": 1},
	Tech.STEW: {"column": 3, "row": 1.5, "branch": "Harvest", "icon": 2},
	Tech.BOUNTY: {"column": 4, "row": 1, "branch": "Harvest", "icon": 3},
	Tech.FISHING: {"column": 1, "row": 2.5, "branch": "Harvest", "icon": 0, "fishing": true},
	Tech.BOATBUILDING: {"column": 2, "row": 2.5, "branch": "Harvest", "icon": 1, "fishing": true},
	Tech.STOREKEEPING: {"column": 1, "row": 3.5, "branch": "Harvest", "icon": 39},

	Tech.ORIGIN: {"column": 0, "row": 9},
	Tech.TALENT: {"column": 1, "row": 8},
	Tech.OATH: {"column": 1, "row": 9},
	Tech.LEGACY: {"column": 2, "row": 9},

	Tech.BOOTS: {"column": 1, "row": 5, "branch": "Labor", "icon": 4},
	Tech.TOOLS: {"column": 2, "row": 5, "branch": "Labor", "icon": 5},
	Tech.PACKS: {"column": 3, "row": 5, "branch": "Labor", "icon": 6},

	Tech.JOINERY: {"column": 2, "row": 7, "branch": "Settlement", "icon": 7},
	Tech.MASONRY: {"column": 3, "row": 7, "branch": "Settlement", "icon": 8},
	Tech.LANTERNS: {"column": 3, "row": 8, "branch": "Settlement", "icon": 9},
	Tech.REKINDLE: {"column": 4, "row": 7.5, "branch": "Settlement", "icon": 10},

	Tech.STRIDE: {"column": 1, "row": 10.5, "branch": "Survival", "icon": 22},
	Tech.REST: {"column": 1, "row": 11.5, "branch": "Survival", "icon": 23},
	Tech.FEATHER: {"column": 2, "row": 10.5, "branch": "Survival", "icon": 24},

	Tech.BEACONS: {"column": 2, "row": 12, "via": 12.5, "branch": "Watch", "icon": 11},
	Tech.HIGH_GROUND: {"column": 3, "row": 11, "branch": "Watch", "icon": 12},
	Tech.SHIELDS: {"column": 3, "row": 12, "branch": "Watch", "icon": 13},
	Tech.SENTINELS: {"column": 4, "row": 11.5, "branch": "Watch", "icon": 14},

	Tech.DRILL: {"column": 1, "row": 13.5, "branch": "Warfare", "icon": 15},
	Tech.STEEL: {"column": 2, "row": 13.5, "branch": "Warfare", "icon": 16},
	Tech.WAR_HORN: {"column": 3, "row": 13.5, "branch": "Warfare", "icon": 17},

	Tech.DEVOTION: {"column": 2, "row": 15.5, "via": 14.5, "branch": "Faith", "icon": 18},
	Tech.KINDNESS: {"column": 3, "row": 15, "branch": "Faith", "icon": 19},
	Tech.OFFERINGS: {"column": 3, "row": 16, "branch": "Faith", "icon": 20},
	Tech.VESPERS: {"column": 4, "row": 15.5, "branch": "Faith", "icon": 21},

	Tech.TOOLCRAFT: {"column": 0, "row": 12, "aim": 17, "branch": "Industry", "icon": 0, "industry": true},
	Tech.MILLING: {"column": 1, "row": 17, "branch": "Industry", "icon": 1, "industry": true},
	Tech.CARTWRIGHT: {"column": 2, "row": 17, "branch": "Industry", "icon": 3, "industry": true},
	Tech.QUARRYING: {"column": 1, "row": 18, "branch": "Industry", "icon": 2, "industry": true},
}

# The painted sheet has uneven cells. Inset each crop to prevent bleeding.
const ICON_X = [0, 206, 406, 594, 779, 969, 1158, 1354]
const ICON_Y = [0, 204, 402, 592, 778, 963, 1161]
const HERO_ICONS = {"ember": 25, "warden": 29, "cantor": 33}

var offset := Vector2.ZERO
var target := Vector2.ZERO
var _start := Vector2.ZERO
var _elapsed := 0.0


static func icon(hero: String, id: int) -> Rect2:
	var cell: int = NODES[id].get("icon", HERO_ICONS[hero] + id)
	if NODES[id].has("fishing") or NODES[id].has("industry"):
		return Rect2(cell * 128, 0, 128, 128)
	var x := cell % 7
	var y := floori(cell / 7.0)
	var start := Vector2(ICON_X[x], ICON_Y[y])
	return Rect2(start, Vector2(ICON_X[x + 1], ICON_Y[y + 1]) - start).grow(-5)


static func row_y(row: float) -> float:
	return MARGIN + (row + 0.5) * ROW


static func bounds(id: int) -> Rect2:
	var node: Dictionary = NODES[id]
	var center := Vector2((node.column + 0.5) * PITCH, row_y(node.row))
	return Rect2(center - SIZE / 2, SIZE)


func screen_rect(id: int) -> Rect2:
	var rect := bounds(id)
	rect.position += VIEW.position - offset.round()
	return rect


func follow(id: int, immediate := false) -> void:
	var node: Dictionary = NODES[id]
	# Keep a column of context on each side without shifting on every step.
	var left: float = (node.column - 1) * PITCH
	var right: float = (node.column + 2) * PITCH
	var x := clampf(0 if immediate else target.x, right - VIEW.size.x, left)
	var center := clampf(node.get("aim", node.row), node.row - FOCUS_RANGE, node.row + FOCUS_RANGE)
	var y := row_y(center) - VIEW.size.y / 2
	_move_to(Vector2(x, y), immediate)


func pan(delta: Vector2, drag := false) -> void:
	_move_to((offset if drag else target) + delta, drag)


func _move_to(point: Vector2, immediate: bool) -> void:
	var next := point.clamp(Vector2.ZERO, EXTENT - VIEW.size)
	if immediate:
		target = next
		offset = target
	elif next != target:
		_start = offset
		target = next
		_elapsed = 0.0


func advance(dt: float) -> void:
	if offset == target:
		return
	_elapsed += dt
	offset = _start.lerp(target, smoothstep(0.0, 0.22, _elapsed))


static func neighbor(rows: Array, index: int, direction: Vector2) -> int:
	var id: int = rows[index].tech
	var origin: Dictionary = NODES[id]
	var best := index
	var distance := INF
	var linked := false
	for i in rows.size():
		var other: int = rows[i].tech
		var node: Dictionary = NODES[other]
		var dx: int = node.column - origin.column
		var dy: float = node.row - origin.row
		if direction.y:
			if dx == 0 and dy * direction.y > 0 and absf(dy) < distance:
				best = i
				distance = absf(dy)
			continue
		if dx * direction.x <= 0:
			continue
		# Follow prerequisites across skipped columns. At a dead end, allow moving to a nearby row.
		var related: bool = other in Tech.NODES[id].needs or id in Tech.NODES[other].needs
		if linked and not related:
			continue
		var score := absf(node.row - origin.get("aim", origin.row)) * ROW + absi(dx) * PITCH
		if score < distance or (related and not linked):
			best = i
			distance = score
			linked = related
	return best
