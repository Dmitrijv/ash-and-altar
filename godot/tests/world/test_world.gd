extends RefCounted

const Rules = preload("res://sim/rules.gd")
const World = preload("res://world/world.gd")
const Terrain = preload("res://world/terrain.gd")
const Ground = preload("res://world/ground.gd")
const Sprites = preload("res://world/sprites.gd")
const Fields = preload("res://world/fields.gd")
const Streets = preload("res://world/streets.gd")
const Saves = preload("res://platform/saves.gd")
const Fixtures = preload("res://tests/fixtures.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	var s := Rules.create_game(471064, "ember", "valley", Rules.SMALL_MAP)
	var ui := {"panel": "place", "cursor": {"x": 1332, "y": 996}}
	if World.camera(s) != Vector2(964, 806):
		errors.append("Scouting camera lost the hero offset")
	Rules.build(s, "fire", s.hero)
	if World.camera(s, ui) != Vector2(964, 806):
		errors.append("Placement moved the camera for a nearby site")
	ui.cursor = {"x": 1488, "y": 1068}
	if World.camera(s, ui) != Vector2(988, 810):
		errors.append("Placement failed to pan to a distant site")
	var wide := Vector2(1280, 720)
	if World.camera(s, ui, wide) != Vector2(644, 626):
		errors.append("Wide placement should keep the hearth centered for a visible site")

	var close := Vector2(640, 360)
	var pixels := Vector2(4, 4)
	s.hero.x = 1304.53
	s.hero.y = 996.0
	var origin := World.camera(s, {}, close, pixels)
	s.hero.x += 0.26
	s.hero.y += 0.26
	if (World.camera(s, {}, close, pixels) - origin) * pixels != Vector2.ONE:
		errors.append("Turning into a diagonal should advance both axes by one display pixel")
	ui.cursor.mouse_camera = origin
	if World.camera(s, ui, close, pixels) != origin:
		errors.append("Mouse placement lost the fractional camera origin")

	pixels = Vector2(1.25, 1.25)
	for y: float in [996.0, 996.4, 996.8]:
		s.hero.y = y
		var hero := Sprites.snap_to_pixel(s.hero.x, y, pixels)
		var screen := (hero - World.camera(s, {}, wide, pixels)) * pixels
		if not screen.is_equal_approx(Vector2(800, 463)):
			errors.append("Fractional scaling shifted the hero while scrolling")
			break

	s.hero.x = 275.5
	s.hero.y = 10
	if World.camera(s) != Vector2(-44, -135):
		errors.append("Northwest camera bounds or negative-half rounding")
	s.hero.x = 2870
	s.hero.y = 1910
	if World.camera(s) != Vector2(2288, 1660):
		errors.append("Southeast camera bounds")
	if World.camera(s, {}, wide) != Vector2(1648, 1300):
		errors.append("Wide southeast camera bounds")

	if Sprites.SHEET.get_size() != Vector2(512, 1944) or Sprites.PIVOT != Vector2(32, 54):
		errors.append("Actor sheet or pivot changed")
	if Terrain.SHEET.get_size() != Vector2(512, 320) or Terrain.PIVOT != Vector2(32, 70):
		errors.append("Terrain sheet or pivot changed")
	if Terrain.PLANTS.get_size() != Vector2(320, 80):
		errors.append("Plants need two fruiting crops and three bare plants")
	if Terrain.ASHLANDS.get_size() != Vector2(512, 160):
		errors.append("Ashlands need two logs, eight trees and six stone deposits")
	if Terrain.ASH_PLANTS.get_size() != Vector2(256, 80):
		errors.append("Ashroot and Cinder blooms need ripe and bare frames")
	if Terrain.COAST.get_size() != Vector2(448, 80):
		errors.append("Wrecks and mussel beds need full and empty frames beside three coastal pines")
	for strip in [World.Carts.SHEET, World.Carts.LOADS, World.Carts.ENDS]:
		if strip.get_size() != Vector2(128, 80):
			errors.append("Expected two cart frames in " + strip.resource_path)
	if World.Carts.HAULERS.get_size() != Vector2(320, 288):
		errors.append("Cart haulers need two body views and three harnesses for four settlers")
	if World.Carts.Storage.SHEET.get_size() != Sprites.CELL:
		errors.append("Storage needs one waypost cell")
	var depot := {"loads": [
		{"kind": "food", "amount": 1}, {"kind": "stone", "amount": 2}, {"kind": "wood", "amount": 3},
		{"kind": "relic", "amount": 1}, {"kind": "food", "amount": 1}, {"kind": "stone", "amount": 2},
	]}
	var goods := World.Carts.Storage.top_goods(Rules.Depot.totals(depot))
	if goods != ["stone", "wood"]:
		errors.append("Use the two largest quantities even when a smaller one took more loads")
	if World.Carts.Storage.top_goods({"stone": 2, "food": 3, "wood": 2}) != ["food", "stone"]:
		errors.append("The earlier resource should keep its spot on a tie")
	var pair := World.Carts.Storage.bed_goods(depot)
	depot.loads[2].amount = 5
	if pair != ["wood", "stone"] or World.Carts.Storage.bed_goods(depot) != pair:
		errors.append("Timber and stone should keep their sides as the platform fills")
	depot.cart = {"dropoff": 0, "rolled": 0.0}
	if World.Carts.Storage.cart_visible(depot):
		errors.append("Goods should stay on the platform until the crew hitches up")
	depot.cart.trail = []
	if not World.Carts.Storage.cart_visible(depot):
		errors.append("The hitched cart should take the load off the platform")
	depot.cart.erase("trail")
	depot.cart.rolled = 24.0
	if not World.Carts.Storage.cart_visible(depot):
		errors.append("A stranded cart should keep its load on the road")
	depot.cart = {"rolled": 0.0}
	if not World.Carts.Storage.cart_visible(depot):
		errors.append("The empty cart should be visible at the fire")
	var loads := World.Carts.LOADS.get_image()
	for kind in ["wood", "stone", "food", "relic"]:
		for single in [true, false]:
			var full := World.Carts.Storage.cargo_region(kind, single)
			var first := World.Carts.Storage.cargo_region(kind, single, 1)
			var width := 36 if single else 18
			if full.size != Vector2(width, 12) or first.size.y >= full.size.y:
				errors.append("Storage needs a low, rising load of " + kind)
			for region: Rect2 in [first, full]:
				if loads.get_region(Rect2i(region)).get_used_rect().size.x != width:
					errors.append("Cargo should fill its share of the bed for " + kind)
	if Sprites.PERCH.get_size() != Sprites.CELL:
		errors.append("Watchtower perch must use one building cell")
	if Sprites.CONSTRUCTION.get_size() != Vector2(256, 216):
		errors.append("Construction needs three building stages and a column for the hammer")
	if Sprites.GATHERING.get_size() != Sprites.CELL * Vector2(8, 12):
		errors.append("Gathering needs eight poses per settler for felling, mining and splitting")
	if Sprites.HARVEST.get_size() != Sprites.CELL * Vector2(8, 4 * Rules.CROPS.size()):
		errors.append("Harvesting needs eight poses per settler and crop")
	if Sprites.TIMBER_STACK.get_size() != Vector2(24 * Rules.TIMBER_BUNDLE, 26):
		errors.append("The wood rack needs one frame per timber in a bundle")
	var slots := Rules.storage_capacity({"tech": [Rules.Tech.STOREKEEPING]})
	if Sprites.HUT_STORES.get_size() != Vector2(16 * slots, 28):
		errors.append("Fish and meat racks each need one frame per load")
	if Sprites.Fishing.BOAT.get_size() != Vector2(512, 144):
		errors.append("Rowboat must use two layers of eight frames")
	if Sprites.Fishing.BOAT_ENDS.get_size() != Vector2(128, 72):
		errors.append("Rowboat needs north and south views")
	if Sprites.Fishing.SLIPWAY.get_size() != Vector2(256, 72):
		errors.append("Slipway must have one frame per shoreline direction")
	if Sprites.QUARRY_FACE.get_size() != Vector2(512, 72):
		errors.append("Quarry faces need four directions, open and exhausted")
	for kind in Rules.ALTARS + ["fishery", "hunting_hut", "boathouse", "mill", "quarry", "campfire", "rune_tower"]:
		var strip: Image = Sprites.BUILDING_STRIPS[kind].get_image()
		for frame in 8:
			var cell := strip.get_region(Rect2i(frame * 64, 0, 64, 72))
			if kind == "fishery" and cell.get_data() != strip.get_region(Rect2i(0, 0, 64, 72)).get_data():
				errors.append("The basic fishing hut must stay still")
			if kind == "mill":
				var base := cell.get_region(Rect2i(0, 49, 64, 23)).get_used_rect()
				if base.position.x != 8 or base.end.x != 56 or base.end.y > 17:
					errors.append("Mill frame %d must rest on two horizontal tiles" % frame)
				continue
			var bounds := cell.get_used_rect()
			if not bounds.has_area() or bounds.position.x < 20 or bounds.end.x > 44:
				errors.append("%s frame %d must fit one tile" % [kind, frame])
	var strips := Sprites.ACTOR_STRIPS.values() + Sprites.BUILDING_STRIPS.values() + [Sprites.GRAZING]
	for strip in strips:
		if strip.get_size() != Vector2(512, 72):
			errors.append("Expected eight frames in " + strip.resource_path)
	for sheet in [Sprites.SHEET, Terrain.SHEET, Terrain.ASHLANDS, World.Carts.SHEET, World.Carts.LOADS, Sprites.PERCH] + strips:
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
	var deer: Dictionary = s.wildlife.deer0.duplicate()
	deer.rest = 7.0
	var seen := {}
	for tick in 211:
		deer.graze = deer.rest - tick * Rules.STEP
		var pose := Sprites.actor_frame(deer, 0)
		if (tick < 21 or tick > 189) and pose != 0:
			errors.append("A deer should settle and look up before walking")
			break
		seen[pose] = true
	if seen.size() != 8:
		errors.append("Missing grazing frames")
	deer.rest = 2.0
	deer.graze = 1.0
	if Sprites.actor_frame(deer, 0) != 0:
		errors.append("A short pause between routes should keep the head up")
	var stag := Sprites.DEER.get_image()
	var standing := stag.get_region(Rect2i(0, 0, 64, 72)).get_used_rect()
	for frame in range(2, 6):
		var pose := stag.get_region(Rect2i(64 * frame, 0, 64, 72)).get_used_rect()
		if pose.position.y != standing.position.y or pose.end.y != standing.end.y:
			errors.append("Walking deer should keep the antlers level and a hoof on the ground")
	for kind: String in Rules.WILDLIFE:
		if kind not in Sprites.ACTOR_STRIPS:
			errors.append("Missing wildlife strip for " + kind)

	# Check sprite offsets and decoration against the seeded valley.
	var variants := {
		"n13": Vector3i(323, 11, 9), "n19": Vector3i(466, 11, 7),
		"n104": Vector3i(2512, 10, 18), "n232": Vector3i(2704, 34, 15),
	}
	for node in s.map.nodes:
		if node.id in variants and Terrain.variant_for(s.seed, node) == variants[node.id]:
			variants.erase(node.id)
	if variants:
		errors.append("Incorrect terrain sprite offsets: " + str(variants))

	var crowns: Array[int] = []
	for col in 24:
		var pine := {"kind": "wood", "x": (col + 0.5) * Rules.TILE, "y": 108}
		var frame := Terrain.variant_for(s.seed, pine, "salt_coast").z
		if frame < 61 or frame > 63 or (col >= 2 and frame == crowns[-1] and frame == crowns[-2]):
			errors.append("Coastal pines need varied crowns along a row")
			break
		crowns.append(frame)

	var ground := Ground.new()
	ground.paint(s.map)
	if ground.image.get_size() != Vector2i(2880, 1920):
		errors.append("Ground missed the expanded valley")
	if ground.motes.size() != 2561 or ground.motes[0] != Vector4(1081, 413, Ground.TUFT, 4) \
			or ground.motes[-1] != Vector4(174, 1349, Ground.TUFT, 3):
		errors.append("Ground decoration diverged from seed 471064")
	if s.rng != s.seed:
		errors.append("Rendering advanced gameplay randomness")

	# The bank face extends into the water tile that starts at y = 24.
	var shore := Ground.new()
	shore.paint({"seed": 42, "cols": 3, "rows": 2, "tiles": ["grass", "grass", "grass", "water", "water", "water"]})
	if shore.water_mask.get_pixel(36, 27).r or not shore.water_mask.get_pixel(36, 36).r:
		errors.append("Fish must be hidden behind the bank and visible in open water")
	shore.paint({"seed": 42, "cols": 3, "rows": 2, "biome": "ashlands",
		"tiles": ["magma", "ash", "magma", "magma", "scoria", "magma"]})
	if shore.water_mask.get_mipmap_count() < 5:
		errors.append("Magma needs the fifth mip level for reflected light")
	for y in [12, 36]:
		if shore.water_mask.get_pixel(36, y).r >= 0.7 or shore.water_mask.get_pixel(12, y).r < 0.7:
			errors.append("The magma shader must leave basalt crossings clear")

	_ground_pixels(errors)
	_fish_schools(errors)
	var objects := [{"y": 120.000001}, {"y": 120.0}, {"y": 120}, {"y": -0.5}]
	if World._depth_order(objects) != PackedInt32Array([3, 1, 2, 0]) or World._depth_order([]):
		errors.append("Subpixel depth and original layer order must survive sorting")
	_terrain_panning(errors)
	_fields(errors)
	_harvest(errors)
	_fortifications(errors)
	_hauling(errors)
	_gathering(errors)
	_tree_fades(errors)
	_combat_meshes(errors)
	_assignment_rings(errors)
	_rowing(errors)
	_night_sight(errors)
	_weather(errors)
	_firelight(errors)
	_streets(errors)
	return errors


static func _fish_schools(errors: Array[String]) -> void:
	const Fish = World.Fishing
	const Species = Fish.Species
	# Each row runs from bank only, through both habitats, to open water only.
	const EXPECTED := {
		"valley": [Species.MINNOW, Species.PERCH, Species.SHINER],
		"salt_coast": [Species.SAND_LANCE, Species.HERRING, Species.MACKEREL],
		"frostmere": [Species.STICKLEBACK, Species.CHAR, Species.CISCO],
		"riverlands": [Species.MINNOW, Species.GRAYLING, Species.TROUT],
	}
	if Fish.SCHOOL_FISH.get_size() != Fish.FISH_FRAME * Vector2(Species.size(), 2):
		errors.append("Fish schools need two tail poses per species")

	for region: String in EXPECTED:
		var map := Rules.generate_map(471064, region, Rules.SMALL_MAP)
		var local: Array = EXPECTED[region]
		var seen := {}
		for cell: int in map.schools:
			if cell in map.finCells:
				continue
			var species := Fish.school_species(map, cell)
			var excluded: int = local.back() if Rules.near_shore(map, cell) else local.front()
			if species not in local or species == excluded:
				errors.append("Fish outside its habitat in " + region)
			seen[species] = true
		if seen.size() != local.size():
			errors.append("Missing local fish on seed 471064 in " + region)


static func _ground_pixels(errors: Array[String]) -> void:
	const DIGESTS := {
		"valley": "9946dec431c78155", "ashlands": "1b71f68e705fce2a", "salt_coast": "e4b592fb8993b30e",
		"frostmere": "e8fbd9dd6533a029", "riverlands": "6db5d4569a0eaba0",
	}
	for region in Rules.REGIONS:
		var map := {"seed": 42, "cols": 9, "rows": 8, "biome": region, "tiles": []}
		var kinds := ["water", "grass", "sand", "meadow", "water"]
		if region == "ashlands":
			kinds = ["magma", "ash", "scoria", "magma"]
		for i in map.cols * map.rows:
			map.tiles.append(kinds[i % kinds.size()])
		var actual := Ground.new()
		actual.paint(map)
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(actual.image.get_data())
		digest.update(actual.water_mask.get_data())
		digest.update(var_to_bytes(actual.motes))
		if digest.finish().hex_encode().left(16) != DIGESTS[region]:
			errors.append("Ground, mask or decoration changed in " + region)


static func _terrain_panning(errors: Array[String]) -> void:
	var map := {"seed": 42, "cols": 48, "rows": 7, "tiles": [], "nodes": []}
	map.tiles.resize(map.cols * map.rows)
	map.tiles.fill("grass")
	for x in [828, 252, 1092, 12, 276, 492]:
		map.nodes.append({"id": str(x), "kind": "wood", "x": x, "y": 60, "amount": 5})
	var terrain := Terrain.new()
	for x in [-48, 620, 280, -48]:
		var view := Rect2(x, -32, 384, 220)
		terrain.prepare(map, view)
		var area := view.grow(136)
		var expected: Array = map.nodes.filter(func(n): return area.has_point(Vector2(n.x, n.y)))
		var motes := PackedVector4Array()
		for mote in terrain._motes:
			if area.has_point(Vector2(mote.x, mote.y)):
				motes.append(mote)
		if terrain.nodes != expected or terrain._near_motes != motes:
			errors.append("Terrain panning must preserve draw order across cell edges")

	var opening := Rect2(-48, -32, 384, 220)
	var tree: Dictionary = map.nodes[1]
	var sprite := terrain.visible_scenery[0]
	var actors := [{"y": 60.000001}, {"y": 60.0}]
	if World._depth_order(actors, terrain.visible_scenery) != PackedInt32Array([1, 2, 3, 4, 0]):
		errors.append("Scenery must follow tied actors and keep map order")
	tree.felledAt = 0.0
	terrain.prepare(map, opening)
	if not sprite.felled or terrain.visible_scenery[0] != sprite:
		errors.append("Felling should update the visible tree without moving the camera")
	tree.amount = 0
	terrain.prepare(map, opening)
	if sprite in terrain.visible_scenery:
		errors.append("Hauling away the last log must remove its shadow and sprite")

	map.nodes = map.nodes.duplicate()
	map.nodes[1] = {"id": tree.id, "kind": "bloom", "x": tree.x, "y": tree.y, "amount": 0}
	terrain.prepare(map, opening)
	var plant := terrain.visible_scenery[0]
	if not is_same(plant.node, map.nodes[1]) or plant.tree or plant.stocked:
		errors.append("Reusing a resource ID should replace the cached tree with an empty plant")
	map.nodes[1].amount = 1
	terrain.prepare(map, opening)
	if not plant.stocked or not plant.sparkles:
		errors.append("A ripening plant should regain its sprite and sparkles in place")

	map.nodes = map.nodes.slice(0, 1)
	terrain.prepare(map, opening)
	if terrain.nodes or terrain.visible_scenery:
		errors.append("Replanting must invalidate the visible resource list")


static func _fields(errors: Array[String]) -> void:
	if Fields.FIELDS.get_size() != Fields.CELL * Vector2(8, 6) or Fields.WINDMILL.get_size() != Sprites.CELL * Vector2(8, 3):
		errors.append("Plantation layers or Windmill frames changed size")
	var plot := {"kind": "farm", "id": "b1", "x": 108, "y": 108, "crop": "wheat"}
	var farmer := {"id": 1, "job": "b1", "work": 0.0}
	var run := {"people": [farmer], "buildings": [
		plot, {"kind": "farm", "x": 60, "y": 108}, {"kind": "farm", "x": 108, "y": 156},
		{"kind": "farm", "x": 156, "y": 132}, {"kind": "windmill", "x": 108, "y": 60},
	]}
	if Fields.links(run, plot) != (Fields.WEST | Fields.SOUTH):
		errors.append("Only full sides between Plantations should lose their fences")
	var across := {"kind": "farm", "x": 108, "y": 12, "crop": "wheat"}
	run.buildings.append(across)
	if Fields.links(run, plot) != (Fields.WEST | Fields.SOUTH | Fields.NORTH) or Fields.links(run, across) != Fields.SOUTH:
		errors.append("Opposite wheat plots should open both inner fences")
	across.crop = "cabbage"
	if Fields.links(run, plot) & Fields.NORTH or Fields.links(run, across) & Fields.SOUTH:
		errors.append("Switching crops should close both inner fences")
	for stage in 4:
		farmer.work = Rules.HARVEST_TIME * [0.0, 0.2, 0.5, 0.9][stage]
		plot.crop = Rules.CROPS[stage % 3]
		if Fields.crop_frame(run, plot, 0) != [0, 1, 2, 4][stage]:
			errors.append("Crop art missed harvest stage %d" % stage)
	farmer.job = null
	if Fields.crop_frame(run, plot, 12) != 0 or Fields.crop_frame(run, {"kind": "farm"}, 12) != 4:
		errors.append("Empty plots should stay cut and placement should show ripe wheat")


static func _harvest(errors: Array[String]) -> void:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Fixtures.build(s, "farm", Rules.suggested_site(s, "farm"))
	var plot: Dictionary = s.buildings.back()
	var farmer: Dictionary = s.people[1]
	Rules.assign(s, plot, farmer.id)
	farmer.x = plot.x + 12
	farmer.y = plot.y + 10
	s.effects.clear()

	var world := World.new()
	world.view = Rect2(World.camera(s), Vector2(640, 360))
	for crop: String in Rules.CROPS:
		Rules.select_crop(s, plot, crop)
		farmer.work = Fields.FIRST_CUT + 0.01
		var pose: Dictionary = world._gathering_poses(s).people[1]
		if pose.get("gathering_sheet") != Sprites.HARVEST or pose.facing != -1 or farmer.has("gathering"):
			errors.append("Farmer should face into the field without changing simulation state")
			break
		var row := Rules.CROPS.find(crop) * 4 + 1
		if Fields.crop_frame(s, plot, 0) != 7 or pose.gathering.position != Vector2(5, row) * Sprites.CELL:
			errors.append("First cut should match the worker lifting " + crop)

		Rules.feed_and_work(s, farmer, Rules.HARVEST_TIME - farmer.work + Rules.STEP)
		if s.effects or Fields.crop_frame(s, plot, 0) != 0 or world._gathering_poses(s).people[1].has("gathering"):
			errors.append("The farmer should finish on a cut field without a harvest flash")
	world.free()


static func _streets(errors: Array[String]) -> void:
	if Streets.COTTAGES.get_size() != Sprites.CELL * Vector2(3, 4):
		errors.append("Cottages need three roofs by day and night in both regions")
	if Streets.SURFACES.get_size() != Streets.DECAL * Vector2(7, 2):
		errors.append("Street details need paths, ruts and mill chips for each region")
	for kind: String in ["archery", "chapel", "tavern", "storage"]:
		var pos := Sprites.building_position({"kind": kind, "x": 0, "y": 0})
		var step := Vector2i(Sprites.PIVOT + Streets.DOORSTEP - pos)
		var sheet: Texture2D = World.Carts.Storage.SHEET if kind == "storage" else Sprites.BUILDING_STRIPS[kind]
		var image := sheet.get_image()
		# The solid step ends at the path. Only its shadow may extend below it.
		for y in range(step.y, image.get_height(), int(Sprites.CELL.y)):
			for x in range(step.x, image.get_width(), int(Sprites.CELL.x)):
				if image.get_pixel(x, y).a < 1 or image.get_pixel(x, y + 1).a == 1:
					errors.append("%s step misses the street at (%d, %d)" % [kind, x, y])

	for ashlands in [false, true]:
		var s := Rules.create_game(471064, "ember", "ashlands" if ashlands else "valley")
		Rules.build(s, "fire", s.hero)
		var site := Rules.suggested_site(s, "house")
		var preview := Streets.cottage(s.map, site, s.clock)
		if preview.y != 2 * int(ashlands) or preview.x == Streets.cottage({"seed": s.seed + 1}, site, s.clock).x:
			errors.append("Cottage appearance must follow region and seed")
		if Fixtures.build(s, "house", site) or Streets.cottage(s.map, s.buildings.back(), s.clock) != preview:
			errors.append("The finished Cottage changed from its preview")
			continue
		s = Saves.decode_run(Saves.encode_run(s))
		if not s or Streets.cottage(s.map, s.buildings.back(), s.clock) != preview:
			errors.append("The Cottage changed after reload")
			continue
		for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var roofs := {}
			var lamps := [0, 0, 0]
			for i in 3:
				var pos := Vector2i(site.x, site.y) + axis * i * (2 * Rules.TILE)
				var door := {"x": pos.x, "y": pos.y}
				roofs[Streets.cottage(s.map, door, s.clock).x] = true
				for t in 3:
					lamps[t] += Streets.cottage(s.map, door, Rules.DUSK - 9 + t * 3).y % 2
			if roofs.size() != 3 or lamps != [1, 2, 3]:
				errors.append("Adjoining Cottages need three roofs and staggered lights")
		var forge := Rules.suggested_site(s, "forge")
		var bank := Rules.magma_bank(s.map, forge)
		if (bank >= 0) != ashlands or (bank >= 0 and s.map.tiles[bank] != "magma"):
			errors.append("A Sun Forge should draw from the bank that powers it")


static func _fortifications(errors: Array[String]) -> void:
	var sheet := Sprites.FORTIFICATIONS.get_image()
	for kind in Rules.BRIDGES:
		for links in 16:
			var frame := Sprites.structure_region(kind, links, Sprites.DECK_ROW)
			var center := Vector2i(frame.position + Sprites.PIVOT)
			var deck := Rect2i(center - Vector2i(12, 12), Vector2i(24, 24))
			if sheet.get_region(deck).detect_alpha() != Image.ALPHA_NONE:
				errors.append("%s frame %d exposes water through the deck" % [kind, links])

	if not Sprites._gate_vertical(Sprites.NORTH, Sprites.WEST, 0):
		errors.append("A side tower should not turn a gate away from its wall")
	if not Sprites._gate_vertical(0, Sprites.WEST, Sprites.EAST):
		errors.append("A gate facing a bridge should keep the crossing open")
	if Sprites._gate_vertical(0, Sprites.HORIZONTAL, 0) or not Sprites._gate_vertical(0, Sprites.VERTICAL, 0):
		errors.append("A gate between towers should follow their axis")

	# A preview and a queued tower join walls without becoming saved barriers.
	var s := Rules.create_game(42)
	var cell := Rules._index(s.map, s.hero.x, s.hero.y)
	var tower := Rules.cell_center(s.map, cell)
	tower.kind = "stone_tower"
	var wall := Rules.cell_center(s.map, cell + 1)
	wall.kind = "wood_wall"
	s.sites.test = tower
	var tiles := Sprites.structure_tiles(s, wall)
	if tiles.get(cell) != tower or tiles.get(cell + 1) != wall or s.map.structures:
		errors.append("Planned joins must stay in the renderer")
	s.sites.clear()
	tower.kind = "shrine"
	s.buildings.append(tower)
	tiles = Sprites.structure_tiles(s)
	for edge in Rules.neighbors(s.map, cell):
		if tiles.get(edge) != tower:
			errors.append("A Night Spire should meet walls on all four sides")

	var shore := Sprites.NORTH | Sprites.EAST
	if Sprites._bridge_landings(Sprites.WEST, shore) != Sprites.EAST:
		errors.append("A straight bridge should meet the facing bank on a diagonal shore")
	if Sprites._bridge_landings(Sprites.WEST, Sprites.NORTH) != Sprites.NORTH:
		errors.append("The last deck should turn onto the only bank")
	if Sprites._bridge_landings(Sprites.HORIZONTAL, Sprites.NORTH):
		errors.append("A bank beside a span should not interrupt its rail")
	if Sprites._bridge_landings(0, Sprites.VERTICAL | Sprites.WEST) != Sprites.VERTICAL:
		errors.append("A single deck should connect opposite banks")


static func _firelight(errors: Array[String]) -> void:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	var view := Rect2(World.camera(s), Vector2(640, 360))
	var lighting := World.Lighting.new()
	var glow := lighting.firelight
	lighting.illuminate(s, view, 0.0, 0.0)
	var daylight: float = glow.material.get_shader_parameter("strength")
	s.weather = "storm"
	s.elapsed = 6.0
	lighting.illuminate(s, view, 0.0, 0.0)
	var storm: float = glow.material.get_shader_parameter("strength")
	var width := glow.size.x
	if not glow.visible or storm <= daylight:
		errors.append("Firelight should strengthen under a storm")
	lighting.illuminate(s, view, 0.0, 1.0)
	if glow.size.x <= width or glow.material.get_shader_parameter("strength") <= storm:
		errors.append("Night should make the hearth brighter and light more ground")
	view.position.x += view.size.x
	lighting.illuminate(s, view, 0.0, 1.0)
	if glow.visible:
		errors.append("Panning away left a glow on screen")
	glow.free()
	lighting.free()


static func _weather(errors: Array[String]) -> void:
	var s := Rules.create_game(42)
	s.nextWeather = 0.0
	if World.Lighting._cloud_cover(s).y or World.Lighting.CLOUDS.scattered.x <= World.Lighting.CLOUDS.cloudy.x:
		errors.append("Clear skies should stay clear and scattered clouds should cover less ground")
	for before: String in Rules.FORECASTS:
		for after: String in Rules.FORECASTS:
			s.previousWeather = before
			s.weather = after
			s.elapsed = 0.0
			if World.Lighting._cloud_cover(s) != World.Lighting.CLOUDS[before]:
				errors.append("Clouds jumped leaving " + before)
			s.elapsed = 12.0
			if World.Lighting._cloud_cover(s) != World.Lighting.CLOUDS[after]:
				errors.append("Clouds did not settle into " + after)

	var rain := World.Precipitation.new()
	var snow := World.Precipitation.new(true)
	var view := Rect2(0, 0, 640, 360)
	s.previousWeather = "rain"
	s.weather = "storm"
	s.elapsed = 3.0
	rain.update_view(s, view, 0.0)
	if rain.material.get_shader_parameter("strength") != 1.0 or rain.material.get_shader_parameter("storm") != 0.5:
		errors.append("Rain should keep falling while a storm builds")
	s.weather = "snow"
	s.elapsed = 6.0
	for layer in [rain, snow]:
		layer.update_view(s, view, 0.0)
		if not layer.visible or not layer.impacts.visible or layer.material.get_shader_parameter("strength") != 0.5:
			errors.append("Rain and snow should overlap halfway through a change")
		layer.impacts.free()
		layer.free()


static func _gathering(errors: Array[String]) -> void:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	var world := World.new()
	world.view = Rect2(World.camera(s), Vector2(640, 360))
	world._terrain.prepare(s.map, world.view)
	var worker: Dictionary = s.people[1]
	for kind: String in ["wood", "stone", "quarry"]:
		if kind == "quarry":
			s.tech = [Rules.Tech.TOOLCRAFT, Rules.Tech.QUARRYING]
			preload("res://tests/fixtures.gd").build(s, kind, Rules.suggested_site(s, kind))
		var target: Dictionary = Rules.find_work(s, kind)
		Rules.assign(s, target, worker.id)
		worker.x = target.x
		worker.y = target.y - 10
		var cue := "chop" if kind == "wood" else "mine"
		var row := 1 if kind == "wood" else 5
		var seen := {}
		var previous := -1
		for tick in 90:
			s.sounds.clear()
			Rules.feed_and_work(s, worker, Rules.STEP)
			var pose: Dictionary = world._gathering_poses(s).people[1]
			var frame: Vector2 = pose.gathering.position / Sprites.CELL
			if worker.has("gathering") or (target.x - pose.x) * pose.facing <= 0 or frame.y != row:
				errors.append("Incorrect worker pose at " + kind)
				break
			var impact := frame.x == 5 and previous != 5
			if s.sounds != ([cue] if impact else []):
				errors.append("Expected one " + cue + " on contact at " + kind)
				break
			seen[frame.x] = true
			previous = int(frame.x)
		if seen.size() != 8:
			errors.append("Missing swing poses for " + kind)
		if kind == "wood":
			for tick in 160:
				s.sounds.clear()
				Rules.step(s)
				if target.has("felledAt") and s.sounds == ["chop"]:
					break
			var split: Dictionary = world._gathering_poses(s).people[1]
			if split.gathering.position != Vector2(5, 9) * Sprites.CELL:
				errors.append("The next axe strike should land on the log")
		Rules.release(s, worker)
		if world._gathering_poses(s).people[1].has("gathering"):
			errors.append("Recalled worker kept swinging at " + kind)
	world.free()


static func _tree_fades(errors: Array[String]) -> void:
	var map := {"cols": 9, "rows": 9, "tiles": [], "nodes": []}
	map.tiles.resize(81)
	for cell in 81:
		var tree := Rules.cell_center(map, cell)
		tree.merge({"kind": "wood", "id": str(cell)})
		map.nodes.append(tree)
	var timber: Dictionary = map.nodes[40]
	var jobs := World._fade_cells([timber])
	if map.nodes.filter(func(tree): return World._obscures(tree, jobs)) != [map.nodes[49]]:
		errors.append("Only the foreground tree should fade over a woodcutting job")
	for kind: String in ["wolf", "mill", "woodcutter_hut", "quarry", "cart"]:
		for x: float in [0.0, 61.999, 64.0, 88.0, 215.5]:
			var target := {"kind": kind, "x": x, "y": 63.0}
			var cells := World._fade_cells([target])
			var center := Rules.site_rect(target).get_center().x if kind == "mill" else x
			var width := 38 if kind in ["mill", "woodcutter_hut"] else (28 if kind == "quarry" else 20)
			var height := 69 if kind == "woodcutter_hut" else 45
			for tree: Dictionary in map.nodes:
				var overlap: bool = tree.y >= target.y and tree.y - target.y < height and absf(tree.x - center) < width
				if World._obscures(tree, cells) != overlap:
					errors.append("Tree fade changed near %s at %s" % [kind, x])
					return


static func _combat_meshes(errors: Array[String]) -> void:
	for ready: bool in [false, true]:
		var sweep := World.CombatArt._sweep(ready)
		var lane := World.CombatArt._lane(ready)
		if sweep != World.CombatArt._sweep(ready) or lane != World.CombatArt._lane(ready):
			errors.append("Turning a held attack rebuilt the targeting mesh")
		var reach := "chargedRange" if ready else "range"
		for kind: String in ["warden", "cantor"]:
			var bounds := (sweep if kind == "warden" else lane).get_aabb()
			var range_end: float = Rules.HEROES[kind][reach]
			if bounds.end.x < range_end or bounds.end.x > range_end + 3:
				errors.append("Targeting guide lost the %s attack range" % kind)

	var ember := Color(Rules.HEROES.ember.color)
	var blast := World.CombatArt._circle(Rules.BLAST_RADIUS, ember)
	if blast != World.CombatArt._circle(Rules.BLAST_RADIUS, ember):
		errors.append("Moving the bolt target rebuilt the blast preview")
	var blast_edge := blast.get_aabb().end.x
	if blast_edge < Rules.BLAST_RADIUS or blast_edge > Rules.BLAST_RADIUS + 3:
		errors.append("Blast preview moved away from the damage radius")

	var area := {"radius": 32, "duration": 1.1, "left": 1.1}
	var start := World.CombatArt._warning(area, 0)
	if start != World.CombatArt._warning(area.duplicate(), 0) or start.get_surface_count() != 1:
		errors.append("Simultaneous windups must share one warning mesh per phase")
	area.left -= Rules.STEP
	if start == World.CombatArt._warning(area, 1.0 - area.left / area.duration):
		errors.append("A windup reused its previous progress ring")
	for radius: int in [24, 32, 52, 68]:
		area.radius = radius
		var bounds := World.CombatArt._warning(area, 1.0 - area.left / area.duration).get_aabb()
		if bounds.size.x != 2 * (radius + 7) or bounds.size.y != bounds.size.x:
			errors.append("Warning markers moved away from the damage radius")


static func _assignment_rings(errors: Array[String]) -> void:
	var world := World.new()
	var overlay := world._overlay
	var site := {"x": 180, "y": 120, "id": "n1", "amount": 1}
	var nodes: Array[Dictionary] = [site]
	var worker := {"job": "n1"}
	var run := {"people": [worker], "buildings": [], "map": {}}
	var ui := {"time": 0.0, "context": {"target": site}}
	var view := Rect2(24, 48, 640, 360)
	overlay.update_view(run, ui, {"flashes": false}, view, 0, nodes)
	for layer in [overlay.ground_rings, overlay._sky]:
		if layer.get_child_count() != 1 or layer.get_child(0).radius != 21:
			errors.append("Focused assignment must enlarge both rings")
			world.free()
			return
	ui.time = PI / 2 / 1.4
	ui.context = {}
	overlay.update_view(run, ui, {"flashes": false}, view, 0, nodes)
	for layer in [overlay.ground_rings, overlay._sky]:
		var ring: Node2D = layer.get_child(0)
		var tip := ring.transform * Vector2(16, 0)
		if ring.radius != 16 or not tip.is_equal_approx(Vector2(156, 81.6)):
			errors.append("Ring rotation must keep the original ellipse and camera offset")
	worker.gathering = Rect2()
	overlay.update_view(run, ui, {"flashes": false}, view, 0, nodes)
	if overlay._sky.get_child(0).visible or not overlay.ground_rings.get_child(0).visible:
		errors.append("The assignment ring should stay behind a working settler")
	worker.job = null
	overlay.update_view(run, ui, {"flashes": false}, view, 0, nodes)
	if overlay.ground_rings.get_child(0).visible or overlay._sky.get_child(0).visible:
		errors.append("Recalling a worker must hide both assignment rings")
	world.free()


static func _hauling(errors: Array[String]) -> void:
	var sheet := World.Carts.SHEET.get_image()
	var ends := World.Carts.ENDS.get_image()
	var haulers := World.Carts.HAULERS.get_image()
	var cart := {"kind": "cart", "id": "cart", "pusher": 2, "x": 100, "y": 100}
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var offset := dir * (Rules.Cart.SOUTH_HITCH if dir.y > 0 else Rules.Cart.HITCH)
		var worker := {"kind": "settler", "id": 1, "job": cart.id, "x": cart.x + offset.x, "y": cart.y + offset.y}
		if World.Carts.heading(cart, worker) != dir:
			errors.append("Cart must face the settler pulling it")
		var rear := -dir * Rules.Cart.PUSH_DISTANCE
		var helper := {"kind": "settler", "id": 2, "job": cart.id, "x": cart.x + rear.x, "y": cart.y + rear.y}
		if World._obscures(cart, World._fade_cells([worker, helper])):
			errors.append("A cart at full extension must not fade behind its crew")
		for side: int in [-1, 1]:
			var shoulder := Sprites.PIVOT + World.Carts.shoulder(dir, side)
			for variant in 4:
				var frame := World.Carts.harness_frame(dir, variant)
				if haulers.get_pixelv(Vector2i(frame.position + shoulder)).a < 0.9:
					errors.append("Cart rope misses settler %d's shoulder facing %s" % [variant, dir])
			var pin := World.Carts.socket(dir, side)
			if dir.x:
				# Both side views use the same left-facing art.
				pin.x *= -dir.x
				var pos := Vector2i(World.Carts.PIVOT + pin)
				if sheet.get_pixelv(pos).a < 0.9 or sheet.get_pixelv(pos + Vector2i(64, 0)).a < 0.9:
					errors.append("Cart shaft misses the side rail at %s" % pos)
			else:
				var pos := Vector2i(World.Carts.PIVOT + pin) + Vector2i(64 if dir.y > 0 else 0, 0)
				if ends.get_pixelv(pos).a < 0.9:
					errors.append("Cart shaft misses the crossbar at %s" % pos)


static func _rowing(errors: Array[String]) -> void:
	var map := {"cols": 3}
	var rower := {"x": 37.0, "y": 35.0, "moving": true, "voyage": [3, 1, 5, 7], "leg": 0}
	for direction in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		if World.Fishing.heading(map, rower) != direction:
			errors.append("Boat missed a turn between ticks")
		rower.leg += 1
	rower.leg = 0
	rower.moving = false
	if World.Fishing.heading(map, rower) != Vector2.ZERO:
		errors.append("Boat must stop rowing while casting")


static func _night_sight(errors: Array[String]) -> void:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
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
	if Rules.build(s, "tower", site) or World.visible_state(s).enemies != [near]:
		errors.append("Unfinished Watchtower revealed raiders")
	preload("res://tests/fixtures.gd").finish(s)
	if World.visible_state(s).enemies != [near, edge]:
		errors.append("Empty Watchtower did not reveal raiders up to its sight limit")
	if s.enemies.size() != 3:
		errors.append("Night fog removed a raider from the simulation")
