extends "res://sim/state.gd"

const REACH = 37
const COLOR = "#85dfec"
# The build radius plus the diagonal clearance of an occupied site.
const CLEARANCE = 294


static func _site(s: Dictionary) -> Dictionary:
	var accepts := func(x: float, y: float) -> bool:
		var clear := absf(x - s.altar.x) >= 48 or absf(y - s.altar.y) >= 48
		return clear and _length(s.hearth.x - x, s.hearth.y - y) > CLEARANCE \
			and not nearest({"x": x, "y": y}, s.buildings, 1)
	var toward := Vector2.ZERO
	if s.map.has("generator"):
		toward = Vector2.from_angle(random({"rng": s.seed ^ 62591}) * TAU)
	return landmark_site(s.map, s.hearth, accepts, 0, toward)


static func reveal(s: Dictionary) -> void:
	if not s.hearth or s.map.has("bell"):
		return
	var bell := _site(s)
	if not bell:
		return
	bell.merge({"kind": "bell", "status": "available"})
	s.map.bell = bell
	effect(s, "ring", bell, bell, COLOR, 1)
	announce(s, "A Rain Bell sounds in the woods", "bell", 4)


static func issue(s: Dictionary) -> String:
	var bell: Dictionary = s.map.get("bell", {})
	if not s.hearth or not bell or distance(s.hero, bell) > REACH:
		return "Approach the Rain Bell"
	if bell.status == "armed":
		return "The Rain Bell is armed"
	if bell.status == "spent":
		return "The Rain Bell is silent"
	if s.stock.relic < 1:
		return "Need 1 delivered relic"
	return ""


static func offer(s: Dictionary) -> String:
	var error := issue(s)
	if error:
		return error
	s.stock.relic -= 1
	var bell: Dictionary = s.map.bell
	bell.status = "armed"
	effect(s, "ring", bell, bell, COLOR, 1)
	announce(s, "The Rain Bell guards one life", "bell", 4)
	return ""


static func rescue(s: Dictionary, victim: Dictionary) -> void:
	if victim.hp > 0 or victim.kind not in PEOPLE:
		return
	var bell: Dictionary = s.map.get("bell", {})
	if bell.get("status") != "armed":
		return
	bell.status = "spent"
	victim.hp = victim.maxHp
	effect(s, "ring", victim, victim, COLOR, 1)
	announce(s, "The Rain Bell saved " + victim.name, "bell", 4)
