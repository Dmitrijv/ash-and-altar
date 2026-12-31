extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Tech = Rules.Tech
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed research checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_timer, _catalog, _economy, _hauling, _combat, _troops, _training_limits]:
		var error: String = check.call()
		if error:
			errors.append("Research: " + error)
	return errors


static func _timer() -> String:
	var s := Rules.create_game(42, "ember")
	if not Rules.research(s, 0):
		return "started before settlement"
	Rules.build(s, "fire", s.hero)
	if not Rules.research(s, -1) or not Rules.research(s, 9999) or Rules.research(s, 0):
		return "invalid research or start"
	if s.stock.stone != 0 or s.tech or not Rules.locked(s, "forge"):
		return "payment or premature unlock"
	for tick in 60:
		Rules.step(s)
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not is_same(saved.hearth, saved.buildings[0]) or saved.hearth.research.id != 0:
		return "lost the active project"
	if not is_equal_approx(saved.hearth.research.remaining, Tech.NODES[0].seconds - 2.0):
		return "lost time on reload"
	for tick in Tech.NODES[0].seconds * 30 - 61:
		Rules.step(saved)
	if saved.tech or not Rules.research(saved, 0) or not Rules.locked(saved, "forge"):
		return "finished early or accepted a duplicate"
	Rules.step(saved)
	if saved.tech != [0] or saved.hearth.has("research") or Rules.locked(saved, "forge") or saved.stock.stone != 0:
		return "completion or double charge"
	if Rules.research(saved, Tech.JOINERY) or not Rules.research(saved, Tech.SOWING) or saved.stock.wood != 7:
		return "concurrent research"
	saved.hearth.research.remaining = -1
	if Saves.decode_run(Saves.encode_run(saved)):
		return "negative duration accepted"
	saved.hearth.research = {"id": Tech.LEGACY, "remaining": 1.0}
	if Saves.decode_run(Saves.encode_run(saved)):
		return "locked project accepted"
	saved.hearth.erase("research")
	saved.tech = [Tech.ORIGIN, Tech.JOINERY, Tech.SOWING]
	saved.stock.relic = 1
	if not Rules.research(saved, Tech.LEGACY) or not saved.stock.relic:
		return "unrelated branches bypassed the hero prerequisites"
	saved.stock.stone = 0
	if Rules.research(saved, Tech.MASONRY) != "Need 4 more stone" or saved.hearth.has("research"):
		return "started without stone"
	return ""


static func _catalog() -> String:
	for hero: String in Rules.HEROES:
		var s := Rules.create_game(42, hero)
		Rules.build(s, "fire", s.hero)
		s.stock = {"food": 500.0, "stone": 500, "wood": 500, "relic": 10, "cart": 0}
		for id: int in Tech.NODES:
			var data := Rules.tech_data(s, id)
			if not data.name or not data.text or not data.cost or Rules.research(s, id):
				return "unreachable node %d for %s" % [id, hero]
			for tick in roundi(Tech.NODES[id].seconds / Rules.STEP):
				Rules.advance_research(s)
			if id not in s.tech or not Rules.research(s, id):
				return "missing completion or repeatable node %d" % id
		var saved := Saves.decode_run(Saves.encode_run(s))
		if not saved or saved.tech != s.tech:
			return "lost completed branches for " + hero
	return ""


static func _economy() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	Fixtures.build(s, "house", Rules.suggested_site(s))
	s.tech = [Tech.SUSTAINABLE_LIVING, Tech.FARMING]
	Fixtures.build(s, "farm", Rules.suggested_site(s))
	var plot: Dictionary = s.buildings.back()
	Rules.assign(s, plot)
	s.tech = Tech.NODES.keys()
	if Rules.capacity(s) != Rules.CAPACITY + 4 or not is_equal_approx(Rules.food_balance(s), 10.4):
		return "cottage or improved harvest missing from HUD totals"
	s.stock.wood = Rules.REPAIR.wood
	s.hearth.hp = 80
	if Rules.repair(s) or s.hearth.hp != 180:
		return "masonry"
	Rules.fight(s, 1)
	if s.hearth.hp != 181 or Rules.sight_radius(s, s.hearth) != 177:
		return "hearth recovery or lanterns"
	var worker: Dictionary = s.people.back()
	worker.hunger = Rules.MEAL
	worker.hp = 10
	Rules.feed_and_work(s, worker, Rules.STEP)
	if worker.hp != 24:
		return "meal healing"
	s.clock = Rules.CYCLE - Rules.STEP / 2
	Rules.step(s)
	if s.stock.food != 27:
		return "dawn bounty"
	return ""


static func _hauling() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	var site: Dictionary = Rules.find_work(s, "wood")
	var worker: Dictionary = s.people[0]
	Rules.assign(s, site)
	s.tech = [Tech.ORIGIN, Tech.BOOTS, Tech.TOOLS, Tech.PACKS]
	var start := worker.duplicate()
	Rules.step(s)
	var speed := Rules.distance(start, worker) / Rules.STEP
	if not is_equal_approx(speed, 57.5):
		return "trail boots speed %f" % speed
	worker.x = site.x
	worker.y = site.y
	for tick in roundi(Tech.NODES[Tech.TOOLS].gather * Rules.GATHER_SCALE.wood / Rules.STEP):
		Rules.step(s)
	if not worker.carrying or s.stock.wood != 12:
		return "gathering speed or early credit"
	Rules.step(s)
	if not is_equal_approx(Rules.distance(worker, site), 35 * 1.3 * Rules.STEP):
		return "pack frames"
	return ""


static func _combat() -> String:
	var s := Rules.create_game(42, "ember")
	Rules.build(s, "fire", s.hero)
	s.stock.stone += 1
	Fixtures.build(s, "chapel", Rules.suggested_site(s))
	Rules.train(s, "priest")
	s.tech = Tech.NODES.keys()
	var priest: Dictionary = s.people[0]
	priest.mana = 20
	s.hero.hp = 50
	Rules.fight(s, 1.0)
	if priest.mana != 10 or s.hero.hp != 71:
		return "rest or improved healing"
	if Rules.cast(s) or priest.mana != 20:
		return "vespers"
	if Rules.altar_strength(s, "mercy_altar") != 30 or Rules.altar_strength(s, "wrath_altar") != 60:
		return "offerings"
	if Rules.post_radius(s, "archer") != 229 or Rules.sight_radius(s, {"kind": "tower"}) != 304:
		return "Watchtower and Far sight bonuses"
	Rules.dodge(s, Rules.STILL)
	if s.hero.dodge != 1.5:
		return "dodge cooldown"
	return ""


static func _troops() -> String:
	var s := Rules.create_game(42, "ember")
	Rules.build(s, "fire", s.hero)
	s.stock.stone += 2
	Fixtures.build(s, "barracks", Rules.suggested_site(s))
	Rules.train(s, "guard")
	var guard: Dictionary = s.people[0]
	var wolf := Rules.actor("wolf", guard, 43)
	s.enemies = [wolf]
	s.tech = Tech.NODES.keys()
	s.rally = true
	s.hero.cooldown = 10
	Rules.fight(s, Rules.STEP)
	if wolf.hp != 19 or not is_equal_approx(guard.hp, 115 - 7 * 0.85):
		return "rally damage or shield wall"
	Fixtures.build(s, "tower", Rules.suggested_site(s))
	var tower: Dictionary = s.buildings.back()
	s.hero.x = tower.x
	s.hero.y = tower.y
	if Rules.post_troop(s, tower, guard):
		return "guard post"
	guard.x = tower.x
	guard.y = tower.y
	guard.cooldown = 0
	wolf = Rules.actor("wolf", tower, 43)
	s.enemies = [wolf]
	Rules.fight(s, Rules.STEP)
	if wolf.hp != 20:
		return "posted troops should gain Sentinels instead of War horn"
	s.rallyAll = true
	guard.cooldown = 0
	wolf = Rules.actor("wolf", tower, 43)
	s.enemies = [wolf]
	Rules.fight(s, Rules.STEP)
	return "" if wolf.hp == 19 else "calling a posted guard should swap Sentinels for War horn"


static func _training_limits() -> String:
	for role: String in ["guard", "archer"]:
		var s := Rules.create_game(42)
		s.stock = {"food": 60.0, "stone": 40, "wood": 40, "relic": 0, "cart": 0}
		Rules.build(s, "fire", s.hero)
		var kind := "barracks" if role == "guard" else "archery"
		if Fixtures.build(s, kind, Rules.suggested_site(s, kind)):
			return "could not build " + kind
		var stock: Dictionary = s.stock.duplicate()
		if not Rules.build(s, kind, Rules.suggested_site(s, kind)) or s.stock != stock:
			return "duplicate " + kind
		if not Rules.train(s, "archer" if role == "guard" else "guard") or s.stock != stock:
			return "wrong troop at " + kind
		for i in 3:
			if Rules.train(s, role):
				return "could not fill " + kind
		stock = s.stock.duplicate()
		if not Rules.train(s, role) or s.stock != stock or Rules.trained_count(s, role) != 3:
			return "exceeded the starting limit or charged for blocked training"
		s.tech = [Tech.ORIGIN]
		if Rules.research(s, Tech.DRILL) or Rules.troop_limit(s, role) != 3:
			return "Drill must complete before training expands"
		for tick in Tech.NODES[Tech.DRILL].seconds * 30:
			Rules.advance_research(s)
		s = Saves.decode_run(Saves.encode_run(s))
		if not s or Rules.troop_limit(s, role) != 5 or Rules.train(s, role):
			return "lost expanded " + kind + " on reload"
		Rules.release(s, s.people[0])
		s.people[1].hp = 0
		Rules.step(s)
		if Rules.trained_count(s, role) != 2:
			return "death and dismissal should both free training slots"
	return ""
