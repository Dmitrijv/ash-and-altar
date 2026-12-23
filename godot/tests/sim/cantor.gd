extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_circles, _overlap, _attacks, _sanctuary]:
		var issue: String = check.call()
		if issue:
			issues.append("%s: %s" % [check.get_method(), issue])
	return issues


static func _camp() -> Dictionary:
	var s := Rules.create_game(42, "cantor")
	Rules.build(s, "fire", s.hero)
	s.stock.stone = 4
	s.tech = [Rules.Tech.ORIGIN]
	Fixtures.build(s, "hall", {"x": s.hearth.x + 48, "y": s.hearth.y})
	s.sounds.clear()
	s.hero.cooldown = 10.0
	return s


static func _circles() -> String:
	var s := _camp()
	var altar := Rules.hero_altar(s)
	if not altar or Rules.defense_range(s, "hall"):
		return "expected a non-attacking Bell Altar"
	s.hero.x -= 160
	var hero := Rules.actor("wolf", {"x": s.hero.x + 72, "y": s.hero.y}, 43)
	var echo := Rules.actor("wolf", {"x": altar.x + 96, "y": altar.y}, 43)
	var far := Rules.actor("wolf", {"x": altar.x + 120, "y": altar.y}, 43)
	var hearth := Rules.actor("wolf", {"x": s.hearth.x, "y": s.hearth.y + 119}, 43)
	s.enemies = [hero, echo, far, hearth]
	if Rules.cast(s) or s.hero.power != 24 or not Rules.cast(s) or s.sounds != ["toll"]:
		return "expected one Toll and a 24s cooldown"
	Rules.fight(s, Rules.STEP)
	if hero.moving or echo.moving or not far.moving or not hearth.moving or echo.hp != 43:
		return "Toll should stop movement only near the Cantor and altar"
	s.tech.append(1)
	Rules.fight(s, Rules.STEP)
	if far.moving or not hearth.moving:
		return "Far echoes should widen the altar circle"
	s.tech = [0, 1, 2, 3]
	Rules.fight(s, Rules.STEP)
	return "Last peal missed the hearth" if hearth.moving else ""


static func _overlap() -> String:
	var s := _camp()
	s.tech = [0, 1, 2, 3]
	s.hero.hp = 75
	var wolf := Rules.actor("wolf", {"x": s.hero.x + 85, "y": s.hero.y}, 43)
	s.enemies.append(wolf)
	Rules.cast(s)
	if s.hero.hp != 75 or s.hero.boost or s.hearth.boost or wolf.hp != 43:
		return "Toll inherited another hero's power"
	for tick in 119:
		Rules.step(s)
		if wolf.moving or wolf.x != s.hero.x + 85:
			return "Toll ended early"
	Rules.step(s)
	if not wolf.moving or Rules.toll_active(s):
		return "overlapping circles must expire together at four seconds"
	return ""


static func _attacks() -> String:
	var s := Rules.create_game(42, "cantor")
	Rules.build(s, "fire", s.hero)
	for p in s.people:
		p.x -= 180
	var wraith := Rules.actor("wraith", {"x": s.hero.x + 50, "y": s.hero.y}, 54)
	var king := Rules.actor("brute", {"x": s.hero.x - 38, "y": s.hero.y}, 244)
	s.enemies = [wraith, king]
	Rules.cast(s)
	Rules.fight(s, Rules.STEP)
	if not wraith.has("windup") or s.hero.hp != s.hero.maxHp or s.hearth.hp != s.hearth.maxHp - 19:
		return "a halted wraith or King failed to attack in reach"
	king.x -= 1
	king.cooldown = 0.0
	Rules.fight(s, Rules.STEP)
	if king.moving or king.cooldown:
		return "the King advanced or attacked beyond his reach"
	return ""


static func _sanctuary() -> String:
	var s := _camp()
	s.hero.x -= 180
	var altar := Rules.hero_altar(s)
	var p: Dictionary = s.people[0]
	p.y = altar.y
	s.people = [p]
	# Victim, distance from altar, research, expected damage. Toll is idle.
	for sample in [
		["guard", 96, [0], 7], ["guard", 96, [0, 2], 5.25], ["archer", 97, [0, 2], 7],
		["archer", 120, [0, 1, 2], 5.25], ["priest", 48, [0, 2], 5.25], ["settler", 48, [0, 1, 2], 7],
	]:
		p.kind = sample[0]
		if p.kind == "priest":
			Rules.prepare_priest(p, 1)
		p.x = altar.x + sample[1]
		s.tech = sample[2]
		s.enemies = [Rules.actor("wolf", p, 43)]
		var before: float = p.hp
		Rules.fight(s, Rules.STEP)
		if before - p.hp != sample[3]:
			return "wrong Sanctuary damage for %s" % [sample]
	return ""
