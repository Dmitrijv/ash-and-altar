extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var issues := run()
	for issue in issues:
		printerr(issue)
	if not issues:
		print("Passed hero abilities, interrupts, kill charge and active combat saves.")
		quit(0)


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_charge, _cut, _sear, _fork, _sight, _resume]:
		var error: String = check.call()
		if error:
			issues.append("%s: %s" % [check.get_method(), error])
	return issues


static func _camp(kind: String) -> Dictionary:
	var s := Rules.create_game(42, kind)
	Rules.build(s, "fire", s.hero)
	s.hero.cooldown = 10.0
	return s


static func _foe(s: Dictionary, x: float, y := 0.0, kind := "wolf") -> Dictionary:
	var enemy := Rules.actor(kind, {"x": s.hero.x + x, "y": s.hero.y + y}, 250)
	s.enemies.append(enemy)
	return enemy


static func _charge() -> String:
	var s := Rules.create_game(42)
	for slot in 4:
		if not Rules.use_skill(s, slot):
			return "cast before settlement"
	Rules.build(s, "fire", s.hero)
	if not Rules.use_skill(s, 0) or not Rules.use_skill(s, 1) or s.hero.skillOne or s.hero.skillTwo:
		return "an empty cast spent a cooldown"
	for i in Rules.ULTIMATE_KILLS - 1:
		_foe(s, 36).hp = 1
	if Rules.use_skill(s, 0) or not Rules.use_skill(s, 0):
		return "first attack or cooldown gate"
	Rules.step(s)
	Rules.step(s)
	if s.hero.charge != Rules.ULTIMATE_KILLS - 1 or not Rules.use_skill(s, 3):
		return "charge must count each defeat exactly once"
	for i in 3:
		_foe(s, 36).hp = 0
	Rules.step(s)
	if s.hero.charge != Rules.ULTIMATE_KILLS or not Rules.use_skill(s, 3) or s.hero.charge != Rules.ULTIMATE_KILLS:
		return "cap charge and keep it when no living foe is in reach"
	for i in Rules.ULTIMATE_KILLS:
		_foe(s, 36).hp = 10
	if Rules.use_skill(s, 3) or s.hero.charge or not Rules.use_skill(s, 3):
		return "ultimate must spend one full charge"
	Rules.step(s)
	if s.hero.charge != Rules.ULTIMATE_KILLS or not s.hero.has("ultimate") or not Rules.use_skill(s, 3):
		return "a kill streak should refill the meter without stacking ultimates"
	for tick in 50:
		Rules.step(s)
	if s.hero.has("ultimate") or not s.effects.any(func(fx): return fx.kind == "ready"):
		return "missing ready cue after the last hit"
	return ""


static func _cut() -> String:
	var s := _camp("warden")
	var front := _foe(s, 36, 0, "wraith")
	var side := _foe(s, 20, 38)
	var rear := _foe(s, -65)
	Rules.step(s)
	if not front.has("windup") or Rules.use_skill(s, 1) or front.has("windup") or not side.has("snare"):
		return "Snare did not interrupt the pack"
	if Rules.use_skill(s, 0, {"x": 1, "y": 0}) or front.hp != 196 or side.hp != 196 or rear.hp != 250:
		return "Briar Cut arc or snare bonus"
	var x: float = front.x
	for tick in 40:
		Rules.step(s)
	if front.x != x or s.hero.hp != s.hero.maxHp:
		return "cancelled attack landed or root broke early"
	return ""


static func _sear() -> String:
	var s := _camp("ember")
	var near := _foe(s, 42)
	var far := _foe(s, 148)
	var side := _foe(s, 50, 23)
	if Rules.use_skill(s, 1) or Rules.use_skill(s, 0):
		return "failed to cast Firebreak and Sear together"
	if near.hp != 202 or far.hp != 220 or side.hp != 250:
		return "piercing line or burning bonus"
	Rules.step(s)
	if near.hp != 195 or side.hp != 243 or far.hp != 220:
		return "Firebreak burned outside its circle"
	return ""


static func _fork() -> String:
	var s := _camp("cantor")
	var near := _foe(s, 44)
	var far := _foe(s, 110)
	var isolated := _foe(s, -90)
	if Rules.use_skill(s, 1) or Rules.use_skill(s, 2) or Rules.use_skill(s, 0):
		return "failed to combine Vortex, Toll and Fork"
	if near.hp != 212 or far.hp != 227 or isolated.hp != 250:
		return "chain jumped too far, repeated a foe or missed the Toll bonus"
	Rules.step(s)
	if far.x >= s.hero.x + 110:
		return "Vortex did not draw the distant foe in"
	return ""


static func _sight() -> String:
	var s := _camp("ember")
	s.clock = Rules.DUSK
	s.hero.x += 120
	s.hero.charge = Rules.ULTIMATE_KILLS
	_foe(s, 149)
	for slot in [0, 1, 3]:
		if Rules.use_skill(s, slot) != Rules.NO_FOE_IN_REACH:
			return "an unseen foe gave away its position"
	s.people[0].x = s.hero.x + 90
	if Rules.use_skill(s, 3):
		return "the hero should share a settler's sight"
	return ""


static func _resume() -> String:
	for kind: String in Rules.HEROES:
		var s := _camp(kind)
		var foe := _foe(s, 62, 0, "wraith")
		s.hero.hp = 80
		s.hero.charge = Rules.ULTIMATE_KILLS
		if Rules.use_skill(s, 1) or Rules.use_skill(s, 0) or Rules.use_skill(s, 3):
			return "could not start combo as " + kind
		for i in 7:
			Rules.step(s)
		var saved := Saves.decode_run(Saves.encode_run(s))
		if not saved or saved.hero.charge or not saved.hero.has("ultimate"):
			return "lost mid-cast state as " + kind
		for i in 100:
			Rules.step(s)
			Rules.step(saved)
		if s.hero.has("ultimate") or saved.hero.has("ultimate") or saved.hero.has("field") \
				or s.kills != saved.kills or s.hero.hp != saved.hero.hp or s.hero.charge != saved.hero.charge \
				or s.hero.skillTwo != saved.hero.skillTwo or s.enemies.size() != saved.enemies.size() \
				or (foe.hp > 0 and foe.hp != saved.enemies[0].hp):
			return "diverged after reload as " + kind
		if foe.hp > 150 or (kind != "ember" and s.hero.hp <= 80):
			return "ultimate lost its damage or healing as " + kind
		s.hero.charge = Rules.ULTIMATE_KILLS + 1
		if Saves.decode_run(Saves.encode_run(s)):
			return "accepted impossible charge"
	return ""
