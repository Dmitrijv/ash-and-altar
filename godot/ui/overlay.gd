extends "res://ui/paint.gd"

const Title = preload("res://ui/title.gd")
const Hud = preload("res://ui/hud.gd")
const Feed = preload("res://ui/feed.gd")
const Panels = preload("res://ui/panels.gd")
const Research = preload("res://ui/research.gd")

var lettering: Title
var feed := Feed.new()
var _game: Dictionary
var _enemies: Array
var _cooldown := Vector4.ZERO
var _ready_flash := Vector4.ZERO


func _ready() -> void:
	lettering = Title.new(grain)
	add_child(lettering)


func update_view(controller: Controller, elapsed: float, scene: Dictionary) -> void:
	ui = controller
	var dt := elapsed - time
	time = elapsed
	if not is_same(_game, ui.game):
		_game = ui.game
		feed = Feed.new()
		_cooldown = Vector4.ZERO
		_ready_flash = Vector4.ZERO
	if _game and not ui.panel:
		_enemies = Hud.threats(scene)
		var raid := _enemies.any(func(e: Dictionary): return e.kind not in ["boar", "crab"])
		feed.update(self, dt, raid)
		var h: Dictionary = _game.hero
		var cooldown := Vector4(h.dodge, h.skillOne, h.skillTwo, h.power)
		for i in 4:
			_ready_flash[i] = 1.0 if _cooldown[i] > 0 and not cooldown[i] else maxf(0, _ready_flash[i] - dt * 4)
		_cooldown = cooldown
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
	if not ui.game:
		Title.landscape(self)
	match ui.panel:
		"title": Title.title(self)
		"journeys": Title.journeys(self)
		"select": Title.select(self)
		"", "place":
			Hud.draw(self, _enemies, _ready_flash, feed)
			scale_around(Vector2.ZERO, 1.0)
			return
		_:
			if ui.on_research_tab():
				Research.draw(self)
			else:
				Panels.draw(self)
	if ui.error_time and (not ui.rows or ui.rows[ui.index].issue != ui.error_text):
		notice(ui.error_text, 49, CORAL)
