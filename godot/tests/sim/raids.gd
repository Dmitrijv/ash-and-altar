extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_warning, _split, _king]:
		var issue: String = check.call()
		if issue:
			issues.append("%s: %s" % [check.get_method(), issue])
	return issues


static func _warning() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", Rules.START)
	s.clock = 35.0
	s.waves = [{"time": 45.0, "count": 3}]
	if Rules.raid_warning(s):
		return "day one must remain unchanged"
	s.day = 2
	s.clock -= Rules.STEP
	if Rules.raid_warning(s):
		return "daylight warning too early"
	s.clock = 35.0
	if Rules.raid_warning(s).get("seconds") != 10:
		return "missing ten second warning"
	s.clock = 44.99
	if Rules.raid_warning(s).get("seconds") != 1:
		return "warning ended before raid"
	Rules.step(s)
	if Rules.raid_warning(s) or s.enemies.size() != 3:
		return "warning must end on arrival"
	return ""


static func _split() -> String:
	for seed in [42, 9]:
		var s := Rules.create_game(seed)
		var shore: bool = seed == 9
		Rules.build(s, "fire", {"x": 1860, "y": 1356} if shore else Rules.START)
		s.day = 2
		s.clock = Rules.DUSK
		s.waves = [{"time": Rules.DUSK + 18, "count": 5}]
		var forecast := Rules.raid_warning(s)
		if forecast.get("seconds") != 18 or forecast.positions.size() != 5 or s.rng != seed:
			return "forecast at dusk must be complete and leave RNG unchanged"
		var positions: Array = forecast.positions
		var separation := Rules.distance(positions[0], positions[3])
		if (shore and not (400 < separation and separation < 500)) or (not shore and separation < 543):
			return "expected opposing fronts or widest viable shore approach"
		Rules.random(s)
		s = Saves.decode_run(Saves.encode_run(s))
		if not s or Rules.raid_warning(s).positions != positions:
			return "wind, weather or reload changed the forecast"
		var control := {"rng": s.rng}
		for i in 11:
			Rules.random(control)
		Rules.spawn_raid(s, 5)
		if s.rng != control.rng or s.enemies.size() != 5:
			return "split raid changed RNG consumption or enemy count"
		for i in 5:
			var e: Dictionary = s.enemies[i]
			if e.kind != ("wraith" if i == 2 else "wolf") or not Rules.land(s.map, e.x, e.y):
				return "invalid composition or spawn tile"
			if Rules.distance(e, positions[i]) > 0.001 or Rules.distance(e, positions[0 if i < 3 else 3]) > 25:
				return "spawn missed its forecast group"
	return ""


static func _king() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", Rules.START)
	s.day = 3
	var king := Rules.actor("brute", {"x": s.hearth.x + 100, "y": s.hearth.y}, 244)
	s.enemies.append(king)
	var worker: Dictionary = s.people[0]
	var archer: Dictionary = s.people[1]
	archer.kind = "archer"
	for p in [worker, archer]:
		p.x = king.x
		p.y = king.y
	Rules.fight(s, Rules.STEP)
	if not king.moving or king.attack or worker.hit or archer.hit:
		return "workers and archers must not draw the King"

	var guard: Dictionary = s.people[2]
	guard.kind = "guard"
	guard.x = king.x - 20
	guard.y = king.y
	guard.hp = 19
	Rules.fight(s, Rules.STEP)
	if king.moving or guard.hp:
		return "guard did not stop the King and take his strike"
	Rules.fight(s, Rules.STEP)
	if not king.moving:
		return "King stopped at a fallen guard"
	s.hero.x = king.x - 25
	king.cooldown = 0.0
	Rules.fight(s, Rules.STEP)
	if king.moving or not s.hero.hit:
		return "hero failed to intercept"
	s.hero.x = s.hearth.x
	Rules.fight(s, Rules.STEP)
	if not king.moving:
		return "King stopped after hero withdrew"
	king.x = s.hearth.x + 38
	king.cooldown = 0.0
	s.hero.x = king.x
	Rules.fight(s, Rules.STEP)
	if s.hearth.hp != s.hearth.maxHp - 19:
		return "hearth must take priority in range"
	return ""
