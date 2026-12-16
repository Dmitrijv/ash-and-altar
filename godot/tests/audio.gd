extends RefCounted

const Sound = preload("res://audio/sound.gd")
const Rules = preload("res://sim/rules.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	for name: String in Sound.CUES + Sound.LOOPS:
		var track: AudioStreamOggVorbis = load("res://audio/tracks/%s.ogg" % name)
		if not track or track.get_length() <= 0:
			errors.append("Missing audio for " + name)

	var s := Rules.create_game(471064)
	var day := Sound.ambience(s)
	if day.birds <= 0 or day.crickets or day.fire or Sound.ambience({}).fire <= 0:
		errors.append("The title fire should give way to birds before settlement")
	Rules.build(s, "fire", Rules.START)
	var near: float = Sound.ambience(s).fire
	s.hero.x += 96
	var middle: float = Sound.ambience(s).fire
	s.hero.x += 96
	if near <= middle or middle <= 0 or Sound.ambience(s).fire:
		errors.append("Hearth should fade with distance")

	s.clock = Rules.DUSK
	var night := Sound.ambience(s)
	if night.birds or night.crickets <= 0:
		errors.append("Crickets should replace birds at night")

	s.weather = "rain"
	s.elapsed = 3.0
	var shower := Sound.ambience(s)
	s.elapsed = 6.0
	var rain := Sound.ambience(s)
	if not is_equal_approx(shower.rain, rain.rain / 2) or not is_equal_approx(shower.crickets, night.crickets / 2):
		errors.append("Rain and wildlife should follow the same weather transition")
	if rain.rain <= 0 or rain.downpour or rain.crickets:
		errors.append("Steady rain should quiet wildlife without a downpour")

	s.weather = "storm"
	var storm := Sound.ambience(s)
	if storm.downpour <= 0 or storm.gusts <= 0:
		errors.append("Storms should add gusts and a downpour")

	s.previousWeather = "storm"
	s.weather = "snow"
	s.elapsed = 12.0
	var snow := Sound.ambience(s)
	if snow.snow <= 0 or snow.rain or snow.downpour or snow.crickets:
		errors.append("Snow should leave only the winter wind")
	return errors
