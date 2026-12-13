extends "res://sim/combat.gd"

const SEASONS = ["rain", "cloudy", "storm", "clear", "snow", "clear"]
const FORECASTS = {
	"clear": "The clouds part", "rain": "Rain quickens the harvest",
	"cloudy": "Clouds gather over the valley",
	"storm": "Thunder rolls over the valley", "snow": "Snow falls on the pines",
}
const STILL = {"x": 0.0, "y": 0.0}


static func _update_weather(s: Dictionary) -> void:
	if s.elapsed >= s.nextWeather:
		s.previousWeather = s.weather
		s.weatherSince = s.elapsed
		s.weather = SEASONS[s.front % SEASONS.size()]
		s.front += 1
		var duration := 60 if s.weather in ["clear", "cloudy"] else 48
		s.nextWeather = s.elapsed + duration + floori(random(s) * 25)
		announce(s, FORECASTS[s.weather], "move")
	# Older journeys can resume after the first rain has passed.
	if not s.map.has("bell") and (s.front > 1 or (s.front == 1 and weather_blend(s) == 1)):
		Bell.reveal(s)
	if s.weather == "storm" and weather_blend(s) == 1 and random(s) < STEP / 6:
		s.lightning = 0.32
		s.sounds.append("thunder")
	s.lightning = maxf(0, s.lightning - STEP)


static func _start_day(s: Dictionary) -> void:
	s.day += 1
	s.clock = 0.0
	var fire: Dictionary = s.hearth
	if fire.level < 3:
		fire.level += 1
		fire.maxHp += 45
		heal(fire, 70)
		effect(s, "ring", fire, fire, "#ffe599", 1)
	var message := "Dawn  ·  Day %d  ·  Hearth level %d" % [s.day, fire.level]
	if s.day == 2:
		message += "  ·  Mason's Cart on map"
	announce(s, message, "dawn", 4)


static func _schedule(s: Dictionary) -> void:
	if not s.clock:
		s.waves = [
			{"time": DUSK, "count": 2 + s.day},
			{"time": DUSK + 18, "count": 1 + s.day * 2, "boss": s.day >= NIGHTS},
		]
		if random(s) < 0.62 or s.day == 2:
			s.waves.push_front({"time": 37 + random(s) * 24, "count": mini(4, s.day + 1)})
	s.clock += STEP
	s.elapsed += STEP
	if s.clock >= CYCLE:
		_start_day(s)
	if s.clock >= DUSK - 10 and s.clock - STEP < DUSK - 10:
		announce(s, "Dusk in 10 seconds. Guard the hearth!", "dusk", 4)
	if s.waves and s.clock >= s.waves[0].time:
		var wave: Dictionary = s.waves.pop_front()
		spawn_raid(s, wave.count, wave.get("boss", false))
	if s.day == 2 and s.clock >= 10 and s.clock - STEP < 10:
		if random(s) < 0.5:
			s.stock.wood += 6
			announce(s, "A fallen cedar yields 6 timber", "gather", 4)
		else:
			s.stock.food += 5
			announce(s, "Wild honey found  ·  5 food", "gather", 4)


static func _travelers(s: Dictionary) -> void:
	if not s.visitor and not night(s) and s.clock >= 5 and s.elapsed >= s.nextVisitor:
		var pos: Dictionary = s.hearth
		for i in 12:
			var angle := random(s) * TAU
			var x: float = s.hearth.x + cos(angle) * 125
			var y: float = s.hearth.y + sin(angle) * 125
			if land(s.map, x, y):
				pos = {"x": x, "y": y}
				break
		s.visitor = actor("visitor", pos, 1)
		announce(s, "A traveler seeks shelter", "arrival")
	if s.visitor and not s.visitor.get("waiting", false):
		s.visitor.waiting = walk(s.map, s.visitor, s.hearth, 34 * STEP, 28)


static func _check_outcome(s: Dictionary) -> void:
	for p in s.people:
		if p.hp:
			continue
		return_cargo(s, p)
		if s.rally and not mobile_troops(s):
			s.rally = false
		s.losses += 1
		announce(s, p.name + (" died of hunger" if p.hunger >= 2 * MEAL else " fell in battle"), "hurt")
	s.people = s.people.filter(func(p): return p.hp > 0)
	if not s.hearth.hp or not s.hero.hp or not s.people:
		s.status = "lost"
		s.sounds.append("lose")
	elif s.day > NIGHTS and not s.endless and not s.enemies:
		s.status = "won"
		s.sounds.append("win")


static func step(s: Dictionary, input: Dictionary = STILL) -> void:
	if s.status != "playing":
		return
	s.messageTime = maxf(0, s.messageTime - STEP)
	for fx in s.effects:
		fx.life -= STEP
	s.effects = s.effects.filter(func(fx): return fx.life > 0)
	for a in [s.hero] + s.people + s.buildings + s.enemies:
		a.hit = maxf(0, a.get("hit", 0) - STEP)
		a.attack = maxf(0, a.get("attack", 0) - STEP)
		a.cooldown = maxf(0, a.cooldown - STEP)
		a.boost = maxf(0, a.boost - STEP)

	move_hero(s, input, STEP)
	for p in s.people:
		feed_and_work(s, p, STEP)
	if not s.hearth:
		return
	_schedule(s)
	_update_weather(s)
	# Also place the cart for journeys saved after the second dawn.
	if s.day >= 2 and not s.map.has("cart"):
		Cart.reveal(s)
	_travelers(s)
	fight(s, STEP)
	_check_outcome(s)
