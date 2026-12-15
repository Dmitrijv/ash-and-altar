extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Cart = preload("res://sim/cart.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed Mason's Cart checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_site, _orders, _delivery, _loss]:
		var error: String = check.call()
		if error:
			errors.append("Mason's Cart: " + error)
	return errors


static func _site() -> String:
	var s := Rules.create_game(4, "warden", Rules.LEGACY_SIZE)
	if Rules.build(s, "fire", {"x": 1620, "y": 228}):
		return "could not settle at the shore"
	Cart.reveal(s)
	if s.map.has("cart"):
		return "revealed on day one"
	s.clock = Rules.CYCLE - Rules.STEP / 2
	s.elapsed = s.clock
	s.front = 2
	s.nextWeather = 180.0
	Rules.step(s)
	var cart: Dictionary = s.map.get("cart", {})
	if not cart or cart.x != 1236 or cart.y != 348 or cart.amount != 1:
		return "wrong site around the lake at second dawn"
	if s.rng != s.seed or Rules.distance(cart, s.map.bell) < Cart.SEPARATION:
		return "placement used gameplay RNG or overlapped the bell"
	s.day = 4
	s.endless = true
	Cart.reveal(s)
	return "" if is_same(cart, s.map.cart) else "a later dawn replaced the cart"


static func _visit() -> Dictionary:
	var s := Rules.create_game(471064)
	Rules.build(s, "fire", Rules.START)
	Rules.Bell.reveal(s)
	s.day = 2
	Cart.reveal(s)
	s.hero.x = s.map.cart.x
	s.hero.y = s.map.cart.y
	s.stock.wood = 0
	s.stock.stone = 0
	return s


static func _orders() -> String:
	var s := _visit()
	var cart: Dictionary = s.map.cart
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
	for person in s.people:
		if Rules.assign(s, Rules.find_work(s, "wood")):
			return "could not occupy all settlers"
	if Rules.assign(s, cart) != "No idle settlers" or Rules.worker(s, cart):
		return "took a busy settler"
	return ""


static func _pickup(s: Dictionary) -> bool:
	s.clock = Rules.DUSK - Rules.STEP / 2
	if Rules.assign(s, s.map.cart):
		return false
	for tick in 450:
		Rules.step(s)
		if s.people[0].carrying:
			return s.people[0].carrying == "cart" and s.people[0].load == 1 and not s.map.cart.amount
	return false


static func _delivery() -> String:
	var s := _visit()
	if not _pickup(s) or s.stock.wood or s.stock.stone or Rules.perch_available(s):
		return "invalid load or paid before delivery"
	var courier: Dictionary = s.people[0]
	if not Rules.release(s, courier):
		return "recalled a loaded worker"
	for tick in 450:
		Rules.step(s)
		if not courier.job:
			break
	if courier.job or courier.carrying or courier.load or Rules.distance(courier, s.hearth) > 19:
		return "could not finish the haul after dusk"
	if s.stock.wood != 8 or s.stock.stone != 4 or s.stock.has("cart") or not Rules.perch_available(s):
		return "expected the mason's supplies and second perch plans"
	s.day += 1
	s.clock = 0
	Cart.reveal(s)
	if not Rules.assign(s, s.map.cart) or s.map.cart.amount:
		return "duplicated the reward"
	return ""


static func _loss() -> String:
	var s := _visit()
	if not _pickup(s):
		return "could not obtain a load"
	s.people[0].hp = 0
	Rules.step(s)
	if s.stock.wood or s.stock.stone or s.map.cart.amount != 1 or Rules.worker(s, s.map.cart):
		return "lost cargo did not return to the wreck"
	s.clock = 0
	return "could not retry a lost haul" if Rules.assign(s, s.map.cart) else ""
