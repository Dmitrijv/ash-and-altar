extends RefCounted

const Tavern = preload("res://sim/tavern.gd")
const PROPS = preload("res://art/tavern-props.png")
const CELL := Vector2(64, 72)
const PIVOT := Vector2(32, 54)


static func _prop(canvas: CanvasItem, frame: int, pos: Vector2, opacity := 1.0, width := 1.0) -> void:
	var scale := Vector2(width, 1)
	var dst := Rect2(pos - PIVOT * scale, CELL * scale)
	canvas.draw_texture_rect_region(PROPS, dst, Rect2(frame * CELL.x, 0, CELL.x, CELL.y), Color(Color.WHITE, opacity))


static func forecourt(canvas: CanvasItem, inn: Dictionary, pos: Vector2, time: float, opacity: float) -> void:
	# After a costly brawl the Tavern uses its cooldown to mend the bench.
	var bench := 0
	if not inn.has("song") and inn.cooldown > 0:
		bench = mini(3, 1 + floori((Tavern.BENCH_REPAIR - inn.cooldown) * 7))
	_prop(canvas, bench, pos + Vector2(17, 4), opacity)
	if inn.brew == "beer":
		var keg := pos + Vector2(-18, 8)
		_prop(canvas, 4, keg, opacity)
		for i in 3:
			var t := fposmod(time + i / 3.0, 1)
			var froth := keg + Vector2(-4 + 4 * i, -19 - roundf(8 * t))
			canvas.draw_rect(Rect2(froth, Vector2(2, 2)), Color(Color("fff0b2"), opacity * (1 - t)))


static func guest(canvas: CanvasItem, visitor: Dictionary, run: Dictionary, pos: Vector2,
		sheet: Texture2D, src: Rect2) -> bool:
	var inn := Tavern.find(run)
	if not inn or (visitor.role != "merchant" and not inn.has("song")):
		return false
	var facing := 1 if visitor.x < inn.x else -1
	canvas.draw_set_transform(pos, 0, Vector2(facing, 1))
	if visitor.role == "merchant":
		var opened: float = 1.0 - visitor.cooldown / Tavern.UNFOLD
		var width := roundf(32 * smoothstep(0.0, 0.8, opened)) / 32
		if width > 0:
			_prop(canvas, 6, Vector2.ZERO, 1, width)
		canvas.draw_texture_rect_region(sheet, Rect2(-PIVOT, CELL), src)
		if opened > 0.6:
			_prop(canvas, 7, Vector2(0, roundf(7 * (1 - opened))), smoothstep(0.6, 1, opened))
		return true
	canvas.draw_texture_rect_region(sheet, Rect2(-PIVOT, CELL), src)
	var beat := fposmod(Tavern.SONG_LENGTH - inn.cooldown - visitor.variant * 0.15, 3.6)
	var lift := smoothstep(0.15, 0.75, beat) * (1.0 - smoothstep(1.7, 2.3, beat))
	var height := 9 if not visitor.role else 12
	var hand := Vector2(8, -height - roundf(7 * lift))
	var elbow := Vector2(5, -height - roundf(2 * lift))
	for edge: int in [1, 0]:
		for i in 5:
			var point := elbow.lerp(hand, i * 0.25).round()
			var sleeve := Color("995136") if i < 3 else Color("efab60")
			canvas.draw_rect(Rect2(point, Vector2(3, 3)).grow(edge), Color("21141d") if edge else sleeve)
	_prop(canvas, 5, hand + Vector2(3, 2))
	return true
