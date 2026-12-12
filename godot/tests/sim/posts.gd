extends RefCounted

const Rules = preload("res://sim/rules.gd")


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_orders, _rally, _perimeter, _casualties, _volley]:
		var issue: String = check.call()
		if issue:
			issues.append("%s: %s" % [check.get_method(), issue])
	return issues


static func _camp() -> Dictionary:
	var s := Rules.create_game(42)
	s.stock.stone = 15
	s.stock.wood = 26
	Rules.build(s, "fire", Rules.START)
	Rules.build(s, "tower", {"x": s.hearth.x + 48, "y": s.hearth.y})
	Rules.build(s, "barracks", {"x": s.hearth.x, "y": s.hearth.y - 48})
	Rules.build(s, "tower", {"x": s.hearth.x - 48, "y": s.hearth.y})
	s.hero.x += 48
	return s


static func _orders() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	if not Rules.post_guard(s, tower):
		return "posted an untrained settler"
	Rules.train(s, "guard")
	var guard: Dictionary = s.people[0]
	guard.hp = 60
	s.rally = true
	s.hero.x += 38
	if not Rules.post_guard(s, tower):
		return "posted at a distant tower"
	s.hero.x -= 1
	if not Rules.post_guard(s, tower.duplicate()) or not Rules.post_guard(s, s.hearth):
		return "allowed a foreign or invalid post"
	var stock: Dictionary = s.stock.duplicate()
	if Rules.post_guard(s, tower) or s.rally or Rules.free_guard(s) or guard.post != tower.id or s.stock != stock:
		return "last guard should leave the rally to hold the tower"
	s.hero.x = s.buildings[3].x
	if not Rules.post_guard(s, s.buildings[3]) or Rules.posted_guard(s, s.buildings[3]):
		return "assigned a guard to two towers"
	Rules.train(s, "guard")
	if Rules.post_guard(s, s.buildings[3]) or not is_same(Rules.posted_guard(s, s.buildings[3]), s.people[1]):
		return "second tower did not receive the second guard"
	s.hero.x = tower.x
	stock = s.stock.duplicate()
	if Rules.post_guard(s, tower) or guard.has("post") or guard.kind != "guard" or guard.hp != 60 or s.stock != stock:
		return "recall should preserve training, health and resources"
	Rules.release(s, s.people[1])
	return "demoted guard kept a post" if Rules.posted_guard(s, s.buildings[3]) or s.people[1].has("post") else ""


static func _rally() -> String:
	var s := _camp()
	Rules.train(s, "archer")
	Rules.train(s, "guard")
	s.rally = true
	var tower: Dictionary = s.buildings[1]
	if Rules.post_guard(s, tower) or not s.rally or Rules.mobile_troops(s) != 1:
		return "posting a guard should keep the archer rallied"
	s.hero.x -= 144
	for tick in 100:
		Rules.step(s)
	if Rules.distance(s.people[0], s.hero) > 38 or Rules.distance(s.people[1], tower) > 38:
		return "rally moved the posted guard or left the archer behind"
	s.people[0].hp = 0
	Rules.step(s)
	return "rally persisted after the last mobile troop fell" if s.rally else ""


static func _perimeter() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Rules.train(s, "guard")
	Rules.post_guard(s, tower)
	var guard: Dictionary = s.people[0]
	guard.x = tower.x + 45
	guard.y = tower.y
	var wolf := Rules.actor("wolf", {"x": tower.x + Rules.POST_RADIUS, "y": tower.y}, 50)
	s.enemies = [wolf]
	Rules.fight(s, Rules.STEP)
	if guard.x <= tower.x + 45 or wolf.hp != 37:
		return "guard did not intercept at the limit or tower stopped shooting"
	var x: float = guard.x
	wolf.x = tower.x + Rules.POST_RADIUS + 1
	Rules.fight(s, Rules.STEP)
	return "guard pursued beyond the post" if guard.x >= x else ""


static func _casualties() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Rules.train(s, "guard")
	Rules.post_guard(s, tower)
	var guard: Dictionary = s.people[0]
	s.hero.x -= 100
	guard.x = tower.x
	guard.y = tower.y
	Rules.Bell.reveal(s)
	s.map.bell.status = "armed"
	var king := Rules.actor("brute", guard, 244)
	s.enemies = [king]
	guard.hp = 1
	Rules.step(s)
	if guard.hp != guard.maxHp or not is_same(Rules.posted_guard(s, tower), guard):
		return "the King should strike the guard and the Rain Bell should preserve the post"
	king.cooldown = 0.0
	guard.hp = 1
	Rules.step(s)
	return "fallen guard kept the post" if s.losses != 1 or Rules.posted_guard(s, tower) else ""


static func _volley() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	s.hero.cooldown = 10.0
	s.buildings[3].cooldown = 10.0
	var first := Rules.actor("wolf", {"x": tower.x + 80, "y": tower.y}, 50)
	var second := Rules.actor("wolf", {"x": tower.x + 122, "y": tower.y}, 50)
	var far := Rules.actor("wolf", {"x": tower.x + 123, "y": tower.y}, 50)
	s.enemies = [far, second, first]
	Rules.fight(s, 0)
	if first.hp != 37 or second.hp != 50 or far.hp != 50:
		return "ordinary Watchtower should fire once at the nearest raider"

	tower.level = 2
	tower.cooldown = 0.0
	s.effects.clear()
	s.sounds.clear()
	Rules.fight(s, 0)
	Rules.fight(s, 0)
	if first.hp != 24 or second.hp != 37 or far.hp != 50:
		return "two perches should hit two different targets once per volley"
	if s.sounds != ["shoot"] or s.effects.size() != 2 or tower.cooldown != Rules.BUILDINGS.tower.delay:
		return "a volley needs two bolts, one sound and one normal cooldown"

	second.hp = 0
	tower.cooldown = 0.0
	Rules.fight(s, 0)
	if first.hp != 11 or far.hp != 50:
		return "a lone target in range should take only one hit"
	s.hero.kind = "ember"
	s.tech = [0, 1]
	tower.boost = 10.0
	tower.cooldown = 0.0
	Rules.fight(s, 0)
	if first.hp or far.hp != 37 or tower.cooldown != Rules.BUILDINGS.tower.delay / 1.75:
		return "Far sight or Overfire did not carry over to the whole volley"

	tower.kind = "shrine"
	tower.cooldown = 0.0
	second.hp = 50
	s.enemies.append(second)
	Rules.fight(s, 0)
	return "Night Spire fired a second bolt" if second.hp != 18 or far.hp != 37 else ""
