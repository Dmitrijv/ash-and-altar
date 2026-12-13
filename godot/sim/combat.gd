extends "res://sim/colony.gd"

const Bell = preload("res://sim/bell.gd")
const DEFENSE_COLORS = {"tower": "#ffe6ad", "forge": "#ff8548", "shrine": "#e8a7ff"}
const POST_RADIUS = 80
const HERALD_RADIUS = 110


# The forecast must survive intervening weather rolls, visitors and save/load.
static func _split_positions(s: Dictionary) -> Array:
	var start := random({"rng": s.seed ^ 20855}) * TAU
	var groups := {}
	for i in 32:
		var angle := start + TAU * i / 32
		var group := []
		for radius in [272, 248, 296]:
			var x: float = s.hearth.x + cos(angle) * radius
			var y: float = s.hearth.y + sin(angle) * radius
			if not land(s.map, x, y):
				break
			group.append({"x": x, "y": y})
		if group.size() == 3:
			groups[i] = group

	# Try opposite banks first, then the widest separation the shore allows.
	for gap in range(16, 0, -1):
		for i: int in groups:
			var other := (i + gap) % 32
			if groups.has(other):
				return groups[i] + groups[other].slice(0, 2)
	return []


static func raid_warning(s: Dictionary) -> Dictionary:
	if s.day != 2 or not s.hearth or not s.waves:
		return {}
	var wave: Dictionary = s.waves[0]
	var left: float = wave.time - s.clock
	if wave.time < DUSK and left <= 10:
		return {"seconds": ceili(left), "positions": []}
	if night(s) and wave.count == 5:
		return {"seconds": ceili(left), "positions": _split_positions(s)}
	return {}


static func spawn_raid(s: Dictionary, count: int, boss: bool = false) -> void:
	var split := _split_positions(s) if s.day == 2 and count == 5 else []
	var herald: bool = s.day >= NIGHTS and night(s) and count >= 2
	# Consume the original draws for both formations to preserve subsequent events.
	var bearing := random(s) * TAU
	for i in count:
		var kind := "wraith" if i % 3 == 2 else "wolf"
		if boss and i == 0:
			kind = "brute"
		elif herald and i == 1:
			kind = "herald"
		var radius := 245 + random(s) * 55
		bearing += 0.21 + random(s) * 0.22
		var health: int = UNITS[kind].health + 7 * (s.day - 1)
		if split:
			s.enemies.append(actor(kind, split[i], health))
			continue
		for j in 32:
			var x: float = s.hearth.x + cos(bearing) * radius
			var y: float = s.hearth.y + sin(bearing) * radius
			if land(s.map, x, y):
				s.enemies.append(actor(kind, {"x": x, "y": y}, health))
				break
			bearing += 0.45
	var message := "Raiders in the woods"
	if boss:
		message = "The Hollow King approaches"
	elif herald:
		message = "Hollow Herald  ·  Its banner quickens nearby wolves"
	announce(s, message, "herald" if herald and not boss else "dusk")


static func herald_near(s: Dictionary, wolf: Dictionary) -> bool:
	if wolf.kind != "wolf" or wolf.hp <= 0:
		return false
	for enemy in s.enemies:
		if enemy.kind == "herald" and enemy.hp > 0 and distance(enemy, wolf) <= HERALD_RADIUS:
			return true
	return false


static func cast(s: Dictionary) -> String:
	var h: Dictionary = s.hero
	if h.power > 0:
		return "Power returns in %ds" % ceili(h.power)
	var def := hero_data(s)
	h.power = def.cooldown
	match h.kind:
		"warden":
			_wildheart(s, h)
		"ember":
			_overfire(s, h)
		"cantor":
			announce(s, def.power, "toll", 1.5)
			return ""
	effect(s, "power", h, h, def.color, 0.65)
	announce(s, def.power, "power", 1.5)
	return ""


static func _wildheart(s: Dictionary, h: Dictionary) -> void:
	for p in [h] + s.people:
		if distance(p, h) <= POWER_RADIUS:
			heal(p, 55)
	for b in s.buildings:
		if distance(b, h) > POWER_RADIUS:
			continue
		if b.kind == "farm":
			b.boost = 14.0
		if b.kind == "fire" and 3 in s.tech:
			heal(b, 60)


static func _overfire(s: Dictionary, h: Dictionary) -> void:
	for p in [h] + s.people:
		if distance(p, h) > POWER_RADIUS:
			continue
		if 3 in s.tech:
			heal(p, 50)
		p.boost = 10.0
	for b in s.buildings:
		if b.kind != "farm" and distance(b, h) <= POWER_RADIUS:
			b.boost = 14.0
	for e in s.enemies:
		if distance(e, h) <= POWER_RADIUS:
			_damage(e, 40)


static func dodge(s: Dictionary, input: Dictionary) -> String:
	var h: Dictionary = s.hero
	if h.dodge > 0:
		return ""
	var n := _length(input.x, input.y)
	h.dx = input.x / n if n else h.facing
	h.dy = input.y / n if n else 0
	h.dash = 0.19
	h.dodge = 2.0
	return ""


static func move_hero(s: Dictionary, input: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	h.power = maxf(0, h.power - dt)
	h.dodge = maxf(0, h.dodge - dt)
	if h.dash > 0:
		h.dash = maxf(0, h.dash - dt)
		slide(s.map, h, h.dx * dt * 244, h.dy * dt * 244)
		return
	slide(s.map, h, input.x * dt * 88, input.y * dt * 88)


static func _damage(a: Dictionary, amount: float) -> void:
	if a.get("dash", 0) > 0:
		return
	a.hp = maxf(0, a.hp - amount)
	a.hit = 0.2


static func _impact(s: Dictionary, attacker: Dictionary, target: Dictionary, power: float, color: String, ranged: bool) -> void:
	_damage(target, power)
	effect(s, "bolt" if ranged else "slash", attacker, target, color, 0.18 if ranged else 0.22)


static func _wind_up(attacker: Dictionary, target: Dictionary, stats: Dictionary) -> void:
	attacker.attack = 0.25
	attacker.cooldown = stats.delay / (1.75 if attacker.boost > 0 else 1.0)
	attacker.facing = -1 if target.x < attacker.x else 1


static func _strike(s: Dictionary, attacker: Dictionary, target: Dictionary, stats: Dictionary, power: float, color: String) -> void:
	if attacker.cooldown > 0:
		return
	_wind_up(attacker, target, stats)
	var ranged: bool = stats.range > 45
	_impact(s, attacker, target, power, color, ranged)
	var hurt := is_same(target, s.hero) or is_same(target, s.hearth)
	s.sounds.append("hurt" if hurt else ("shoot" if ranged else "hit"))


static func defense_range(s: Dictionary, kind: String) -> int:
	var radius: int = BUILDINGS[kind].get("range", 0)
	if radius and s.hero.kind == "ember" and 1 in s.tech:
		radius += 40
	return radius


static func _defend(s: Dictionary, b: Dictionary) -> void:
	var stats: Dictionary = BUILDINGS[b.kind]
	if not stats.has("range") or b.cooldown > 0:
		return
	var radius := defense_range(s, b.kind)
	if b.kind == "grove":
		for p in [s.hero] + s.people:
			if distance(p, b) > radius or p.hp >= p.maxHp:
				continue
			heal(p, 6)
			effect(s, "ring", p, p, "#86ffb5")
		b.cooldown = stats.delay
		return

	var target: Variant = nearest(b, s.enemies, radius)
	if not target:
		return
	var color: String = DEFENSE_COLORS[b.kind]
	_strike(s, b, target, stats, stats.damage, color)
	if b.kind == "tower" and b.level == 2:
		var others: Array = s.enemies.filter(func(e): return not is_same(e, target))
		var second: Variant = nearest(b, others, radius)
		if second:
			_impact(s, b, second, stats.damage, color, true)
	elif b.kind == "forge":
		for e in s.enemies:
			if not is_same(e, target) and distance(e, target) < 38:
				_damage(e, 13)
		effect(s, "ring", target, target, color)


static func posted_guard(s: Dictionary, tower: Dictionary) -> Variant:
	for p in s.people:
		if p.kind == "guard" and p.hp > 0 and p.get("post") == tower.id:
			return p
	return null


static func free_guard(s: Dictionary) -> Variant:
	for p in s.people:
		if p.kind == "guard" and p.hp > 0 and not p.has("post"):
			return p
	return null


static func post_error(s: Dictionary, tower: Dictionary) -> String:
	var issue := tower_error(s, tower)
	if issue:
		return issue
	if not posted_guard(s, tower) and not free_guard(s):
		return "Need an unposted guard"
	return ""


static func post_guard(s: Dictionary, tower: Dictionary) -> String:
	var issue := post_error(s, tower)
	if issue:
		return issue
	var guard: Variant = posted_guard(s, tower)
	if guard:
		guard.erase("post")
		announce(s, guard.name + " rejoins the troops")
	else:
		guard = free_guard(s)
		guard.post = tower.id
		if not mobile_troops(s):
			s.rally = false
		announce(s, guard.name + " posted at the Watchtower")
	return ""


static func _patient(priest: Dictionary, allies: Array, reach: int) -> Dictionary:
	var target := {}
	var lowest := 1.0
	for ally: Dictionary in allies:
		if is_same(ally, priest) or ally.hp <= 0:
			continue
		var health: float = float(ally.hp) / ally.maxHp
		if health < lowest and distance(priest, ally) <= reach:
			lowest = health
			target = ally
	return target


static func _soldier(s: Dictionary, p: Dictionary, allies: Array, dt: float) -> void:
	var stats: Dictionary = UNITS[p.kind]
	var anchor: Dictionary = s.hero if s.rally else s.hearth
	if p.kind == "priest":
		if p.attack > 0:
			return
		var patient := _patient(p, allies, stats.range) if p.cooldown <= 0 else {}
		if not patient:
			fall_back(s, p, dt, anchor)
			return
		p.moving = false
		_wind_up(p, patient, stats)
		heal(patient, stats.heal)
		effect(s, "heal", p, patient, "#8dffd1", 0.65)
		s.effects.back().targetId = patient.get("id", 0)
		return

	var target: Variant
	if p.has("post"):
		for b in s.buildings:
			if b.id == p.post:
				anchor = b
				break
		# Measure from the tower so a retreating raider cannot draw the guard away.
		target = nearest(anchor, s.enemies, POST_RADIUS)
	else:
		target = nearest(p, s.enemies, 105 if s.rally else 158)
	if not target or distance(p, anchor) > 180:
		fall_back(s, p, dt, anchor)
		return
	if not walk(s.map, p, target, dt * 49, stats.range):
		return
	var power: float = stats.damage * (1.5 if s.hero.kind == "warden" and 2 in s.tech else 1)
	_strike(s, p, target, stats, power, "#ffefac")


static func _king_target(s: Dictionary, king: Dictionary, reach: int) -> Dictionary:
	if distance(king, s.hearth) <= reach + 11:
		return s.hearth
	var defenders := [s.hero]
	for p in s.people:
		if p.kind == "guard":
			defenders.append(p)
	var blocker: Variant = nearest(king, defenders, reach)
	return blocker if blocker else s.hearth


static func _in_toll(s: Dictionary, enemy: Dictionary, hall: Variant) -> bool:
	var radius := toll_radius(s)
	return distance(enemy, s.hero) <= radius or (hall and distance(enemy, hall) <= radius) \
		or (3 in s.tech and distance(enemy, s.hearth) <= radius)


static func fight(s: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	if distance(h, s.hearth) < 62 and not s.enemies:
		heal(h, dt * 3)
	var hero_stats := hero_data(s)
	var target: Variant = nearest(h, s.enemies, hero_stats.range)
	if target:
		var bonus := 12 if h.kind == "ember" and 2 in s.tech else 0
		_strike(s, h, target, hero_stats, hero_stats.damage + bonus, hero_stats.color)

	for b in s.buildings:
		_defend(s, b)
	var allies: Array = [s.hero] + s.people
	for p in s.people:
		if p.hp and p.kind != "settler":
			_soldier(s, p, allies, dt)

	var hall: Variant = muster_hall(s) if h.kind == "cantor" else null
	var toll := toll_active(s)
	for e in s.enemies:
		if not e.hp:
			s.kills += 1
			effect(s, "ring", e, e, "#ea9dae")
			continue
		var stats: Dictionary = UNITS[e.kind]
		var victim: Variant = _king_target(s, e, stats.range) if e.kind == "brute" else nearest(e, allies, 68)
		if not victim:
			victim = s.hearth
		var reach: int = stats.range + (11 if is_same(victim, s.hearth) else 0)
		if toll and _in_toll(s, e, hall):
			e.moving = false
			if distance(e, victim) > reach:
				continue
		else:
			var speed: float = stats.speed * (1.35 if herald_near(s, e) else 1.0)
			if not walk(s.map, e, victim, dt * speed, reach):
				continue

		var damage: float = stats.damage
		if hall and 2 in s.tech and victim.kind in TROOPS and distance(victim, hall) <= toll_radius(s):
			damage *= 0.75
		_strike(s, e, victim, stats, damage, "#ff7970")
		if not victim.hp:
			Bell.rescue(s, victim)
	s.enemies = s.enemies.filter(func(e): return e.hp > 0)
