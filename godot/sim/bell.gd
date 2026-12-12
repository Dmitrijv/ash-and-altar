extends "res://sim/state.gd"

const REACH = 37
const COLOR = "#85dfec"
# The build radius plus the diagonal clearance of an occupied site.
const CLEARANCE = 294


static func _site(s: Dictionary) -> Dictionary:
	var map: Dictionary = s.map
	var cols: int = map.cols
	var occupied := {}
	for node in map.nodes:
		occupied[node.id] = true

	var start := _index(map, s.hearth.x, s.hearth.y)
	var queue := [start]
	var seen := PackedByteArray()
	seen.resize(map.tiles.size())
	seen[start] = 1
	var i := 0
	while i < queue.size():
		var here: int = queue[i]
		i += 1
		var x := (here % cols + 0.5) * TILE
		var y := (floori(here / float(cols)) + 0.5) * TILE
		var clear := absf(x - s.altar.x) >= 48 or absf(y - s.altar.y) >= 48
		if clear and not occupied.has("n" + str(here)) and _length(s.hearth.x - x, s.hearth.y - y) > CLEARANCE:
			return {"kind": "bell", "x": x, "y": y, "status": "available"}
		for next in [here - 1, here + 1, here - cols, here + cols]:
			if next < 0 or next >= seen.size() or seen[next] or map.tiles[next] != "grass":
				continue
			if absi(here % cols - next % cols) <= 1:
				seen[next] = 1
				queue.append(next)
	return {}


static func reveal(s: Dictionary) -> void:
	if not s.hearth or s.map.has("bell"):
		return
	var bell := _site(s)
	if not bell:
		return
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
	if victim.hp > 0 or victim.kind not in ["settler", "guard", "archer"]:
		return
	var bell: Dictionary = s.map.get("bell", {})
	if bell.get("status") != "armed":
		return
	bell.status = "spent"
	victim.hp = victim.maxHp
	effect(s, "ring", victim, victim, COLOR, 1)
	announce(s, "The Rain Bell saved " + victim.name, "bell", 4)
