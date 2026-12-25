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
	for check in [_watch, _timing, _approach, _rescue, _charge, _prayer]:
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
	if s.enemies or s.visitors or s.has("watchOwed") or s.kills != 1 or not s.map.carts.has("boar"):
		return "an unopposed boar should catch the hunter and leave a carcass when slain"
	if resumed.visitors or resumed.enemies or resumed.kills != s.kills or resumed.map.carts != s.map.carts:
		return "resuming during windup changed the outcome"
	if not Rules.trigger_hunter(s) or s.enemies:
		return "a second boar entered the valley"
	return ""


static func intercept(s: Dictionary) -> String:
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
	return "" if hunter.waiting else "hunter did not reach shelter"


static func _rescue() -> String:
	var s := _camp()
	if Rules.trigger_hunter(s) or intercept(s):
		return "could not rescue the hunter"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.waiting(s) or not s.visitors[0].has("hunter"):
		return "survivor did not reach shelter or survive a reload"
	var hunter: Dictionary = s.visitors[0]
	s.stock.food = 0.0
	if not Rules.enlist(s, hunter):
		return "enlisted without food"
	s.stock.food = 3.0
	for i in 2:
		Rules.add_settler(s, s.hearth)
	if not Rules.enlist(s, hunter) or s.stock.food != 3:
		return "full beds did not protect the enlistment cost"
	s.people.pop_back()
	if Rules.enlist(s, hunter) or s.has("watchOwed") or not s.people.back().veteran or s.people.back().kind != "archer":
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


static func _reload(s: Dictionary) -> Dictionary:
	return Saves.decode_run(Saves.encode_run(s))


static func skip_to(s: Dictionary, time: float) -> void:
	s.elapsed = time
	s.clock = fmod(time, Rules.CYCLE)
	s.day = 1 + floori(time / Rules.CYCLE)
	s.nextWeather = time + Rules.CYCLE
	s.waves.clear()


static func _watch() -> String:
	var s := _camp()
	if Rules.trigger_hunter(s) or intercept(s):
		return "could not intercept the boar"
	var first := _reload(s)
	var hunter: Dictionary = s.visitors[0]
	var departed: float = s.elapsed
	if Rules.welcome(s, hunter, false) or s.watchOwed != {"id": hunter.id, "due": departed + 3 * Rules.CYCLE}:
		return "turning away the survivor did not record the debt"
	if not Rules.settler_name(hunter.id) in s.message or s.visitorsResolved:
		return "unnamed farewell or first worker lost"
	s.autoWelcome = true
	var resumed := _reload(s)
	if not resumed or resumed.watchOwed != s.watchOwed:
		return "debt lost on reload"
	var due: float = s.watchOwed.due
	var rng: int = s.rng
	for run: Dictionary in [s, resumed]:
		skip_to(run, due - 2 * Rules.STEP)
		run.nextVisitor = due
		Rules.step(run)
		if run.visitors:
			return "early return"
		Rules.step(run)
		if run.has("watchOwed") or run.visitors.size() != 1 or run.has("visitorsLeaveAt") or run.rng != rng:
			return "return did not take priority on the due tick"
	if s.visitors != resumed.visitors or not s.visitors[0].has("brotherId") or s.visitors[0].id != hunter.id:
		return "changed approach or identity after reload"
	resumed = _reload(s)
	if not resumed or Rules.distance(resumed.visitors[0], s.visitors[0]) > 0.000001 or not Rules.settle_watch(s, s.visitors[0], "take_both"):
		return "could not save on approach or accepted before arrival"
	for tick in 900:
		Rules.step(s)
		Rules.step(resumed)
		if s.has("visitorsLeaveAt"):
			break
	if not Rules.waiting(s) or s.visitorsLeaveAt != s.elapsed + Rules.CYCLE or not Rules.waiting(resumed):
		return "arrival or deadline changed across reload"
	var waiting := _reload(s)
	if not waiting or not waiting.autoWelcome or waiting.visitors[0].brotherId != s.visitors[0].brotherId or waiting.nextVisitor != due:
		return "lost returning visitor, ordinary deadline or auto-accept"
	var pupil: Dictionary = waiting.people[2]
	var wood: int = waiting.stock.wood
	var food: float = waiting.stock.food
	var guest: Dictionary = waiting.visitors[0]
	if Rules.settle_watch(waiting, guest, "teach", pupil) or not Rules.settle_watch(waiting, guest, "teach", pupil):
		return "expected one lesson"
	if pupil.kind != "archer" or not pupil.veteran or waiting.stock.wood != wood - 4 or waiting.stock.food != food:
		return "lesson charged the wrong price"
	if waiting.people.size() != 4 or waiting.visitorsResolved or waiting.nextVisitor != due or waiting.rng != rng:
		return "lesson changed population or ordinary arrivals"
	if Rules.trained_count(waiting, "archer") or Rules.toggle_rally(waiting) or not waiting.rally:
		return "veteran took a slot or failed to rally"
	if Fixtures.build(waiting, "tower", Rules.suggested_site(waiting, "tower")):
		return "could not build a post"
	var tower: Dictionary = waiting.buildings.back()
	waiting.hero.x = tower.x
	waiting.hero.y = tower.y
	if Rules.post_troop(waiting, tower, pupil):
		return "could not post the new archer"
	waiting = _reload(waiting)
	if not waiting or waiting.has("watchOwed") or waiting.visitors or waiting.people[2].id != pupil.id \
			or not waiting.people[2].veteran or waiting.people[2].post != tower.id:
		return "lost pupil identity or orders on reload"
	if Rules.release(waiting, waiting.people[2]) or waiting.people[2].kind != "settler" or waiting.people[2].has("veteran"):
		return "could not return the archer to work"
	print("471064 Warden · %s left %.2f, due %.2f, waiting %.2f · taught %s" % [
		Rules.settler_name(hunter.id), departed, due, s.elapsed, pupil.name])
	var issue := _blocked_choices(s.duplicate(true))
	if issue:
		return issue
	return _other_choices(s, first)


static func _blocked_choices(s: Dictionary) -> String:
	var v: Dictionary = s.visitors[0]
	var pupil: Dictionary = s.people[0]
	var stock: Dictionary = s.stock.duplicate()
	if not Rules.welcome(s, v, true) or not Rules.welcome(s, v, false) or not Rules.enlist(s, v):
		return "ordinary commands resolved the debt"
	if not Rules.settle_watch(s, v.duplicate(), "release_debt") or not Rules.settle_watch(s, v, "teach", pupil.duplicate()):
		return "stale visitor or pupil was accepted"
	s.beacon = {"rescued": 1, "departed": 0, "pending": {}}
	if not Rules.settle_watch(s, v, "take_both"):
		return "ignored family beds"
	s.erase("beacon")
	for i in 2:
		Rules.add_settler(s, s.hearth)
		if not Rules.settle_watch(s, v, "take_both"):
			return "accepted a household without two beds"
	if Rules.watch_error(s, v, "teach", pupil) or s.stock != stock or s.people.size() != 6:
		return "full beds should still allow teaching"
	s.people.resize(4)
	if Rules.assign(s, Rules.find_work(s, "wood"), pupil.id) or not Rules.settle_watch(s, v, "teach", pupil):
		return "substituted another idle worker"
	for worker: Dictionary in Rules.idle(s):
		if Rules.assign(s, Rules.find_work(s, "wood"), worker.id):
			return "could not occupy the spare hands"
	if Rules.idle(s) or not Rules.settle_watch(s, v, "teach") or s.stock != stock or Rules.watch_error(s, v, "take_both"):
		return "no idle worker should block only the lesson"
	for worker: Dictionary in s.people:
		Rules.release(s, worker)
	s.stock.wood = 0
	s.stock.food = 0.0
	if not Rules.settle_watch(s, v, "take_both") or not Rules.settle_watch(s, v, "teach", pupil):
		return "accepted without stock"
	if s.stock.food or s.stock.wood or s.people.size() != 4 or pupil.kind != "settler" or Rules.watch_error(s, v, "release_debt"):
		return "failed order had side effects"
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	if Rules.travel(s).visitors or Rules.retry(s).visitors:
		return "returning hunter followed the settlement"
	var brother: int = v.brotherId
	for invalid in [v.id, pupil.id, s.nextId, brother + 0.5]:
		v.brotherId = invalid
		if Saves._population(s, {}):
			return "accepted invalid sibling ID"
	v.brotherId = brother
	v.hunter = true
	if Saves._population(s, {}):
		return "confused the two visits"
	v.erase("hunter")
	s.watchOwed = {"id": brother, "due": s.elapsed}
	if Saves._population(s, {}):
		return "pending and active debt"
	s.erase("watchOwed")
	v.waiting = false
	if Saves._population(s, {}):
		return "deadline started on approach"
	v.waiting = true
	s.visitorsLeaveAt = s.elapsed + Rules.CYCLE + 1
	if Saves._population(s, {}):
		return "accepted a long return"
	return ""


static func _other_choices(s: Dictionary, first: Dictionary) -> String:
	var guest: Dictionary = s.visitors[0]
	var stock: Dictionary = s.stock.duplicate()
	var before: Array = s.people.duplicate(true)
	var both := _reload(s)
	var family: Dictionary = both.visitors[0]
	if Rules.settle_watch(both, family, "take_both") or not Rules.settle_watch(both, family, "take_both"):
		return "expected one household"
	both = _reload(both)
	if not both or Rules.free_beds(both) or both.stock.food != stock.food - 6 or both.stock.wood != stock.wood:
		return "wrong household cost"
	var archer: Dictionary = both.people[-2]
	var brother: Dictionary = both.people.back()
	if archer.id != guest.id or not archer.veteran or archer.kind != "archer" or Rules.trained_count(both, "archer"):
		return "lost the veteran"
	if brother.id != guest.brotherId or brother.job or brother.kind != "settler" or both.has("watchOwed") or both.visitors:
		return "lost the idle brother or repeated the debt"
	print("Household · %s and %s the %s · %d food left" % [archer.name, brother.name, Rules.trade_name(brother), both.stock.food])
	for timeout in [false, true]:
		var run := _reload(s)
		if timeout:
			run.elapsed = run.visitorsLeaveAt
			Rules._travelers(run)
		elif Rules.settle_watch(run, run.visitors[0], "release_debt"):
			return "could not release the debt"
		run = _reload(run)
		if not run or run.visitors or run.has("watchOwed") or run.stock != stock or run.people != before or run.visitorsResolved:
			return "release or timeout cost something or scheduled a third visit"
		if not Rules.settler_name(guest.id) in run.message:
			return "lost the farewell"
	return _first_visit(first)


static func _first_visit(s: Dictionary) -> String:
	for enlist in [false, true]:
		var run := _reload(s)
		var v: Dictionary = run.visitors[0]
		var issue := Rules.enlist(run, v) if enlist else Rules.welcome(run, v, true)
		if issue or run.people.back().id != v.id:
			return "could not recruit on first visit"
		run.people.back().hp = 0
		Rules._check_outcome(run)
		if run.has("watchOwed") or run.visitors or run.people.size() != 4:
			return "recruited hunter returned after death"
	skip_to(s, s.visitorsLeaveAt)
	Rules._travelers(s)
	if s.visitors or not s.has("watchOwed") or s.watchOwed.due != s.elapsed + 3 * Rules.CYCLE:
		return "first visit expiry did not schedule one return"
	var id: int = s.watchOwed.id
	var due: float = s.watchOwed.due
	for invalid in [{"id": id, "due": -1}, {"id": id, "due": due + 1}, {"id": 1, "due": due}, {"id": s.nextId, "due": due}]:
		s.watchOwed = invalid
		if Saves._population(s, {}):
			return "accepted invalid debt"
	s.watchOwed = {"id": id, "due": due}
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	if Rules.travel(s).has("watchOwed") or Rules.retry(s).has("watchOwed"):
		return "pending debt followed the settlement"
	s.hero.x = s.hearth.x
	s.hero.y = s.hearth.y
	skip_to(s, due)
	if Rules.trigger_migrants(s, "1") or s.visitors[0].role:
		return "lost the introductory worker"
	for tick in 900:
		Rules._travelers(s)
		if Rules.waiting(s):
			break
	s = _reload(s)
	if not s or not s.has("watchOwed") or s.visitors.size() != 1 or Rules.welcome(s, s.visitors[0], false):
		return "return displaced a waiting party"
	return _safe_opening(s)


static func _safe_opening(s: Dictionary) -> String:
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	if Fixtures.build(s, "tavern", Rules.suggested_site(s, "tavern")):
		return "could not open a Tavern"
	var inn := Rules.Tavern.find(s)
	inn.brew = "beer"
	inn.fare.append("farm")
	var rng: int = s.rng
	Rules._travelers(s)
	s.elapsed = s.quietUntil
	s.clock = Rules.DUSK
	Rules._travelers(s)
	s.clock = Rules.DUSK - 74
	Rules._travelers(s)
	s.clock = 90.0
	s.waves = [{"time": 164, "count": 3}]
	Rules._travelers(s)
	s.waves.clear()
	s.enemies = [Rules.actor("wolf", s.hearth, 10)]
	Rules._travelers(s)
	s.enemies.clear()
	if s.visitors:
		return "return broke quiet, daylight or raid protection"
	s.day = Rules.NIGHTS
	s.beacon = {"committed": true}
	Rules._travelers(s)
	if s.visitors:
		return "return interrupted the Last Crossing"
	s.erase("beacon")
	s.endless = true
	s.day += 1
	var due: float = s.elapsed
	s.nextVisitor = due
	var goal := Rules._visitor_goal(inn, 0)
	var cell := Rules._index(s.map, goal.x, goal.y)
	s.map.structures[cell] = {"kind": "wall"}
	Rules._travelers(s)
	if s.visitors or not s.has("watchOwed") or s.rng != rng:
		return "sent the hunter to a blocked door"
	s.map.structures.erase(cell)
	s.waves = [{"time": 165, "count": 3}]
	Rules._travelers(s)
	if s.visitors.size() != 1 or not s.visitors[0].has("brotherId") or s.has("watchOwed"):
		return "missed the first safe opening"
	for tick in 900:
		Rules._travelers(s)
		if Rules.waiting(s):
			break
	if not Rules.waiting(s) or Rules.distance(s.visitors[0], goal) or inn.brew != "beer" or inn.fare != ["farm"]:
		return "wrong Tavern destination or consumed the fare"
	if s.visitorsResolved != 1 or s.rng != rng or s.nextVisitor != due:
		return "return changed the ordinary visitor schedule"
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
