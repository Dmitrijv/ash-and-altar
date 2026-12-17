extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Bell = preload("res://sim/bell.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed Rain Bell checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_site, _offering, _rescue, _losses]:
		var error: String = check.call()
		if error:
			errors.append("Rain Bell: " + error)
	return errors


static func _site() -> String:
	var s := Rules.create_game(4, "warden", Rules.LEGACY_SIZE)
	Bell.reveal(s)
	if s.map.has("bell"):
		return "revealed while scouting"
	if Rules.build(s, "fire", {"x": 1620, "y": 228}):
		return "could not settle at the shore"
	s.stock.food = 100
	for tick in (Rules.FIRST_RAIN + 6) * 30 - 1:
		Rules.step(s)
	if s.map.has("bell"):
		return "revealed before the rain settled"
	Rules.step(s)
	var bell: Dictionary = s.map.get("bell", {})
	# The nearest open site takes 17 steps around the lake.
	if not bell or bell.x != 1332 or bell.y != 108 or bell.status != "available":
		return "wrong site around the lake"
	if s.sounds.count("bell") != 1 or s.effects.back().color != Bell.COLOR:
		return "missing sound or ring"
	s.nextWeather = s.elapsed
	Rules.step(s)
	Bell.reveal(s)
	if not is_same(s.map.bell, bell) or s.sounds.count("bell") != 1:
		return "weather replaced the site or repeated the cue"
	return ""


static func _visit() -> Dictionary:
	var s := Rules.create_game(42, "warden", Rules.VALLEY_SIZE, 2)
	Rules.build(s, "fire", Rules.START)
	Bell.reveal(s)
	s.hero.x = s.map.bell.x
	s.hero.y = s.map.bell.y
	return s


static func _offering() -> String:
	var s := _visit()
	if s.rng != s.seed or s.map.bell.x != Rules.START.x - 312 or s.map.bell.y != Rules.START.y:
		return "placement used gameplay RNG or changed search order"
	if not Bell.offer(s) or s.map.bell.status != "available" or s.stock.relic:
		return "accepted empty stock"
	s.stock.relic = 2
	s.hero.x += Bell.REACH + 1
	if not Bell.offer(s) or s.stock.relic != 2:
		return "accepted outside reach"
	s.hero.x -= 1
	if Bell.offer(s) or s.stock.relic != 1 or s.map.bell.status != "armed":
		return "first offering at interaction range"
	if not Bell.offer(s) or s.stock.relic != 1:
		return "took a second offering"
	return ""


static func _rescue() -> String:
	for kind in Rules.PEOPLE:
		var s := _visit()
		s.map.bell.status = "armed"
		var p: Dictionary = s.people[0]
		p.kind = kind
		if kind != "settler":
			p.maxHp = Rules.UNITS[kind].health
		p.hp = 0
		Bell.rescue(s, p)
		if p.hp != p.maxHp or s.map.bell.status != "spent":
			return "failed to rescue " + kind
		p.hp = 0
		Bell.rescue(s, p)
		s.stock.relic = 1
		if p.hp or not Bell.offer(s) or s.stock.relic != 1:
			return "spent bell rescued again or accepted a relic"
	return ""


static func _losses() -> String:
	var s := _visit()
	s.map.bell.status = "armed"
	s.stock.food = 0
	s.people[0].hunger = 2 * Rules.MEAL
	Rules.step(s)
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	if Rules.sacrifice(s) or s.losses != 2 or s.people.size() != 2 or s.map.bell.status != "armed":
		return "the bell must not undo hunger or an offering"
	for target in [s.hero, s.hearth, Rules.actor("wolf", s.hearth, 43)]:
		target.hp = 0
		Bell.rescue(s, target)
		if target.hp or s.map.bell.status != "armed":
			return "rescued " + target.kind
	return ""
