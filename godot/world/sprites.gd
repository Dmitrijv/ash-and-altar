extends RefCounted

const Fishing = preload("res://world/fishing.gd")
const Fields = preload("res://world/fields.gd")
const Carts = preload("res://world/carts.gd")
const Streets = preload("res://world/streets.gd")
const Tavern = preload("res://world/tavern.gd")
const Rules = preload("res://sim/rules.gd")
const SHEET := preload("res://art/actors.png")
const CANTOR := preload("res://art/cantor-actor.png")
const HERALD := preload("res://art/herald.png")
const PRIEST := preload("res://art/priest.png")
const BARD := preload("res://art/bard.png")
const NOTES := preload("res://art/music-notes.png")
const HUSK := preload("res://art/husk.png")
const DEER := preload("res://art/deer.png")
const GRAZING := preload("res://art/deer-graze.png")
const SHADOW_RADII := {
	"wolf": 10, "deer": 10, "beaver": 10, "brute": 14, "lizard": 14,
	"crab": 14, "seal": 14, "ram": 14, "boar": 22,
}
const HUT_STORES := preload("res://art/hut-stores.svg")
const TIMBER_STACK := preload("res://art/timber-stack.png")
const ACTOR_STRIPS := {
	"cantor": CANTOR, "herald": HERALD, "priest": PRIEST, "bard": BARD, "husk": HUSK,
	"merchant": preload("res://art/merchant.png"),
	"deer": DEER, "boar": Carts.BOAR, "lizard": preload("res://art/ash-lizard.png"),
	"seal": preload("res://art/seal.png"),
	"pheasant": preload("res://art/pheasant.png"),
	"hare": preload("res://art/hare.png"),
	"beaver": preload("res://art/beaver.png"),
	"puffin": preload("res://art/puffin.png"),
	"ram": preload("res://art/ram.png"),
	"crab": preload("res://art/magma-crab.png")
}
const BUILDING_STRIPS := {
	"campfire": preload("res://art/campfire.png"),
	"rune_tower": preload("res://art/rune-tower.png"),
	"mill": preload("res://art/lumber-mill.png"),
	"woodcutter_hut": preload("res://art/woodcutters-hut.png"),
	"quarry": preload("res://art/quarry.png"),
	"fishery": preload("res://art/fishing-hut.png"),
	"hunting_hut": preload("res://art/hunters-hut.png"),
	"boathouse": preload("res://art/boathouse.png"),
	"archery": preload("res://art/archery-range.png"),
	"tavern": preload("res://art/tavern.png"),
	"rye": preload("res://art/rye.png"),
	"cabbage": preload("res://art/cabbage.png"),
	"chapel": preload("res://art/chapel.png"),
	"briar_altar": preload("res://art/briar-altar.png"),
	"cinder_altar": preload("res://art/cinder-altar.png"),
	"hall": preload("res://art/bell-altar.png"),
	"mercy_altar": preload("res://art/mercy-altar.png"),
	"wrath_altar": preload("res://art/wrath-altar.png"),
}
const PERCH := preload("res://art/perch.png")
const CONSTRUCTION := preload("res://art/construction.svg")
const FORTIFICATIONS := preload("res://art/fortifications.svg")
const GATHERING := preload("res://art/gathering.png")
const HARVEST := preload("res://art/harvest.png")
const AXE_REACH := 18
const QUARRY_FACE := preload("res://art/quarry-face.png")
const CELL := Vector2(64, 72)
const PIVOT := Vector2(32, 54)
const ROWS := [
	"warden", "ember", "settler1", "settler2", "settler3", "settler4", "visitor",
	"guard", "archer", "wolf", "wraith", "brute", "wood", "stone", "food", "relic",
	"fire1", "fire2", "fire3", "farm", "house", "barracks", "tower", "grove", "forge", "shrine", "altar",
]

enum { WEST = 1, EAST = 2, NORTH = 4, SOUTH = 8 }
const WALL_ROW := 2
const DECK_ROW := 4
const TOWER_ROW := 6
const SPIRE_FRAME := 5
const LANDING_FRAME := 9
const HORIZONTAL := WEST | EAST
const VERTICAL := NORTH | SOUTH
const DIRECTIONS := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

enum { RAISE, SWING, HIT, WINDUP }
var _flashes := {}
var _atlas: ImageTexture
var _offsets: Dictionary[Texture2D, Vector2] = {}
var _shadows: Dictionary[int, Rect2] = {}


func _init() -> void:
	_flashes[Carts.HAULERS] = _highlight(Carts.HAULERS.get_image())
	_flashes[GATHERING] = _highlight(GATHERING.get_image())
	_flashes[HARVEST] = _highlight(HARVEST.get_image())
	# Keep shadows, hit flashes and bodies in one batch without changing depth order.
	var width := SHEET.get_width()
	var height := int(CELL.y) * (16 + ACTOR_STRIPS.size())
	var atlas := Image.create_empty(width * 2, height + 5, false, Image.FORMAT_RGBA8)
	var y := 0
	for sheet: Texture2D in [SHEET] + ACTOR_STRIPS.values():
		var source := sheet.get_image()
		if sheet == SHEET:
			source = source.get_region(Rect2i(0, 0, width, 16 * int(CELL.y)))
		source.convert(Image.FORMAT_RGBA8)
		var strip := Rect2i(Vector2i.ZERO, source.get_size())
		atlas.blit_rect(source, strip, Vector2i(0, y))
		_flashes[sheet] = _highlight(source)
		atlas.blit_rect(source, strip, Vector2i(width, y))
		_offsets[sheet] = Vector2(0, y)
		_offsets[_flashes[sheet]] = Vector2(width, y)
		y += strip.size.y
	const SHADE := Color("100f12a0")
	var x := 0
	for r: int in [7, 10, 14, 22]:
		atlas.fill_rect(Rect2i(x + 2, y, 2 * r - 2, 1), SHADE)
		atlas.fill_rect(Rect2i(x, y + 1, 2 * r + 3, 3), SHADE)
		atlas.fill_rect(Rect2i(x + 3, y + 4, 2 * r - 3, 1), SHADE)
		_shadows[r] = Rect2(x, y, 2 * r + 3, 5)
		x += 2 * r + 3
	_atlas = ImageTexture.create_from_image(atlas)


static func _highlight(image: Image) -> ImageTexture:
	const HIGHLIGHT := Color("fff6db")
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0:
				# Keep dark outlines intact through repeated hits.
				var flash := 0.72 * smoothstep(0.10, 0.47, pixel.get_luminance())
				image.set_pixel(x, y, Color(pixel.lerp(HIGHLIGHT, flash), pixel.a))
	return ImageTexture.create_from_image(image)


static func _graze(deer: Dictionary) -> int:
	var stopped: float = deer.rest - deer.graze
	var head := minf(stopped, deer.graze)
	if deer.rest < 4.0 or head < 0.8:
		return 0
	if head < 1.4:
		return mini(3, 1 + floori((head - 0.8) * 5))
	if head < 1.65:
		return 4
	# Alternate a long bite and two chews with a quicker nip and a pause.
	const GRAZE = [
		4, 5, 6, 6, 5, 4, 7, 4, 4, 7, 4, 4, 4,
		5, 6, 5, 4, 7, 7, 4, 4, 4, 4, 4,
	]
	return GRAZE[floori((stopped - 1.65) * 6) % GRAZE.size()]


static func actor_frame(actor: Dictionary, time: float) -> int:
	if actor.kind == "crab":
		if not actor.hp and actor.hit <= Rules.HIT_FLASH:
			return 7
		if actor.attack > 0:
			return 6
	if actor.kind == "boar":
		if actor.attack > 0 or actor.stun > 0:
			return 6
		if actor.has("charge"):
			return 2 + floori(actor.charge.left / 8.0) % 4
	if actor.has("fleeing") and actor.hp:
		return 2 + floori(time * 16 + actor.variant) % 4
	if actor.kind != "crab" and actor.kind in Rules.WILDLIFE:
		if not actor.hp:
			if actor.hit > Rules.HIT_FLASH:
				return 0
			return 6 if actor.hit > 0 else 7
		if actor.moving:
			var stride := 2.0 if actor.kind in ["pheasant", "puffin", "hare", "beaver"] else 4.0
			return 2 + posmod(-ceili(Rules.distance(actor, actor.goal) / stride), 4)
		if actor.kind == "deer":
			return _graze(actor)
		return int(fmod(time + actor.variant, 2.4) < 0.3)
	if actor.has("drawTime") and not actor.moving:
		return 6
	if actor.attack > 0:
		if actor.get("role", actor.kind) == "archer":
			return 6 if Rules.attack_duration(actor) - actor.attack < Rules.BOW_DRAW else 7
		return 6 if actor.attack > 0.15 else 7
	var t: float = time + actor.variant * 0.19
	return 2 + floori(t * 10) % 4 if actor.moving else floori(t * 2.5) % 2


static func sheet_region(kind: String, frame: int) -> Rect2:
	var row := 0 if kind in BUILDING_STRIPS or kind in ACTOR_STRIPS else ROWS.find(kind)
	return Rect2(Vector2(frame, row) * CELL, CELL)


static func draw_hearth(canvas: CanvasItem, hearth: Dictionary, dst: Rect2, time: float, opacity := 1.0) -> void:
	var frame := floori(time * 10) % 8
	var src := sheet_region("fire%d" % hearth.level, frame)
	var tint := Color(Color.WHITE, opacity)
	var scale_by := dst.size / CELL
	var lit := hearth.has("research")
	var regions: Array[Rect2] = []
	var source := src
	if hearth.level == 1:
		# Borrow just the two pillars from level two, behind the smaller fire.
		source = sheet_region("fire2", frame)
		var top := 26 if lit else 34
		for x in [11, 45]:
			regions.append(Rect2(x, top, 9, 47 - top))
			regions.append(Rect2(x + 2, 47, 5, 5))
	elif not lit:
		# Keep the sparks between the bowls and the entire hearth below their rims.
		var rim := 34 if hearth.level == 2 else 21
		regions.append(Rect2(20, 0, 25, rim))
		regions.append(Rect2(0, rim, 64, CELL.y - rim))
	for region in regions:
		var rect := Rect2(dst.position + region.position * scale_by, region.size * scale_by)
		canvas.draw_texture_rect_region(SHEET, rect, Rect2(source.position + region.position, region.size), tint)
	if lit or hearth.level == 1:
		canvas.draw_texture_rect_region(SHEET, dst, src, tint)


static func draw_site(canvas: CanvasItem, site: Dictionary, opacity: float) -> void:
	var base := Rules.site_rect(site)
	var row := 0 if base.size.y > Rules.TILE else (2 if site.kind == "mill" else 1)
	var progress: float = 1.0 - site.remaining / Rules.build_seconds(site.kind)
	var frame := floori(progress * 3)
	var src := Rect2(Vector2(frame, row) * CELL, CELL)
	canvas.draw_texture_rect_region(CONSTRUCTION, Rect2(base.get_center() - PIVOT, CELL), src, Color(Color.WHITE, opacity))


static func draw_stores(canvas: CanvasItem, run: Dictionary, hut: Dictionary, dst: Rect2, opacity := 1.0) -> void:
	var waiting := Rules.waiting_loads(run, hut).size()
	if not waiting:
		return
	var fish: bool = hut.kind == "fishery"
	var source := Rect2(16 * (waiting - 1), 0 if fish else 14, 16, 14)
	var offset := Vector2(35, 45 if fish else 43)
	if dst.size.x < 0:
		offset.x = CELL.x - offset.x - source.size.x
	var scale_by := dst.size.y / CELL.y
	var stores := Rect2(dst.position + offset * scale_by, source.size * scale_by)
	canvas.draw_texture_rect_region(HUT_STORES, stores, source, Color(Color.WHITE, opacity))


static func draw_timber(canvas: CanvasItem, dst: Rect2, amount: int, opacity := 1.0) -> void:
	if not amount:
		return
	var frame := mini(amount, Rules.TIMBER_BUNDLE) - 1
	var source := Rect2(frame * 24, 0, 24, 26)
	var scale_by := dst.size.x / CELL.x
	var pile := Rect2(dst.position + Vector2(32, 29) * scale_by, source.size * scale_by)
	canvas.draw_texture_rect_region(TIMBER_STACK, pile, source, Color(Color.WHITE, opacity))


static func _bridge_landings(links: int, banks: int) -> int:
	# Continue straight across a diagonal shore. Turn onto the bank if the span ends beside it.
	if links == 0:
		if (banks & HORIZONTAL) == HORIZONTAL:
			return HORIZONTAL
		if (banks & VERTICAL) == VERTICAL:
			return VERTICAL
		return banks
	if links not in [WEST, EAST, NORTH, SOUTH]:
		return 0
	var axis := HORIZONTAL if links & HORIZONTAL else VERTICAL
	var opposite := banks & axis
	return opposite if opposite else banks


static func structure_region(kind: String, frame: int, row := 0) -> Rect2:
	if Rules.BUILDINGS[kind].cost.has("stone"):
		row += 1
	return Rect2(Vector2(frame, row) * CELL, CELL)


static func joins_walls(kind: String) -> bool:
	return kind in Rules.WALLS or kind in Rules.GATES or kind in Rules.TOWERS or kind == "shrine"


# Towers keep their building IDs. Only the renderer treats them as part of the wall.
static func structure_tiles(run: Dictionary, preview: Dictionary = {}) -> Dictionary:
	var tiles: Dictionary = run.map.structures.duplicate()
	for building: Dictionary in run.buildings:
		if building.kind in Rules.TOWERS or building.kind == "shrine":
			_add_structure(tiles, run.map, building)
	for site: Dictionary in run.sites.values():
		if joins_walls(site.kind) or site.kind in Rules.BRIDGES:
			_add_structure(tiles, run.map, site)
	if preview and joins_walls(preview.kind):
		_add_structure(tiles, run.map, preview)
	return tiles


static func _add_structure(tiles: Dictionary, map: Dictionary, piece: Dictionary) -> void:
	var cell := Rules._index(map, piece.x, piece.y)
	if piece.kind == "shrine":
		# Walls stop one tile farther out around the Night Spire's wide plinth.
		for edge in Rules.neighbors(map, cell):
			tiles[edge] = piece
	else:
		tiles[cell] = piece


static func _spire_walls(canvas: CanvasItem, map: Dictionary, spire: Dictionary, dst: Rect2,
		tiles: Dictionary, tint: Color) -> void:
	for i in DIRECTIONS.size():
		var step: Vector2 = DIRECTIONS[i] * Rules.TILE
		var cell := Rules._index(map, spire.x + 2 * step.x, spire.y + 2 * step.y)
		var other: Variant = tiles.get(cell)
		if not other or (other.kind not in Rules.WALLS and other.kind not in Rules.GATES):
			continue
		var joint := dst
		joint.position += step
		var region := structure_region(other.kind, SPIRE_FRAME + i, TOWER_ROW)
		canvas.draw_texture_rect_region(FORTIFICATIONS, joint, region, tint)


static func draw_tower(canvas: CanvasItem, kind: String, dst: Rect2, time: float, perch: bool, tint := Color.WHITE) -> void:
	if kind == "stone_tower":
		canvas.draw_texture_rect_region(FORTIFICATIONS, dst, structure_region(kind, 0, TOWER_ROW), tint)
	else:
		var frame := floori(time * 5) % 8
		var sheet: Texture2D = BUILDING_STRIPS.get(kind, SHEET)
		canvas.draw_texture_rect_region(sheet, dst, sheet_region(kind, frame), tint)
	if perch:
		canvas.draw_texture_rect(PERCH, dst, false, tint)


static func _gate_vertical(walls: int, towers: int, decks: int) -> bool:
	# A flanking tower must not turn a gate across its wall or bridge.
	if walls:
		return (walls & VERTICAL) != 0 and not (walls & HORIZONTAL)
	if decks:
		return (decks & HORIZONTAL) != 0
	return (towers & VERTICAL) != 0 and not (towers & HORIZONTAL)


static func _connections(map: Dictionary, piece: Dictionary, tiles: Dictionary) -> Dictionary:
	var cell := Rules._index(map, piece.x, piece.y)
	var walls := 0
	var towers := 0
	var gates := 0
	var banks := 0
	var decks := 0
	if cell >= 0:
		for next in Rules.neighbors(map, cell):
			var side := WEST if next < cell else EAST
			if absi(next - cell) > 1:
				side = NORTH if next < cell else SOUTH
			var other: Variant = tiles.get(next)
			if not other:
				if piece.kind in Rules.BRIDGES and Rules.walkable(map.tiles[next]):
					banks |= side
				continue
			if other.kind in Rules.BRIDGES:
				decks |= side
				continue
			if other.kind == "shrine" and piece.kind in Rules.TOWERS:
				continue
			if other.kind in Rules.TOWERS or other.kind == "shrine":
				towers |= side
			else:
				walls |= side
				if other.kind in Rules.GATES:
					gates |= side
	return {"walls": walls, "towers": towers, "gates": gates, "banks": banks, "decks": decks}


static func gate_vertical(map: Dictionary, piece: Dictionary, tiles: Dictionary) -> bool:
	var links := _connections(map, piece, tiles)
	return _gate_vertical(links.walls, links.towers, links.decks)


static func _draw_structure(canvas: CanvasItem, run: Dictionary, piece: Dictionary, dst: Rect2,
		tint: Color, time: float, tiles: Dictionary) -> void:
	var links := _connections(run.map, piece, tiles)
	var walls: int = links.walls
	var towers: int = links.towers
	var gates: int = links.gates
	var banks: int = links.banks
	var decks: int = links.decks

	if piece.kind in Rules.TOWERS:
		var cell := Rules._index(run.map, piece.x, piece.y)
		for side in [WEST, EAST]:
			if (walls | towers) & side:
				var other: Dictionary = tiles[cell - 1 if side == WEST else cell + 1]
				var arm := structure_region(other.kind, side, TOWER_ROW)
				canvas.draw_texture_rect_region(FORTIFICATIONS, dst, arm, tint)
		if (walls or towers) and piece.kind == "tower":
			canvas.draw_texture_rect_region(FORTIFICATIONS, dst, structure_region(piece.kind, 0, TOWER_ROW), tint)
		draw_tower(canvas, piece.kind, dst, time, piece.get("level", 1) == 2, tint)
		return

	if piece.kind in Rules.BRIDGES:
		var landings := gates | _bridge_landings(decks, banks | gates | towers)
		var deck := structure_region(piece.kind, decks | landings, DECK_ROW)
		canvas.draw_texture_rect_region(FORTIFICATIONS, dst, deck, tint)
		for i in DIRECTIONS.size():
			if not (landings & (1 << i)):
				continue
			var bank := dst
			bank.position += DIRECTIONS[i] * (Rules.TILE * 0.5)
			var approach := structure_region(piece.kind, LANDING_FRAME + i)
			canvas.draw_texture_rect_region(FORTIFICATIONS, bank, approach, tint)
		return

	if piece.kind in Rules.GATES:
		var vertical := _gate_vertical(walls, towers, decks)
		if vertical:
			# A bridge already supplies the landing on its side of the gate.
			for i in 2:
				if not (decks & (1 << i)):
					var step := structure_region(piece.kind, LANDING_FRAME + i, TOWER_ROW)
					canvas.draw_texture_rect_region(FORTIFICATIONS, dst, step, tint)
		var open := piece.has("hp") and Rules.nearest(piece, [run.hero] + run.people + run.visitors, 19) != null
		var gate := structure_region(piece.kind, (4 if vertical else 2) + int(open))
		canvas.draw_texture_rect_region(FORTIFICATIONS, dst, gate, tint)
		return

	walls |= towers
	var region: Rect2
	if gates & NORTH and not (walls & HORIZONTAL):
		# The gate already supplies the near post. Start the wall below its lantern.
		region = structure_region(piece.kind, 13 if walls & SOUTH else 14)
	else:
		region = structure_region(piece.kind, walls, WALL_ROW)
	canvas.draw_texture_rect_region(FORTIFICATIONS, dst, region, tint)
	if towers & NORTH:
		# Seat the receding wall against the tower above it, over the first stake or stone.
		var joint := structure_region(piece.kind, NORTH, TOWER_ROW)
		canvas.draw_texture_rect_region(FORTIFICATIONS, dst, joint, tint)


static func building_position(building: Dictionary) -> Vector2:
	if building.kind == "mill":
		return Rules.site_rect(building).get_center()
	var pos := Vector2(roundi(building.x), roundi(building.y))
	# Align the steps with the street. The woodcutter's fence reaches the front of the site.
	match building.kind:
		"archery", "tavern": pos.y += 12
		"chapel": pos.y += 6
		"storage": pos += Streets.DOORSTEP
		"woodcutter_hut": pos.y += 8
	return pos


static func draw_building(canvas: CanvasItem, building: Dictionary, time: float, opacity: float,
		run: Dictionary, tiles: Dictionary = {}) -> void:
	var map: Dictionary = run.map
	var kind: String = building.kind
	if kind == "fishery" and building.get("level", 1) == 2:
		kind = "boathouse"
	var pos := building_position(building)
	if building.get("hit", 0) > 0 and kind != "fire":
		pos.x += roundf(6 * building.hit * sin(building.hit * 55))
	if kind == "farm":
		Fields.draw_plot(canvas, run, building, pos, time, opacity)
		return
	if kind == "windmill":
		Fields.draw_windmill(canvas, run, building, pos, time, opacity)
		return
	if kind == "storage":
		Carts.Storage.draw(canvas, pos, building, opacity)
		return
	if kind in Rules.FORTIFICATIONS or kind in Rules.TOWERS:
		if not tiles:
			tiles = structure_tiles(run)
		var tint := Color("ffac8c") if building.get("hit", 0) > 0 else Color.WHITE
		_draw_structure(canvas, run, building, Rect2(pos - PIVOT, CELL), Color(tint, opacity), time, tiles)
		return
	if kind == "fire":
		draw_hearth(canvas, building, Rect2(pos - PIVOT, CELL), time, opacity)
		return
	var frame := floori(time * (10 if kind in ["forge", "campfire"] else 5)) % 8
	if kind == "house":
		var variant := Streets.cottage(map, building, run.clock)
		var tint := Color(Color.WHITE, opacity)
		var dst := Rect2(pos - PIVOT, CELL)
		canvas.draw_texture_rect_region(Streets.COTTAGES, dst, Rect2(Vector2(variant) * CELL, CELL), tint)
		var smoke := Rect2(sheet_region("house", (frame + variant.x * 3) % 8).position + Vector2(39, 0), Vector2(12, 12))
		var plume := Rect2(dst.position + Streets.SMOKE[variant.x], smoke.size)
		canvas.draw_texture_rect_region(SHEET, plume, smoke, tint)
		return
	if kind == "quarry":
		var spent: bool = building.get("amount", 1) == 0
		if spent:
			frame = 0
		var face := Rules.quarry_face(map, building)
		if face >= 0:
			var rock := Rules.cell_center(map, face)
			var anchor := Vector2(rock.x, rock.y)
			var side := (anchor - pos) / Rules.TILE
			var index := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].find(side)
			if spent:
				index += 4
			var src := Rect2(index * CELL.x, 0, CELL.x, CELL.y)
			canvas.draw_texture_rect_region(QUARRY_FACE, Rect2(anchor - PIVOT, CELL), src, Color(Color.WHITE, opacity))
	var sheet: Texture2D = BUILDING_STRIPS.get(kind, SHEET)
	var dst := Rect2(pos - PIVOT, CELL)
	if kind == "shrine":
		_spire_walls(canvas, map, building, dst, tiles, Color(Color.WHITE, opacity))
	# Keep the rack off the slipway on east-facing banks.
	if building.kind == "fishery":
		var dock := Rules.Fishing.landing(map, building)
		if dock and dock.spot == dock.bank + 1:
			dst.size.x = -CELL.x
	canvas.draw_texture_rect_region(sheet, dst, sheet_region(kind, frame), Color(Color.WHITE, opacity))
	if kind == "woodcutter_hut":
		draw_timber(canvas, dst, building.get("amount", 0), opacity)
	if kind == "tavern" and building.has("id"):
		Tavern.forecourt(canvas, building, pos, time, opacity)
	if building.kind in ["fishery", "hunting_hut"] and building.has("id"):
		draw_stores(canvas, run, building, dst, opacity)
	if kind == "forge" and Rules.magma_forge(map, building):
		Streets.firebox(canvas, pos, time, opacity)
		for i in 6:
			var t := fposmod(time * 0.85 + i / 6.0, 1)
			var spark := Vector2(11 + sin(t * 7 + i) * 3 + 8 * t, -52 - 22 * t)
			var tint := Color("ffe793").lerp(Color("ff601b"), t)
			canvas.draw_rect(Rect2(pos + spark.round(), Vector2(2, 2)), Color(tint, opacity * (1 - t)))
	if building.has("song"):
		var bard := pos + Vector2(-5, 7)
		var stage := Rect2(bard - PIVOT, CELL)
		canvas.draw_texture_rect_region(BARD, stage, sheet_region("bard", 6 + frame % 2), Color(Color.WHITE, opacity))
		_music_notes(canvas, bard, Rules.Tavern.SONG_LENGTH - building.cooldown, opacity)


static func _music_notes(canvas: CanvasItem, pos: Vector2, elapsed: float, opacity: float) -> void:
	for i in 2:
		var phase := elapsed * 0.55 - i * 0.5
		if phase < 0:
			continue
		var t := fposmod(phase, 1.0)
		var alpha := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.72, 1.0, t))
		var drift := Vector2(-12 - 5 * t - 3 * sin(TAU * t) + i * 3, -25 - 38 * t)
		var dst := Rect2(pos + drift.round() - Vector2(6, 6), Vector2(12, 12))
		canvas.draw_texture_rect_region(NOTES, dst, Rect2(i * 12, 0, 12, 12), Color(Color.WHITE, alpha * opacity))


static func _draw_builder(canvas: CanvasItem, pos: Vector2, actor: Dictionary, sheet: Texture2D, row: String) -> void:
	const BUILD_CYCLE = [
		RAISE, RAISE, SWING, HIT, SWING, SWING, HIT, SWING,
		RAISE, WINDUP, WINDUP, RAISE, SWING, HIT, SWING, SWING,
	]
	var beat := floori((actor.work + actor.variant) * 10)
	var pose: int = SWING if actor.moving else BUILD_CYCLE[beat % BUILD_CYCLE.size()]
	var lean: float = -0.16 * actor.facing if pose == WINDUP else 0.0
	var frame := 7 if pose == HIT else 6
	if actor.moving:
		frame = actor_frame(actor, actor.work)
	var dest := Rect2(-PIVOT, CELL)
	canvas.draw_set_transform(pos, lean, Vector2(actor.facing, 1))
	canvas.draw_texture_rect_region(sheet, dest, sheet_region(row, frame))
	if actor.moving:
		dest.position.y += 1 + frame % 2
	var tool := Vector2(3, RAISE if pose == WINDUP else pose)
	canvas.draw_texture_rect_region(CONSTRUCTION, dest, Rect2(tool * CELL, CELL))


static func farmer_pose(worker: Dictionary, crop: String) -> Dictionary:
	var pose := worker.duplicate()
	pose.facing = -1 # Farmers stand on the right edge of their plot.
	var frame := Fields.harvest_frame(worker.work)
	if frame < 0:
		return pose

	var row := Rules.CROPS.find(crop) * 4 + int(worker.variant) % 4
	pose.gathering_sheet = HARVEST
	pose.gathering = Rect2(Vector2(frame, row) * CELL, CELL)
	return pose


static func gathering_facing(run: Dictionary, target: Dictionary, foot: Vector2, reach := AXE_REACH) -> int:
	var facing := 1 if run.hearth.x < target.x else -1
	if not Rules.land(run.map, foot.x - facing * reach, foot.y + 4):
		return -facing
	return facing


static func gathering_pose(run: Dictionary, worker: Dictionary, target: Dictionary, foot: Vector2, blend: float) -> Dictionary:
	const CHOP = [5, 5, 6, 6, 7, 7, 7, 0, 0, 0, 0, 1, 1, 2, 2, 2, 2, 2, 3, 4]
	const OVERHEAD = [5, 5, 6, 6, 7, 7, 7, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 3, 3, 4]
	var timber: bool = target.kind == "wood"
	var reach := AXE_REACH if timber else 21
	var facing := gathering_facing(run, target, foot, reach)
	var stance := foot + Vector2(-reach * facing, 4)
	if not Rules.land(run.map, stance.x, stance.y):
		stance.x = target.x - facing * 11

	var pose := worker.duplicate()
	var pos := stance.lerp(Vector2(worker.x, worker.y), blend)
	pose.x = pos.x
	pose.y = pos.y
	if not worker.work:
		return pose

	pose.facing = facing
	# Finish pulling the axe out of the trunk before raising it overhead.
	var splitting: bool = target.has("felledAt") and run.elapsed - target.felledAt >= 0.35
	var cycle: Array = CHOP if timber and not splitting else OVERHEAD
	var phase := fposmod(Rules.tool_swing(target.kind, worker.work), 1.0)
	var frame: int = cycle[floori(phase * cycle.size())]
	var row := int(worker.variant) % 4 + (0 if timber else 4)
	if splitting:
		row += 8
	if timber:
		pose.chopping = target
		if phase < 0.3:
			pose.chips = phase / 0.3
	pose.gathering_sheet = GATHERING
	pose.gathering = Rect2(Vector2(frame, row) * CELL, CELL)
	return pose


static func pixel_scale(canvas: CanvasItem) -> Vector2:
	return canvas.get_viewport().get_stretch_transform().get_scale() * canvas.get_global_transform().get_scale()


# At fractional zoom a sample can land exactly between texels. Bias by 1/256
# of a display pixel so floating-point error can't flip the nearest neighbor.
static func sampling_offset(pixels: Vector2) -> Vector2:
	return Vector2.ZERO if pixels == pixels.round() else Vector2.ONE / (256.0 * pixels)


# Round the hero and camera on the same display grid, including at negative halves.
static func snap_to_pixel(x: float, y: float, pixels: Vector2) -> Vector2:
	return Vector2(floorf(x * pixels.x + 0.5), floorf(y * pixels.y + 0.5)) / pixels


static func actor_position(canvas: CanvasItem, actor: Dictionary) -> Vector2:
	if actor.kind in Rules.HEROES:
		return snap_to_pixel(actor.x, actor.y, pixel_scale(canvas))
	return Vector2(roundi(actor.x), roundi(actor.y))


static func _confidence_chevron(canvas: CanvasItem, feet: Vector2) -> void:
	const COLORS := [Color("f4f6c6"), Color("a7efd0"), Color("75ccac"), Color("448e83")]
	for border: int in [1, 0]:
		for i in range(-3, 4):
			var step := absi(i)
			var pixel := Rect2(feet.x + 2 * i - 1, feet.y + 4 - step, 2, 2)
			canvas.draw_rect(pixel.grow(border), Color("101520") if border else COLORS[step])


static func bound_bow(canvas: CanvasItem, base: Vector2, scale_by := 1) -> void:
	const CURVE := [0, 1, 2, 3, 3, 4, 4, 5, 5, 5, 5]
	var ink := Color("191522")
	canvas.draw_rect(Rect2(base + Vector2(-1, -22) * scale_by, Vector2(3, 23) * scale_by), ink)
	canvas.draw_rect(Rect2(base + Vector2(0, -21) * scale_by, Vector2(1, 21) * scale_by), Color("dfcda0"))
	for border: int in [1, 0]:
		for i in 22:
			var offset := Vector2(CURVE[mini(i, 21 - i)], i - 21)
			var stave := Rect2(base + offset * scale_by, Vector2(2, 1) * scale_by)
			canvas.draw_rect(stave.grow(border * scale_by), ink if border else Color("de904b"))
	canvas.draw_rect(Rect2(base + Vector2(4, -14) * scale_by, Vector2(4, 7) * scale_by), Color("fff3cf"))
	canvas.draw_rect(Rect2(base + Vector2(4, -11) * scale_by, Vector2(4, 2) * scale_by), Color("b45743"))
	canvas.draw_rect(Rect2(base + Vector2(7, -9) * scale_by, Vector2(2, 5) * scale_by), Color("e6c694"))


func draw_actor(canvas: CanvasItem, actor: Dictionary, origin: Vector2, time: float, run: Dictionary) -> void:
	var kind: String = actor.kind
	if kind == "visitor" and actor.role:
		kind = actor.role
	var row := "settler%d" % (int(actor.variant) % 4 + 1) if kind == "settler" else kind
	var sheet: Texture2D = actor.get("gathering_sheet", ACTOR_STRIPS.get(kind, SHEET))
	if actor.hit > 0 and actor.hit <= Rules.HIT_FLASH:
		sheet = _flashes[sheet]
	elif kind == "deer" and actor.hp and not actor.moving:
		sheet = GRAZING
	var pos := actor_position(canvas, actor)
	pos.y -= Rules.deck_height(run, actor)
	if actor.has("voyage"):
		pos.y += roundf(sin(time * 2.5))
		var idle := 0 if actor.moving else floori(time * 2.5) % 2
		Fishing.rowboat(canvas, run, actor, pos - origin, sheet, sheet_region(row, idle), sheet_region("food", 0))
		canvas.draw_set_transform(-origin)
		return

	var r: int = SHADOW_RADII.get(kind, 7)
	var shadow := _shadows[r]
	canvas.draw_texture_rect_region(_atlas, Rect2(pos - Vector2(r, 2), shadow.size), shadow)
	if kind == "guard" and Rules.boosted_confidence(run, actor):
		_confidence_chevron(canvas, pos)

	var cart := {}
	if actor.get("job") in Rules.Cart.LOADS:
		cart = run.map.carts[actor.job]
	elif actor.has("storage"):
		cart = Rules.Depot.station(run, actor).get("cart", {})
	if cart.has("trail"):
		var step := Carts.stride(actor, run.elapsed)
		var haulers: Texture2D = _flashes[Carts.HAULERS] if actor.hit > 0 else Carts.HAULERS
		Carts.hauler(canvas, pos - origin, actor, cart, step, sheet, sheet_region(row, 2 + step), haulers)
		canvas.draw_set_transform(-origin)
		return

	if run.sites.has(actor.get("job")) and not cart and actor.work > 0:
		_draw_builder(canvas, pos - origin, actor, sheet, row)
		canvas.draw_set_transform(-origin)
		return

	var frame := actor_frame(actor, time)
	if actor.has("brotherId"):
		bound_bow(canvas, pos + Vector2(14, 0))
	if actor.kind == "visitor" and actor.waiting and Tavern.guest(canvas, actor, run, pos - origin, sheet, sheet_region(row, frame)):
		canvas.draw_set_transform(-origin)
		return
	var dest := Rect2(-PIVOT, CELL)
	var facing := -1 if actor.facing < 0 else 1
	if kind == "crab" and actor.hp and actor.life > Rules.Crab.VISIT_TIME - Rules.Crab.EMERGE_TIME:
		var rising: float = (Rules.Crab.VISIT_TIME - actor.life) / Rules.Crab.EMERGE_TIME
		dest.position.y += roundf(20 * (1.0 - rising))
		dest.size.y = -dest.position.y
	var source: Rect2 = actor.gathering if actor.has("gathering") else sheet_region(row, frame)
	source.size = dest.size
	if not actor.carrying and _offsets.has(sheet):
		dest.position += pos
		dest.size.x *= facing
		source.position += _offsets[sheet]
		canvas.draw_texture_rect_region(_atlas, dest, source)
		return
	var carrying_kill: bool = actor.carrying and kind == "archer" and Rules.Hunting.needs_hunter(run.wildlife[actor.job])
	if carrying_kill:
		var prey: String = run.wildlife[actor.job].kind
		var shoulders := Rect2(-PIVOT + Vector2(2, -15 - frame % 2), CELL)
		canvas.draw_set_transform(pos - origin, 0, Vector2(-facing, 1))
		canvas.draw_texture_rect_region(ACTOR_STRIPS[prey], shoulders, sheet_region(prey, 7))
	canvas.draw_set_transform(pos - origin, 0, Vector2(facing, 1))
	canvas.draw_texture_rect_region(sheet, dest, source)
	if actor.has("chips"):
		var t: float = actor.chips
		for i in 3:
			var chip := Vector2(16 + (i * 8 - 7) * t, -10 - (24 + i * 6) * t * (1 - t) + 6 * t)
			canvas.draw_rect(Rect2(chip.round(), Vector2(2, 1)), Color(Color("ffcf83"), 1 - t))
	if actor.carrying and not carrying_kill:
		canvas.draw_texture_rect_region(SHEET, dest, sheet_region(actor.carrying, frame))
	canvas.draw_set_transform(-origin)
