extends "res://sim/colony.gd"

const NO_FOE_IN_REACH = "No foe in reach"
const DRAW_TIME := 0.5
const HEAVY_ENEMIES = ["brute", "boar"]
const KNOCKBACK_SPEED := 90.0
const CHARGED_KNOCKBACK_SPEED := 150.0
const SWEEP_ANGLE := 0.88
const BOLT_SPEED := 480.0
const BOLT_RADIUS := 10.0
const BLAST_RADIUS := 38.0
const NOTE_WIDTH := 12.0
const ECHO_WIDTH := 19.0
const ECHO_DELAY := 0.4
const CUT_RANGE = 84
const CUT_ANGLE = 1.32
const SEAR_RANGE = 186
const SEAR_WIDTH = 15
const FIREBREAK_RADIUS = 50
const VORTEX_RADIUS = 84
const STAMPEDE_RADIUS = 100
const REQUIEM_RADIUS = 136
const METEOR_RADIUS = 54
const METEOR_TIME = 0.4
const SNARE_RADIUS = 64
const ULTIMATES = {
	"warden": {"reach": STAMPEDE_RADIUS, "beats": 3, "interval": 0.8},
	"ember": {"reach": 192, "beats": 5, "interval": METEOR_TIME},
	"cantor": {"reach": REQUIEM_RADIUS, "beats": 4, "interval": 0.7},
}


# Count each target once where the hero and altar circles overlap.
static func _in_power(s: Dictionary, altar: Dictionary, target: Dictionary, radius := POWER_RADIUS) -> bool:
	return distance(s.hero, target) <= radius or (altar and distance(altar, target) <= radius)


static func _in_toll(s: Dictionary, enemy: Dictionary, altar: Dictionary) -> bool:
	return _in_power(s, altar, enemy, toll_radius(s)) \
		or (Tech.LEGACY in s.tech and distance(enemy, s.hearth) <= toll_radius(s))


static func _skill_targets(s: Dictionary) -> Array:
	if not night(s):
		return s.enemies
	return s.enemies.filter(func(e: Dictionary) -> bool: return within_sight_range(s, e))


static func hero_skill(s: Dictionary, slot: int, input: Dictionary) -> String:
	var h: Dictionary = s.hero
	if slot == 3:
		return _ultimate(s)
	if slot != 0 and slot != 1:
		return "Unknown skill"
	var timer := "skillOne" if slot == 0 else "skillTwo"
	var skill: Dictionary = hero_data(s).skills[slot]
	if h[timer] > 0:
		return "%s returns in %ds" % [skill.name, ceili(h[timer])]
	if slot == 0:
		if not _aimed_attack(s, Vector2(input.get("x", 0), input.get("y", 0))):
			return NO_FOE_IN_REACH
	else:
		var target: Variant = nearest(h, _skill_targets(s), 150)
		if not target:
			return NO_FOE_IN_REACH
		_control(s, target)
	h[timer] = skill.cooldown
	h.attack = 0.25
	return ""


static func _skill_hit(s: Dictionary, e: Dictionary, amount: int) -> void:
	_damage(e, amount)
	effect(s, "damage", e, e, hero_data(s).color, 0.55)
	s.effects.back().amount = amount


static func _knock_back(e: Dictionary, direction: Vector2, speed := KNOCKBACK_SPEED) -> void:
	if not e.hp or e.kind in HEAVY_ENEMIES:
		return
	var velocity := direction.normalized() * speed
	if e.has("knockback"):
		velocity += Vector2(e.knockback.x, e.knockback.y)
		velocity = velocity.limit_length(CHARGED_KNOCKBACK_SPEED)
	if velocity.is_zero_approx():
		e.erase("knockback")
		return
	e.knockback = {"x": velocity.x, "y": velocity.y}


static func _interrupt(e: Dictionary, seconds: float) -> void:
	e.erase("windup")
	if e.kind == "boar":
		e.erase("charge")
		e.attack = 0.0
	e.stun = maxf(e.get("stun", 0.0), seconds)


static func primary_aim(s: Dictionary, direction: Vector2) -> Vector2:
	var h: Dictionary = s.hero
	if direction.is_zero_approx():
		var target: Variant = nearest(h, _skill_targets(s), hero_data(s).chargedRange)
		if target:
			direction = Vector2(target.x - h.x, target.y - h.y)
	return Vector2(h.facing, 0) if direction.is_zero_approx() else direction.normalized()


static func advance_primary(s: Dictionary, input: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	if h.has("bolt"):
		_fly_bolt(s, h.bolt, dt)
	if h.has("echo"):
		h.echo.left -= dt
		if h.echo.left <= 0.00001:
			_note(s, h.echo, Vector2(h.echo.dx, h.echo.dy), true)
			h.erase("echo")

	var action: String = input.get("attack", "")
	if not action or h.dash > 0 or h.cooldown > 0.00001:
		if h.has("drawTime"):
			h.erase("drawTime")
		return
	var aim := primary_aim(s, input.get("aim", Vector2.ZERO))
	if absf(aim.x) > 0.001:
		h.facing = 1 if aim.x > 0 else -1
	var drawn: float = h.get("drawTime", 0.0)
	if action == "hold":
		if drawn < DRAW_TIME:
			h.drawTime = drawn + dt
			if h.drawTime >= DRAW_TIME - 0.00001:
				h.drawTime = DRAW_TIME
				s.sounds.append("charge-ready")
		return
	h.erase("drawTime")
	if action != "release":
		return
	var stats := hero_data(s)
	var charged := drawn == DRAW_TIME
	h.cooldown = stats.delay / (1.75 if h.boost > 0 else 1.0)
	h.attack = 0.25
	match h.kind:
		"warden":
			_sweep(s, aim, charged)
		"ember":
			h.bolt = {"x": h.x, "y": h.y, "dx": aim.x, "dy": aim.y, "travel": 0.0, "charged": charged}
			s.sounds.append("firebolt")
		"cantor":
			_note(s, h, aim, charged)
			if charged:
				h.echo = {"x": h.x, "y": h.y, "dx": aim.x, "dy": aim.y, "left": ECHO_DELAY}


static func _sweep(s: Dictionary, aim: Vector2, charged: bool) -> void:
	var h: Dictionary = s.hero
	var stats := hero_data(s)
	var reach: float = stats.chargedRange if charged else stats.range
	var limit := cos(CUT_ANGLE if charged else SWEEP_ANGLE)
	var speed := CHARGED_KNOCKBACK_SPEED if charged else KNOCKBACK_SPEED
	var connected := false
	for e: Dictionary in s.enemies:
		var delta := Vector2(e.x - h.x, e.y - h.y)
		if e.hp and delta.length() <= reach and delta.dot(aim) >= limit * delta.length():
			connected = true
			_skill_hit(s, e, stats.damage * (2 if charged else 1))
			_knock_back(e, aim if delta.is_zero_approx() else delta, speed)
			if charged:
				_interrupt(e, 0.4)
	effect(s, "sweep", h, {"x": h.x + aim.x * reach, "y": h.y + aim.y * reach}, stats.color, 0.24)
	s.effects.back().charged = charged
	s.sounds.append("sweep")
	if connected:
		s.sounds.append("hit")


static func bolt_target(s: Dictionary, origin: Vector2, aim: Vector2, start: float, tip: float) -> Dictionary:
	var hit: Dictionary = {}
	for e: Dictionary in s.enemies:
		var delta := Vector2(e.x, e.y) - origin
		var along := delta.dot(aim)
		if not e.hp or along < 0 or along > tip:
			continue
		# A moving foe may have crossed the previous tip between ticks.
		if delta.distance_squared_to(aim * maxf(start, along)) > BOLT_RADIUS * BOLT_RADIUS:
			continue
		if in_sight(s, e):
			hit = e
			tip = along
	return hit


static func _fly_bolt(s: Dictionary, bolt: Dictionary, dt: float) -> void:
	var stats := hero_data(s)
	var reach: float = stats.chargedRange if bolt.charged else stats.range
	var aim := Vector2(bolt.dx, bolt.dy)
	var origin := Vector2(bolt.x, bolt.y)
	var tip := minf(reach, bolt.travel + BOLT_SPEED * dt)
	# Sweep the whole tick so a fast bolt cannot skip a nearby target.
	var hit := bolt_target(s, origin, aim, bolt.travel, tip)
	bolt.travel = tip
	if not hit and tip < reach:
		return
	s.hero.erase("bolt")
	var damage: int = stats.damage + (12 if Tech.OATH in s.tech else 0)
	if bolt.charged:
		var end := Vector2(hit.x, hit.y) if hit else origin + aim * tip
		var center := {"x": end.x, "y": end.y}
		for e: Dictionary in s.enemies:
			if e.hp and distance(center, e) <= BLAST_RADIUS and in_sight(s, e):
				_skill_hit(s, e, damage + stats.damage)
				var radial := Vector2(e.x, e.y) - end
				_knock_back(e, aim if radial.is_zero_approx() else radial, CHARGED_KNOCKBACK_SPEED)
		effect(s, "blast", center, center, stats.color, 0.32)
		s.sounds.append("blast")
	elif hit:
		_skill_hit(s, hit, damage)
		_knock_back(hit, aim)
		effect(s, "spark", hit, hit, stats.color, 0.2)
		s.sounds.append("hit")


static func _note(s: Dictionary, origin: Dictionary, aim: Vector2, charged: bool) -> void:
	var stats := hero_data(s)
	var reach: float = stats.chargedRange if charged else stats.range
	var width := ECHO_WIDTH if charged else NOTE_WIDTH
	for e: Dictionary in s.enemies:
		var delta := Vector2(e.x - origin.x, e.y - origin.y)
		var along := delta.dot(aim)
		if e.hp and along >= 0 and along <= reach and absf(delta.cross(aim)) <= width and in_sight(s, e):
			_skill_hit(s, e, stats.damage + (3 if charged else 0))
			_knock_back(e, aim)
	var end := {"x": origin.x + aim.x * reach, "y": origin.y + aim.y * reach}
	effect(s, "note", origin, end, stats.color, 0.28)
	s.effects.back().charged = charged
	s.sounds.append("cantor-note")


static func _aimed_attack(s: Dictionary, aim: Vector2) -> bool:
	var h: Dictionary = s.hero
	var origin := Vector2(h.x, h.y)
	var targets := _skill_targets(s)
	if aim.is_zero_approx():
		var target: Variant = nearest(h, targets, SEAR_RANGE)
		if not target:
			return false
		aim = Vector2(target.x, target.y) - origin
	aim = Vector2(h.facing, 0) if aim.is_zero_approx() else aim.normalized()

	var hits := false
	var first: Dictionary = {}
	var reach := 140.0
	for e: Dictionary in targets:
		if not e.hp:
			continue
		var delta := Vector2(e.x, e.y) - origin
		var forward := delta.dot(aim)
		match h.kind:
			"warden":
				if delta.length() <= CUT_RANGE and forward >= cos(CUT_ANGLE) * delta.length():
					_skill_hit(s, e, 54 if e.has("snare") else 32)
					hits = true
			"ember":
				if forward >= 0 and forward <= SEAR_RANGE and absf(delta.cross(aim)) <= SEAR_WIDTH:
					var burning := h.has("field") and distance(h.field, e) <= FIREBREAK_RADIUS
					_skill_hit(s, e, 48 if burning else 30)
					hits = true
			"cantor":
				if delta.length() <= reach and forward >= delta.length() * 0.6:
					first = e
					reach = delta.length()
					hits = true
	if not hits:
		return false
	if absf(aim.x) > 0.001:
		h.facing = 1 if aim.x > 0 else -1
	if first:
		_fork(s, first, targets)
		s.sounds.append("spark")
	else:
		var cut: bool = h.kind == "warden"
		var end := origin + aim * (CUT_RANGE if cut else SEAR_RANGE)
		effect(s, "briar" if cut else "sear", h, {"x": end.x, "y": end.y}, hero_data(s).color, 0.36)
		s.sounds.append("hit" if cut else "shoot")
	return true


static func _fork(s: Dictionary, first: Dictionary, targets: Array) -> void:
	var pool := targets.duplicate()
	var from: Dictionary = s.hero
	var target: Variant = first
	var altar := hero_altar(s)
	for i in 4:
		if not target:
			break
		var held := toll_active(s) and _in_toll(s, target, altar)
		effect(s, "fork", from, target, "#84dcff", 0.38)
		_skill_hit(s, target, 38 if held else 23)
		pool.erase(target)
		from = target
		target = nearest(from, pool, 76)


static func _control(s: Dictionary, target: Dictionary) -> void:
	var h: Dictionary = s.hero
	match h.kind:
		"warden":
			effect(s, "snare", target, target, hero_data(s).color, 0.6)
			for e: Dictionary in s.enemies:
				if e.hp and distance(target, e) <= SNARE_RADIUS:
					e.snare = 3.0
					_interrupt(e, 0.4)
			s.sounds.append("crash")
		"ember":
			h.field = {"x": target.x, "y": target.y, "left": 3.0, "tick": 0.0}
			s.sounds.append("spark")
		"cantor":
			h.field = {"x": target.x, "y": target.y, "left": 2.0}
			for e: Dictionary in s.enemies:
				if e.hp and distance(target, e) <= VORTEX_RADIUS:
					_interrupt(e, 0.6)
			s.sounds.append("toll")


static func _advance_field(s: Dictionary, field: Dictionary, dt: float) -> void:
	if s.hero.kind == "ember":
		field.tick -= dt
		if field.tick <= 0.0:
			field.tick += 0.5
			for e: Dictionary in s.enemies:
				if e.hp and distance(field, e) <= FIREBREAK_RADIUS:
					_skill_hit(s, e, 7)
	else:
		for e: Dictionary in s.enemies:
			if not e.hp or e.kind in HEAVY_ENEMIES:
				continue
			var pull := Vector2(field.x - e.x, field.y - e.y)
			if pull.length() > VORTEX_RADIUS or pull.length() <= 10:
				continue
			pull = pull.limit_length(82 * dt)
			slide(s.map, e, pull.x, pull.y, Travel.HOSTILE)
			e.erase("dest")
	field.left -= dt
	if field.left < 0.00001:
		s.hero.erase("field")


static func charge_ultimate(s: Dictionary) -> void:
	if s.hero.charge < ULTIMATE_KILLS:
		s.hero.charge += 1
		if not s.hero.has("ultimate"):
			_announce_ready(s)


static func _announce_ready(s: Dictionary) -> void:
	if s.hero.charge == ULTIMATE_KILLS:
		effect(s, "ready", s.hero, s.hero, "#ffda77", 0.8)
		s.sounds.append("confirm")


static func _ultimate(s: Dictionary) -> String:
	var h: Dictionary = s.hero
	if h.has("ultimate"):
		return "Already active"
	if h.charge < ULTIMATE_KILLS:
		return "Charge  %d / %d" % [h.charge, ULTIMATE_KILLS]
	var stats: Dictionary = ULTIMATES[h.kind]
	var target: Variant = nearest(h, _skill_targets(s), stats.reach)
	if not target:
		return NO_FOE_IN_REACH
	h.charge = 0
	h.ultimate = {"beats": stats.beats, "tick": 0.0}
	if h.kind == "ember":
		h.ultimate.merge({"x": target.x, "y": target.y})
		h.ultimate.tick = METEOR_TIME
	effect(s, "ultimate", h, h, hero_data(s).color, 1.0)
	s.sounds.append("power")
	return ""


static func _ultimate_beat(s: Dictionary, ult: Dictionary) -> void:
	var h: Dictionary = s.hero
	var stats: Dictionary = ULTIMATES[h.kind]
	var color: String = hero_data(s).color
	match h.kind:
		"warden":
			effect(s, "stampede", h, h, color, 0.7)
			heal(h, 15)
			for e: Dictionary in s.enemies:
				if e.hp and distance(h, e) <= STAMPEDE_RADIUS:
					_interrupt(e, 0.55)
					_skill_hit(s, e, 30)
			s.sounds.append("crash")
		"ember":
			effect(s, "meteor", ult, ult, color, 0.52)
			for e: Dictionary in s.enemies:
				if e.hp and distance(ult, e) <= METEOR_RADIUS:
					_skill_hit(s, e, 35)
			var target: Variant = nearest(h, _skill_targets(s), stats.reach)
			if target:
				ult.x = target.x
				ult.y = target.y
			s.sounds.append("hit")
		"cantor":
			effect(s, "requiem", h, h, color, 0.65)
			for e: Dictionary in s.enemies:
				if e.hp and distance(h, e) <= REQUIEM_RADIUS:
					effect(s, "fork", h, e, "#a9f6ff", 0.44)
					_skill_hit(s, e, 21)
			for p: Dictionary in [h] + s.people:
				if p.hp > 0 and p.hp < p.maxHp and distance(h, p) <= REQUIEM_RADIUS:
					heal(p, 12)
					effect(s, "ring", p, p, "#98ffcf")
			s.sounds.append("toll" if ult.beats == stats.beats else "spark")
	ult.beats -= 1
	ult.tick += stats.interval
	if not ult.beats:
		h.erase("ultimate")
		_announce_ready(s)


static func advance_skills(s: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	h.skillOne = maxf(0, h.skillOne - dt)
	h.skillTwo = maxf(0, h.skillTwo - dt)
	for e: Dictionary in s.enemies:
		if e.has("snare"):
			e.snare -= dt
			if e.snare <= 0:
				e.erase("snare")
		if e.kind != "boar" and e.has("stun"):
			e.stun -= dt
			if e.stun <= 0:
				e.erase("stun")
	if h.has("field"):
		_advance_field(s, h.field, dt)
	if h.has("ultimate"):
		h.ultimate.tick -= dt
		if h.ultimate.tick < 0.00001:
			_ultimate_beat(s, h.ultimate)
