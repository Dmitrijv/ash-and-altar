extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	for seed in [100042, 100071]:
		var issue := _visit(seed, "guard" if seed == 100071 else "archer")
		if issue:
			errors.append("Veteran on seed %d: %s" % [seed, issue])
	var waves := _waves()
	if waves:
		errors.append(waves)
	return errors


static func _waves() -> String:
	var s := Rules.create_game(9, "ember")
	Rules.build(s, "fire", Rules.START)
	for tick in 750:
		Rules.step(s)
	if Rules.waiting(s).size() != 3 or s.people.size() != 4 or s.sounds.count("arrival") != 1:
		return "a trio should wait without taking beds and sound one arrival cue"
	var first: Array = s.visitors.duplicate(true)
	for tick in 1400:
		Rules.step(s)
	if Rules.waiting(s).size() <= 3 or s.visitors.slice(0, 3) != first:
		return "later arrivals displaced or waited for earlier travelers"
	for tick in 10:
		s.nextVisitor = s.elapsed
		Rules.step(s)
	if s.visitors.size() != Rules.VISITOR_SPOTS.size():
		return "guest capacity"
	for tick in 240:
		Rules.step(s)
	for guest in s.visitors:
		if not guest.waiting or guest.moving or Rules.distance(guest, s.hearth) > 40:
			return "travelers must park by the hearth"
		for other in s.visitors:
			if guest.id != other.id and Rules.distance(guest, other) < 16:
				return "overlapping guests"
	return ""


static func _visit(seed: int, role: String) -> String:
	var s := Rules.create_game(seed)
	Rules.build(s, "fire", Rules.START)
	for tick in 580:
		Rules.step(s)
	if s.visitors.size() != 2 or s.visitors[0].role or s.visitors[1].role != role:
		return "expected a worker and a veteran"
	if not Rules.enlist(s, s.visitors[1]) or not Rules.welcome(s, s.visitors[0], true):
		return "recruited before arrival"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or Rules.waiting(s):
		return "arrivals in transit changed on reload"
	for tick in 200:
		Rules.step(s)
	var party: Array = s.visitors
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.visitors != party or Rules.waiting(s).size() != 2:
		return "deferred offer changed on reload"
	var worker: Dictionary = s.visitors[0]
	var visitor: Dictionary = s.visitors[1]
	if not Rules.enlist(s, worker) or Rules.train(s, role) != "Build a Barracks first":
		return "workers must still train at a Barracks"
	s.stock.food = 2
	if not Rules.enlist(s, visitor) or s.stock.food != 2 or not is_same(visitor, s.visitors[1]):
		return "insufficient food cost resources or lost the offer"
	s.stock.food = 3
	var full := s.duplicate(true)
	while full.people.size() < Rules.capacity(full):
		Rules.add_settler(full, full.hearth)
	if Rules.enlist(full, full.visitors[1]) != "Build a cottage first" or full.stock.food != 3 or full.visitors.size() != 2:
		return "full beds"
	if Rules.welcome(full, full.visitors[1], false) or full.visitorsResolved != 1:
		return "refusal with full beds"
	if role == "guard":
		for p in s.people:
			if Rules.assign(s, Rules.find_work(s, "wood")):
				return "could not employ every worker"
	var expected: Dictionary = s.stock.duplicate()
	expected.food = 0
	if Rules.enlist(s, visitor) or s.stock != expected or s.visitors != [worker] or s.visitorsResolved != 1:
		return "enlistment without buildings or research"
	var soldier: Dictionary = s.people.back()
	if soldier.id != visitor.id or soldier.kind != role or soldier.hp != Rules.UNITS[role].health:
		return "wrong recruit or role"
	if not Rules.enlist(s, visitor) or not Rules.welcome(s, visitor, false) or s.visitorsResolved != 1:
		return "duplicate resolution"
	if Rules.welcome(s, worker, true) or s.people.back().id != worker.id or s.visitors or s.visitorsResolved != 2:
		return "choosing a veteran changed their companion"
	return ""
