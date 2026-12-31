extends Control

const Controller = preload("res://ui/controller.gd")
const Controls = preload("res://input/controls.gd")
const Rules = preload("res://sim/rules.gd")
const ResearchMap = preload("res://ui/research_map.gd")
const JERSEY = preload("res://art/fonts/jersey10.ttf")
const CINZEL = preload("res://art/fonts/cinzel.ttf")
const HEROES = preload("res://art/heroes.png")
const CANTOR = preload("res://art/cantor.png")
const RESOURCE_SHEET = preload("res://art/resource-icons.png")
const HUD_SHEET = preload("res://art/hud-icons.png")
const WORKFORCE_SHEET = preload("res://art/workforce.png")
const Sprites = preload("res://world/sprites.gd")
const Terrain = preload("res://world/terrain.gd")
const Carts = preload("res://world/carts.gd")

const INK = Color("111518")
const SURFACE = Color("1c2226")
const LINE = Color("394146")
const FOCUS = Color("382e20")
const CREAM = Color("f1eee6")
const GOLD = Color("ffc16c")
const MINT = Color("9cd8ae")
const MUTED = Color("b0b9ba")
const CORAL = Color("ff947b")

const KEYCAP := 20
const SMALL := 22
const BODY := 24
const LABEL := 28
const HEADING := 32

const SCREEN := Rect2(0, 0, 1280, 720)
const EDGE_PADDING := 3
const RIGHT_EDGE := int(SCREEN.size.x) - EDGE_PADDING
const BOTTOM_EDGE := int(SCREEN.size.y) - EDGE_PADDING
const HINT_HEIGHT := 26
const HEADER_Y := EDGE_PADDING + HINT_HEIGHT / 2
const FOOTER_Y := BOTTOM_EDGE - HINT_HEIGHT / 2

const HUD_ICON_SLOT := 27
const HUD_ICON_SIZE := 32
const HUD_ROW_HEIGHT := HUD_ICON_SIZE + 2 * EDGE_PADDING
const HOTBAR_ICON_SIZE := 40

const KEYS = {
	"accept": "E", "back": "Esc", "build": "B", "council": "C", "map": "M",
	"skill_one": "1", "skill_two": "2", "power": "3", "ultimate": "4",
	"pause": "Esc", "move": "WASD", "choose": "Enter", "dodge": "Shift", "speed": "Tab",
	"full": "F", "attack": "J", "rally": "R", "visitor": "V", "dev_console": "F1"
}
const PAD = {
	"accept": "A", "back": "B", "build": "X", "power": "Y", "council": "LB", "map": "RB",
	"pause": "Menu", "move": "LS", "choose": "A", "dodge": "B", "speed": "View", "attack": "RT", "rally": "L3", "visitor": "LT",
	"dev_console": "R3"
}
const SHAPES = {
	"A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "LB": "L1", "RB": "R1",
	"RT": "R2", "LT": "L2", "Menu": "Options", "View": "Share"
}
const BUTTON_COLORS = {"A": "96e8a4", "B": "ff9382", "X": "98caff", "Y": "ffdc7f"}
const SHAPE_COLORS = {"Cross": "96caff", "Circle": "ff897c", "Square": "f992bc", "Triangle": "7cf3d2"}
const SKILL_ICONS = {
	"warden": ["cut", "snare", "warden", "stampede"],
	"ember": ["sear", "firebreak", "ember", "starfall"],
	"cantor": ["fork", "vortex", "cantor", "requiem"]
}
const RESOURCE_ICONS := [
	"wood", "stone", "food", "relic", "cart",
	"berries", "bilberries", "hazel", "ashroot", "bloom"
]
const WORKFORCE_ICONS := ["idle", "working", "beds"]
const HUD_ICONS := [
	"", "", "", "hammer",
	"sun", "moon", "fire", "warning",
	"strike", "heal", "hymn", "mercy"
] + SKILL_ICONS.warden + SKILL_ICONS.ember + SKILL_ICONS.cantor
const ICON_BRIGHTNESS := {"hammer": 1.2, "snare": 1.4}

var ui: Controller
var time := 0.0
var pixel_font: FontFile = JERSEY.duplicate()
var icons: Dictionary = {}
var grain: ImageTexture
var layout := Transform2D.IDENTITY

var _research := _sheet(preload("res://art/research-icons.png"))
var _fishing := _sheet(preload("res://art/fishing-icons.svg"))
var _ashlands := _sheet(preload("res://art/ashlands-icons.svg"))
var _industry := _sheet(preload("res://art/industry-icons.svg"))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pixel_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE

	_register_icons(RESOURCE_SHEET, RESOURCE_ICONS, 5)
	_register_icons(HUD_SHEET, HUD_ICONS, 4)
	_register_icons(WORKFORCE_SHEET, WORKFORCE_ICONS, 3, true)

	var tile := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = 41
	for i in 3200:
		tile.set_pixel(random.randi() % 96, random.randi() % 96, Color("30190a4d") if i % 2 else Color("fff1cf45"))
	grain = ImageTexture.create_from_image(tile)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


static func _sheet(texture: Texture2D, pixel_art := false) -> CanvasTexture:
	var sheet := CanvasTexture.new()
	sheet.diffuse_texture = texture
	sheet.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if texture.has_mipmaps() else TEXTURE_FILTER_LINEAR
	if pixel_art:
		sheet.texture_filter = TEXTURE_FILTER_NEAREST
	return sheet


func _register_icons(texture: Texture2D, kinds: Array, columns: int, pixel_art := false) -> void:
	var sheet := _sheet(texture, pixel_art)
	var cell := Vector2.ONE * (texture.get_width() / columns)
	for i in kinds.size():
		if not kinds[i]:
			continue
		var sprite := AtlasTexture.new()
		sprite.atlas = sheet
		sprite.region = Rect2(Vector2(i % columns, i / columns) * cell, cell)
		icons[kinds[i]] = sprite


func scale_around(pivot: Vector2, factor: float) -> void:
	layout = Transform2D(0.0, Vector2.ONE * factor, 0.0, pivot * (1.0 - factor))
	draw_set_transform_matrix(layout)


func action_target(rect: Rect2, action: String) -> void:
	ui.targets.append({"rect": layout * rect, "action": action})


func box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)).abs(), color)


func gradient(area: Rect2, a: Color, b: Color, horizontal := false) -> void:
	var start := area.position
	var end := area.end
	var points := PackedVector2Array([start, Vector2(end.x, start.y), end, Vector2(start.x, end.y)])
	var colors := PackedColorArray([a, b, b, a] if horizontal else [a, a, b, b])
	draw_polygon(points, colors)


func text(value: String, x: float, y: float, px: int, color := CREAM,
		align := HORIZONTAL_ALIGNMENT_LEFT, limit := 0.0, outline := 0, face: Font = JERSEY) -> void:
	var w := width(value, px, face)
	if limit and w > limit:
		px = floori(px * limit / w)
		w = width(value, px, face)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	var baseline := y + (face.get_ascent(px) - face.get_descent(px)) * 0.5
	var pos := Vector2(roundf(x), roundf(baseline))
	if outline:
		draw_string_outline(face, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color(Color("060b13"), color.a))
	draw_string(face, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func width(label: String, px: int, face: Font = JERSEY) -> float:
	return face.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func paragraph(value: String, x: float, y: float, w: float, px: int, center := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	var line := ""
	for word: String in value.split(" "):
		var next := word if not line else line + " " + word
		if line and width(next, px) > w:
			text(line, x, y, px, CREAM, align)
			y += px + 2
			line = word
		else:
			line = next
	text(line, x, y, px, CREAM, align)


func diamond(x: float, y: float, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(x, y - radius), Vector2(x + radius, y), Vector2(x, y + radius), Vector2(x - radius, y)
	]), color)


func rule(x: float, y: float, w: float) -> void:
	box(x, y, w, 1, LINE)


func frame(x: float, y: float, w: float, h: float, active := false, color := INK) -> void:
	box(x, y, w, h, GOLD if active else LINE)
	box(x + 1, y + 1, w - 2, h - 2, color)


func portrait(kind: String, destination: Rect2, cropped := false) -> void:
	var sheet: Texture2D = CANTOR if kind == "cantor" else HEROES
	var w := sheet.get_height()
	var source := Rect2(w if kind == "ember" else 0, 0, w, w)
	if cropped:
		source.position.y = w * 0.04
		source.size.y = w * destination.size.y / destination.size.x
	draw_texture_rect_region(sheet, destination, source)


func research_icon(id: int, destination: Rect2, tint := Color.WHITE) -> void:
	var node: Dictionary = ResearchMap.NODES[id]
	var sheet := _research
	if node.has("industry"):
		sheet = _industry
	elif node.has("fishing"):
		sheet = _ashlands if Rules.is_ashlands(ui.game.map) else _fishing
	draw_texture_rect_region(sheet, destination, ResearchMap.icon(ui.game.hero.kind, id), tint)


func icon(kind: String, x: float, y: float, pixels := HUD_ICON_SIZE, tint := Color.WHITE) -> void:
	var light: float = ICON_BRIGHTNESS.get(kind, 1.15 if pixels == HOTBAR_ICON_SIZE else 1.0)
	if pixels == HUD_ICON_SIZE and kind in RESOURCE_ICONS:
		light = 1.55 if kind == "cart" else 1.25

	tint *= Color(light, light, light)
	var side := Vector2.ONE * pixels
	draw_texture_rect(icons[kind], Rect2((Vector2(x, y) - side * 0.5).round(), side), false, tint)


func preview(kind: String, x: float, y: float, crew: String = "", guard: bool = false) -> void:
	if kind in Rules.SALVAGE:
		var stocked: bool = ui.resource.amount > 0 if ui.panel == "resource" else ui.rows[ui.index].target != null
		var offset := 42 if kind == "planks" else 24
		Terrain.preview_resource(self, kind, Vector2(x, y + offset), stocked, 2 if kind == "planks" else 4)
		return
	if kind in Rules.PLANTS:
		var ripe: bool = ui.panel != "plant" or ui.plant.amount > 0
		var offset := 52 if kind == "hazel" else 36
		Terrain.preview_resource(self, kind, Vector2(x, y + offset), ripe, 4)
		return
	if kind == "fishery" and ui.panel == "fishery":
		if ui.rows[ui.index].action == "boat":
			var source := Rect2((floori(time * 8) % 8) * 64, 0, 64, 72)
			for layer in 2:
				source.position.y = layer * 72
				draw_texture_rect_region(Sprites.Fishing.BOAT, Rect2(x - 128, y - 204, 256, 288), source)
			return
		if ui.hut.level == 2 or ui.rows[ui.index].action == "upgrade_hut":
			kind = "boathouse"
	if kind == "cart":
		Carts.preview(self, ui.cart.get("id", "empty"), Vector2(x, y))
		return
	if kind == "storage":
		var example := {"loads": [{"kind": "wood", "amount": 1}, {"kind": "stone", "amount": 1}]}
		Carts.Storage.draw(self, Vector2(x, y + 50), ui.depot if ui.depot else example, 1.0, 2)
		return
	if kind == "windmill":
		draw_texture_rect_region(Sprites.Fields.WINDMILL, Rect2(x - 64, y - 64, 128, 144), Rect2(0, 0, 64, 72))
		return
	if kind in Rules.FORTIFICATIONS:
		var frame := 0
		var zoom := 4
		var offset := 34
		if kind in Rules.GATES:
			frame = 2
			zoom = 3
			offset = 44 if ui.panel == "barrier" else 34
		elif kind in Rules.BRIDGES:
			frame = 6
			offset = 0
		var dst := Rect2(Vector2(x, y + offset) - Sprites.PIVOT * zoom, Sprites.CELL * zoom)
		draw_texture_rect_region(Sprites.FORTIFICATIONS, dst, Sprites.structure_region(kind, frame))
		return
	if kind in Sprites.BUILDING_STRIPS and kind not in Rules.TOWERS:
		var frame := floori(time * 5) % 8
		var dst := Rect2(x - 96, y - 120, 192, 216) if kind in Rules.ALTARS else Rect2(x - 64, y - 64, 128, 144)
		if kind == "campfire":
			frame = floori(time * 10) % 8
			dst = Rect2(x - 96, y - 96, 192, 216) if ui.post else Rect2(x - 80, y - 88, 160, 180)
		elif kind in ["hunting_hut", "fishery"]:
			dst = Rect2(x - 96, y - 111, 192, 216)
		elif kind == "woodcutter_hut":
			dst.position.y -= 12
		elif kind in Rules.CROPS:
			dst.position.y = y - 84
		elif kind == "quarry":
			var spent: bool = ui.panel == "quarry" and not ui.quarry.amount
			if spent:
				frame = 0
			dst.position.x += 22
			var face := Rect2(dst.position + Vector2.LEFT * Rules.TILE * 2, dst.size)
			draw_texture_rect_region(Sprites.QUARRY_FACE, face, Rect2(256 if spent else 0, 0, 64, 72))
		elif kind == "boathouse":
			dst.position.x += 22
			var berth := dst.position + (Sprites.PIVOT + Vector2.LEFT * Rules.TILE) * 2
			Sprites.Fishing.slipway(self, berth, Vector2.LEFT, 2)
		draw_texture_rect_region(Sprites.BUILDING_STRIPS[kind], dst, Sprites.sheet_region(kind, frame))
		if kind == "woodcutter_hut":
			Sprites.draw_timber(self, dst, Rules.TIMBER_BUNDLE)
		if ui.panel in ["fishery", "hunting_hut"]:
			Sprites.draw_stores(self, ui.game, ui.hut if ui.panel == "fishery" else ui.post, dst)
		return
	var idle := floori(time * 2.5) % 2
	if kind in ["priest", "bard", "merchant"]:
		var top := y - 168 if kind == "priest" else y - 156
		draw_texture_rect_region(Sprites.ACTOR_STRIPS[kind], Rect2(x - 136, top, 256, 288), Sprites.sheet_region(kind, idle))
		return
	if kind == "fire":
		Sprites.draw_hearth(self, ui.game.hearth, Rect2(x - 64, y + ui.game.hearth.level * 10 - 108, 128, 144), time)
		return
	if kind in Rules.TOWERS:
		var height := 17
		if ui.panel == "tower":
			height = 28 if kind == "rune_tower" else 25
		var dst := Rect2(x - 64, y + (height - 54) * 2, 128, 144)
		var perch: bool = ui.panel == "tower" and (ui.post.level == 2 or ui.rows[ui.index].action == "perch")
		Sprites.draw_tower(self, kind, dst, time, perch)
		for troop: String in [crew, "guard" if guard else ""]:
			if not troop:
				continue
			var offset := Vector2(18, 3) if troop == "guard" else Vector2(0, -Rules.DECK_HEIGHT)
			var sheet: Texture2D = Sprites.ACTOR_STRIPS.get(troop, Sprites.SHEET)
			draw_texture_rect_region(sheet, Rect2(dst.position + offset * 2, dst.size), Sprites.sheet_region(troop, idle))
		return
	if kind in icons:
		icon(kind, x, y, 64)
		return
	var building := kind in Rules.BUILDINGS
	var ratio := 2.0 if building else (3.0 if kind == "brute" else 4.0)
	var height := 12 if building else (15 if kind == "brute" else 9)
	if kind == "grove":
		height = 17
	var fps := 10 if kind == "forge" else 5
	var column := floori(time * fps) % 8 if building else idle
	var dst := Rect2(Vector2(x, y + height * ratio) - Sprites.PIVOT * ratio, Sprites.CELL * ratio)
	var sprite := "settler1" if kind == "settler" else kind
	draw_texture_rect_region(Sprites.SHEET, dst, Sprites.sheet_region(sprite, column))


func key_name(action: String) -> String:
	var key: String = PAD.get(action, action) if ui.pad else KEYS.get(action, action)
	return SHAPES.get(key, key) if ui.pad and ui.options.shapes else key


func button_shape(key: String, p: Vector2) -> void:
	var color := Color(SHAPE_COLORS[key])
	draw_circle(p, HINT_HEIGHT / 2, INK)
	match key:
		"Circle":
			draw_circle(p, 9, color, false, 3, true)
		"Square":
			draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), color, false, 3)
		"Cross":
			draw_line(p - Vector2(7, 7), p + Vector2(7, 7), color, 3, true)
			draw_line(p - Vector2(-7, 7), p + Vector2(-7, 7), color, 3, true)
		"Triangle":
			draw_polyline(PackedVector2Array([
				p + Vector2(0, -9), p + Vector2(-9, 7), p + Vector2(9, 7), p + Vector2(0, -9)
			]), color, 3, true)


func key_width(action: String) -> float:
	var key := key_name(action)
	return HINT_HEIGHT if key in SHAPE_COLORS else maxf(HINT_HEIGHT, ceilf(width(key, KEYCAP) + 12))


func skill_hint(action: String, x: float, y: float) -> void:
	var face: Variant = Controls.SKILL_CHORDS.find_key(action) if ui.pad else null
	if face:
		text(key_name("visitor") + "+", x - 16, y + 1, KEYCAP, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 0, 3)
		hint(face, "", x + 2, y)
	else:
		hint(action, "", x - key_width(action) / 2, y)


func hint_width(action: String, label: String) -> float:
	return key_width(action) + (8 if label else 0) + width(label, BODY)


func right_hint(action: String, label: String, y: float, click := false) -> void:
	hint(action, label, RIGHT_EDGE - hint_width(action, label), y, click)


func hint(action: String, label: String, x: float, y: float, click := false) -> float:
	var key := key_name(action)
	var w := key_width(action)
	var half := HINT_HEIGHT / 2
	if key in SHAPE_COLORS:
		button_shape(key, Vector2(x + half, y))
	elif ui.pad and key in BUTTON_COLORS:
		draw_circle(Vector2(x + half, y), half, Color(BUTTON_COLORS[key]))
		text(key, x + half, y, BODY, INK, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		box(x, y - half, w, HINT_HEIGHT, Color("71797c"))
		box(x + 1, y - half + 1, w - 2, HINT_HEIGHT - 2, SURFACE)
		text(key, x + w / 2, y, KEYCAP, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	text(label, x + w + 8, y, BODY)
	var end := roundf(x + hint_width(action, label))
	if click:
		var target := Rect2(x, y - half, end - x, HINT_HEIGHT).grow_individual(4, 6, 4, 6)
		action_target(target.intersection(SCREEN), "accept" if action == "choose" else action)
	return end


func spell_icon(row: Dictionary, x: int, y: int) -> void:
	var center := Vector2(x, y)
	frame(x - 20, y - 20, 40, 40, row.enabled)
	icon(row.spell, x, y)
	if row.issue:
		box(x - 18, y - 18, 36, 36, Color("13131ab0"))
	if not row.enabled:
		return
	# Two fading sparks trace the four edges, even while the world is paused.
	var corner := [Vector2(-20, -20), Vector2(20, -20), Vector2(20, 20), Vector2(-20, 20)]
	for i in range(10, -1, -1):
		var phase := fposmod(time * 2.5 - i * 0.065, 4)
		var edge := floori(phase)
		var offset: Vector2 = corner[edge].lerp(corner[(edge + 1) % 4], phase - edge).round()
		var strength := 1.0 - i / 11.0
		for p: Vector2 in [center + offset, center - offset]:
			diamond(p.x, p.y, 6, Color("ffac36", strength * 0.28))
			diamond(p.x, p.y, 2 + strength * 2, Color("fff7b2", strength))


func ribbon(i: int, x: int, y: int, w: int, h: int, px := LABEL) -> void:
	var row: Dictionary = ui.rows[i]
	var active: bool = ui.index == i
	var color := GOLD if active else (MUTED if row.issue else CREAM)
	box(x, y, w, h, FOCUS if active else SURFACE)
	if active:
		box(x, y, 4, h, GOLD)
	var middle := y + h * 0.5
	var available := w - 40
	var left := x + 20
	if row.has("spell"):
		spell_icon(row, x + 40, roundi(middle))
		left += 56
		available -= 56
	if row.has("value"):
		var tint := GOLD if active else MINT
		if row.has("spell") and not row.enabled:
			tint = MUTED
		text(row.value, x + w - 20, middle, px, tint, HORIZONTAL_ALIGNMENT_RIGHT)
		available -= ceili(width(row.value, px)) + 24
	text(row.name, left, middle, px, color, HORIZONTAL_ALIGNMENT_LEFT, available)
	ui.targets.append({"index": i, "rect": Rect2(x, y, w, h)})


func notice(value: String, y: float, color: Color) -> void:
	var w := minf(1180, ceilf(width(value, BODY) + 32))
	frame(640 - w / 2, y - 20, w, 40)
	text(value, 640, y, BODY, color, HORIZONTAL_ALIGNMENT_CENTER, w - 32)
