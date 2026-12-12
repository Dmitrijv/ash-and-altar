extends RefCounted

const Rules = preload("res://sim/rules.gd")

var remainder := 0.0
var save_in := 6.0


func advance(ui: RefCounted, seconds: float) -> void:
	if ui.panel or not ui.game:
		remainder = 0.0
		if not ui.game:
			save_in = 6.0
		return

	var s: Dictionary = ui.game
	remainder += minf(seconds, 0.1) * ui.speed
	while remainder >= Rules.STEP:
		remainder -= Rules.STEP
		Rules.step(s, ui.move)
		if s.status != "playing":
			ui.open(s.status)
		elif s.visitor and s.visitor.get("waiting", false) and not s.visitor.get("met", false):
			s.visitor.met = true
			ui.open("visitor")
		if ui.panel:
			remainder = 0.0
			break

	save_in -= seconds
	if save_in <= 0.000001:
		if s.status == "playing":
			ui.persist()
		save_in = 6.0 + fmod(save_in, 6.0)
