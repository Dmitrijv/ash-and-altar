extends RefCounted

const Rules = preload("res://sim/rules.gd")
const FIELDS := preload("res://art/fields.png")
const WINDMILL := preload("res://art/windmill.png")
const WIDTH := 2 * Rules.TILE
const CELL := Vector2(WIDTH, 64)
const PIVOT := Vector2(24, 40)
enum { WEST = 1, EAST = 2, NORTH = 4, SOUTH = 8 }


static func links(run: Dictionary, plot: Dictionary) -> int:
	var mask := 0
	for other: Dictionary in run.buildings:
		if other.kind != "farm":
			continue
		if other.y == plot.y and absf(other.x - plot.x) == WIDTH:
			mask |= WEST if other.x < plot.x else EAST
		elif other.x == plot.x and absf(other.y - plot.y) == WIDTH:
			mask |= NORTH if other.y < plot.y else SOUTH
	return mask


static func crop_frame(run: Dictionary, plot: Dictionary, time: float) -> int:
	if not plot.has("id"):
		return 4 # Show a ripe field while placing it.
	var farmer: Variant = Rules.worker(run, plot)
	var growth: float = farmer.work / Rules.HARVEST_TIME if farmer else 0.0
	if growth < 0.1:
		return 0
	if growth < 0.35:
		return 1
	if growth < 0.75:
		return 2 + floori(time * 2) % 2
	return 4 + floori(time * 4) % 4


static func draw_plot(canvas: CanvasItem, run: Dictionary, plot: Dictionary, pos: Vector2,
		time: float, opacity: float) -> void:
	var mask := links(run, plot)
	var prop := (floori(plot.x / WIDTH) + 2 * floori(plot.y / WIDTH)) % 3
	var crop := Rules.CROPS.find(plot.get("crop", "wheat"))
	var frame := crop_frame(run, plot, time + prop * 0.25)
	var dst := Rect2(pos - PIVOT, CELL)
	var tint := Color(Color.WHITE, opacity)
	canvas.draw_texture_rect_region(FIELDS, dst, Rect2(Vector2(mask % 8, mask >> 3) * CELL, CELL), tint)
	canvas.draw_texture_rect_region(FIELDS, dst, Rect2(Vector2(frame, 2 + crop) * CELL, CELL), tint)
	canvas.draw_texture_rect_region(FIELDS, dst, Rect2(Vector2(prop, 5) * CELL, CELL), tint)


static func draw_windmill(canvas: CanvasItem, pos: Vector2, time: float, opacity: float, active: bool) -> void:
	var frame := floori(time * 16) % 24 if active else 0
	var dst := Rect2(pos - Vector2(32, 54), Vector2(64, 72))
	var src := Rect2(Vector2(frame % 8, frame >> 3) * dst.size, dst.size)
	canvas.draw_texture_rect_region(WINDMILL, dst, src, Color(Color.WHITE, opacity))
