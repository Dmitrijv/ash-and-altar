extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var issues := run()
	for issue in issues:
		printerr(issue)
	if issues.is_empty():
		print("Passed Watchtower checks.")
		quit(0)


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_placement, _orders, _warning, _migrants, _rally, _rally_all, _perimeter, _shore, _deck, _archer, _priest, _rune_tower, _confidence, _casualties, _volley]:
		var issue: Variant = check.call()
		if issue == null:
			issues.append("Aborted Watchtower check: " + check.get_method())
			continue
		if issue:
			issues.append("%s: %s" % [check.get_method(), issue])
	return issues


static func _camp() -> Dictionary:
	var s := Rules.create_game(42)
	s.stock.stone = 19
	s.stock.wood = 40
	Rules.build(s, "fire", s.hero)
	Fixtures.build(s, "tower", {"x": s.hearth.x + 48, "y": s.hearth.y})
	Fixtures.build(s, "barracks", {"x": s.hearth.x, "y": s.hearth.y - 48})
	Fixtures.build(s, "stone_tower", {"x": s.hearth.x - 48, "y": s.hearth.y})
	Fixtures.build(s, "archery", Rules.suggested_site(s, "archery"))
	s.hero.x += 48
	return s


static func _placement() -> String:
	var s := _camp()
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	var tower: Dictionary = s.buildings[1]
	var site := {"x": tower.x + Rules.TILE, "y": tower.y}
	var cell := floori(site.y / Rules.TILE) * int(s.map.cols) + floori(site.x / Rules.TILE)
	s.map.nodes.clear()
	Rules.index_resources(s.map)
	s.map.tiles[cell + 1] = "water"
	s.map.tiles[cell] = "water"
	s.stock.stone = 0
	var stock: Dictionary = s.stock.duplicate()
	if Rules.build(s, "tower", site) != "Find dry land":
		return "allowed a tower in water"
	s.map.tiles[cell] = "mountain"
	if Rules.build(s, "tower", site) != "Find level ground":
		return "allowed a tower on a mountain"
	s.map.tiles[cell] = "grass"
	s.map.tiles[cell - s.map.cols] = "mountain"
	s.map.tiles[cell + s.map.cols] = "water"
	if Rules.build(s, "tower", tower) != "Site occupied" or Rules.build(s, "farm", site) != "Site occupied":
		return "tower overlapped a building"
	if s.stock != stock:
		return "invalid tower site charged resources"
	s.stock.wood = 4
	if Rules.build(s, "tower", site) or s.stock.wood or s.stock.stone:
		return "one dry tile should fit a second tower without paying for invalid sites"

	var behind := {"kind": "tower", "x": tower.x, "y": tower.y - Rules.TILE}
	var node := {"id": "wood", "kind": "wood", "x": behind.x, "y": behind.y, "amount": 1}
	s.map.nodes.append(node)
	Rules.index_resources(s.map)
	if Rules.site_error(s, behind) != "Clear resources first":
		return "a resource on the tower base should block placement"
	node.y -= Rules.TILE
	Rules.index_resources(s.map)
	s.stock.wood = 4
	if Rules.site_error(s, behind) or Rules.build(s, "tower", behind):
		return "a tower should fit between a resource and another tower one tile away"
	return ""


static func _orders() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	if not Rules.post_troop(s, tower, s.people[0]):
		return "posted an untrained settler"
	Rules.train(s, "guard")
	var guard: Dictionary = s.people[0]
	guard.hp = 60
	s.rally = true
	s.hero.x += 38
	if not Rules.post_troop(s, tower, guard):
		return "posted at a distant tower"
	s.hero.x -= 1
	if not Rules.post_troop(s, tower.duplicate(), guard) or not Rules.post_troop(s, s.hearth, guard):
		return "allowed a foreign or invalid post"
	if not Rules.post_troop(s, tower, guard.duplicate()):
		return "posted a soldier outside the roster"
	var stock: Dictionary = s.stock.duplicate()
	if Rules.post_troop(s, tower, guard) or s.rally or Rules.free_troops(s, "guard") or guard.post != tower.id or s.stock != stock:
		return "last guard should leave the rally to hold the tower"
	s.hero.x = s.buildings[3].x
	if not Rules.post_troop(s, s.buildings[3], guard) or Rules.posted_troop(s, s.buildings[3], "guard"):
		return "assigned a guard to two towers"
	Rules.train(s, "guard")
	s.hero.x = tower.x
	if not Rules.post_troop(s, tower, s.people[1]):
		return "posted two guards at the same tower"
	s.hero.x = s.buildings[3].x
	if Rules.post_troop(s, s.buildings[3], s.people[1]) or not is_same(Rules.posted_troop(s, s.buildings[3], "guard"), s.people[1]):
		return "second tower did not receive the second guard"
	s.hero.x = tower.x
	stock = s.stock.duplicate()
	if Rules.recall_troop(s, tower, "guard") or guard.has("post") or guard.kind != "guard" or guard.hp != 60 or s.stock != stock:
		return "recall should preserve training, health and resources"
	Rules.release(s, s.people[1])
	return "demoted guard kept a post" if Rules.posted_troop(s, s.buildings[3], "guard") or s.people[1].has("post") else ""


static func _warning() -> String:
	var s := _camp()
	var east: Dictionary = s.buildings[1]
	var west: Dictionary = s.buildings[3]
	if Rules.train(s, "archer") or Rules.train(s, "guard"):
		return "could not train lookouts"
	var archer: Dictionary = s.people[0]
	var guard: Dictionary = s.people[1]
	s.day = 3
	Rules.step(s)
	s.clock = Rules.DUSK - Rules.DUSK_WARNING
	if Rules.lookout_report(s):
		return "an empty tower gave a warning"

	Rules.post_troop(s, east, archer)
	s.hero.x = west.x
	Rules.post_troop(s, west, guard)
	guard.x = west.x + Rules.POST_RADIUS + 1
	guard.y = west.y
	if Rules.lookout_report(s):
		return "troops still walking to their posts gave a warning"
	guard.x = west.x
	if not is_same(Rules.lookout_report(s).get("lookout"), guard):
		return "a guard on patrol should warn without a deck crew"

	archer.x = east.x
	archer.y = east.y
	s.clock -= Rules.STEP
	if Rules.lookout_report(s):
		return "lookouts called too early"
	Rules.step(s)
	var front: Dictionary = s.waves[0].positions[0]
	var closest := archer if Rules.distance(front, archer) < Rules.distance(front, guard) else guard
	var warning := Rules.lookout_report(s)
	if not is_same(warning.get("lookout"), closest) or not warning.raid or not warning.text.begins_with("Raiders "):
		return "the nearest lookout should report the first wave"

	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "could not reload the tower posts"
	var resumed := Rules.lookout_report(s)
	if not resumed or resumed.lookout.id != closest.id or resumed.text != warning.text:
		return "reload changed the lookout or raid direction"
	Rules.recall_troop(s, s.buildings[3], "guard")
	s.people[0].hp = 0
	if Rules.lookout_report(s):
		return "a recalled guard or fallen archer gave a warning"
	s.people[0].hp = 1
	s.sounds.clear()
	s.clock = Rules.DUSK - 0.01
	if not is_same(Rules.lookout_report(s).get("lookout"), s.people[0]):
		return "the deck crew should warn until the wave arrives"
	Rules.step(s)
	if Rules.lookout_report(s) or s.sounds != ["herald"]:
		return "the lookout should sound the Herald horn as the warning ends"
	return ""


static func _migrants() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Rules.train(s, "archer")
	var archer: Dictionary = s.people[0]
	archer.x = tower.x
	archer.y = tower.y
	Rules.post_troop(s, tower, archer)
	s.clock = Rules.FIRST_VISITOR
	s.elapsed = s.clock
	Rules.step(s)
	if s.sounds.count("arrival") != 1 or s.visitors.size() != 1:
		return "the lookout should signal the first migrant once"

	var guest: Dictionary = s.visitors[0]
	guest.x = s.hearth.x
	guest.y = s.hearth.y + 400
	var report := Rules.lookout_report(s)
	if not report or report.raid or report.text != "Migrant S!" or not is_same(report.lookout, archer):
		return "the deck crew should report the incoming migrant"
	s.visitors.append(guest.duplicate())
	if Rules.lookout_report(s).get("text") != "Migrants S!":
		return "the lookout should report the group together"
	s.clock = Rules.DUSK - 1
	var front := {"x": s.hearth.x + 450, "y": s.hearth.y - 450}
	var flank := {"x": front.x + 48, "y": front.y + 48}
	s.waves = [{"time": Rules.DUSK, "count": 2, "positions": [front, flank]}]
	if Rules.lookout_report(s).get("text") != "Raiders NE!":
		return "an approaching raid should take priority over migrants"

	s.waves.clear()
	Rules.recall_troop(s, tower, "deck")
	if Rules.lookout_report(s):
		return "an empty tower spotted migrants"
	Rules.post_troop(s, tower, archer)
	guest.y = s.hearth.y + 40
	if Rules.lookout_report(s):
		return "kept calling directions as the group entered the hearth light"
	for visitor in s.visitors:
		visitor.waiting = true
	return "reported migrants already at the hearth" if Rules.lookout_report(s) else ""


static func _rally() -> String:
	var s := _camp()
	Rules.train(s, "archer")
	Rules.train(s, "guard")
	s.rally = true
	var tower: Dictionary = s.buildings[1]
	if Rules.post_troop(s, tower, s.people[1]) or not s.rally or Rules.troop_counts(s).free != 1:
		return "posting a guard should keep the archer rallied"
	# West of this camp is the lake.
	s.hero.y -= 144
	for tick in 100:
		Rules.step(s)
	if Rules.distance(s.people[0], s.hero) > 38 or Rules.distance(s.people[1], tower) > 38:
		return "rally moved the posted guard or left the archer behind"
	s.people[0].hp = 0
	Rules.step(s)
	return "rally persisted after the last mobile troop fell" if s.rally else ""


static func _rally_all() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	var guard: Dictionary = s.people[0]
	var archer: Dictionary = s.people[1]
	for kind: String in ["guard", "archer"]:
		if Rules.train(s, kind) or Rules.post_troop(s, tower, Rules.free_troops(s, kind)[0]):
			return "could not staff the tower"
	for tick in 90:
		Rules.step(s)
	if not Rules.boosted_confidence(s, guard) or not Rules.manning_deck(s, archer):
		return "both soldiers must start on watch"

	s.hero.y -= 144
	s.rallyAll = true
	if Rules._on_watch(s, guard) or Rules.manning_deck(s, archer) or Rules.boosted_confidence(s, guard):
		return "rallied troops kept tower benefits"
	for tick in 120:
		Rules.step(s)
	if Rules.distance(guard, s.hero) > 38 or Rules.distance(archer, s.hero) > 38:
		return "posted troops did not march to the hero"
	if Rules.troop_counts(s).free or guard.post != tower.id or archer.post != tower.id:
		return "rally freed an occupied post"

	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed or not resumed.rallyAll or resumed.rally or not s.rallyAll:
		return "saving or loading ended the full rally"
	for run: Dictionary in [s, resumed]:
		run.rallyAll = false
		for tick in 120:
			Rules.step(run)
		if not Rules.boosted_confidence(run, run.people[0]) or not Rules.manning_deck(run, run.people[1]):
			return "ending the rally failed to restore the tower crew"
	s.rallyAll = true
	Rules.release(s, guard)
	if not s.rallyAll:
		return "releasing one soldier ended the whole rally"
	archer.hp = 0
	Rules.step(s)
	if s.rallyAll:
		return "the full rally persisted after the last soldier fell"
	return ""


static func _perimeter() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Rules.train(s, "guard")
	Rules.post_troop(s, tower, s.people[0])
	var guard: Dictionary = s.people[0]
	guard.x = tower.x + 33
	guard.y = tower.y
	var wolf := Rules.actor("wolf", {"x": tower.x + Rules.POST_RADIUS, "y": tower.y}, 50)
	s.enemies = [wolf]
	Rules.fight(s, Rules.STEP)
	if guard.x <= tower.x + 33 or wolf.hp != 50:
		return "guard missed the patrol limit or tower fired with only a guard"
	var x: float = guard.x
	wolf.x = tower.x + Rules.POST_RADIUS + 1
	Rules.fight(s, Rules.STEP)
	if guard.x >= x:
		return "guard pursued beyond the post"
	s.enemies.clear()
	for tick in 80:
		Rules.step(s)
	var start := guard.duplicate()
	for tick in 90:
		Rules.step(s)
		if Rules.distance(guard, tower) > Rules.POST_RADIUS:
			return "guard wandered outside the patrol"
	return "guard did not patrol" if Rules.distance(start, guard) < 20 else ""


static func _shore() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Rules.train(s, "guard")
	var guard: Dictionary = s.people[0]
	Rules.post_troop(s, tower, guard)
	guard.x = tower.x
	guard.y = tower.y
	# A wraith can stay in range across a narrow inlet.
	var bank := floori(tower.y / Rules.TILE) * int(s.map.cols) + floori(tower.x / Rules.TILE)
	for row in range(-4, 5):
		s.map.tiles[bank + 1 + row * s.map.cols] = "water"
	s.map.tiles[bank + 2] = "grass"
	s.enemies = [Rules.actor("wraith", {"x": tower.x + 48, "y": tower.y}, 50)]
	for tick in 150:
		Rules.step(s)
		if Rules.distance(guard, tower) > Rules.POST_RADIUS:
			return "guard left the post to go around the water"
	return ""


static func _deck() -> String:
	var s := _camp()
	if Fixtures.build(s, "chapel", Rules.suggested_site(s)) or Rules.train(s, "archer") or Rules.train(s, "priest"):
		return "could not train the tower crew"
	var east: Dictionary = s.buildings[1]
	var west: Dictionary = s.buildings[3]
	s.rally = true
	if Rules.post_troop(s, east, s.people[0]) or not Rules.post_troop(s, east, s.people[1]) or not s.rally:
		return "posting an archer should leave the priest free"
	s.hero.x = west.x
	if Rules.post_troop(s, west, s.people[1]) or s.rally:
		return "posting the last mobile troop should end rally"
	Rules.step(s)
	if Rules.deck_height(s, s.people[0]) or Rules.deck_height(s, s.people[1]):
		return "ranged troops must walk to their posts"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.buildings[3].kind != "stone_tower" or s.people[0].post != east.id or s.people[1].post != west.id:
		return "lost orders on the way to the towers"
	for tick in 90:
		Rules.step(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.deck_height(s, s.people[0]) or not Rules.deck_height(s, s.people[1]):
		return "archer and priest should stay on their decks across reloads"
	s.people[0].post = west.id
	return "accepted two soldiers on the same deck" if Saves.decode_run(Saves.encode_run(s)) else ""


static func _archer() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Rules.train(s, "archer")
	var archer: Dictionary = s.people[0]
	Rules.post_troop(s, tower, archer)
	var wolf := Rules.actor("wolf", {"x": tower.x + 165, "y": tower.y}, 50)
	s.enemies = [wolf]
	Rules.fight(s, 0)
	if wolf.hp != 50:
		return "archer fired before reaching the deck"
	archer.x = tower.x
	archer.y = tower.y
	s.effects.clear()
	Rules.fight(s, Rules.STEP)
	if wolf.hp != 38 or archer.cooldown != Rules.UNITS.archer.delay or s.effects[0].y != tower.y - Rules.DECK_HEIGHT:
		return "missing shot from the deck at the range limit"
	wolf.x = tower.x + 166
	archer.cooldown = 0.0
	Rules.fight(s, Rules.STEP)
	if wolf.hp != 38 or archer.moving or Rules.distance(archer, tower):
		return "archer chased or hit a raider beyond the deck's range"
	Rules.recall_troop(s, tower, "deck")
	wolf.x = tower.x + 135
	Rules.fight(s, Rules.STEP)
	return "recalled archer kept the bonus" if wolf.hp != 38 or not archer.moving else ""


static func _priest() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Fixtures.build(s, "chapel", Rules.suggested_site(s))
	Rules.train(s, "priest")
	var priest: Dictionary = s.people[0]
	Rules.post_troop(s, tower, priest)
	priest.x = tower.x
	priest.y = tower.y
	priest.hp = 1
	s.hero.x = tower.x + 166
	s.hero.hp = 50
	Rules.fight(s, Rules.STEP)
	if s.hero.hp != 50 or priest.hp != 1 or priest.moving:
		return "priest left the deck, healed self or reached beyond the post"
	s.hero.x -= 1
	Rules.fight(s, Rules.STEP)
	if s.hero.hp != 62 or priest.cooldown != 2 or s.effects.back().kind != "heal" or s.effects.back().y != tower.y - Rules.DECK_HEIGHT:
		return "priest did not heal from the deck at the range limit"
	for tick in 40:
		Rules.step(s)
	return "priest moved or cast again during cooldown" if s.hero.hp != 62 or Rules.distance(priest, tower) else ""


static func _rune_tower() -> String:
	var s := _camp()
	Fixtures.build(s, "chapel", Rules.suggested_site(s, "chapel"))
	var site := Rules.suggested_site(s, "rune_tower")
	s.stock.stone = 4
	if Rules.build(s, "rune_tower", site) != "Need 1 more relic" or s.stock.stone != 4 or s.sites:
		return "a Rune Tower must require a relic before charging stone"
	s.stock.relic = 1
	if not Rules.build(s, "rune_tower", s.hearth) or not s.stock.relic:
		return "an occupied site cost a relic"
	if Fixtures.build(s, "rune_tower", site) or s.stock.relic or s.stock.stone:
		return "a Rune Tower should cost one relic and four stone"
	var tower: Dictionary = s.buildings.back()
	s.hero.x = tower.x
	s.hero.y = tower.y
	s.stock.stone = 4
	for kind: String in ["guard", "archer", "priest", "priest"]:
		if Rules.train(s, kind):
			return "could not train " + kind
	for i in 2:
		if not Rules.post_troop(s, tower, s.people[i]) or s.people[i].has("post"):
			return "a non-caster took the Rune Tower"
	if Rules.post_troop(s, tower, s.people[2]) or not Rules.post_troop(s, tower, s.people[3]):
		return "the Rune Tower should hold exactly one priest"
	if Rules.spell_mana(s, s.people[2], Rules.HEAL) != 10:
		return "the runes took effect before arrival"
	for tick in 90:
		Rules.step(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.manning_deck(s, s.people[2]) or Rules.spell_mana(s, s.people[2], Rules.HEAL) != 6:
		return "lost the priest or the rune bonus on reload"
	s.rallyAll = true
	if Rules.spell_mana(s, s.people[2], Rules.HEAL) != 10:
		return "the rallied priest kept the Rune Tower discount"
	s.rallyAll = false
	s.people[2].erase("post")
	s.people[1].post = tower.id
	return "loaded an archer on a Rune Tower" if Saves.decode_run(Saves.encode_run(s)) else ""


static func _confidence() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Fixtures.build(s, "chapel", Rules.suggested_site(s))
	Rules.train(s, "guard")
	Rules.train(s, "priest")
	var guard: Dictionary = s.people[0]
	guard.x = tower.x + 50
	guard.y = tower.y
	if Rules.post_troop(s, tower, guard) or Rules.post_troop(s, tower, s.people[1]):
		return "guard and priest should share the tower"
	if Rules.boosted_confidence(s, guard):
		return "guard gained confidence before the priest arrived"
	for tick in 90:
		Rules.step(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.boosted_confidence(s, s.people[0]):
		return "reload lost the staffed tower or guard bonus"
	tower = s.buildings[1]
	guard = s.people[0]
	guard.x = tower.x + Rules.POST_RADIUS + 1
	guard.y = tower.y
	if Rules.boosted_confidence(s, guard):
		return "guard retained the bonus outside the patrol"
	guard.x -= 1
	var wolf := Rules.actor("wolf", guard, 50)
	s.enemies = [wolf]
	Rules.fight(s, 0)
	if guard.hp != guard.maxHp - 5.25 or wolf.hp != 32:
		return "expected 25% less damage and only a melee hit at a priest's tower"
	s.people[1].hp = 0
	if Rules.boosted_confidence(s, guard):
		return "a fallen priest still boosted the guard"
	s.people[1].hp = 60
	if Rules.recall_troop(s, tower, "deck") or not guard.has("post") or Rules.boosted_confidence(s, guard):
		return "deck recall removed the guard or kept the bonus"
	wolf.cooldown = 0
	s.people[1].cooldown = 1
	Rules.fight(s, 0)
	return "guard kept damage reduction after recall" if guard.hp != guard.maxHp - 12.25 else ""


static func _casualties() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	Rules.train(s, "guard")
	Rules.post_troop(s, tower, s.people[0])
	var guard: Dictionary = s.people[0]
	s.hero.x -= 100
	guard.x = tower.x
	guard.y = tower.y
	var king := Rules.actor("brute", guard, 244)
	s.enemies = [king]
	guard.hp = 1
	Rules.step(s)
	return "fallen guard kept the post" if s.losses != 1 or Rules.posted_troop(s, tower, "guard") else ""


static func _volley() -> String:
	var s := _camp()
	var tower: Dictionary = s.buildings[1]
	s.hero.cooldown = 10.0
	var first := Rules.actor("wolf", {"x": tower.x + 80, "y": tower.y}, 50)
	var second := Rules.actor("wolf", {"x": tower.x + 165, "y": tower.y}, 50)
	var far := Rules.actor("wolf", {"x": tower.x + 166, "y": tower.y}, 50)
	s.enemies = [far, second, first]
	Rules.fight(s, 0)
	tower.level = 2
	Rules.fight(s, 0)
	if first.hp != 50 or second.hp != 50 or far.hp != 50:
		return "unstaffed Watchtower fired"

	Rules.train(s, "archer")
	var archer: Dictionary = s.people[0]
	Rules.post_troop(s, tower, archer)
	archer.x = tower.x
	archer.y = tower.y
	s.effects.clear()
	s.sounds.clear()
	Rules.fight(s, 0)
	Rules.fight(s, 0)
	if first.hp != 38 or second.hp != 38 or far.hp != 50:
		return "two perches should hit two different targets once per volley"
	if s.sounds != ["bow", "bow"] or archer.cooldown != Rules.UNITS.archer.delay:
		return "a volley needs one sound per arrow and one normal cooldown"
	if s.effects.size() != 2 or s.effects[0].kind != "arrow" or s.effects[1].kind != "arrow":
		return "each perch should launch an arrow"
	if not is_same(s.effects[0].target, first) or not is_same(s.effects[1].target, second):
		return "the arrows should follow different raiders"
	if s.effects[0].duration >= s.effects[1].duration:
		return "the closer raider should be hit first"
	for arrow: Dictionary in s.effects:
		var impact: float = arrow.duration - Rules.ARROW_FADE
		if not is_equal_approx(arrow.target.hit - Rules.HIT_FLASH, impact):
			return "hit flash should start when each arrow lands"

	second.hp = 0
	archer.cooldown = 0.0
	Rules.fight(s, 0)
	if first.hp != 26 or far.hp != 50:
		return "a lone target in range should take only one hit"
	s.hero.kind = "ember"
	s.tech = [0, 1]
	archer.boost = 10.0
	archer.cooldown = 0.0
	Rules.fight(s, 0)
	if first.hp != 14 or far.hp != 38 or archer.cooldown != Rules.UNITS.archer.delay / 1.75:
		return "Far sight or Overfire did not carry over to the whole volley"

	Rules.recall_troop(s, tower, "deck")
	tower.kind = "shrine"
	second.hp = 50
	s.enemies = [second, far]
	s.sounds.clear()
	s.effects.clear()
	Rules.fight(s, 0)
	if s.sounds != ["shoot"] or s.effects.size() != 1 or s.effects[0].kind != "bolt":
		return "Night Spire should fire a single magic bolt"
	return "Night Spire fired a second bolt" if second.hp != 18 or far.hp != 38 else ""
