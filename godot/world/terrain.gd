extends RefCounted

const Ground = preload("ground.gd")
const Data = preload("res://sim/data.gd")
const SHEET := preload("res://art/terrain.png")
const BELL := preload("res://art/bell.png")
const CART := preload("res://art/cart.png")
const PLANTS := preload("res://art/plants.png")
const FRAMES := {
	"wood": [0, 20], "stone": [21, 25], "berries": [26, 30], "relic": [31, 31],
	"bilberries": [32, 32], "hazel": [33, 33],
}
const BARE := {"berries": 34, "bilberries": 35, "hazel": 36}
const CELL := Vector2(64, 80)
const PIVOT := Vector2(32, 70)
const SHADOW := Vector2(96, 40)

var _shadows: ImageTexture
var _grass: ImageTexture
var _ground: ImageTexture
var _motes: PackedVector4Array
var _variants: Dictionary
var _map: Dictionary
var _resources: Array
var _bounds := Rect2()
var _near_motes := PackedVector4Array()
var water_mask: ImageTexture
var nodes: Array[Dictionary] = []


static func _cell(frame: int) -> Vector2:
	return Vector2(frame % 8, frame >> 3)


# Project each silhouette once. Sample destination pixel centers so thin
# branches remain continuous.
static func _shadows_sheet() -> ImageTexture:
	var source := SHEET.get_image()
	var result := Image.create_empty(768, 200, false, Image.FORMAT_RGBA8)
	for frame in 37:
		if frame == 32:
			source = PLANTS.get_image()
		var src := Vector2i(_cell(frame % 32) * CELL)
		var dest := Vector2i(_cell(frame) * SHADOW)
		for y in range(9, 34):
			var dy := -(y + 0.5 - 12) / 0.32
			var sy := floori(PIVOT.y + dy)
			for x in 96:
				var sx := floori(x + 0.5 + 0.46 * dy)
				if sx < 0 or sx >= CELL.x:
					continue
				var a := source.get_pixel(src.x + sx, src.y + sy).a
				result.set_pixel(dest.x + x, dest.y + y, Color(Color("13191e"), a * 0.388))
		_shadow_oval(result, dest + Vector2i(34, 13), 14, 6, Color("14181b42"))
		_shadow_oval(result, dest + Vector2i(32, 12), 9, 4, Color("16181a62"))
	return ImageTexture.create_from_image(result)


static func _shadow_oval(image: Image, center: Vector2i, rx: int, ry: int, color: Color) -> void:
	for y in range(-ry, ry + 1):
		var span := roundi(rx * sqrt(1 - (y / (ry + 0.4)) ** 2))
		for x in range(-span, span + 1):
			var p := center + Vector2i(x, y)
			image.set_pixelv(p, image.get_pixelv(p).blend(color))


static func variant_for(seed_value: int, node: Dictionary) -> Vector3i:
	var random := Data.random_stream(seed_value ^ int(node.x * 5413 + node.y * 95713))
	var frames: Array = FRAMES[node.kind]
	var frame: int = frames[0] + floori(random.call() * (frames[1] - frames[0] + 1))
	var x := int(node.x) + floori(random.call() * 9) - 4
	var y := int(node.y) + floori(random.call() * 5) - 2
	return Vector3i(x, y, frame)


func prepare(map: Dictionary, view: Rect2) -> void:
	if not is_same(map, _map) or not is_same(map.nodes, _resources):
		_load_map(map)
	elif _bounds.encloses(view):
		return

	# Keep room to pan and include sprites and shadows crossing the view edges.
	_bounds = view.grow(64)
	var area := _bounds.grow(72)
	nodes.clear()
	for node in map.nodes:
		if area.has_point(Vector2(node.x, node.y)):
			nodes.append(node)
	_near_motes.clear()
	for mote in _motes:
		if area.has_point(Vector2(mote.x, mote.y)):
			_near_motes.append(mote)


func _load_map(map: Dictionary) -> void:
	if _ground == null or _map.seed != map.seed or _map.tiles != map.tiles:
		var painter := Ground.new()
		painter.paint(map)
		_ground = ImageTexture.create_from_image(painter.image)
		water_mask = ImageTexture.create_from_image(painter.water_mask)
		_motes = painter.motes
		if _grass == null:
			_grass = ImageTexture.create_from_image(painter.grass_sheet())
			_shadows = _shadows_sheet()
	_map = map
	_resources = map.nodes
	_variants = {}
	for node in map.nodes:
		_variants[node.id] = variant_for(map.seed, node)


static func _object(canvas: CanvasItem, p: Vector2, frame: int, opacity := 1.0, scale_by := 1) -> void:
	var src := Rect2(_cell(frame % 32) * CELL, CELL)
	var texture := SHEET if frame < 32 else PLANTS
	canvas.draw_texture_rect_region(texture, Rect2(p - PIVOT * scale_by, CELL * scale_by), src, Color(Color.WHITE, opacity))


static func preview_plant(canvas: CanvasItem, kind: String, foot: Vector2, ripe: bool, scale_by: int) -> void:
	var frame: int = FRAMES[kind][0] if ripe else BARE[kind]
	_object(canvas, foot, frame, 1.0, scale_by)


static func _forest(canvas: CanvasItem, view: Rect2, size: Vector2) -> void:
	canvas.draw_rect(view, Color("242825"))
	for y in range(floori(view.position.y / 16) * 16, int(view.end.y) + 62, 16):
		for x in range(floori(view.position.x / 22) * 22, int(view.end.x) + 34, 22):
			if x >= 0 and x < size.x and y >= 0 and y < size.y:
				continue
			var n := absi(x * 13 + y * 31)
			_object(canvas, Vector2(x + n % 13, y + n % 7), n % 11)
	canvas.draw_rect(view, Color("0c1116ae"))


func _animate(canvas: CanvasItem, view: Rect2, time: float) -> void:
	var bounds := view.grow(32)
	for mote in _near_motes:
		var x := mote.x
		var y := mote.y
		if not bounds.has_point(Vector2(x, y)):
			continue
		match int(mote.z):
			Ground.WAVE:
				var length := roundi(5 * sin(time * 2 + mote.w))
				if length > 0:
					canvas.draw_rect(Rect2(x, y, length, 1), Color("91a59d"))
				if length == 5:
					canvas.draw_rect(Rect2(x + 1, y, 2, 1), Color("c8caba"))
			Ground.TUFT:
				var row := 5 if sin(time * 2 - x / 34 - y / 62) > 0.3 else 0
				canvas.draw_texture_rect_region(_grass, Rect2(x - 1, y - 4, 8, 5), Rect2(mote.w * 8, row, 8, 5))
			Ground.LEAF:
				var t := time + mote.w
				var bx := roundi(x + sin(t * 0.84) * 18 + cos(t * 2.5) * 5)
				var by := roundi(y - 7 + sin(t * 1.7) * 5)
				canvas.draw_rect(Rect2(bx, by + 7, 3, 1), Color("241f1a61"))
				canvas.draw_rect(Rect2(bx, by, 2 + roundi(sin(t * 8)), 1), Color("b57b42"))
				canvas.draw_rect(Rect2(bx, by + 1, 2, 1), Color("7d4827"))


func draw_ground(canvas: CanvasItem, view: Rect2, time: float) -> void:
	var size := _ground.get_size()
	if not Rect2(Vector2.ZERO, size).encloses(view):
		_forest(canvas, view, size)
	canvas.draw_texture(_ground, Vector2.ZERO)
	_animate(canvas, view, time)
	for node in nodes:
		if not Data.node_present(node) or node.x < view.position.x - 68 or node.x > view.end.x + 36:
			continue
		if node.y < view.position.y - 30 or node.y > view.end.y + 14:
			continue
		var v: Vector3i = _variants[node.id]
		var frame: int = v.z if node.amount else BARE[node.kind]
		var src := Rect2(_cell(frame) * SHADOW, SHADOW)
		var dest := Rect2(Vector2(v.x - 32, v.y - 12), SHADOW)
		canvas.draw_texture_rect_region(_shadows, dest, src)


func draw_node(canvas: CanvasItem, node: Dictionary, time: float, opacity: float) -> void:
	var v: Vector3i = _variants[node.id]
	_object(canvas, Vector2(v.x, v.y), v.z if node.amount else BARE[node.kind], opacity)
	if node.kind == "relic":
		for i in 3:
			var t := fmod(time * 9 + i * 7, 21)
			var x := roundi(v.x + sin(t * 0.3 + i) * 9)
			var y := roundi(v.y - 11 - t)
			canvas.draw_rect(Rect2(x, y, 1, 1), Color("f6c26c"))
			if t > 7 and t < 11:
				canvas.draw_rect(Rect2(x - 1, y, 3, 1), Color("fff2c6"))
				canvas.draw_rect(Rect2(x, y - 1, 1, 3), Color("f6c26c"))


static func draw_cart(canvas: CanvasItem, cart: Dictionary, time: float, opacity: float) -> void:
	var foot := Vector2(cart.x, cart.y)
	var frame := Vector2.ZERO if cart.amount else Vector2(CELL.x, 0)
	canvas.draw_texture_rect_region(CART, Rect2(foot - PIVOT, CELL), Rect2(frame, CELL), Color(Color.WHITE, opacity))
	if cart.amount:
		var glint := Color("f5ffc2", opacity * (0.5 + 0.5 * sin(time * 4)))
		var point := foot + Vector2(-1, -30)
		canvas.draw_rect(Rect2(point - Vector2(2, 0), Vector2(5, 1)), glint)
		canvas.draw_rect(Rect2(point - Vector2(0, 2), Vector2(1, 5)), glint)


static func draw_bell(canvas: CanvasItem, bell: Dictionary, time: float, opacity: float) -> void:
	var foot := Vector2(bell.x, bell.y)
	var tint := Color("958b88") if bell.status == "spent" else Color.WHITE
	canvas.draw_texture(BELL, foot - PIVOT, Color(tint, opacity))
	if bell.status == "spent":
		return
	var armed: bool = bell.status == "armed"
	for i in (7 if armed else 3):
		var phase := fmod(time * 0.47 + i * 0.39, 1.0)
		var offset := Vector2(sin(phase * TAU + i * 2.4) * 11, -4 - phase * 39)
		var glow := Color("85dfec", sin(phase * PI) * opacity)
		canvas.draw_rect(Rect2(foot + offset.round(), Vector2.ONE * (2 if armed else 1)), glow)
