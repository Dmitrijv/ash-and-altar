extends Node2D

const Rules = preload("res://sim/rules.gd")
const TILE = Rules.TILE
const MINT := Color("a1ffda")
const GOLD := Color("ffcd69")

var _kind := ""
var _site_count := 0
var _area := {}
var _open := {}
var _extra := {}
var _last := Vector2i(-1, -1)


func update_view(run: Dictionary, ui: Dictionary, view: Rect2) -> void:
	position = -view.position
	var kind: String = ui.cursor.kind if ui.panel == "place" else ""
	visible = not kind.is_empty()
	if not visible:
		_kind = ""
		return

	var site_count: int = run.sites.size() + run.map.structures.size()
	if kind != _kind or site_count != _site_count:
		_kind = kind
		_site_count = site_count
		_last = Vector2i(-1, -1)
		_extra.clear()
		_area = {} if kind == "quarry" else Rules.build_area(run.map, run.buildings)
		var candidates := _quarry_sites(run.map) if kind == "quarry" else _area
		if kind == "campfire":
			candidates = Rules.build_area(run.map, run.buildings, kind)
		_open.clear()
		for point: Vector2i in candidates:
			if not Rules.site_error(run, {"x": point.x, "y": point.y}, kind):
				_open[point] = true
		queue_redraw()

	var cursor := Vector2i(ui.cursor.x, ui.cursor.y)
	if kind == "campfire" and cursor != _last:
		_last = cursor
		_extra.clear()
		if cursor in _open:
			for point: Vector2i in Rules.build_area(run.map, [ui.cursor]):
				if point not in _area:
					_extra[point] = true
		queue_redraw()


static func _quarry_sites(map: Dictionary) -> Dictionary:
	var sites := {}
	for cell in map.tiles.size():
		if map.tiles[cell] == "mountain":
			for neighbor in Rules.neighbors(map, cell):
				var center := Rules.cell_center(map, neighbor)
				sites[Vector2i(center.x, center.y)] = true
	return sites


func _boundary(area: Dictionary, color: Color) -> void:
	var half := TILE / 2
	for point: Vector2i in area:
		draw_rect(Rect2(Vector2(point) - Vector2.ONE * half, Vector2.ONE * TILE), Color(color, 0.1))
		for side: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var neighbor := point + side * TILE
			if neighbor in area or neighbor in _area:
				continue
			var edge := Vector2(point + side * half)
			var tangent := Vector2(-side.y, side.x) * half
			draw_line(edge - tangent, edge + tangent, Color("122124bb"), 4)
			draw_line(edge - tangent, edge + tangent, color, 2)


func _draw() -> void:
	_boundary(_extra, GOLD)
	_boundary(_area, MINT)
	for point: Vector2i in _open:
		var center := Vector2(point)
		draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), Color("0d302bc0"))
		draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), MINT)
