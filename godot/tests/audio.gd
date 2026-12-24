extends RefCounted

const Sound = preload("res://audio/sound.gd")
const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	for name: String in Sound.CUES + Sound.LOOPS:
		var track := Sound.load_stream(name)
		if name in ["bow", "chop", "mine"]:
			var variations := track as AudioStreamRandomizer
			var expected := 3 if name == "bow" else 5
			if not variations or variations.streams_count != expected \
					or variations.playback_mode != AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS:
				errors.append("Expected %d non-repeating sounds for %s" % [expected, name])
				continue
			var takes: Array[AudioStream] = []
			for i in variations.streams_count:
				var take := variations.get_stream(i) as AudioStreamWAV
				if not take or take.get_length() <= 0 or take in takes:
					errors.append("Missing or repeated sound for " + name)
				elif take.stereo or take.format != AudioStreamWAV.FORMAT_16_BITS:
					errors.append("Expected uncompressed mono PCM for " + name)
				takes.append(take)
		elif not track or track.get_length() <= 0:
			errors.append("Missing audio for " + name)
		elif name == "move" and track.get_length() > Sound.COOLDOWN.move:
			errors.append("Menu taps should finish before the next tap can play")

	var s := Rules.create_game(471064)
	var day := Sound.ambience(s)
	if day.birds <= 0 or day.crickets or day.fire or Sound.ambience({}).fire <= 0:
		errors.append("The title fire should give way to birds before settlement")
	if day.wind or day.gusts or Sound.ambience({}).get("wind", 0):
		errors.append("Clear skies and the title should leave the wind silent")
	Rules.build(s, "fire", s.hero)
	var near: float = Sound.ambience(s).fire
	s.hero.x += 96
	var middle: float = Sound.ambience(s).fire
	s.hero.x += 96
	if near <= middle or middle <= 0 or Sound.ambience(s).fire:
		errors.append("Hearth should fade with distance")

	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Fixtures.build(s, "tavern", Rules.suggested_site(s, "tavern"))
	var inn := Rules.Tavern.find(s)
	s.hero.x = inn.x
	s.hero.y = inn.y
	if Sound.ambience(s).lute:
		errors.append("Tavern played without a bard")
	inn.song = "chorus"
	if Sound.ambience(s).lute <= 0:
		errors.append("Missing lute at the Tavern")
	s.hero.x += 240
	if Sound.ambience(s).lute:
		errors.append("Lute carried beyond the settlement")
	inn.erase("song")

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
	if Sound.ambience(s).downpour <= 0:
		errors.append("Storms should add a downpour")

	s.previousWeather = "storm"
	s.weather = "snow"
	s.elapsed = 12.0
	var snow := Sound.ambience(s)
	if snow.rain or snow.downpour or snow.crickets:
		errors.append("Snow should leave only the winter wind")
	for kind in ["scattered", "cloudy", "storm", "snow"]:
		s.weather = kind
		var quiet := 0
		var windy := 0
		for second in 120:
			var mix := Sound.ambience(s, second)
			var wind: float = mix.wind + mix.gusts + mix.snow
			if wind == 0:
				quiet += 1
			elif wind > 0.05:
				windy += 1
		if quiet < 30 or windy < 3:
			errors.append("Expected breezes with quiet intervals during " + kind)
	s = Rules.create_game(471064, "warden", "ashlands")
	s.weather = "cinders"
	s.elapsed = 12.0
	var ash := Sound.ambience(s)
	if ash.birds or ash.rain or ash.snow or not ash.fire:
		errors.append("Cinders need fire and wind without birds or rain")
	s = Rules.create_game(471064, "warden", "salt_coast")
	s.weather = "gale"
	s.elapsed = 12.0
	var gale := Sound.ambience(s)
	if not gale.wind or not gale.rain or gale.birds:
		errors.append("Gales need wind and rain without birdsong")
	return errors
