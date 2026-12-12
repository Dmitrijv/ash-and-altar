extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	for seed in [42, 43]:
		var issue := _visit(seed, "guard" if seed == 42 else "archer")
		if issue:
			errors.append("Veteran on seed %d: %s" % [seed, issue])
	return errors


static func _arrive(s: Dictionary) -> void:
	s.visitor = Rules.actor("visitor", s.hearth, 1)
	s.visitor.waiting = true


static func _visit(seed: int, role: String) -> String:
	var s := Rules.create_game(seed)
	Rules.build(s, "fire", Rules.START)
	_arrive(s)
	if Rules.veteran(s) or not Rules.enlist(s) or Rules.welcome(s, seed == 42):
		return "first traveler must be ordinary"
	_arrive(s)
	s.visitor.met = true
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.visitor.met or Rules.veteran(s) != role:
		return "deferred offer changed on reload"
	if Rules.enlist(s) != "Build a Barracks first":
		return "enlisted without Barracks"
	if Rules.build(s, "barracks", Rules.suggested_site(s)):
		return "could not build Barracks"
	var visitor: Dictionary = s.visitor
	s.stock.food = 2
	if not Rules.enlist(s) or s.stock.food != 2 or not is_same(visitor, s.visitor):
		return "insufficient food cost resources or lost the offer"
	s.stock.food = 3
	var full := s.duplicate(true)
	while full.people.size() < Rules.capacity(full):
		Rules.add_settler(full, full.hearth)
	if Rules.enlist(full) != "Build a cottage first" or full.stock.food != 3 or not full.visitor:
		return "full beds"
	if Rules.welcome(full, false) or full.visitorsResolved != 2:
		return "refusal with full beds"
	if seed == 42:
		for p in s.people:
			if Rules.assign(s, Rules.find_work(s, "wood")):
				return "could not employ every worker"
	var expected: Dictionary = s.stock.duplicate()
	expected.food = 0
	var id: int = s.nextId
	if Rules.enlist(s) or s.stock != expected or s.visitor or s.visitorsResolved != 2:
		return "enlistment cost or resolution"
	var soldier: Dictionary = s.people.back()
	if soldier.id != id or soldier.kind != role or soldier.hp != Rules.UNITS[role].health:
		return "wrong recruit or role"
	if not Rules.enlist(s) or not Rules.welcome(s, false) or s.nextId != id + 1 or s.visitorsResolved != 2:
		return "duplicate resolution"
	_arrive(s)
	if Rules.veteran(s) or not Rules.enlist(s):
		return "third traveler offered military service"
	return ""
