extends "res://sim/state.gd"

const REACH = 37
const CLEARANCE = 360
const SEPARATION = 96
const COST = {"wood": 4}
const SPEED = 27.0
const HITCH = 42.0
const SOUTH_HITCH = 23.0
const PUSH_DISTANCE = 31.0
const MAX_TRAIL = 55
const LANDMARKS = ["cart", "provisions", "reliquary"]
const OUTBOUND = ["supplies", "beacon_relic"]
const LOADS = {
	"cart": {"day": 4, "name": "Mason's Cart", "color": "#a6e4a0", "cargo": {"wood": 8, "stone": 4}},
	"provisions": {"day": 2, "name": "Provision Cart", "color": "#ffae85", "cargo": {"food": 12}},
	"reliquary": {"day": 7, "name": "Relic Cart", "color": "#79dbff", "cargo": {"relic": 1}},
	"boar": {"name": "Great Boar", "color": "#ffd178", "cargo": {"food": 24}},
	"supplies": {"name": "Supply Cart", "color": "#ffce84", "cargo": BUILDINGS.lighthouse.cost},
	"beacon_relic": {"name": "Beacon Relic", "color": "#79dbff", "cargo": {"relic": 1}},
}


static func _site(s: Dictionary, index: int) -> Dictionary:
	var others: Array = s.map.carts.values().filter(func(c): return c.id not in OUTBOUND)
	var accepts := func(x: float, y: float) -> bool:
		var pos := {"x": x, "y": y}
		return distance(pos, s.hearth) >= CLEARANCE + index * 72 and not nearest(pos, others, 240) \
			and (not s.has("beacon") or distance(pos, beacon_position(s)) > TILE) \
			and distance(pos, s.altar) >= SEPARATION and not nearest(pos, s.buildings, 1) and not nearest(pos, s.sites.values(), 1)
	var angle := random({"rng": s.seed ^ 62591}) * TAU + PI
	var toward := Vector2.from_angle(angle + index * TAU / LANDMARKS.size())
	return landmark_site(s.map, s.hearth, accepts, s.seed, toward)


static func reveal(s: Dictionary) -> void:
	if not s.hearth or s.day < 2:
		return
	if not s.map.has("carts"):
		s.map.carts = {}
	for id: String in LANDMARKS:
		if s.map.carts.has(id) or s.day < LOADS[id].day:
			continue
		var index := 0
		for known in LANDMARKS:
			index += int(s.map.carts.has(known))
		var site := _site(s, index)
		if site:
			site.merge({"kind": "cart", "id": id, "amount": 1})
			s.map.carts[id] = site


static func issue(s: Dictionary, cart: Dictionary) -> String:
	if cart.get("id") in OUTBOUND or not is_same(cart, s.map.get("carts", {}).get(cart.get("id"))):
		return "Cart unavailable"
	if not s.hearth or distance(s.hero, cart) > REACH:
		return "Approach the cart"
	if not cart.amount:
		return "The cart is empty"
	if worker(s, cart):
		return "Already staffed"
	if night(s):
		return "Return in daylight"
	if idle(s).size() < 2:
		return "Need two idle settlers"
	return ""


static func dispatch(s: Dictionary, cart: Dictionary, pull_id := 0, push_id := 0) -> String:
	var error := issue(s, cart)
	if error:
		return error
	var available := idle(s)
	var puller: Dictionary = {}
	var helper: Dictionary = {}
	for person in available:
		if not pull_id or person.id == pull_id:
			puller = person
			break
	for person in available:
		if not is_same(person, puller) and (not push_id or person.id == push_id):
			helper = person
			break
	if not puller or not helper:
		return "Settler unavailable"
	_staff(s, cart, puller, helper)
	return ""


static func _staff(s: Dictionary, cart: Dictionary, puller: Dictionary, helper: Dictionary) -> void:
	cart.pusher = helper.id
	for person in [puller, helper]:
		person.job = cart.id
		person.work = 0.0
	s.sounds.append("confirm")


static func outbound(s: Dictionary) -> Dictionary:
	var carts: Dictionary = s.map.get("carts", {})
	for id in OUTBOUND:
		if carts.has(id):
			return carts[id]
	return {}


static func send_from_hearth(s: Dictionary, id: String) -> void:
	var crew := idle(s)
	var cart := {"kind": "cart", "id": id, "x": s.hearth.x, "y": s.hearth.y, "amount": 1, "rolled": 0.0}
	s.map.get_or_add("carts", {})[id] = cart
	_staff(s, cart, crew[0], crew[1])


static func pusher(s: Dictionary, cart: Dictionary) -> Dictionary:
	for person in s.people:
		if person.id == cart.pusher:
			return person
	return {}


static func disband(s: Dictionary, cart: Dictionary, delivered := false) -> void:
	cart.amount = 0 if delivered else 1
	cart.erase("trail")
	cart.erase("pusher")
	for person in s.people:
		if person.job == cart.id:
			person.job = null
			person.work = 0.0
			person.carrying = null
			person.load = 0
	if cart.id in OUTBOUND:
		s.map.carts.erase(cart.id)
		if not s.map.carts:
			s.map.erase("carts")
		if not delivered:
			var cargo: Dictionary = LOADS[cart.id].cargo
			for kind in cargo:
				s.stock[kind] += cargo[kind]
			announce(s, "Lighthouse cart recalled · Cargo returned", "back")


static func _push(s: Dictionary, cart: Dictionary, front: Dictionary, helper: Dictionary, stride: float) -> void:
	var back := Vector2(cart.x - front.x, cart.y - front.y)
	if back.length() < 2:
		helper.moving = false
		return
	back = back.normalized()
	# Stand close to the tailgate going north, clear of the cargo going south.
	var offset := lerpf(PUSH_DISTANCE, 9.0 if back.y > 0 else 25.0, smoothstep(0.55, 1.0, absf(back.y)))
	# Leave the pusher's head above the tusks on the southbound trip.
	if cart.id == "boar" and back.y < 0:
		offset = PUSH_DISTANCE
	var spot := {"x": cart.x + back.x * offset, "y": cart.y + back.y * offset}
	# Tuck in on bends instead of taking a separate route around the shoreline.
	while offset > 0 and (not land(s.map, spot.x, spot.y) or not _clear(s.map, cart, spot) or not _clear(s.map, helper, spot)):
		offset = maxf(0, offset - 4)
		spot = {"x": cart.x + back.x * offset, "y": cart.y + back.y * offset}
	walk(s.map, helper, spot, stride, 0)
	if not helper.moving and absf(back.x) > 0.1:
		helper.facing = -1 if back.x > 0 else 1


static func _prepare(s: Dictionary, cart: Dictionary, puller: Dictionary, helper: Dictionary, goal: Dictionary, stride: float, dt: float) -> void:
	if not puller.work:
		var ready := walk(s.map, puller, cart, stride, 1)
		# Meet beside the wheel so the pusher can walk around the load.
		var side := Vector2(goal.y - cart.y, cart.x - goal.x).normalized() * 20
		if side.y < 0:
			side = -side
		var wheel := {"x": cart.x + side.x, "y": cart.y + side.y}
		if not land(s.map, wheel.x, wheel.y) or not _clear(s.map, cart, wheel):
			wheel = cart
		var together := walk(s.map, helper, wheel, stride, 2)
		if not ready or not together:
			return
	_push(s, cart, goal, helper, stride)
	puller.work += dt
	var duration: float = Tech.NODES[Tech.TOOLS].gather if Tech.TOOLS in s.tech else 2.3
	if puller.work < duration:
		return
	puller.work = 0.0
	if cart.id in LOADS:
		puller.carrying = "cart"
		puller.load = 1
		cart.amount = 0
	cart.trail = []
	cart.rolled = cart.get("rolled", 0.0)


static func work(s: Dictionary, cart: Dictionary, dt: float, tool_speed: float) -> bool:
	var puller: Dictionary = worker(s, cart)
	var helper := pusher(s, cart)
	var goal: Dictionary = beacon_position(s) if cart.id in OUTBOUND else s.hearth
	return tow(s, cart, puller, helper, goal, dt, tool_speed)


static func tow(s: Dictionary, cart: Dictionary, puller: Dictionary, helper: Dictionary, goal: Dictionary, dt: float, tool_speed: float) -> bool:
	if not puller.hp or not helper.hp:
		return false
	var stride := 46 * multiplier(s, Tech.BOOTS) * dt
	if not cart.has("trail"):
		_prepare(s, cart, puller, helper, goal, stride, dt)
		return false

	if distance(helper, cart) > PUSH_DISTANCE + 3:
		puller.moving = false
		walk(s.map, helper, cart, stride, PUSH_DISTANCE)
		return false
	var tow_stride := SPEED * multiplier(s, Tech.PACKS) * tool_speed * dt
	var previous_roll: float = cart.rolled
	var arrived := pull(s, puller, cart, tow_stride, goal)
	# Keep the pusher with the frame when the wheels take up slack.
	var extra := maxf(0, cart.rolled - previous_roll - tow_stride)
	_push(s, cart, puller, helper, maxf(stride, tow_stride) + extra)
	return arrived


static func pull(s: Dictionary, p: Dictionary, cart: Dictionary, stride: float, goal: Dictionary) -> bool:
	var arrived := walk(s.map, p, goal, stride, 12)
	var trail: Array = cart.trail
	# Replay footsteps around bends, catching up at most one extra step per tick.
	if not arrived and p.moving:
		trail.append({"x": p.x, "y": p.y})
	# The front view exposes more of the shafts. Ease them in past the diagonal.
	var forward := Vector2(p.x - cart.x, p.y - cart.y).normalized()
	var spacing := lerpf(HITCH, SOUTH_HITCH, smoothstep(cos(PI / 4), 1.0, forward.y))
	var steps := mini(trail.size(), 1) if arrived else clampi(trail.size() - floori(spacing / stride), 0, 2)
	for i in steps:
		var point: Dictionary = trail.pop_front()
		cart.rolled += distance(cart, point)
		cart.x = point.x
		cart.y = point.y
	return arrived and distance(cart, goal) <= 19


static func cargo_label(id: String) -> String:
	var items: Array[String] = []
	var cargo: Dictionary = LOADS[id].cargo
	for kind: String in cargo:
		items.append("%d %s" % [cargo[kind], RESOURCES[kind].name.to_lower()])
	return "  ·  ".join(items)


static func deliver(s: Dictionary, cart: Dictionary) -> void:
	var cargo: Dictionary = LOADS[cart.id].cargo
	for kind: String in cargo:
		s.stock[kind] += cargo[kind]
	if cart.id == "boar":
		effect(s, "ring", cart, s.hearth, LOADS.boar.color)
		announce(s, "Great Boar  ·  +%d food at the hearth" % cargo.food, "gather", 5)
		return
	s.stock.cart += 1
	effect(s, "salvage", cart, s.hearth, "#ffda80", 0.85)
	s.effects.back().goods = cargo
	var message := cargo_label(cart.id) + "  ·  +1 cart"
	if cart.id == "cart":
		message += "  ·  Second perch ready"
	announce(s, message, "gather", 5)
