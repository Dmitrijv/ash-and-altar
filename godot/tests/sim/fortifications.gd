extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if not errors:
		print("Passed wall, gate and bridge checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_placement, _crossing, _passage, _barriers, _breach]:
		var issue: Variant = check.call()
		if issue == null or issue:
			errors.append("Fortifications %s: %s" % [check.get_method(), issue])
	return errors


static func _camp(volcanic := false) -> Dictionary:
	var s := Rules.create_game(471064, "warden", "ashlands" if volcanic else "valley", Rules.SMALL_MAP)
	Rules.build(s, "fire", s.hero)
	s.stock.stone = 10
	for x in range(2, 7):
		for y in range(-2, 3):
			s.map.tiles[_cell(s, x, y)] = "ash" if volcanic else "grass"
	return s


static func _tile(s: Dictionary, x: int, y := 0) -> Dictionary:
	return {"x": s.hearth.x + x * Rules.TILE, "y": s.hearth.y + y * Rules.TILE}


static func _cell(s: Dictionary, x: int, y := 0) -> int:
	var pos := _tile(s, x, y)
	return Rules._index(s.map, pos.x, pos.y)


static func _placement() -> String:
	for volcanic in [false, true]:
		var s := _camp(volcanic)
		var liquid := "magma" if volcanic else "water"
		var pos := _tile(s, 4)
		var cell := _cell(s, 4)
		s.map.tiles[cell] = liquid
		var stock: Dictionary = s.stock.duplicate()
		for kind in Rules.WALLS + Rules.GATES + (["wood_bridge"] if volcanic else []):
			if not Rules.build(s, kind, pos) or s.stock != stock or s.sites:
				return "placed or charged for %s on %s" % [kind, liquid]
		if not Rules.build(s, "stone_bridge", _tile(s, 2)) or s.stock != stock:
			return "placed a bridge on land"
		var bridge := "stone_bridge" if volcanic else "wood_bridge"
		if Rules.build(s, bridge, pos) or Rules.land(s.map, pos.x, pos.y):
			return "rejected or prematurely opened the " + bridge
		if volcanic:
			var site: Dictionary = s.sites.values()[0]
			site.kind = "wood_bridge"
			if Saves.decode_run(Saves.encode_run(s)):
				return "loaded wood construction over magma"
			site.kind = bridge
		Fixtures.finish(s)
		if not Rules.land(s.map, pos.x, pos.y) or s.map.tiles[cell] != liquid:
			return "bridge failed to preserve the terrain underneath"
		if not Rules.build(s, bridge, pos) or not Saves.decode_run(Saves.encode_run(s)):
			return "overlap or bridge reload"
		if volcanic:
			s.map.structures[cell].kind = "wood_bridge"
			if Saves.decode_run(Saves.encode_run(s)):
				return "loaded a wooden bridge over magma"
	return ""


static func _crossing() -> String:
	var s := _camp()
	for x in range(3, 6):
		for y in range(-1, 2):
			s.map.tiles[_cell(s, x, y)] = "water"
	Rules.index_terrain(s.map)
	if not Rules.build(s, "wood_bridge", _tile(s, 4)):
		return "started in open water"
	var start := _tile(s, 2)
	var end := _tile(s, 6)
	var home_paths := Rules._hearth_paths(s)
	if Rules._clear(s.map, start, end):
		return "walked on water"
	for x in range(3, 6):
		if Rules.build(s, "stone_bridge" if x == 4 else "wood_bridge", _tile(s, x)):
			return "could not queue a connected crossing"
	if s.stock.wood != 10 or s.stock.stone != 9 or Rules.worker(s, s.sites.values()[1]):
		return "incorrect cost or builder sent onto unfinished deck"
	for tick in 54:
		Rules.step(s)
	if s.sites.size() != 3 or s.sites.values()[0].remaining >= 2:
		return "no construction from the bank"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.sites.size() != 3:
		return "lost the queue on reload"
	for tick in 600:
		Rules.step(s)
		for p in s.people:
			if not Rules.land(s.map, p.x, p.y):
				return "worker in open water"
		if not s.sites:
			break
	if s.sites or not Rules._clear(s.map, start, end):
		return "unfinished crossing"
	var distances: PackedInt32Array = Rules._hearth_paths(s).distances
	if distances[_cell(s, 6)] != 6 or home_paths.distances[_cell(s, 6)] <= 6:
		return "hearth routes did not use the crossing"
	for tick in 60:
		Rules.slide(s.map, start, 2, 0)
	return "could not cross the bridge" if start.x < end.x else ""


static func _passage() -> String:
	var s := _camp()
	var pos := _tile(s, 4)
	var start := _tile(s, 3)
	var end := _tile(s, 5)
	var worker := Rules.add_settler(s, start)
	Rules.walk(s.map, worker, end, 2)
	if Fixtures.build(s, "wood_wall", pos):
		return "could not build a wall"
	if Rules._clear(s.map, start, end) or Rules.land(s.map, pos.x, pos.y):
		return "open wall tile"
	if not Rules.site_error(s, _tile(s, 5), "house") or Rules.site_error(s, _tile(s, 5), "stone_gate"):
		return "wrong footprint"
	for tick in 18:
		Rules.slide(s.map, start, 2, 0)
	if Rules._index(s.map, start.x, start.y) == _cell(s, 4):
		return "walked through a wall"
	for tick in 90:
		if Rules.walk(s.map, worker, end, 2):
			break
		if not Rules.land(s.map, worker.x, worker.y):
			return "worker walked through a wall"
	if Rules.distance(worker, end) > 4:
		return "worker failed to reroute"
	var gate := _tile(s, 4, 1)
	if Fixtures.build(s, "stone_gate", gate):
		return "could not place a gate beside a wall"
	if not Rules.land(s.map, gate.x, gate.y) or Rules.land(s.map, gate.x, gate.y, Rules.Travel.HOSTILE):
		return "wrong gate access"
	var path := Rules._route(s.map, _cell(s, 3, 1), _cell(s, 5, 1))
	return "workers avoided the gate" if path.size() != 2 or path.back() != gate else ""


static func _barriers() -> String:
	var corner := {"kind": "wood_wall"}
	var gate := {"kind": "stone_gate"}
	var map := {"cols": 4, "rows": 4, "structures": {1: corner, 5: gate, 10: {"kind": "wood_wall"}}}
	var enemy := {"x": 12, "y": 12}
	var target := {"x": 84, "y": 83.8}
	# The diagonal crosses cell 1 between two samples. The next sample is in cell 5.
	if not is_same(Rules._barrier_in_reach(map, enemy, target, 95), gate):
		return "wrong first sampled barrier"
	enemy.dest = Rules._index(map, target.x, target.y)
	enemy.path = [{"x": 84, "y": 12}]
	if not is_same(Rules._barrier_in_reach(map, enemy, target, 95), corner):
		return "ignored the next bend"
	map.structures[1] = {"kind": "wood_bridge"}
	if Rules._barrier_in_reach(map, enemy, target, 95):
		return "attacked a bridge or a wall outside the path"
	return ""


static func _breach() -> String:
	for kind in Rules.WALLS + Rules.GATES:
		var s := _camp()
		var cell := _cell(s, 4)
		if Fixtures.build(s, kind, _tile(s, 4)):
			return "failed to build " + kind
		var enemy := Rules.actor("wolf", _tile(s, 6), 43)
		s.enemies.append(enemy)
		for tick in 100:
			Rules.step(s)
			if s.map.structures[cell].hp < Rules.BUILDINGS[kind].health:
				break
		if s.map.structures[cell].hp != Rules.BUILDINGS[kind].health - Rules.UNITS.wolf.damage:
			return "no damage to " + kind
		s = Saves.decode_run(Saves.encode_run(s))
		if not s or s.map.structures[cell].hp != Rules.BUILDINGS[kind].health - Rules.UNITS.wolf.damage:
			return "lost damage on reload"
		for tick in 700:
			Rules.step(s)
			if not s.map.structures.has(cell):
				break
			if s.enemies[0].x < _tile(s, 4).x + Rules.TILE / 2:
				return "raider slipped through " + kind
		if s.map.structures or Rules.site_error(s, _tile(s, 4), kind):
			return "could not rebuild " + kind
		for tick in 50:
			Rules.step(s)
		if s.enemies[0].x >= _tile(s, 4).x:
			return "raider did not enter breach"
	return ""
