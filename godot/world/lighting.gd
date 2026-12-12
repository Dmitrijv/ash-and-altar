extends ColorRect

const Data = preload("res://sim/data.gd")
const LIGHTING := preload("lighting.gdshader")
var _shader := ShaderMaterial.new()


func _init() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader.shader = LIGHTING
	material = _shader
	visible = false


func illuminate(s: Dictionary, origin: Vector2, time: float, dark: float) -> void:
	var lights := PackedVector4Array()
	var halos := PackedVector4Array()
	if dark:
		lights.append(Vector4(s.hero.x - origin.x, s.hero.y - origin.y - 10, 72, 207.0 / 255.0))
		var bell: Dictionary = s.map.get("bell", {})
		if bell and bell.status != "spent":
			lights.append(Vector4(bell.x - origin.x, bell.y - origin.y - 26, 56, 0.82))
	var flicker := sin(time * 8)
	for b in s.buildings + [s.altar]:
		var fire: bool = b.kind == "fire"
		var magic: bool = b.kind in ["shrine", "altar"]
		var x: float = b.x - origin.x
		var y: float = b.y - origin.y
		var radius: float = (114 + b.level * 15 if fire else 50) + 4 * flicker
		if x < -radius or x > 640 + radius or y < -radius or y > 372 + radius:
			continue
		if dark:
			lights.append(Vector4(x, y - 8, radius, 1.0 if fire else 160.0 / 255.0))
		if fire or magic or (dark and b.kind != "farm"):
			var halo: float = (69 + 6 * b.level if fire else 29) + flicker * 2 + sin(time * 19) * 1.2
			var strength := 0.42 + dark * 0.58 if fire else dark * 0.66 + 0.12
			strength *= (-122.0 if magic else 172.0) / 255.0
			halos.append(Vector4(x, y - 12, halo, strength))
	if dark:
		for enemy in s.enemies:
			if lights.size() >= 128:
				break
			var herald: bool = enemy.kind == "herald"
			var reach := 45 if herald else 24
			var x: float = enemy.x - origin.x
			var y: float = enemy.y - origin.y - (29 if herald else 9)
			if x >= -reach and x <= 640 + reach and y >= -reach and y <= 360 + reach:
				lights.append(Vector4(x, y, reach, 0.96 if herald else 140.0 / 255.0))

	var dusk := clampf(1 - absf(s.clock - Data.DUSK + 7) / 12, 0, 1)
	visible = dark > 0 or dusk > 0 or not halos.is_empty()
	_shader.set_shader_parameter("dusk", dusk)
	_shader.set_shader_parameter("darkness", dark)
	_shader.set_shader_parameter("light_count", lights.size())
	_shader.set_shader_parameter("halo_count", halos.size())
	if not lights.is_empty():
		_shader.set_shader_parameter("lights", lights)
	if not halos.is_empty():
		_shader.set_shader_parameter("halos", halos)
