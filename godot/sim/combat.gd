extends "res://sim/colony.gd"

const DEFENSE_COLORS = {"tower": "#ffe6ad", "forge": "#ff8548", "shrine": "#e8a7ff"}


static func spawn_raid(s: Dictionary, count: int, boss: bool = false) -> void:
	var bearing := random(s) * TAU
	for i in count:
		var kind := "wraith" if i % 3 == 2 else "wolf"
		if boss and i == 0:
			kind = "brute"
		var radius := 245 + random(s) * 55
		bearing += 0.21 + random(s) * 0.22
		var x: float
		var y: float
		for j in 32:
			x = s.hearth.x + cos(bearing) * radius
			y = s.hearth.y + sin(bearing) * radius
			if land(s.map, x, y):
				break
			bearing += 0.45
		if not land(s.map, x, y):
			continue
		var health: int = UNITS[kind].health + 7 * (s.day - 1)
		s.enemies.append(actor(kind, {"x": x, "y": y}, health))
	announce(s, "The Hollow King approaches" if boss else "Raiders in the woods", "dusk")


static func cast(s: Dictionary) -> String:
	var h: Dictionary = s.hero
	if h.power > 0:
		return "Power returns in %ds" % ceili(h.power)
	var warden: bool = h.kind == "warden"
	var def := hero_data(s)
	h.power = def.cooldown
	for p in [h] + s.people:
		if distance(p, h) > POWER_RADIUS:
			continue
		if warden or 3 in s.tech:
			heal(p, 55 if warden else 50)
		if not warden:
			p.boost = 10.0
	for b in s.buildings:
		if distance(b, h) > POWER_RADIUS:
			continue
		if (b.kind == "farm") == warden:
			b.boost = 14.0
		if warden and b.kind == "fire" and 3 in s.tech:
			heal(b, 60)
	if not warden:
		for e in s.enemies:
			if distance(e, h) <= POWER_RADIUS:
				_damage(e, 40)
	effect(s, "power", h, h, def.color, 0.65)
	announce(s, def.power, "power", 1.5)
	return ""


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


static func _strike(s: Dictionary, attacker: Dictionary, target: Dictionary, stats: Dictionary, power: float, color: String) -> void:
	if attacker.cooldown > 0:
		return
	attacker.attack = 0.25
	attacker.cooldown = stats.delay / (1.75 if attacker.boost > 0 else 1.0)
	attacker.facing = -1 if target.x < attacker.x else 1
	_damage(target, power)
	var ranged: bool = stats.range > 45
	effect(s, "bolt" if ranged else "slash", attacker, target, color, 0.18 if ranged else 0.22)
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
	if b.kind == "forge":
		for e in s.enemies:
			if not is_same(e, target) and distance(e, target) < 38:
				_damage(e, 13)
		effect(s, "ring", target, target, color)


static func _soldier(s: Dictionary, p: Dictionary, dt: float) -> void:
	var stats: Dictionary = UNITS[p.kind]
	var anchor: Dictionary = s.hero if s.rally else s.hearth
	var target: Variant = nearest(p, s.enemies, 105 if s.rally else 158)
	if not target or distance(p, anchor) > 180:
		fall_back(s, p, dt, anchor)
		return
	if not walk(s.map, p, target, dt * 49, stats.range):
		return
	var power: float = stats.damage * (1.5 if s.hero.kind == "warden" and 2 in s.tech else 1)
	_strike(s, p, target, stats, power, "#ffefac")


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
	for p in s.people:
		if p.hp and p.kind != "settler":
			_soldier(s, p, dt)
	var allies: Array = [s.hero] + s.people
	for e in s.enemies:
		if not e.hp:
			s.kills += 1
			effect(s, "ring", e, e, "#ea9dae")
			continue
		var stats: Dictionary = UNITS[e.kind]
		var victim: Variant = nearest(e, allies, 68)
		if not victim:
			victim = s.hearth
		var reach: int = stats.range + (11 if is_same(victim, s.hearth) else 0)
		if walk(s.map, e, victim, dt * stats.speed, reach):
			_strike(s, e, victim, stats, stats.damage, "#ff7970")
	s.enemies = s.enemies.filter(func(e): return e.hp > 0)
