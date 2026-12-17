extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Cart = preload("res://sim/cart.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed cart checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_campaign, _site, _orders, _crew, _delivery, _loss, _convoy, _old_journey]:
		var error: String = check.call()
		if error:
			errors.append("Carts: " + error)
	return errors


static func _campaign() -> String:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	Rules.Bell.reveal(s)
	for day in range(2, 10):
		s.clock = Rules.CYCLE - 0.01
		Rules.step(s)
		var expected := 1 + int(day >= 4) + int(day >= 7)
		if s.map.carts.size() != expected or not s.map.carts.has("provisions") or s.map.carts.has("cart") != (day >= 4):
			return "expeditions revealed out of order on day %d" % day
		if s.hearth.level != 1 + int(day >= 4) + int(day >= 9):
			return "hearth upgrade on wrong day"
		s = Saves.decode_run(Saves.encode_run(s))
		if not s or not is_same(s.hearth, s.buildings[0]) or s.map.carts.size() != expected:
			return "lost active carts on day %d" % day
	return ""


static func _site() -> String:
	var s := Rules.create_game(4, "warden", Rules.LEGACY_SIZE, Rules.VALLEY_VERSION, false)
	if Rules.build(s, "fire", {"x": 1620, "y": 228}):
		return "could not settle at the shore"
	Cart.reveal(s)
	if s.map.has("carts"):
		return "revealed on day one"
	s.clock = Rules.cycle(s) - Rules.STEP / 2
	s.elapsed = s.clock
	s.front = 2
	s.nextWeather = 180.0
	Rules.step(s)
	var cart: Dictionary = s.map.carts.get("cart", {})
	if not cart or cart.x != 1236 or cart.y != 348 or cart.amount != 1:
		return "wrong site around the lake at second dawn"
	if s.rng != s.seed or Rules.distance(cart, s.map.bell) < Cart.SEPARATION:
		return "placement used gameplay RNG or overlapped the bell"
	s.day = 4
	s.endless = true
	Cart.reveal(s)
	return "" if is_same(cart, s.map.carts.cart) else "a later dawn replaced the cart"


static func _visit() -> Dictionary:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", s.hero)
	Rules.Bell.reveal(s)
	s.day = Rules.Cart.DAYS.reliquary
	Cart.reveal(s)
	s.hero.x = s.map.carts.cart.x
	s.hero.y = s.map.carts.cart.y
	s.stock.wood = 0
	s.stock.stone = 0
	return s


static func _orders() -> String:
	var s := _visit()
	var cart: Dictionary = s.map.carts.cart
	s.hero.x -= Cart.REACH + 1
	if not Rules.assign(s, cart):
		return "assigned out of reach"
	s.hero.x += 1
	s.clock = Rules.DUSK
	if not Rules.assign(s, cart):
		return "started at night"
	s.clock = 0
	if not Rules.assign(s, cart.duplicate()) or Rules.assign(s, cart):
		return "expected only the real cart at interaction range"
	if not Rules.assign(s, cart) or Rules.release(s, s.people[0]) or cart.amount != 1:
		return "double assignment or recall before pickup"
	if not Cart.dispatch(s, cart, 1, 1) or not Cart.dispatch(s, cart, 1, 999) or Rules.worker(s, cart):
		return "invalid pair took a job"
	for i in 3:
		if Rules.assign(s, Rules.find_work(s, "wood")):
			return "could not occupy all settlers"
	if Rules.assign(s, cart) != "Need two idle settlers" or Rules.worker(s, cart) or cart.has("pusher"):
		return "sent a lone settler"
	if Rules.assign(s, Rules.find_work(s, "wood")) or Rules.assign(s, cart) != "Need two idle settlers":
		return "took a busy crew"
	return ""


static func _crew() -> String:
	var s := _visit()
	s.clock = 11
	var cart: Dictionary = s.map.carts.cart
	var lead: Dictionary = s.people[2]
	var helper: Dictionary = s.people[0]
	lead.x = cart.x
	lead.y = cart.y
	if Cart.dispatch(s, cart, lead.id, helper.id) or Rules.worker(s, cart) != lead or Cart.pusher(s, cart) != helper:
		return "did not respect the chosen roles"
	for tick in 90:
		Rules.step(s)
	if cart.amount != 1 or lead.carrying or cart.has("trail"):
		return "took the load before the pusher arrived"
	if Rules.release(s, helper) or lead.job or helper.job or cart.has("pusher"):
		return "recalling the pusher did not release the crew"
	if Cart.dispatch(s, cart, lead.id, helper.id):
		return "could not send a recalled crew"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or Rules.worker(s, s.map.carts.cart).id != lead.id or Cart.pusher(s, s.map.carts.cart).id != helper.id:
		return "changed the approaching crew on reload"
	for tick in 420:
		Rules.step(s)
		if s.map.carts.cart.get("rolled", 0) > 60:
			break
	cart = s.map.carts.cart
	helper = s.people[0]
	lead = s.people[2]
	if not lead.carrying or helper.carrying or helper.x <= cart.x or lead.x >= cart.x or not Rules.release(s, helper):
		return "pusher should be behind the cart and committed to the haul"
	var parked := Vector2(cart.x, cart.y)
	helper.hp = 0
	Rules.step(s)
	if lead.job or lead.carrying or cart.has("pusher") or cart.has("trail") or cart.amount != 1 or s.stock.wood:
		return "pusher loss did not strand the cart and release the puller"
	if Vector2(cart.x, cart.y) != parked:
		return "cart moved after losing its pusher"
	return ""


static func _pickup(s: Dictionary) -> bool:
	s.clock = Rules.DUSK - Rules.STEP / 2
	if Rules.assign(s, s.map.carts.cart):
		return false
	for tick in 450:
		Rules.step(s)
		if s.people[0].carrying:
			return s.people[0].carrying == "cart" and s.people[0].load == 1 and not s.map.carts.cart.amount
	return false


static func _delivery() -> String:
	var s := _visit()
	if not _pickup(s) or s.stock.wood or s.stock.stone or Rules.perch_available(s):
		return "invalid load or paid before delivery"
	var courier: Dictionary = s.people[0]
	if not Rules.release(s, courier):
		return "recalled a loaded worker"
	for tick in 720:
		Rules.step(s)
		if not courier.job:
			break
	if courier.job or courier.carrying or courier.load or s.people[1].job or Rules.distance(courier, s.hearth) > 19:
		return "could not finish the haul after dusk"
	if s.stock.wood != 11 or s.stock.stone != 4 or s.stock.has("cart") or not Rules.perch_available(s):
		return "expected the mason's supplies and second perch plans"
	s.day += 1
	s.clock = 0
	Cart.reveal(s)
	s.hero.x = s.map.carts.cart.x
	s.hero.y = s.map.carts.cart.y
	if not Rules.assign(s, s.map.carts.cart) or s.map.carts.cart.amount:
		return "duplicated the reward"
	return ""


static func _loss() -> String:
	var s := _visit()
	if not _pickup(s):
		return "could not obtain a load"
	for tick in 120:
		Rules.step(s)
	var dropped: Dictionary = s.map.carts.cart.duplicate(true)
	var gap := Rules.distance(s.people[0], dropped)
	if Rules.distance(s.hero, dropped) < 40 or gap > Cart.HITCH or gap < Cart.HITCH - Cart.SPEED * Rules.STEP:
		return "the loaded cart did not follow at the hitch distance"
	s.people[0].hp = 0
	Rules.step(s)
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.stock.wood or s.stock.stone or s.map.carts.cart.amount != 1 or Rules.idle(s).size() != 3:
		return "lost cargo did not survive a reload"
	if Rules.distance(s.map.carts.cart, dropped) > 0.001 or s.map.carts.cart.has("trail"):
		return "cart moved after losing its hauler"
	s.clock = 11
	s.hero.x = dropped.x
	s.hero.y = dropped.y
	if Rules.assign(s, s.map.carts.cart):
		return "could not retry a lost haul"
	for tick in 1100:
		Rules.step(s)
		if Rules.perch_available(s):
			break
	return "" if s.stock.wood == 11 and s.stock.stone == 4 else "recovery did not pay exactly once"


static func _convoy() -> String:
	var s := _visit()
	s.clock = 11 # Skip the second dawn's random timber or food.
	for id: String in ["provisions", "reliquary"]:
		var cart: Dictionary = s.map.carts[id]
		s.hero.x = cart.x
		s.hero.y = cart.y
		if Rules.assign(s, cart):
			return "could not dispatch a second crew"
	for tick in 650:
		Rules.step(s)
		if s.people[2].carrying and s.map.carts.reliquary.rolled > 15:
			break
	if not s.people[0].carrying or not s.people[2].carrying or Rules.idle(s) or s.stock.wood or s.stock.relic:
		return "concurrent loads failed or paid early"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "could not restore two carts on the road"
	var food: float = s.stock.food
	for tick in 1000:
		for p in s.people:
			p.hunger = 0
		Rules.step(s)
		if tick == 90:
			var south: float = s.people[2].y - s.map.carts.reliquary.y
			var north: float = s.map.carts.provisions.y - s.people[0].y
			if absf(south - Cart.SOUTH_HITCH) > Cart.SPEED * Rules.STEP or absf(north - Cart.HITCH) > Cart.SPEED * Rules.STEP:
				return "only the southbound cart should run closer to its puller"
		if Rules.idle(s).size() == 4:
			break
	if s.stock.food != food + 12 or s.stock.relic != 1 or s.stock.wood != 6 or Rules.perch_available(s):
		return "wrong rewards for provision and relic carts"
	return ""


static func _old_journey() -> String:
	var s := _visit()
	s.map.cart = s.map.carts.cart
	s.map.erase("carts")
	s.map.cart.amount = 0
	var completed := Saves.decode_run(Saves.encode_run(s))
	if not completed or not Rules.perch_available(completed) or completed.stock.wood:
		return "older delivery lost its plans or paid out again"
	var p: Dictionary = s.people[0]
	p.job = "cart"
	p.carrying = "cart"
	p.load = 1
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.map.carts.size() != 3 or Rules.perch_available(s) or Rules.distance(s.map.carts.cart, p):
		return "older carrier lost the cart"
	if s.people[0].job or s.people[0].carrying or not s.map.carts.cart.amount or s.map.carts.cart.has("trail"):
		return "older solo delivery must leave the cart ready for a pair"
	return ""
