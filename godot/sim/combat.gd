extends "res://sim/abilities.gd"

const Boar = preload("res://sim/boar.gd")
const Crab = preload("res://sim/crab.gd")
const DEFENSE_COLORS = {"forge": "#ff8548", "shrine": "#e8a7ff"}
const HERALD_RADIUS = 110
const SECOND_WAVE = DUSK + 35
const FLANK_WAVE = SECOND_WAVE + 12
const BOW_DRAW = 0.06
const ARROW_SPEED = 540.0
const ARROW_FADE = 0.05
const GUARD_KNOCKBACK_SPEED := 60.0
const KNOCKBACK_DRAG := 900.0

# Unit, lateral offset and distance behind the lead rank, in world pixels.
const SCOUTS = [["wolf", 0, 0], ["wraith", 0, 48], ["wolf", 0, 144]]
const PACK = [["wolf", -65, 0], ["wolf", 65, 0], ["husk", 0, 36], ["wolf", 0, 88]]
const PAIRS = [["wolf", -48, 0], ["wolf", 48, 0], ["wolf", 48, 112], ["husk", -48, 112]]
const CHARGE = [
	["wolf", 0, 0], ["herald", 0, 58], ["wolf", -65, 32], ["wolf", 65, 32],
	["husk", 0, 108], ["wolf", -40, 96], ["wolf", 40, 96], ["wraith", 0, 144],
]
const SIEGE = [
	["husk", -32, 0], ["husk", 32, 0], ["wraith", -64, 48], ["wraith", 64, 48],
	["husk", 0, 64], ["wolf", -32, 132], ["wolf", 32, 132], ["wraith", 0, 100],
]
const SKIRMISH = [
	["wraith", 0, 0], ["wolf", 76, 8], ["wolf", -76, 8], ["husk", 0, 60],
	["wolf", -64, 96], ["wolf", 64, 96], ["wraith", -32, 128], ["wraith", 32, 128],
]
const ESCORT = [
	["brute", 0, 0], ["herald", 0, 72], ["husk", -68, 132],
	["wraith", 68, 132], ["wolf", -68, 0], ["wolf", 68, 0],
]


static func _formation(s: Dictionary, time: float, boss: bool, count: int) -> Array:
	var pattern := PACK
	if boss:
		pattern = ESCORT
	elif time < DUSK:
		pattern = SCOUTS
	elif time >= FLANK_WAVE:
		pattern = PACK
	elif time >= SECOND_WAVE:
		if s.day < HERALD_NIGHT:
			pattern = SCOUTS if s.day == 1 else PAIRS
		else:
			pattern = SIEGE if s.day % 2 == 0 else SKIRMISH
	elif s.day >= HERALD_NIGHT:
		pattern = CHARGE
	var group := pattern.slice(0, count)
	for i in count - pattern.size():
		group.append(["wolf" if i % 2 else "wraith", (i % 5 - 2) * 28, 168 + floori(i / 5.0) * 36])
	return group


static func _spawn_view(s: Dictionary) -> Rect2:
	# Keep approach timing independent of the player's zoom.
	const VIEW := Vector2(1280, 720)
	var x := clampf(s.hero.x - VIEW.x / 2, -48, s.map.cols * TILE - VIEW.x + 48)
	var y := clampf(s.hero.y - VIEW.y / 2 - 10, -135, s.map.rows * TILE - VIEW.y + 100)
	return Rect2(Vector2(x, y), VIEW).grow_individual(48, 36, 48, 72)


# Compare the direction attackers actually enter sight and the length of their march.
static func _approach_score(s: Dictionary, front: Dictionary, paths: PackedInt32Array, preferred: Vector2) -> float:
	var offset := Vector2(front.x - s.hearth.x, front.y - s.hearth.y)
	var march := offset.length()
	if not _clear(s.map, front, s.hearth):
		var cell := _index(s.map, front.x, front.y)
		var cols: int = s.map.cols
		march = 0.0
		while paths[cell] != cell:
			cell = paths[cell]
			if cell < 0:
				return -INF
			march += TILE
			if offset.length() > TOWER_SIGHT:
				offset = Vector2((cell % cols + 0.5) * TILE - s.hearth.x,
					(floori(cell / float(cols)) + 0.5) * TILE - s.hearth.y)
	return preferred.dot(offset.normalized()) * 520.0 - march * 0.55 - maxf(0, march - 852) * 3.0


static func _approach(s: Dictionary, formation: Array, time: float) -> Array:
	var visible := _spawn_view(s)
	var hearth := Vector2(s.hearth.x, s.hearth.y)
	# Forecasts use a private bearing so weather and travelers cannot shift them.
	var phase := int(time >= DUSK) + int(time >= SECOND_WAVE)
	var start := random({"rng": s.seed ^ (20855 * s.day + 873 * phase)}) * TAU
	if time >= FLANK_WAVE:
		start += PI
	var preferred := Vector2.from_angle(start)
	var paths := PackedInt32Array()
	if s.map.has("generator"):
		paths = _hearth_paths(s).parents
	var best := []
	var best_score := -INF
	for radius: int in [444, 492, 564, 660, 756, 852]:
		for i in 16:
			var outward := Vector2.from_angle(start + i * TAU * 5 / 16)
			var front := hearth + outward * radius
			if visible.has_point(front):
				continue
			var positions := []
			for rank: Array in formation:
				var pos: Vector2 = front + outward * rank[2] + outward.orthogonal() * rank[1]
				if visible.has_point(pos) or not land(s.map, pos.x, pos.y) or s.map.structures.has(_index(s.map, pos.x, pos.y)):
					break
				positions.append({"x": pos.x, "y": pos.y})
			if positions.size() > best.size():
				best = positions
			if positions.size() != formation.size():
				continue
			if paths:
				var score := _approach_score(s, positions[0], paths, preferred)
				if score > best_score:
					best_score = score
					best = positions
			elif _clear(s.map, positions[0], s.hearth):
				return positions
		# Prefer a short detour around water to a distant straight run.
		if not paths and best.size() == formation.size() and radius >= 492:
			return best

	if best.size() == formation.size():
		return best

	# Tight shores can break up a formation. Once the lead site is known,
	# later ranks only rule out more sites, so one search keeps the same order.
	if not best:
		var lead := landmark_site(s.map, s.hearth, func(x: float, y: float) -> bool:
			return not visible.has_point(Vector2(x, y))
		)
		if not lead:
			return best
		best.append(lead)
	if best.size() < formation.size():
		landmark_site(s.map, best[0], func(x: float, y: float) -> bool:
			var site := {"x": x, "y": y}
			if not visible.has_point(Vector2(x, y)) and not nearest(site, best, 18):
				best.append(site)
			return best.size() == formation.size()
		)
	return best


static func raid_imminent(s: Dictionary) -> bool:
	if not s.waves or not s.waves[0].count:
		return false
	var wave: Dictionary = s.waves[0]
	var seconds := DUSK_WARNING if wave.time == DUSK else RAID_WARNING
	return wave.time - s.clock <= seconds


static func raid_positions(s: Dictionary) -> Array:
	var wave: Dictionary = s.waves[0]
	var positions: Array = wave.get("positions", [])
	var view := _spawn_view(s)
	if not positions or positions.any(func(p: Dictionary) -> bool: return view.has_point(Vector2(p.x, p.y))):
		var formation := _formation(s, wave.time, wave.get("boss", false), wave.count)
		positions = _approach(s, formation, wave.time)
	return positions


static func _on_watch(s: Dictionary, p: Dictionary) -> bool:
	if p.hp <= 0 or not on_post_duty(s, p):
		return false
	if p.kind != "guard":
		return manning_deck(s, p)
	var tower := assigned_post(s, p)
	return tower.get("kind") in TOWERS and distance(p, tower) <= POST_RADIUS


static func _lookouts(s: Dictionary) -> Array:
	return s.people.filter(func(p: Dictionary) -> bool: return _on_watch(s, p))


static func lookout_report(s: Dictionary) -> Dictionary:
	if not s.hearth:
		return {}
	var raid := raid_imminent(s)
	var group: Array
	if not raid:
		if not s.visitors:
			return {}
		group = s.visitors.filter(func(v: Dictionary) -> bool: return not v.waiting)
		# Bearings swing rapidly as guests circle the fire to take their places.
		if not group or nearest(s.hearth, group, sight_radius(s, s.hearth)):
			return {}

	var lookouts := _lookouts(s)
	if not lookouts:
		return {}
	if raid:
		# Use the scheduled approach, even between ticks while the camera interpolates.
		var wave: Dictionary = s.waves[0]
		group = wave.positions if wave.has("positions") else raid_positions(s)
		if not group:
			return {}

	const BEARINGS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	var front: Dictionary = group[0]
	var offset := Vector2(front.x - s.hearth.x, front.y - s.hearth.y)
	var direction: String = BEARINGS[roundi(offset.angle() / (TAU / BEARINGS.size()))]
	var subject := "Raider" if raid else "Migrant"
	if front.has("hunter"):
		subject = "Hunter"
	if group.size() > 1:
		subject += "s"
	return {"lookout": nearest(front, lookouts), "raid": raid, "text": "%s %s!" % [subject, direction]}


static func spawn_raid(s: Dictionary, count: int, boss: bool = false, positions: Array = []) -> void:
	if count <= 0:
		return
	var formation := _formation(s, s.clock, boss, count)
	if not positions:
		positions = _approach(s, formation, s.clock)
	for i in positions.size():
		var kind: String = formation[i][0]
		s.enemies.append(actor(kind, positions[i], UNITS[kind].health))

	if not boss and positions.size() >= 2 and formation[1][0] == "herald" and _lookouts(s):
		s.sounds.append("herald")


static func heralds(enemies: Array) -> Array:
	var banners := []
	for e: Dictionary in enemies:
		if e.kind == "herald" and e.hp > 0:
			banners.append(e)
	return banners


static func herald_near(banners: Array, wolf: Dictionary) -> bool:
	if wolf.kind != "wolf" or wolf.hp <= 0:
		return false
	for enemy: Dictionary in banners:
		if distance(enemy, wolf) <= HERALD_RADIUS:
			return true
	return false


static func use_skill(s: Dictionary, slot: int, input: Dictionary = {}) -> String:
	if s.status != "playing":
		return ""
	if not s.hearth:
		return "Light the hearth first"
	return cast(s) if slot == 2 else hero_skill(s, slot, input)


static func cast(s: Dictionary) -> String:
	var h: Dictionary = s.hero
	if h.power > 0:
		return "Power returns in %ds" % ceili(h.power)
	var def := hero_data(s)
	h.power = def.skills[2].cooldown
	var altar := hero_altar(s)
	match h.kind:
		"warden":
			_wildheart(s, altar)
		"ember":
			_overfire(s, altar)
	if h.kind != "cantor":
		effect(s, "power", h, h, def.color, 0.65)
		if altar:
			effect(s, "power", altar, altar, def.color, 0.65)
	_trigger_common_altars(s)
	var mana := bonus(s, Tech.VESPERS)
	if mana:
		for p in s.people:
			if p.kind == "priest":
				_restore_mana(p, mana)
	s.sounds.append("toll" if h.kind == "cantor" else "power")
	return ""


static func altar_strength(s: Dictionary, kind: String) -> int:
	if kind == "mercy_altar":
		return BUILDINGS.mercy_altar.health + bonus(s, Tech.OFFERINGS, "healing")
	return BUILDINGS.wrath_altar.damage + bonus(s, Tech.OFFERINGS, "damage")


static func _trigger_common_altars(s: Dictionary) -> void:
	for b in s.buildings:
		if b.kind not in COMMON_ALTARS:
			continue
		var stats: Dictionary = BUILDINGS[b.kind]
		effect(s, "ring", b, b, stats.color, 0.5)
		if b.kind == "mercy_altar":
			for p in [s.hero] + s.people:
				if p.hp > 0 and p.hp < p.maxHp and distance(b, p) <= COMMON_ALTAR_RADIUS:
					heal(p, altar_strength(s, b.kind))
					effect(s, "ring", p, p, stats.color)
		elif b.kind == "wrath_altar":
			var target: Variant = nearest(b, s.enemies, COMMON_ALTAR_RADIUS)
			if target:
				_impact(s, b, target, altar_strength(s, b.kind), stats.color, true)


static func _wildheart(s: Dictionary, altar: Dictionary) -> void:
	for p in [s.hero] + s.people:
		if _in_power(s, altar, p):
			heal(p, 55)
	for b in s.buildings:
		if not _in_power(s, altar, b):
			continue
		if b.kind == "farm":
			b.boost = maxf(b.boost, 14.0)
		if b.kind == "fire" and Tech.LEGACY in s.tech:
			heal(b, 60)


static func _overfire(s: Dictionary, altar: Dictionary) -> void:
	for p in [s.hero] + s.people:
		if not _in_power(s, altar, p):
			continue
		if Tech.LEGACY in s.tech:
			heal(p, 50)
		p.boost = 10.0
	for b in s.buildings:
		if b.kind not in ["farm", "fishery", "mill", "woodcutter_hut", "quarry"] and b.kind not in ALTARS and _in_power(s, altar, b):
			b.boost = 14.0
	for e in s.enemies:
		if _in_power(s, altar, e):
			_damage(e, 40)


static func dodge_cooldown(s: Dictionary) -> float:
	return Tech.NODES[Tech.FEATHER].cooldown if Tech.FEATHER in s.tech else 2.0


static func dodge(s: Dictionary, input: Dictionary) -> String:
	var h: Dictionary = s.hero
	if h.dodge > 0:
		return ""
	var n := _length(input.x, input.y)
	h.dx = input.x / n if n else h.facing
	h.dy = input.y / n if n else 0
	h.dash = 0.19
	h.dodge = dodge_cooldown(s)
	return ""


static func move_hero(s: Dictionary, input: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	h.power = maxf(0, h.power - dt)
	h.dodge = maxf(0, h.dodge - dt)
	if h.dash > 0:
		h.dash = maxf(0, h.dash - dt)
		slide(s.map, h, h.dx * dt * 244, h.dy * dt * 244)
		return
	var speed := 88 * multiplier(s, Tech.STRIDE)
	var facing: int = h.facing
	slide(s.map, h, input.x * dt * speed, input.y * dt * speed)
	if h.attack > 0:
		h.facing = facing


static func _impact(s: Dictionary, attacker: Dictionary, target: Dictionary, power: float, color: String, ranged: bool) -> String:
	_damage(target, power)
	if attacker.get("role", attacker.kind) == "archer":
		# Resolve damage now, but let the arrow arrive before the hit flash.
		var span := Vector2(target.x - attacker.x, target.y - attacker.y + deck_height(s, attacker))
		var delay := BOW_DRAW + maxf(STEP, span.length() / ARROW_SPEED)
		target.hit += delay
		effect(s, "arrow", attacker, target, color, delay + ARROW_FADE)
		var arrow: Dictionary = s.effects.back()
		arrow.facing = attacker.facing
		arrow.target = target
		return "bow"
	effect(s, "bolt" if ranged else "slash", attacker, target, color, 0.18 if ranged else 0.22)
	return "shoot" if ranged else "hit"


static func attack_duration(attacker: Dictionary) -> float:
	return 0.45 if attacker.has("hunter") else 0.25


static func _wind_up(attacker: Dictionary, target: Dictionary, stats: Dictionary) -> void:
	attacker.attack = attack_duration(attacker)
	attacker.cooldown = stats.delay / (1.75 if attacker.boost > 0 else 1.0)
	attacker.facing = -1 if target.x < attacker.x else 1


static func _strike(s: Dictionary, attacker: Dictionary, target: Dictionary, stats: Dictionary, power: float, color: String) -> bool:
	if attacker.cooldown > 0:
		return false
	_wind_up(attacker, target, stats)
	var sound := _impact(s, attacker, target, power, color, stats.range > 45)
	var hurt: bool = (is_same(target, s.hero) and not s.hero.dash) or is_same(target, s.hearth)
	s.sounds.append("hurt" if hurt else sound)
	return true


static func _defend(s: Dictionary, b: Dictionary) -> void:
	var stats: Dictionary = BUILDINGS[b.kind]
	if not stats.has("range") or b.cooldown > 0:
		return
	var radius := defense_range(s, b.kind)
	if b.kind == "grove":
		for p in [s.hero] + s.people:
			if distance(p, b) > radius or p.hp >= p.maxHp:
				continue
			heal(p, 6)
			effect(s, "ring", p, p, "#86ffb5")
		b.cooldown = stats.delay
		return

	var target: Variant = nearest(b, s.enemies, radius)
	if not target:
		return
	var color: String = DEFENSE_COLORS[b.kind]
	_strike(s, b, target, stats, stats.damage, color)
	if b.kind == "forge":
		if magma_forge(s.map, b):
			b.cooldown /= 1.0 + MAGMA_HASTE / 100.0
		for e in s.enemies:
			if not is_same(e, target) and distance(e, target) < 38:
				_damage(e, 13)
		effect(s, "ring", target, target, color)


static func posted_troop(s: Dictionary, post: Dictionary, slot: String) -> Dictionary:
	for p in s.people:
		if p.hp > 0 and p.get("post") == post.id and POST_SLOTS[post.kind][p.kind] == slot:
			return p
	return {}


static func free_troops(s: Dictionary, kind: String) -> Array:
	return s.people.filter(func(p): return p.kind == kind and p.hp > 0 and not p.has("post"))


static func toggle_rally(s: Dictionary) -> String:
	if s.rallyAll:
		return "Hold Rally to restore orders"
	var troops := troop_counts(s)
	if not troops.total:
		return "Train or enlist soldiers first"
	if not troops.free:
		return "Hold Rally to call posted troops"
	s.rally = not s.rally
	var count := "1 soldier" if troops.free == 1 else "%d soldiers" % troops.free
	announce(s, count + (" rallied to you" if s.rally else " guarding the hearth"))
	return ""


static func post_troop(s: Dictionary, post: Dictionary, troop: Dictionary) -> String:
	var issue := post_error(s, post)
	if issue:
		return issue
	var slots: Dictionary = POST_SLOTS[post.kind]
	if troop.get("kind") not in slots or not free_troops(s, troop.kind).any(func(p): return is_same(p, troop)):
		return "Troop unavailable"
	if posted_troop(s, post, slots[troop.kind]):
		return "Recall the current troop first"
	troop.post = post.id
	update_rally(s)
	announce(s, troop.name + " posted at the " + BUILDINGS[post.kind].name)
	return ""


static func recall_troop(s: Dictionary, post: Dictionary, slot: String) -> String:
	var issue := post_error(s, post)
	if issue:
		return issue
	var troop := posted_troop(s, post, slot)
	if not troop:
		return "No troops posted here"
	if troop.carrying:
		Hunting.drop_kill(s, troop)
	troop.erase("post")
	announce(s, troop.name + " rejoins the troops")
	return ""


static func post_radius(s: Dictionary, kind: String, tower_kind := "tower") -> int:
	if kind == "guard":
		return POST_RADIUS
	var extra := RUNE_TOWER_RANGE_BONUS if tower_kind == "rune_tower" else TOWER_RANGE_BONUS
	return UNITS[kind].range + extra + _far_sight(s) + bonus(s, Tech.HIGH_GROUND)


static func boosted_confidence(s: Dictionary, guard: Dictionary) -> bool:
	if guard.kind != "guard" or not on_post_duty(s, guard):
		return false
	var tower := assigned_post(s, guard)
	if tower.get("kind") not in TOWERS or distance(guard, tower) > POST_RADIUS:
		return false
	var crew := posted_troop(s, tower, "deck")
	return not crew.is_empty() and manning_deck(s, crew)


static func spell_mana(s: Dictionary, priest: Dictionary, spell: Dictionary) -> int:
	if manning_deck(s, priest) and assigned_post(s, priest).kind == "rune_tower":
		return roundi(spell.mana * (100 - RUNE_TOWER_MANA_DISCOUNT) / 100.0)
	return spell.mana


static func needs_prayer(s: Dictionary, p: Dictionary) -> bool:
	if p.has("prayerSlot") or p.mana <= 0:
		return true
	# A Priest with Heal off may have mana left but no affordable spell.
	var enabled := false
	for level in CHAPEL_LEVELS:
		if not p.autocast.get(level.spell.id, false):
			continue
		enabled = true
		if p.mana >= spell_mana(s, p, level.spell):
			return false
	return enabled


static func prayer_slots(s: Dictionary) -> Array[int]:
	var occupied: Array[int] = []
	for p in s.people:
		if p.kind == "priest" and p.hp > 0 and p.has("prayerSlot"):
			occupied.append(p.prayerSlot)
	return occupied


static func prayer_spot(church: Dictionary, slot: int) -> Dictionary:
	var offset: Vector2i = CHAPEL_LEVELS[slot].spot
	return {"x": church.x + offset.x, "y": church.y + offset.y}


static func _pray(s: Dictionary, p: Dictionary, dt: float) -> void:
	if not p.has("prayerSlot"):
		var church := chapel(s)
		var occupied := prayer_slots(s)
		if occupied.size() == church.level:
			walk(s.map, p, church, 55 * dt, PRAYER_WAIT_RADIUS)
			return
		var slot := 0
		while slot in occupied:
			slot += 1
		# Travelling and waiting priests never reserve a slot.
		if not walk(s.map, p, prayer_spot(church, slot), 55 * dt, 0):
			return
		p.prayerSlot = slot
	var rate := PRAYER_RATE + bonus(s, Tech.DEVOTION)
	_restore_mana(p, rate * dt)


static func _restore_mana(p: Dictionary, amount: float) -> void:
	p.mana = minf(UNITS.priest.mana, p.mana + amount)
	if p.mana >= UNITS.priest.mana:
		p.erase("prayerSlot")


static func spell_health(s: Dictionary, spell: Dictionary) -> int:
	return spell.health + bonus(s, Tech.KINDNESS)


static func _can_cast(s: Dictionary, priest: Dictionary, spell: Dictionary) -> bool:
	return priest.autocast.get(spell.id, false) and priest.mana >= spell_mana(s, priest, spell)


static func _cast_healing(s: Dictionary, priest: Dictionary, allies: Array, reach: int) -> bool:
	var target := {}
	var lowest := 1.0
	var wounded := []
	for ally: Dictionary in allies:
		if is_same(ally, priest) or ally.hp <= 0 or ally.hp >= ally.maxHp or distance(priest, ally) > reach:
			continue
		wounded.append(ally)
		var health: float = float(ally.hp) / ally.maxHp
		if health < lowest:
			lowest = health
			target = ally
	if not target:
		return false

	var spell: Dictionary
	if lowest <= 1.0 / 3 and _can_cast(s, priest, MERCY):
		spell = MERCY
	elif wounded.size() >= 2 and _can_cast(s, priest, HYMN):
		spell = HYMN
	elif _can_cast(s, priest, HEAL):
		spell = HEAL
	else:
		return false

	priest.moving = false
	_wind_up(priest, target, UNITS.priest)
	priest.mana -= spell_mana(s, priest, spell)
	var patients := wounded if spell == HYMN else [target]
	var amount := spell_health(s, spell)
	for patient in patients:
		heal(patient, amount)
		effect(s, spell.id, priest, patient, spell.color, 0.65)
		var fx: Dictionary = s.effects.back()
		fx.targetId = patient.get("id", 0)
		fx.facing = priest.facing
	return true


static func raiding(s: Dictionary) -> bool:
	# A lone crab on the bank should not halt work or delay travelers across the map.
	return s.enemies and (s.enemies.size() > 1 or s.enemies[0].kind != "crab")


static func hunting_safe(s: Dictionary) -> bool:
	return not night(s) and not raiding(s) and not raid_imminent(s)


static func prey_in_range(s: Dictionary, site: Dictionary) -> Array:
	var reach := Hunting.hut_radius(s) if site.kind == "hunting_hut" else post_radius(s, "archer")
	return s.wildlife.values().filter(func(d): return d.hp and distance(site, d) <= reach)


static func _hunt(s: Dictionary, p: Dictionary, post: Dictionary, dt: float) -> void:
	if p.attack > 0:
		return
	var roaming: bool = post.kind == "hunting_hut"
	if roaming and Hunting.retrieve(s, p, post, dt):
		return
	var animal: Variant = nearest(p, prey_in_range(s, post), Hunting.SPOT_RADIUS if roaming else INF)
	if roaming:
		if hut_loads(s, post).size() >= storage_capacity(s):
			fall_back(s, p, dt, post)
			return
		if not animal:
			Hunting.search(s, p, post, dt)
			return
		post.erase("search")
		if not walk(s.map, p, animal, 55 * dt, UNITS.archer.range):
			return
	if not animal or not _strike(s, p, animal, UNITS.archer, 1, "#ffefac"):
		return
	animal.moving = false
	if roaming:
		animal.hut = post.id


static func rallied(s: Dictionary, p: Dictionary) -> bool:
	return (s.rallyAll or (s.rally and not p.has("post"))) and p.kind in TROOPS


# Each side moves in turn. Its opponents stay in place until the next phase.
static func _combat_target(origin: Dictionary, targets: Array, xy: PackedFloat64Array, radius: int) -> Variant:
	if not xy:
		return null
	var index := AshKernels.nearest_index(xy, origin.x, origin.y, radius)
	if index < 0:
		return null
	if targets[index].hp:
		return targets[index]
	# A previous strike may have killed the closest target this tick.
	return nearest(origin, targets, radius)


static func _soldier(s: Dictionary, p: Dictionary, allies: Array, dt: float, positions: PackedFloat64Array) -> void:
	if p.kind == "priest":
		if p.attack > 0:
			return
		if needs_prayer(s, p):
			_pray(s, p, dt)
			return
	var stats: Dictionary = UNITS[p.kind]
	var post := assigned_post(s, p) if on_post_duty(s, p) else {}
	var tower: bool = post.get("kind") in TOWERS
	var stationed: bool = tower or post.get("kind") == "campfire"
	var on_deck: bool = tower and p.kind != "guard"
	if stationed and not walk(s.map, p, post, dt * 55, 0 if on_deck else POST_RADIUS):
		return
	var crab_near := false
	if p.kind == "archer" and (tower or post.get("kind") == "hunting_hut") and hunting_safe(s):
		var bow_range: int = post_radius(s, "archer") if tower else stats.range
		crab_near = s.enemies and distance(p, s.enemies[0]) <= bow_range
		if not crab_near:
			_hunt(s, p, post, dt)
			return
	if p.carrying:
		Hunting.drop_kill(s, p)

	var following := rallied(s, p)
	var anchor: Dictionary = post if stationed else (s.hero if following else s.hearth)
	var reach: int = post_radius(s, p.kind, post.kind) if on_deck else stats.range
	if p.kind == "priest":
		if p.cooldown <= 0 and _cast_healing(s, p, allies, reach):
			return
		if not on_deck:
			fall_back(s, p, dt, anchor)
		return

	# Measure from the post so a retreating raider cannot draw a defender away.
	var radius := maxi(POST_RADIUS, reach) if stationed else (105 if following else 158)
	var target: Variant = _combat_target(post if stationed else p, s.enemies, positions, radius)
	# Don't take a long detour around water to intercept a nearby raider.
	if stationed and not on_deck and target and not _clear(s.map, p, target):
		target = null
	if not target or (distance(p, anchor) > 180 and not crab_near):
		if not on_deck:
			fall_back(s, p, dt, anchor)
		return
	var speed := 49 * multiplier(s, Tech.DRILL)
	if not on_deck and not walk(s.map, p, target, dt * speed, reach):
		return
	if p.cooldown > 0:
		return

	var power: float = stats.damage * (1.5 if s.hero.kind == "warden" and Tech.OATH in s.tech else 1)
	power += bonus(s, Tech.STEEL)
	if tower:
		power += bonus(s, Tech.SENTINELS)
	elif following:
		power += bonus(s, Tech.WAR_HORN)
	if not _strike(s, p, target, stats, power, "#ffefac"):
		return
	if p.kind == "guard":
		_knock_back(target, Vector2(target.x - p.x, target.y - p.y), GUARD_KNOCKBACK_SPEED)
	if on_deck and post.level == 2:
		var others: Array = s.enemies.filter(func(e): return not is_same(e, target))
		var second: Variant = nearest(p, others, reach)
		if second:
			s.sounds.append(_impact(s, p, second, power, "#ffefac", true))


static func _king_target(s: Dictionary, king: Dictionary, reach: int) -> Dictionary:
	if distance(king, s.hearth) <= reach + 11:
		return s.hearth
	var defenders := [s.hero]
	for p in s.people:
		if p.kind == "guard":
			defenders.append(p)
	var blocker: Variant = nearest(king, defenders, reach)
	return blocker if blocker else s.hearth


static func _flee(s: Dictionary, hunter: Dictionary, boar: Dictionary) -> void:
	hunter.hit = maxf(0, hunter.hit - STEP)
	hunter.attack = maxf(0, hunter.attack - STEP)
	hunter.cooldown = maxf(0, hunter.cooldown - STEP)
	if not boar.hp:
		return
	if not hunter.cooldown and distance(hunter, boar) <= 185 and _clear(s.map, hunter, boar):
		_strike(s, hunter, boar, UNITS.archer, 5, "#ffefac")
		hunter.cooldown = 3.0
	if hunter.attack > 0:
		hunter.moving = false
		return
	var speed := 18 if fmod(s.elapsed, 0.6) < 0.2 else 39
	walk(s.map, hunter, s.hearth, speed * STEP, 26, s)


static func _has_barrier(map: Dictionary, start: Vector2, end: Vector2) -> bool:
	var left := floori(minf(start.x, end.x) / TILE)
	var right := floori(maxf(start.x, end.x) / TILE)
	var top := floori(minf(start.y, end.y) / TILE)
	var bottom := floori(maxf(start.y, end.y) / TILE)
	var structures: Dictionary = map.structures
	for y in range(top, bottom + 1):
		var row: int = y * map.cols
		for x in range(left, right + 1):
			var piece: Variant = structures.get(row + x)
			if piece and piece.kind not in BRIDGES:
				return true
	return false


static func _barrier_in_reach(map: Dictionary, enemy: Dictionary, target: Dictionary, reach: int) -> Dictionary:
	if not map.structures:
		return {}
	# Follow the next bend around terrain unless the victim is already in range.
	var aim := target
	if enemy.get("dest") == _index(map, target.x, target.y) and enemy.path and distance(enemy, target) > reach:
		aim = enemy.path.back()
	var start := Vector2(enemy.x, enemy.y)
	var span := (Vector2(aim.x, aim.y) - start).limit_length(reach)
	# Only sample near defenses. A line clipping a tile corner can miss it between samples.
	if not _has_barrier(map, start, start + span):
		return {}
	var steps := maxi(1, ceili(span.length() / 2.0))
	for step in range(steps + 1):
		var point := start + span * (float(step) / steps)
		var piece: Variant = map.structures.get(_index(map, point.x, point.y))
		if piece and piece.kind not in BRIDGES:
			return piece
	return {}


static func _incoming(s: Dictionary, victim: Dictionary, damage: float, altar: Dictionary) -> float:
	if victim.kind == "guard":
		damage *= 1.0 - bonus(s, Tech.SHIELDS) / 100.0
	if boosted_confidence(s, victim):
		damage *= 1.0 - CONFIDENCE / 100.0
	if altar and Tech.OATH in s.tech and victim.kind in TROOPS and distance(victim, altar) <= toll_radius(s):
		damage *= 0.75
	return damage


static func _telegraph(e: Dictionary, victim: Dictionary, stats: Dictionary) -> void:
	var center := victim
	var duration := 0.8
	var radius := 24
	if e.kind == "wraith":
		duration = 1.1
		radius = 32
	elif e.kind == "brute":
		var enraged: bool = e.hp * 2 <= e.maxHp
		center = e
		duration = 0.9 if enraged else 1.3
		radius = 68 if enraged else 52
		e.erase("slam")
	_wind_up(e, victim, stats)
	e.cooldown += duration
	e.attack = duration + 0.15
	# Snapshot the ground point. A defender who leaves the circle escapes.
	e.windup = {"x": center.x, "y": center.y, "radius": radius, "duration": duration, "left": duration}


static func _rupture(s: Dictionary, e: Dictionary, targets: Array, altar: Dictionary) -> void:
	var area: Dictionary = e.windup
	e.erase("windup")
	var damage := roundi(UNITS[e.kind].damage * (2.0 if e.kind == "husk" else 1.5))
	for victim: Dictionary in targets:
		if not victim.hp or distance(area, victim) > area.radius:
			continue
		_damage(victim, _incoming(s, victim, damage, altar))
		if victim.kind == "visitor" and not victim.hp:
			Boar.hunter_fell(s)
	if distance(area, s.hearth) <= area.radius:
		_damage(s.hearth, damage)
	effect(s, "rupture", area, area, "#ff7970", 0.4)
	s.effects.back().radius = area.radius
	s.sounds.append("crash" if e.kind == "brute" else "hit")


static func _wound(s: Dictionary, target: Dictionary, before: float) -> void:
	if target.hp < before:
		effect(s, "wound", target, target, "#ff7970", 0.55)
		s.effects.back().amount = roundi(before - target.hp)


static func _advance_knockback(map: Dictionary, e: Dictionary, dt: float) -> void:
	var velocity := Vector2(e.knockback.x, e.knockback.y)
	var facing: int = e.facing
	var x: float = e.x
	var y: float = e.y
	slide(map, e, velocity.x * dt, velocity.y * dt, Travel.HOSTILE)
	e.facing = facing
	e.moving = false
	e.erase("dest")

	if e.x == x:
		velocity.x = 0
	if e.y == y:
		velocity.y = 0
	velocity = velocity.move_toward(Vector2.ZERO, KNOCKBACK_DRAG * dt)
	if velocity.length_squared() < 0.0001:
		e.erase("knockback")
	else:
		e.knockback.x = velocity.x
		e.knockback.y = velocity.y


static func _survivors(actors: Array) -> Array:
	# Check after everyone has acted. A burrowing crab leaves during its own turn.
	for actor: Dictionary in actors:
		if actor.hp <= 0:
			return actors.filter(func(a: Dictionary) -> bool: return a.hp > 0)
	return actors


static func fight(s: Dictionary, dt: float, input: Dictionary = {}) -> void:
	advance_skills(s, dt)
	advance_primary(s, input, dt)
	var h: Dictionary = s.hero
	if not s.enemies:
		if distance(h, s.hearth) < 62:
			heal(h, dt * (3 + bonus(s, Tech.REST)))
		var recovery := bonus(s, Tech.REKINDLE)
		if recovery:
			heal(s.hearth, dt * recovery)

	for b in s.buildings:
		_defend(s, b)
	var allies: Array = [s.hero] + s.people
	if s.visitors and Boar.active(s):
		var hunter: Dictionary = s.visitors[0]
		_flee(s, hunter, s.enemies[0])
		allies.append(hunter)
	var positions := _positions(s.enemies)
	for p in s.people:
		if p.hp and p.kind != "settler":
			_soldier(s, p, allies, dt, positions)
	if not s.enemies:
		return

	var altar := hero_altar(s) if h.kind == "cantor" else {}
	var toll := toll_active(s)
	var hero_hp: float = h.hp
	var fire_hp: float = s.hearth.hp
	# A raider cannot follow a boat onto the lake.
	var targets := []
	for ally: Dictionary in allies:
		if not ally.has("voyage"):
			targets.append(ally)
	var victims := _positions(targets)
	var banners := heralds(s.enemies)
	for e: Dictionary in s.enemies:
		if not e.hp:
			s.kills += 1
			charge_ultimate(s)
			effect(s, "ring", e, e, "#ea9dae")
			if e.kind == "boar":
				Boar.fallen(s, e)
			elif e.kind == "crab":
				Crab.fallen(s, e)
			elif e.hit > HIT_FLASH:
				var ring: Dictionary = s.effects.back()
				ring.life += e.hit - HIT_FLASH
				ring.fallen = e
			continue
		var held: bool = e.get("snare", 0) > 0 or (toll and _in_toll(s, e, altar))
		if e.kind == "boar":
			Boar.pursue(s, e, targets, held)
			continue
		if e.has("knockback"):
			if held:
				e.erase("knockback")
			else:
				_advance_knockback(s.map, e, dt)
				# Replace pursuit for this tick without cancelling a swing or windup.
				held = true
		if e.get("stun", 0) > 0:
			e.moving = false
			e.erase("windup")
			e.attack = 0.0
			continue
		if e.has("windup"):
			e.windup.left -= dt
			if e.windup.left <= 0.000001:
				_rupture(s, e, targets, altar)
			continue
		var stats: Dictionary = UNITS[e.kind]
		var victim: Variant
		if e.kind == "crab":
			victim = Crab.forage(s, e, targets, held)
			if not victim:
				continue
		elif e.kind == "brute":
			victim = _king_target(s, e, stats.range)
		else:
			victim = _combat_target(e, targets, victims, maxi(68, stats.range))
		if not victim:
			victim = s.hearth
		var reach: int = stats.range + (11 if is_same(victim, s.hearth) else 0)
		var barrier := _barrier_in_reach(s.map, e, victim, stats.range)
		if barrier:
			e.moving = false
			_strike(s, e, barrier, stats, stats.damage, "#ff7970")
			if not barrier.hp:
				remove_barrier(s, barrier)
			continue
		if held:
			e.moving = false
			if distance(e, victim) > reach:
				continue
		else:
			var speed: float = stats.speed
			# March together from the outskirts, then slow to combat pace near camp.
			if is_same(victim, s.hearth):
				speed = lerpf(speed, 64.0, smoothstep(192, 264, distance(e, s.hearth)))
			if herald_near(banners, e):
				speed *= 1.35
			if not walk(s.map, e, victim, dt * speed, reach, s):
				continue

		if e.cooldown > 0:
			continue
		var slam: bool = e.kind == "brute" and (e.get("slam", false) or e.hp * 2 <= e.maxHp)
		if slam or e.kind in ["husk", "wraith"]:
			_telegraph(e, victim, stats)
			continue
		_strike(s, e, victim, stats, _incoming(s, victim, stats.damage, altar), "#ff7970")
		if e.kind == "brute":
			e.slam = true
		if victim.kind == "visitor" and not victim.hp:
			Boar.hunter_fell(s)
	_wound(s, h, hero_hp)
	_wound(s, s.hearth, fire_hp)
	s.enemies = _survivors(s.enemies)
