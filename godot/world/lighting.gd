extends ColorRect

const Rules = preload("res://sim/rules.gd")
const LIGHTING := preload("lighting.gdshader")
const COVER := {"clear": 0.0, "cloudy": 1.0, "rain": 0.6, "storm": 0.7, "snow": 0.4}
var _shader := ShaderMaterial.new()


func _init() -> void:
	size = Vector2(640, 360)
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


static func _cloud_cover(s: Dictionary) -> float:
	# Roll in shade for the last 16 seconds of clear skies, before the first drops.
	var previous: float = COVER.rain if s.previousWeather == "clear" else COVER[s.previousWeather]
	var cover := lerpf(previous, COVER[s.weather], Rules.weather_blend(s))
	if s.weather == "clear":
		var until_front: float = s.nextWeather - s.elapsed
		cover = maxf(cover, COVER.rain * smoothstep(0, 16, 16 - until_front))
	return cover


func illuminate(s: Dictionary, origin: Vector2, time: float, dark: float) -> void:
	var view := Rect2(origin, size)
	var lights := PackedVector4Array()
	var halos := PackedVector4Array()
	if dark:
		lights.append(Vector4(s.hero.x - origin.x, s.hero.y - origin.y, Rules.sight_radius(s, s.hero), 0.8))
		for person in s.people:
			var sight := Rules.sight_radius(s, person)
			var pos := Vector2(person.x, person.y)
			if lights.size() < 128 and view.grow(sight).has_point(pos):
				lights.append(Vector4(pos.x - origin.x, pos.y - origin.y, sight, 0.0))
	var flicker := sin(time * 8)
	for b in s.buildings + [s.altar]:
		var fire: bool = b.kind == "fire"
		var magic: bool = b.kind in ["shrine", "altar"]
		var x: float = b.x - origin.x
		var y: float = b.y - origin.y
		var radius := Rules.sight_radius(s, b)
		if x < -radius or x > size.x + radius or y < -radius or y > size.y + 12 + radius:
			continue
		if dark and b.kind != "altar" and lights.size() < 128:
			lights.append(Vector4(x, y, radius, 1.0 if fire else (0.45 if b.kind == "tower" else 0.63)))
		if halos.size() < 96 and (fire or magic or (dark and b.kind != "farm")):
			var halo: float = (69 + 6 * b.level if fire else 29) + flicker * 2 + sin(time * 19) * 1.2
			var strength := 0.42 + dark * 0.58 if fire else dark * 0.66 + 0.12
			strength *= (-122.0 if magic else 172.0) / 255.0
			halos.append(Vector4(x, y - 12, halo, strength))
	_shader.set_shader_parameter("sight_count", lights.size())
	if dark:
		var bell: Dictionary = s.map.get("bell", {})
		if bell and bell.status != "spent" and lights.size() < 128:
			lights.append(Vector4(bell.x - origin.x, bell.y - origin.y - 26, 56, 0.82))
		for enemy in s.enemies:
			if lights.size() >= 128:
				break
			var herald: bool = enemy.kind == "herald"
			var reach := 45 if herald else 24
			var x: float = enemy.x - origin.x
			var y: float = enemy.y - origin.y - (29 if herald else 9)
			if x >= -reach and x <= 640 + reach and y >= -reach and y <= 360 + reach:
				lights.append(Vector4(x, y, reach, 0.96 if herald else 140.0 / 255.0))

	var cover := _cloud_cover(s)
	var drift := Vector2(20 * time + 12 * sin(time * 0.68), 5 * time)
	_shader.set_shader_parameter("cloud_origin", origin - drift)
	_shader.set_shader_parameter("cover", cover)
	var dusk := clampf(1 - absf(s.clock - Rules.DUSK + 7) / 12, 0, 1)
	visible = cover > 0 or dark > 0 or dusk > 0 or not halos.is_empty()
	_shader.set_shader_parameter("dusk", dusk)
	_shader.set_shader_parameter("darkness", dark)
	_shader.set_shader_parameter("light_count", lights.size())
	_shader.set_shader_parameter("halo_count", halos.size())
	if not lights.is_empty():
		_shader.set_shader_parameter("lights", lights)
	if not halos.is_empty():
		_shader.set_shader_parameter("halos", halos)
