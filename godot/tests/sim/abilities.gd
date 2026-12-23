extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var issues := run()
	for issue in issues:
		printerr(issue)
	if not issues:
		print("Passed hero abilities, knockback, interrupts, kill charge and active combat saves.")
		quit(0)


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_sweep, _knockback, _resistance, _guard, _bolt, _flight, _note,
			_charge, _cut, _sear, _fork, _sight, _resume]:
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


static func _release(s: Dictionary, charged := false) -> void:
	if charged:
		for i in roundi(Rules.DRAW_TIME / Rules.STEP):
			Rules.step(s, {"x": 0, "y": 0, "attack": "hold", "aim": Vector2.RIGHT})
	Rules.step(s, {"x": 0, "y": 0, "attack": "release", "aim": Vector2.RIGHT})


static func _sweep() -> String:
	var s := _camp("warden")
	s.hero.cooldown = 0.0
	var front := _foe(s, 36, 0, "wraith")
	var back := _foe(s, -15)
	Rules.step(s)
	if front.hp != 250 or back.hp != 250 or s.hero.cooldown:
		return "the hero attacked without input"
	_release(s)
	_release(s)
	if front.hp != 234 or back.hp != 250:
		return "tap ignored aim or recovery"
	s.hero.cooldown = 0.0
	var side := _foe(s, 22, 46, "wraith")
	_release(s, true)
	if s.sounds.count("charge-ready") != 1 or s.sounds.count("sweep") != 2:
		return "expected one ready chime and one sweep per release"
	if front.hp != 202 or side.hp != 218 or back.hp != 250 or front.has("windup") or not front.get("stun"):
		return "charged sweep did not reach the flank and interrupt the cast"
	return ""


static func _knockback() -> String:
	var s := _camp("warden")
	s.hero.cooldown = 0.0
	var wolf := _foe(s, 30)
	wolf.facing = -1
	var x: float = wolf.x
	_release(s)
	if wolf.x != x + 3 or wolf.facing != -1 or wolf.moving:
		return "the wolf should recoil without turning or walking"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not saved.enemies[0].has("knockback"):
		return "lost knockback in a save"
	for offset in [5, 6]:
		Rules.step(s)
		Rules.step(saved)
		if wolf.x != x + offset or wolf.x != saved.enemies[0].x:
			return "knockback did not slow down identically after loading"
	Rules.step(s)
	if wolf.x >= x + 6 or wolf.has("knockback"):
		return "the wolf did not resume pursuit"
	wolf.knockback = {"x": Rules.CHARGED_KNOCKBACK_SPEED, "y": Rules.CHARGED_KNOCKBACK_SPEED}
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted excessive knockback"
	return ""


static func _resistance() -> String:
	var s := _camp("warden")
	s.hero.cooldown = 0.0
	s.hero.drawTime = Rules.DRAW_TIME
	var open := _foe(s, 20)
	var rooted := _foe(s, 25)
	rooted.snare = 1.0
	var king := _foe(s, 30, 0, "brute")
	var blocked := _foe(s, 35)
	s.map.structures[Rules._index(s.map, blocked.x + 1, blocked.y)] = {"kind": "wood_gate"}
	_release(s)
	for tick in 4:
		Rules.step(s)
	if open.x != s.hero.x + 35 or open.has("knockback"):
		return "charged sweep should push a free wolf 15 pixels"
	if rooted.x != s.hero.x + 25 or king.x != s.hero.x + 30 or blocked.x != s.hero.x + 35:
		return "knockback ignored a root, the King's weight or a closed gate"
	return ""


static func _guard() -> String:
	var s := _camp("warden")
	var guard: Dictionary = s.people[0]
	Rules._equip(guard, "guard")
	guard.x = s.hero.x
	guard.y = s.hero.y
	var wolf := _foe(s, 24)
	var x: float = wolf.x
	Rules.step(s)
	Rules.step(s)
	if wolf.x != x + 3 or wolf.has("knockback"):
		return "guard strike should give a short shove"

	guard.cooldown = 0.0
	guard.x = s.hero.x + 3
	s.hero.cooldown = 0.0
	s.hero.drawTime = Rules.DRAW_TIME
	x = wolf.x
	_release(s)
	for tick in 4:
		Rules.step(s)
	if guard.cooldown <= 0 or wolf.x != x + 15:
		return "a simultaneous guard strike should not exceed the charged push"
	return ""


static func _bolt() -> String:
	var s := _camp("ember")
	s.hero.cooldown = 0.0
	s.tech = [Rules.Tech.ORIGIN, Rules.Tech.OATH]
	var far := _foe(s, 90, 0, "wraith")
	var front := _foe(s, 60, 0, "wraith")
	var back := _foe(s, -20, 0, "wraith")
	_release(s)
	if front.hp != 250:
		return "the bolt hit before arriving"
	for i in 5:
		Rules.step(s)
	if front.hp != 226 or far.hp != 250 or back.hp != 250:
		return "a tap must hit the first foe in its path with Hot coals"
	if front.x <= s.hero.x + 60 or not front.has("windup"):
		return "a bolt should push the wraith without interrupting its cast"
	_foe(s, front.x - s.hero.x, 24, "wraith")
	s.hero.cooldown = 0.0
	_release(s, true)
	Rules.step(s)
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not saved.hero.has("bolt"):
		return "lost firebolt in flight"
	for i in 9:
		Rules.step(saved)
	if saved.enemies[0].hp != 214 or saved.enemies[1].hp != 190 or saved.enemies[2].hp != 250 or saved.hero.has("bolt"):
		return "charged bolt must burst once on contact"
	if saved.enemies[1].x <= front.x or saved.enemies[3].y <= s.hero.y + 24:
		return "the blast should push the direct hit forward and the flank outward"
	s.hero.bolt.dx = 7
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted invalid bolt direction"
	return ""


static func _flight() -> String:
	var s := _camp("ember")
	s.hero.cooldown = 0.0
	var wolf := _foe(s, 36)
	_release(s)
	Rules.step(s)
	wolf.x = s.hero.x + Rules.BOLT_SPEED * Rules.STEP - 1
	Rules.step(s)
	if wolf.hp != 238 or s.hero.has("bolt"):
		return "a foe crossing the moving tip slipped through"
	s.enemies.clear()
	s.hero.cooldown = 0.0
	s.hero.boost = 10.0
	_release(s, true)
	var flank := _foe(s, 142, 25, "wraith")
	var miss := _foe(s, 142, -48, "wraith")
	for i in 9:
		Rules.step(s)
	if flank.hp != 226 or miss.hp != 250 or s.hero.has("bolt") or s.hero.cooldown > 0.00001:
		return "a boosted bolt must detonate at maximum range before the next release"
	return ""


static func _note() -> String:
	var s := _camp("cantor")
	s.hero.cooldown = 0.0
	var near := _foe(s, 35, 0, "wraith")
	var far := _foe(s, 85, 0, "wraith")
	var side := _foe(s, 60, 24, "wraith")
	_release(s, true)
	if near.hp != 235 or far.hp != 235 or side.hp != 250:
		return "note did not pierce the line"
	if near.x <= s.hero.x + 35 or far.x <= s.hero.x + 85 or side.x != s.hero.x + 60:
		return "only foes in the note's path should be pushed"
	s.hero.y += 40
	far.y += 28
	side.y -= 24
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not saved.hero.has("echo"):
		return "lost delayed note"
	for i in 20:
		Rules.step(saved)
	if saved.enemies[0].hp != 220 or saved.enemies[1].hp != 235 or saved.enemies[2].hp != 235 or saved.hero.has("echo"):
		return "echo should hit the original lane once, even after moving"
	return ""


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
