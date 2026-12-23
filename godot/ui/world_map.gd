extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const LANDSCAPE = preload("res://art/world-map.png")
const MARKERS = preload("res://art/region-markers.svg")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const SCREEN := Rect2(0, 0, 1280, 720)
const HERE := Color("ffce81")
const NEXT := Color("c2efdb")

# Positions on the overview painting, in the same order as the marker strip.
const POSITIONS := {
	"valley": Vector2(307, 141), "frostmere": Vector2(1002, 151),
	"salt_coast": Vector2(964, 383), "ashlands": Vector2(268, 408),
	"riverlands": Vector2(674, 337),
}
const FEATURES := {
	"valley": "Hunt deer in the woods and sow wheat before the rains.",
	"frostmere": "Guard three crossings. Fish bite twice as fast during snowfall.",
	"salt_coast": "Hunt seals along the beach. Gales wash fresh supplies ashore.",
	"ashlands": "Cross the magma rift and gather blooms in a shower of cinders.",
	"riverlands": "Hold the twin fords or fish the salmon run from the meadow.",
}

static var _mist: NoiseTexture2D


static func _landscape(c: Paint, travel: bool) -> void:
	c.draw_texture_rect(LANDSCAPE, SCREEN, false, Color("d6dfeb"))

	if not _mist:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.019
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.52, 0.73, 1.0])
		ramp.colors = PackedColorArray([Color("b1c6df00"), Color("d6e5f42c"), Color("f6f7fa99")])
		_mist = NoiseTexture2D.new()
		_mist.seamless = true
		_mist.noise = noise
		_mist.color_ramp = ramp
	var drift := Vector2(-c.time * 3, c.time * 0.6)
	c.draw_texture_rect_region(_mist, SCREEN, Rect2(drift, Vector2(512, 390)), Color.WHITE, false, false)

	c.gradient(Rect2(0, 0, 1280, 128), Color("050b15da"), Color("050b1500"))
	var top := 448 if travel else 484
	c.gradient(Rect2(0, top, 1280, 640 - top), Color("060b1200"), Color("060b12eb"))
	c.box(0, 640, 1280, 80, Color("060b12eb"))


static func _crossing(c: Paint, start: Vector2, end: Vector2, active: bool) -> void:
	var axis := (end - start).normalized()
	var normal := axis.orthogonal()
	var side := absf(axis.y) > 0.5
	# Approach the side markers horizontally to clear the names beneath them.
	var span := start.distance_to(end)
	var bend := Vector2(signf(axis.y) * 182, 0) if side else Vector2.UP * minf(44, span * 0.07)
	var middle := 12 if side else roundi(span / 42)
	var tint := HERE if active else Color("f1f3f47a")
	var shadow := Color("070c12") if active else Color("070c1270")

	for i in range(2, middle * 2 - 1):
		var t := i / (middle * 2.0)
		var p := start.lerp(end, smoothstep(0, 1, t) if side else t)
		p += bend * sin(t * PI)
		if i == middle:
			for size: int in [14, 10]:
				var wing := p - axis * size
				var points := PackedVector2Array([p + axis * size * 1.3, wing + normal * size,
					p - axis * size * 0.45, wing - normal * size])
				c.draw_colored_polygon(points, shadow if size == 14 else tint)
		elif absi(i - middle) > 1:
			c.diamond(p.x, p.y, 4.5 if active else 3.5, shadow)
			c.diamond(p.x, p.y, 3 if active else 2, tint)


static func _markers(c: Paint, here: String, next: String) -> void:
	for id: String in Rules.WORLD_ROUTE:
		_crossing(c, POSITIONS[id], POSITIONS[Rules.WORLD_ROUTE[id]], id == here)

	var ids := POSITIONS.keys()
	for i in ids.size():
		var id: String = ids[i]
		var p: Vector2 = POSITIONS[id]
		var tint := HERE if id == here else (NEXT if id == next else Paint.CREAM)
		var active := id == here or id == next
		var size := 68 if active else 54
		var area := Rect2(p - Vector2.ONE * size * 0.5, Vector2.ONE * size)
		c.draw_texture_rect_region(MARKERS, area, Rect2(i * 128, 0, 128, 128), tint)
		c.text(Rules.REGIONS[id], p.x, p.y + 47, 31 if active else 28, tint, CENTER, true, 0, 6)
		if id == here:
			c.text("You are here  ·  Map %d" % c.ui.game.arrival.number, p.x, p.y + 77, 26, tint, CENTER, false, 0, 5)
		elif id == next:
			c.text("Next region", p.x, p.y + 77, 26, tint, CENTER, false, 0, 5)


static func _footer(c: Paint, next: String, travel: bool) -> void:
	var s := c.ui.game
	var y := 547 if travel else 596
	var label: String = Rules.REGIONS[next]
	var features: String = FEATURES[next]
	var label_width := c.serif.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x
	var x := 640 + (label_width - c.width(features, 28)) * 0.5

	c.text(label, x - 24, y, 31, NEXT, HORIZONTAL_ALIGNMENT_RIGHT, true, 0, 4)
	c.diamond(x, y, 5, Paint.GOLD)
	c.text(features, x + 24, y, 28, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, 0, 4)
	c.box(44, 640, 1192, 1, Color("d2c4ac88"))
	c.hint("back", "Old Altar" if travel else "Local map", 48, 678, true)
	if not travel:
		c.text("Open the world map at the Old Altar to travel. No offering needed.", 640, 680, 27, Paint.CREAM, CENTER)
		return

	var warning := "You lose this settlement and its stock." if s.hearth else "You cannot return to this map."
	c.text("One-way trip  ·  %s Start Day 1 with four new settlers." % warning, 640, 585, 27, Paint.CORAL, CENTER)
	var carry := "Keep your hero and completed research."
	if s.sacrificed:
		carry = "Keep your hero, completed research and the Night Spire unlock."
	c.text(carry, 640, 615, 26, Paint.CREAM, CENTER)

	c.ribbon(0, 365, 654, 205, 48, 30)
	c.ribbon(1, 595, 654, 320, 48, 30)
	c.hint("choose", "Select", 1090, 678, true)


static func draw(c: Paint) -> void:
	var s := c.ui.game
	var next := Rules.destination(s.map)
	var travel := c.ui.panel == "travel"
	_landscape(c, travel)
	c.text("World Map", 640, 48, 36, Paint.CREAM, CENTER, true, 0, 4)
	for direction: int in [-1, 1]:
		var edge := 640 + direction * 136
		c.gradient(Rect2(edge, 48, direction * 184, 1), Paint.GOLD, Color("edbe8000"), true)
		c.diamond(edge, 48, 5, Paint.GOLD)
	_markers(c, s.map.get("biome", "valley"), next)
	_footer(c, next, travel)
