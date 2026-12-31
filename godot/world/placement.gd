extends Node2D

const Rules = preload("res://sim/rules.gd")
const TILE = Rules.TILE
const GREEN := Color("93ed88")
const GOLD := Color("ffcd69")

var _kind := ""
var _site_count := 0
var _plan: Rules.SitePlan
var _coverage := Rect2()
var _area := {}
var _valid := {}
var _extra := {}
var _last := Vector2i(-1, -1)


func update_view(run: Dictionary, ui: Dictionary, view: Rect2) -> void:
	position = -view.position
	var kind: String = ui.cursor.kind if ui.panel == "place" else ""
	visible = not kind.is_empty()
	if not visible:
		_kind = ""
		return

	var site_count: int = run.buildings.size() + run.sites.size() + run.map.structures.size()
	if kind != _kind or site_count != _site_count:
		_kind = kind
		_site_count = site_count
		_last = Vector2i(-1, -1)
		_extra.clear()
		_plan = ui.storage_plan if ui.has("storage_plan") else Rules.site_plan(run, kind)
		_area = Rules.build_area(run.map, run.buildings) if kind == "campfire" else _plan.area
		_coverage = Rect2()
		_valid.clear()

	if not _coverage.encloses(view.grow(TILE)):
		_coverage = view.grow(2 * TILE)
		var candidates := _plan.area
		if kind in ["quarry", "storage"]:
			candidates = _remote_sites(run.map, _coverage, kind)
		for point: Vector2i in candidates:
			if point in _valid or not _coverage.has_point(point):
				continue
			_valid[point] = not Rules.site_error(run, {"x": point.x, "y": point.y}, kind, _plan)
		queue_redraw()

	var cursor := Vector2i(ui.cursor.x, ui.cursor.y)
	if kind == "campfire" and cursor != _last:
		_last = cursor
		_extra.clear()
		if _valid.get(cursor, false):
			for point: Vector2i in Rules.build_area(run.map, [ui.cursor]):
				if point not in _area:
					_extra[point] = true
		queue_redraw()


static func _remote_sites(map: Dictionary, view: Rect2, kind: String) -> Dictionary:
	var sites := {}
	var first := (Vector2i((view.position / TILE).floor()) - Vector2i.ONE).max(Vector2i.ZERO)
	var end := (Vector2i((view.end / TILE).ceil()) + Vector2i.ONE).min(Vector2i(map.cols, map.rows))
	for row in range(first.y, end.y):
		for x in range(first.x, end.x):
			var cell: int = row * map.cols + x
			if kind == "storage":
				sites[Vector2i(x, row) * TILE + Vector2i.ONE * (TILE / 2)] = true
				continue
			if map.tiles[cell] != "mountain":
				continue
			for neighbor in Rules.neighbors(map, cell):
				var center := Rules.cell_center(map, neighbor)
				sites[Vector2i(center.x, center.y)] = true
	return sites


func _boundary(area: Dictionary, color: Color) -> void:
	var half := TILE / 2
	for point: Vector2i in area:
		if not _coverage.has_point(point):
			continue
		draw_rect(Rect2(Vector2(point) - Vector2.ONE * half, Vector2.ONE * TILE), Color(color, 0.03))
		for side: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var neighbor := point + side * TILE
			if neighbor in area or neighbor in _area:
				continue
			var edge := Vector2(point + side * half)
			var tangent := Vector2(-side.y, side.x) * half
			draw_line(edge - tangent, edge + tangent, Color("12212440"), 4)
			draw_line(edge - tangent, edge + tangent, color, 2)


func _draw() -> void:
	_boundary(_extra, Color(GOLD, 0.55))
	_boundary(_area, Color(GREEN, 0.55))
	for point: Vector2i in _valid:
		if not _valid[point] or not _coverage.has_point(point):
			continue
		var center := Vector2(point)
		draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), Color("0d302b33"))
		draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), Color(GREEN, 0.35))
