extends RefCounted

const Rules = preload("res://sim/rules.gd")


# Set up a finished settlement without advancing weather, hunger or the seeded replay.
static func build(s: Dictionary, kind: String, pos: Dictionary) -> String:
	return Rules.build(s, kind, pos)
