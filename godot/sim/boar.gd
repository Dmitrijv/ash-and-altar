extends "res://sim/state.gd"

const HEALTH = 200
const WINDUP = 1.1
const RUN = 168.0
const STUN = 2.2
const FLEEING_ANIMALS = 2


static func active(s: Dictionary) -> bool:
	return s.enemies and s.enemies[0].kind == "boar"


static func start(s: Dictionary, site: Dictionary) -> void:
	var boar := actor("boar", site, HEALTH)
	boar.facing = 1 if site.x < s.hearth.x else -1
	boar.stun = 0.0
	boar.cooldown = 7.5
	# Keep the boar first even when the console starts a chase mid-raid.
	s.enemies.push_front(boar)

	# Stagger the runners along one dry route, even on a winding shore.
	var parents: PackedInt32Array = _hearth_paths(s).parents
	var cell := _index(s.map, site.x, site.y)
	while distance(site, cell_center(s.map, cell)) < 208 and cell != parents[cell]:
		cell = parents[cell]
	var hunter := actor("visitor", cell_center(s.map, cell), UNITS.archer.health)
	hunter.hp = 24
	hunter.id = s.nextId
	s.nextId += 1
	hunter.role = "archer"
	hunter.hunter = true
	hunter.waiting = false
	hunter.cooldown = 1.6
	s.visitors.append(hunter)
	for i in FLEEING_ANIMALS:
		for step in 2:
			cell = parents[cell]
		var animal := add_animal(s, cell_center(s.map, cell), herd_size(s.map) + i, hash([s.seed, "boar", i]))
		animal.fleeing = true
	announce(s, "A boar is chasing a wounded hunter!  ·  Intercept it", "boar", 6)


static func hunter_fell(s: Dictionary) -> void:
	s.visitors.clear()
	announce(s, "The hunter fell  ·  Protect the hearth", "hurt", 5)


static func fallen(s: Dictionary, boar: Dictionary) -> void:
	if not s.map.has("carts"):
		s.map.carts = {}
	s.map.carts.boar = {
		"kind": "cart", "id": "boar", "x": boar.x, "y": boar.y, "amount": 1, "rolled": 0.0
	}
	if s.visitors:
		s.visitors[0].attack = 0.0
		s.visitors[0].hit = 0.0
	var result := "Hunter saved" if s.visitors else "Boar slain"
	announce(s, result + "  ·  Send two settlers to haul the boar", "gather", 6)


static func _stop(s: Dictionary, boar: Dictionary, seconds: float) -> void:
	boar.erase("charge")
	boar.stun = seconds
	boar.cooldown = seconds + 1.25
	boar.moving = false
	effect(s, "ring", boar, boar, "#ffc077")
	s.sounds.append("crash")


static func _rush(s: Dictionary, boar: Dictionary, targets: Array) -> void:
	var charge: Dictionary = boar.charge
	var stride := minf(180 * STEP, charge.left)
	var previous := _index(s.map, boar.x, boar.y)
	var x: float = boar.x + charge.dx * stride
	var y: float = boar.y + charge.dy * stride
	if not land(s.map, x, y, Travel.HOSTILE):
		var barrier: Variant = s.map.structures.get(_index(s.map, x, y))
		if barrier:
			_damage(barrier, 28)
			if not barrier.hp:
				remove_barrier(s, barrier)
		_stop(s, boar, STUN)
		return
	boar.x = x
	boar.y = y
	boar.moving = true
	charge.left -= stride
	var cell := _index(s.map, x, y)
	var index: int = s.map.nodeByCell[cell]
	if cell != previous and index >= 0:
		var tree: Dictionary = s.map.nodes[index]
		if tree.kind == "wood" and tree.amount:
			_stop(s, boar, STUN)
			return

	for b in s.buildings:
		if distance(boar, b) > 24:
			continue
		if b.kind == "fire":
			_damage(b, 28)
			_stop(s, boar, 0.6)
			return
		if not charge.smashed:
			charge.smashed = true
			b.hit = 0.35
			effect(s, "ring", b, b, "#ff995e")
			s.sounds.append("crash")
			if s.stock.wood:
				s.stock.wood -= 1
				announce(s, BUILDINGS[b.kind].name + " struck  ·  1 timber for repairs", "")

	for p in targets:
		if not p.hp or p.get("dash", 0) > 0 or manning_deck(s, p) or distance(boar, p) > 20:
			continue
		_damage(p, 18)
		# Cart crews, fishermen and praying priests have fixed positions in saves.
		if p.kind != "settler" and not p.has("prayerSlot"):
			for i in 5:
				slide(s.map, p, charge.dx * 5, charge.dy * 5)
			p.erase("dest")
		if p.kind == "visitor" and not p.hp:
			hunter_fell(s)
		_stop(s, boar, 0.6)
		return
	if charge.left <= 0:
		_stop(s, boar, 0.8)


static func pursue(s: Dictionary, boar: Dictionary, targets: Array, halted: bool) -> void:
	boar.moving = false
	boar.stun = maxf(0, boar.stun - STEP)
	if halted or boar.stun > 0 or boar.attack > 0:
		return
	if boar.has("charge"):
		_rush(s, boar, targets)
		return

	var prey: Dictionary = s.visitors[0] if s.visitors else s.hearth
	var blocker: Variant = nearest(boar, targets, 78)
	if blocker:
		prey = blocker
	if boar.cooldown > 0 or distance(boar, prey) > 112 or not _clear(s.map, boar, prey, Travel.BREACH):
		walk(s.map, boar, prey, 52 * STEP, 24, s)
		return
	var aim := Vector2(prey.x - boar.x, prey.y - boar.y).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2(boar.facing, 0)
	boar.facing = -1 if aim.x < 0 else 1
	boar.attack = WINDUP
	boar.charge = {"dx": aim.x, "dy": aim.y, "left": RUN, "smashed": false}
	boar.erase("dest")
	s.sounds.append("boar")
