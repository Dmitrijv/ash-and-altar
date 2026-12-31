extends "res://ui/paint.gd"

const Title = preload("res://ui/title.gd")
const Hud = preload("res://ui/hud.gd")
const Feed = preload("res://ui/feed.gd")
const Panels = preload("res://ui/panels.gd")
const Research = preload("res://ui/research.gd")
const WorldMap = preload("res://ui/world_map.gd")

var lettering: Title
var loading := ""
var destination := ""
var feed := Feed.new()
var _game: Dictionary
var _enemies: Array
var _hud := Hud.new()


func _ready() -> void:
	lettering = Title.new(grain)
	add_child(lettering)


func show_loading(row: Dictionary) -> void:
	match row.action:
		"begin":
			loading = "Preparing your journey"
			destination = ui.region
		"retry":
			loading = "Rebuilding the map"
			destination = ui.game.map.get("biome", "valley")
		"depart":
			loading = "Travelling to"
			destination = Rules.destination(ui.game.map)
		"load":
			loading = "Loading journey %d" % row.slot
			var saved: Dictionary = row if row.has("region") else ui.journeys[0]
			destination = Rules.REGIONS.find_key(saved.region)
	ui.targets.clear()
	lettering.visible = false
	texture_filter = TEXTURE_FILTER_LINEAR
	queue_redraw()


func _loading_screen() -> void:
	draw_texture_rect(WorldMap.LANDSCAPE, SCREEN, false)
	box(0, 0, 1280, 720, Color(INK, 0.24))
	var point: Vector2 = WorldMap.POSITIONS[destination]
	var source := Rect2(WorldMap.POSITIONS.keys().find(destination) * 128, 0, 128, 128)
	draw_texture_rect_region(WorldMap.MARKERS, Rect2(point - Vector2(40, 40), Vector2(80, 80)), source, GOLD)
	gradient(Rect2(0, 392, 1280, 240), Color(INK, 0), INK)
	box(0, 632, 1280, 88, INK)
	text(loading + "…", EDGE_PADDING, FOOTER_Y - 92, BODY, GOLD)
	text(Rules.REGIONS[destination], EDGE_PADDING, FOOTER_Y - 48, 48)
	text(WorldMap.FEATURES[destination], EDGE_PADDING, FOOTER_Y, BODY, MUTED)
	icon("fire", RIGHT_EDGE - 24, BOTTOM_EDGE - 24, 48)


func update_view(controller: Controller, elapsed: float, scene: Dictionary) -> void:
	ui = controller
	var dt := elapsed - time
	time = elapsed
	if not is_same(_game, ui.game):
		_game = ui.game
		feed = Feed.new()
		_hud = Hud.new(_game.hero.charge if _game else 0)
	if _game and not ui.panel:
		_enemies = Hud.threats(scene)
		var raid := _enemies.any(func(e: Dictionary): return e.kind not in ["boar", "crab"])
		feed.update(self, dt, raid)
		_hud.update(_game.hero, dt, scene.get("remainder", 0.0))
	lettering.visible = ui.panel == "title"
	if ui.on_research_tab() or ui.panel == "journeys":
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif not ui.game or ui.panel in ["world", "travel"]:
		texture_filter = TEXTURE_FILTER_LINEAR
	else:
		texture_filter = TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	if not ui:
		return
	ui.targets.clear()
	if loading:
		_loading_screen()
		return
	if not ui.game:
		Title.landscape(self)
	match ui.panel:
		"title": Title.title(self)
		"journeys": Title.journeys(self)
		"select": Title.select(self)
		"", "place":
			_hud.draw(self, _enemies, feed)
			scale_around(Vector2.ZERO, 1.0)
			return
		_:
			if ui.on_research_tab():
				Research.draw(self)
			else:
				Panels.draw(self)
	if ui.error_time and (not ui.rows or ui.rows[ui.index].issue != ui.error_text):
		notice(ui.error_text, EDGE_PADDING + 20, CORAL)
