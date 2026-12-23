extends Control

const Controller = preload("res://ui/controller.gd")
const Controls = preload("res://input/controls.gd")
const Rules = preload("res://sim/rules.gd")
const JERSEY = preload("res://art/fonts/jersey10.ttf")
const CINZEL = preload("res://art/fonts/cinzel.ttf")
const HEROES = preload("res://art/heroes.png")
const CANTOR = preload("res://art/cantor.png")
const Sprites = preload("res://world/sprites.gd")
const Terrain = preload("res://world/terrain.gd")
const Carts = preload("res://world/carts.gd")

const INK = Color("141415")
const CREAM = Color("eee5d3")
const GOLD = Color("edbe80")
const MINT = Color("a6cfad")
const MUTED = Color("c1bab0")
const CORAL = Color("ff947b")

const HUD_EDGE_PADDING := 14
const HUD_GAP := 9
const HUD_ICON_SIZE := 9 * 3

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
const ICONS = {
	"strike": [".......dc","......ddc",".....ddc.","....ddc..",".b.ddc...","..cbc....","..accb...",".ba..c...","dc......."],
	"rally": [".d.......",".ccbb....",".cddcbbbc",".cbdcbbca",".cbbbaab.",".caa.bbac",".c.......",".c.......",".b......."],
	"dodge": [".........",".b...c...",".cb..dc..","..cb..dc.","a..cb..dc","..cb..dc.",".cb..dc..",".b...c...","........."],
	"warden": ["....c....",".a..bc.a.",".bc.cd.b.",".cdbdbdc.","..bdddba.","bc.bdbc.c","cdb.d.bdb",".bbcdbba.","....b...."],
	"ember": ["....c....","...cbd...","...bacc..",".b.caacb.","bbbaaaccb","abaacaaba","aabcccbaa",".acdddc..","..bddb..."],
	"cantor": ["....d....","...cdb...","..bcdcb..","..dcbaa..","..dcbaa..",".cddcbba.","bcccccccb","..ba.a...","...cdc..."],
	"cut": [".....abdc","....abdca","..aabdda.","...bdca..",".abddaa..",".bdca..a.","bdcaa.ab.","dc..abb..","c.aba...."],
	"snare": ["..b....cb","..cb..bc.",".bc...c.b","cb.d.bc.c","c..bc..bc","bc...abc.","..bcdcb..",".bd.a.db.","ca..b..ac"],
	"stampede": ["d.......d","cb.c.c.bc","bdbd.dbdb",".bdc.cdb.",".acdddcba","..dacad..","..bcacb..","...cdc...","...aba..."],
	"sear": ["....a..cd","..ba..cdc",".....cdc.","..abddc.a",".abddc..b","abddca.b.","bddca.a..","ddca.....","dca..ba.."],
	"firebreak": ["...ba....","..bda..b.","..aca.bda",".b.a.bdc.","bd..b.ca.","cba..b.dc","acbccbbca",".acdddca.","...aba..."],
	"starfall": [".....c..d","..c....dc","......dc.","..d.bdc..",".bdbdc..c","cdddda.c.",".bdb....a",".cdc..ca.","b.c......"],
	"fork": ["....ccdd.","...cddc..","..cddc...","..dd....b",".cdddddcb","..abdcb..","...dcb.c.","..dc..b..",".d......."],
	"vortex": ["..bcdda..",".dc..bda.","cb.ab..c.","d.bcd..cb","d.cd..b.d","bc...cb.c",".cbddb.b.","..a...dc.","...bddb.."],
	"requiem": ["..d...d..","b..cdc..b","dc..d..cd","bdc.d.cdb",".bdcdcdb.","..cdddc..",".b..d..b.","...cdc...","....c...."],
	"warning": ["....c....","...ccc...","...cdc...","..ccdcc..","..cbdbc..",".cbbabbc.",".cbadabc.","cbbbbbabc","aaaaaaaaa"],
	"heal": ["....a....",".a.bcb.a.","...bdb...",".bbcdcbb.","acdddddca",".bbcdcbb.","...bdb...",".a.bcb.a.","....a...."],
	"hymn": ["....c....",".b.cdc.b.","bc..d..cb",".bc.d.cb.","..bcdcb..","d..bcb..d",".dc.b.cd.","..dc.cd..","...cdc..."],
	"mercy": ["....d....",".cc.d.cc.","cddcdcdcc","cddddddbc","bcdddcccb",".bcddccb.","..bcccb..","...bcb...","....a...."],
	"wood": ["...bbba..","..bccaab.",".bccbaaa.","baaabaab.","bcbbbaa..","badab..b.","badab.bca",".bbb.baba","......bb."],
	"stone": [".........","...ccd...","..ccdda..",".ccddaab.",".cddaabb.","ddaaabbbd","aaabbbdda",".bbbaaaa.","........."],
	"food": [".....bb..","..a.bba..","...a.a...",".bcdddaa.","bcdddddaa","bcdddddaa",".bddddaa.",".bdddaaa.","..aa.aa.."],
	"relic": ["....c....","...cdc...","..cddda..",".cdddaaa.","cdddbaaab",".dddbbaa.","..ddaba..","...dba...","....a...."],
	"berries": ["..bb...b.","...abba..",".bbaaaab.",".dccaadc.",".cccaccc.","..caabc..","...dcc...","...ccc...","....c...."],
	"bilberries": ["...bb..b.",".bb.abba.","..aaaab..",".dc..adc.","dcccaccc.",".ccaaca..","...dcc...","...ccc...","....c...."],
	"hazel": [".bb....b.","..bb.ab..","...aaa...","..ccccc..",".cddcccc.",".cddccca.",".bcccca..","..baaa...","...a....."],
	"ashroot": ["....d....","...dcd...","...dcc...","b..cc...b","ab..c..ba",".aba..ba.",".aababa..","..baab...","....a...."],
	"bloom": ["...cc....","...dc..c.","cc..c.dc.",".dccdcc..","..ccddccc",".cc.b..d.","..b.b..a.","...baba..","....a...."],
	"cart": [".....ddc.","....dd.c.","...bb..c.","..ccccccc","..baaaaab","ccbbcccbb","...ca.ac.","...cacac.","....ccc.."],
	"idle": [".abbbbba.","..c...c..","..cdddc..","...cdc...","....d....","...c.c...","..c.d.c..","..cdddc..",".abbbbba."],
	"working": ["..dddd...","....cddd.",".....abd.","....ba.cd","...ba..cd","..ba....d",".ba.....d","ba.......","a........"],
	"hammer": ["...dd....","..ddcc...",".ddccca..","..ccacca.","...abccdd","..ba.accd",".ba...ac.","ba.......","a........"],
	"beds": [".........","b........","b.cc.....","bcccd...b","bccdddddb","bdddddddb","baaaaaaab","a.......a","........."],
	"sun": ["....d....",".d.....d.","...ddd...","..dcccd..","d.dcccd.d","..dcccd..","...ddd...",".d.....d.","....d...."],
	"moon": ["...ddd...","..dca....",".dca...c.","dcaa.....","dcaa.....","dccaa...a",".dccaaaa.","..dccca..","...ddd..."],
	"fire": ["....d....","....dd...","...add...",".a.addd..",".addddda.","adddcddd.","addccdda.",".ddccda..","..acca..."]
}
const PALETTE = {
	"strike": ["754536","c28b4f","c5d3e2","fff7de"],
	"rally": ["95372a","e96039","ffc562","fff8c4"],
	"dodge": ["326781","5094ac","75d6e5","d5fffa"],
	"warden": ["246452","48a263","94df74","ebffac"],
	"ember": ["df4224","9b271c","ff9923","fff0a1"],
	"cantor": ["364693","4976c6","83c4f6","ecfaff"],
	"cut": ["286444","55b566","b8f582","f2ffe3"],
	"snare": ["5f402a","b48543","97df75","ecffbc"],
	"stampede": ["306149","63c5a0","f7bb64","fff7ce"],
	"sear": ["a42a16","ee4820","ffac42","fff6b8"],
	"firebreak": ["8e3219","d74919","ff8a2c","ffdb66"],
	"starfall": ["ac4226","f55d1d","ffba39","ffffbb"],
	"fork": ["423884","6372e0","a5d9ff","f6fcff"],
	"vortex": ["41438e","7868de","b4acff","f2faff"],
	"requiem": ["59429d","5f83ec","99daff","fff5b4"],
	"warning": ["932f25","ca4634","ff8252","fff2c3"],
	"heal": ["467d64","389671","8dffd1","fffad7"],
	"hymn": ["314572","4d85c1","8edfff","f5faff"],
	"mercy": ["a44a39","cb7136","ffbc59","fff2ad"],
	"wood": ["925638","b47949","e4b477","ffdda3"],
	"stone": ["8c8d8a","555a5c","d7d6c6","aeb6b8"],
	"food": ["8b2f29","a9ae67","ffcc92","da5440"],
	"relic": ["9167a4","754965","edd9ec","c998d7"],
	"berries": ["477141","a4c95c","ed4942","ffb781"],
	"bilberries": ["477141","a4c95c","6385ef","b7ecff"],
	"hazel": ["85502e","a9cc5d","e49a42","ffe3a2"],
	"ashroot": ["615985","aca3dc","ffa340","ffefbd"],
	"bloom": ["65538e","ac94d6","ec3973","ffa7be"],
	"cart": ["77412d","bd773c","ffcf88","87ca74"],
	"idle": ["9d6239","df9e52","a8c9ca","ffe298"],
	"working": ["914e32","e9ae67","65988d","b8e6d3"],
	"hammer": ["895535","edaa54","879aaa","e2eff1"],
	"beds": ["895638","de9e61","f3ebd8","6c9dbc"],
	"moon": ["708391","","e3e7df","b9ced1"],
	"sun": ["a24223","d7853d","fff3b7","e8a34c"],
	"fire": ["e75833","ff9136","fff4a8","ffb035"]
}

var ui: Controller
var time := 0.0
var serif := FontVariation.new()
var icons: Dictionary = {}
var grain: ImageTexture
var layout := Transform2D.IDENTITY


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	serif.base_font = CINZEL
	serif.variation_opentype = {"weight": 700}
	for kind: String in ICONS:
		var image := Image.create_empty(9, 9, false, Image.FORMAT_RGBA8)
		for y in 9:
			for x in 9:
				var p := "abcd".find(ICONS[kind][y][x])
				if p >= 0:
					image.set_pixel(x, y, Color(PALETTE[kind][p]))
		icons[kind] = ImageTexture.create_from_image(image)
	var tile := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = 41
	for i in 3200:
		tile.set_pixel(random.randi() % 96, random.randi() % 96, Color("30190a4d") if i % 2 else Color("fff1cf45"))
	grain = ImageTexture.create_from_image(tile)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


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
		align := HORIZONTAL_ALIGNMENT_LEFT, roman := false, limit := 0.0, outline := 0) -> void:
	var face: Font = serif if roman else JERSEY
	var w := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if limit and w > limit:
		px = floori(px * limit / w)
		w = face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	var baseline := y + (face.get_ascent(px) - face.get_descent(px)) * 0.5 - (2 if roman else 0)
	var pos := Vector2(roundf(x), roundf(baseline))
	if outline:
		draw_string_outline(face, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color(Color("060b13"), color.a))
	draw_string(face, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func width(label: String, px: int) -> float:
	return JERSEY.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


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
	var color := Color("a78155")
	box(x, y, w, 1, color)
	diamond(x, y + 1, 4, color)
	diamond(x + w, y + 1, 4, color)
	diamond(x + w / 2, y + 1, 9, INK)
	diamond(x + w / 2, y + 1, 6, color)


func cut(x: float, y: float, w: float, h: float, color: Color, radius: int) -> void:
	box(x + radius, y, w - radius * 2, h, color)
	box(x, y + radius, radius, h - 2 * radius, color)
	box(x + w - radius, y + radius, radius, h - 2 * radius, color)
	if radius > 3:
		for i: float in [x + 3, x + w - radius]:
			for j: float in [y + 3, y + h - radius]:
				box(i, j, radius - 3, radius - 3, color)


func frame(x: float, y: float, w: float, h: float, active := false, color := INK) -> void:
	var metal := Color("cd9857") if active else Color("75634d")
	cut(x - 2, y - 2, w + 4, h + 7, Color("060505db"), 8)
	cut(x, y, w, h, metal, 7)
	cut(x + 2, y + 2, w - 4, h - 4, Color("080808"), 6)
	cut(x + 4, y + 4, w - 8, h - 8, color, 5)
	var middle := roundf((h - 10) * 0.45)
	gradient(Rect2(x + 5, y + 5, w - 10, middle), Color("bea38124"), Color("bea38100"))
	gradient(Rect2(x + 5, y + 5 + middle, w - 10, h - 10 - middle), Color("00000000"), Color("00000053"))
	draw_texture_rect(grain, Rect2(x + 5, y + 5, w - 10, h - 10), true, Color(1, 1, 1, 0.07))
	box(x + 9, y + 4, w - 18, 1, Color("ffdc9d45"))
	if w >= 200 and h >= 80:
		for dx: int in [-1, 1]:
			for dy: int in [-1, 1]:
				var i := x + 5 if dx > 0 else x + w - 5
				var j := y + 5 if dy > 0 else y + h - 5
				box(i, j, dx * 22, dy, metal)
				box(i, j, dx, dy * 18, metal)
				diamond(i, j, 5, metal)
				diamond(i, j, 3, Color("382c24"))
				diamond(i, j - 1, 2, GOLD)


func portrait(kind: String, destination: Rect2, cropped := false) -> void:
	var sheet: Texture2D = CANTOR if kind == "cantor" else HEROES
	var w := sheet.get_height()
	var source := Rect2(w if kind == "ember" else 0, 0, w, w)
	if cropped:
		source.position.y = w * 0.04
		source.size.y = w * destination.size.y / destination.size.x
	draw_texture_rect_region(sheet, destination, source)


func icon(kind: String, x: float, y: float, scale_by := 3, tint := Color.WHITE) -> void:
	var w := 9 * scale_by
	draw_texture_rect(icons[kind], Rect2(roundf(x - w * 0.5), roundf(y - w * 0.5), w, w), false, tint)


func preview(kind: String, x: float, y: float, crew: String = "", guard: bool = false) -> void:
	if kind in Rules.SALVAGE:
		var stocked: bool = ui.rows[ui.index].target != null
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
		Carts.preview(self, ui.cart.id, Vector2(x, y))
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
			dst = Rect2(x - 96, y - 126, 192, 216)
		elif kind == "hunting_hut":
			dst = Rect2(x - 96, y - 111, 192, 216)
		elif kind == "woodcutter_hut":
			dst.position.y -= 12
		elif kind == "fishery":
			dst = Rect2(x - 96, y - 126, 192, 216)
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
		icon(kind, x, y, 7)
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
	draw_circle(p, 16, INK)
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
	return 30 if key in SHAPE_COLORS else maxf(30, ceilf(width(key, 23) + 16))


func skill_hint(action: String, x: float, y: float) -> void:
	var face: Variant = Controls.SKILL_CHORDS.find_key(action) if ui.pad else null
	if face:
		text(key_name("visitor") + "+", x - 16, y + 1, 23, CREAM, HORIZONTAL_ALIGNMENT_CENTER, false, 0, 3)
		hint(face, "", x + 2, y)
	else:
		hint(action, "", x - key_width(action) / 2, y)


func hint(action: String, label: String, x: float, y: float, click := false) -> float:
	var key := key_name(action)
	var w := key_width(action)
	if key in SHAPE_COLORS:
		button_shape(key, Vector2(x + 15, y))
	elif ui.pad and key in BUTTON_COLORS:
		draw_circle(Vector2(x + 15, y), 15, Color(BUTTON_COLORS[key]))
		text(key, x + 15, y + 1, 26, INK, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		cut(x, y - 14, w, 30, CREAM, 3)
		cut(x + 2, y - 12, w - 4, 25, Color("252321"), 2)
		text(key, x + w / 2, y + 1, 23, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	text(label, x + w + 9, y + 2, 26)
	var end := roundf(x + w + 9 + width(label, 26))
	if click:
		action_target(Rect2(x - 4, y - 19, end - x + 8, 38), "accept" if action == "choose" else action)
	return end


func spell_icon(row: Dictionary, x: int, y: int) -> void:
	var center := Vector2(x, y)
	cut(x - 21, y - 21, 42, 42, GOLD if row.enabled else Color("695e55"), 4)
	cut(x - 19, y - 19, 38, 38, INK, 3)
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


func ribbon(i: int, x: int, y: int, w: int, h: int, px := 32) -> void:
	var row: Dictionary = ui.rows[i]
	var active: bool = ui.index == i
	var color := GOLD if active else (Color("97a5a6") if row.issue else CREAM)
	if active:
		frame(x, y, w, h, true, Color("532820"))
		diamond(x + 20, y + h * 0.5, 7, GOLD)
	else:
		box(x + 6, y + 2, w - 12, h - 3, Color("292727"))
	var middle := y + h * 0.5 + 2
	var available := w - 65
	var left := x + 39
	if row.has("spell"):
		spell_icon(row, x + 60, roundi(middle) - 2)
		left += 56
		available -= 56
	if row.has("value"):
		var tint := GOLD if active else MINT
		if row.has("spell") and not row.enabled:
			tint = MUTED
		text(row.value, x + w - 28, middle, px, tint, HORIZONTAL_ALIGNMENT_RIGHT)
		available -= ceili(width(row.value, px)) + 24
	text(row.name, left, middle, px, color, HORIZONTAL_ALIGNMENT_LEFT, false, available)
	ui.targets.append({"index": i, "rect": Rect2(x, y, w, h)})


func notice(value: String, y: float, color: Color) -> void:
	var w := minf(1180, ceilf(width(value, 27) + 56))
	frame(640 - w / 2, y - 21, w, 44)
	text(value, 640, y + 3, 27, color, HORIZONTAL_ALIGNMENT_CENTER, false, w - 50)
