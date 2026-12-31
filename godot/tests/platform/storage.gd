extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Controller = preload("res://ui/controller.gd")
const Clock = preload("res://app/clock.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	var saves := Saves.new("user://storage-test-%d" % Time.get_ticks_usec())
	var defaults := {
		"volume": 0, "hints": true, "flashes": false, "shapes": true,
		"fullscreen": true, "zoom": 100, "fps": Saves.AUTO_FPS, "showFps": false, "showNetFood": false
	}
	if saves.load_game() or saves.load_settings() != defaults:
		errors.append("Fresh profile should have default settings and no journey")
	var saved := {"volume": 6, "hints": false, "flashes": true, "shapes": false, "fullscreen": false}
	if not saves.save_settings(saved) or saves.load_settings() != saved.merged(defaults):
		errors.append("Older profiles should keep their preferences and use defaults for missing settings")
	for wide in [true, false]:
		if not saves.save_settings(saved.merged({"wide": wide})) or saves.load_settings().zoom != (100 if wide else 200):
			errors.append("Legacy Wide and Close should keep their world scale")
	saved.showFps = true
	saved.showNetFood = true
	saved.fps = 240
	for zoom: int in Saves.ZOOM_LEVELS:
		saved.zoom = zoom
		if not saves.save_settings(saved) or saves.load_settings() != saved:
			errors.append("Zoom %d, windowed mode, HUD toggles and frame cap should survive reload" % zoom)
	saved.zoom = 100
	for invalid in [0, 201, 99.5, "high"]:
		_store(saves.directory.path_join(Saves.SETTINGS), JSON.stringify(saved.merged({"zoom": invalid}, true)))
		if saves.load_settings() != saved:
			errors.append("An invalid zoom should only reset world zoom")
	saved.fps = 9999
	_store(saves.directory.path_join(Saves.SETTINGS), JSON.stringify(saved))
	saved.fps = Saves.AUTO_FPS
	if saves.load_settings() != saved:
		errors.append("An invalid frame cap should only reset the frame rate")
	var pickup := Saves.decode_run(Saves.read_file("res://tests/sim/fixtures/pickup.json"))
	if not pickup or not saves.save_game(pickup):
		return ["Could not save pickup fixture in test profile"]
	_disk(saves, errors)
	for size: Vector2i in [Rules.SMALL_MAP, Rules.LARGE_MAP]:
		_map_size(saves, size, errors)
	_arrivals(errors)
	_landmarks(errors)
	_crossing(errors)
	_expedition(saves, errors)
	_mid_toll(errors)
	_journeys(saves, errors)
	_autosave(saves, errors)
	_clock(saves, errors)
	_resource_snapshots(saves, errors)
	for name in [Saves._run_name(1), Saves.SETTINGS]:
		for suffix in ["", ".tmp", ".bak"]:
			var path := saves.directory.path_join(name + suffix)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(saves.directory)
	return errors


static func _store(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()


static func _disk(saves: Saves, errors: Array[String]) -> void:
	var path := saves.directory.path_join(Saves._run_name(1))
	var original := Saves.read_file(path)
	var s := saves.load_game()
	if not s or not is_same(s.hearth, s.buildings[0]) or s.people[0].job != "n5337":
		errors.append("Missing job or detached hearth")
		return
	var invalid := s.duplicate(true)
	invalid.people[0].load = 100
	if Saves.decode_run(Saves.encode_run(invalid)):
		errors.append("Excess relic cargo accepted")
	invalid = s.duplicate(true)
	invalid.weatherSince = s.elapsed + 1
	if Saves.decode_run(Saves.encode_run(invalid)):
		errors.append("Future weather transition accepted")
	for i in 182:
		Rules.step(s)
	if s.stock.relic != 1 or s.people[0].carrying:
		errors.append("Tick 419 delivery after disk reload")
	s.hearth.hp = 5
	Rules.repair(s)
	if s.buildings[0].hp != 75:
		errors.append("Rebound hearth repair")
	_store(path + ".tmp", "{")
	if Saves.read_file(path) != original or saves.load_game().people[0].carrying != "relic":
		errors.append("Partial write superseded valid save")
	DirAccess.rename_absolute(path, path + ".bak")
	if saves.load_game().stock.relic != 0:
		errors.append("Backup lost on interrupted rename")
	DirAccess.rename_absolute(path + ".bak", path)
	var blocked := Saves.new(path)
	if blocked.save_settings(Saves.DEFAULTS) or Saves.read_file(path) != original:
		errors.append("An unavailable save directory should fail safely")
	var corrupt := s.duplicate(true)
	corrupt.people[0].job = "unknown"
	if saves.save_game(corrupt) or Saves.read_file(path) != original:
		errors.append("A dangling job replaced a valid journey")
	_store(path, "broken")
	if saves.load_game():
		errors.append("Corrupt JSON loaded")
	s.weather = "rain"
	s.weatherSince = s.elapsed
	s.previousWeather = "clear"
	s.stock.food = 2.5
	s.tech = [0, 1]
	s.people[0].path = [{"x": 180.0, "y": 228.0}]
	s.sounds = ["confirm"]
	s.effects = [{"life": 4}]
	if not saves.save_game(s):
		errors.append("Could not save weather transition")
		return
	var loaded := saves.load_game()
	if loaded.previousWeather != "clear" or Rules.weather_blend(loaded) != 0 or loaded.stock.food != 2.5:
		errors.append("Weather or fractional food changed")
	if loaded.tech != [0, 1] or loaded.people[0].path != s.people[0].path or loaded.sounds or loaded.effects:
		errors.append("Research, paths or transient fields after reload")
	s.status = "won"
	if not saves.save_game(s) or not saves.load_game().get("endless", false):
		errors.append("Victory should resume in endless play")
	s.status = "lost"
	if not saves.save_game(s) or saves.load_game():
		errors.append("Loss should close the journey")


static func _map_size(saves: Saves, size: Vector2i, errors: Array[String]) -> void:
	var s := Rules.create_game(471064, "warden", "valley", size)
	if Rules.build(s, "fire", s.hero) or Rules.assign(s, Rules.find_work(s, "wood")):
		errors.append("Could not start a timber delivery on map %s" % size)
		return
	s.hero.x = (size.x - 0.5) * Rules.TILE
	s.hero.y = (size.y - 0.5) * Rules.TILE
	if not saves.save_game(s):
		errors.append("Could not save the southeast corner of map %s" % size)
		return
	var pool: PackedInt32Array = s.map.schoolPools[0]
	var invalid := s.duplicate(true)
	invalid.map.schools = [pool[0], pool[1]]
	if not saves.save_game(invalid, true) or saves.finish_autosave():
		errors.append("An invalid pool replaced the last good save")

	var loaded := saves.load_game()
	if not loaded or Rules.map_size(loaded.map) != size or loaded.map != s.map or loaded.hero != s.hero:
		errors.append("Terrain, resources or position changed while loading map %s" % size)
		return
	for tick in 240:
		Rules.step(s)
		Rules.step(loaded)
	if loaded.people != s.people or loaded.stock != s.stock or loaded.rng != s.rng or loaded.map.nodes != s.map.nodes:
		errors.append("The resumed simulation diverged on map %s" % size)

	invalid = s.duplicate(true)
	invalid.map.generator += 1
	if Saves.decode_run(Saves.encode_run(invalid)):
		errors.append("Accepted an unknown generator")
	invalid = s.duplicate(true)
	invalid.map.sites[1].x = -12
	if Saves.decode_run(Saves.encode_run(invalid)):
		errors.append("Accepted a clearing outside the valley")
	loaded.hero.x = size.x * Rules.TILE
	if Saves.decode_run(Saves.encode_run(loaded)):
		errors.append("Accepted a hero beyond the right edge of map %s" % size)
	s.map.rows = Rules.SMALL_MAP.y if size == Rules.LARGE_MAP else Rules.LARGE_MAP.y
	if Saves.decode_run(Saves.encode_run(s)):
		errors.append("Accepted mixed map dimensions")


static func _arrivals(errors: Array[String]) -> void:
	var s := Rules.create_game(471064, "warden")
	Rules.build(s, "fire", s.hero)
	s.clock = Rules.FIRST_VISITOR
	s.elapsed = s.clock
	for tick in 600:
		Rules.step(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.autoWelcome or not s.visitors[0].waiting or s.visitors[0].role or s.visitorsResolved:
		errors.append("Waiting traveler changed on reload")
		return
	var invalid_policy := s.duplicate(true)
	invalid_policy.autoWelcome = "false"
	if Saves.decode_run(Saves.encode_run(invalid_policy)):
		errors.append("Accepted a non-boolean auto-accept setting")
	for field in ["role", "id", "variant", "waiting"]:
		var invalid := s.duplicate(true)
		invalid.visitors[0][field] = {"role": "brute", "id": 1, "variant": 6, "waiting": 1}[field]
		if Saves.decode_run(Saves.encode_run(invalid)):
			errors.append("Accepted invalid traveler " + field)
	s.visitorsResolved = -1
	if Saves.decode_run(Saves.encode_run(s)):
		errors.append("Accepted a negative traveler count")


static func _landmarks(errors: Array[String]) -> void:
	var s := Saves.decode_run(Saves.encode_run(Rules.create_game(471064)))
	if not s or s.altar.discovered:
		errors.append("Reload revealed the Old Altar")
		return
	var start: Dictionary = s.map.sites[0]
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	Rules.step(s)
	s.hero.x = start.x
	s.hero.y = start.y
	Rules.step(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.altar.discovered:
		errors.append("Lost the Old Altar after scouting and reloading")
		return
	s.altar.discovered = "false"
	if Saves.decode_run(Saves.encode_run(s)):
		errors.append("Accepted an invalid altar discovery flag")


static func _crossing(errors: Array[String]) -> void:
	var s := Rules.create_game(471064)
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FISHING]
	var next := Rules.travel(s)
	var loaded := Saves.decode_run(Saves.encode_run(next))
	if not loaded or loaded.arrival != next.arrival or loaded.tech != s.tech or loaded.map != next.map:
		errors.append("Crossing lost the new map or inherited research")
		return
	for field: String in ["number", "techCount", "spire"]:
		var bad := next.duplicate(true)
		bad.arrival[field] = {"number": 0, "techCount": 3, "spire": true}[field]
		if Saves.decode_run(Saves.encode_run(bad)):
			errors.append("Accepted invalid arrival field " + field)
	next.tech.reverse()
	next.arrival.techCount = 1
	if Saves.decode_run(Saves.encode_run(next)):
		errors.append("Retry would inherit Fishing without its prerequisite")


static func _expedition(saves: Saves, errors: Array[String]) -> void:
	var s := Rules.create_game(471064, "warden")
	Rules.build(s, "fire", s.hero)
	Fixtures.build(s, "tower", Rules.suggested_site(s))
	Fixtures.build(s, "barracks", Rules.suggested_site(s))
	s.stock.stone = 4
	Rules.train(s, "guard")
	Rules.train(s, "guard")
	s.day = Rules.Cart.LOADS.cart.day
	Rules.Cart.reveal(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.map.has("carts"):
		errors.append("Missing Day 4 carts on resume")
		return
	var tower: Dictionary = s.buildings[1]
	s.hero.x = tower.x
	s.hero.y = tower.y
	if Rules.post_troop(s, tower, s.people[0]) or not Rules.add_perch(s, tower):
		errors.append("Guard or upgrade before salvage")
		return
	s.hero.x = s.map.carts.cart.x
	s.hero.y = s.map.carts.cart.y
	Rules.assign(s, s.map.carts.cart)
	for tick in 450:
		Rules.step(s)
		if s.people[2].carrying:
			break
	if s.people[2].carrying != "cart" or not saves.save_game(s):
		errors.append("Could not save mixed cargo")
		return
	s = saves.load_game()
	if not s or not is_same(Rules.posted_troop(s, s.buildings[1], "guard"), s.people[0]) or Rules.perch_available(s):
		errors.append("Lost post or unlocked the plans in transit")
		return
	for fault in ["two guards", "unknown post", "worker post", "duplicate cargo", "early upgrade",
			"missing cart", "bad site", "missing hauler", "missing pusher", "extra worker", "broken trail", "wrong cart"]:
		var bad := s.duplicate(true)
		match fault:
			"two guards": bad.people[1].post = tower.id
			"unknown post": bad.people[0].post = "b0"
			"worker post": bad.people[2].post = bad.people[0].post
			"duplicate cargo": bad.map.carts.cart.amount = 1
			"early upgrade": bad.buildings[1].level = 2
			"missing cart": bad.map.carts.erase("cart")
			"bad site": bad.map.carts.provisions.x += 1
			"missing hauler": bad.people.remove_at(2)
			"missing pusher": bad.people.remove_at(3)
			"extra worker": Rules.add_settler(bad, bad.hearth).job = "cart"
			"broken trail": bad.map.carts.cart.trail.append({"x": s.hearth.x, "y": s.hearth.y})
			"wrong cart": bad.people[2].job = "provisions"
		if Saves.decode_run(Saves.encode_run(bad)):
			errors.append("Invalid expedition save accepted: " + fault)

	var stock: Dictionary = s.stock.duplicate()
	for tick in 720:
		Rules.step(s)
	if not Rules.perch_available(s) or s.stock.wood != stock.wood + 8 or s.stock.stone != stock.stone + 4 or s.stock.cart != 1:
		errors.append("Reload did not deliver the plans and supplies")
		return
	tower = s.buildings[1]
	if not Rules.add_perch(s, tower):
		errors.append("Allowed building a perch from the wreck")
		return
	s.hero.x = tower.x
	s.hero.y = tower.y
	if Rules.add_perch(s, tower) or Fixtures.build(s, "tower", Rules.suggested_site(s)) or not saves.save_game(s):
		errors.append("Could not save second perch and new tower")
		return
	s = saves.load_game()
	if not s or s.buildings[1].level != 2 or Rules.perch_available(s) or s.map.carts.cart.amount:
		errors.append("Lost perch or restored the cart after delivery")
		return
	s.buildings.back().level = 2
	if Saves.decode_run(Saves.encode_run(s)):
		errors.append("Accepted a second upgraded Watchtower")


static func _mid_toll(errors: Array[String]) -> void:
	var s := Rules.create_game(42, "cantor")
	Rules.build(s, "fire", s.hero)
	s.stock.stone = 4
	s.tech = [Rules.Tech.ORIGIN]
	if Fixtures.build(s, "hall", Rules.suggested_site(s)) or Rules.cast(s):
		errors.append("Could not start Toll with a Bell Altar")
		return
	for i in 60:
		Rules.step(s)
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or not Rules.toll_active(saved) or not is_same(Rules.hero_altar(saved), saved.buildings[1]):
		errors.append("Lost Bell Altar or active Toll on reload")
		return
	for i in 61:
		Rules.step(saved)
	if Rules.toll_active(saved) or not Rules.cast(saved):
		errors.append("Toll duration or cooldown restarted on reload")


static func _journeys(saves: Saves, errors: Array[String]) -> void:
	var settings := saves.load_settings()
	var path := saves.directory.path_join(Saves._run_name(1))
	var small := Rules.create_game(42, "warden", "valley", Rules.SMALL_MAP)
	var data := Saves.encode_run(small)
	saves.delete_game(1)
	for name: String in ["ash-altar.run.v1.json", "ash-altar.run.2.v1.json.bak"]:
		var retired := saves.directory.path_join(name)
		_store(retired, data)
		if saves.load_game() or saves.list_games() or saves.new_slot() != 1:
			errors.append("A retired journey was offered or occupied a slot")
		DirAccess.remove_absolute(retired)
	var invalid: Dictionary = JSON.parse_string(data)
	invalid.version = Saves.RUN_VERSION + 1
	if Saves.decode_run(JSON.stringify(invalid)):
		errors.append("Loaded an unknown journey format")
	invalid.erase("version")
	if Saves.decode_run(JSON.stringify(invalid)):
		errors.append("Loaded an unversioned journey")

	if not saves.save_game(small):
		errors.append("Could not save a Small journey")
		return
	DirAccess.rename_absolute(path, path + ".bak")
	var ui := Controller.new(saves, 42)
	if ui.journeys.size() != 1 or ui.journeys[0].seed != 42 or ui.journeys[0].map_size != Rules.SMALL_MAP:
		errors.append("Discover the Small journey after an interrupted rename")
		return
	ui.start_fresh("ember", 42)
	var second := ui.slot
	ui.game.stock.wood = 51
	ui.persist(true)
	var games := saves.list_games()
	if games.size() != 2 or games[0].slot != second or saves.load_game(second).stock.wood != 51:
		errors.append("A new journey should autosave separately and appear first")
	elif games[0].map_size != Rules.LARGE_MAP or games[1].map_size != Rules.SMALL_MAP:
		errors.append("The journey list lost the size of one of two maps with the same seed")
	ui.load_journey(1)
	ui.game.stock.wood = 92
	ui.to_title()
	var relaunched := Controller.new(Saves.new(saves.directory))
	relaunched.action("accept")
	var other := saves.load_game(second)
	if relaunched.game.get("stock", {}).get("wood") != 92 or other.get("stock", {}).get("wood") != 51:
		errors.append("Continue should resume the last saved journey after relaunch")
	elif Rules.map_size(relaunched.game.map) != Rules.SMALL_MAP or Rules.map_size(other.map) != Rules.LARGE_MAP:
		errors.append("Continue or Load Journey resumed the wrong map size")
	_store(path + ".bak", Saves.read_file(path))
	_store(path + ".tmp", "partial")
	if not saves.delete_game(1) or saves.load_game() or FileAccess.file_exists(path + ".tmp"):
		errors.append("A deleted journey must not reappear from a backup")
	if saves.list_games().size() != 1 or saves.load_settings() != settings:
		errors.append("Deleting one journey affected another journey or settings")
	saves.save_game(saves.load_game(second), true, second)
	if not saves.delete_game(second) or saves.list_games() or saves.new_slot() != 1:
		errors.append("Deleting the last journey must wait for pending writes")


static func _autosave(saves: Saves, errors: Array[String]) -> void:
	var ui := Controller.new(saves)
	var clock := Clock.new()
	var s := Rules.create_game(42)
	Rules.build(s, "fire", s.hero)
	ui.start(s)
	s.stock.wood = 41
	clock.save_in = 0.0
	clock.advance(ui, 0)
	s.stock.wood = 42
	if not saves._writer.is_started() or saves.load_game().stock.wood != 41:
		errors.append("Autosave must write a private snapshot and finish before a read")

	ui.persist(true)
	s.stock.wood = 43
	ui.pause()
	if saves.load_game().stock.wood != 43:
		errors.append("An older autosave replaced the pause save")

	var invalid := s.duplicate(true)
	invalid.day = 0
	saves.save_game(invalid, true)
	while saves.autosaving():
		OS.delay_msec(1)
	clock.advance(ui, 0)
	if not ui.error_time or saves.load_game().stock.wood != 43:
		errors.append("A failed autosave must report the error and keep the last good save")


static func _resource_snapshots(saves: Saves, errors: Array[String]) -> void:
	var s := Rules.create_game(471064, "ember", "ashlands")
	Rules.build(s, "fire", s.hero)
	if not saves.save_game(s):
		errors.append("Could not save the Ashlands settlement")
		return

	s.nextWeather = 0.0
	Rules.step(s)
	var tree: Dictionary = Rules.find_work(s, "wood")
	tree.amount = 0
	tree.felledAt = s.elapsed
	var root: Dictionary = Rules.find_work(s, "ashroot")
	root.amount = 0
	Rules.start_growth(s, root)
	var bloom: Dictionary = Rules.find_work(s, "bloom")
	var expected := Saves.decode_run(Saves.encode_run(s))
	if not expected or not saves.save_game(s, true):
		errors.append("Could not start the resource autosave")
		return

	tree.amount = 1
	tree.erase("felledAt")
	root.ripeAt -= 1
	s.people[0].hunger += 1
	var tile: String = s.map.tiles[0]
	s.map.tiles[0] = "invalid"
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING, Rules.Tech.GREEN_THUMB]
	s.hero.x = bloom.x
	s.hero.y = bloom.y
	if Rules.uproot(s, bloom) or Rules.plant(s, "bloom", bloom):
		errors.append("Could not transplant a bloom during autosave")
		return
	var loaded := saves.load_game()
	s.map.tiles[0] = tile
	if not loaded or not is_same(loaded.hearth, loaded.buildings[0]) or Saves.encode_run(loaded) != Saves.encode_run(expected):
		errors.append("Changes to workers, terrain or resources leaked into a pending save")

	saves.save_game(s, true)
	loaded = saves.load_game()
	if not loaded or loaded.map.nodes != s.map.nodes:
		errors.append("Autosave lost returned cargo, growth or a reordered transplant")
		return

	for tick in 60:
		Rules.step(s)
		Rules.step(loaded)
	if loaded.map.nodes != s.map.nodes or loaded.people != s.people or loaded.rng != s.rng:
		errors.append("Resuming a resource snapshot diverged from uninterrupted play")


static func _clock(saves: Saves, errors: Array[String]) -> void:
	var ui := Controller.new(saves)
	var clock := Clock.new()
	ui.action("accept")
	ui.action("speed")
	clock.advance(ui, 0.6)
	var s: Dictionary = ui.game
	if absf(s.elapsed - 0.2) > 0.000001:
		errors.append("Clock did not clamp before doubling")
	for panel in ["pause", "place"]:
		ui.open(panel)
		var before := Saves.encode_run(s)
		for frame in 50:
			clock.advance(ui, 0.1)
		if Saves.encode_run(s) != before or clock.remainder != 0:
			errors.append("2x clock advanced during " + panel)
	ui.open("")
	var spot: Vector2i = Rules.VISITOR_SPOTS[0]
	var visitor := Rules.actor("visitor", {"x": s.hearth.x + spot.x, "y": s.hearth.y + spot.y}, 1)
	visitor.merge({"id": s.nextId, "waiting": false, "role": ""})
	s.nextId += 1
	s.visitors.append(visitor)
	var elapsed: float = s.elapsed
	clock.advance(ui, 0.1)
	if ui.panel or not visitor.waiting or not is_equal_approx(s.elapsed, elapsed + 0.2):
		errors.append("Arrival interrupted play at double speed")
	ui.action("visitor")
	elapsed = s.elapsed
	clock.advance(ui, 0.1)
	if ui.panel != "visitor" or s.elapsed != elapsed:
		errors.append("Opening traveler choices must pause play")
	ui.action("back")
	clock.save_in = 6.0
	for i in 59:
		clock.advance(ui, 0.1)
	if saves.load_game().visitors:
		errors.append("2x speed shortened the autosave period")
	clock.advance(ui, 0.1)
	if ui.panel or saves.load_game().visitors != [visitor]:
		errors.append("Deferred visitor or six-second real time autosave")
	s.hero.hp = 0
	clock.advance(ui, 0.1)
	if ui.panel != "lost" or saves.load_game():
		errors.append("Outcome must precede visitor")
