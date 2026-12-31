extends "res://sim/crossing.gd"

const FORECASTS = {
	"clear": "The clouds part", "rain": "Rain quickens the harvest",
	"scattered": "A few clouds drift over the valley",
	"cloudy": "Clouds gather over the valley",
	"storm": "Thunder rolls over the valley", "snow": "Snow falls on the pines",
}
const ASH_FORECASTS = {
	"clear": "Smoke clears over the rift", "scattered": "Smoke rises from the fissures",
	"cloudy": "Ash clouds hide the sun", "cinders": "Cinder blooms open for %ds  ·  Gather in Work" % BLOOM_SECONDS,
}
const COAST_FORECASTS = {
	"clear": "Sunlight on the strand", "scattered": "Sea clouds drift inland",
	"rain": "Rain quickens the harvest", "gale": "Gale  ·  Salvage planks and gather mussels in Work",
}
const FROST_FORECASTS = {
	"clear": "The peaks gleam in the sun", "scattered": "Clouds drift over the ice",
	"cloudy": "Clouds veil the peaks", "snow": "Snowfall  ·  Fish bite twice as fast",
}
const STILL = {"x": 0.0, "y": 0.0}
const CONSOLE_RAIDS = {"S": 3, "M": 6, "L": 10, "XL": 16, "XXL": 28}
const CONSOLE_MIGRANTS = {"": 0, "1": 1, "2": 2}


static func forecasts(map: Dictionary) -> Dictionary:
	if is_riverlands(map):
		return Riverlands.FORECASTS
	if is_frostmere(map):
		return FROST_FORECASTS
	if is_coast(map):
		return COAST_FORECASTS
	return ASH_FORECASTS if is_ashlands(map) else FORECASTS


static func _event_due(s: Dictionary, deadline: float) -> bool:
	if s.elapsed + 0.000001 < maxf(deadline, s.get("quietUntil", 0.0)):
		return false
	return not raiding(s) and not raid_imminent(s)


static func _next_weather(s: Dictionary) -> String:
	# Rebuild the shuffled forecast from the saved front, without consuming gameplay rolls.
	var order := forecasts(s.map).keys()
	var first := "cinders" if is_ashlands(s.map) else "rain"
	if is_coast(s.map):
		first = "gale"
	elif is_frostmere(s.map):
		first = "snow"
	elif is_riverlands(s.map):
		first = "storm"
	var index: int = s.front % order.size()
	var batch: int = s.front - index
	var draw := random_stream(hash([s.seed, batch]))
	if not batch:
		order.erase(first)
	for i in range(order.size() - 1, 0, -1):
		var j := floori(draw.call() * (i + 1))
		var swap: String = order[i]
		order[i] = order[j]
		order[j] = swap
	if not batch:
		order.push_front(first)
	# If two batches meet on the same weather, exchange the first two draws.
	if order[index] == s.weather:
		return order[1 if index == 0 else index - 1]
	return order[index]


static func gale_soon(s: Dictionary) -> bool:
	return is_coast(s.map) and s.nextWeather - s.elapsed <= 30.0 and _next_weather(s) == "gale"


static func salmon_soon(s: Dictionary) -> bool:
	return is_riverlands(s.map) and s.nextWeather - s.elapsed <= 30.0 and _next_weather(s) == "storm"


static func _update_weather(s: Dictionary) -> void:
	if _event_due(s, s.nextWeather):
		s.previousWeather = s.weather
		s.weatherSince = s.elapsed
		s.weather = _next_weather(s)
		if s.weather == "cinders" or s.previousWeather == "cinders":
			set_blooms(s, s.weather == "cinders")
		if s.weather == "gale":
			for i in s.map.renewableIndices:
				var node: Dictionary = s.map.nodes[i]
				if node.kind in SALVAGE and not worker(s, node):
					node.amount = SALVAGE[node.kind]
		s.front += 1
		var span := WEATHER_DURATION.y - WEATHER_DURATION.x + 1
		s.nextWeather = s.elapsed + WEATHER_DURATION.x + floori(random(s) * span)
		s.quietUntil = s.elapsed + QUIET_TIME
		announce(s, forecasts(s.map)[s.weather], "move")
		if s.has("beacon") and s.day == 1 and s.front == 1 and s.weather == "gale":
			announce(s, FIRST_FLARE, "arrival")
	if s.weather == "cinders":
		var ticks := roundi((s.elapsed - s.weatherSince) / STEP)
		if ticks == roundi(BLOOM_SECONDS / STEP):
			set_blooms(s, false)
		if ticks % roundi(60.0 / STEP) == 0 and hunting_safe(s):
			spawn_wildlife(s, Rect2(), true)
	if s.weather == "storm" and weather_blend(s) == 1 and random(s) < STEP / THUNDER_INTERVAL:
		s.lightning = 0.32
		s.sounds.append("thunder")
	s.lightning = maxf(0, s.lightning - STEP)


static func _start_day(s: Dictionary) -> void:
	s.day += 1
	s.clock = 0.0
	var fire: Dictionary = s.hearth
	if fire.level < 3 and s.day in HEARTH_UPGRADES:
		fire.level += 1
		fire.maxHp += 45
		heal(fire, 70)
		effect(s, "ring", fire, fire, "#ffe599", 1)
	var message := "Dawn  ·  Day %d  ·  Hearth level %d" % [s.day, fire.level]
	var food := bonus(s, Tech.BOUNTY)
	if food:
		s.stock.food += food
		message += "  ·  +%d food" % food
	spawn_wildlife(s, _spawn_view(s))
	for id: String in Cart.LANDMARKS:
		var cart: Dictionary = Cart.LOADS[id]
		if s.day == cart.day:
			message += "  ·  " + cart.name + " on map"
	announce(s, message, "dawn", 4)
	if s.has("beacon"):
		beacon_dawn(s)


static func _day_waves(s: Dictionary) -> Array:
	if crossing_tonight(s):
		return crossing_waves()
	var total: int = RAID_SIZES[mini(s.day, NIGHTS) - 1] + maxi(0, s.day - NIGHTS)
	var flank := floori(total * 0.25) if s.day in [5, 10, 14] else 0
	var first := floori((total - flank) * 0.5)
	var boss: bool = s.day >= NIGHTS and (s.day - NIGHTS) % 5 == 0
	var waves := [
		{"time": DUSK, "count": first},
		{"time": SECOND_WAVE, "count": total - first - flank, "boss": boss},
	]
	if flank:
		waves.append({"time": FLANK_WAVE, "count": flank})
	if s.day >= 4 and (s.day - 4) % 7 in [0, 3]:
		waves.push_front({"time": DUSK * (0.45 + random(s) * 0.1), "count": 3})
	return waves


static func trigger_raid(s: Dictionary, immediate := false, size := "S") -> String:
	if size not in CONSOLE_RAIDS:
		return "Choose a raid size  ·  " + " / ".join(CONSOLE_RAIDS.keys())
	if not s.hearth:
		return "Light the hearth first"
	var count: int = CONSOLE_RAIDS[size]
	if immediate:
		var before: int = s.enemies.size()
		spawn_raid(s, count)
		if s.enemies.size() == before:
			return "No clear approach"
		announce(s, "Attack wave started")
		return ""
	if raid_imminent(s):
		return "A raid is already approaching"
	if s.clock + RAID_WARNING + STEP >= CYCLE:
		return "Wait until dawn to trigger a raid"
	s.waves.push_front({"time": s.clock + RAID_WARNING, "count": count, "consoleSize": size})
	return ""


static func _schedule(s: Dictionary) -> void:
	if not s.clock and (not crossing_tonight(s) or not s.waves):
		# A console raid can be queued before the first tick of the day.
		s.waves.append_array(_day_waves(s))
	s.clock += STEP
	s.elapsed += STEP
	if s.day == NIGHTS and s.has("beacon") and not s.beacon.committed:
		if s.clock + 0.000001 >= TIDE_ORDER_LIMIT and s.clock - STEP + 0.000001 < TIDE_ORDER_LIMIT:
			close_crossing(s)
	if s.clock >= CYCLE - 0.000001:
		# Let the final fight finish before offering the first endless dawn.
		if s.day == NIGHTS and (s.enemies or crossing_tonight(s)):
			s.clock = CYCLE
		else:
			_start_day(s)
	# Prepare the march even when no one is on watch.
	if s.map.has("generator") and raid_imminent(s):
		s.waves[0].positions = raid_positions(s)
		_prepare_march(s, s.waves[0].positions, s.waves[0].get("landing", false))
	if s.waves and s.clock + (0.000001 if crossing_tonight(s) else 0.0) >= s.waves[0].time:
		var wave: Dictionary = s.waves.pop_front()
		spawn_raid(s, wave.count, wave.get("boss", false), wave.get("positions", []), wave.get("landing", false))


static func _visitor_origin(s: Dictionary, start: Dictionary, count: int, toward: Vector2) -> Dictionary:
	var view := _spawn_view(s)
	var accepts := func(x: float, y: float) -> bool:
		if _length(x - s.hearth.x, y - s.hearth.y) < 18 * TILE:
			return false
		for i in count:
			var px: float = x - i * TILE
			if view.has_point(Vector2(px, y)) or not land(s.map, px, y):
				return false
		return true
	return landmark_site(s.map, start, accepts, 0, toward)


static func _arrive(s: Dictionary, migrants := 0) -> void:
	# Only the approach direction draws from the shared raid and weather stream.
	var draw := random_stream(s.rng ^ s.seed)
	var roll: float = draw.call()
	# Keep the introductory worker and save any fare for the first full party.
	var inn := Tavern.find(s) if s.visitorsResolved else {}
	var bonus_chance := Tavern.appeal(inn) * Tavern.CHANCE
	if not migrants:
		migrants = 2 if s.visitorsResolved and roll >= 1.0 - PAIR_CHANCE - bonus_chance else 1
	var roles: Array[String] = []
	for i in migrants:
		var role := ""
		if s.visitorsResolved and draw.call() < VETERAN_CHANCE + bonus_chance:
			role = "guard" if draw.call() < 0.5 else "archer"
		roles.append(role)
	var offer := {}
	var stall := -1
	if inn and inn.brew == "beer":
		roles.append("bard")
	elif inn and draw.call() >= 1.0 - Tavern.MERCHANT_CHANCE:
		offer = Tavern.offer(s.stock)
		if offer:
			stall = _stall(s, inn)
			if stall >= 0:
				roles.append("merchant")
	var count := roles.size()
	var toward := Vector2.from_angle(random(s) * TAU)
	var origin := _visitor_origin(s, s.hearth, count, toward)
	s.quietUntil = s.elapsed + QUIET_TIME
	if not origin:
		return

	for i in count:
		var visitor := actor("visitor", {"x": origin.x - i * TILE, "y": origin.y}, 1)
		# Reserve the name and trade now so guests can be chosen in any order.
		visitor.id = s.nextId
		s.nextId += 1
		visitor.variant = i
		visitor.waiting = false
		visitor.role = roles[i]
		if visitor.role == "bard":
			visitor.variant = BARD_SPOT
			inn.brew = ""
		elif visitor.role == "merchant":
			visitor.variant = stall
			visitor.merge(offer)
			visitor.cooldown = Tavern.UNFOLD
		s.visitors.append(visitor)
	if inn:
		inn.fare.clear()
	if not raid_imminent(s) and _lookouts(s):
		s.sounds.append("arrival")


static func trigger_migrants(s: Dictionary, size := "") -> String:
	if size not in CONSOLE_MIGRANTS:
		return "Choose 1 or 2 migrants"
	if not s.hearth:
		return "Light the hearth first"
	if Boar.active(s):
		return "Defeat the Great Boar first"
	if s.visitors:
		return "Wait for the travelers to leave"
	_arrive(s, CONSOLE_MIGRANTS[size])
	if not s.visitors:
		return "No clear approach"
	var count: int = s.visitors.size()
	post_news(s, "1 traveler on the way" if count == 1 else "%d travelers on the way" % count, "arrival")
	return ""


static func trigger_hunter(s: Dictionary) -> String:
	if not s.hearth:
		return "Light the hearth first"
	if s.map.has("carts") and s.map.carts.has("boar"):
		return "The Great Boar is dead"
	if Boar.active(s):
		return "The Great Boar is already here"
	if s.visitors:
		return "Wait for the travelers to leave"
	# Leave room ahead of the boar for the hunter and both fleeing animals.
	var sites := _approach(s, [["boar", 0, 312]], s.clock)
	if not sites:
		return "No clear approach"
	Boar.start(s, sites[0])
	return ""


static func _visitor_goal(destination: Dictionary, variant: int) -> Dictionary:
	var spot: Vector2i = VISITOR_SPOTS[variant]
	return {"x": destination.x + spot.x, "y": destination.y + spot.y}


static func _return_hunter(s: Dictionary, destination: Dictionary) -> void:
	var goal := _visitor_goal(destination, 0)
	if not land(s.map, goal.x, goal.y):
		return
	var origin := _visitor_origin(s, goal, 1, Vector2.ZERO)
	if not origin:
		return
	var hunter := actor("visitor", origin, UNITS.archer.health)
	hunter.id = s.watchOwed.id
	hunter.brotherId = s.nextId
	s.nextId += 1
	hunter.role = "archer"
	hunter.waiting = false
	s.visitors.append(hunter)
	s.erase("watchOwed")
	s.quietUntil = s.elapsed + QUIET_TIME


static func _travelers(s: Dictionary) -> void:
	var inn := Tavern.find(s)
	if inn and inn.has("song") and inn.cooldown <= 0.000001:
		Tavern.finish_song(s, inn)
	var earlier := Tavern.appeal(inn) * Tavern.EARLIER if s.visitorsResolved else 0
	var destination: Dictionary = inn if inn else s.hearth
	if s.visitors.is_empty() and not night(s) and s.clock >= 5:
		var deadline: float = minf(DUSK, s.waves[0].time) if s.waves else DUSK
		var clear_window: bool = deadline - s.clock >= 75
		if s.has("watchOwed") and clear_window and not crossing_tonight(s) and _event_due(s, s.watchOwed.due):
			_return_hunter(s, destination)
			if not s.visitors:
				return
		elif s.day >= 3 and s.clock >= 60 and clear_window and not s.map.carts.has("boar") \
				and _event_due(s, 0) and distance(s.hero, s.hearth) <= BUILD_RADIUS:
			trigger_hunter(s)
		if not s.visitors and _event_due(s, s.nextVisitor - earlier):
			_arrive(s)
	if Boar.active(s):
		return
	for visitor in s.visitors:
		if visitor.waiting:
			if visitor.role == "merchant":
				visitor.cooldown = maxf(0, visitor.cooldown - STEP)
			continue
		var goal := _visitor_goal(destination, visitor.variant)
		visitor.waiting = walk(s.map, visitor, goal, 60 * STEP, 0)
		if visitor.waiting and not s.has("visitorsLeaveAt"):
			s.visitorsLeaveAt = s.elapsed + CYCLE
			if visitor.has("brotherId"):
				announce(s, "%s is back. The boar scar still shows." % settler_name(visitor.id), "arrival", 5)

	if s.autoWelcome and s.visitors and free_beds(s) > 0:
		for visitor in waiting(s):
			if not visitor.role:
				welcome(s, visitor, true)

	if s.has("visitorsLeaveAt") and s.elapsed + 0.000001 >= s.visitorsLeaveAt:
		var who := "The travelers"
		if s.visitors.size() == 1:
			var last: Dictionary = s.visitors[0]
			if last.has("hunter"):
				welcome(s, last, false)
				return
			if last.has("brotherId"):
				settle_watch(s, last, "release_debt")
				return
			who = "The " + last.role if last.role in ["bard", "merchant"] else settler_name(last.id)
		announce(s, who + (" moved on" if inn else " moved on after waiting a day"), "back")
		while s.visitors:
			_resolve_visit(s, s.visitors.back())


static func _check_outcome(s: Dictionary) -> void:
	for p: Dictionary in s.people:
		if p.hp:
			continue
		var hauling: bool = p.job in Cart.LOADS and p.job not in Cart.OUTBOUND and s.map.carts[p.job].has("trail")
		if p.job in Cart.LOADS:
			Cart.disband(s, s.map.carts[p.job])
		else:
			return_cargo(s, p)
			if p.has("storage"):
				var depot := Depot.station(s, p)
				if depot.has("remaining"):
					Depot.pause_site(s, depot)
				else:
					Depot.stop(s, depot)
		update_rally(s)
		s.losses += 1
		var message: String = p.name + (" died of hunger" if p.hunger >= 2 * MEAL else " fell in battle")
		if hauling:
			message += "  ·  Cart left on the road"
		elif p.has("storage"):
			message += "  ·  Restaff Storage"
		announce(s, message, "hurt")
	s.people = _survivors(s.people)
	var lost: bool = not s.hearth.hp or not s.hero.hp or not s.people
	if not lost and crossing_tonight(s) and s.clock >= CYCLE:
		lost = s.beacon.departed < FAMILIES.size()
		if not lost and not s.enemies:
			_start_day(s)
	if lost:
		s.status = "lost"
		s.sounds.append("lose")
	elif s.day > NIGHTS and not s.endless and not s.enemies:
		s.status = "won"
		s.sounds.append("win")


static func _pickup_trips(s: Dictionary) -> Dictionary:
	var safe: bool = s.hearth and hunting_safe(s)
	var pickups := Hunting.update(s, safe)
	if not safe:
		return {}
	if Tech.FISHING in s.tech and not is_ashlands(s.map):
		Fishing.add_pickups(s, pickups)
	if Tech.TOOLCRAFT in s.tech:
		for hut in s.buildings:
			if hut.kind == "woodcutter_hut" and hut.amount and not worker(s, hut):
				pickups.append(hut)

	# Until pickup, a player order can take any idle settler off the trip.
	var trips := {}
	var free := idle(s) if pickups else []
	for pickup: Dictionary in pickups:
		var person: Variant = nearest(pickup, free)
		if not person:
			break
		trips[person.id] = pickup
		free.erase(person)
	return trips


static func step(s: Dictionary, input: Dictionary = STILL) -> void:
	if s.status != "playing":
		return
	s.messageTime = maxf(0, s.messageTime - STEP)
	var expired := false
	for fx: Dictionary in s.effects:
		fx.life -= STEP
		expired = expired or fx.life <= 0
	if expired:
		s.effects = s.effects.filter(func(fx): return fx.life > 0)
	for a: Dictionary in [s.hero] + s.people + s.buildings + s.enemies:
		a.hit = maxf(0, a.get("hit", 0) - STEP)
		a.attack = maxf(0, a.get("attack", 0) - STEP)
		a.cooldown = maxf(0, a.cooldown - STEP)
		a.boost = maxf(0, a.boost - STEP)

	for piece in s.map.structures.values():
		if piece.get("hit", 0) > 0:
			piece.hit = maxf(0, piece.hit - STEP)

	move_hero(s, input, STEP)
	if not s.altar.discovered and distance(s.hero, s.altar) <= sight_radius(s, s.hero):
		s.altar.discovered = true
	if s.sites:
		staff_sites(s)
	var trips := _pickup_trips(s)
	for p in s.people:
		feed_and_work(s, p, STEP, trips)
	if not s.hearth:
		return
	# Move each crew once, after both settlers have eaten.
	for site in s.sites.values():
		if site.kind == "storage":
			advance_storage(s, site, STEP)
	for building in s.buildings:
		if building.kind == "storage":
			advance_storage(s, building, STEP)
	for cart in s.map.get("carts", {}).values():
		if not cart.has("pusher") or not Cart.work(s, cart, STEP, tool_speed(s)):
			continue
		var puller: Dictionary = worker(s, cart)
		effect(s, "ring", puller, puller, "#ffda80")
		Cart.disband(s, cart, true)
		if cart.id in Cart.OUTBOUND:
			deliver_beacon_cart(s, cart.id)
		else:
			Cart.deliver(s, cart)
	_schedule(s)
	ripen_plants(s)
	Fishing.update_schools(s)
	_update_weather(s)
	if s.day >= 2 and (not s.map.has("carts") or not s.clock):
		Cart.reveal(s)
	_travelers(s)
	if is_ashlands(s.map) and not s.enemies:
		var phase := roundi(s.clock / STEP) % roundi(Crab.INTERVAL / STEP)
		if phase == roundi(Crab.FIRST_VISIT / STEP) and hunting_safe(s):
			Crab.emerge(s)
	var fighting := raiding(s)
	fight(s, STEP, input)
	if fighting and not raiding(s):
		s.quietUntil = s.elapsed + QUIET_TIME
	advance_research(s)
	if s.has("beacon") and not s.endless:
		advance_crossing(s)
	_check_outcome(s)
