extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_waves, _aura, _death, _toll]:
		var issue: String = check.call()
		if issue:
			issues.append("%s: %s" % [check.get_method(), issue])
	return issues


static func _camp(hero := "warden") -> Dictionary:
	var s := Rules.create_game(42, hero)
	Rules.build(s, "fire", s.hero)
	for p in s.people:
		p.x = s.hearth.x - 100
	return s


static func _waves() -> String:
	var s := _camp()
	for day in [1, 2, 3, 4]:
		s.day = day
		s.clock = 45.0
		s.enemies.clear()
		Rules.spawn_raid(s, mini(3, day))
		if s.enemies.any(func(e): return e.kind == "herald"):
			return "daylight raids should have no Herald"
		for boss in [false, true]:
			s.clock = Rules.SECOND_WAVE if boss else Rules.DUSK
			s.enemies.clear()
			s.sounds.clear()
			var count: int = day * 2 if boss else day + 1
			var before: int = s.rng
			var message: String = s.message
			Rules.spawn_raid(s, count, boss and day >= 3)
			if s.sounds or s.message != message:
				return "a wave was announced without a lookout"
			if s.enemies.size() != count:
				return "the Herald changed wave size"
			if day < 3:
				if s.enemies.any(func(e): return e.kind == "herald"):
					return "the Herald arrived before Night 3"
				continue
			var herald: Dictionary = s.enemies[1]
			if herald.kind != "herald" or herald.hp != Rules.UNITS.herald.health:
				return "wrong Herald position or health"
			if s.enemies[0].kind != ("brute" if boss else "wolf") or s.enemies[2].kind != ("husk" if boss else "wolf"):
				return "the Herald displaced a King or its escort"
			if not Rules.herald_near(Rules.heralds(s.enemies), s.enemies[4 if boss else 0]):
				return "wolves started outside the banner's reach"
			if s.rng != before:
				return "the Herald consumed extra randomness"
	return ""


static func _aura() -> String:
	var s := _camp()
	var wolf := Rules.actor("wolf", {"x": s.hearth.x + 96, "y": s.hearth.y}, 57)
	var herald := Rules.actor("herald", {"x": wolf.x + Rules.HERALD_RADIUS, "y": wolf.y}, 68)
	s.enemies = [wolf, herald]
	var banners := Rules.heralds(s.enemies)
	if not Rules.herald_near(banners, wolf) or Rules.herald_near(banners, herald):
		return "the banner should affect only wolves, including at the boundary"
	herald.x += 1
	if Rules.herald_near(banners, wolf):
		return "the banner reached too far"
	herald.x -= 1
	s.enemies.append(herald.duplicate())
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.herald_near(Rules.heralds(s.enemies), s.enemies[0]):
		return "reloading lost the Herald or its aura"
	Rules.fight(s, Rules.STEP)
	var stride: float = wolf.x - s.enemies[0].x
	return "overlapping banners should grant 35% speed once" if not is_equal_approx(stride, 35 * 1.35 * Rules.STEP) else ""


static func _death() -> String:
	var s := _camp()
	var wolf := Rules.actor("wolf", {"x": s.hearth.x + 96, "y": s.hearth.y}, 57)
	var herald := Rules.actor("herald", {"x": s.hearth.x + 20, "y": s.hearth.y}, Rules.HEROES.warden.damage)
	s.enemies = [wolf, herald]
	var x: float = wolf.x
	Rules.fight(s, Rules.STEP, {"attack": "release", "aim": Vector2.RIGHT})
	if herald.hp or s.kills != 1 or not is_equal_approx(x - wolf.x, 35 * Rules.STEP):
		return "the Warden's killing blow should end the bonus before this wolf moves"
	return ""


static func _toll() -> String:
	var s := _camp("cantor")
	s.hero.cooldown = 10.0
	var wolf := Rules.actor("wolf", {"x": s.hearth.x + 90, "y": s.hearth.y}, 57)
	var herald := Rules.actor("herald", {"x": s.hearth.x + 65, "y": s.hearth.y}, 68)
	s.enemies = [wolf, herald]
	Rules.cast(s)
	Rules.fight(s, Rules.STEP)
	if wolf.moving or herald.moving:
		return "Toll should stop the Herald and its wolves"
	wolf.x = s.hero.x + 16
	Rules.fight(s, Rules.STEP)
	if s.hero.hp != s.hero.maxHp - 7 or wolf.cooldown != 1.2:
		return "a halted wolf in reach should attack at its ordinary strength and cadence"
	return ""
