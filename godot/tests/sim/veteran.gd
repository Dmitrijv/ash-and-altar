extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	for seed in [100042, 100071]:
		var issue := _visit(seed, "guard" if seed == 100071 else "archer")
		if issue:
			errors.append("Veteran on seed %d: %s" % [seed, issue])
	for check in [_campaign, _departure, _approach, _waves, _auto_welcome]:
		var issue: String = check.call()
		if issue:
			errors.append(issue)
	return errors


static func _campaign() -> String:
	var s := Rules.create_game(9)
	Rules.build(s, "fire", s.hero)
	Rules.step(s)
	if s.nextVisitor != 120 or s.nextWeather != 240:
		return "unexpected first visitor or rain"
	s.clock = 120.0
	s.elapsed = s.clock
	Rules.step(s)
	if s.visitors.size() != 1 or s.visitors[0].role or s.visitors[0].waiting or s.has("visitorsLeaveAt"):
		return "start with one ordinary traveler on the road"
	for tick in 600:
		Rules.step(s)
		if s.visitors[0].waiting:
			break
	if s.get("visitorsLeaveAt") != s.elapsed + Rules.CYCLE:
		return "the day of waiting must start at the hearth"
	s.elapsed = s.visitorsLeaveAt - 2 * Rules.STEP
	Rules.step(s)
	if Rules.waiting(s).size() != 1 or s.visitors.size() != 1:
		return "new group queued behind a pending offer"
	if Rules.welcome(s, s.visitors[0], false) or s.nextVisitor - s.elapsed < 480 or s.nextVisitor - s.elapsed > 960:
		return "next group must wait one to two days after resolution"
	if s.has("visitorsLeaveAt"):
		return "refusal left a deadline for the next party"
	s.nextWeather = s.nextVisitor
	s.elapsed = s.nextVisitor
	Rules.step(s)
	if s.visitors or s.quietUntil < s.elapsed + Rules.QUIET_TIME:
		return "weather and travelers interrupted together"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not is_equal_approx(saved.quietUntil, s.quietUntil):
		return "lost the quiet interval on reload"
	Rules.step(saved)
	if saved.visitors:
		return "visitor arrived during recovery"
	saved.elapsed = saved.quietUntil
	Rules.step(saved)
	if saved.visitors.size() not in [1, 2]:
		return "deferred party failed to arrive"
	return ""


static func _departure() -> String:
	var s := Rules.create_game(100071)
	Rules.build(s, "fire", s.hero)
	s.clock = Rules.FIRST_VISITOR
	s.elapsed = s.clock
	for tick in 600:
		Rules.step(s)
	if Rules.welcome(s, s.visitors[0], true):
		return "could not welcome the first worker"
	s.elapsed = s.nextVisitor
	s.nextWeather = s.elapsed + 2 * Rules.CYCLE
	for tick in 600:
		Rules.step(s)
	if Rules.waiting(s).size() != 2 or s.visitors[1].role != "guard":
		return "expected a worker and a guard by the fire"

	var deadline: float = s.visitorsLeaveAt
	s.elapsed = deadline - 2 * Rules.STEP
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not is_equal_approx(saved.visitorsLeaveAt, deadline):
		return "reloading reset the travelers' wait"
	s.erase("visitorsLeaveAt")
	var older := Saves.decode_run(Saves.encode_run(s))
	if not older or older.get("visitorsLeaveAt") != older.elapsed + Rules.CYCLE:
		return "existing campaign travelers should get a full day on upgrade"
	for invalid in ["later", s.elapsed, s.elapsed + Rules.CYCLE + 1]:
		s.visitorsLeaveAt = invalid
		if Saves.decode_run(Saves.encode_run(s)):
			return "accepted invalid departure time"

	var full := saved.duplicate(true)
	Rules.add_settler(full, full.hearth)
	full.autoWelcome = true
	var stock: Dictionary = full.stock.duplicate()
	Rules.step(full)
	if full.visitors.size() != 2:
		return "full beds should not end a visit early"
	Rules.step(full)
	if full.visitors or full.visitorsResolved != 3 or full.stock != stock or full.has("visitorsLeaveAt"):
		return "the whole party should leave together without charging the colony"
	if full.nextVisitor - full.elapsed < Rules.CYCLE or full.nextVisitor - full.elapsed > 2 * Rules.CYCLE:
		return "departure did not schedule the next visit"

	saved.autoWelcome = true
	Rules.step(saved)
	if saved.visitors.size() != 1 or saved.visitors[0].role != "guard" or saved.people.size() != 6:
		return "auto-accept should take the worker before departure"
	Rules.step(saved)
	if saved.visitors or saved.visitorsResolved != 3 or saved.nextVisitor != full.nextVisitor:
		return "accepting one guest changed the party deadline or next visit"
	return ""


static func _approach() -> String:
	var s := Rules.create_game(9, "warden", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false)
	Rules.build(s, "fire", s.hero)
	Rules.step(s)
	var preview := s.duplicate(true)
	Rules._arrive(preview)
	# Walk into the original entry point. The whole trio must start out of sight.
	s.hero.x = preview.visitors[0].x
	s.hero.y = preview.visitors[0].y
	var view := Rules._spawn_view(s)
	Rules._arrive(s)
	if s.visitors.size() != 3 or s.rng != preview.rng:
		return "moving the hero changed the group or the random stream"
	for v in s.visitors:
		if view.has_point(Vector2(v.x, v.y)) or not Rules.land(s.map, v.x, v.y) or Rules.distance(v, s.hearth) < 400:
			return "travelers must start offscreen on distant land"
	for tick in 600:
		Rules._travelers(s)
	if Rules.waiting(s).size() != 3:
		return "travelers could not walk home from the alternate entry"
	return ""


static func _waves() -> String:
	var s := Rules.create_game(9, "ember", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false)
	Rules.build(s, "fire", s.hero)
	for tick in 900:
		Rules.step(s)
	if Rules.waiting(s).size() != 3 or s.people.size() != 4 or "arrival" in s.sounds:
		return "a trio should wait without taking beds or sounding a lookout cue"
	var first: Array = s.visitors.duplicate(true)
	for tick in 1350:
		Rules.step(s)
	if Rules.waiting(s).size() <= 3 or s.visitors.slice(0, 3) != first:
		return "later arrivals displaced or waited for earlier travelers"
	for tick in 10:
		s.nextVisitor = s.elapsed
		Rules.step(s)
	if s.visitors.size() != Rules.VISITOR_SPOTS.size():
		return "guest capacity"
	for tick in 600:
		Rules.step(s)
	for guest in s.visitors:
		if not guest.waiting or guest.moving or Rules.distance(guest, s.hearth) > 40:
			return "travelers must park by the hearth"
		for other in s.visitors:
			if guest.id != other.id and Rules.distance(guest, other) < 16:
				return "overlapping guests"
	return ""


static func _auto_welcome() -> String:
	var s := Rules.create_game(9, "warden", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false)
	Rules.build(s, "fire", s.hero)
	for tick in 900:
		Rules.step(s)
	s.autoWelcome = true
	s.stock.food = 0
	Rules.step(s)
	if s.people.size() != Rules.capacity(s) or s.visitorsResolved != 2 or Rules.waiting(s).size() != 1:
		return "auto-accept must fill only the free beds, including workers already waiting"
	var id: int = s.visitors[0].id
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.autoWelcome:
		return "auto-accept lost on reload"
	Rules.step(s)
	if s.visitorsResolved != 2 or Rules.build(s, "house", Rules.suggested_site(s, "house")):
		return "worker did not wait for a cottage"
	Rules.step(s)
	if s.visitors or s.visitorsResolved != 3 or s.people.back().id != id or s.stock.food != 0:
		return "a new bed should admit the waiting worker without spending food"
	return ""


static func _visit(seed: int, role: String) -> String:
	var s := Rules.create_game(seed, "warden", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false)
	Rules.build(s, "fire", s.hero)
	for tick in 580:
		Rules.step(s)
	if s.visitors.size() != 2 or s.visitors[0].role or s.visitors[1].role != role:
		return "expected a worker and a veteran"
	if not Rules.enlist(s, s.visitors[1]) or not Rules.welcome(s, s.visitors[0], true):
		return "recruited before arrival"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or Rules.waiting(s):
		return "arrivals in transit changed on reload"
	var auto := s.duplicate(true)
	auto.autoWelcome = true
	Rules.step(auto)
	if auto.visitorsResolved:
		return "auto-accepted a worker on the road"
	for tick in 400:
		Rules.step(s)
		Rules.step(auto)
	if auto.visitors != [s.visitors[1]] or auto.visitorsResolved != 1 or auto.people.back().id != s.visitors[0].id:
		return "auto-accept must leave veterans for manual review"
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
