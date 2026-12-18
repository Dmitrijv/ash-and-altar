extends "res://sim/combat.gd"

const DEMO_WEATHER = ["rain", "cloudy", "storm", "clear", "snow", "clear"]
const FORECASTS = {
	"clear": "The clouds part", "rain": "Rain quickens the harvest",
	"scattered": "A few clouds drift over the valley",
	"cloudy": "Clouds gather over the valley",
	"storm": "Thunder rolls over the valley", "snow": "Snow falls on the pines",
}
const STILL = {"x": 0.0, "y": 0.0}


static func _event_due(s: Dictionary, deadline: float) -> bool:
	if not s.campaign:
		return s.elapsed >= deadline
	if s.elapsed + 0.000001 < maxf(deadline, s.get("quietUntil", 0.0)):
		return false
	return s.enemies.is_empty() and not raid_imminent(s)


static func _next_weather(s: Dictionary) -> String:
	# Preserve the opening of three-night saves and their recorded raid rolls.
	if not s.campaign and not s.endless:
		return DEMO_WEATHER[s.front % DEMO_WEATHER.size()]

	# Rebuild the shuffled forecast from the saved front, without consuming gameplay rolls.
	var order := FORECASTS.keys()
	var index: int = s.front % order.size()
	var batch: int = s.front - index
	var draw := random_stream(hash([s.seed, batch]))
	if not batch:
		order.erase("rain")
	for i in range(order.size() - 1, 0, -1):
		var j := floori(draw.call() * (i + 1))
		var swap: String = order[i]
		order[i] = order[j]
		order[j] = swap
	if not batch:
		order.push_front("rain")
	# If two batches meet on the same weather, exchange the first two draws.
	if order[index] == s.weather:
		return order[1 if index == 0 else index - 1]
	return order[index]


static func _update_weather(s: Dictionary) -> void:
	if _event_due(s, s.nextWeather):
		s.previousWeather = s.weather
		s.weatherSince = s.elapsed
		s.weather = _next_weather(s)
		s.front += 1
		if s.campaign:
			var span := WEATHER_DURATION.y - WEATHER_DURATION.x + 1
			s.nextWeather = s.elapsed + WEATHER_DURATION.x + floori(random(s) * span)
			s.quietUntil = s.elapsed + QUIET_TIME
		else:
			var duration := 60 if s.weather in ["clear", "scattered", "cloudy"] else 48
			s.nextWeather = s.elapsed + duration + floori(random(s) * 25)
		announce(s, FORECASTS[s.weather], "move")
	# Older journeys can resume after the first rain has passed.
	if not s.map.has("bell") and (s.front > 1 or (s.front == 1 and weather_blend(s) == 1)):
		Bell.reveal(s)
	if s.weather == "storm" and weather_blend(s) == 1 and random(s) < STEP / (THUNDER_INTERVAL if s.campaign else 6):
		s.lightning = 0.32
		s.sounds.append("thunder")
	s.lightning = maxf(0, s.lightning - STEP)


static func _start_day(s: Dictionary) -> void:
	s.day += 1
	s.clock = 0.0
	var fire: Dictionary = s.hearth
	if fire.level < 3 and (not s.campaign or s.day in HEARTH_UPGRADES):
		fire.level += 1
		fire.maxHp += 45
		heal(fire, 70)
		effect(s, "ring", fire, fire, "#ffe599", 1)
	var message := "Dawn  ·  Day %d  ·  Hearth level %d" % [s.day, fire.level]
	var food := bonus(s, Tech.BOUNTY)
	if food:
		s.stock.food += food
		message += "  ·  +%d food" % food
	if s.campaign:
		spawn_deer(s, _spawn_view(s))
		for id: String in Cart.DAYS:
			if s.day == Cart.DAYS[id]:
				message += "  ·  " + Cart.LOADS[id].name + " on map"
	elif s.day == 2:
		message += "  ·  Supply carts on map"
	announce(s, message, "dawn", 4)


static func _day_waves(s: Dictionary) -> Array:
	if not s.campaign:
		var demo := [
			{"time": dusk(s), "count": s.day + 1},
			{"time": second_wave(s), "count": s.day * 2, "boss": s.day >= nights(s)},
		]
		if random(s) < 0.62 or s.day == 2:
			demo.push_front({"time": 37 + random(s) * 24, "count": mini(3, s.day)})
		return demo

	var total: int = RAID_SIZES[mini(s.day, NIGHTS) - 1] + maxi(0, s.day - NIGHTS)
	var first := floori(total * 0.5)
	var boss: bool = s.day >= NIGHTS and (s.day - NIGHTS) % 5 == 0
	var waves := [
		{"time": DUSK, "count": first},
		{"time": SECOND_WAVE, "count": total - first, "boss": boss},
	]
	if s.day >= 4 and (s.day - 4) % 7 in [0, 3]:
		waves.push_front({"time": DUSK * (0.45 + random(s) * 0.1), "count": 3})
	return waves


static func trigger_raid(s: Dictionary) -> String:
	if not s.hearth:
		return "Light the hearth first"
	if raid_imminent(s):
		return "A raid is already approaching"
	if s.clock + RAID_WARNING + STEP >= cycle(s):
		return "Wait until dawn to trigger a raid"
	s.waves.push_front({"time": s.clock + RAID_WARNING, "count": SCOUTS.size()})
	return ""


static func _schedule(s: Dictionary) -> void:
	if not s.clock:
		# A console raid can be queued before the first tick of the day.
		s.waves.append_array(_day_waves(s))
	s.clock += STEP
	s.elapsed += STEP
	if s.clock >= cycle(s) - (0.000001 if s.campaign else 0.0):
		# Let the final fight finish before offering the first endless dawn.
		if s.campaign and s.day == NIGHTS and s.enemies:
			s.clock = CYCLE
		else:
			_start_day(s)
	# Prepare the march even when no one is on watch.
	if s.map.has("generator") and raid_imminent(s):
		s.waves[0].positions = raid_positions(s)
		_prepare_march(s, s.waves[0].positions)
	if s.waves and s.clock >= s.waves[0].time:
		var wave: Dictionary = s.waves.pop_front()
		spawn_raid(s, wave.count, wave.get("boss", false), wave.get("positions", []))
	if not s.campaign and s.day == 2 and s.clock >= 10 and s.clock - STEP < 10:
		if random(s) < 0.5:
			s.stock.wood += 6
			announce(s, "A fallen cedar yields 6 timber", "gather", 4)
		else:
			s.stock.food += 5
			announce(s, "Wild honey found  ·  5 food", "gather", 4)


static func _arrive(s: Dictionary) -> void:
	var slots := range(VISITOR_SPOTS.size())
	for v in s.visitors:
		slots.erase(v.variant)

	# Only the approach direction draws from the shared raid and weather stream.
	var draw := random_stream(s.rng ^ s.seed)
	var roll: float = draw.call()
	var count := mini(slots.size(), 1 + int(roll >= 0.7) + int(roll >= 0.9))
	if s.campaign:
		count = 1 if not s.visitorsResolved else mini(count, 2)
	var toward := Vector2.from_angle(random(s) * TAU)
	var view := _spawn_view(s)
	# Search outward from the hearth so the entire group has a route home.
	var offsets := [0, -TILE, TILE]
	var accepts := func(x: float, y: float) -> bool:
		if _length(x - s.hearth.x, y - s.hearth.y) < 18 * TILE:
			return false
		for i in count:
			var px: float = x + offsets[i]
			if view.has_point(Vector2(px, y)) or not land(s.map, px, y):
				return false
		return true
	var origin := landmark_site(s.map, s.hearth, accepts, 0, toward)
	if s.campaign:
		s.quietUntil = s.elapsed + QUIET_TIME
	else:
		s.nextVisitor = s.elapsed + DEMO_VISIT_INTERVAL
	if not origin:
		return

	for i in count:
		var visitor := actor("visitor", {"x": origin.x + offsets[i], "y": origin.y}, 1)
		# Reserve the name and trade now so guests can be chosen in any order.
		visitor.id = s.nextId
		s.nextId += 1
		visitor.variant = slots[i]
		visitor.waiting = false
		visitor.role = ""
		if (not s.campaign or s.visitorsResolved) and draw.call() < VETERAN_CHANCE:
			visitor.role = "guard" if draw.call() < 0.5 else "archer"
		s.visitors.append(visitor)
	if not raid_imminent(s) and _lookouts(s):
		s.sounds.append("arrival")


static func _travelers(s: Dictionary) -> void:
	var available: bool = s.visitors.is_empty() if s.campaign else s.visitors.size() < VISITOR_SPOTS.size()
	if available and not night(s) and s.clock >= 5 and _event_due(s, s.nextVisitor):
		_arrive(s)
	for visitor in s.visitors:
		if visitor.waiting:
			continue
		var spot: Vector2i = VISITOR_SPOTS[visitor.variant]
		var goal := {"x": s.hearth.x + spot.x, "y": s.hearth.y + spot.y}
		visitor.waiting = walk(s.map, visitor, goal, 60 * STEP, 0)
		if visitor.waiting and s.campaign and not s.has("visitorsLeaveAt"):
			s.visitorsLeaveAt = s.elapsed + CYCLE

	if s.autoWelcome and s.visitors and s.people.size() < capacity(s):
		for visitor in waiting(s):
			if not visitor.role:
				welcome(s, visitor, true)

	if s.has("visitorsLeaveAt") and s.elapsed + 0.000001 >= s.visitorsLeaveAt:
		var who := settler_name(s.visitors[0].id) if s.visitors.size() == 1 else "The travelers"
		announce(s, who + " moved on after waiting a day", "back")
		while s.visitors:
			_resolve_visit(s, s.visitors.back())


static func _check_outcome(s: Dictionary) -> void:
	for p in s.people:
		if p.hp:
			continue
		var hauling: bool = p.job in Cart.LOADS and s.map.carts[p.job].has("trail")
		if p.job in Cart.LOADS:
			Cart.disband(s, s.map.carts[p.job])
		else:
			return_cargo(s, p)
		if s.rally and not mobile_troops(s):
			s.rally = false
		s.losses += 1
		var message: String = p.name + (" died of hunger" if p.hunger >= 2 * meal(s) else " fell in battle")
		if hauling:
			message += "  ·  Cart left on the road"
		announce(s, message, "hurt")
	s.people = s.people.filter(func(p): return p.hp > 0)
	if not s.hearth.hp or not s.hero.hp or not s.people:
		s.status = "lost"
		s.sounds.append("lose")
	elif s.day > nights(s) and not s.endless and not s.enemies:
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
	var trips := Hunting.update(s, s.hearth and hunting_safe(s)) if s.campaign else {}
	for p in s.people:
		feed_and_work(s, p, STEP, trips)
	if not s.hearth:
		return
	# Move each crew once, after both settlers have eaten.
	for cart in s.map.get("carts", {}).values():
		if cart.has("pusher"):
			Cart.work(s, cart, STEP)
	_schedule(s)
	ripen_plants(s)
	Fishing.update_schools(s)
	_update_weather(s)
	if s.day >= 2 and (not s.map.has("carts") or not s.clock):
		Cart.reveal(s)
	_travelers(s)
	var fighting: bool = not s.enemies.is_empty()
	fight(s, STEP)
	if s.campaign and fighting and not s.enemies:
		s.quietUntil = s.elapsed + QUIET_TIME
	advance_research(s)
	_check_outcome(s)
