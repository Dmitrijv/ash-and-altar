extends MultiMeshInstance2D

const Rules = preload("res://sim/rules.gd")
const PRECIPITATION := preload("precipitation.gdshader")

var impacts := MultiMeshInstance2D.new()


func _init() -> void:
	# Both layers use the same drops. Only the falling part passes in front of trees.
	multimesh = MultiMesh.new()
	multimesh.mesh = QuadMesh.new()
	impacts.multimesh = multimesh
	for layer: MultiMeshInstance2D in [self, impacts]:
		var shader := ShaderMaterial.new()
		shader.shader = PRECIPITATION
		shader.set_shader_parameter("ground", layer == impacts)
		layer.material = shader
		layer.visible = false


func update_view(s: Dictionary, view: Rect2, time: float) -> void:
	var blend := Rules.weather_blend(s)
	var incoming: bool = s.weather in ["rain", "storm", "snow"]
	var kind: String = s.weather if incoming else s.previousWeather
	var strength := blend if incoming else 1.0 - blend
	visible = strength > 0 and kind in ["rain", "storm", "snow"]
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
	for shader: ShaderMaterial in [material, impacts.material]:
		shader.set_shader_parameter("columns", int(grid.x))
		shader.set_shader_parameter("origin", view.position)
		shader.set_shader_parameter("seconds", time)
		shader.set_shader_parameter("strength", strength)
		shader.set_shader_parameter("snow", kind == "snow")
		shader.set_shader_parameter("storm", kind == "storm")
