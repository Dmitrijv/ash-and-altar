extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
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
	for check in [_training, _healing, _rally, _spells, _runes, _prayer, _queue, _saves]:
		var error: String = check.call()
		if error:
			errors.append("Priest: " + error)
	return errors


static func _training() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	Fixtures.build(s, "barracks", Rules.suggested_site(s))
	var stock: Dictionary = s.stock.duplicate()
	if Rules.train(s, "priest") != "Build a Chapel first" or s.stock != stock:
		return "the Barracks must not unlock priests"
	for hero: String in Rules.HEROES:
		s = Rules.create_game(42, hero)
		s.stock.wood = 24
		s.stock.stone = 7
		Rules.build(s, "fire", s.hero)
		if Fixtures.build(s, "chapel", Rules.suggested_site(s)):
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
	s.stock.wood = 24
	s.stock.stone = 7
	Rules.build(s, "fire", s.hero)
	Fixtures.build(s, "chapel", Rules.suggested_site(s))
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
	if Rules.release(s, priest) or priest.kind != "settler" or s.rally or priest.has("mana") or priest.has("autocast"):
		return "returning the last priest to work should end rally"
	return ""


static func _spells() -> String:
	var s := _camp()
	var p: Dictionary = s.people[0]
	if p.mana != 60 or p.autocast != {"heal": true} or not Rules.toggle_autocast(s, p, "hymn"):
		return "the basic Chapel should grant only Heal"
	var stock: Dictionary = s.stock.duplicate()
	s.stock.stone = 0
	if not Rules.upgrade_chapel(s) or s.stock.wood != stock.wood or Rules.chapel(s).level != 1:
		return "an unaffordable upgrade spent timber or added a slot"
	Rules.toggle_autocast(s, p, "heal")
	s.people[1].hp = 25
	Rules.fight(s, Rules.STEP)
	if p.mana != 60 or p.cooldown or s.people[1].hp != 25:
		return "disabled Heal should spend no mana or cooldown"
	s.stock.stone = 7
	if Rules.upgrade_chapel(s) or s.stock.stone != 5 or s.stock.wood != 13 or p.autocast != {"heal": false, "hymn": true}:
		return "level two should add Hymn without changing Heal"
	Rules.fight(s, Rules.STEP)
	if p.mana != 60:
		return "Hymn needs at least two wounded allies"
	s.people[2].hp = 53
	s.effects.clear()
	Rules.fight(s, Rules.STEP)
	if p.mana != 40 or p.cooldown != 2 or s.people[1].hp != 35 or s.people[2].hp != 55:
		return "Hymn must spend mana once and cap each heal"
	if s.effects.size() != 2 or s.effects[0].kind != "hymn" or s.effects[1].kind != "hymn":
		return "both allies should receive Hymn's effect"
	if Rules.upgrade_chapel(s) or s.stock.stone != 1 or s.stock.wood != 6 or not p.autocast.mercy:
		return "level three should grant Mercy"
	stock = s.stock.duplicate()
	if not Rules.upgrade_chapel(s) or s.stock != stock:
		return "charged for an upgrade past the final level"
	p.attack = 0
	p.cooldown = 0
	s.people[1].hp = 10
	s.people[2].hp = 25
	Rules.fight(s, Rules.STEP)
	if p.mana != 20 or s.people[1].hp != 40 or s.people[2].hp != 25:
		return "Mercy must take priority over Hymn for a critical ally"
	if s.effects.back().kind != "mercy" or s.effects.back().targetId != s.people[1].id:
		return "Mercy's effect should follow the critical ally"
	p.mana = 10
	if not Rules.needs_prayer(s, p):
		return "a priest with only expensive spells enabled can get stranded"
	if Rules.train(s, "priest") or not s.people[1].autocast.heal or not s.people[1].autocast.mercy or p.autocast.heal:
		return "new priests need all unlocked spells and independent toggles"
	return ""


static func _runes() -> String:
	var s := _camp()
	s.stock.stone = 10
	s.stock.relic = 1
	if Fixtures.build(s, "rune_tower", Rules.suggested_site(s, "rune_tower")) or Rules.upgrade_chapel(s) or Rules.upgrade_chapel(s):
		return "could not prepare the Rune Tower and all three spells"
	var tower: Dictionary = s.buildings.back()
	var p: Dictionary = s.people[0]
	s.hero.x = tower.x
	s.hero.y = tower.y
	Rules.post_troop(s, tower, p)
	p.x = tower.x
	p.y = tower.y
	s.hero.hp = 80
	s.hero.x += 202
	Rules.fight(s, Rules.STEP)
	if p.mana != 60 or s.hero.hp != 80:
		return "the Rune Tower reached beyond 201"
	s.hero.x -= 1
	p.mana = 6
	Rules.fight(s, Rules.STEP)
	if s.hero.hp != 92 or p.mana or p.cooldown != 2 or s.effects.back().y != tower.y - Rules.DECK_HEIGHT:
		return "the last 6 mana should buy a normal Heal at maximum range"
	s.tech = [Rules.Tech.ORIGIN, Rules.Tech.BEACONS, Rules.Tech.HIGH_GROUND, Rules.Tech.DEVOTION, Rules.Tech.KINDNESS]
	s.hero.x += 24
	var worker: Dictionary = s.people[1]
	worker.hp = 25
	p.autocast.heal = false
	p.mana = 11
	if not Rules.needs_prayer(s, p):
		return "with Heal off, a posted priest needs to pray below 12 mana"
	p.mana = 12
	p.attack = 0
	p.cooldown = 0
	Rules.fight(s, Rules.STEP)
	if worker.hp != 38 or s.hero.hp != 105 or p.mana:
		return "Hymn should cost 12 mana once and keep High ground and Kindness"
	worker.hp = 10
	p.mana = 12
	p.attack = 0
	p.cooldown = 0
	Rules.fight(s, Rules.STEP)
	if worker.hp != 43 or s.hero.hp != 105 or p.mana:
		return "Mercy should still take priority and cost 12 mana"
	s.hero.x = tower.x
	if Rules.recall_troop(s, tower, "deck") or Rules.spell_mana(s, p, Rules.MERCY) != 20:
		return "recall should restore the normal mana cost"
	return ""


static func _prayer() -> String:
	var s := _camp()
	var p: Dictionary = s.people[0]
	Fixtures.build(s, "tower", Rules.suggested_site(s, "tower"))
	var tower: Dictionary = s.buildings.back()
	s.hero.x = tower.x
	s.hero.y = tower.y
	Rules.post_troop(s, tower, p)
	p.x = tower.x
	p.y = tower.y
	p.mana = 10
	s.people[1].hp -= 12
	Rules.step(s)
	if p.mana or s.people[1].hp != 55 or Rules.prayer_slots(s):
		return "the last Heal should deplete mana without reserving a distant slot"
	for tick in 150:
		Rules.step(s)
		if p.has("prayerSlot"):
			break
		if p.mana:
			return "mana regenerated on the road"
	if Rules.prayer_slots(s) != [0] or Rules.manning_deck(s, p) or p.post != tower.id:
		return "prayer should vacate the deck and keep the order"
	for tick in 60:
		Rules.step(s)
	var restored := Saves.decode_run(Saves.encode_run(s))
	if not restored or Rules.prayer_slots(restored) != [0] or restored.people[0].mana != p.mana or not (20 <= p.mana and p.mana < 21):
		return "prayer progress lost across save and reload"
	p = restored.people[0]
	for tick in 300:
		Rules.step(restored)
		if Rules.manning_deck(restored, p):
			break
	if p.mana != 60 or Rules.prayer_slots(restored) or not Rules.manning_deck(restored, p):
		return "the priest did not refill and resume the post"
	return ""


static func _queue() -> String:
	var s := _camp()
	s.stock.stone += 1
	Rules.train(s, "priest")
	var stock: Dictionary = s.stock.duplicate()
	if Rules.trained_count(s, "priest") != 2 or not Rules.train(s, "priest") or s.stock != stock:
		return "the basic Chapel should support two priests even when neither is praying"
	var spot := Rules.prayer_spot(Rules.chapel(s), 0)
	for p in s.people.slice(0, 2):
		p.x = spot.x
		p.y = spot.y
		p.mana = 0
	for tick in 30:
		Rules.step(s)
	if Rules.prayer_slots(s) != [0] or s.people[1].mana or not is_equal_approx(s.people[0].mana, 10):
		return "only one priest can pray in a basic Chapel"
	if Rules.upgrade_chapel(s):
		return "could not expand an occupied Chapel"
	for tick in 30:
		Rules.step(s)
	if Rules.prayer_slots(s) != [0, 1] or not s.people[1].mana:
		return "a waiting priest should use the new slot"
	if Rules.troop_limit(s, "priest") != 3 or Rules.train(s, "priest"):
		return "upgrading should let the Chapel train another priest"
	Rules.release(s, s.people[0])
	s.people[1].hp = 0
	Rules.step(s)
	if Rules.prayer_slots(s) or s.people[0].has("prayerSlot") or not Saves.decode_run(Saves.encode_run(s)):
		return "release and death must free prayer slots"
	return ""


static func _saves() -> String:
	var s := _camp()
	var p: Dictionary = s.people[0]
	p.mana = 37
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.people[0].mana != 37 or s.people[0].autocast != {"heal": true}:
		return "lost mana or initial Heal setting"
	p = s.people[0]
	Rules.upgrade_chapel(s)
	Rules.toggle_autocast(s, p, "hymn")
	var restored := Saves.decode_run(Saves.encode_run(s))
	if not restored or Rules.chapel(restored).level != 2 or restored.people[0].autocast.hymn:
		return "lost the Chapel level or individual spell choice"
	for invalid: Dictionary in [{"mana": -1}, {"mana": 61}, {"prayerSlot": 3}, {"prayerSlot": 0},
			{"autocast": {"heal": true, "mercy": true}}, {"autocast": {"heal": 1, "hymn": true}}]:
		var broken := s.duplicate(true)
		broken.people[0].merge(invalid, true)
		if Saves.decode_run(Saves.encode_run(broken)):
			return "accepted invalid priest state %s" % invalid
	return ""
