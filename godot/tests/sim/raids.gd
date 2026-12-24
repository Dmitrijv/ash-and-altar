extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var issues: Array[String] = []
	for check in [_campaign, _warning, _approach, _pincer, _detours, _fields, _targets, _sight,
			_endless, _large_wave, _blast, _king]:
		var issue: String = check.call()
		if issue:
			issues.append("%s: %s" % [check.get_method(), issue])
	return issues


static func _campaign() -> String:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	if Rules.RAID_SIZES.size() != Rules.NIGHTS:
		return "missing raid sizes"
	if Rules.CYCLE != 480 or Rules.DUSK != 390 or Rules.SECOND_WAVE != 425 or Rules.NIGHTS != 15:
		return "unexpected campaign clock"
	for day in range(1, 16):
		s.day = day
		s.clock = 0.0
		s.waves.clear()
		Rules._schedule(s)
		var scout: bool = day in [4, 7, 11, 14]
		var flank: bool = day in [5, 10, 14]
		if s.waves.size() != 2 + int(scout) + int(flank) or (scout and s.waves.front().time >= Rules.DUSK):
			return "daylight pressure on day %d" % day
		var waves: Array = s.waves.slice(int(scout))
		if waves[0].time != Rules.DUSK or waves[1].time != Rules.SECOND_WAVE:
			return "incorrect night schedule"
		if flank and waves[2].time != Rules.SECOND_WAVE + 12:
			return "incorrect flank timing"
		var total: int = waves[0].count + waves[1].count + (waves[2].count if flank else 0)
		if waves[1].boss != (day == 15) or total != Rules.RAID_SIZES[day - 1]:
			return "unexpected raid on night %d" % day
	s.waves = [s.waves.back()]
	s.clock = Rules.SECOND_WAVE - Rules.RAID_WARNING
	s.elapsed = 14 * Rules.CYCLE + s.clock
	s.nextVisitor = s.elapsed
	s.nextWeather = s.elapsed
	Rules.step(s)
	if not Rules.raid_imminent(s) or Rules.lookout_report(s) or s.weather != "clear" or s.visitors:
		return "an unobserved raid should still defer weather and visitors"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.waves[0].boss:
		return "lost final warning"
	s.clock = Rules.SECOND_WAVE - 0.01
	Rules.step(s)
	if s.enemies.filter(func(e): return e.kind == "brute").size() != 1:
		return "missing King or duplicate boss"
	s.clock = Rules.CYCLE - 0.01
	Rules.step(s)
	if s.day != 15 or s.status != "playing":
		return "dawn interrupted the final battle"
	s.enemies.clear()
	Rules.step(s)
	if s.status != "won" or s.day != 16:
		return "clearing Night 15 should win"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.endless or s.status != "playing":
		return "campaign did not continue into endless"
	Rules.step(s)
	if s.waves.size() != 2 or s.waves.back().boss:
		return "first endless dawn repeated the King or lost its waves"
	return ""


static func _warning() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	Rules.step(s)
	if s.waves.map(func(w): return w.count) != [3, 3]:
		return "expected two groups of three and no scouts on the first day"
	s.clock = s.waves[0].time - Rules.DUSK_WARNING - Rules.STEP
	if Rules.raid_imminent(s):
		return "daylight warning too early"
	Rules.step(s)
	if not Rules.raid_imminent(s) or Rules.lookout_report(s):
		return "a raid without a lookout should be prepared silently"
	var positions: Array = s.waves[0].positions
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.waves[0].get("positions") != positions:
		return "reload lost the announced approach"
	var invalid := s.duplicate(true)
	var cell: int = s.map.tiles.find("water")
	invalid.waves[0].positions[0] = {"x": (cell % s.map.cols + 0.5) * Rules.TILE,
		"y": (floori(cell / float(s.map.cols)) + 0.5) * Rules.TILE}
	if Saves.decode_run(Saves.encode_run(invalid)):
		return "accepted a raid on water"
	s.clock = s.waves[0].time - 0.01
	var message: String = s.message
	Rules.step(s)
	if Rules.raid_imminent(s) or s.enemies.size() != 3 or not s.enemies[0].moving or s.message != message:
		return "the first pack must start walking without a global announcement"
	if Rules.distance(s.enemies[0], positions[0]) > Rules.TILE:
		return "first raider missed the saved warning"
	return ""


static func _approach() -> String:
	for seed in [42, 100000]:
		var shore: bool = seed == 100000
		var s := Rules.create_game(seed, "warden", "valley", Rules.SMALL_MAP if shore else Rules.LARGE_MAP)
		Rules.build(s, "fire", {"x": 108, "y": 108} if shore else s.hero)
		s.day = 2
		s.clock = Rules.SECOND_WAVE - 10
		s.waves = [{"time": Rules.SECOND_WAVE, "count": 4}]
		var forecast := Rules.raid_positions(s)
		if forecast.size() != 4 or s.rng != seed:
			return "forecast must be complete and leave RNG unchanged"
		if not shore:
			s.waves[0].positions = forecast
		# Stand at a clamped corner or walk into the forecast before it spawns.
		var vantage: Dictionary = s.hearth if shore else forecast[0]
		s.hero.x = vantage.x
		s.hero.y = vantage.y
		var positions := Rules.raid_positions(s)
		if not shore and positions == forecast:
			return "forecast stayed under the hero"
		Rules.random(s)
		s = Saves.decode_run(Saves.encode_run(s))
		if not s or Rules.raid_positions(s) != positions:
			return "weather or reload changed the forecast"
		var before: int = s.rng
		s.clock = Rules.SECOND_WAVE
		Rules.spawn_raid(s, 4)
		if s.rng != before or s.enemies.size() != 4:
			return "raid changed ambient random draws or enemy count"
		var left := clampf(s.hero.x - 640, -48, s.map.cols * Rules.TILE - 1232)
		var top := clampf(s.hero.y - 370, -135, s.map.rows * Rules.TILE - 620)
		var view := Rect2(left, top, 1280, 720)
		for i in 4:
			var e: Dictionary = s.enemies[i]
			if view.intersects(Rect2(e.x - 32, e.y - 54, 64, 72)) or not Rules.land(s.map, e.x, e.y):
				return "raider spawned in view or on blocked ground"
			if Rules.distance(e, positions[i]) > 0.001 or Rules.distance(e, positions[0]) > 150:
				return "spawn missed the announced approach"
		if Rules.distance(positions[0], positions[2]) < 100:
			return "the second pair should trail the first"
		s = Saves.decode_run(Saves.encode_run(s))
		if not s or s.enemies[3].kind != "husk":
			return "reload lost the husk"
		# Let every attacker reach an undefended hearth via normal combat movement.
		s.people.clear()
		s.hero.x = 12.0
		s.hero.y = 12.0
		for i in 45 * 30:
			Rules.fight(s, Rules.STEP)
			if s.enemies.all(func(e): return e.attack > 0):
				break
		if not s.enemies.all(func(e): return e.attack > 0 and Rules.distance(e, s.hearth) <= Rules.UNITS[e.kind].range + 11):
			return "raiders failed to walk to the hearth and strike it on seed %d" % seed
	return ""


static func _pincer() -> String:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	s.day = 10
	s.clock = Rules.SECOND_WAVE - 0.01
	s.waves = Rules._day_waves(s).slice(1)
	Rules.step(s)
	var first: Dictionary = s.enemies[0]
	if first.kind != "husk" or s.enemies[2].kind != "wraith":
		return "expected a husk screen ahead of the wraiths"
	var size: int = s.enemies.size()
	s.clock = Rules.FLANK_WAVE - Rules.RAID_WARNING
	Rules.step(s)
	var flank: Dictionary = s.waves[0].positions[0]
	if Rules.distance(first, flank) <= maxi(Rules.distance(first, s.hearth), Rules.distance(flank, s.hearth)):
		return "both groups approached from the same side"
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed:
		return "could not resume the flank warning"
	for run: Dictionary in [s, resumed]:
		run.clock = Rules.FLANK_WAVE - 0.01
		Rules.step(run)
	if s.enemies != resumed.enemies or s.enemies.size() != size + 4 or s.enemies[size].kind != "wolf":
		return "flank lost its bearing, composition or timing on reload"
	return ""


static func _detours() -> String:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	s.day = 8
	s.endless = true
	s.clock = Rules.SECOND_WAVE - 10
	s.waves = [{"time": Rules.SECOND_WAVE, "count": 16, "boss": true}]
	Rules.step(s)
	var positions: Array = s.waves[0].positions
	for tick in positions.size():
		Rules.step(s)
	var saved := Saves.encode_run(s)
	var resumed := Saves.decode_run(saved)
	if not resumed or "raidPaths" in saved or "routeMask" in saved or not s.has("raidPaths"):
		return "the route cache must belong only to the live settlement"
	for run: Dictionary in [s, resumed]:
		run.clock = Rules.SECOND_WAVE - 0.01
		Rules.step(run)
	if s.enemies.size() != 16 or s.enemies != resumed.enemies or s.rng != resumed.rng:
		return "reloading the warning changed the march"
	var home := Rules._index(s.map, s.hearth.x, s.hearth.y)
	for i in positions.size():
		var p: Dictionary = positions[i]
		var start := Rules._index(s.map, p.x, p.y)
		if not s.enemies[i].path or s.enemies[i].path != Rules._route(s.map, start, home):
			return "shared detour differs from individual search for raider %d" % i
	return ""


static func _fields() -> String:
	for region: String in Rules.REGIONS:
		var s := Rules.create_game(471064, "ember", region)
		Rules.build(s, "fire", s.hero)
		var map: Dictionary = s.map
		var home := Rules._index(map, s.hearth.x, s.hearth.y)
		var liquid := "magma" if region == "ashlands" else "water"
		var bridge := -1
		for i in map.tiles.size():
			if map.tiles[i] == liquid and Rules.near_shore(map, i):
				bridge = i
				break
		if bridge < 0:
			return "missing crossing in " + region
		for built in [false, true, false]:
			if built:
				map.structures[bridge] = {"kind": "stone_bridge"}
			else:
				map.structures.erase(bridge)
			Rules.routes_changed(s)
			var distances := PackedInt32Array()
			distances.resize(map.tiles.size())
			distances.fill(-1)
			distances[home] = 0
			var parents := Rules._paths(map, home, -1, false, distances, Rules.Travel.BREACH)
			var field := Rules._hearth_paths(s)
			if parents != field.parents or distances != field.distances or (distances[bridge] >= 0) != built:
				return "hearth field diverged in " + region
	return ""


static func _targets() -> String:
	var origin := {"x": 4.125, "y": 2.25}
	var left := {"x": 1.125, "y": 6.25, "hp": 1}
	var right := {"x": 7.125, "y": 6.25, "hp": 1}
	for targets: Array in [[left, right], [right, left], [left, right, origin.merged({"hp": 1})]]:
		var xy := Rules._positions(targets)
		for radius in [0, 4, 5, 6]:
			var expected: Variant = Rules.nearest(origin, targets, radius)
			if not is_same(expected, Rules._combat_target(origin, targets, xy, radius)):
				return "changed combat range or tie priority"
		targets.back().hp = 0
		if not is_same(Rules.nearest(origin, targets, 5), Rules._combat_target(origin, targets, xy, 5)):
			return "retargeting after a kill changed"
		targets.back().hp = 1
	return ""


static func _sight() -> String:
	var s := {
		"clock": 0.0, "tech": [],
		"hero": {"kind": "warden", "x": 200.25, "y": 200},
		"buildings": [{"kind": "tower", "x": 800, "y": 200}],
		"people": [{"kind": "guard", "x": 200, "y": 800}],
		"enemies": [
			{"kind": "crab", "x": 1500, "y": 1500},
			{"kind": "wolf", "x": 344.25, "y": 200},
			{"kind": "wolf", "x": 344.250001, "y": 200},
			{"kind": "wraith", "x": 200, "y": 908},
			{"kind": "boar", "x": 500, "y": 500},
			{"kind": "husk", "x": 920, "y": 350},
			{"kind": "wolf", "x": 920, "y": 390},
		],
	}
	if not is_same(Rules.visible_enemies(s), s.enemies):
		return "daylight hid enemies"
	for include_wildlife in [false, true]:
		var expected := []
		for enemy: Dictionary in s.enemies:
			if Rules.within_sight_range(s, enemy) or (include_wildlife and enemy.kind in ["boar", "crab"]):
				expected.append(enemy)
		var seen := Rules.sighted_enemies(s, include_wildlife)
		if seen.size() != expected.size():
			return "sight count differed from individual checks"
		for i in seen.size():
			if not is_same(seen[i], expected[i]):
				return "changed sight boundary, enemy order or identity"
	s.clock = Rules.DUSK
	if Rules.visible_enemies(s) != Rules.sighted_enemies(s):
		return "night revealed distant enemies"
	return ""


static func _endless() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	s.endless = true
	s.day = 8
	s.clock = Rules.SECOND_WAVE
	Rules.spawn_raid(s, 16, true)
	if s.enemies.size() != 16 or s.enemies.filter(func(e): return e.kind == "brute").size() != 1:
		return "endless wave lost attackers or duplicated the King"
	for i in s.enemies.size():
		if Rules.nearest(s.enemies[i], s.enemies.slice(0, i), 16):
			return "endless ranks overlap"
	return ""


static func _large_wave() -> String:
	var s := Rules.create_game(471064, "ember", "valley", Rules.SMALL_MAP)
	Rules.build(s, "fire", s.hero)
	s.hero.x -= 18.0
	s.hero.y += 16.0
	s.day = 50
	s.endless = true
	s.clock = Rules.SECOND_WAVE - 10 - Rules.STEP * 0.5
	s.waves = [{"time": Rules.SECOND_WAVE, "count": 100, "boss": true}]
	Rules.step(s)
	var positions: Array = s.waves[0].positions
	# The shore breaks this formation. Preserve the last sites of the original search.
	var last := [{"x": 420.0, "y": 1428.0}, {"x": 444.0, "y": 1404.0}]
	if positions.size() != 100 or positions.slice(-2) != last:
		return "fallback ranks changed order"
	for tick in 299:
		Rules.step(s)
	if s.enemies or s.rng != s.seed:
		return "the warning advanced the wave or RNG"
	Rules.step(s)
	if s.enemies.size() != 100:
		return "the second wave must arrive together"
	return ""


static func _blast() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	s.hero.cooldown = 10.0
	for p in s.people:
		p.x -= 160
	s.hero.x += 64
	var wraith := Rules.actor("wraith", {"x": s.hero.x + 82, "y": s.hero.y}, 54)
	s.enemies = [wraith]
	Rules.step(s)
	if not wraith.has("windup") or Rules.distance(wraith.windup, s.hero) or s.hero.hit:
		return "the wraith should mark the ground before striking"
	var resumed := Saves.decode_run(Saves.encode_run(s))
	if not resumed or resumed.enemies[0].windup != wraith.windup:
		return "lost the marked ground on reload"
	var interrupted := s.duplicate(true)
	interrupted.enemies[0].stun = 0.5
	s.hero.x -= wraith.windup.radius + 1
	for tick in roundi(wraith.windup.duration / Rules.STEP):
		for run: Dictionary in [s, resumed, interrupted]:
			Rules.step(run)
	if s.hero.hit or not resumed.hero.hit or resumed.enemies[0].has("windup"):
		return "the blast should resolve at the original position"
	if interrupted.hero.hit or interrupted.enemies[0].has("windup"):
		return "stun failed to interrupt the blast"
	var husk := Rules.actor("husk", s.hero, 65)
	s.enemies = [husk]
	Rules.step(s)
	if not husk.has("windup"):
		return "husk did not wind up"
	husk.windup.left = Rules.STEP
	Rules.dodge(s, {"x": 1, "y": 0})
	Rules.step(s)
	if s.hero.hit or husk.has("windup") or s.effects.any(func(fx): return fx.kind == "wound"):
		return "a well-timed dodge inside the hazard should avoid damage"
	return ""


static func _king() -> String:
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	s.day = 3
	var king := Rules.actor("brute", {"x": s.hearth.x + 100, "y": s.hearth.y}, 244)
	s.enemies.append(king)
	var worker: Dictionary = s.people[0]
	var archer: Dictionary = s.people[1]
	archer.kind = "archer"
	for p in [worker, archer]:
		p.x = king.x
		p.y = king.y
	Rules.fight(s, Rules.STEP)
	if not king.moving or king.attack or worker.hit or archer.hit:
		return "workers and archers must not draw the King"

	var guard: Dictionary = s.people[2]
	guard.kind = "guard"
	guard.x = king.x - 20
	guard.y = king.y
	guard.hp = 19
	Rules.fight(s, Rules.STEP)
	if king.moving or guard.hp:
		return "guard did not stop the King and take his strike"
	Rules.fight(s, Rules.STEP)
	if not king.moving:
		return "King stopped at a fallen guard"
	s.hero.x = king.x - 25
	king.cooldown = 0.0
	Rules.fight(s, Rules.STEP)
	if king.moving or not king.has("windup") or s.hero.hit:
		return "hero failed to draw a slam after the King's first strike"
	var radius: int = king.windup.radius
	s.hero.x = s.hearth.x
	for tick in roundi(king.windup.duration / Rules.STEP):
		Rules.fight(s, Rules.STEP)
	Rules.fight(s, Rules.STEP)
	if not king.moving or s.hero.hit:
		return "King failed to miss and resume his march after hero withdrew"
	king.x = s.hearth.x + 38
	king.cooldown = 0.0
	s.hero.x = king.x
	Rules.fight(s, Rules.STEP)
	if s.hearth.hp != s.hearth.maxHp - 19:
		return "hearth must take priority in range"
	king.hp = king.maxHp / 2.0
	king.cooldown = 0.0
	Rules.fight(s, Rules.STEP)
	if not king.has("windup") or king.windup.radius <= radius:
		return "the wounded King should threaten a wider area"
	for tick in roundi(king.windup.duration / Rules.STEP):
		Rules.fight(s, Rules.STEP)
	if not s.hero.hit or s.hearth.hp >= s.hearth.maxHp - 19:
		return "the slam missed defenders inside its circle"
	return ""
