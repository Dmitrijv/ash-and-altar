extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const LANDSCAPE = preload("res://art/world-map.png")
const MARKERS = preload("res://art/region-markers.svg")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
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
	"salt_coast": "Wreck Strand  ·  Fight the King or evacuate three families.",
	"ashlands": "Cross the magma rift and gather blooms in a shower of cinders.",
	"riverlands": "Hold the twin fords or fish the salmon run from the meadow.",
}

static var _mist: NoiseTexture2D


static func _landscape(c: Paint, travel: bool) -> void:
	c.draw_texture_rect(LANDSCAPE, Paint.SCREEN, false, Color("d6dfeb"))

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
	c.draw_texture_rect_region(_mist, Paint.SCREEN, Rect2(drift, Vector2(512, 390)), Color.WHITE, false, false)

	c.gradient(Rect2(0, 0, 1280, 128), Color(Paint.INK, 0.88), Color(Paint.INK, 0))
	var top := 432 if travel else 488
	c.gradient(Rect2(0, top, 1280, 640 - top), Color(Paint.INK, 0), Paint.INK)
	c.box(0, 640, 1280, 80, Paint.INK)


static func _crossing(c: Paint, start: Vector2, end: Vector2, active: bool) -> void:
	var axis := (end - start).normalized()
	var normal := axis.orthogonal()
	var side := absf(axis.y) > 0.5
	# Approach the side markers horizontally to clear the names beneath them.
	var span := start.distance_to(end)
	var bend := Vector2(signf(axis.y) * 182, 0) if side else Vector2.UP * minf(44, span * 0.07)
	var middle := 12 if side else roundi(span / 42)
	var tint := Paint.GOLD if active else Color("f1f3f47a")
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
		var tint := Paint.GOLD if id == here else (NEXT if id == next else Paint.CREAM)
		var active := id == here or id == next
		var size := 64 if active else 52
		var area := Rect2(p - Vector2.ONE * size * 0.5, Vector2.ONE * size)
		c.draw_texture_rect_region(MARKERS, area, Rect2(i * 128, 0, 128, 128), tint)
		c.text(Rules.REGIONS[id], p.x, p.y + 44, Paint.LABEL, tint, CENTER, 0, 4)
		if active:
			var note := "You are here  ·  Map %d" % c.ui.game.arrival.number if id == here else "Next region"
			c.text(note, p.x, p.y + 72, Paint.BODY, tint, CENTER, 0, 4)


static func _footer(c: Paint, next: String, travel: bool) -> void:
	var s := c.ui.game
	var y := 548 if travel else 604
	var label: String = Rules.REGIONS[next]
	var features: String = FEATURES[next]
	var x := 640 + (c.width(label, Paint.LABEL) - c.width(features, Paint.BODY)) * 0.5

	c.text(label, x - 16, y, Paint.LABEL, NEXT, HORIZONTAL_ALIGNMENT_RIGHT, 0, 3)
	c.box(x, y - 8, 1, 16, Paint.MUTED)
	c.text(features, x + 16, y, Paint.BODY, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 0, 3)
	c.rule(Paint.EDGE_PADDING, 640, Paint.RIGHT_EDGE - Paint.EDGE_PADDING)
	c.hint("back", "Old Altar" if travel else "Local map", Paint.EDGE_PADDING, Paint.FOOTER_Y, true)
	if not travel:
		c.text("Open the world map at the Old Altar to travel. No offering needed.", 640, Paint.FOOTER_Y, Paint.BODY, Paint.CREAM, CENTER)
		return

	var warning := "You lose this settlement and its stock." if s.hearth else "You cannot return to this map."
	if Rules.guest_beds(s):
		warning = "Leave your settlement, stock and guests behind."
	c.text("One-way trip  ·  %s Start Day 1 with four new settlers." % warning, 640, 580, Paint.BODY, Paint.CORAL, CENTER)
	var carry := "Keep your hero and completed research."
	if s.sacrificed:
		carry = "Keep your hero, completed research and the Night Spire unlock."
	c.text(carry, 640, 612, Paint.BODY, Paint.CREAM, CENTER)

	c.ribbon(0, 376, Paint.BOTTOM_EDGE - 48, 200, 48, Paint.LABEL)
	c.ribbon(1, 584, Paint.BOTTOM_EDGE - 48, 320, 48, Paint.LABEL)
	c.right_hint("choose", "Select", Paint.FOOTER_Y, true)


static func draw(c: Paint) -> void:
	var s := c.ui.game
	var next := Rules.destination(s.map)
	var travel := c.ui.panel == "travel"
	_landscape(c, travel)
	c.text("World Map", 640, Paint.HEADER_Y, Paint.HEADING, Paint.CREAM, CENTER, 0, 4)
	_markers(c, s.map.get("biome", "valley"), next)
	_footer(c, next, travel)
