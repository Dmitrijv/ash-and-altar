extends RefCounted

const Rules = preload("res://sim/rules.gd")


class Pose:
	var actor: Dictionary
	var x: float
	var y: float
	var afloat: bool


var remainder := 0.0
var save_in := 6.0
var _previous: Array[Pose] = []
var _settled := false


func reset() -> void:
	remainder = 0.0
	_previous.clear()


func _remember(s: Dictionary) -> void:
	_settled = s.hearth != null
	var index := 0
	for group: Array in [[s.hero], s.visitors, s.people, s.enemies]:
		for actor: Dictionary in group:
			if index == _previous.size():
				_previous.append(Pose.new())
			var before := _previous[index]
			before.actor = actor
			before.x = actor.x
			before.y = actor.y
			before.afloat = actor.has("voyage")
			index += 1
	_previous.resize(index)


func _previous_pose(actor: Dictionary, index: int, shifted: Dictionary) -> Pose:
	if index < _previous.size() and is_same(_previous[index].actor, actor):
		return _previous[index]
	# Index the remaining poses only after a shift. Equal raiders can be distinct actors.
	if shifted.is_empty():
		if index >= _previous.size():
			return null
		for i in range(index, _previous.size()):
			var pose := _previous[i]
			shifted.get_or_add(pose.actor, []).append(pose)
	for before: Pose in shifted.get(actor, []):
		if is_same(before.actor, actor):
			return before
	return null


func _interpolate(actor: Dictionary, index: int, shifted: Dictionary) -> Dictionary:
	var before := _previous_pose(actor, index, shifted)
	if not before or (before.x == actor.x and before.y == actor.y):
		return actor
	# Boarding and landing swap the sprite and its tile in the same tick.
	if before.afloat != actor.has("voyage"):
		return actor
	var pose := actor.duplicate()
	pose.x = lerpf(before.x, actor.x, remainder / Rules.STEP)
	pose.y = lerpf(before.y, actor.y, remainder / Rules.STEP)
	return pose


func render_state(s: Dictionary) -> Dictionary:
	# Lighting the hearth repositions the hero immediately between ticks.
	if s.is_empty() or _previous.is_empty() or _settled != (s.hearth != null):
		return s
	var frame := s.duplicate()
	frame.remainder = remainder
	var shifted := {}
	frame.hero = _interpolate(s.hero, 0, shifted)
	var index := 1
	for group: String in ["visitors", "people", "enemies"]:
		var poses := []
		for actor: Dictionary in s[group]:
			poses.append(_interpolate(actor, index, shifted))
			index += 1
		frame[group] = poses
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
		Rules.step(s, ui.step_input())
		if s.status != "playing":
			ui.open(s.status)
			reset()
			break

	save_in -= seconds
	if ready and save_in <= 0.000001:
		if s.status == "playing":
			ui.persist(true)
		save_in = 6.0 + fmod(save_in, 6.0)
