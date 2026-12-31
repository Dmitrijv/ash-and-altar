extends RefCounted

const Depot = preload("res://sim/depot.gd")
const SHEET := preload("res://art/storage.svg")
const LOADS := preload("res://art/cart-loads.svg")
const SIDE_BED := Rect2(-20, -31, 36, 12)
const END_BED := Rect2(-15, -33, 30, 12)
const PLATFORM := Rect2(Vector2(-19, -19), SIDE_BED.size)
const FRONT_LOADS := 4
const CARGO := {
	"wood": Vector2(0, 52), "stone": Vector2(54, 52),
	"food": Vector2(0, 66), "relic": Vector2(54, 66),
}


static func top_goods(totals: Dictionary) -> Array:
	if totals.size() < 2:
		return totals.keys()
	# The first delivery keeps its place on a tie, even after a save and reload.
	var order := totals.keys()
	var ranked := order.duplicate()
	ranked.sort_custom(func(a, b):
		return totals[a] > totals[b] if totals[a] != totals[b] else order.find(a) < order.find(b)
	)
	return ranked.slice(0, 2)


static func bed_goods(b: Dictionary) -> Array:
	var goods := top_goods(Depot.totals(b))
	# Keep the same pair on the same sides when the larger pile changes.
	return CARGO.keys().filter(func(kind): return kind in goods) if goods.size() == 2 else goods


static func cart_visible(b: Dictionary) -> bool:
	if not b.has("cart"):
		return false
	# Keep the pile on the deck until hitching finishes. A stranded cart keeps its load.
	var cart: Dictionary = b.cart
	return not cart.has("dropoff") or cart.has("trail") or cart.rolled > 0


static func cargo_region(kind: String, single: bool, loads := Depot.LOADS) -> Rect2:
	var src := Rect2(CARGO[kind], SIDE_BED.size)
	if not single:
		src.position.x += src.size.x
		src.size.x /= 2
	src.size.y -= maxi(0, FRONT_LOADS - loads)
	return src


static func draw_cargo(c: CanvasItem, goods: Array, bed: Rect2, tint: Color, loads := Depot.LOADS) -> void:
	for i in goods.size():
		var src := cargo_region(goods[i], goods.size() == 1, loads)
		var size := Vector2(bed.size.x / goods.size(), bed.size.y * src.size.y / SIDE_BED.size.y)
		var at := Vector2(bed.position.x + i * size.x, bed.end.y - size.y)
		c.draw_texture_rect_region(LOADS, Rect2(at, size), src, tint)


static func draw(c: CanvasItem, pos: Vector2, b: Dictionary, opacity: float, zoom := 1) -> void:
	var tint := Color(Color.WHITE, opacity)
	var dst := Rect2(pos - Vector2(32, 54) * zoom, SHEET.get_size() * zoom)
	c.draw_texture_rect(SHEET, dst, false, tint)
	if not b.get("loads") or cart_visible(b):
		return

	var goods := bed_goods(b)
	var count: int = b.loads.size()
	var pile := Rect2(pos + PLATFORM.position * zoom, PLATFORM.size * zoom)
	if count > FRONT_LOADS:
		var back := pile
		back.position.y -= (count - FRONT_LOADS) * 2 * zoom
		draw_cargo(c, goods, back, tint.darkened(0.22))
	draw_cargo(c, goods, pile, tint, count)
