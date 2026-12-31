extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Clock = preload("res://app/clock.gd")
const Controller = preload("res://ui/controller.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed Last Crossing checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_restore_and_guide, _cart_interruption, _households, _escort, _deadline, _waves, _tide, _saves, _travel, _speed]:
		var issue: Variant = check.call()
		if issue == null or issue:
			errors.append("Crossing %s: %s" % [check.get_method(), issue])
	return errors


static func _move(who: Dictionary, where: Dictionary) -> void:
	who.x = where.x
	who.y = where.y


static func _settle(hero := "warden") -> Dictionary:
	var s := Rules.create_game(471064, hero, "salt_coast", Rules.SMALL_MAP)
	s.stock = {"wood": 80, "food": 100.0, "stone": 24, "relic": 0, "cart": 0}
	Rules.build(s, "fire", s.hero)
	_move(s.hero, Rules.beacon_position(s))
	return s


static func _connect(s: Dictionary) -> String:
	var chain := Rules.SaltCoast.campfire_chain(s.map, s.hearth, s.beacon.cell)
	for fire in chain:
		var issue := Fixtures.build(s, "campfire", fire)
		if issue:
			return issue
	return ""


static func _ticks(s: Dictionary, count: int) -> void:
	for i in count:
		Rules.step(s)


static func _matches(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k): return b.has(k) and _matches(a[k], b[k]))
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _matches(a[i], b[i]):
				return false
		return true
	if (a is float or a is int) and (b is float or b is int):
		return absf(a - b) < 0.000001
	return is_same(a, b)


static func _reload(s: Dictionary, ticks: int) -> bool:
	var copy := Saves.decode_run(Saves.encode_run(s))
	if not copy or not is_same(copy.hearth, copy.buildings[0]):
		return false
	_ticks(s, ticks)
	_ticks(copy, ticks)
	return _matches(Saves._save_data(copy), Saves._save_data(s))


static func _deliver(s: Dictionary) -> bool:
	for i in 3000:
		if not Rules.Cart.outbound(s):
			return true
		Rules.step(s)
	return false


static func _restore_and_guide() -> String:
	var s := _settle()
	var pos := Rules.beacon_position(s)
	if Rules.beacon_order(s, "restore") != "Extend campfire reach" or _connect(s):
		return "repair did not require a completed connection"
	for kind in ["tower", "house", "berries", "campfire"]:
		if not Rules.site_error(s, pos, kind) or not Rules.site_error(s, pos, kind, Rules.site_plan(s, kind)):
			return "placement or preview allowed " + kind
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	s.hearth.saplings = {"berries": 1}
	if not Rules.plant(s, "berries", pos) or not s.hearth.saplings.berries:
		return "planting occupied the light"
	if not Rules.build(s, "lighthouse", s.hearth, true):
		return "ordinary placement created a second tower"
	var stock: Dictionary = s.stock.duplicate()
	for p in s.people:
		p.job = "busy"
	s.people[0].job = null
	if Rules.beacon_order(s, "restore") != "Need two idle settlers" or s.stock != stock:
		return "a single settler could dispatch the cart"
	for p in s.people:
		p.job = null
	if Rules.beacon_order(s, "restore") or not Rules.beacon_order(s, "restore"):
		return "repair order was not unique"
	var cart := Rules.Cart.outbound(s)
	if cart.id != "supplies" or Rules.distance(cart, s.hearth) or s.stock.wood != stock.wood - 8 or s.stock.stone != stock.stone - 4:
		return "wrong supply cart origin or cost"
	if Rules.release(s, Rules.Cart.pusher(s, cart)) or Rules.Cart.outbound(s) or s.stock != stock:
		return "recall failed to return the crew and cargo"
	if Rules.beacon_order(s, "restore") or not _reload(s, 180) or Rules.beacon_site(s):
		return "work started before arrival or crew lost on reload"
	if not _reload(s, 90) or not _deliver(s):
		return "supply cart stalled or diverged after reload"
	_ticks(s, 90)
	var site := Rules.beacon_site(s)
	if not site or site.remaining >= 30 or Rules.release(s, Rules.worker(s, site)):
		return "could not pause partial repair"
	var left: float = site.remaining
	if not _reload(s, 30) or site.remaining != left or Rules.resume_site(s, site):
		return "lost paused repair"
	if not _reload(s, ceili(left / Rules.STEP) + 60) or not Rules.beacon_built(s) or Rules.beacon_lit(s):
		return "repair diverged or lit the beacon without a relic"
	if not Rules.beacon_order(s, "guide") or not Rules.beacon_order(s, "light"):
		return "allowed a rescue or lighting without the relic"
	s.stock.relic = 1
	if Rules.beacon_order(s, "light") or s.stock.relic or not Rules.beacon_order(s, "light"):
		return "relic was not reserved once"
	cart = Rules.Cart.outbound(s)
	if cart.id != "beacon_relic" or Rules.distance(cart, s.hearth) or not _reload(s, 240) or Rules.beacon_lit(s):
		return "relic cart skipped the journey"
	if not _deliver(s) or not Rules.beacon_lit(s) or not _reload(s, 1):
		return "relic delivery did not light the beacon"
	if not Rules.beacon_order(s, "guide"):
		return "boat left before the flare"
	var delayed: Dictionary = s.duplicate(true)
	delayed.clock = Rules.CYCLE - Rules.STEP
	delayed.nextWeather = delayed.elapsed
	delayed.quietUntil = delayed.elapsed + 30
	delayed.waves.clear()
	Rules.step(delayed)
	if delayed.day != 2 or delayed.front or delayed.weather != "clear" or Rules.beacon_order(delayed, "guide"):
		return "a delayed gale blocked the first signal at dawn"
	var food: float = s.stock.food
	s.quietUntil = s.elapsed
	s.nextWeather = s.elapsed
	Rules.step(s)
	if s.weather != "gale" or Rules.beacon_order(s, "guide") or not Rules.beacon_order(s, "guide"):
		return "first gale or repeated dispatch"
	if s.stock.wood != stock.wood - 10 or s.stock.food != food - 12 or Rules.free_beds(s) != 0:
		return "gale price or bed reservation"
	_ticks(s, 180)
	s.weather = "clear"
	_move(s.hero, s.hearth)
	if not _reload(s, 60) or not is_equal_approx(s.beacon.pending.progress, 6) or s.beacon.pending.wood != 2:
		return "lost escort progress or price"
	_move(s.hero, pos)
	if not _reload(s, 420) or s.beacon.rescued != 1 or s.beacon.pending or Rules.guest_beds(s) != 2:
		return "first arrival diverged after reload"
	return ""


static func _cart_interruption() -> String:
	var s := _settle()
	if _connect(s):
		return "cannot connect to the light"
	var stock: Dictionary = s.stock.duplicate()
	s.clock = Rules.DUSK
	if Rules.beacon_order(s, "restore") != "Send carts in daylight" or s.stock != stock:
		return "sent a cart after dark"
	s.clock = 0.0
	if Rules.beacon_order(s, "restore"):
		return "could not dispatch before the deadline"
	_ticks(s, 270)
	var cart := Rules.Cart.outbound(s)
	if not cart.has("trail") or not cart.rolled:
		return "did not leave the hearth"
	var invalid: Dictionary = s.duplicate(true)
	invalid.beacon.lit = true
	if Saves.decode_run(Saves.encode_run(invalid)):
		return "accepted a lit ruin with supplies in transit"
	var late: Dictionary = s.duplicate(true)
	late.day = Rules.NIGHTS
	late.clock = Rules.TIDE_ORDER_LIMIT - Rules.STEP
	late.waves = Rules._day_waves(late)
	_ticks(late, 2)
	if Rules.Cart.outbound(late) or late.stock != stock or Rules.idle(late).size() != late.people.size():
		return "missed the deadline without returning crew and cargo"
	Rules.Cart.pusher(s, cart).hp = 0
	Rules.step(s)
	if Rules.Cart.outbound(s) or s.stock != stock or Rules.idle(s).size() != 3 or not _reload(s, 1):
		return "lost a hauler without releasing the other worker and returning the cargo"
	return ""


static func _lit(hero := "cantor") -> Dictionary:
	var s := _settle(hero)
	if _connect(s):
		return {}
	Rules._start_site(s, "lighthouse", Rules.beacon_position(s), true)
	s.beacon.lit = true
	s.day = 2
	return s


static func _households() -> String:
	var s := _lit()
	var food: float = s.stock.food
	s.stock.food = 0
	var empty: Dictionary = s.stock.duplicate()
	if not Rules.beacon_order(s, "guide") or s.stock != empty or Rules.guest_beds(s):
		return "empty stock spent resources or reserved beds"
	s.stock.food = food
	s.day = 11
	if Rules.beacon_signals(s) != 3 or Rules.beacon_order(s, "guide") or s.beacon.pending.wood != 6:
		return "signals did not stack without a gale"
	Rules._arrive(s, 2)
	for visitor in s.visitors:
		visitor.waiting = true
	s.visitorsLeaveAt = s.elapsed + Rules.CYCLE
	s.autoWelcome = true
	s.visitors[1].role = "guard"
	Rules.step(s)
	if s.people.size() != 4 or s.visitors.size() != 2 or not Rules.enlist(s, s.visitors[1]) or not Rules.welcome(s, s.visitors[0], true):
		return "guest beds were taken by travelers"
	_ticks(s, 599)
	var paid: Dictionary = s.stock.duplicate()
	if s.beacon.rescued != 1 or not Rules.beacon_order(s, "guide") or s.stock != paid:
		return "full guest beds allowed another order"
	if Fixtures.build(s, "house", Rules.suggested_site(s, "house")):
		return "no room for first cottage"
	Rules.step(s)
	if s.people.size() != 5 or s.visitors.size() != 1 or Rules.free_beds(s) != 2 or Rules.beacon_order(s, "guide"):
		return "auto welcome did not coexist with a second family"
	_ticks(s, 600)
	if s.beacon.rescued != 2 or Rules.free_beds(s) or Rules.guest_beds(s) != 4:
		return "second boat failed to release the landing"
	if Fixtures.build(s, "house", Rules.suggested_site(s, "house")) or Rules.beacon_order(s, "guide"):
		return "could not shelter pilots"
	_ticks(s, 600)
	if s.beacon.rescued != 3 or Rules.free_beds(s) != 1 or not Rules.beacon_order(s, "prepare"):
		return "wrong pilot beds or premature commitment"
	s.day = 15
	s.clock = 0.0
	s.waves.clear()
	if Rules.beacon_order(s, "prepare"):
		return "dawn commitment"
	Rules.step(s)
	if s.waves != Rules.crossing_waves():
		return "commitment before the first tick duplicated the waves"
	return ""


static func _escort() -> String:
	var s := _lit()
	var pos := Rules.beacon_position(s)
	var camp: Dictionary = s.buildings[-2]
	var guard: Dictionary = s.people[0]
	Rules._equip(guard, "guard")
	if Rules.beacon_order(s, "guide"):
		return "boat refused"
	_move(s.hero, camp)
	if Rules.post_troop(s, camp, guard):
		return "guard could not be posted"
	_move(s.hero, s.hearth)
	Rules.step(s)
	if s.beacon.pending.progress or Rules.within_sight_range(s, pos):
		return "distant post or vacant light gave escort or sight"
	_move(guard, pos)
	_ticks(s, 3)
	var progress: float = s.beacon.pending.progress
	if not progress:
		return "posted guard gave no escort"
	_move(s.hero, camp)
	if Rules.recall_troop(s, camp, "guard"):
		return "could not recall guard"
	_move(s.hero, s.hearth)
	_move(guard, s.hearth)
	Rules.step(s)
	_move(guard, pos)
	guard.hp = 0
	Rules.step(s)
	if s.beacon.pending.progress != progress:
		return "dead or recalled guard escorted a boat"
	_move(s.hero, pos)
	s.clock = Rules.TIDE_ORDER_LIMIT
	_ticks(s, 2)
	s.clock = Rules.DUSK
	s.waves.clear()
	Rules.step(s)
	if s.beacon.pending.progress != progress:
		return "escort continued through warning or night"
	s.clock = 1.0
	Rules.step(s)
	return "" if s.beacon.pending.progress > progress else "escort did not resume"


static func _ready() -> Dictionary:
	var s := _lit("ember")
	for i in 2:
		if Fixtures.build(s, "house", Rules.suggested_site(s, "house")):
			return {}
	s.day = 15
	s.beacon.rescued = 3
	s.waves = Rules._day_waves(s)
	s.clock = Rules.TIDE_ORDER_LIMIT - Rules.STEP
	return s


static func _deadline() -> String:
	var ignored := _settle()
	ignored.day = 15
	ignored.clock = Rules.SECOND_WAVE - Rules.STEP
	ignored.waves = [Rules._day_waves(ignored).back()]
	_ticks(ignored, 2)
	if not ignored.enemies.any(func(e): return e.kind == "brute"):
		return "ignoring the ruin removed the King"
	var s := _ready()
	s.day = 14
	s.beacon.rescued = 1
	s.clock = 1.0
	s.waves = Rules._day_waves(s)
	var before: Dictionary = s.stock.duplicate()
	if Rules.beacon_order(s, "guide"):
		return "Day 14 order refused"
	s.day = 15
	s.clock = Rules.TIDE_ORDER_LIMIT - Rules.STEP
	s.waves = Rules._day_waves(s)
	_ticks(s, 2)
	if s.beacon.pending or Rules.guest_beds(s) != 2 or s.stock != before or not s.waves.back().boss:
		return "unfinished boat refund or King schedule"
	s.clock = Rules.CYCLE - Rules.STEP
	s.waves.clear()
	Rules.step(s)
	if s.status != "won" or Rules.guest_beds(s) or s.people.size() != 4 or s.losses:
		return "classic victory should release sheltered families"
	s = _ready()
	s.beacon.rescued = 2
	s.beacon.pending = {"wood": 2, "progress": Rules.RESCUE_SECONDS - Rules.STEP}
	s.clock -= Rules.STEP
	Rules.step(s)
	if s.beacon.rescued != 3 or Rules.beacon_action(s) != "prepare":
		return "last daylight arrival"
	before = s.stock.duplicate()
	var late: Dictionary = s.duplicate(true)
	Rules.step(late)
	if not Rules.beacon_order(late, "prepare") or late.stock != before or not late.waves.back().boss:
		return "accepted stale confirmation at the warning"
	if Rules.beacon_order(s, "prepare") or not Rules.beacon_order(s, "prepare") or s.waves != Rules.crossing_waves():
		return "last valid order did not replace pending King waves once"
	if s.stock.wood != before.wood - 8 or s.stock.stone != before.stone - 4 or s.stock.food != before.food - 24:
		return "wrong commitment price"
	return ""


static func _waves() -> String:
	var s := _ready()
	if Rules.beacon_order(s, "prepare") or not _reload(s, 2) or not s.waves[0].has("positions"):
		return "commitment or warning did not survive reload"
	if Rules.lookout_report(s) or not _reload(s, 899):
		return "free bearing or forecast changed on reload"
	if s.enemies.size() != 14 or not s.enemies.all(func(e): return e.get("landing", false) and e.kind != "brute"):
		return "landing wave"
	var raider: Dictionary = s.enemies[0]
	_move(raider, Rules.beacon_position(s))
	Rules.step(s)
	if Rules.beacon_issue(s) != "Clear the landing" or not _reload(s, 8) or s.beacon.boarding:
		return "contest or contested reload"
	s.enemies.clear()
	Rules.step(s)
	if not s.beacon.boarding:
		return "did not resume after contest"
	s.clock = Rules.SECOND_WAVE - Rules.STEP
	Rules.step(s)
	if s.enemies.size() != 14 or s.enemies.any(func(e): return e.has("landing") or e.kind == "brute"):
		return "hearth wave"
	return ""


static func _night() -> Dictionary:
	var s := _ready()
	Rules.beacon_order(s, "prepare")
	s.waves.clear()
	s.clock = float(Rules.DUSK)
	return s


static func _tide() -> String:
	var s := _night()
	for i in 3:
		_ticks(s, (12 if not i else 30) * 30 - 1)
		if s.beacon.departed != i or Rules.guest_beds(s) != 6 - 2 * i:
			return "early departure"
		Rules.step(s)
		if s.beacon.departed != i + 1 or Rules.guest_beds(s) != 4 - 2 * i:
			return "missed 12/42/72 second departure"
	s = _night()
	_ticks(s, 12 * 30)
	_move(s.hero, s.hearth)
	_ticks(s, 44 * 30)
	_move(s.hero, Rules.beacon_position(s))
	_ticks(s, 12 * 30)
	if s.beacon.departed != 2:
		return "second boat at 68s"
	_ticks(s, 12 * 30)
	if s.beacon.departed != 3:
		return "third boat at 80s"
	s = _night()
	s.beacon.departed = 2
	s.beacon.boarding = Rules.BOARD_SECONDS - Rules.STEP
	s.clock = Rules.CYCLE - Rules.STEP
	var lost: Dictionary = s.duplicate(true)
	_move(lost.hero, lost.hearth)
	lost.enemies.append(Rules.actor("wolf", Rules.beacon_position(lost), 40))
	_ticks(lost, 3)
	if lost.status != "lost" or Rules.crossing_result(lost) != "The tide turned · 2 of 3 boats escaped":
		return "stragglers extended the tide"
	for actor in ["hero", "hearth", "people"]:
		var lethal: Dictionary = s.duplicate(true)
		if actor == "people":
			lethal.people.clear()
		else:
			lethal[actor].hp = 0
		Rules.step(lethal)
		if lethal.status != "lost" or Rules.crossing_result(lethal):
			return "lethal " + actor + " loss did not take priority"
	s.enemies.append(Rules.actor("wolf", s.hearth, 40))
	Rules.step(s)
	if s.beacon.departed != 3 or s.status != "playing" or s.clock != Rules.CYCLE:
		return "last tick did not board or wait for stragglers"
	s.enemies.clear()
	Rules.step(s)
	if s.status != "won" or s.day != 16 or Rules.crossing_result(s) != "Three families reached safe waters":
		return "first safe dawn did not win"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not s.endless or not Rules.beacon_lit(s) or Rules.beacon_action(s) or Rules.guest_beds(s):
		return "victory did not continue in the same town"
	Rules.step(s)
	s.clock = Rules.DUSK - Rules.STEP
	_ticks(s, 2)
	if not s.enemies or s.enemies.any(func(e): return e.has("landing")) or s.status != "playing":
		return "endless play repeated the crossing"
	return ""


static func _saves() -> String:
	var classic := _settle()
	classic.erase("beacon")
	classic = Saves.decode_run(Saves.encode_run(classic))
	if not classic or classic.has("beacon") or Rules.beacon_action(classic):
		return "previous v2 coast changed"
	var pending := _lit()
	pending.beacon.erase("lit")
	pending = Saves.decode_run(Saves.encode_run(pending))
	if not pending or not Rules.beacon_lit(pending):
		return "existing v2 lighthouse went dark"
	if Rules.beacon_order(pending, "guide"):
		return "pending boat setup"
	for change: Dictionary in [{"wood": 3}, {"progress": -1}, {"progress": Rules.RESCUE_SECONDS}]:
		var invalid: Dictionary = pending.duplicate(true)
		invalid.beacon.pending.merge(change, true)
		if Saves.decode_run(Saves.encode_run(invalid)):
			return "invalid boat accepted " + str(change)
	Rules.add_settler(pending, pending.hearth)
	if Saves.decode_run(Saves.encode_run(pending)):
		return "too few beds for the incoming boat"
	var s := _ready()
	Rules.beacon_order(s, "prepare")
	for change: Dictionary in [{"cell": 0}, {"rescued": 2}, {"departed": 4}, {"boarding": 1.0}]:
		var invalid: Dictionary = s.duplicate(true)
		invalid.beacon.merge(change, true)
		if Saves.decode_run(Saves.encode_run(invalid)):
			return "invalid state accepted " + str(change)
	var overlap: Dictionary = s.duplicate(true)
	_move(overlap.buildings.back(), Rules.beacon_position(s))
	if Saves.decode_run(Saves.encode_run(overlap)):
		return "overlap accepted"
	var bad_wave: Dictionary = s.duplicate(true)
	bad_wave.waves[0].erase("landing")
	if Saves.decode_run(Saves.encode_run(bad_wave)):
		return "lost raid destination accepted"
	var saves := Saves.new("user://crossing-test-%d" % Time.get_ticks_usec())
	for background in [false, true]:
		if not saves.save_game(s, background):
			return "could not save"
		s.beacon.committed = false
		var loaded := saves.load_game()
		s.beacon.committed = true
		if not loaded or not loaded.beacon.committed or not loaded.waves[0].landing:
			return "lost snapshot"
	return ""


static func _travel() -> String:
	var frost := Rules.create_game(471064, "warden", "frostmere", Rules.SMALL_MAP)
	frost.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	_move(frost.hero, frost.altar)
	var coast := Rules.travel(frost)
	if not coast.has("beacon") or coast.beacon.rescued or coast.tech != frost.tech:
		return "arrival did not offer rescue"
	var retry := Rules.retry(coast)
	if retry.beacon != coast.beacon or retry.seed != coast.seed or retry.tech != coast.tech:
		return "retry changed arrival"
	var s := _ready()
	_move(s.hero, s.altar)
	var river := Rules.travel(s)
	if not river or not Rules.is_riverlands(river.map) or river.has("beacon"):
		return "travel took guests"
	return ""


static func _speed() -> String:
	var saves := Saves.new("user://crossing-speed-%d" % Time.get_ticks_usec())
	var runs := []
	for speed in [1, 2]:
		var ui := Controller.new(saves)
		var clock := Clock.new()
		var night := _night()
		night.waves = [Rules.crossing_waves().back()]
		ui.start(night)
		ui.speed = speed
		for i in 120 / speed:
			clock.advance(ui, 0.1)
		if not saves.finish_autosave():
			return "clock autosave failed"
		runs.append(ui.game)
	if runs[0].beacon != runs[1].beacon or runs[0].beacon.departed != 1 or runs[0].clock != runs[1].clock:
		return "1x and 2x diverged"
	return ""
