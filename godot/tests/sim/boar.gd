extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Boar = Rules.Boar


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed wounded hunter checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_timing, _approach, _rescue, _charge, _prayer]:
		var error: Variant = check.call()
		if error == null or error:
			errors.append("Hunter %s: %s" % [check.get_method(), error])
	return errors


static func _camp() -> Dictionary:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	return s


static func _timing() -> String:
	var s := _camp()
	s.day = 3
	s.clock = Rules.DUSK - 50
	Rules.step(s)
	if s.enemies:
		return "natural chase too close to dusk"
	s.clock = 90
	s.waves = [{"time": 140, "count": 3}]
	Rules.step(s)
	if s.enemies:
		return "natural chase too close to a daylight wave"
	s.waves.clear()
	Rules.spawn_raid(s, 1)
	Rules.step(s)
	if s.enemies.size() != 1 or Boar.active(s):
		return "natural chase during combat"
	if Rules.trigger_hunter(s) or not Boar.active(s) or s.enemies.size() != 2:
		return "console chase did not preserve the active raid"
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed or not Boar.active(resumed) or resumed.enemies.size() != 2:
		return "lost the chase or raid after reload"
	var hunter: Dictionary = resumed.visitors[0]
	hunter.hp = 1
	resumed.enemies[1].x = hunter.x
	resumed.enemies[1].y = hunter.y
	Rules.step(resumed)
	if resumed.visitors:
		return "hunter survived a lethal raid hit"
	if not Rules.trigger_migrants(resumed) or resumed.visitors:
		return "migrants joined an active chase after losing the hunter"
	if not Rules.trigger_hunter(resumed) or resumed.enemies.size() != 2:
		return "started a duplicate chase after losing the hunter"
	return ""


static func _approach() -> String:
	var s := _camp()
	s.day = 3
	s.clock = 60.0
	s.elapsed = 2 * Rules.CYCLE + s.clock
	s.nextWeather = s.elapsed + Rules.CYCLE
	s.nextVisitor = s.nextWeather
	s.quietUntil = s.elapsed + 2 * Rules.STEP
	Rules.step(s)
	if s.enemies or s.visitors:
		return "chase broke the quiet interval"
	Rules.step(s)
	if not Boar.active(s) or s.visitors.size() != 1 or Rules.waiting(s) or s.rng != s.seed:
		return "expected one wounded runner without a recruitment prompt or RNG draw"
	var early := Saves.decode_run(Saves.encode_run(s))
	if not early or early.wildlife.size() != Rules.herd_size(early.map) + Boar.FLEEING_ANIMALS:
		return "lost the fleeing deer"
	for tick in 450:
		Rules.step(s)
		if s.enemies[0].attack > 0:
			break
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed or not resumed.enemies[0].has("charge"):
		return "lost the locked charge"
	var invalid := s.duplicate(true)
	invalid.enemies[0].charge.left = -1
	if Saves.decode_run(Saves.encode_run(invalid)):
		return "accepted a charge with negative distance left"
	for tick in 1200:
		var defend := {"x": 0, "y": 0, "attack": "release"} if tick % 16 == 0 and not s.visitors else Rules.STILL
		Rules.step(s, defend)
		Rules.step(resumed, defend)
		if not s.enemies:
			break
	if s.enemies or s.visitors or s.kills != 1 or not s.map.carts.has("boar"):
		return "an unopposed boar should catch the hunter and leave a carcass when slain"
	if resumed.visitors or resumed.enemies or resumed.kills != s.kills or resumed.map.carts != s.map.carts:
		return "resuming during windup changed the outcome"
	if not Rules.trigger_hunter(s) or s.enemies:
		return "a second boar entered the valley"
	return ""


static func _rescue() -> String:
	var s := _camp()
	if Rules.trigger_hunter(s):
		return "could not start a chase"
	var boar: Dictionary = s.enemies[0]
	var hunter: Dictionary = s.visitors[0]
	for tick in 600:
		var delta := Vector2(boar.x - s.hero.x, boar.y - s.hero.y)
		var move := delta.normalized() if tick > 40 and delta.length() > 19 else Vector2.ZERO
		var input := {"x": move.x, "y": move.y}
		if delta.length() <= Rules.hero_data(s).range and not s.hero.cooldown:
			input.attack = "release"
			input.aim = delta
		Rules.step(s, input)
		if not s.enemies:
			break
	if s.enemies or not hunter.hp or s.hero.hp == s.hero.maxHp:
		return "intercepting the charge should shield the hunter"
	for tick in 450:
		Rules.step(s)
		if hunter.waiting:
			break
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.waiting(s) or not s.visitors[0].has("hunter"):
		return "survivor did not reach shelter or survive a reload"
	hunter = s.visitors[0]
	s.stock.food = 0.0
	if not Rules.enlist(s, hunter):
		return "enlisted without food"
	s.stock.food = 3.0
	for i in 2:
		Rules.add_settler(s, s.hearth)
	if not Rules.enlist(s, hunter) or s.stock.food != 3:
		return "full beds did not protect the enlistment cost"
	s.people.pop_back()
	if Rules.enlist(s, hunter) or not s.people.back().veteran or s.people.back().kind != "archer":
		return "rescued archer could not enlist"
	var cart: Dictionary = s.map.carts.boar
	var available: Array = s.people
	s.people = [available[0]]
	if not Rules.Cart.dispatch(s, cart) or s.people[0].job or cart.has("pusher"):
		return "a lone settler should not lift the boar"
	s.people = available
	if Rules.Cart.dispatch(s, cart):
		return "could not send a crew"
	for tick in 600:
		Rules.step(s)
		if cart.rolled > 12:
			break
	if not cart.rolled or not cart.has("trail") or s.stock.food:
		return "meat must travel on the cart before delivery"
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed:
		return "could not resume the haul"
	for tick in 900:
		Rules.step(s)
		Rules.step(resumed)
		if not cart.has("trail"):
			break
	if cart.has("trail") or s.stock.food != 24 or s.stock.wood != Rules.STARTING_STOCK.wood or s.stock != resumed.stock:
		return "expected one food delivery and no salvaged timber"
	return ""


static func _charge() -> String:
	var s := _camp()
	Rules.trigger_hunter(s)
	var boar: Dictionary = s.enemies[0]
	var tree: Dictionary = Rules.find_work(s, "wood")
	boar.x = tree.x - 13
	boar.y = tree.y
	boar.charge = {"dx": 1.0, "dy": 0.0, "left": Boar.RUN, "smashed": false}
	Boar.pursue(s, boar, [], false)
	if boar.stun != Boar.STUN or boar.has("charge"):
		return "tree failed to stop a charge"
	boar.stun = 0.0
	boar.x = s.hero.x + 90
	boar.y = s.hero.y
	boar.charge = {"dx": 1.0, "dy": 0.0, "left": Boar.RUN, "smashed": false}
	s.hero.x = boar.x + 8
	s.hero.dash = 0.15
	s.buildings.append({"kind": "house", "x": boar.x + 12, "y": boar.y})
	for tick in 3:
		Boar.pursue(s, boar, [s.hero], false)
	if s.stock.wood != Rules.STARTING_STOCK.wood - 1 or s.hero.hp != s.hero.maxHp:
		return "a dodge protects the hero, a building costs timber only once"
	return ""


static func _prayer() -> String:
	var s := _camp()
	s.stock.stone = 7
	if Fixtures.build(s, "chapel", Rules.suggested_site(s, "chapel")) or Rules.train(s, "priest"):
		return "could not staff the Chapel"
	Rules.trigger_hunter(s)
	var p: Dictionary = s.people[0]
	var spot := Rules.prayer_spot(Rules.chapel(s), 0)
	p.x = spot.x
	p.y = spot.y
	p.mana = 1.5
	p.prayerSlot = 0
	var boar: Dictionary = s.enemies[0]
	boar.x = p.x - 6
	boar.y = p.y
	boar.charge = {"dx": 1.0, "dy": 0.0, "left": Boar.RUN, "smashed": false}
	Boar.pursue(s, boar, [p], false)
	if p.hp == p.maxHp or not Saves.decode_run(Saves.encode_run(s)):
		return "hitting a praying priest invalidated the prayer slot"
	return ""
