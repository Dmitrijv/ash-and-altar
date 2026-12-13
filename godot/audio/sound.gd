extends Node

const Rules = preload("res://sim/rules.gd")
const BARS = {"title": 4.68, "day": 4.08, "night": 3.18}
const WEATHER = {
	"clear": Vector2(0.085, 0), "cloudy": Vector2(0.16, 0), "snow": Vector2(0.12, 0),
	"rain": Vector2(0.085, 0.052), "storm": Vector2(0.23, 0.094)
}
const COOLDOWN = {"gather": 0.28, "hit": 0.14, "shoot": 0.21, "hurt": 0.34, "thunder": 1.6}
const CUES = [
	"move", "confirm", "back", "error", "settle", "arrival", "dusk", "dawn", "power",
	"altar", "win", "lose", "research", "train", "build", "gather", "shoot", "hit",
	"hurt", "thunder", "spark", "owl", "bell", "toll", "herald"
]

var players := {}
var last := {}
var resume := {}
var theme := ""
var time := 0.0
var spark := 0.0
var owl := 12.0
var volume := 0.0
var random := RandomNumberGenerator.new()


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	random.randomize()
	for track: String in CUES + BARS.keys() + ["wind", "rain", "fire"]:
		var player := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = load("res://audio/tracks/%s.ogg" % track)
		stream.loop = track not in CUES
		player.stream = stream
		player.max_polyphony = 1 if stream.loop else 4
		player.volume_linear = 0
		add_child(player)
		players[track] = player
		if stream.loop and track not in BARS:
			player.play()


func stop_playback() -> void:
	if players.is_empty():
		return
	for player: AudioStreamPlayer in players.values():
		player.stop()
	# Let the mixer retire outstanding Vorbis playbacks before freeing the scene.
	await get_tree().create_timer(maxf(0.05, 2 * AudioServer.get_output_latency())).timeout


func _cue(track: String) -> void:
	if not volume or time - last.get(track, -10.0) < COOLDOWN.get(track, 0.065):
		return
	last[track] = time
	var player: AudioStreamPlayer = players[track]
	player.volume_linear = volume
	if track in ["spark", "owl", "gather", "hit", "shoot"]:
		player.pitch_scale = random.randf_range(0.94, 1.06)
	player.play()


func _fade(track: String, target: float, dt: float, seconds: float) -> void:
	var player: AudioStreamPlayer = players[track]
	player.volume_linear = lerpf(player.volume_linear, target * volume, 1.0 - exp(-dt / seconds)) if volume else 0.0


func _music(next: String, dt: float) -> void:
	if next != theme:
		if theme:
			var bar: float = BARS[theme]
			resume[theme] = fposmod(ceil(players[theme].get_playback_position() / bar), 32) * bar
		theme = next
		if theme:
			players[theme].play(resume.get(theme, 0.0))
	for track: String in BARS:
		if not players[track].playing:
			continue
		_fade(track, float(track == theme), dt, 0.42)
		if track != theme and players[track].volume_linear < 0.001:
			players[track].stop()


func update_mix(ui: RefCounted, dt: float, suspended: bool) -> void:
	time += dt
	var s: Dictionary = ui.game
	if players.is_empty():
		ui.cues.clear()
		if s:
			s.sounds.clear()
		return
	var gain: float = 0.0 if suspended else ui.options.volume / 10.0
	if volume != gain:
		volume = gain
		for track: String in CUES:
			players[track].volume_linear = volume
			if not volume:
				players[track].stop()
	for track: String in ui.cues:
		_cue(track)
	ui.cues.clear()
	if s:
		for track: String in s.sounds:
			_cue(track)
		s.sounds.clear()

	var active: bool = not s or not ui.panel
	var night := not s.is_empty() and Rules.night(s)
	var current := "title" if not s else ("night" if night else "day")
	_music(current if active and volume else "", dt)
	var near: bool = not s or (s.hearth and Rules.distance(s.hero, s.hearth) < 110)
	var blend := Rules.weather_blend(s) if s else 1.0
	var weather: Vector2 = WEATHER[s.previousWeather].lerp(WEATHER[s.weather], blend) if s else WEATHER.clear
	# Ambience beds were rendered at a quarter gain to avoid clipping in isolation.
	var intensity := 4.0 if active else 1.0
	_fade("wind", weather.x * intensity, dt, 0.24)
	_fade("rain", weather.y * intensity, dt, 0.24)
	_fade("fire", 0.068 * intensity if near else 0.0, dt, 0.3)
	if not active or not volume:
		return
	if near and time >= spark:
		_cue("spark")
		spark = time + random.randf_range(0.08, 1.38)
	if night and s.weather == "clear" and blend == 1 and time >= owl:
		_cue("owl")
		owl = time + random.randf_range(13, 30)
