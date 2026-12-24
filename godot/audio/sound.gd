extends Node

const Rules = preload("res://sim/rules.gd")
const Wind = preload("res://world/wind.gd")
const LOOPS = ["wind", "gusts", "rain", "downpour", "snow", "birds", "crickets", "fire", "lute"]
const WEATHER = {
	"clear": {"birds": 0.115, "crickets": 0.065},
	"scattered": {"wind": 0.055, "gusts": 0.06, "birds": 0.095, "crickets": 0.055},
	"cloudy": {"wind": 0.08, "gusts": 0.13, "birds": 0.06, "crickets": 0.04},
	"rain": {"gusts": 0.08, "rain": 0.26},
	"storm": {"gusts": 0.20, "rain": 0.18, "downpour": 0.31},
	"snow": {"snow": 0.16},
	"cinders": {"gusts": 0.17, "fire": 0.2},
	"gale": {"wind": 0.17, "gusts": 0.32, "rain": 0.18},
}
const COOLDOWN = {
	"move": 0.09, "error": 0.28,
	"gather": 0.28, "chop": 0.22, "mine": 0.22, "hit": 0.14, "shoot": 0.21,
	"bow": 0.0, "hurt": 0.34, "thunder": 1.6,
}
const TAKES = {
	"bow": ["bow", "bow-warm", "bow-bright"],
	"chop": ["chop", "chop-low", "chop-high", "chop-soft", "chop-hard"],
	"mine": ["mine", "mine-low", "mine-high", "mine-dull", "mine-bright"],
}
const CUES = [
	"move", "confirm", "back", "error", "settle", "arrival", "dawn", "power",
	"charge-ready", "sweep", "firebolt", "blast", "cantor-note",
	"altar", "win", "lose", "research", "train", "build", "gather", "chop", "mine", "shoot", "bow", "hit",
	"hurt", "thunder", "spark", "owl", "toll", "herald", "rally", "boar", "crash", "tree-fall"
]

var players := {}
var last := {}
var time := 0.0
var spark := 0.0
var owl := 12.0
var volume := 0.0
var random := RandomNumberGenerator.new()


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	random.randomize()
	_load_tracks()


static func load_stream(track: String) -> AudioStream:
	if track in TAKES:
		var variations := AudioStreamRandomizer.new()
		variations.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		for take: String in TAKES[track]:
			variations.add_stream(-1, load("res://audio/tracks/%s.wav" % take))
		return variations

	var stream: AudioStreamOggVorbis = load("res://audio/tracks/%s.ogg" % track)
	stream.loop = track in LOOPS
	return stream


func _load_tracks() -> void:
	for track: String in CUES + LOOPS:
		var player := AudioStreamPlayer.new()
		player.stream = load_stream(track)
		player.max_polyphony = 1 if track in LOOPS else 4
		player.volume_linear = 0
		add_child(player)
		players[track] = player


func stop_playback() -> void:
	if players.is_empty():
		return
	for player: AudioStreamPlayer in players.values():
		player.stop()
	# Let the mixer retire outstanding Vorbis playbacks before freeing the scene.
	await get_tree().create_timer(maxf(0.05, 2 * AudioServer.get_output_latency())).timeout


func _cue(track: String, speed := 1) -> void:
	if time - last.get(track, -10.0) < COOLDOWN.get(track, 0.065):
		return
	last[track] = time
	var player: AudioStreamPlayer = players[track]
	player.volume_linear = volume
	if track in ["spark", "owl", "thunder", "gather", "hit", "shoot", "sweep", "firebolt", "blast"]:
		player.pitch_scale = random.randf_range(0.94, 1.06)
	# Skip part of the creak at double speed so the thud still lands with the trunk.
	var offset := Rules.TREE_FALL_TIME * 0.5 if track == "tree-fall" and speed == 2 else 0.0
	player.play(offset)


static func ambience(s: Dictionary, seconds: float = 0.0) -> Dictionary:
	if not s:
		return {"fire": 0.28, "crickets": 0.04}

	var previous: Dictionary = WEATHER[s.previousWeather]
	var current: Dictionary = WEATHER[s.weather]
	var blend := Rules.weather_blend(s)
	var levels := {}
	for track: String in LOOPS:
		levels[track] = lerpf(previous.get(track, 0.0), current.get(track, 0.0), blend)

	var breeze := Wind.breeze(s.seed, seconds)
	levels.wind *= breeze
	levels.gusts *= breeze * breeze
	levels.snow *= breeze

	var dusk := smoothstep(Rules.DUSK - 12, Rules.DUSK, s.clock)
	var dawn := smoothstep(Rules.CYCLE - 8, Rules.CYCLE, s.clock)
	var dark := dusk - dawn
	levels.birds *= 1.0 - dark
	levels.crickets *= dark
	if Rules.is_ashlands(s.map):
		levels.birds = 0.0
		levels.crickets = 0.0
		levels.wind += 0.07 * breeze
	elif Rules.is_coast(s.map):
		levels.wind += 0.05 + 0.03 * sin(seconds * 1.4)
	if s.hearth:
		levels.fire = maxf(levels.fire, 0.29 * (1.0 - smoothstep(32, 168, Rules.distance(s.hero, s.hearth))))
		var inn := Rules.Tavern.find(s)
		if inn and inn.has("song"):
			levels.lute = 0.38 * (1.0 - smoothstep(48, 240, Rules.distance(s.hero, inn)))
	return levels


func _fade(track: String, target: float, dt: float) -> void:
	var player: AudioStreamPlayer = players[track]
	var gain := lerpf(player.volume_linear, target * volume, 1.0 - exp(-dt / 0.35))
	if target * volume < 0.001 and gain < 0.001:
		if player.playing:
			player.stop()
			player.volume_linear = 0
		return
	player.volume_linear = gain
	if not player.playing:
		player.play(random.randf() * player.stream.get_length())


func update_mix(ui: RefCounted, dt: float, suspended: bool) -> void:
	time += dt
	var s: Dictionary = ui.game
	var gain: float = 0.0 if suspended or players.is_empty() else ui.options.volume / 10.0
	if volume != gain:
		volume = gain
		for track: String in CUES if volume else players.keys():
			players[track].volume_linear = volume
			if not volume:
				players[track].stop()
	if not volume:
		ui.cues.clear()
		if s:
			s.sounds.clear()
		return

	for track: String in ui.cues:
		_cue(track)
	ui.cues.clear()
	if s:
		for track: String in s.sounds:
			_cue(track, ui.speed)
		s.sounds.clear()

	var active: bool = not s or not ui.panel
	var levels := ambience(s, time)
	var intensity := 1.0 if active else 0.25
	for track: String in LOOPS:
		_fade(track, levels.get(track, 0.0) * intensity, dt)
	if not active:
		return
	if levels.fire > 0.14 and time >= spark:
		_cue("spark")
		spark = time + random.randf_range(1.2, 4.5)
	if s and not Rules.is_ashlands(s.map) and Rules.night(s) and s.weather == "clear" and Rules.weather_blend(s) == 1 and time >= owl:
		_cue("owl")
		owl = time + random.randf_range(13, 30)
