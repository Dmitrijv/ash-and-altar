extends "res://sim/state.gd"

const Cart = preload("res://sim/cart.gd")
const Tavern = preload("res://sim/tavern.gd")
const RADIUS := 6 * TILE
const LOADS := 6
const IDLE_WAIT := 8.0


static func station(s: Dictionary, p: Dictionary) -> Dictionary:
	if s.sites.has(p.storage):
		return s.sites[p.storage]
	return s.buildings[p.storage.substr(1).to_int()]


static func crew(s: Dictionary, depot: Dictionary) -> Array:
	return s.people.filter(func(p): return p.get("storage") == depot.id)


static func staff_error(s: Dictionary, depot: Dictionary) -> String:
	if depot.get("kind") != "storage" or not (is_same(s.sites.get(depot.id), depot) or s.buildings.any(func(b): return is_same(b, depot))):
		return "Storage unavailable"
	var needed := 2 - crew(s, depot).size()
	if not needed:
		return "Already staffed"
	if idle(s).size() < needed:
		return "Need two idle settlers" if needed == 2 else "Need an idle settler"
	return ""


static func staff(s: Dictionary, depot: Dictionary) -> String:
	var issue := staff_error(s, depot)
	if issue:
		return issue
	var free := idle(s)
	for i in 2 - crew(s, depot).size():
		var p: Dictionary = nearest(depot.get("cart", depot), free)
		free.erase(p)
		p.storage = depot.id
		p.job = depot.id
		p.work = 0.0
	return ""


static func dismiss_error(s: Dictionary, depot: Dictionary, person := {}) -> String:
	if depot.get("kind") != "storage" or not s.buildings.any(func(b): return is_same(b, depot)):
		return "Storage unavailable"
	var team := crew(s, depot)
	if not team or (person and not team.any(func(p): return is_same(p, person))):
		return "No crew stationed here"
	if depot.has("cart") and team.size() == 2:
		return "Wait for the cart to return"
	var leaving := [person] if person else team
	if leaving.any(func(p): return p.carrying != null):
		return "Wait for delivery"
	return ""


static func dismiss(s: Dictionary, depot: Dictionary, person := {}) -> String:
	var issue := dismiss_error(s, depot, person)
	if issue:
		return issue
	for p in [person] if person else crew(s, depot):
		_unpost(p)
		# Queued construction and automatic pickups must wait until the worker gets home.
		if distance(p, s.hearth) > INTERACT_REACH:
			p.job = s.hearth.id
	depot.wait = 0.0
	s.sounds.append("confirm")
	return ""


static func _unpost(p: Dictionary) -> void:
	p.erase("storage")
	p.erase("dig")
	p.job = null
	p.work = 0.0


static func cart_at(depot: Dictionary, start: Dictionary) -> Dictionary:
	return {"kind": "cart", "id": depot.id, "x": start.x, "y": start.y, "rolled": 0.0}


static func stop(s: Dictionary, depot: Dictionary) -> void:
	if not depot.has("cart"):
		return
	depot.cart.erase("trail")
	depot.cart.erase("pusher")
	for p in crew(s, depot):
		p.work = 0.0
		p.moving = false


static func pause_site(s: Dictionary, site: Dictionary) -> void:
	stop(s, site)
	site.paused = true
	for p in crew(s, site):
		_unpost(p)


static func stand_by(s: Dictionary, b: Dictionary, p: Dictionary, dt: float) -> void:
	var side := -1 if is_same(crew(s, b).front(), p) else 1
	var spot := {"x": b.x + side * 30, "y": b.y + 16}
	if not land(s.map, spot.x, spot.y):
		spot = b
	if walk(s.map, p, spot, 55 * dt, 3):
		p.facing = -side


static func gatherable(kind: Variant) -> bool:
	return kind == "quarry" or (kind in RESOURCES and kind not in ["cart", "food"])


static func local_workers(s: Dictionary, target: Dictionary) -> Array:
	var available := []
	if not gatherable(target.get("kind")):
		return available
	for p in s.people:
		if not p.has("storage") or p.job != p.storage:
			continue
		var b := station(s, p)
		if b.has("remaining") or b.has("cart") or distance(b, target) > RADIUS:
			continue
		if crew(s, b).size() == 2:
			available.append(p)
	available.sort_custom(func(a, b): return distance(a, target) < distance(b, target))
	return available


static func can_collect(s: Dictionary, b: Dictionary, p: Dictionary) -> bool:
	if p.carrying or p.work:
		return true
	# Reserve the last slot for a bundle already being gathered or carried.
	if b.loads.size() == LOADS - 1:
		for other in crew(s, b):
			if other.work or other.carrying:
				return false
	return b.loads.size() < LOADS


static func totals(b: Dictionary) -> Dictionary:
	var goods := {}
	for bundle: Dictionary in b.loads:
		goods[bundle.kind] = goods.get(bundle.kind, 0) + bundle.amount
	return goods


static func _unload(s: Dictionary, b: Dictionary, fire: Dictionary) -> void:
	var goods := totals(b)
	for kind: String in goods:
		s.stock[kind] += goods[kind]
		post_news(s, RESOURCES[kind].name, kind, goods[kind])
	if goods.has("food"):
		Tavern.serve(Tavern.find(s), "forage")
	effect(s, "salvage", b.cart, fire, "#ffda80", 0.85)
	s.effects.back().goods = goods
	b.loads.clear()
	s.sounds.append("gather")


static func dispatch(s: Dictionary, b: Dictionary, fire: Dictionary) -> void:
	b.wait = 0.0
	b.cart = cart_at(b, b)
	b.cart.dropoff = s.buildings.find(fire)
	var length := distance(b, fire)
	if length <= BUILD_RADIUS:
		return
	var routes: int = s.buildings.filter(func(other): return other.kind == "storage" and crew(s, other).size() == 2).size()
	var risk := minf(0.6, 0.12 + (length - BUILD_RADIUS) / 1800.0 + 0.06 * (routes - 1))
	if random(s) < risk:
		b.cart.ambush = 2 if routes >= 3 else 1
		announce(s, "Wolves stalk the supply route  ·  Escort the cart!", "hurt", 5)


static func _ambush(s: Dictionary, cart: Dictionary, p: Dictionary) -> void:
	if not cart.has("ambush") or cart.rolled < 4 * TILE:
		return
	var count: int = cart.ambush
	cart.erase("ambush")
	if s.enemies:
		return
	var forward := Vector2(p.x - cart.x, p.y - cart.y).normalized()
	for i in 8:
		var offset := forward.rotated((i + 1) * PI / 4) * 56
		var spot := {"x": p.x + offset.x, "y": p.y + offset.y}
		if not land(s.map, spot.x, spot.y, Travel.HOSTILE) or not _clear(s.map, p, spot, Travel.HOSTILE):
			continue
		s.enemies.append(actor("wolf", spot, UNITS.wolf.health))
		count -= 1
		if not count:
			break


static func move_cart(s: Dictionary, depot: Dictionary, team: Array, dt: float, speed: float) -> void:
	var cart: Dictionary = depot.cart
	var goal: Dictionary = s.buildings[cart.dropoff] if cart.has("dropoff") else depot
	cart.pusher = team[1].id
	var arrived := Cart.tow(s, cart, team[0], team[1], goal, dt, speed)
	_ambush(s, cart, team[0])
	if not arrived:
		return
	if cart.has("dropoff"):
		_unload(s, depot, goal)
		depot.cart = cart_at(depot, cart)
	else:
		depot.erase("cart")
