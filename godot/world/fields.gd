extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Streets = preload("res://world/streets.gd")
const FIELDS := preload("res://art/fields.png")
const WINDMILL := preload("res://art/windmill.png")
const WIDTH := 2 * Rules.TILE
const CELL := Vector2(WIDTH, 64)
const PIVOT := Vector2(24, 40)
const RIPE_FRAMES := [4, 5, 4, 6]
const HARVEST_START := Rules.HARVEST_TIME - 3.0
const FIRST_CUT := HARVEST_START + 0.8
enum { WEST = 1, EAST = 2, NORTH = 4, SOUTH = 8 }


static func links(run: Dictionary, plot: Dictionary) -> int:
	var mask := 0
	for other: Dictionary in run.buildings:
		var side := 0
		if other.y == plot.y and absf(other.x - plot.x) == WIDTH:
			side = WEST if other.x < plot.x else EAST
		elif other.x == plot.x and absf(other.y - plot.y) == WIDTH:
			side = NORTH if other.y < plot.y else SOUTH
		if not side:
			continue
		if other.kind == "farm" or (other.kind == "windmill" and plot in Rules.windmill_pairs(run, other, false)):
			mask |= side
	return mask


static func crop_frame(run: Dictionary, plot: Dictionary, time: float) -> int:
	if not plot.has("id"):
		return 4 # Show a ripe field while placing it.
	var farmer: Variant = Rules.worker(run, plot)
	var work: float = farmer.work if farmer else 0.0
	var growth := work / Rules.HARVEST_TIME
	if growth < 0.1:
		return 0
	if growth < 0.35:
		return 1
	if growth < 0.75:
		return 2 + floori(time * 2) % 2
	if work >= FIRST_CUT:
		return 7
	return RIPE_FRAMES[floori(time * 1.5) % RIPE_FRAMES.size()]


static func harvest_frame(work: float) -> int:
	# Two strokes per harvest. The first lift clears the plants next to the worker.
	const PICK := [0, 0, 1, 2, 2, 3, 4, 4, 5, 6, 6, 7, 7, 7, 6]
	var progress := work - HARVEST_START
	return PICK[floori(progress * 10) % PICK.size()] if progress >= 0 else -1


static func _prop(plot: Dictionary) -> int:
	return (floori(plot.x / WIDTH) + 2 * floori(plot.y / WIDTH)) % 3


static func draw_plot(canvas: CanvasItem, run: Dictionary, plot: Dictionary, pos: Vector2,
		time: float, opacity: float) -> void:
	var mask := links(run, plot)
	var prop := _prop(plot)
	var crop := Rules.CROPS.find(plot.get("crop", "wheat"))
	var frame := crop_frame(run, plot, time + prop * 0.25)
	var dst := Rect2(pos - PIVOT, CELL)
	var tint := Color(Color.WHITE, opacity)
	canvas.draw_texture_rect_region(FIELDS, dst, Rect2(Vector2(mask % 8, mask >> 3) * CELL, CELL), tint)
	canvas.draw_texture_rect_region(FIELDS, dst, Rect2(Vector2(frame, 2 + crop) * CELL, CELL), tint)
	canvas.draw_texture_rect_region(FIELDS, dst, Rect2(Vector2(prop, 5) * CELL, CELL), tint)


static func _wheat(canvas: CanvasItem, frame: int, pos: Vector2, area: Rect2, tint: Color) -> void:
	var src := Rect2(Vector2(frame * WIDTH + 8, 2 * CELL.y + 56 - area.size.y), area.size)
	canvas.draw_texture_rect_region(FIELDS, Rect2(pos + area.position, area.size), src, tint)


static func draw_windmill(canvas: CanvasItem, run: Dictionary, mill: Dictionary, pos: Vector2,
		time: float, opacity: float) -> void:
	var pairs := Rules.windmill_pairs(run, mill, false)
	var tint := Color(Color.WHITE, opacity)
	if pairs:
		var mask := 0
		for plot in pairs:
			mask |= (WEST | EAST) if plot.y == mill.y else (NORTH | SOUTH)
		var soil := Rect2(Vector2(mask % 8, mask >> 3) * CELL, CELL)
		canvas.draw_texture_rect_region(FIELDS, Rect2(pos - PIVOT, CELL), soil, tint)
		var path := Rect2(6 * Streets.DECAL.x + 24, int(Rules.is_ashlands(run.map)) * Streets.DECAL.y + 32, 48, 32)
		canvas.draw_texture_rect_region(Streets.SURFACES, Rect2(pos + Vector2(-24, -4), path.size), path, tint)
		for plot in pairs:
			var crop := crop_frame(run, plot, time + _prop(plot) * 0.25)
			if plot.y == mill.y:
				var x := -28 if plot.x < mill.x else 4
				_wheat(canvas, crop, pos, Rect2(x, -24, 24, 42), tint)
			elif plot.y < mill.y:
				_wheat(canvas, crop, pos, Rect2(-16, -32, 32, 30), tint)
			else:
				_wheat(canvas, crop, pos, Rect2(-19, 2, 15, 23), tint)
				_wheat(canvas, crop, pos, Rect2(4, 2, 15, 23), tint)
	var frame := floori(run.elapsed * 16) % 24 if Rules.windmill_active(run, mill) else 0
	var dst := Rect2(pos - Vector2(32, 54), Vector2(64, 72))
	var src := Rect2(Vector2(frame % 8, frame >> 3) * dst.size, dst.size)
	canvas.draw_texture_rect_region(WINDMILL, dst, src, tint)
