extends RefCounted

const Ground = preload("ground.gd")
const Data = preload("res://sim/data.gd")
const DRAW_CELL := 256
const SHEET := preload("res://art/terrain.png")
const PLANTS := preload("res://art/plants.png")
const ASHLANDS := preload("res://art/ashlands.png")
const ASH_PLANTS := preload("res://art/ash-plants.png")
const COAST := preload("res://art/salt-coast.png")
const WILLOWS := preload("res://art/willows.png")
const WILLOW_FIRST := 64
const WILLOW_COUNT := 6
const FRAMES := {
	"wood": [0, 20], "stone": [21, 25], "berries": [26, 30], "relic": [31, 31],
	"bilberries": [32, 32], "hazel": [33, 33],
	"ashroot": [53, 53], "bloom": [55, 55],
	"planks": [57, 57], "mussels": [59, 59],
}
const ASH_FIRST := 37
const ASH_FRAMES := {"wood": [37, 46], "stone": [47, 52]}
const LOG_FRAME := 20
const BARE := {"berries": 34, "bilberries": 35, "hazel": 36, "ashroot": 54, "bloom": 56,
	"planks": 58, "mussels": 60}
const CELL := Vector2(64, 80)
const PIVOT := Vector2(32, 70)
const SHADOW := Vector2(96, 40)
const FADE_CELL := 64.0


# Only the map and its resource list determine the geometry. Harvests can
# change the sprite and shadow in place while the camera stands still.
class Scenery:
	var node: Dictionary
	var center: Vector2
	var foot: Vector2
	var fade_cell: Vector2i
	var tree: bool
	var sparkles: bool
	var frame: int
	var texture: Texture2D
	var source: Rect2
	var dest: Rect2
	var shadow_source: Rect2
	var shadow_dest: Rect2
	var stocked: bool
	var felled: bool


var _shadows: ImageTexture
var _winter_trees: ImageTexture
var _trees: Texture2D = SHEET
var _grass: ImageTexture
var _ground: ImageTexture
var _motes: PackedVector4Array
var _mote_cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _node_cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _scenery: Array[Scenery] = []
var _by_id: Dictionary[String, Scenery] = {}
var _nearby_scenery: Array[Scenery] = []
var _map: Dictionary
var _ashlands := false
var _resources: Array
var _bounds := Rect2()
var _near_motes := PackedVector4Array()
var water_mask: ImageTexture
var nodes: Array[Dictionary] = []
var visible_scenery: Array[Scenery] = []


static func _cell(frame: int) -> Vector2:
	return Vector2(frame % 8, frame >> 3)


static func _source_cell(frame: int) -> Vector2:
	if frame >= WILLOW_FIRST:
		return _cell(frame - WILLOW_FIRST) * CELL
	if frame >= 57:
		return _cell(frame - 57) * CELL
	if frame >= 53:
		return _cell(frame - 53) * CELL
	return _cell(frame - ASH_FIRST if frame >= ASH_FIRST else frame % 32) * CELL


# Project each silhouette once. Sample destination pixel centers so thin
# branches remain continuous.
static func _shadows_sheet() -> ImageTexture:
	var source := SHEET.get_image()
	var result := Image.create_empty(768, 360, false, Image.FORMAT_RGBA8)
	for frame in WILLOW_FIRST + WILLOW_COUNT:
		if frame == 32:
			source = PLANTS.get_image()
		elif frame == ASH_FIRST:
			source = ASHLANDS.get_image()
		elif frame == 53:
			source = ASH_PLANTS.get_image()
		elif frame == 57:
			source = COAST.get_image()
		elif frame == WILLOW_FIRST:
			source = WILLOWS.get_image()
		var src := Vector2i(_source_cell(frame))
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


static func _snowy_pines() -> ImageTexture:
	# Snow catches on the exposed upper edges and lit needles of the twelve pines.
	var source := SHEET.get_image()
	var trees := Image.create_empty(source.get_width(), 160, false, Image.FORMAT_RGBA8)
	for frame in 12:
		var origin := Vector2i(_source_cell(frame))
		for x in 64:
			var cover := 0
			for y in 80:
				var p := origin + Vector2i(x, y)
				var color := source.get_pixelv(p)
				if not color.a:
					cover = 0
					continue
				if y < 62 and color.g >= color.r:
					var light := color.g + maxf(0, 3 - cover) * 0.075
					if light > 0.27:
						color = Color("e1f4f4") if light > 0.4 else Color("8aacbe")
					elif light > 0.19:
						color = Color("45667d")
				trees.set_pixelv(p, color)
				cover += 1
	return ImageTexture.create_from_image(trees)


static func _coastal_pine(seed_value: int, node: Dictionary) -> int:
	# Shuffle each trio of tiles independently so felling one pine never changes its neighbors.
	var col := floori(node.x / float(Data.TILE))
	var row := floori(node.y / float(Data.TILE))
	var strip := hash(Vector3i(seed_value, floori(col / 3.0), row))
	var direction := 1 if strip & 1 else -1
	return 61 + posmod(strip + direction * col, 3)


static func variant_for(seed_value: int, node: Dictionary, region := "valley") -> Vector3i:
	var random := Data.random_stream(seed_value ^ int(node.x * 5413 + node.y * 95713))
	var frames: Array = FRAMES[node.kind]
	if region == "ashlands" and node.kind in ASH_FRAMES:
		frames = ASH_FRAMES[node.kind]
	elif region == "frostmere" and node.kind == "wood":
		frames = [0, 11]
	elif region == "salt_coast" and node.kind == "wood":
		var pine := _coastal_pine(seed_value, node)
		frames = [pine, pine]
	elif region == "riverlands" and node.kind == "wood":
		frames = [WILLOW_FIRST, WILLOW_FIRST + WILLOW_COUNT - 1]

	var frame: int = frames[0] + floori(random.call() * (frames[1] - frames[0] + 1))
	var x := int(node.x) + floori(random.call() * 9) - 4
	var y := int(node.y) + floori(random.call() * 5) - 2

	# Reserve the log frames for felled trees without reshuffling the rest of the forest.
	if frame == LOG_FRAME:
		frame = floori(random.call() * LOG_FRAME)
	elif frame in [ASH_FIRST, ASH_FIRST + 1]:
		frame = ASH_FIRST + 2 + floori(random.call() * 8)
	return Vector3i(x, y, frame)


static func _add(cells: Dictionary[Vector2i, PackedInt32Array], point: Vector2, i: int) -> void:
	var cell := Vector2i((point / DRAW_CELL).floor())
	if not cells.has(cell):
		cells[cell] = PackedInt32Array()
	cells[cell].append(i)


static func _nearby(cells: Dictionary[Vector2i, PackedInt32Array], area: Rect2) -> PackedInt32Array:
	var first := Vector2i((area.position / DRAW_CELL).floor())
	var last := Vector2i((area.end / DRAW_CELL).floor())
	var indices := PackedInt32Array()
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell := Vector2i(x, y)
			if cells.has(cell):
				indices.append_array(cells[cell])
	# Preserve the painter's order where translucent details overlap.
	indices.sort()
	return indices


func prepare(map: Dictionary, view: Rect2) -> void:
	if not is_same(map, _map) or not is_same(map.nodes, _resources):
		_load_map(map)
		_bounds = Rect2()
	if not _bounds.encloses(view):
		_refresh(view)

	# One cull for the crowns and the shadows that extend to their right.
	var bounds := view.grow_individual(68, 30, 36, 71)
	visible_scenery.clear()
	for sprite in _nearby_scenery:
		if not bounds.has_point(sprite.center):
			continue
		sprite.stocked = sprite.node.amount > 0
		if not sprite.stocked and not Data.node_present(sprite.node):
			continue
		sprite.felled = sprite.tree and sprite.node.has("felledAt")
		visible_scenery.append(sprite)


func _refresh(view: Rect2) -> void:
	# Keep room to pan and include sprites and shadows crossing the view edges.
	_bounds = view.grow(64)
	var area := _bounds.grow(72)
	nodes.clear()
	_nearby_scenery.clear()
	for i in _nearby(_node_cells, area):
		var sprite := _scenery[i]
		if area.has_point(sprite.center):
			nodes.append(sprite.node)
			_nearby_scenery.append(sprite)
	_near_motes.clear()
	for i in _nearby(_mote_cells, area):
		var mote := _motes[i]
		if area.has_point(Vector2(mote.x, mote.y)):
			_near_motes.append(mote)


func _load_map(map: Dictionary) -> void:
	if _ground == null or _map.seed != map.seed or _map.get("biome") != map.get("biome") or _map.tiles != map.tiles:
		var painter := Ground.new()
		painter.paint(map)
		_ground = ImageTexture.create_from_image(painter.image)
		water_mask = ImageTexture.create_from_image(painter.water_mask)
		_motes = painter.motes
		_mote_cells.clear()
		for i in _motes.size():
			var mote := _motes[i]
			_add(_mote_cells, Vector2(mote.x, mote.y), i)
		if _grass == null:
			_grass = ImageTexture.create_from_image(painter.grass_sheet())
			_shadows = _shadows_sheet()
	var replant := is_same(_map, map)
	_map = map
	_ashlands = Data.is_ashlands(map)
	_trees = SHEET
	if Data.is_frostmere(map):
		if not _winter_trees:
			_winter_trees = _snowy_pines()
		_trees = _winter_trees
	_resources = map.nodes
	_scenery.clear()
	var previous := _by_id
	_by_id = {}
	_node_cells.clear()
	for i in _resources.size():
		var node: Dictionary = _resources[i]
		var sprite: Scenery = previous.get(node.id) if replant else null
		if not sprite or not is_same(node, sprite.node):
			sprite = _make_scenery(node)
		_scenery.append(sprite)
		_by_id[node.id] = sprite
		_add(_node_cells, sprite.center, i)


func _make_scenery(node: Dictionary) -> Scenery:
	var v := variant_for(_map.seed, node, _map.get("biome", "valley"))
	var sprite := Scenery.new()
	sprite.node = node
	sprite.center = Vector2(node.x, node.y)
	sprite.foot = Vector2(v.x, v.y)
	sprite.fade_cell = Vector2i((sprite.center / FADE_CELL).floor())
	sprite.tree = node.kind == "wood"
	sprite.sparkles = node.kind in ["bloom", "relic"] or node.kind in Data.SALVAGE
	sprite.frame = v.z
	sprite.texture = _texture(v.z, _trees)
	sprite.source = Rect2(_source_cell(v.z), CELL)
	sprite.dest = Rect2(sprite.foot - PIVOT, CELL)
	sprite.shadow_source = Rect2(_cell(v.z) * SHADOW, SHADOW)
	sprite.shadow_dest = Rect2(sprite.foot - Vector2(32, 12), SHADOW)
	return sprite


static func _texture(frame: int, trees: Texture2D) -> Texture2D:
	if frame >= WILLOW_FIRST:
		return WILLOWS
	if frame >= 57:
		return COAST
	if frame >= 53:
		return ASH_PLANTS
	if frame >= ASH_FIRST:
		return ASHLANDS
	if frame >= 32:
		return PLANTS
	return trees if frame < LOG_FRAME else SHEET


static func _object(canvas: CanvasItem, p: Vector2, frame: int, opacity := 1.0, scale_by := 1, trees: Texture2D = SHEET) -> void:
	var src := Rect2(_source_cell(frame), CELL)
	var texture := _texture(frame, trees)
	canvas.draw_texture_rect_region(texture, Rect2(p - PIVOT * scale_by, CELL * scale_by), src, Color(Color.WHITE, opacity))


static func preview_resource(canvas: CanvasItem, kind: String, foot: Vector2, stocked: bool, scale_by: int) -> void:
	var frame: int = FRAMES[kind][0] if stocked else BARE[kind]
	_object(canvas, foot, frame, 1.0, scale_by)


func _forest(canvas: CanvasItem, view: Rect2, size: Vector2) -> void:
	var coast := Data.is_coast(_map)
	var riverlands := Data.is_riverlands(_map)
	if coast:
		# The northern strip is open water on every coast.
		var left := clampf(view.position.x, 0, size.x - view.size.x)
		for y in range(floori(view.position.y / 144) * 144, ceili(view.end.y), 144):
			var sea := Rect2(left, 12, view.size.x, 144)
			canvas.draw_texture_rect_region(_ground, Rect2(Vector2(view.position.x, y), sea.size), sea)
	else:
		canvas.draw_rect(view, Color("394755") if _ashlands else Color("242825"))
	for y in range(floori(view.position.y / 16) * 16, int(view.end.y) + 62, 16):
		for x in range(floori(view.position.x / 22) * 22, int(view.end.x) + 34, 22):
			if x >= 0 and x < size.x and y >= 0 and y < size.y:
				continue
			var n := absi(hash(Vector2i(x, y))) if _ashlands else absi(x * 13 + y * 31)
			if _ashlands and n % 3:
				continue
			var frame := ASH_FIRST + 2 + n % 8 if _ashlands else n % 11
			if coast or riverlands:
				var col := clampi(floori(x / float(Data.TILE)), 0, _map.cols - 1)
				var row := clampi(floori(y / float(Data.TILE)), 0, _map.rows - 1)
				if _map.tiles[row * _map.cols + col] == "water":
					continue
				frame = WILLOW_FIRST + n % WILLOW_COUNT if riverlands else 61 + n % 3
			_object(canvas, Vector2(x + n % 13, y + n % 7), frame, 1.0, 1, _trees)
	canvas.draw_rect(view, Color("0c11166e") if coast else Color("0c1116ae"))


func _animate(canvas: CanvasItem, view: Rect2, time: float) -> void:
	var bounds := view.grow(32)
	for mote in _near_motes:
		var x := mote.x
		var y := mote.y
		if not bounds.has_point(Vector2(x, y)):
			continue
		match int(mote.z):
			Ground.GLINT:
				var glow := maxf(0, sin(time * 2.4 + mote.w + x * 0.3) * 8 - 7)
				if glow > 0:
					canvas.draw_rect(Rect2(x - 1, y, 3, 1), Color(Color.WHITE, glow))
					canvas.draw_rect(Rect2(x, y - 2, 1, 5), Color(Color.WHITE, glow))
			Ground.SPARK:
				var phase := fposmod(time * 0.52 + mote.w, 1.0)
				var pos := Vector2(x + phase * 7 + sin(time * 5 + x) * 2, y - 27 * phase)
				var tint := Color("ffe291").lerp(Color("ff4e19"), phase)
				canvas.draw_rect(Rect2(pos.round(), Vector2(1, 2)), Color(tint, 1 - phase))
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


func _log_frame(frame: int) -> int:
	return ASH_FIRST + frame % 2 if _ashlands else LOG_FRAME


func draw_ground(canvas: CanvasItem, view: Rect2, time: float, elapsed: float) -> void:
	var size := _ground.get_size()
	if not Rect2(Vector2.ZERO, size).encloses(view):
		_forest(canvas, view, size)
	canvas.draw_texture(_ground, Vector2.ZERO)
	_animate(canvas, view, time)
	for sprite in visible_scenery:
		var src := sprite.shadow_source
		if sprite.felled:
			var fade := smoothstep(0.0, Data.TREE_FALL_TIME, elapsed - sprite.node.felledAt)
			if fade < 1:
				canvas.draw_texture_rect_region(_shadows, sprite.shadow_dest, src, Color(Color.WHITE, 1 - fade))
			src.position = _cell(_log_frame(sprite.frame)) * SHADOW
		elif not sprite.stocked:
			src.position = _cell(BARE[sprite.node.kind]) * SHADOW
		canvas.draw_texture_rect_region(_shadows, sprite.shadow_dest, src)


func node_position(node: Dictionary) -> Vector2:
	return _by_id[node.id].foot


func draw_gulls(canvas: CanvasItem, time: float) -> void:
	for node in nodes:
		if node.kind != "planks":
			continue
		for i in 3:
			var phase: float = time * (0.96 + 0.1 * i) + node.x + i * 2.1
			var offset := Vector2(cos(phase) * (37 + i * 9), sin(phase) * 21 - 56 - i * 7)
			var p := node_position(node) + offset.round()
			var flap := roundf(3 * sin(phase * 9)) if cos(phase) > 0 else 0.0
			var facing := 1 if sin(phase) < 0 else -1
			for side in [-1, 1]:
				var elbow := p + Vector2(4 * side, -2 + flap)
				var tip := elbow + Vector2(4 * side, 1 + flap)
				canvas.draw_line(p, elbow, Color("fff7de"), 2)
				canvas.draw_line(elbow, tip, Color("b1c8cc"), 2)
				canvas.draw_rect(Rect2(tip, Vector2(2, 1)), Color("283346"))
			canvas.draw_rect(Rect2(p + Vector2(-2, 1), Vector2(5, 1)), Color("435162"))
			canvas.draw_rect(Rect2(p + Vector2(-2, -1), Vector2(5, 2)), Color("fff8e4"))
			canvas.draw_rect(Rect2(p + Vector2(3 * facing, 0), Vector2(2, 1)), Color("efab4a"))


func draw_felled(canvas: CanvasItem, sprite: Scenery, origin: Vector2, facing: int, age: float) -> void:
	var foot := sprite.foot
	var landed := age - Data.TREE_FALL_TIME
	if landed >= 0:
		var bounce := roundf(2 * sin(PI * minf(1, landed / 0.17)))
		_object(canvas, foot - Vector2(0, bounce), _log_frame(sprite.frame))
	if landed < 0.22:
		var t := minf(1, age / Data.TREE_FALL_TIME)
		var angle := facing * (0.12 * t + 1.4 * t * t)
		# Keep the roots planted below the axe cut.
		var cut := Vector2(0, 5)
		var pivot := PIVOT - cut
		var texture := sprite.texture
		var src := sprite.source.position
		var tint := Color(Color.WHITE, 1 - smoothstep(0.0, 0.22, landed))
		var roots := Vector2(CELL.x, CELL.y - pivot.y)
		var trunk := Vector2(CELL.x, pivot.y)
		var base := Vector2(0, pivot.y)
		canvas.draw_texture_rect_region(texture, Rect2(foot - PIVOT + base, roots), Rect2(src + base, roots), tint)
		canvas.draw_set_transform(foot - cut - origin, angle)
		canvas.draw_texture_rect_region(texture, Rect2(-pivot, trunk), Rect2(src, trunk), tint)
		canvas.draw_set_transform(-origin)
	if landed > 0 and landed < 0.5:
		var t := landed / 0.5
		var color := Color("e49554") if _ashlands else Color("d7b573")
		for i in 18:
			var x := (i * 13 % 47) + (i % 7 - 2) * 5 * t
			var y := (i % 5 - 2) - (22 + i % 4 * 13) * t * (1 - t)
			canvas.draw_rect(Rect2(foot + Vector2(x * facing, y).round(), Vector2(2, 1 + i % 2)), Color(color, 1 - t))


func draw_bare(canvas: CanvasItem, sprite: Scenery, opacity: float) -> void:
	_object(canvas, sprite.foot, BARE[sprite.node.kind], opacity, 1, _trees)


static func draw_sparkles(canvas: CanvasItem, sprite: Scenery, time: float) -> void:
	var v := sprite.foot
	if sprite.node.kind == "bloom":
		for i in 3:
			var t := fmod(time * 10 + i * 7 + v.x, 21) / 21.0
			var x := roundi(v.x + sin(t * 4 + i * 2) * (3 + 6 * t))
			var y := roundi(v.y - 16 - 21 * t)
			var tint := Color("fff3ac").lerp(Color("ff89a3"), t)
			canvas.draw_rect(Rect2(x, y, 1, 1), Color(tint, sin(PI * t)))
	else:
		for i in 3:
			var t := fmod(time * 9 + i * 7, 21)
			var x := roundi(v.x + sin(t * 0.3 + i) * 9)
			var y := roundi(v.y - 11 - t)
			canvas.draw_rect(Rect2(x, y, 1, 1), Color("f6c26c"))
			if t > 7 and t < 11:
				canvas.draw_rect(Rect2(x - 1, y, 3, 1), Color("fff2c6"))
				canvas.draw_rect(Rect2(x, y - 1, 1, 3), Color("f6c26c"))
