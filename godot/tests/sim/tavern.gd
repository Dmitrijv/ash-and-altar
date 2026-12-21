extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Tavern = Rules.Tavern


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed Tavern checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_plots, _harvest, _party, _bard, _merchant]:
		var issue: Variant = check.call()
		if issue == null or issue:
			errors.append("Tavern %s: %s" % [check.get_method(), issue])
	return errors


static func _camp() -> Dictionary:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Fixtures.build(s, "farm", Rules.suggested_site(s, "farm"))
	Fixtures.build(s, "tavern", Rules.suggested_site(s, "tavern"))
	return s


static func _plots() -> String:
	var s := _camp()
	var first: Dictionary = s.buildings[1]
	if not Rules.select_crop(s, first.duplicate(), "rye") or not Rules.select_crop(s, first, "stone") or first.crop != "wheat":
		return "invalid crop or plot"
	s.stock.wood = Rules.BUILDINGS.farm.cost.wood
	if Fixtures.build(s, "farm", Rules.suggested_site(s, "farm")):
		return "second plantation"
	var second: Dictionary = s.buildings.back()
	for plot in [first, second]:
		if Rules.select_crop(s, plot, "rye") or Rules.assign(s, plot):
			return "choose the crop before staffing"
	var balance := Rules.food_balance(s)
	Rules.select_crop(s, second, "wheat")
	if Rules.food_balance(s) != balance:
		return "two rye plots charged for more than one keg"
	for tick in 450:
		Rules.step(s)
	var farmer: Dictionary = Rules.worker(s, second)
	var progress: float = farmer.work
	Rules.select_crop(s, second, "cabbage")
	if not progress or farmer.job != second.id or farmer.work != progress or first.crop != "rye":
		return "switching crops disturbed the farmer or the other plot"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.buildings[1].crop != "rye" or s.buildings.back().crop != "cabbage":
		return "crop choice lost on reload"
	for tick in 600:
		Rules.step(s)
	var inn := Tavern.find(s)
	if inn.brew != "beer" or inn.fare != ["cabbage"] or s.stock.food != 23:
		return "rye and greens should yield a keg and a meal"
	s.buildings[1].erase("crop")
	var legacy := Saves.decode_run(Saves.encode_run(s))
	if not legacy or legacy.buildings[1].crop != "wheat":
		return "previous plantations should default to wheat"
	s.buildings[1].crop = "stone"
	return "unknown crop loaded" if Saves.decode_run(Saves.encode_run(s)) else ""


static func _harvest() -> String:
	var s := _camp()
	var inn := Tavern.find(s)
	var farm: Dictionary = s.buildings[1]
	if s.stock.wood or s.stock.stone != 1 or not inn:
		return "construction cost"
	if Rules.locked(s, "tavern") != "Tavern already built" or not Rules.assign(s, inn):
		return "duplicate Tavern or direct assignment"
	if Rules.assign(s, farm) or Rules.select_crop(s, farm, "rye") or inn.brew:
		return "plant rye"
	var without_inn := s.duplicate(true)
	without_inn.buildings.pop_back()
	s = Saves.decode_run(Saves.encode_run(s))
	inn = Tavern.find(s)
	for tick in 1050:
		Rules.step(s)
		Rules.step(without_inn)
	if without_inn.stock.food != 23:
		return "rye should produce food without a Tavern"
	if inn.brew != "beer" or inn.fare or s.stock.food != 20:
		return "rye should replace a single harvest and fill one keg"
	for tick in 900:
		Rules.step(s)
	if inn.fare != ["farm"] or s.stock.food != 19:
		return "the next crop should feed the colony"
	var bush: Dictionary = Rules.find_work(s, "forage")
	var p := Rules.idle_person(s)
	Rules.assign(s, bush, p.id)
	p.x = bush.x
	p.y = bush.y
	Rules.feed_and_work(s, p, 3)
	if not p.carrying or inn.fare != ["farm"]:
		return "counted forage before delivery"
	p.x = s.hearth.x
	p.y = s.hearth.y
	Rules.feed_and_work(s, p, Rules.STEP)
	if inn.fare != ["farm", "forage"]:
		return "missing forage"
	Tavern.serve(inn, "hazel")
	if Tavern.appeal(inn) != 5:
		return "repeated forage stacked"
	s.clock = Rules.FIRST_VISITOR
	s.elapsed = s.clock
	Rules.step(s)
	if s.visitors.size() != 1 or s.visitors[0].role or Tavern.appeal(inn) != 5:
		return "first worker should not use the Tavern bonus"
	inn.fare.append("farm")
	return "accepted duplicate fare" if Saves.decode_run(Saves.encode_run(s)) else ""


static func _party() -> String:
	var s := _camp()
	var inn := Tavern.find(s)
	s.visitorsResolved = 1
	s.clock = 10.0
	s.elapsed = s.clock
	s.nextVisitor = s.elapsed + 8 * Tavern.EARLIER + 2 * Rules.STEP
	s.rng = s.seed ^ 429 # One worker without variety, a veteran and a worker with it.
	var plain := s.duplicate(true)
	Rules._arrive(plain)
	if plain.visitors.size() != 1 or plain.visitors[0].role:
		return "unexpected plain party"
	inn.brew = "beer"
	for source in ["farm", "cabbage", "berries", "fishery", "deer"]:
		Tavern.serve(inn, source)
	Rules.step(s)
	if s.visitors or Tavern.appeal(inn) != 8:
		return "early party"
	s.quietUntil = s.elapsed + 2 * Rules.STEP
	Rules.step(s)
	if s.visitors or not inn.fare:
		return "party interrupted recovery"
	Rules.step(s)
	if s.visitors.size() != 3 or s.visitors[0].role != "archer" or s.visitors[1].role or s.visitors[2].role != "bard":
		return "full menu did not improve the party"
	if s.rng != plain.rng or inn.brew or inn.fare or not Rules.hire_bard(s, s.visitors[2]):
		return "shared rolls, spent fare or hired before arrival"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.visitors.size() != 3:
		return "lost the incoming party on reload"
	inn = Tavern.find(s)
	s.autoWelcome = true
	for tick in 900:
		Rules.step(s)
	if s.people.size() != 5 or Rules.waiting(s).size() != 2 or s.visitors[0].role != "archer" or s.visitors[1].role != "bard":
		return "auto-accept should take only the worker"
	for guest in s.visitors:
		if Rules.distance(guest, inn) > 40:
			return "guest missed the Tavern"
	return ""


static func _bard() -> String:
	var s := _camp()
	s.visitorsResolved = 1
	Tavern.find(s).brew = "beer"
	Rules._arrive(s)
	for tick in 900:
		Rules.step(s)
	var bard: Dictionary = s.visitors.back()
	var deadline: float = s.visitorsLeaveAt
	if not Rules.enlist(s, bard) or not Rules.welcome(s, bard, true) or s.stock.food != 20:
		return "recruited a bard"
	var refused := s.duplicate(true)
	if Rules.welcome(refused, refused.visitors.back(), false) or refused.visitorsLeaveAt != deadline or refused.stock.food != 20:
		return "refusing a song cost time or food"
	while s.people.size() < Rules.capacity(s):
		Rules.add_settler(s, s.hearth)
	s.stock.food = 2
	if not Rules.hire_bard(s, bard) or s.stock.food != 2 or s.visitorsLeaveAt != deadline:
		return "unaffordable song changed the visit"
	s.stock.food = 3
	if Rules.hire_bard(s, bard) or s.visitorsLeaveAt != deadline + Tavern.EXTRA_STAY or s.stock.food or not Rules.hire_bard(s, bard):
		return "payment or extended wait with full beds"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or Tavern.find(saved).song != Tavern.find(s).song or not is_equal_approx(saved.visitorsLeaveAt, s.visitorsLeaveAt):
		return "lost the song or extended deadline on reload"
	var inn := Tavern.find(saved)
	var stocked := saved.duplicate(true)
	stocked.stock.food = 10
	stocked.stock.wood = 5
	var stage := Tavern.find(stocked)
	for outcome in ["theft", "brawl"]:
		stage.song = outcome
		Tavern.finish_song(stocked, stage)
	if stocked.stock.food != 6 or stocked.stock.wood != 3:
		return "theft or brawl took the wrong supplies"
	if stage.cooldown != Tavern.BENCH_REPAIR:
		return "timber lost without breaking the bench"
	stocked = Saves.decode_run(Saves.encode_run(stocked))
	if not stocked or Tavern.find(stocked).cooldown != Tavern.BENCH_REPAIR:
		return "lost the broken bench during reload"
	for outcome in ["theft", "brawl", "chorus"]:
		inn.song = outcome
		inn.cooldown = Rules.STEP
		Rules.step(saved)
		if inn.has("song") or inn.cooldown or saved.stock.food < 0 or saved.stock.wood < 0:
			return "song failed with empty stores"
	if saved.buildings[1].boost != 60:
		return "chorus did not improve growth"
	return ""


static func _merchant() -> String:
	var s := _camp()
	s.visitorsResolved = 1
	s.rng = s.seed
	s.stock.wood = 18
	s.stock.stone = 0
	s.stock.food = 12
	var no_shortage := s.duplicate(true)
	no_shortage.stock.stone = 3
	Rules._arrive(no_shortage)
	Rules._arrive(s)
	if no_shortage.visitors.size() != 1 or s.rng != no_shortage.rng or s.visitors.size() != 2:
		return "merchant probability, stock or shared roll"
	var trader: Dictionary = s.visitors.back()
	if trader.role != "merchant" or trader.give != "wood" or trader.receive != "stone" or not Rules.barter(s, trader):
		return "wrong terms or traded on the road"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.visitors.back().give != "wood":
		return "lost the incoming merchant"
	s.autoWelcome = true
	for tick in 900:
		Rules.step(s)
	if s.visitors.size() != 1 or not s.visitors[0].waiting or s.visitors[0].cooldown:
		return "merchant did not set up or was auto-recruited"
	var gate := s.duplicate(true)
	var stall: Dictionary = gate.visitors[0]
	if Rules.build(gate, "wood_gate", stall):
		return "the stall blocked gate placement"
	if gate.visitors and (stall.waiting or stall.variant == s.visitors[0].variant):
		return "the stall obstructed a new gate"
	s.stock.wood = 2
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "waiting merchant failed to load"
	trader = s.visitors[0]
	if not Rules.barter(s, trader) or s.stock.wood != 2 or s.stock.stone or not Rules.welcome(s, trader, true):
		return "unaffordable trade or merchant recruitment"
	var refused := s.duplicate(true)
	if Rules.welcome(refused, refused.visitors[0], false) or refused.visitors or refused.stock != s.stock:
		return "waving the merchant on"
	var invalid := s.duplicate(true)
	invalid.visitors[0].receive = "relic"
	if Saves.decode_run(Saves.encode_run(invalid)) or not Rules.barter(invalid, invalid.visitors[0]):
		return "accepted invalid goods"
	s.stock.wood = 3
	if not Rules.barter(s, trader.duplicate()) or Rules.barter(s, trader) or not Rules.barter(s, trader):
		return "trade must use the waiting guest exactly once"
	if s.visitors or s.stock.wood != 0 or s.stock.stone != 2 or s.stock.food != 12:
		return "trade did not exchange one lot"
	return ""
