extends RefCounted

const Tech = preload("res://sim/research.gd")
const SIZE = Vector2(192, 42)
const PITCH = 256
const COLORS = {
	"Harvest": Color("91df93"), "Labor": Color("55d6ca"), "Settlement": Color("f5bd68"),
	"Watch": Color("75baff"), "Warfare": Color("ff796d"), "Faith": Color("cda0ff"),
	"Survival": Color("9cdce7"), "Industry": Color("ffac72"),
}

# A column and a center line locate each item. A long link can pass through a gap at via_y.
const NODES = {
	Tech.ORIGIN: {"column": 0, "y": 320},
	Tech.TALENT: {"column": 1, "y": 244},
	Tech.OATH: {"column": 1, "y": 294},
	Tech.LEGACY: {"column": 2, "y": 294},

	Tech.SUSTAINABLE_LIVING: {"column": 0, "y": 118, "branch": "Harvest", "icon": 38},
	Tech.FARMING: {"column": 1, "y": 94, "branch": "Harvest", "icon": 30},
	Tech.FISHING: {"column": 1, "y": 144, "branch": "Harvest", "icon": 0, "fishing": true},
	Tech.BOATBUILDING: {"column": 2, "y": 144, "branch": "Harvest", "icon": 1, "fishing": true},
	Tech.STOREKEEPING: {"column": 4, "y": 169, "via_y": 169, "branch": "Harvest", "icon": 39},
	Tech.SOWING: {"column": 2, "y": 94, "branch": "Harvest", "icon": 0},
	Tech.IRRIGATION: {"column": 3, "y": 94, "branch": "Harvest", "icon": 1},
	Tech.STEW: {"column": 3, "y": 144, "branch": "Harvest", "icon": 2},
	Tech.BOUNTY: {"column": 4, "y": 119, "branch": "Harvest", "icon": 3},

	Tech.BOOTS: {"column": 1, "y": 194, "branch": "Labor", "icon": 4},
	Tech.TOOLS: {"column": 2, "y": 194, "branch": "Labor", "icon": 5},
	Tech.PACKS: {"column": 4, "y": 219, "branch": "Labor", "icon": 6},

	Tech.JOINERY: {"column": 2, "y": 244, "via_y": 219, "branch": "Settlement", "icon": 7},
	Tech.MASONRY: {"column": 3, "y": 244, "branch": "Settlement", "icon": 8},
	Tech.LANTERNS: {"column": 3, "y": 294, "branch": "Settlement", "icon": 9},
	Tech.REKINDLE: {"column": 4, "y": 269, "branch": "Settlement", "icon": 10},

	Tech.BEACONS: {"column": 2, "y": 396, "via_y": 429, "branch": "Watch", "icon": 11},
	Tech.HIGH_GROUND: {"column": 3, "y": 346, "branch": "Watch", "icon": 12},
	Tech.SHIELDS: {"column": 3, "y": 396, "branch": "Watch", "icon": 13},
	Tech.SENTINELS: {"column": 4, "y": 371, "branch": "Watch", "icon": 14},

	Tech.DRILL: {"column": 1, "y": 453, "branch": "Warfare", "icon": 15},
	Tech.STEEL: {"column": 2, "y": 453, "branch": "Warfare", "icon": 16},
	Tech.WAR_HORN: {"column": 4, "y": 453, "branch": "Warfare", "icon": 17},

	Tech.DEVOTION: {"column": 2, "y": 521, "via_y": 479, "branch": "Faith", "icon": 18},
	Tech.KINDNESS: {"column": 3, "y": 496, "branch": "Faith", "icon": 19},
	Tech.OFFERINGS: {"column": 3, "y": 546, "branch": "Faith", "icon": 20},
	Tech.VESPERS: {"column": 4, "y": 521, "branch": "Faith", "icon": 21},

	Tech.STRIDE: {"column": 1, "y": 346, "branch": "Survival", "icon": 22},
	Tech.REST: {"column": 1, "y": 396, "branch": "Survival", "icon": 23},
	Tech.FEATHER: {"column": 2, "y": 346, "branch": "Survival", "icon": 24},

	Tech.TOOLCRAFT: {"column": 0, "y": 530, "branch": "Industry", "icon": 0, "industry": true},
	Tech.MILLING: {"column": 1, "y": 505, "branch": "Industry", "icon": 1, "industry": true},
	Tech.QUARRYING: {"column": 1, "y": 555, "branch": "Industry", "icon": 2, "industry": true},
}

# The painted sheet has slightly uneven cell sizes. Inset each crop to avoid bleeding at 32px.
const ICON_X = [0, 206, 406, 594, 779, 969, 1158, 1354]
const ICON_Y = [0, 204, 402, 592, 778, 963, 1161]
const HERO_ICONS = {"ember": 25, "warden": 29, "cantor": 33}


static func icon(hero: String, id: int) -> Rect2:
	var cell: int = NODES[id].get("icon", HERO_ICONS[hero] + id)
	if NODES[id].has("fishing") or NODES[id].has("industry"):
		return Rect2(cell * 128, 0, 128, 128)
	var x := cell % 7
	var y := floori(cell / 7.0)
	var start := Vector2(ICON_X[x], ICON_Y[y])
	return Rect2(start, Vector2(ICON_X[x + 1], ICON_Y[y + 1]) - start).grow(-5)


static func bounds(id: int) -> Rect2:
	var node: Dictionary = NODES[id]
	var center := Vector2((node.column + 0.5) * PITCH, node.y)
	return Rect2(center - SIZE / 2, SIZE)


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
		var dy: int = node.y - origin.y
		if direction.y:
			if dx == 0 and dy * direction.y > 0 and absi(dy) < distance:
				best = i
				distance = absi(dy)
			continue
		if dx * direction.x <= 0:
			continue
		# Follow prerequisites across skipped columns. At a dead end, allow moving to a nearby row.
		var related: bool = other in Tech.NODES[id].needs or id in Tech.NODES[other].needs
		if linked and not related:
			continue
		var score := absi(dy) + absi(dx) * PITCH
		if score < distance or (related and not linked):
			best = i
			distance = score
			linked = related
	return best
