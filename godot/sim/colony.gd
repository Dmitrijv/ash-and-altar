extends "res://sim/state.gd"

const ENLIST_COST = {"food": 3}


static func missing(s: Dictionary, cost: Dictionary) -> String:
	for kind in cost:
		if s.stock[kind] < cost[kind]:
			var needed := String.num(cost[kind] - s.stock[kind]).trim_suffix(".0")
			return "Need %s more %s" % [needed, RESOURCES[kind].name.to_lower()]
	return ""


static func _pay(s: Dictionary, cost: Dictionary) -> void:
	for kind in cost:
		s.stock[kind] -= cost[kind]


static func locked(s: Dictionary, kind: String) -> String:
	if kind in ["forge", "grove", "hall"] and kind != hero_data(s).building:
		return "Unavailable to this hero"
	if kind == "shrine" and not s.sacrificed:
		return "Make an offering at the Old Altar"
	if kind == hero_data(s).building and 0 not in s.tech:
		return "Research " + hero_data(s).tech[0].name
	if kind in ["barracks", "hall"] and s.buildings.any(func(b): return b.kind == kind):
		return BUILDINGS[kind].name + " already built"
	return ""


static func site_error(s: Dictionary, pos: Dictionary) -> String:
	if s.hearth and distance(s.hearth, pos) > BUILD_RADIUS:
		return "Too far from the hearth"
	for b in [s.altar] + s.buildings:
		if absf(pos.x - b.x) < 48 and absf(pos.y - b.y) < 48:
			return "Site occupied"
	for x in [-18, 0, 18]:
		for y in [-17, 0, 17]:
			if not land(s.map, pos.x + x, pos.y + y):
				return "Find dry land"
	for n in s.map.nodes:
		if absf(pos.x - n.x) >= 30 or absf(pos.y - n.y) >= 30:
			continue
		if n.amount:
			return "Clear resources first"
		if worker(s, n):
			return "Wait for delivery"
	return ""


static func suggested_site(s: Dictionary) -> Dictionary:
	var fire: Dictionary = s.hearth
	var reach := floori(BUILD_RADIUS / float(TILE))
	# Keep JS search order within equal distances. Array.sort_custom is unstable.
	var by_distance := {}
	for x in range(reach, -reach - 1, -1):
		for y in range(-reach, reach + 1):
			var d2 := x * x + y * y
			if d2 * TILE * TILE > BUILD_RADIUS * BUILD_RADIUS:
				continue
			if not by_distance.has(d2):
				by_distance[d2] = []
			by_distance[d2].append({"x": fire.x + x * TILE, "y": fire.y + y * TILE})
	var distances := by_distance.keys()
	distances.sort()
	var blocked := {}
	for d2 in distances:
		for pos in by_distance[d2]:
			var issue := site_error(s, pos)
			if not issue:
				return pos
			if not blocked and issue == "Clear resources first":
				blocked = pos
	return blocked if blocked else {"x": fire.x, "y": fire.y}


static func build(s: Dictionary, kind: String, pos: Dictionary) -> String:
	if s.hearth and kind == "fire":
		return "Hearth already lit"
	if not s.hearth and kind != "fire":
		return "Light your hearth first"
	var def: Dictionary = BUILDINGS[kind]
	var issue := locked(s, kind)
	if not issue:
		issue = missing(s, def.cost)
	if not issue:
		issue = site_error(s, pos)
	if issue:
		return issue
	_pay(s, def.cost)
	var b := {
		"id": "b" + str(s.buildings.size()), "kind": kind, "x": pos.x, "y": pos.y,
		"level": 1, "boost": 0.0, "cooldown": 0.0,
	}
	s.buildings.append(b)
	effect(s, "ring", b, b, "#ffdc85", 0.6)
	if kind == "fire":
		s.hearth = b
		b.hp = FIRE_HEALTH
		b.maxHp = FIRE_HEALTH
		announce(s, "Hearth lit. Plant food before dusk.", "settle", 4)
	else:
		announce(s, def.name + " built", "build")
	return ""


static func assign(s: Dictionary, target: Dictionary) -> String:
	if not s.hearth:
		return "Light your hearth first"
	if worker(s, target):
		return "Already staffed"
	if target.get("amount", 1) == 0:
		return "Depleted"
	var available := idle(s)
	if not available:
		return "No idle settlers"
	var p: Dictionary = available.front()
	p.job = target.id
	p.work = 0.0
	var label: String = "Plantation" if target.kind == "farm" else RESOURCES[target.kind].name
	announce(s, p.name + " assigned  ·  " + label)
	return ""


static func release(s: Dictionary, p: Dictionary) -> String:
	if p.carrying:
		return "Wait for delivery"
	if p.kind != "settler":
		p.kind = "settler"
		p.hp = ceilf(SETTLER_HEALTH * float(p.hp) / p.maxHp)
		p.maxHp = SETTLER_HEALTH
		if not s.people.any(func(a): return a.kind != "settler"):
			s.rally = false
	p.job = null
	p.work = 0.0
	announce(s, p.name + " is free")
	return ""


static func train(s: Dictionary, kind: String) -> String:
	if not s.buildings.any(func(b): return b.kind == "barracks"):
		return "Build a Barracks first"
	var available := idle(s)
	if not available:
		return "No idle settlers"
	var def: Dictionary = UNITS[kind]
	var issue := missing(s, def.cost)
	if issue:
		return issue
	_pay(s, def.cost)
	var p: Dictionary = available.front()
	_equip(p, kind)
	announce(s, p.name + " trained as " + def.name, "train")
	return ""


static func _equip(p: Dictionary, kind: String) -> void:
	p.kind = kind
	p.hp = UNITS[kind].health
	p.maxHp = p.hp


static func sacrifice(s: Dictionary) -> String:
	if s.sacrificed:
		return "The altar is silent"
	if not s.hearth or distance(s.hero, s.altar) > 48:
		return "Approach the Old Altar"
	var available := idle(s)
	if not available or s.people.size() < 2:
		return "Need a spare idle settler"
	var p: Dictionary = available.front()
	s.people.erase(p)
	s.sacrificed = true
	s.losses += 1
	effect(s, "ring", s.altar, s.altar, "#eab9ff", 1)
	announce(s, p.name + " is gone. Night Spire unlocked.", "altar", 5)
	return ""


static func tech_error(s: Dictionary, index: int) -> String:
	if index in s.tech:
		return "Learned"
	var tree: Array = hero_data(s).tech
	if index and 0 not in s.tech:
		return "Requires " + tree[0].name
	if index == 3 and s.tech.size() < 3:
		return "Learn both branches first"
	return missing(s, tree[index].cost)


static func research(s: Dictionary, index: int) -> String:
	var issue := tech_error(s, index)
	if issue:
		return issue
	var def: Dictionary = hero_data(s).tech[index]
	_pay(s, def.cost)
	s.tech.append(index)
	announce(s, def.name + " learned", "research")
	return ""


static func repair(s: Dictionary) -> String:
	if s.hearth.hp == s.hearth.maxHp:
		return "Hearth at full health"
	var issue := missing(s, REPAIR)
	if issue:
		return issue
	_pay(s, REPAIR)
	heal(s.hearth, 70)
	announce(s, "Hearth mended", "build")
	return ""


static func _resolve_visit(s: Dictionary) -> void:
	s.visitorsResolved += 1
	s.visitor = null
	s.nextVisitor = s.elapsed + 43


static func veteran(s: Dictionary) -> String:
	if s.visitorsResolved != 1 or not s.visitor or not s.visitor.get("waiting", false):
		return ""
	return "guard" if s.seed % 2 == 0 else "archer"


static func enlist_error(s: Dictionary) -> String:
	if not veteran(s):
		return "No veteran waiting"
	if s.people.size() >= capacity(s):
		return "Build a cottage first"
	if not s.buildings.any(func(b): return b.kind == "barracks"):
		return "Build a Barracks first"
	return missing(s, ENLIST_COST)


static func enlist(s: Dictionary) -> String:
	var issue := enlist_error(s)
	if issue:
		return issue
	_pay(s, ENLIST_COST)
	var p := add_settler(s, s.visitor)
	_equip(p, veteran(s))
	announce(s, p.name + " enlisted  ·  " + UNITS[p.kind].name, "train")
	_resolve_visit(s)
	return ""


static func welcome(s: Dictionary, accept: bool) -> String:
	if not s.visitor or not s.visitor.get("waiting", false):
		return "No traveler waiting"
	if accept:
		if s.people.size() >= capacity(s):
			return "Build a cottage first"
		var p := add_settler(s, s.visitor)
		announce(s, p.name + " joins the settlement", "arrival")
	else:
		announce(s, "The traveler heads into the wilds", "back")
	_resolve_visit(s)
	return ""


static func find_work(s: Dictionary, kind: String) -> Variant:
	var sites: Array = s.buildings if kind == "farm" else s.map.nodes
	var open: Array = []
	for n in sites:
		if n.kind == kind and n.get("amount", 1) and not worker(s, n):
			open.append(n)
	return nearest(s.hearth, open)


static func fall_back(s: Dictionary, p: Dictionary, dt: float, origin: Dictionary) -> void:
	var angle: float = p.id * 2.4
	# In the browser, 8 * floor(id / 4) % 4 always contributes zero.
	var pos := {"x": origin.x + 30 * cos(angle), "y": origin.y + 30 * sin(angle)}
	walk(s.map, p, pos if land(s.map, pos.x, pos.y) else origin, 55 * dt, 7)


static func _farm(s: Dictionary, p: Dictionary, plot: Dictionary, dt: float) -> void:
	if not walk(s.map, p, {"x": plot.x + 12, "y": plot.y + 10}, 48 * dt):
		return
	p.work += dt * (2 if plot.boost > 0 else 1) * (1.5 if s.weather == "rain" else 1)
	if p.work < 12:
		return
	p.work -= 12
	s.stock.food += 4.5 if s.hero.kind == "warden" and 1 in s.tech else 3
	effect(s, "ring", plot, plot, "#c6f684")
	s.sounds.append("gather")


static func _haul(s: Dictionary, p: Dictionary, node: Dictionary, dt: float) -> void:
	if p.carrying:
		if not walk(s.map, p, s.hearth, 35 * dt, 19):
			return
		s.stock[p.carrying] += p.load
		if p.carrying == "relic":
			announce(s, "Relic delivered to the hearth", "research")
		else:
			s.sounds.append("gather")
		effect(s, "ring", p, p, "#ffda80")
		p.carrying = null
		p.load = 0
		if not node.amount:
			p.job = null
		return
	if not walk(s.map, p, node, 46 * dt, 12):
		return
	p.work += dt
	if p.work < 2.3:
		return
	p.work = 0.0
	p.carrying = "food" if node.kind == "berries" else node.kind
	p.load = mini(node.amount, RESOURCES[node.kind].load)
	node.amount -= p.load


static func feed_and_work(s: Dictionary, p: Dictionary, dt: float) -> void:
	if not s.hearth:
		fall_back(s, p, dt, s.hero)
		return
	p.hunger += dt
	if p.hunger >= MEAL and s.stock.food >= 1:
		s.stock.food -= 1
		p.hunger -= MEAL
		heal(p, 8)
	elif p.hunger >= MEAL * 2:
		p.hp = 0
	if not p.hp or p.kind != "settler":
		return
	if not p.job:
		fall_back(s, p, dt, s.hearth)
		return
	var target: Dictionary = employed_at(s, p)
	if target.kind == "farm":
		_farm(s, p, target, dt)
	else:
		_haul(s, p, target, dt)


static func return_cargo(s: Dictionary, p: Dictionary) -> void:
	if p.carrying:
		employed_at(s, p).amount += p.load
