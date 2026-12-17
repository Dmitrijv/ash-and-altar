extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Controller = preload("res://ui/controller.gd")
const Clock = preload("res://app/clock.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	var saves := Saves.new("user://storage-test-%d" % Time.get_ticks_usec())
	var defaults := {
		"volume": 0, "hints": true, "flashes": false, "shapes": true,
		"fullscreen": true, "wide": true, "fps": Saves.AUTO_FPS, "showFps": false
	}
	if saves.load_game() or saves.load_settings() != defaults:
		errors.append("Fresh profile should have default settings and no journey")
	var saved := {"volume": 6, "hints": false, "flashes": true, "shapes": false, "fullscreen": false}
	if not saves.save_settings(saved) or saves.load_settings() != saved.merged(defaults):
		errors.append("Older profiles should gain Wide and automatic frame pacing without losing preferences")
	saved.wide = false
	saved.showFps = true
	saved.fps = 240
	if not saves.save_settings(saved) or saves.load_settings() != saved:
		errors.append("Close view, windowed mode, FPS counter and cap should survive reload")
	saved.fps = 9999
	_store(saves.directory.path_join(Saves.SETTINGS), JSON.stringify(saved))
	saved.fps = Saves.AUTO_FPS
	if saves.load_settings() != saved:
		errors.append("An invalid frame cap should only reset the frame rate")
	var pickup := Saves.decode_run(Saves.read_file("res://tests/sim/fixtures/pickup.json"))
	if not pickup or not saves.save_game(pickup):
		return ["Could not save pickup fixture in test profile"]
	_disk(saves, errors)
	_valley_size(saves, errors)
	_arrivals_and_bell(errors)
	_rescue_in_transit(errors)
	_expedition(saves, errors)
	_mid_toll(errors)
	_journeys(saves, errors)
	_autosave(saves, errors)
	_clock(saves, errors)
	for name in [Saves.RUN, Saves.SETTINGS]:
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
	var path := saves.directory.path_join(Saves.RUN)
	var original := Saves.read_file(path)
	var s := saves.load_game()
	if not s or not is_same(s.hearth, s.buildings[0]) or s.people[0].job != "n2433":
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
	for i in 120:
		Rules.step(s)
	if s.stock.relic != 1 or s.people[0].carrying:
		errors.append("Tick 275 delivery after disk reload")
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
	s.erase("weatherSince")
	s.erase("previousWeather")
	s.stock.food = 2.5
	s.tech = [0, 1]
	s.people[0].path = [{"x": 180.0, "y": 228.0}]
	s.sounds = ["confirm"]
	s.effects = [{"life": 4}]
	if not saves.save_game(s):
		errors.append("Could not save old weather fields")
		return
	var legacy := saves.load_game()
	if legacy.previousWeather != "rain" or Rules.weather_blend(legacy) != 1 or legacy.stock.food != 2.5:
		errors.append("Weather or fractional food changed")
	if legacy.tech != [0, 1] or legacy.people[0].path != s.people[0].path or legacy.sounds or legacy.effects:
		errors.append("Research, paths or transient fields after reload")
	s.status = "won"
	if not saves.save_game(s) or not saves.load_game().get("endless", false):
		errors.append("Victory should resume in endless play")
	s.status = "lost"
	if not saves.save_game(s) or saves.load_game():
		errors.append("Loss should close the journey")


static func _valley_size(saves: Saves, errors: Array[String]) -> void:
	var s := Rules.create_game(471064)
	s.hero.x = 2868.0
	s.hero.y = 1908.0
	if not saves.save_game(s):
		errors.append("Could not save the southeast corner of the expanded valley")
		return
	var loaded := saves.load_game()
	if not loaded or loaded.map != s.map or loaded.hero != s.hero:
		errors.append("Terrain, resources or position changed during valley reload")
		return
	var invalid := s.duplicate(true)
	invalid.map.generator += 1
	if Saves.decode_run(Saves.encode_run(invalid)):
		errors.append("Accepted an unknown generator")
	invalid = s.duplicate(true)
	invalid.map.sites[1].x = -12
	if Saves.decode_run(Saves.encode_run(invalid)):
		errors.append("Accepted a clearing outside the valley")
	loaded.hero.x = 2880
	if Saves.decode_run(Saves.encode_run(loaded)):
		errors.append("Accepted a hero outside the expanded valley")
	s.map.rows = Rules.LEGACY_SIZE.y
	if Saves.decode_run(Saves.encode_run(s)):
		errors.append("Accepted mixed valley dimensions")


static func _arrivals_and_bell(errors: Array[String]) -> void:
	var s := Rules.create_game(471064, "warden", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false)
	Rules.build(s, "fire", s.hero)
	for tick in 1110:
		Rules.step(s)
	s.visitor = s.visitors[0]
	s.erase("visitors")
	s.nextId -= 1
	s.visitor.erase("id")
	s.visitor.erase("role")
	s.visitor.met = true
	s.visitorsResolved = 1
	var veteran := Saves.decode_run(Saves.encode_run(s))
	if not veteran or veteran.visitors[0].role != "guard" or veteran.visitors[0].id != s.nextId:
		errors.append("Legacy veteran offer or identity changed")
	s.erase("visitorsResolved")
	s.erase("autoWelcome")
	s.map.erase("bell")
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.autoWelcome or not s.visitors[0].waiting or s.visitors[0].role or s.visitorsResolved:
		errors.append("Legacy visitor changed on reload")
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
	Rules.step(s)
	if not s.map.has("bell") or s.map.bell.status != "available":
		errors.append("Legacy journey missed the first rain")
		return
	for field in ["visitorsResolved", "status", "x", "kind"]:
		var invalid := s.duplicate(true)
		if field == "visitorsResolved":
			invalid.visitorsResolved = -1
		else:
			invalid.map.bell[field] = 0 if field == "x" else "unknown"
		if Saves.decode_run(Saves.encode_run(invalid)):
			errors.append("Accepted invalid journey field " + field)


static func _rescue_in_transit(errors: Array[String]) -> void:
	var s := Rules.create_game(121010)
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Rules.build(s, "farm", Rules.suggested_site(s))
	Rules.assign(s, s.buildings[1])
	Rules.assign(s, Rules.find_work(s, "relic"))
	for i in 200:
		Rules.step(s)
		if s.people[1].carrying:
			break
	Rules.Bell.reveal(s)
	s.hero.x = s.map.bell.x
	s.hero.y = s.map.bell.y
	if not s.people[1].carrying or not Rules.Bell.offer(s):
		errors.append("Spent a relic in transit")
		return
	s.stock.relic = 1
	if Rules.Bell.offer(s):
		errors.append("Could not arm Rain Bell")
		return
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.map.bell.status != "armed":
		errors.append("Lost bell charge on reload")
		return
	# Resolve lethal hits in attack order, opposite the order of the roster.
	var carrier: Dictionary = s.people[1]
	for p in [carrier, s.people[0]]:
		p.hp = 1
		s.enemies.append(Rules.actor("wolf", p, 43))
	Rules.step(s)
	if s.losses != 1 or carrier.hp != carrier.maxHp or carrier.carrying != "relic" or s.stock.relic:
		errors.append("First lethal strike must save just the carrier, with cargo")
		return
	s.enemies.clear()
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.map.bell.status != "spent":
		errors.append("Spent bell rearmed on reload")
		return
	for tick in 300:
		Rules.step(s)
	if s.stock.relic != 1 or s.people[0].job or s.people[0].carrying:
		errors.append("Rescued carrier must deliver exactly once")


static func _expedition(saves: Saves, errors: Array[String]) -> void:
	var s := Rules.create_game(471064, "warden", Rules.VALLEY_SIZE, Rules.VALLEY_VERSION, false)
	Rules.build(s, "fire", s.hero)
	Rules.build(s, "tower", Rules.suggested_site(s))
	Rules.build(s, "barracks", Rules.suggested_site(s))
	s.stock.stone = 4
	Rules.train(s, "guard")
	Rules.train(s, "guard")
	# An older journey partway through Day 2 has neither a cart nor posts.
	s.day = 2
	s.clock = 5.0
	s.elapsed = 130.0
	s.front = 2
	s.nextWeather = 180.0
	s.nextVisitor = 180.0
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.map.has("carts"):
		errors.append("Could not resume a pre-cart valley")
		return
	Rules.step(s)
	if not s.map.has("carts") or not s.map.has("bell"):
		errors.append("Missing Day 2 landmarks on resume")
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
	if not Rules.perch_available(s) or s.stock.wood != stock.wood + 11 or s.stock.stone != stock.stone + 4:
		errors.append("Reload did not deliver the plans and supplies")
		return
	tower = s.buildings[1]
	if not Rules.add_perch(s, tower):
		errors.append("Allowed building a perch from the wreck")
		return
	s.hero.x = tower.x
	s.hero.y = tower.y
	if Rules.add_perch(s, tower) or Rules.build(s, "tower", Rules.suggested_site(s)) or not saves.save_game(s):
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
	if Rules.build(s, "hall", Rules.suggested_site(s)) or Rules.cast(s):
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
	var path := saves.directory.path_join(Saves.RUN)
	_store(path, Saves.encode_run(Rules.create_game(42)))
	DirAccess.rename_absolute(path, path + ".bak")
	var ui := Controller.new(saves, 42)
	if ui.journeys.size() != 1 or ui.journeys[0].seed != 42:
		errors.append("Discover the original journey after an interrupted rename")
		return
	ui.start_fresh("ember", 42)
	var second := ui.slot
	ui.game.stock.wood = 51
	ui.persist(true)
	var games := saves.list_games()
	if games.size() != 2 or games[0].slot != second or saves.load_game(second).stock.wood != 51:
		errors.append("A new journey should autosave separately and appear first")
	ui.load_journey(1)
	ui.game.stock.wood = 92
	ui.to_title()
	var relaunched := Controller.new(Saves.new(saves.directory))
	relaunched.action("accept")
	if relaunched.game.get("stock", {}).get("wood") != 92 or saves.load_game(second).stock.wood != 51:
		errors.append("Continue should resume the last saved journey after relaunch")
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
