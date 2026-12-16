extends RefCounted

const Rules = preload("res://sim/rules.gd")

var remainder := 0.0
var save_in := 6.0
var _previous: Array[Dictionary] = []
var _settled := false


func reset() -> void:
	remainder = 0.0
	_previous.clear()


func _remember(s: Dictionary) -> void:
	_previous.clear()
	_settled = s.hearth != null
	for actor in [s.hero] + s.visitors + s.people + s.enemies:
		_previous.append({"actor": actor, "x": actor.x, "y": actor.y, "afloat": actor.has("voyage")})


func _interpolate(actor: Dictionary) -> Dictionary:
	# Raids and deaths can change array indices. Enemies have no persistent ID.
	for before in _previous:
		if not is_same(before.actor, actor):
			continue
		if before.x == actor.x and before.y == actor.y:
			return actor
		# Boarding and landing swap the sprite and its tile in the same tick.
		if before.afloat != actor.has("voyage"):
			return actor
		var pose := actor.duplicate()
		pose.x = lerpf(before.x, actor.x, remainder / Rules.STEP)
		pose.y = lerpf(before.y, actor.y, remainder / Rules.STEP)
		return pose
	return actor


func render_state(s: Dictionary) -> Dictionary:
	# Lighting the hearth repositions the hero immediately between ticks.
	if s.is_empty() or _previous.is_empty() or _settled != (s.hearth != null):
		return s
	var frame := s.duplicate()
	frame.hero = _interpolate(s.hero)
	frame.people = s.people.map(_interpolate)
	frame.enemies = s.enemies.map(_interpolate)
	frame.visitors = s.visitors.map(_interpolate)
	return frame


func advance(ui: RefCounted, seconds: float) -> void:
	var ready: bool = ui.autosave_ready()
	if ui.panel or not ui.game:
		reset()
		if not ui.game:
			save_in = 6.0
		return

	var s: Dictionary = ui.game
	remainder += minf(seconds, 0.1) * ui.speed
	while remainder >= Rules.STEP:
		remainder -= Rules.STEP
		if remainder < Rules.STEP:
			_remember(s)
		Rules.step(s, ui.move)
		if s.status != "playing":
			ui.open(s.status)
			reset()
			break

	save_in -= seconds
	if ready and save_in <= 0.000001:
		if s.status == "playing":
			ui.persist(true)
		save_in = 6.0 + fmod(save_in, 6.0)
