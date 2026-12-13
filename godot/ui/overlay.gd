extends "res://ui/paint.gd"

const Title = preload("res://ui/title.gd")
const Hud = preload("res://ui/hud.gd")
const Panels = preload("res://ui/panels.gd")

var lettering: Title
var _scene: Dictionary


func _ready() -> void:
	lettering = Title.new(grain)
	add_child(lettering)


func update_view(controller: Controller, elapsed: float, scene: Dictionary) -> void:
	ui = controller
	_scene = scene
	time = elapsed
	lettering.visible = ui.panel == "title"
	texture_filter = TEXTURE_FILTER_LINEAR if not ui.game else TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	if not ui:
		return
	ui.targets.clear()
	if not ui.game:
		Title.landscape(self)
	match ui.panel:
		"title": Title.title(self)
		"select": Title.select(self)
		"", "place": Hud.draw(self, _scene)
		_: Panels.draw(self)
	if ui.error_time and (not ui.rows or ui.rows[ui.index].issue != ui.error_text):
		var y := 576 if not ui.panel or ui.panel == "place" else 49
		notice(ui.error_text, y, CORAL)
