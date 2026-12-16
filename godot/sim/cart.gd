extends "res://sim/state.gd"

const REACH = 37
const COLOR = "#a6e4a0"
const CLEARANCE = 360
const SEPARATION = 96
const TIMBER = 8
const STONE = 4


static func _site(s: Dictionary) -> Dictionary:
	var bell: Dictionary = s.map.get("bell", {})
	var accepts := func(x: float, y: float) -> bool:
		var pos := {"x": x, "y": y}
		return distance(pos, s.hearth) >= CLEARANCE and distance(pos, s.altar) >= SEPARATION \
			and (not bell or distance(pos, bell) >= SEPARATION) and not nearest(pos, s.buildings, 1)
	var toward := Vector2.ZERO
	if s.map.has("generator") and bell:
		toward = Vector2(s.hearth.x - bell.x, s.hearth.y - bell.y).normalized()
	return landmark_site(s.map, s.hearth, accepts, s.seed, toward)


static func reveal(s: Dictionary) -> void:
	if not s.hearth or s.day < 2 or s.map.has("cart"):
		return
	var site := _site(s)
	if site:
		site.merge({"kind": "cart", "id": "cart", "amount": 1})
		s.map.cart = site


static func issue(s: Dictionary) -> String:
	var cart: Dictionary = s.map.get("cart", {})
	if not s.hearth or not cart or distance(s.hero, cart) > REACH:
		return "Approach the Mason's Cart"
	if not cart.amount:
		return "The cart is empty"
	if worker(s, cart):
		return "Already staffed"
	if night(s):
		return "Return in daylight"
	if not idle(s):
		return "No idle settlers"
	return ""


static func deliver(s: Dictionary) -> void:
	s.stock.wood += TIMBER
	s.stock.stone += STONE
	announce(s, "+%d timber  ·  +%d stone  ·  Upgrade one Watchtower" % [TIMBER, STONE], "gather", 5)
