extends MultiMeshInstance2D

const Rules = preload("res://sim/rules.gd")
const Wind = preload("wind.gd")
const PRECIPITATION := preload("precipitation.gdshader")

var impacts := MultiMeshInstance2D.new()
var _snow: bool


func _init(snow := false) -> void:
	_snow = snow
	# Both layers use the same drops. Only the falling part passes in front of trees.
	multimesh = MultiMesh.new()
	multimesh.mesh = QuadMesh.new()
	impacts.multimesh = multimesh
	for layer: MultiMeshInstance2D in [self, impacts]:
		var shader := ShaderMaterial.new()
		shader.shader = PRECIPITATION
		shader.set_shader_parameter("ground", layer == impacts)
		shader.set_shader_parameter("snow", snow)
		layer.material = shader
		layer.visible = false


func _falls(kind: String) -> bool:
	return kind in ["snow", "cinders"] if _snow else kind in ["rain", "storm", "gale"]


func update_view(s: Dictionary, view: Rect2, time: float) -> void:
	var blend := Rules.weather_blend(s)
	var strength := lerpf(float(_falls(s.previousWeather)), float(_falls(s.weather)), blend)
	visible = strength > 0
	impacts.visible = visible
	if not visible:
		return

	# Include landings downwind and below the screen while the drop is still visible.
	var grid := (view.size / 20.0).ceil() + Vector2(9, 15)
	var count := int(grid.x * grid.y)
	if multimesh.instance_count != count:
		multimesh.instance_count = count
		for i in count:
			multimesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
		multimesh.custom_aabb = AABB(Vector3.ZERO, Vector3(view.size.x, view.size.y, 1))
	var storm := lerpf(float(s.previousWeather == "storm"), float(s.weather == "storm"), blend)
	var gale := lerpf(float(s.previousWeather == "gale"), float(s.weather == "gale"), blend)
	var breeze := Wind.breeze(s.seed, time)
	for shader: ShaderMaterial in [material, impacts.material]:
		shader.set_shader_parameter("cinders", s.weather == "cinders" or s.previousWeather == "cinders")
		shader.set_shader_parameter("columns", int(grid.x))
		shader.set_shader_parameter("origin", view.position)
		shader.set_shader_parameter("seconds", time)
		shader.set_shader_parameter("strength", strength)
		shader.set_shader_parameter("storm", storm)
		shader.set_shader_parameter("gale", gale)
		shader.set_shader_parameter("breeze", breeze)
