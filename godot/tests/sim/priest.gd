extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed Chapel and Priest checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_training, _healing, _rally]:
		var error: String = check.call()
		if error:
			errors.append("Priest: " + error)
	return errors


static func _training() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", Rules.START)
	Rules.build(s, "barracks", Rules.suggested_site(s))
	var stock: Dictionary = s.stock.duplicate()
	if Rules.train(s, "priest") != "Build a Chapel first" or s.stock != stock:
		return "the Barracks must not unlock priests"
	for hero: String in Rules.HEROES:
		s = Rules.create_game(42, hero)
		Rules.build(s, "fire", Rules.START)
		if Rules.build(s, "chapel", Rules.suggested_site(s)):
			return "Chapel unavailable to " + hero
		stock = s.stock.duplicate()
		if not Rules.build(s, "chapel", Rules.suggested_site(s)) or s.stock != stock:
			return "charged for a duplicate Chapel"
		if not Rules.train(s, "archer") or Rules.train(s, "priest", 2) or s.people[1].kind != "priest":
			return "Chapel should train only priests from the selected idle settlers"
		if s.stock.food != 16 or s.stock.stone != 3 or s.stock.wood != 18:
			return "incorrect Chapel or Priest cost"
		s.stock.food = 0
		if not Rules.train(s, "priest") or s.stock.stone != 3 or s.people[0].kind != "settler":
			return "empty food stock should block training before payment"
	return ""


static func _camp() -> Dictionary:
	var s := Rules.create_game(42, "ember")
	Rules.build(s, "fire", Rules.START)
	Rules.build(s, "chapel", Rules.suggested_site(s))
	Rules.train(s, "priest")
	s.effects.clear()
	return s


static func _healing() -> String:
	var s := _camp()
	var priest: Dictionary = s.people[0]
	var worker: Dictionary = s.people[1]
	s.hero.x = priest.x + 105
	s.hero.y = priest.y
	s.hero.hp = 60
	worker.hp = 25
	priest.hp = 1
	s.people[2].hp = 0
	s.people[3].hp = 1
	s.people[3].x = priest.x + 106
	s.hearth.hp = 1
	Rules.fight(s, Rules.STEP)
	if s.hero.hp != 72 or worker.hp != 25 or priest.hp != 1 or s.people[2].hp or s.people[3].hp != 1 or s.hearth.hp != 1:
		return "heal the lowest health fraction in reach, excluding self, fallen allies and buildings"
	if priest.attack <= 0 or priest.cooldown != 2 or s.effects.size() != 1 or s.effects[0].kind != "heal" or s.effects[0].targetId:
		return "missing hero healing animation or cooldown"
	worker.hp = 54
	s.hero.hp = s.hero.maxHp
	s.people[3].hp = s.people[3].maxHp
	s.people[2].hp = s.people[2].maxHp
	for tick in 59:
		Rules.step(s)
	if worker.hp != 54:
		return "the priest cast again before the cooldown expired"
	Rules.step(s)
	if worker.hp != worker.maxHp or s.effects.size() != 1 or s.effects[0].targetId != worker.id:
		return "a heal must follow the worker and stop at maximum health"
	return ""


static func _rally() -> String:
	var s := _camp()
	s.rally = true
	s.hero.x += 144
	for tick in 100:
		Rules.step(s)
	var priest: Dictionary = s.people[0]
	if Rules.distance(priest, s.hero) > 38 or priest.cooldown:
		return "a healthy party should rally without spending a cast"
	Rules.cast(s)
	s.hero.hp -= 20
	Rules.step(s)
	if s.hero.hp != 142 or priest.cooldown != 2.0 / 1.75:
		return "Overfire should hasten the priest"
	var restored := Saves.decode_run(Saves.encode_run(s))
	if not restored or restored.people[0].kind != "priest" or restored.people[0].cooldown != priest.cooldown or not restored.rally:
		return "save did not preserve the priest's role, cooldown and orders"
	restored.buildings.pop_back()
	if Saves.decode_run(Saves.encode_run(restored)):
		return "accepted a priest without a Chapel"
	if Rules.release(s, priest) or priest.kind != "settler" or s.rally:
		return "returning the last priest to work should end rally"
	return ""
