extends ColorRect

const Rules = preload("res://sim/rules.gd")
const Wind = preload("wind.gd")
const Crossing = preload("crossing.gd")
const Streets = preload("streets.gd")
const LIGHTING := preload("lighting.gdshader")
# Noise threshold, shadow opacity and firelight boost under each sky.
const CLOUDS := {
	"clear": Vector3(0.83, 0.0, 0.0), "scattered": Vector3(0.64, 0.72, 0.15), "cloudy": Vector3(0.49, 1.0, 0.32),
	"rain": Vector3(0.46, 0.6, 0.38), "storm": Vector3(0.41, 0.7, 0.7), "snow": Vector3(0.48, 0.4, 0.15),
	"cinders": Vector3(0.51, 0.57, 0.46),
	"gale": Vector3(0.44, 0.76, 0.45),
}
var firelight := ColorRect.new()
var _shader := ShaderMaterial.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader.shader = LIGHTING
	var noise := FastNoiseLite.new()
	noise.frequency = 0.024
	noise.fractal_octaves = 4
	var clouds := NoiseTexture2D.new()
	clouds.seamless = true
	clouds.generate_mipmaps = false
	clouds.noise = noise
	_shader.set_shader_parameter("clouds", clouds)
	material = _shader
	visible = false

	firelight.show_behind_parent = true
	firelight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	firelight.material = ShaderMaterial.new()
	firelight.material.shader = preload("firelight.gdshader")
	firelight.visible = false


static func _cloud_cover(s: Dictionary) -> Vector3:
	var blend := Rules.weather_blend(s)
	if blend == 1.0:
		return CLOUDS[s.weather]
	var previous: Vector3 = CLOUDS[s.previousWeather]
	return previous.lerp(CLOUDS[s.weather], blend)


func _bounds(circles: PackedVector4Array, first: int, end: int) -> Vector4:
	var low := size
	var high := Vector2.ZERO
	for i in range(first, end):
		var circle := circles[i]
		var center := Vector2(circle.x, circle.y)
		var extent := Vector2.ONE * circle.z
		low = low.min(center - extent)
		high = high.max(center + extent)
	return Vector4(low.x, low.y, high.x, high.y)


func set_magma(mask: Texture2D) -> void:
	_shader.set_shader_parameter("ashlands", mask != null)
	_shader.set_shader_parameter("magma", mask)


func illuminate(s: Dictionary, view: Rect2, time: float, dark: float) -> void:
	size = view.size
	_shader.set_shader_parameter("view_size", view.size)
	var origin := view.position
	if Rules.is_ashlands(s.map):
		_shader.set_shader_parameter("origin", origin)
	var lights := PackedVector4Array()
	var halos := PackedVector4Array()
	if dark:
		lights.append(Vector4(s.hero.x - origin.x, s.hero.y - origin.y, Rules.sight_radius(s, s.hero), 0.8))
		for person in s.people:
			var sight := Rules.sight_radius(s, person)
			var pos := Vector2(person.x, person.y)
			if lights.size() < 128 and view.grow(sight).has_point(pos):
				lights.append(Vector4(pos.x - origin.x, pos.y - origin.y, sight, 0.0))
	var people_end := lights.size()
	var flicker := sin(time * 8) * 2 + sin(time * 19) * 1.2
	var glow := Rect2()
	for b in s.buildings + [s.altar]:
		if b.kind == "lighthouse":
			# The lens illuminates the pier without granting combat sight.
			if Rules.beacon_lit(s) and halos.size() < 96 and view.grow(145).has_point(Vector2(b.x, b.y)):
				halos.append(Vector4(b.x - origin.x, b.y - origin.y - Crossing.LAMP_HEIGHT, 64 + flicker, 0.18 + dark * 0.7))
			continue
		var fire: bool = b.kind == "fire"
		var magic: bool = b.kind in ["shrine", "altar"]
		var x: float = b.x - origin.x
		var y: float = b.y - origin.y
		var radius := Rules.sight_radius(s, b)
		if x < -radius or x > size.x + radius or y < -radius or y > size.y + 12 + radius:
			continue
		if dark and b.kind != "altar" and lights.size() < 128:
			lights.append(Vector4(x, y, radius, 1.0 if fire else (0.45 if b.kind in Rules.TOWERS else 0.63)))
		if b.kind == "house" and Streets.cottage(s.map, b, s.clock).y % 2 == 0:
			continue
		if fire:
			glow = Rect2(x, y - 12, 0, 0).grow(69 + 6 * b.level + 24 * dark + flicker)
		elif dark and b.kind == "forge" and halos.size() <= 94 and Rules.magma_forge(s.map, b):
			halos.append(Vector4(x + 11, y + 4, 49 + flicker, dark * 0.63))
			halos.append(Vector4(x + 12, y - 44, 21 + flicker, dark * 0.66))
		elif halos.size() < 96 and (magic or (dark and b.kind not in ["farm", "rune_tower"])):
			var strength := (dark * 0.66 + 0.12) * (-122.0 if magic else 172.0) / 255.0
			halos.append(Vector4(x, y - 12, 29 + flicker, strength))
	_shader.set_shader_parameter("sight_count", lights.size())
	if dark:
		for enemy in s.enemies:
			if lights.size() >= 128:
				break
			var herald: bool = enemy.kind == "herald"
			var reach := 45 if herald else 24
			var x: float = enemy.x - origin.x
			var y: float = enemy.y - origin.y - (29 if herald else 9)
			if x >= -reach and x <= size.x + reach and y >= -reach and y <= size.y + reach:
				lights.append(Vector4(x, y, reach, 0.96 if herald else 140.0 / 255.0))

	var cover := _cloud_cover(s)
	firelight.visible = glow.has_area()
	if firelight.visible:
		firelight.position = glow.position
		firelight.size = glow.size
		var strength := lerpf(0.32 + cover.z, 1.1 + 0.5 * cover.z, dark)
		firelight.material.set_shader_parameter("strength", strength)

	if cover.y > 0:
		var drift := Wind.drift(s.seed, time)
		_shader.set_shader_parameter("cloud_origin", origin - drift)
		_shader.set_shader_parameter("detail_origin", origin - drift * Vector2(1.13, 0.76))
	_shader.set_shader_parameter("cover", Vector2(cover.x, cover.y))
	var dusk := clampf(1 - absf(s.clock - Rules.DUSK + 7) / 12, 0, 1)
	visible = cover.y > 0 or dark > 0 or dusk > 0 or firelight.visible or not halos.is_empty()
	_shader.set_shader_parameter("dusk", dusk)
	_shader.set_shader_parameter("darkness", dark)
	_shader.set_shader_parameter("light_count", lights.size())
	_shader.set_shader_parameter("halo_count", halos.size())
	if not lights.is_empty():
		_shader.set_shader_parameter("people_end", people_end)
		_shader.set_shader_parameter("people_bounds", _bounds(lights, 1, people_end))
		_shader.set_shader_parameter("light_bounds", _bounds(lights, people_end, lights.size()))
		_shader.set_shader_parameter("lights", lights)
	if not halos.is_empty():
		_shader.set_shader_parameter("halo_bounds", _bounds(halos, 0, halos.size()))
		_shader.set_shader_parameter("halos", halos)
