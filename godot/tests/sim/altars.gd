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
		print("Passed altar checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for hero: String in Rules.HEROES:
		for check in [_building, _common, _echo]:
			var issue: String = check.call(hero)
			if issue:
				errors.append("%s %s: %s" % [hero, check.get_method(), issue])
	return errors


static func _camp(hero: String) -> Dictionary:
	var s := Rules.create_game(42, hero)
	Rules.build(s, "fire", s.hero)
	s.stock.wood = 24
	s.stock.stone = 20
	return s


static func _site(s: Dictionary, x: int, y := 0) -> Dictionary:
	return {"x": s.hearth.x + x, "y": s.hearth.y + y}


static func _building(hero: String) -> String:
	var s := _camp(hero)
	var own: String = Rules.hero_data(s).altar
	var stock: Dictionary = s.stock.duplicate()
	if not Rules.build(s, own, _site(s, 48)) or s.stock != stock:
		return "built before research or charged for a locked altar"
	if Rules.research(s, 0):
		return "research failed"
	for tick in Rules.Tech.NODES[0].seconds * 30:
		Rules.step(s)
	for kind in Rules.HERO_ALTARS:
		if kind != own and Rules.locked(s, kind) != "Unavailable to this hero":
			return "unlocked another hero's altar"
	for i in 3:
		var kind: String = [own, "mercy_altar", "wrath_altar"][i]
		var site := _site(s, 48, (i - 1) * Rules.TILE)
		if Rules.site_half_size(kind) != 12 or Fixtures.build(s, kind, site):
			return "could not place adjacent altars"
		stock = s.stock.duplicate()
		if not Rules.build(s, kind, _site(s, -48)) or s.stock != stock:
			return "duplicate altar or duplicate charge"
	if Rules.site_error(s, _site(s, 48), "tower") != "Site occupied":
		return "tower overlapped an altar"
	var restored := Saves.decode_run(Saves.encode_run(s))
	if not restored or restored.buildings.size() != 4 or Rules.hero_altar(restored).get("kind") != own:
		return "lost an altar on reload"
	restored.buildings[3].kind = "mercy_altar"
	if Saves.decode_run(Saves.encode_run(restored)):
		return "loaded duplicate altars"
	s.tech.clear()
	if Saves.decode_run(Saves.encode_run(s)):
		return "loaded a hero altar without research"
	return ""


static func _common(hero: String) -> String:
	var s := _camp(hero)
	if Fixtures.build(s, "mercy_altar", _site(s, 48)) or Fixtures.build(s, "wrath_altar", _site(s, -48)):
		return "shared altars require research"
	s.hero.x += 400
	var ally: Dictionary = s.people[0]
	ally.x = s.hearth.x + 144
	ally.y = s.hearth.y
	ally.hp = 5
	var outside: Dictionary = s.people[1]
	outside.x = ally.x + 1
	outside.y = ally.y
	outside.hp = 5
	var foe := Rules.actor("husk", _site(s, -144), 65)
	var far := Rules.actor("husk", _site(s, -145), 65)
	s.enemies = [foe, far]
	if Rules.cast(s) or ally.hp != 25 or outside.hp != 5 or foe.hp != 20 or far.hp != 65:
		return "shared effects missed the radius boundary"
	if not Rules.cast(s) or ally.hp != 25 or foe.hp != 20:
		return "triggered shared effects on cooldown"
	s.hero.power = 0
	far.x = s.hearth.x - 60
	if Rules.cast(s) or far.hp != 20 or foe.hp != 20:
		return "Wrath should hit only the closest enemy"
	return ""


static func _echo(hero: String) -> String:
	if hero == "cantor":
		return "" # The moving circles and Sanctuary are covered in cantor.gd.
	var s := _camp(hero)
	s.tech = [0, 1, 2, 3, Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	if Fixtures.build(s, Rules.hero_data(s).altar, _site(s, 48)):
		return "could not build hero altar"
	var kind := "farm" if hero == "warden" else "tower"
	if Fixtures.build(s, kind, _site(s, 0, 48)):
		return "could not build power target"
	s.hero.x += 176
	s.hero.hp = 5
	s.hearth.hp = 100
	var ally: Dictionary = s.people[0]
	ally.hp = 1
	var remote := Rules.actor("husk", _site(s, -80), 100)
	var overlap := Rules.actor("husk", _site(s, 96), 100)
	var far := Rules.actor("husk", _site(s, -81), 100)
	s.enemies = [remote, overlap, far]
	if Rules.cast(s) or s.sounds.count("power") != 1 or s.buildings.back().boost != 14:
		return "missing building boost or wrong sound count"
	if hero == "warden":
		if s.hero.hp != 60 or ally.hp != 55 or s.hearth.hp != 160:
			return "Wildheart overlap, healing or Evergreen"
	elif s.hero.hp != 55 or ally.hp != 51 or ally.boost != 10 or remote.hp != 60 or overlap.hp != 60 or far.hp != 100:
		return "Overfire overlap, damage, haste or Phoenix"
	return ""
