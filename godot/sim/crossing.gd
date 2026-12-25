extends "res://sim/combat.gd"

const FAMILIES = ["Net makers", "Shipwrights", "Pilots"]
const RESCUE_SECONDS = 20
const BOARD_SECONDS = 12
const BOARD_INTERVAL = 30
const ESCORT_RANGE = 4 * TILE
const CONTEST_RANGE = 3 * TILE
const TIDE_ORDER_LIMIT = DUSK - DUSK_WARNING
const GALE_FUEL = 2
const PILOT_FUEL = 6
const CROSSING_COST = {"wood": 8, "stone": 4, "food": 24}
const FAMILY_FOOD = 12
const FIRST_FLARE = "Flare beyond the wrecks · Net makers need two beds at the light"


static func beacon_near(s: Dictionary) -> bool:
	return s.has("beacon") and distance(s.hero, beacon_position(s)) <= INTERACT_REACH


static func beacon_name(s: Dictionary) -> String:
	if beacon_lit(s):
		return "Lighthouse lit"
	return "Unlit lighthouse" if beacon_built(s) else "Ruined lighthouse"


static func beacon_signals(s: Dictionary) -> int:
	# The first actual coast weather front is always a gale, even if a raid delays it.
	return int(s.front > 0 or s.weather == "gale" or s.day >= 2) + int(s.day >= 6) + int(s.day >= 11)


static func _orders_closed(s: Dictionary) -> bool:
	return s.day > NIGHTS or (s.day == NIGHTS and s.clock + 0.000001 >= TIDE_ORDER_LIMIT)


static func crossing_tonight(s: Dictionary) -> bool:
	return s.day == NIGHTS and s.has("beacon") and s.beacon.committed


static func crossing_waves() -> Array:
	return [{"time": DUSK, "count": 14, "landing": true}, {"time": SECOND_WAVE, "count": 14}]


static func beacon_action(s: Dictionary) -> String:
	if not s.has("beacon") or s.status != "playing" or s.endless or _orders_closed(s):
		return ""
	var light: Dictionary = s.beacon
	if light.committed or light.pending or beacon_site(s) or Cart.outbound(s):
		return ""
	if s.day == NIGHTS:
		return "prepare" if light.rescued == FAMILIES.size() else ""
	if not beacon_lit(s):
		return "light" if beacon_built(s) else "restore"
	return "guide" if light.rescued < FAMILIES.size() else ""


static func beacon_cost(s: Dictionary) -> Dictionary:
	match beacon_action(s):
		"restore": return Cart.LOADS.supplies.cargo
		"light": return Cart.LOADS.beacon_relic.cargo
		"guide": return {"wood": GALE_FUEL if s.weather == "gale" else PILOT_FUEL, "food": FAMILY_FOOD}
		"prepare": return CROSSING_COST
	return {}


static func _escorted(s: Dictionary, pos: Dictionary) -> bool:
	if s.hero.hp > 0 and distance(s.hero, pos) <= ESCORT_RANGE:
		return true
	for p: Dictionary in s.people:
		if p.hp > 0 and p.kind in ["guard", "archer"] and distance(p, pos) <= ESCORT_RANGE:
			return true
	return false


static func _rescue_issue(s: Dictionary) -> String:
	if not hunting_safe(s):
		return "Wait for daylight" if night(s) else "Wait for the raid to pass"
	if not _escorted(s, beacon_position(s)):
		return "Escort left the landing"
	return ""


static func _boarding_issue(s: Dictionary) -> String:
	var pos := beacon_position(s)
	for e: Dictionary in s.enemies:
		if e.hp > 0 and e.kind not in ["boar", "crab"] and distance(e, pos) <= CONTEST_RANGE:
			return "Clear the landing"
	return "" if _escorted(s, pos) else "Escort needed"


static func beacon_issue(s: Dictionary) -> String:
	if not s.has("beacon"):
		return "No lighthouse here"
	if not s.hearth:
		return "Light your hearth first"
	if s.beacon.pending:
		return _rescue_issue(s)
	if crossing_tonight(s) and night(s) and s.beacon.departed < FAMILIES.size():
		return _boarding_issue(s)
	var site := beacon_site(s)
	if site:
		if site.has("paused"):
			return "Restoration paused"
		return "" if worker(s, site) else "Waiting for an idle settler"
	var action := beacon_action(s)
	if not action:
		return ""
	if not beacon_near(s):
		return "Approach the lighthouse"
	if action in ["restore", "light"]:
		var pos := beacon_position(s)
		if action == "restore":
			if not in_build_range(s.buildings, pos):
				return "Extend campfire reach"
			var issue := site_error(s, pos, "lighthouse")
			if issue:
				return issue
		if night(s):
			return "Send carts in daylight"
		if idle(s).size() < 2:
			return "Need two idle settlers"
		if not _route(s.map, _index(s.map, s.hearth.x, s.hearth.y), s.beacon.cell):
			return "Clear a route from the hearth"
	elif action == "guide":
		if beacon_signals(s) <= s.beacon.rescued:
			return _next_signal(s)
		var issue := _rescue_issue(s)
		if issue:
			return issue
		if free_beds(s) < 2:
			return "Need 2 free beds · %d free" % free_beds(s)
	return missing(s, beacon_cost(s))


static func beacon_order(s: Dictionary, action: String) -> String:
	if not action or action != beacon_action(s):
		return "Order unavailable"
	var issue := beacon_issue(s)
	if issue:
		return issue
	var cost := beacon_cost(s)
	_pay(s, cost)
	match action:
		"restore", "light":
			Cart.send_from_hearth(s, "supplies" if action == "restore" else "beacon_relic")
			announce(s, "Loading the supply cart" if action == "restore" else "Loading the relic cart")
		"guide":
			s.beacon.pending = {"wood": cost.wood, "progress": 0.0}
			announce(s, "%s inbound · Keep an escort within 4 tiles" % FAMILIES[s.beacon.rescued])
		"prepare":
			s.beacon.committed = true
			s.waves = crossing_waves()
			announce(s, "The pilots draw the King away · Defend the landing, then the hearth")
	return ""


static func deliver_beacon_cart(s: Dictionary, id: String) -> void:
	if id == "supplies":
		_start_site(s, "lighthouse", beacon_position(s))
		announce(s, "Supplies delivered · Rebuilding the lighthouse", "build")
		return
	s.beacon.lit = true
	var lamp := beacon_position(s)
	lamp.y -= 76
	effect(s, "ring", lamp, lamp, "#ffe599", 1.0)
	announce(s, "Relic delivered · The beacon shines", "research")


static func _next_signal(s: Dictionary) -> String:
	match s.beacon.rescued:
		0: return "First gale or Day 2 · Net makers"
		1: return "Day 6 · Shipwrights"
	return "Day 11 · Pilots"


static func _boarding_start(departed: int) -> int:
	return DUSK + BOARD_INTERVAL * departed


static func beacon_objective(s: Dictionary) -> String:
	var light: Dictionary = s.beacon
	if s.day > NIGHTS:
		return "Three families in safe waters" if light.committed else "The King has fallen"
	if light.committed:
		if not night(s):
			return "Dusk · Guard the landing, then the hearth"
		if light.departed == FAMILIES.size():
			return "3/3 away · Defend the hearth"
		var start := _boarding_start(light.departed)
		var label := "%ds tide · %d/3 away · " % [ceili(CYCLE - s.clock - 0.000001), light.departed]
		if s.clock + 0.000001 < start:
			return label + "Next in %ds" % ceili(start - s.clock - 0.000001)
		var issue := _boarding_issue(s)
		return label + (issue if issue else "Boarding %d/%ds" % [floori(light.boarding + 0.000001), BOARD_SECONDS])
	if light.pending:
		var issue := _rescue_issue(s)
		var progress := "%d/%ds" % [floori(light.pending.progress + 0.000001), RESCUE_SECONDS]
		return "%s · %s" % [progress, issue if issue else FAMILIES[light.rescued] + " inbound"]
	var cart := Cart.outbound(s)
	if cart:
		var cargo := "Supply cart" if cart.id == "supplies" else "Relic cart"
		if not cart.has("trail"):
			return cargo + " · Loading at the hearth"
		return "%s · %d tiles from the light" % [cargo, ceili(distance(cart, beacon_position(s)) / TILE)]
	if s.day == NIGHTS:
		if _orders_closed(s) or light.rescued < FAMILIES.size():
			return "Defeat the Hollow King"
		return "Choose at the light · %ds left" % ceili(TIDE_ORDER_LIMIT - s.clock - 0.000001)
	if light.rescued == FAMILIES.size():
		return "Day 15 · Choose at the light before the dusk warning"
	var site := beacon_site(s)
	if site:
		var issue := beacon_issue(s)
		return issue if issue else "Restoring tower · %ds left" % ceili(site.remaining / tool_speed(s))
	if not beacon_lit(s):
		if beacon_built(s):
			return "Light the beacon · Send 1 relic by cart"
		if not s.hearth or not beacon_signals(s):
			return "Night 15 · Face the King or evacuate three families"
		if not in_build_range(s.buildings, beacon_position(s)):
			return "Restore lighthouse · Extend campfire reach"
		return "Supply cart · 8 timber, 4 stone, 2 settlers"
	if beacon_signals(s) <= light.rescued:
		return _next_signal(s)
	var need := "Need 2 free beds" if free_beds(s) < 2 else "Guide boat in at the light"
	return "%s · %s" % [FAMILIES[light.rescued], need]


static func crossing_result(s: Dictionary) -> String:
	if not s.has("beacon") or not s.beacon.committed or s.endless:
		return ""
	if s.status == "won":
		return "Three families reached safe waters"
	if s.status == "lost" and s.hero.hp and s.hearth.hp and s.people:
		return "The tide turned · %d of 3 boats escaped" % s.beacon.departed
	return ""


static func beacon_dawn(s: Dictionary) -> void:
	match s.day:
		2:
			if not s.front:
				announce(s, FIRST_FLARE, "arrival")
		6: announce(s, "Shipwrights signal · They can patch the skiffs", "arrival")
		11: announce(s, "Pilots signal · They know a false channel for the King", "arrival")
		14: announce(s, "Last day to guide boats · Decide at the light tomorrow before the dusk warning", "arrival")
		15: announce(s, beacon_objective(s), "arrival")


static func close_crossing(s: Dictionary) -> void:
	var cart := Cart.outbound(s)
	if cart:
		Cart.disband(s, cart)
	var boat: Dictionary = s.beacon.pending
	if boat:
		s.stock.wood += boat.wood
		s.stock.food += FAMILY_FOOD
		s.beacon.pending = {}
		announce(s, "Boat recalled · %d timber, %d food and two beds returned" % [boat.wood, FAMILY_FOOD], "back")
	var safe := " · Families safe inland" if s.beacon.rescued else ""
	announce(s, "Evacuation closed · Face the Hollow King" + safe, "move")


static func advance_crossing(s: Dictionary) -> void:
	var light: Dictionary = s.beacon
	if light.pending and not _rescue_issue(s):
		light.pending.progress += STEP
		if light.pending.progress + 0.000001 >= RESCUE_SECONDS:
			light.pending = {}
			light.rescued += 1
			var pos := beacon_position(s)
			effect(s, "ashore", pos, pos, "#ffe599", 5.0)
			announce(s, "%s ashore · %d/3 lanterns lit" % [FAMILIES[light.rescued - 1], light.rescued], "arrival")
	if not crossing_tonight(s) or light.departed == FAMILIES.size():
		return
	# The clock marks the end of the tick. The dusk tick itself earns no boarding time.
	if s.clock <= _boarding_start(light.departed) + 0.000001 or _boarding_issue(s):
		return
	light.boarding += STEP
	if light.boarding + 0.000001 >= BOARD_SECONDS:
		light.boarding = 0.0
		light.departed += 1
		var pos := beacon_position(s)
		effect(s, "departure", pos, pos, "#ffe599", 3.0)
		announce(s, "%s away · %d/3 boats" % [FAMILIES[light.departed - 1], light.departed], "arrival")
