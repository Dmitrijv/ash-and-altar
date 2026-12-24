extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Colony = preload("res://tests/sim/colony.gd")
const FIXTURES = "res://tests/sim/fixtures/"


func _initialize() -> void:
	quit(1)
	var issues := run()
	for issue in issues:
		printerr(issue)
	if issues.is_empty():
		quit(0)


static func run() -> Array[String]:
	var issues := Colony.run()
	for check in [_maps, _pickup]:
		var issue: String = check.call()
		if issue:
			issues.append(issue)
	for hero in ["warden", "ember"]:
		var issue := _trace(hero)
		if issue:
			issues.append(hero + ": " + issue)
	return issues


static func _maps() -> String:
	var maps: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES + "maps.json"))
	if not maps or maps.size() != 54:
		return "missing map fixtures"
	for sample in maps:
		var seed := int(sample[0])
		var map := Rules.generate_map(seed, "valley", Rules.SMALL_MAP)
		var lines := PackedStringArray()
		for n in map.nodes:
			lines.append("%s,%d,%d,%s,%d" % [n.id, n.x, n.y, n.kind, n.amount])
		if ("".join(map.tiles) + "\n".join(lines)).sha256_text() != sample[1]:
			return "seed %d: changed terrain or resources" % seed
		var site: Dictionary = map.sites[0]
		var paths := Rules._paths(map, Rules._index(map, site.x, site.y))
		if paths.count(-1) != map.tiles.count("mountain") + map.tiles.count("water"):
			return "seed %d: unreachable land" % seed
	print("Verified %d campaign valleys and resource layouts" % maps.size())
	return ""


static func _pickup() -> String:
	var s := Rules.create_game(42, "warden", "valley", Rules.SMALL_MAP)
	if Rules.build(s, "fire", s.hero) or Rules.assign(s, Rules.find_work(s, "relic")):
		return "could not start relic job"
	for tick in 237:
		Rules.step(s)
	var saved := Saves.decode_run(FileAccess.get_file_as_string(FIXTURES + "pickup.json"))
	if not saved or not is_same(saved.hearth, saved.buildings[0]) or not saved.people[0].dest is int:
		return "relic pickup lost hearth or path"
	for tick in 182:
		Rules.step(s)
		Rules.step(saved)
	if s.stock.relic != 1 or saved.stock != s.stock or saved.rng != s.rng or saved.people[0].job:
		return "relic delivery diverged after reload"
	for i in s.people.size():
		if Rules.distance(saved.people[i], s.people[i]) > 0.000001:
			return "settler %d moved differently after reload" % i
	return ""


static func _trace(hero: String) -> String:
	var s := Rules.create_game(471064, hero, "valley", Rules.SMALL_MAP)
	s.stock.wood = 50
	s.stock.stone = 40
	s.stock.food = 60.0
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING, Rules.Tech.ORIGIN,
		Rules.Tech.TALENT, Rules.Tech.OATH, Rules.Tech.LEGACY]
	if Rules.build(s, "fire", s.hero):
		return "could not settle"
	for kind: String in ["farm", "tower", "barracks", Rules.hero_data(s).building, "farm"]:
		var issue := Fixtures.build(s, kind, Rules.suggested_site(s, kind))
		if issue:
			return kind + ": " + issue
	for i in 2:
		Rules.add_settler(s, s.hearth)
	if Rules.assign(s, s.buildings[1]) or Rules.assign(s, s.buildings[5]):
		return "could not staff both farms"
	# Supply a range only during setup to preserve the recorded layout, deer routes and cues.
	s.buildings.append({"kind": "archery"})
	for troop: String in ["archer", "archer", "archer", "guard"]:
		if Rules.train(s, troop):
			return "could not train " + troop
	s.buildings.pop_back()
	s.hero.x = s.buildings[2].x
	s.hero.y = s.buildings[2].y
	if Rules.post_troop(s, s.buildings[2], s.people[2]):
		return "could not post lookout"
	s.hero.x = s.hearth.x
	s.hero.y = s.hearth.y

	var days: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES + hero + ".json"))
	if not days or days.size() != Rules.NIGHTS:
		return "missing campaign checkpoints"
	var cues := PackedStringArray()
	for night in Rules.NIGHTS:
		for frame in Rules.CYCLE * 30:
			if s.enemies and Rules.nearest(s.hero, s.enemies, 110):
				if not s.hero.skillTwo:
					Rules.use_skill(s, 1)
				if not s.hero.skillOne:
					Rules.use_skill(s, 0)
				if not s.hero.power:
					Rules.use_skill(s, 2)
				if s.hero.charge == Rules.ULTIMATE_KILLS:
					Rules.use_skill(s, 3)
			var movement := Rules.STILL
			if hero == "warden":
				# Close with ranged attackers before they can bombard the farms.
				var threat: Variant = Rules.nearest(s.hearth, s.enemies, 160)
				var goal: Dictionary = threat if threat else s.hearth
				if Rules.distance(s.hero, goal) > (26 if threat else 3):
					var direction := Vector2(goal.x - s.hero.x, goal.y - s.hero.y).normalized()
					movement = {"x": direction.x, "y": direction.y}
			if not s.hero.cooldown and Rules.nearest(s.hero, s.enemies, Rules.hero_data(s).range):
				movement = movement.merged({"attack": "release"})
			Rules.step(s, movement)
			if s.sounds:
				var tick := night * Rules.CYCLE * 30 + frame + 1
				cues.append(str(tick) + "," + ",".join(s.sounds))
				s.sounds.clear()
		var actual := [s.day, s.status, s.rng, s.kills, s.losses, s.stock.food, s.hearth.hp, s.weather,
				"|".join(cues).sha256_text().left(16)]
		var expected: Array = days[night]
		if expected.size() != actual.size():
			return "malformed checkpoint for night %d" % (night + 1)
		for i in actual.size():
			if actual[i] != expected[i]:
				return "night %d expected %s, got %s" % [night + 1, expected, actual]
		cues.clear()
	if s.status != "won" or s.enemies:
		return "failed to clear the final wave"
	print("Replay %s: %d nights, %d kills, RNG %d" % [hero, Rules.NIGHTS, s.kills, s.rng])
	return ""
