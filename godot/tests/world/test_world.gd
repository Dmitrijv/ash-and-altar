extends RefCounted

const Rules = preload("res://sim/rules.gd")
const World = preload("res://world/world.gd")
const Terrain = preload("res://world/terrain.gd")
const Ground = preload("res://world/ground.gd")
const Sprites = preload("res://world/sprites.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	var s := Rules.create_game(471064, "ember")
	var ui := {"panel": "place", "cursor": {"x": 1020, "y": 732}}
	if World.camera(s) != Vector2(652, 542):
		errors.append("Scouting camera lost the hero offset")
	Rules.build(s, "fire", Rules.START)
	if World.camera(s, ui) != Vector2(652, 542):
		errors.append("Placement moved the camera for a nearby site")
	ui.cursor = {"x": 1176, "y": 804}
	if World.camera(s, ui) != Vector2(676, 546):
		errors.append("Placement failed to pan to a distant site")
	s.hero.x = 275.5
	s.hero.y = 10
	if World.camera(s) != Vector2(-44, -135):
		errors.append("Northwest camera bounds or negative-half rounding")
	s.hero.x = 1910
	s.hero.y = 1430
	if World.camera(s) != Vector2(1328, 1180):
		errors.append("Southeast camera bounds")

	if Sprites.SHEET.get_size() != Vector2(512, 1944) or Sprites.PIVOT != Vector2(32, 54):
		errors.append("Actor sheet or pivot changed")
	if Terrain.SHEET.get_size() != Vector2(512, 320) or Terrain.PIVOT != Vector2(32, 70):
		errors.append("Terrain sheet or pivot changed")
	if Terrain.BELL.get_size() != Terrain.CELL:
		errors.append("Rain Bell must use one terrain cell")
	if Terrain.CART.get_size() != Vector2(128, 80):
		errors.append("Mason's Cart needs a loaded and an empty terrain cell")
	if Sprites.PERCH.get_size() != Sprites.CELL:
		errors.append("Watchtower perch must use one building cell")
	var strips := Sprites.ACTOR_STRIPS.values() + Sprites.BUILDING_STRIPS.values()
	for strip in strips:
		if strip.get_size() != Vector2(512, 72):
			errors.append("Expected eight frames in " + strip.resource_path)
	for sheet in [Sprites.SHEET, Terrain.SHEET, Terrain.BELL, Terrain.CART, Sprites.PERCH] + strips:
		if sheet.get_image().detect_alpha() == Image.ALPHA_NONE:
			errors.append("Lost sheet transparency in " + sheet.resource_path)
	var settler: Dictionary = s.people[1]
	settler.moving = true
	if Sprites.actor_frame(settler, 0.1) != 4:
		errors.append("Settler walk timing")
	settler.attack = 0.16
	if Sprites.actor_frame(settler, 0.1) != 6:
		errors.append("Attack must override walking")
	settler.attack = 0.15
	if Sprites.actor_frame(settler, 0.1) != 7:
		errors.append("Strike boundary should include 0.15")

	# Check sprite offsets and decoration against the seeded valley.
	var variants := {
		"n0": Vector3i(14, 14, 10), "n4": Vector3i(109, 13, 22),
		"n2": Vector3i(63, 14, 28), "n788": Vector3i(1645, 229, 31),
	}
	for node in s.map.nodes:
		if node.id in variants and Terrain.variant_for(s.seed, node) == variants[node.id]:
			variants.erase(node.id)
	if variants:
		errors.append("Incorrect terrain sprite offsets: " + str(variants))
	var ground := Ground.new()
	ground.paint(s.map)
	if ground.motes.size() != 2056 or ground.motes[0] != Vector4(257, 1098, Ground.WAVE, 20) \
			or ground.motes[-1] != Vector4(1509, 71, Ground.TUFT, 4):
		errors.append("Ground decoration diverged from seed 471064")
	if s.rng != s.seed:
		errors.append("Rendering advanced gameplay randomness")
	_night_sight(errors)
	return errors


static func _night_sight(errors: Array[String]) -> void:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", Rules.START)
	var site := {"x": s.hearth.x + 48, "y": s.hearth.y}
	var near := Rules.actor("wolf", s.hero, 50)
	var edge := Rules.actor("wolf", {"x": site.x + 216, "y": site.y}, 50)
	var far := Rules.actor("herald", {"x": site.x + 217, "y": site.y}, 50)
	s.enemies = [near, edge, far]
	if World.visible_state(s).enemies.size() != 3:
		errors.append("Daylight hid raiders")
	s.clock = Rules.DUSK
	if World.visible_state(s).enemies != [near]:
		errors.append("Night sight should be limited to friendly positions")
	if Rules.build(s, "tower", site) or World.visible_state(s).enemies != [near, edge]:
		errors.append("Empty Watchtower did not reveal raiders up to its sight limit")
	if s.enemies.size() != 3:
		errors.append("Night fog removed a raider from the simulation")
