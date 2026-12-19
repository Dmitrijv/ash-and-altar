extends RefCounted

const Rules = preload("res://sim/rules.gd")


# Set up a finished settlement without advancing weather, hunger or the seeded replay.
static func build(s: Dictionary, kind: String, pos: Dictionary) -> String:
	var issue := Rules.build(s, kind, pos)
	if not issue:
		finish(s)
	return issue


static func finish(s: Dictionary) -> void:
	for site in s.sites.values():
		Rules._finish_building(s, site.kind, site)
