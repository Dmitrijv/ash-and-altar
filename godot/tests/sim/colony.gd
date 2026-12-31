extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_scouting, _weather, _routing, _work_targets, _placement, _site_plan, _construction, _builder_route, _queue, _food_balance, _woodcutting, _delivery, _casualty, _troops, _altar, _visitors, _losses]:
		var issue: String = check.call()
		if issue:
			issues.append("%s: %s" % [check.get_method(), issue])
	for hero in ["warden", "ember"]:
		var issue := _research(hero)
		if issue:
			issues.append(hero + ": " + issue)
	return issues


static func _settle(seed: int = 42, hero: String = "warden") -> Dictionary:
	var s := Rules.create_game(seed, hero)
	Rules.build(s, "fire", s.hero)
	return s


static func _scouting() -> String:
	var s := Rules.create_game(42)
	Rules.dodge(s, {"x": -1, "y": 0})
	for tick in 3750:
		Rules.step(s)
	if s.hero.x >= s.map.sites[0].x or s.hero.dodge != 0:
		return "scouting did not move the hero and cool down dodge"
	if s.rng != s.seed or s.elapsed or s.clock or s.visitors or s.enemies or s.stock.food != 20:
		return "time, economy or RNG advanced before settlement"
	if s.people.any(func(p): return p.hunger > 0):
		return "settlers became hungry before settlement"
	return ""


static func _weather() -> String:
	var s := _settle()
	var forecasts: Array[String] = []
	var count := Rules.FORECASTS.size()
	for front in count * 2:
		var before: String = s.weather
		s.news.clear()
		s.quietUntil = 0.0
		s.nextWeather = s.elapsed
		Rules.step(s)
		var kind: String = s.weather
		if not front and kind != "rain":
			return "first rain"
		if s.news.size() != int(kind == "rain"):
			return "only weather with a harvest effect should interrupt the valley HUD"
		if s.previousWeather != before or kind == before or Rules.weather_blend(s) != 0:
			return "unexpected weather transition"
		if kind in forecasts.slice(0 if front < count else count):
			return "repeated weather before all forecasts appeared"
		forecasts.append(kind)
		var duration: float = s.nextWeather - s.elapsed
		if duration < Rules.WEATHER_DURATION.x or duration > Rules.WEATHER_DURATION.y:
			return "weather duration"
		var half := 90 if kind in ["rain", "storm"] else 180
		for i in half:
			Rules.step(s)
		if kind == "scattered" or before == "scattered":
			var next := Rules._next_weather(s)
			s = Saves.decode_run(Saves.encode_run(s))
			if not s or s.weather != kind or s.previousWeather != before or Rules._next_weather(s) != next:
				return "scattered clouds or next forecast lost on reload"
		if absf(Rules.weather_blend(s) - 0.5) > 0.000001:
			return "weather midpoint"
		for i in half - 1:
			Rules.step(s)
		if "thunder" in s.sounds:
			return "thunder before storm settled"
		Rules.step(s)
		Rules.step(s)
		if Rules.weather_blend(s) != 1:
			return "weather failed to settle"
		s.sounds.clear()
	if forecasts.slice(0, count) == forecasts.slice(count):
		return "weather order repeated"
	return ""


static func _routing() -> String:
	var map := {"cols": 3, "rows": 3, "tiles": []}
	map.tiles.resize(9)
	map.tiles.fill("grass")
	map.tiles[4] = "water"
	map.tiles[1] = "meadow"
	if Rules.land(map, -1, 0) or Rules.land(map, 72, 0) or Rules.land(map, 12, -1):
		return "outside coordinates resolved to grass"
	var a := Rules.actor("settler", {"x": 12, "y": 36}, 55)
	var goal := {"x": 60, "y": 36}
	Rules.walk(map, a, goal, 2)
	if a.dest != 5 or a.path.size() != 4 or a.path.back().y != 12:
		return "route did not prefer up over down"
	for tick in 60:
		Rules.walk(map, a, goal, 2)
		if not Rules.land(map, a.x, a.y):
			return "walk crossed water"
	if Rules.distance(a, goal) > 4:
		return "walk failed to arrive"
	for from: int in 9:
		for to: int in 9:
			var start := Rules.cell_center(map, from)
			var end := Rules.cell_center(map, to)
			var steps := ceilf(Rules.distance(start, end) / 5.0)
			var clear := true
			for i in range(1, int(steps)):
				if not Rules.land(map, start.x + (end.x - start.x) * i / steps, start.y + (end.y - start.y) * i / steps):
					clear = false
					break
			if Rules._clear(map, start, end) != clear:
				return "direct path changed between tiles %d and %d" % [from, to]
	map.tiles[4] = "mountain"
	map.tiles[7] = "water"
	if Rules.land(map, 36, 36) or not Rules.land(map, 36, 12):
		return "mountain or meadow passability"
	var returning := Rules.actor("settler", goal, 55)
	Rules.walk(map, returning, {"x": 12, "y": 36}, 2)
	if returning.path.size() != 4 or returning.path.back().y != 12:
		return "missing meadow route around mountain"
	var p := {"x": 12, "y": 12}
	Rules.slide(map, p, 24, 24)
	if p.x != 36 or p.y != 12:
		return "slide did not prefer X over Y"
	var right := {"x": 60, "y": 12}
	if not is_same(Rules.nearest(p, [{"x": 12, "y": 12}, right]), right):
		return "nearest should prefer the last equal-distance target"
	var edge := {"x": 36.0, "y": 36.0}
	var candidates := [right, edge, {"x": 36, "y": 13, "hp": 0}, {"x": 60, "y": 13}]
	if not is_same(Rules.nearest(p, candidates, 24), edge) or Rules.nearest(p, candidates, 23.999):
		return "nearest lost the inclusive radius, diagonal distance or living target tie"
	return ""


static func _work_targets() -> String:
	var s := _settle()
	var start := {"x": 36 * Rules.TILE + 12, "y": 36 * Rules.TILE + 12}
	var r := Rules.LOCAL_WORK_RADIUS
	var nodes := [
		{"id": "right", "kind": "wood", "x": start.x + r, "y": start.y, "amount": 1},
		{"id": "left", "kind": "wood", "x": start.x - r, "y": start.y, "amount": 1},
		{"id": "empty", "kind": "wood", "x": start.x, "y": start.y, "amount": 0},
		{"id": "corner", "kind": "stone", "x": start.x + r, "y": start.y + r, "amount": 1},
		{"id": "outside", "kind": "stone", "x": start.x + r + Rules.TILE, "y": start.y, "amount": 1},
		{"id": "buds", "kind": "bloom", "x": start.x, "y": start.y + Rules.TILE, "amount": 4},
	]
	s.map.nodes = nodes
	Rules.index_resources(s.map)
	var targets := Rules.work_targets(s, ["wood", "stone", "relic", "forage", "bloom"], start)
	if not is_same(targets.wood, nodes[1]) or not is_same(targets.stone, nodes[4]):
		return "Work changed the last equal-distance choice or ignored a closer resource beyond the search box"
	if targets.relic or not is_same(targets.forage, nodes[5]) or not is_same(targets.bloom, nodes[5]):
		return "Work lost an empty trade or a ripe bloom shared with forage"
	s.people[0].job = "left"
	if not is_same(Rules.find_work(s, "wood", start), nodes[0]):
		return "a newly reserved resource remained available"
	return ""


static func _placement() -> String:
	var shore := Rules.create_game(100000, "warden", "valley", Rules.SMALL_MAP)
	Rules.build(shore, "fire", {"x": 108, "y": 108})
	var site := Rules.suggested_site(shore)
	if site.x != 180 or site.y != 300 or Rules.build(shore, "house", site):
		return "missed distant cottage site"
	# The settlers start on the other side of this valley.
	for tick in 1800:
		Rules.step(shore)
	if Rules.capacity(shore) != 9:
		return "builder did not reach distant cottage"
	var s := _settle()
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	var before: Dictionary = s.stock.duplicate()
	site = Rules.suggested_site(s)
	if site.x != s.hearth.x + 48 or site.y != s.hearth.y:
		return "lost original order on equal placement distances"
	var index := floori(site.y / float(Rules.TILE)) * int(s.map.cols) + floori(site.x / float(Rules.TILE))
	s.map.tiles[index + 1] = "water"
	if Rules.build(s, "farm", site) != "Find dry land":
		return "water between dry corners"
	s.map.tiles[index + 1] = "mountain"
	if Rules.build(s, "farm", site) != "Find level ground":
		return "mountain on building site"
	s.map.tiles[index + 1] = "meadow"
	if Rules.site_error(s, site):
		return "meadows should allow building"
	if Rules.build(s, "farm", s.hearth) != "Site occupied":
		return "overlap"
	if Rules.build(s, "farm", {"x": s.hearth.x + 228, "y": s.hearth.y}) != "Outside build area":
		return "building radius"
	if s.stock != before or s.buildings.size() != 1:
		return "invalid placement charged or built"
	s.stock.wood = 0
	if Rules.build(s, "farm", site) != "Need 5 more timber" or s.stock.wood:
		return "empty stock"
	return ""


static func _site_plan() -> String:
	var s := _settle()
	s.sites["mill"] = {"kind": "mill", "x": s.hearth.x + 3 * Rules.TILE, "y": s.hearth.y}
	s.buildings.append({"kind": "campfire", "x": s.hearth.x + 8 * Rules.TILE, "y": s.hearth.y})
	var quarry := Rules.suggested_site(s, "quarry")
	quarry.kind = "quarry"
	s.sites["quarry"] = quarry
	for kind: String in ["house", "tower", "mill", "campfire", "quarry"]:
		var plan := Rules.site_plan(s, kind)
		var points := plan.area.keys()
		if kind == "quarry":
			var face := Rules.quarry_face(s.map, quarry)
			if face < 0:
				return "test valley needs an accessible mountain"
			for cell in Rules.neighbors(s.map, face):
				var pos := Rules.cell_center(s.map, cell)
				points.append(Vector2i(pos.x, pos.y))
		for point: Vector2i in points:
			var pos := {"x": point.x, "y": point.y}
			if Rules.site_error(s, pos, kind, plan) != Rules.site_error(s, pos, kind):
				return "%s preview disagrees with placement at %s" % [kind, point]
	return ""


static func _construction() -> String:
	var s := _settle()
	var pos := Rules.suggested_site(s, "house")
	if Rules.build(s, "house", pos) or Rules.capacity(s) != Rules.CAPACITY or Rules.idle(s).size() != 3:
		return "a cottage needs a builder before it adds beds"
	var site: Dictionary = s.sites.values()[0]
	var p: Dictionary = Rules.worker(s, site)
	var stock: Dictionary = s.stock.duplicate()
	if stock.wood != 7 or stock.stone != 1 or Rules.build(s, "tower", pos) != "Site occupied" or s.stock != stock:
		return "construction must charge once and reserve the footprint"
	Rules.step(s)
	if not p.moving or site.remaining != Rules.build_seconds("house"):
		return "construction started before the builder arrived"
	for tick in 90:
		Rules.step(s)
	var remaining: float = site.remaining
	if remaining >= Rules.build_seconds("house") or Rules.release(s, p):
		return "no progress or unable to recall builder"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.sites.has(site.id):
		return "lost paused site"
	site = s.sites[site.id]
	for tick in 30:
		Rules.step(s)
	if Rules.worker(s, site) or not is_equal_approx(site.remaining, remaining) or Rules.resume_site(s, site):
		return "paused site advanced or failed to resume"
	for tick in 60:
		Rules.step(s)
	if site.remaining >= remaining:
		return "builder did not return to the site"
	remaining = site.remaining
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not Rules.worker(saved, site) or not is_same(saved.hearth, saved.buildings[0]):
		return "lost active builder or hearth"
	for game: Dictionary in [s, saved]:
		for tick in ceili(remaining / Rules.STEP - 0.000001) - 1:
			Rules.step(game)
		if not game.sites or Rules.capacity(game) != Rules.CAPACITY:
			return "early completion"
		Rules.step(game)
		if game.sites or Rules.capacity(game) != 9 or game.stock != stock or Rules.idle(game).size() != 4:
			return "incorrect completion or reload divergence"
	site.remaining = -1
	s.sites[site.id] = site
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted invalid site"
	return ""


static func _builder_route() -> String:
	for kind in ["tower", "house", "mill"]:
		var s := _settle()
		s.tech = [Rules.Tech.TOOLCRAFT, Rules.Tech.MILLING]
		if Rules.build(s, kind, Rules.suggested_site(s, kind)):
			return "could not place " + kind
		var site: Dictionary = s.sites.values()[0]
		var base := Rules.site_rect(site)
		var p: Dictionary = Rules.worker(s, site)
		var corners := {}
		for tick in 600:
			Rules.step(s)
			if not s.sites:
				break
			if not p.work or p.moving:
				continue
			var impact := Vector2(p.x + p.facing * 12, p.y - 4)
			if not base.has_point(impact):
				return "builder missed the " + kind + " frame"
			var offset := impact - base.get_center()
			if absf(offset.x) >= base.size.x * 0.5 - 5:
				corners[offset.sign()] = true
		if s.sites or corners.size() != 4:
			return "builder did not work all four corners of " + kind
	return ""


static func _queue() -> String:
	var s := _settle()
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	for p in s.people:
		Rules.assign(s, Rules.find_work(s, "wood"))
	if Rules.build(s, "farm", Rules.suggested_site(s)) or Rules.build(s, "barracks", Rules.suggested_site(s)):
		return "could not queue sites"
	var farm: Dictionary = s.sites.values()[0]
	if Rules.find_work(s, "farm") or not Rules.assign(s, farm) or Rules.training_site(s, "guard") or not Rules.locked(s, "barracks"):
		return "unfinished building in use or duplicate allowed"
	for tick in 30:
		Rules.step(s)
	if Rules.worker(s, farm) or farm.remaining != Rules.build_seconds("farm"):
		return "queued site displaced a worker"
	Rules.release(s, s.people[0])
	for tick in 90:
		Rules.step(s)
	if Rules.worker(s, farm) != s.people[0] or farm.remaining >= Rules.build_seconds("farm"):
		return "free worker did not start first site"
	s.people[0].hp = 0
	Rules.step(s)
	var left: float = farm.remaining
	Rules.release(s, s.people[0])
	Rules.step(s)
	if not Rules.worker(s, farm) or farm.remaining > left:
		return "builder loss reset progress"
	for tick in 720:
		Rules.step(s)
	if s.sites or not Rules.training_site(s, "guard") or not Rules.find_work(s, "farm"):
		return "builder did not finish both sites"
	return ""


static func _food_balance() -> String:
	var s := Rules.create_game(42)
	if Rules.food_balance(s) != 0:
		return "no meals before settlement"
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Fixtures.build(s, "farm", Rules.suggested_site(s))
	var plot: Dictionary = s.buildings.back()
	s.stock.food = 0
	if Rules.food_balance(s) != -4:
		return "an empty farm cannot feed the camp"
	Rules.assign(s, plot)
	if Rules.food_balance(s) != 2:
		return "one farmer should feed six per meal"
	for i in 2:
		Rules.add_settler(s, s.hearth)
	s.people.back().kind = "guard"
	if Rules.food_balance(s) != 0:
		return "troops eat too"
	s.weather = "rain"
	s.tech = [0, 1]
	if not is_equal_approx(Rules.food_balance(s), 4.35):
		return "rain and Deep soil should stack"
	plot.boost = 14.0
	if not is_equal_approx(Rules.food_balance(s), 14.7):
		return "Wildheart should double production"
	Rules.release(s, Rules.worker(s, plot))
	if Rules.food_balance(s) != -6:
		return "recalling the farmer should stop production"
	return ""


static func _woodcutting() -> String:
	var s := _settle()
	var tree: Dictionary = Rules.find_work(s, "wood")
	var cutter: Dictionary = s.people[0]
	Rules.assign(s, tree, cutter.id)
	cutter.x = tree.x
	cutter.y = tree.y
	var timber: int = tree.amount
	var stock: int = s.stock.wood
	for tick in 240:
		s.sounds.clear()
		Rules.step(s)
		if tree.has("felledAt"):
			break
	if not tree.has("felledAt") or s.sounds != ["chop", "tree-fall"]:
		return "the tree must fall on an axe strike"
	if cutter.carrying or cutter.load or tree.amount != timber or s.stock.wood != stock:
		return "felling yielded timber"

	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed:
		return "could not resume during a fall"
	var worker: Dictionary = resumed.people[1]
	var log_site: Dictionary = Rules.employed_at(resumed, resumed.people[0])
	if log_site.get("felledAt") != tree.felledAt:
		return "lost the felled tree on reload"
	if Rules.release(resumed, resumed.people[0]) or Rules.assign(resumed, log_site, worker.id):
		return "could not reassign the log"
	for tick in 600:
		Rules.step(resumed)
		if worker.carrying:
			break
	if "tree-fall" in resumed.sounds or "chop" not in resumed.sounds or log_site.felledAt != tree.felledAt:
		return "the next worker must chop the log without felling it again"
	if worker.carrying != "wood" or log_site.amount != timber - 1 or resumed.stock.wood != stock:
		return "log pickup changed the load or credited timber early"
	return ""


static func _delivery() -> String:
	# The relic must be inside building range to test the reservation after pickup.
	var s := _settle(121010)
	var relic: Dictionary = Rules.find_work(s, "relic")
	if Rules.assign(s, relic) or Rules.assign(s, relic) != "Already staffed":
		return "duplicate worker"
	var carrier: Dictionary = Rules.worker(s, relic)
	for i in 600:
		if carrier.carrying:
			break
		Rules.step(s)
	if carrier.carrying != "relic" or s.stock.relic or relic.amount:
		return "relic pickup"
	if Rules.release(s, carrier) != "Wait for delivery" or Rules.site_error(s, relic) != "Wait for delivery":
		return "transit did not reserve the site and carrier"
	for i in 600:
		Rules.step(s)
	if s.stock.relic != 1 or carrier.job or Rules.site_error(s, relic):
		return "relic site not released after delivery"
	return ""


static func _casualty() -> String:
	var s := _settle()
	var relic: Dictionary = Rules.find_work(s, "relic")
	Rules.assign(s, relic)
	for i in 237:
		Rules.step(s)
	if s.people[0].carrying != "relic":
		return "missing relic at pickup"
	s.people[0].hp = 0
	Rules.step(s)
	if relic.amount != 1 or s.stock.relic or s.losses != 1 or Rules.assign(s, relic):
		return "cargo was not returned to the site"
	for i in 600:
		Rules.step(s)
	if relic.amount != 0 or s.stock.relic != 1:
		return "lost or duplicated cargo after reassignment"
	return ""


static func _learn(s: Dictionary, id: int) -> String:
	var issue := Rules.research(s, id)
	if issue:
		return issue
	for tick in roundi(Rules.Tech.NODES[id].seconds / Rules.STEP):
		Rules.advance_research(s)
	return "" if id in s.tech else "research unfinished"


static func _research(hero: String) -> String:
	var s := _settle(9, hero)
	s.stock.stone = 7
	s.stock.wood = 24
	var site := Rules.suggested_site(s)
	var building: String = Rules.hero_data(s).building
	var opposite := "grove" if hero == "ember" else "forge"
	if not Rules.build(s, building, site) or not Rules.build(s, opposite, site):
		return "built locked building"
	if not Rules.research(s, 1) or Rules.research(s, 0) or not Rules.research(s, 0):
		return "research prerequisites"
	var ore: Dictionary = Rules.find_work(s, "stone")
	Rules.assign(s, ore)
	for i in 6600:
		if not Rules.worker(s, ore):
			break
		Rules.step(s)
	if ore.amount or s.stock.stone != 12 or Rules.build(s, building, site):
		return "miner failed to empty the deposit or unique building failed"
	if _learn(s, 1) or not Rules.research(s, 3) or _learn(s, 2):
		return "branch prerequisites"
	if Rules.research(s, 3) != "Need 1 more relic":
		return "relic required"
	Rules.assign(s, Rules.find_work(s, "relic"))
	for i in 600:
		if s.stock.relic:
			break
		Rules.step(s)
	if _learn(s, 3) or s.stock.relic or s.tech != [0, 1, 2, 3]:
		return "final research"
	if Rules.defense_range(s, "farm") or Rules.defense_range(s, "tower") or Rules.defense_range(s, "shrine") != (214 if hero == "ember" else 174):
		return "defense range"
	if Rules.sight_radius(s, {"kind": "tower"}) != (256 if hero == "ember" else 216):
		return "Watchtower night sight"
	s.hearth.hp = 100
	s.people[0].hp = 1
	s.enemies.append(Rules.actor("wolf", s.hero, 43))
	if Rules.cast(s) or not Rules.cast(s) or s.people[0].hp != (51 if hero == "ember" else 55):
		return "power healing or cooldown"
	if hero == "ember" and (s.enemies[0].hp != 3 or not s.hearth.boost or s.buildings[1].boost):
		return "Overfire"
	if hero == "warden" and s.hearth.hp != 160:
		return "Evergreen"
	return ""


static func _troops() -> String:
	var s := _settle()
	s.stock.stone += 2
	if Fixtures.build(s, "barracks", Rules.suggested_site(s)) or Rules.train(s, "guard"):
		return "train"
	var guard: Dictionary = s.people[0]
	s.hero.x += 160
	for rally in [true, false]:
		s.rally = rally
		var goal: Dictionary = s.hero if rally else s.hearth
		for i in 600:
			if Rules.distance(guard, goal) < 44:
				break
			Rules.step(s)
			if not Rules.land(s.map, guard.x, guard.y):
				return "guard walked on water"
		if Rules.distance(guard, goal) >= 44:
			return "rally or recall"
	var paid: Dictionary = s.stock.duplicate()
	if Rules.release(s, guard) or guard.kind != "settler" or s.stock != paid:
		return "dismissal"
	if not Rules.repair(s):
		return "full-health repair"
	s.hearth.hp -= 80
	if Rules.repair(s) or s.hearth.hp != s.hearth.maxHp - 10:
		return "hearth repair"
	for person in s.people:
		Rules.assign(s, Rules.find_work(s, "wood"))
	if Rules.train(s, "guard") != "No idle settlers" or Rules.assign(s, Rules.find_work(s, "stone")) != "No idle settlers":
		return "insufficient workers"
	return ""


static func _altar() -> String:
	var s := _settle()
	var site := Rules.suggested_site(s)
	if not Rules.build(s, "shrine", site) or not Rules.sacrifice(s):
		return "altar prerequisite"
	Rules.assign(s, Rules.find_work(s, "stone"), 3)
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	if Rules.sacrifice(s) or not Rules.sacrifice(s):
		return "altar repeat"
	if s.people.size() != 3 or s.people[0].id != 2 or s.losses != 1:
		return "altar did not take exactly one idle settler"
	for i in 120 * 30:
		Rules.step(s)
	return Rules.build(s, "shrine", site)


static func _visitors() -> String:
	var s := _settle()
	for i in (Rules.FIRST_VISITOR + 15) * 30:
		Rules.step(s)
	if s.visitors.size() != 1 or not s.visitors[0].waiting or Rules.welcome(s, s.visitors[0], true) or s.people.size() != 5:
		return "welcome"
	Rules.add_settler(s, s.hearth)
	s.quietUntil = 0.0
	s.nextVisitor = s.elapsed
	for i in 450:
		Rules.step(s)
	var visitor: Dictionary = s.visitors[0]
	if not visitor.waiting or Rules.welcome(s, visitor, true) != "Build a cottage first" or not is_same(visitor, s.visitors[0]):
		return "full beds"
	if Rules.welcome(s, visitor, false) or s.visitors or s.people.size() != 6:
		return "refusal"
	return ""


static func _losses() -> String:
	var s := _settle()
	Fixtures.build(s, "barracks", Rules.suggested_site(s))
	Rules.train(s, "guard")
	s.stock.food = 0
	for i in Rules.MEAL * 30 + 1:
		Rules.step(s)
	if s.people.size() != 4 or s.status != "playing":
		return "one missed meal should be survivable"
	for i in Rules.MEAL * 30:
		Rules.step(s)
	if s.people or s.losses != 4 or s.status != "lost":
		return "starvation"
	for target in ["hero", "hearth"]:
		s = _settle()
		if target == "hearth":
			for ally in [s.hero] + s.people:
				ally.x += 144
		s[target].hp = 1
		s.enemies.append(Rules.actor("wolf", s.hearth, 43))
		Rules.step(s)
		if s[target].hp or s.status != "lost" or Saves.decode_run(Saves.encode_run(s)):
			return "loss of " + target
	return ""
