extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")
const Depot = Rules.Depot
const Tech = Rules.Tech


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_supply_lines, _orders, _construction, _dismiss, _route, _ambush]:
		var issue: Variant = check.call()
		if issue == null or issue:
			errors.append("Storage %s: %s" % [check.get_method(), issue])
	return errors


static func _settle() -> Dictionary:
	var s := Rules.create_game(471064, "warden", "valley", Rules.SMALL_MAP)
	Rules.build(s, "fire", s.hero)
	s.stock.cart = 1
	return s


static func _east(s: Dictionary, tiles: int) -> Dictionary:
	return {"x": s.hearth.x + tiles * Rules.TILE, "y": s.hearth.y}


static func _resource(s: Dictionary, tiles: int, kind: String, amount: int) -> Dictionary:
	var node := _east(s, tiles)
	node.kind = kind
	node.amount = amount
	node.id = "n" + str(Rules._index(s.map, node.x, node.y))
	s.map.nodes.append(node)
	Rules.index_resources(s.map)
	return node


static func _reload(s: Dictionary) -> Dictionary:
	return Saves.decode_run(Saves.encode_run(s))


static func _supply_lines() -> String:
	for size: Vector2i in [Rules.SMALL_MAP, Rules.LARGE_MAP]:
		var s := Rules.create_game(680522, "warden", "valley", size)
		var large := size == Rules.LARGE_MAP
		var woods := [12, 18, 24, 30, 30] if large else [12, 16, 20, 24, 24]
		var stone := [16, 25, 34, 43, 43] if large else [16, 22, 28, 34, 34]
		for i in woods.size():
			s.hero.x = s.altar.x
			s.hero.y = s.altar.y
			s = Rules.travel(s)
			if not s or s.arrival.number != i + 2:
				return "failed to cross on %s" % size
			var issue := _check_deposits(s, woods[i], stone[i])
			if issue:
				return "%s map %d: %s" % [size, i + 2, issue]
		var loaded := _reload(s)
		if not loaded or loaded.map != s.map or Rules.retry(loaded).map != s.map:
			return "lost later deposits on reload or retry"
	return ""


static func _check_deposits(s: Dictionary, wood_tiles: int, stone_tiles: int) -> String:
	var trees := 0
	var rocks := 0
	var forest := []
	var deposits := []
	for node: Dictionary in s.map.nodes:
		if node.kind not in ["wood", "stone"]:
			continue
		var tiles := Rules.distance(node, Rules.nearest(node, s.map.sites)) / Rules.TILE
		if node.kind == "wood":
			if tiles < wood_tiles:
				trees += 1
			else:
				forest.append(node)
		elif tiles < stone_tiles:
			rocks += 1
		else:
			deposits.append(node)
	if trees > 2 * maxi(1, 5 - s.arrival.number) or rocks != int(s.arrival.number == 2):
		return "unexpected local stock of %d trees and %d rocks" % [trees, rocks]
	for site: Dictionary in s.map.sites:
		var tree: Variant = Rules.find_work(s, "wood", site)
		var food: Variant = Rules.find_work(s, "forage", site)
		if not tree or not food or maxf(Rules.distance(site, tree), Rules.distance(site, food)) > 6 * Rules.TILE:
			return "missing starter timber or forage"
		for group: Array in [forest, deposits]:
			var target: Variant = Rules.nearest(site, group)
			if not target or Rules._trip_length(s.map, site, target) > 2 * Rules.distance(site, target):
				return "missing or circuitous supply route"

	if Rules.build(s, "fire", s.hero):
		return "blocked hearth"
	var plan := Rules.site_plan(s, "storage")
	for rock: Dictionary in deposits:
		for cell in Rules.neighbors(s.map, Rules._index(s.map, rock.x, rock.y)):
			var pos := Rules.cell_center(s.map, cell)
			if Rules.nearest(pos, forest, Depot.RADIUS) and not Rules.site_error(s, pos, "storage", plan):
				return ""
	return "no reachable Storage plot beside stone with timber in range"


static func _orders() -> String:
	var s := _settle()
	s.stock.erase("cart")
	s = _reload(s)
	if not s or s.stock.cart or not Rules.build(s, "storage", _east(s, 16)):
		return "an older journey should start with zero carts"
	s.tech = [Tech.TOOLCRAFT]
	if not Rules.tech_error(s, Tech.CARTWRIGHT) or not Rules.make_cart(s):
		return "bypassed Milling or Cartwright"
	s.tech.append(Tech.MILLING)
	if Rules.research(s, Tech.CARTWRIGHT):
		return "could not research after Milling"
	s.hearth.research.remaining = Rules.STEP
	Rules.advance_research(s)
	var wood: int = s.stock.wood
	if Rules.make_cart(s) or s.stock.wood != wood - Rules.Cart.COST.wood or s.stock.cart != 1:
		return "wrong cart cost or stock"
	s.stock.wood = 0
	if not Rules.make_cart(s) or s.stock.cart != 1 or s.stock.wood:
		return "crafted without timber"
	s.stock.wood = 10
	var stock: Dictionary = s.stock.duplicate()
	if not Rules.build(s, "storage", s.hearth) or s.stock != stock:
		return "charged for an occupied site"
	s.people.resize(1)
	if Rules.build(s, "storage", _east(s, 16)) != "Need two idle settlers" or s.stock != stock or s.sites:
		return "started or charged without both workers"
	s.stock.cart = -1
	return "negative cart count accepted" if _reload(s) else ""


static func _construction() -> String:
	var s := _settle()
	var pos := _east(s, 16)
	if Rules.site_rect(pos, "storage").size != Vector2.ONE * Rules.TILE or Rules.build_seconds("storage") != 10:
		return "Storage needs one tile and ten seconds to build"
	if Rules.in_build_range(s.buildings, pos) or Rules.build(s, "storage", pos):
		return "could not start outside the build area"
	var site: Dictionary = s.sites.values()[0]
	if s.stock.cart or s.stock.wood != 8 or Rules.idle(s).size() != 2 or Rules.distance(site.cart, s.hearth):
		return "expected one cart, four timber and two settlers at the hearth"
	for tick in 240:
		Rules.step(s)
	if not site.cart.has("trail") or not site.cart.rolled or site.remaining != Rules.build_seconds("storage"):
		return "started building before the crew brought the cart"
	s = _reload(s)
	if not s:
		return "lost the outbound crew"
	site = s.sites.values()[0]
	var x: float = site.cart.x
	if Rules.release(s, Rules.worker(s, site)) or Rules.idle(s).size() != 4 or not _reload(s):
		return "could not pause both builders on the road"
	if Rules.resume_site(s, site) or site.cart.x != x:
		return "resume should keep the cart where it stopped"
	for tick in 1200:
		Rules.step(s)
		if not s.sites:
			break
	s = _reload(s)
	if not s or s.sites or s.buildings.size() != 2 or Rules.idle(s).size() != 2:
		return "workers failed to build and stay posted"
	var b: Dictionary = s.buildings[1]
	if b.kind != "storage" or Depot.crew(s, b).size() != 2 or Rules.in_build_range(s.buildings, b):
		return "storage must keep its crew without extending build reach"
	for tick in 120:
		Rules.step(s)
	for p in Depot.crew(s, b):
		if Rules.distance(p, b) > 40 or p.job != b.id:
			return "storage crew drifted back to the hearth"
	return ""


static func _dismiss() -> String:
	var s := _settle()
	s.people.resize(2)
	Rules.build(s, "campfire", _east(s, 8), true)
	Rules.build(s, "storage", _east(s, 16), true)
	var b: Dictionary = s.buildings.back()
	if not Depot.dismiss(s, b) or Depot.staff(s, b):
		return "only a staffed post can send its crew home"

	var rock := _resource(s, 19, "stone", 10)
	Rules.assign(s, rock)
	var miner: Dictionary = Rules.worker(s, rock)
	for tick in 900:
		Rules.step(s)
		if miner.carrying:
			break
	if not miner.carrying:
		return "the miner never collected a bundle"
	if not Depot.dismiss(s, b) or Depot.crew(s, b).size() != 2:
		return "dismissal must wait for a carried bundle without releasing either worker"

	for tick in 180:
		Rules.step(s)
		if b.loads:
			break
	var goods := Depot.totals(b)
	var stone: int = s.stock.stone
	if not goods or miner.job != rock.id or Depot.dismiss(s, b) or Rules.worker(s, rock) or Depot.crew(s, b):
		return "dismissal should clear the post and unfinished orders"
	for p in s.people:
		if p.job != s.hearth.id or p.work or Rules.distance(p, b) > 40:
			return "dismissed workers must walk back from their current positions"

	for tick in 60:
		Rules.step(s)
	s = _reload(s)
	if not s:
		return "lost the crew or stored bundles on reload"
	b = s.buildings.back()
	if Rules.idle(s) or not Depot.staff(s, b):
		return "returning workers must finish walking before taking new work"
	for tick in 360:
		Rules.step(s)
	for p in s.people:
		if p.job or Rules.distance(p, s.hearth) > 40:
			return "dismissed settlers must return to the hearth past the campfire"
	if b.has("cart") or s.stock.stone != stone or Depot.totals(b) != goods or Depot.staff(s, b):
		return "stored goods must wait for a new crew"
	return ""


static func _route() -> String:
	var s := _settle()
	Rules.build(s, "campfire", _east(s, 8), true)
	Rules.build(s, "storage", _east(s, 16), true)
	var b: Dictionary = s.buildings.back()
	if b.kind != "storage" or Rules.idle(s).size() != 4 or Depot.staff(s, b):
		return "free build or staffing failed"
	var tree := _resource(s, 13, "wood", 2)
	var rock := _resource(s, 19, "stone", 10)
	if Rules.assign(s, tree) or Rules.assign(s, rock) or not Rules.worker(s, tree).has("storage") or not Rules.worker(s, rock).has("storage"):
		return "nearby orders bypassed the posted workers"
	var miner: Dictionary = Rules.worker(s, rock)
	var wood: int = s.stock.wood
	var stone: int = s.stock.stone
	var loaded := false
	for tick in 4500:
		Rules.step(s)
		if s.stock.wood != wood or s.stock.stone != stone:
			return "credited cargo before it reached a fire"
		if not loaded and b.loads and miner.carrying:
			loaded = true
			if not _reload(s):
				return "lost a local pickup or mixed load"
		if b.has("cart") and b.cart.rolled > 24:
			break
	if not loaded or not b.has("cart") or b.cart.dropoff != 1 or b.loads.size() != Depot.LOADS:
		return "did not leave full for the closer campfire"
	if not Depot.dismiss(s, b) or Depot.crew(s, b).size() != 2:
		return "dismissal must not strand a moving cart"
	if tree.amount or rock.amount <= 0 or miner.job != rock.id:
		return "lost an unfinished order when the cart filled"
	var goods := Depot.totals(b)
	var copy := _reload(s)
	if not copy:
		return "rejected loaded cart"
	b.cart.dropoff = 2
	if _reload(s):
		return "accepted delivery to Storage itself"
	s = copy
	b = s.buildings.back()
	for tick in 600:
		Rules.step(s)
		if not b.loads:
			break
	if b.loads or s.stock.wood != wood + goods.wood or s.stock.stone != stone + goods.stone or Rules.distance(b.cart, s.buildings[1]) > 19:
		return "did not unload once at the Forward Campfire"
	if not s.effects.any(func(fx): return fx.kind == "salvage" and fx.goods == goods):
		return "lost the mixed cargo during unloading"
	for tick in 150:
		Rules.step(s)
	s = _reload(s)
	if not s or not s.buildings.back().cart.has("trail"):
		return "lost the empty cart on its return"
	b = s.buildings.back()
	for tick in 5000:
		Rules.step(s)
		if s.stock.stone == stone + 10 and not b.has("cart"):
			break
	if s.stock.wood != wood + 2 or s.stock.stone != stone + 10 or b.loads or b.has("cart"):
		return "missed final partial load, duplicated delivery or lost return trip"
	for p in Depot.crew(s, b):
		if p.job != b.id or Rules.distance(p, b) > 55:
			return "crew did not return after finishing the order"
	return ""


static func _ambush() -> String:
	var s := _settle()
	Rules.build(s, "storage", _east(s, 16), true)
	var b: Dictionary = s.buildings.back()
	Depot.staff(s, b)
	for p in Depot.crew(s, b):
		p.x = b.x
		p.y = b.y
	b.loads.append({"kind": "stone", "amount": 1})
	var stone: int = s.stock.stone
	s.rng = 1972
	if Rules.send_storage(s, b) or b.cart.dropoff or not b.cart.has("ambush") or not Rules.send_storage(s, b):
		return "failed to send a partial cart to the hearth"
	var resumed := _reload(s)
	if not resumed:
		return "lost a pending ambush"
	for tick in 450:
		Rules.step(s)
		Rules.step(resumed)
		if s.enemies:
			break
	if not s.enemies or not resumed.enemies or s.enemies[0].kind != "wolf" or s.rng != resumed.rng:
		return "expected a deterministic ambush on the road"
	s.enemies.clear()
	Depot.crew(s, b)[0].hp = 0
	Rules.step(s)
	if b.cart.has("trail") or b.cart.has("pusher") or s.stock.stone != stone or not _reload(s):
		return "lost cargo or advanced a one-person cart"
	if Depot.staff(s, b):
		return "could not replace fallen hauler"
	for tick in 1800:
		Rules.step(s)
		if not b.has("cart"):
			break
	if b.has("cart") or s.stock.stone != stone + 1 or Depot.crew(s, b).size() != 2:
		return "replacement failed to recover the stranded cart"
	return ""
