extends "res://sim/colony.gd"

const SCENT = 3
const FEED_TIME = 10.0
const TERRITORY = 6 * TILE
const FIRST_VISIT = 90
const INTERVAL = 120
const VISIT_TIME = 30.0
const EMERGE_TIME = 0.7


static func shore(map: Dictionary, root: Dictionary) -> Dictionary:
	var best := {}
	var score := INF
	for y in range(-SCENT, SCENT + 1):
		for x in range(-SCENT, SCENT + 1):
			var tiles := Vector2(x, y).length()
			if tiles > SCENT:
				continue
			var cell := _index(map, root.x + x * TILE, root.y + y * TILE)
			if cell < 0 or not walkable(map.tiles[cell]) or map.structures.has(cell) or not preferred_habitat(map, cell):
				continue
			var point := cell_center(map, cell)
			# Leave room for a visible approach even if the plant grows on the bank.
			var gap := absf(tiles - 2)
			if gap < score and _clear(map, point, root, Travel.HOSTILE):
				best = point
				score = gap
	return best


static func emerge(s: Dictionary) -> void:
	var camps: Array = [s.hero, s.hearth]
	for b in s.buildings:
		if b.kind in ["hunting_hut", "campfire"]:
			camps.append(b)
	var roots := []
	for i in s.map.renewableIndices:
		var node: Dictionary = s.map.nodes[i]
		if node.kind == "ashroot" and node.amount and not worker(s, node) and nearest(node, camps, 12 * TILE):
			roots.append(node)
	var draw := random_stream(hash([s.seed, roundi(s.elapsed), "crab"]))
	while roots:
		var root: Dictionary = roots.pop_at(floori(draw.call() * roots.size()))
		var bank := shore(s.map, root)
		if not bank:
			continue
		var crab := actor("crab", bank, UNITS.crab.health)
		crab.shore = bank
		crab.root = _index(s.map, root.x, root.y)
		crab.feeding = FEED_TIME
		crab.life = VISIT_TIME
		crab.facing = -1 if root.x < bank.x else 1
		s.enemies.append(crab)
		effect(s, "ring", bank, bank, "#ff9742", 0.8)
		announce(s, "Magma crab  ·  Drawn to ripe Ashroot", "spark")
		return


static func _bait(s: Dictionary, crab: Dictionary) -> Dictionary:
	# Uprooting or transplanting can replace the resource in this cell.
	var i: int = s.map.nodeByCell[crab.root]
	if i < 0:
		return {}
	var root: Dictionary = s.map.nodes[i]
	if root.kind != "ashroot" or not root.amount:
		return {}
	return root


static func forage(s: Dictionary, crab: Dictionary, targets: Array, held: bool) -> Variant:
	crab.life -= STEP
	if crab.life > VISIT_TIME - EMERGE_TIME:
		return null
	if crab.life <= 0 or night(s):
		crab.feeding = 0.0
	if crab.feeding > 0:
		var reach := 5 * TILE if crab.hp < crab.maxHp else 3 * TILE
		var victim: Variant = nearest(crab, targets, reach)
		if victim and distance(victim, crab.shore) <= TERRITORY and _clear(s.map, crab, victim, Travel.HOSTILE):
			return victim
	if held:
		crab.moving = false
		return null
	var root := _bait(s, crab)
	if root and crab.feeding > 0:
		if walk(s.map, crab, root, UNITS.crab.speed * STEP, 18):
			crab.feeding = maxf(0, crab.feeding - STEP)
			if not crab.feeding:
				lose_harvest(s, root)
				start_growth(s, root)
		return null
	crab.feeding = 0.0
	# If construction cuts off the bank, burrow away here.
	if not land(s.map, crab.shore.x, crab.shore.y, Travel.HOSTILE) \
			or walk(s.map, crab, crab.shore, UNITS.crab.speed * STEP) or crab.has("blocked"):
		effect(s, "ring", crab, crab, "#ff9742")
		crab.hp = 0
	return null


static func fallen(s: Dictionary, crab: Dictionary) -> void:
	var catch_site := actor("crab", crab, UNITS.crab.health)
	catch_site.id = "crab" + str(roundi(s.elapsed))
	catch_site.hp = 0
	catch_site.hit = crab.hit
	s.wildlife[catch_site.id] = catch_site
	announce(s, "Magma crab down  ·  A posted hunter can bring it to the hut", "gather")
