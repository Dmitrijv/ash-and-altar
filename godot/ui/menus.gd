extends RefCounted

const Rules = preload("res://sim/rules.gd")
enum Tab { RESEARCH, WORK, PEOPLE }
const TABS = ["Research", "Work", "People"]
const BUILD_TABS = ["Buildings", "Fortifications"]
const GUIDE_TABS = ["Settling", "Survival", "Controls", "Combat"]
const DEFENSES = {
	"Walls": Rules.WALLS, "Gates": Rules.GATES, "Towers": Rules.TOWERS, "Bridges": Rules.BRIDGES
}
const CONSOLE_COMMANDS = {
	"raid": "Send raiders in %ds" % Rules.RAID_WARNING, "hunter": "Great Boar",
	"build": "Free build + all research", "wave": "Send raiders now",
	"migrants": "Send 1 or 2 migrants now",
}


static func tabs(panel: String, game: Dictionary = {}) -> Array:
	if panel == "guide":
		return GUIDE_TABS + ["Crossing"] if game.has("beacon") else GUIDE_TABS
	return BUILD_TABS if panel == "build" else TABS


static func nearby(s: Dictionary) -> Dictionary:
	if not s.hearth:
		if Rules.distance(s.hero, s.altar) <= Rules.INTERACT_REACH:
			return {"label": Rules.BUILDINGS.altar.name, "target": s.altar}
		return {"label": "Light the hearth"}
	var target: Variant
	var cart_reach: float = Rules.Cart.REACH
	for cart in s.map.get("carts", {}).values():
		var distance := Rules.distance(s.hero, cart)
		if cart.id not in Rules.Cart.OUTBOUND and cart.amount and distance <= cart_reach:
			target = cart
			cart_reach = distance
	if not target:
		var buildings: Array = s.buildings + s.sites.values()
		var sites: Array = [s.altar] + buildings
		if Rules.beacon_near(s) and not Rules.beacon_built(s) and not Rules.beacon_site(s):
			sites.append(Rules.beacon_position(s))
		for b in buildings:
			if b.kind == "mill":
				sites.append({"x": b.x + Rules.TILE, "y": b.y, "building": b})
		target = Rules.nearest(s.hero, sites, Rules.INTERACT_REACH)
		for piece in s.map.structures.values():
			if piece.kind in Rules.BRIDGES or Rules.distance(s.hero, piece) > 26:
				continue
			if not target or Rules.distance(s.hero, piece) < Rules.distance(s.hero, target):
				target = piece
		# Prefer a resource on ties.
		var reach := minf(Rules.GATHER_REACH, Rules.distance(s.hero, target)) if target else float(Rules.GATHER_REACH)
		var area := Rect2(s.hero.x - reach, s.hero.y - reach, reach * 2, reach * 2)
		for node in Rules.resources_in(s.map, area):
			if not Rules.node_present(node):
				continue
			var distance := Rules.distance(s.hero, node)
			if distance <= reach:
				reach = distance
				target = node
		# A parked guest shouldn't block a closer building or job.
		if s.visitors:
			var radius := minf(14, Rules.distance(s.hero, target)) if target else 35.0
			var guest: Variant = Rules.nearest(s.hero, Rules.waiting(s), radius)
			if guest:
				target = guest
	if not target:
		return {}
	target = target.get("building", target)
	var label: String
	if target.has("remaining"):
		label = Rules.BUILDINGS[target.kind].name
		if target.has("paused"):
			label = "Resume " + label
		elif Rules.worker(s, target):
			label = "Pause " + label + " construction"
		elif Rules.waiting_for_bridge(s, target):
			label += "  ·  Waiting for the next section"
		else:
			label += "  ·  Free a settler in People"
	elif target.kind in Rules.FORTIFICATIONS:
		label = "%s  ·  %d / %d" % [Rules.BUILDINGS[target.kind].name, target.hp, Rules.BUILDINGS[target.kind].health]
	elif target.kind == "visitor":
		if target.has("hunter") or target.has("brotherId"):
			label = "Speak to " + Rules.settler_name(target.id)
		else:
			label = "Speak to " + (target.role if target.role in ["bard", "merchant"] else "traveler")
	elif target.kind == "lighthouse":
		label = Rules.beacon_name(s)
	elif target.kind == "forge":
		label = "Sun Forge  ·  Tools and carts +%d%%" % Rules.forge_bonus(s.map, target)
	elif target.kind == "cart":
		label = Rules.Cart.LOADS[target.id].name
	elif target.kind == "storage":
		label = "Storage  ·  " + storage_status(s, target)
	elif target.kind in ["mill", "woodcutter_hut"]:
		label = Rules.BUILDINGS[target.kind].name + "  ·  Chop nearby timber"
		if target.kind == "woodcutter_hut" and target.amount:
			label += "  ·  %d timber waiting" % target.amount
	elif target.kind == "windmill":
		var pairs := Rules.windmill_pairs(s, target)
		label = "Windmill  ·  Staff wheat on opposite sides"
		if pairs:
			label = "Windmill  ·  %d wheat plots  ·  +%d%% growth" % [pairs.size(), Rules.windmill_bonus(pairs)]
	elif target.kind == "quarry":
		label = "Quarry  ·  %d stone left" % target.amount if target.amount else "Quarry exhausted"
	elif target.kind == "farm":
		label = "Plantation  ·  " + target.crop.capitalize()
		if target.crop == "wheat":
			var bonus := Rules.wheat_bonus(s, target)
			if bonus:
				label += "  ·  Windmill +%d%%" % bonus
	elif target.has("amount"):
		return {"target": target, "label": _gather_label(s, target) + "  ·  Hold for menu", "gather": true}
	else:
		label = Rules.BUILDINGS[target.kind].name
	return {"target": target, "label": label}


static func storage_status(s: Dictionary, depot: Dictionary) -> String:
	if Rules.Depot.crew(s, depot).size() < 2:
		return "Needs crew"
	if depot.has("cart"):
		if not depot.cart.has("dropoff"):
			return "Cart returning"
		return "Cart to hearth" if not depot.cart.dropoff else "Cart to campfire"
	return "%d / %d loads" % [depot.loads.size(), Rules.Depot.LOADS]


static func _gather_label(s: Dictionary, node: Dictionary) -> String:
	var person: Variant = Rules.worker(s, node)
	if person:
		return "Recall " + person.name
	if node.has("ripeAt"):
		return Rules.PLANTS[node.kind].name + "  ·  " + growth_label(s, node)
	if node.kind == "bloom":
		var title := resource_action(node.kind) if node.amount else "Cinder bloom"
		return title + "  ·  " + bloom_label(s, node)
	if node.kind in Rules.SALVAGE and not node.amount:
		return Rules.RESOURCES[node.kind].name + "  ·  Wait for the next gale"
	var label := resource_action(node.kind)
	if Rules.Depot.local_workers(s, node):
		label += " for Storage"
	if node.kind in Rules.PLANTS or node.kind in Rules.SALVAGE:
		label += "  ·  %d %s" % [node.amount, Rules.RESOURCES[Rules.cargo_kind(node.kind)].name.to_lower()]
	return label


static func growth_label(s: Dictionary, plant: Dictionary) -> String:
	return "Ripe in %ds" % maxi(0, ceili(plant.ripeAt - s.elapsed))


static func bloom_label(s: Dictionary, plant: Dictionary) -> String:
	if not plant.amount:
		return "Opens when cinders start falling"
	return "%d food  ·  Closes in %ds" % [plant.amount, Rules.bloom_time(s)]


static func resource_action(kind: String) -> String:
	if kind == "ashroot":
		return "Pick Ashroot shoots"
	var resource: Dictionary = Rules.RESOURCES[kind]
	return resource.verb + " " + resource.name.to_lower()


static func has_building(s: Dictionary, kind: String) -> bool:
	return s.buildings.any(func(b: Dictionary) -> bool: return b.kind == kind)


static func hungry(s: Dictionary) -> bool:
	return s.people.any(func(p: Dictionary) -> bool: return p.hunger >= Rules.MEAL)


static func objective(s: Dictionary) -> String:
	var ashlands := Rules.is_ashlands(s.map)
	if Rules.hunting_safe(s) and not Rules.idle_person(s):
		for animal: Dictionary in s.wildlife.values():
			if animal.hp or animal.has("hut") or Rules.Hunting.needs_hunter(animal) or Rules.worker(s, animal):
				continue
			var meat := "venison" if animal.kind == "deer" else "the " + String(animal.kind)
			return "Free a settler in People to bring home " + meat
		for hut: Dictionary in s.buildings:
			if hut.kind == "hunting_hut" and not Rules.posted_troop(s, hut, "hunter") and Rules.stored_food(s, hut):
				return "Free a settler in People to haul meat from the hut"
			if hut.has("fish") and not Rules.worker(s, hut) and Rules.stored_food(s, hut):
				return "Free a settler in People to haul fish from the hut"
			if hut.kind == "woodcutter_hut" and hut.amount and not Rules.worker(s, hut):
				return "Free a settler in People to haul timber to the hearth"
	if hungry(s):
		return "Hungry settlers! Forage, farm or hunt" if ashlands else "Hungry settlers! Forage, farm or fish"
	if Rules.night(s):
		return ""
	for site in s.sites.values():
		if not site.has("paused") and not Rules.worker(s, site) and not Rules.waiting_for_bridge(s, site):
			return "Free a settler in People to build the " + Rules.BUILDINGS[site.kind].name
	for site in s.sites.values():
		if site.has("paused"):
			return "Return to the " + Rules.BUILDINGS[site.kind].name + " site to resume construction"
		return ""
	if s.has("beacon") and s.day < Rules.NIGHTS and Rules.beacon_signals(s) > s.beacon.rescued:
		if s.beacon.pending or Rules.Cart.outbound(s):
			return ""
		return Rules.beacon_objective(s)
	if s.day > 1 or s.hearth.has("research"):
		return ""
	var has_food := false
	var staffed := false
	var has_hut := false
	for plot: Dictionary in s.buildings:
		if plot.kind == "hunting_hut":
			has_hut = true
			staffed = not Rules.posted_troop(s, plot, "hunter").is_empty()
		elif plot.kind in ["farm", "fishery"]:
			staffed = Rules.worker(s, plot) != null
		else:
			continue
		has_food = true
		if staffed:
			break
	if not has_food:
		if Rules.Tech.FARMING in s.tech:
			return "Build a plantation"
		if ashlands:
			if Rules.Tech.HUNTING in s.tech:
				return "Build a Hunter's Hut near lizards or rams on the map"
			if Rules.Tech.SUSTAINABLE_LIVING in s.tech:
				return "Research Farming or Hunting"
			return "Research Sustainable living  ·  Open Council to farm or hunt"
		if Rules.Tech.FISHING in s.tech:
			return "Build a Fisherman's Hut within 2 tiles of water"
		if Rules.Tech.SUSTAINABLE_LIVING in s.tech:
			return "Research Farming or Fishing"
		return "Research Sustainable living  ·  Open Council to farm or fish"
	if not staffed:
		if has_hut:
			if Rules.free_troops(s, "archer"):
				return "Post an archer at the Hunter's Hut"
			if not has_building(s, "archery"):
				return "Build an Archery Range to train a hunter"
			return "Train or recall an archer for the Hunter's Hut"
		return "Assign a farmer in Work" if ashlands else "Assign a farmer or fisherman in Work"
	if not s.buildings.any(func(b): return b.kind in Rules.TOWERS):
		return "Build a Watchtower to see farther at night"
	if not s.tech:
		return "Explore Research in the council"
	return ""


static func row(label: String, action: String, extra: Dictionary = {}) -> Dictionary:
	return {"name": label, "action": action, "issue": "", "detail": "", "cost": {}}.merged(extra, true)


static func prey_name(map: Dictionary) -> String:
	match map.get("biome"):
		"salt_coast": return "deer, seals and puffins"
		"ashlands": return "ash lizards and rams"
		"frostmere": return "deer and snow hares"
		"riverlands": return "deer and beavers"
	return "deer and pheasants"


static func construction(s: Dictionary, defenses := false, free_build := false) -> Array:
	var result := []
	var hero := Rules.hero_data(s)
	var prey := prey_name(s.map)
	var sections := DEFENSES if defenses else {
		"Food": ["farm", "windmill", "fishery", "hunting_hut"],
		"Military": ["tower", "barracks", "archery", "chapel"],
		"Settlement": ["house", "campfire", "tavern", "storage"],
		"Industry": ["woodcutter_hut", "mill", "quarry"] + ([hero.building] if hero.has("building") else []),
		"Faith": ["shrine", hero.altar] + Rules.COMMON_ALTARS,
	}
	for section: String in sections:
		for kind: String in sections[section]:
			if Rules.research_lock(s, kind):
				continue
			result.append(_building(s, kind, section, prey, free_build))

	if not defenses and not Rules.research_lock(s, "farm"):
		_saplings(s, result, free_build)
	return result


static func _building(s: Dictionary, kind: String, section: String, prey: String, free_build: bool) -> Dictionary:
	var definition: Dictionary = Rules.BUILDINGS[kind]
	var cost := Rules.build_cost(kind, free_build)
	var issue := Rules.build_error(s, kind, free_build)
	var detail: String = definition.text
	if definition.has("health"):
		detail = "%d health. " % definition.health + detail
	match kind:
		"barracks": detail = detail % Rules.troop_limit(s, "guard")
		"archery": detail = detail % Rules.troop_limit(s, "archer")
		"tower", "stone_tower": detail = detail % prey
		"rune_tower": detail = detail % [Rules.RUNE_TOWER_RANGE_BONUS, Rules.RUNE_TOWER_MANA_DISCOUNT]
		"hunting_hut": detail = detail % ("lizards, rams and fallen crabs" if Rules.is_ashlands(s.map) else prey)
		"campfire": detail = detail % (Rules.BUILD_RADII.campfire / Rules.TILE)
		"storage": detail = detail % (Rules.Depot.RADIUS / Rules.TILE)
		"forge":
			detail = detail % Rules.FORGE_BONUS
			if Rules.is_ashlands(s.map):
				detail += " Beside magma, +%d%%." % Rules.MAGMA_BONUS
		"chapel": detail = detail % Rules.troop_limit(s, "priest")
		"house": detail = detail % Rules.cottage_beds(s)
		"mill": detail = detail % Rules.Tech.NODES[Rules.Tech.MILLING].bonus
		"woodcutter_hut": detail = detail % [Rules.WOODCUTTER_BONUS, Rules.WOODCUTTER_RADIUS / Rules.TILE]
		"windmill": detail = detail % [Rules.WINDMILL_BONUS, Rules.FULL_WINDMILL_BONUS]
		"quarry": detail = detail % Rules.Tech.NODES[Rules.Tech.QUARRYING].bonus
		"mercy_altar", "wrath_altar": detail = detail % Rules.altar_strength(s, kind)
		"farm":
			var seconds := roundi(Rules.HARVEST_TIME / Rules.multiplier(s, Rules.Tech.IRRIGATION))
			detail = detail % [String.num(Rules.harvest(s)).trim_suffix(".0"), seconds]
	return row(definition.name, "place", {
		"section": section, "kind": kind, "detail": detail, "cost": cost, "issue": issue
	})


static func _saplings(s: Dictionary, result: Array, free_build: bool) -> void:
	for crop: String in Rules.PLANTS:
		var count: int = s.hearth.get("saplings", {}).get(crop, 0)
		if not count:
			continue
		var plant: Dictionary = Rules.PLANTS[crop]
		var description := "Opens for %ds at the next fall of cinders." % Rules.BLOOM_SECONDS
		if crop != "bloom":
			description = "Pick %d food after %ds." % [plant.food, plant.seconds]
		if crop == "ashroot":
			description += " Plant near magma to lure crabs."
		result.append(row("Plant " + Rules.RESOURCES[crop].name.to_lower(), "place", {
			"section": "Saplings", "kind": crop, "value": "× %d" % count,
			"detail": ("Plant on open ground. " if free_build else "Use one sapling on open ground. ") + description
		}))


static func build_sections(rows: Array) -> Dictionary:
	var groups := {}
	for i in rows.size():
		groups.get_or_add(rows[i].section, []).append(i)
	return groups


static func build_neighbor(rows: Array, index: int, direction: Vector2i) -> int:
	var groups := build_sections(rows)
	var section: String = rows[index].section
	var current: Array = groups[section]
	var column := current.find(index)
	if direction.x:
		return current[posmod(column + direction.x, current.size())]
	var next := posmod(groups.keys().find(section) + direction.y, groups.size())
	var choices: Array = groups.values()[next]
	return choices[mini(column, choices.size() - 1)]


static func departure(s: Dictionary) -> String:
	if not s.has("visitorsLeaveAt"):
		return ""
	var left := ceili(s.visitorsLeaveAt - s.elapsed - 0.000001)
	return "Leaving in %d:%02d" % [floori(left / 60.0), left % 60]


static func _auto_welcome(s: Dictionary) -> Dictionary:
	return row("Auto-accept workers", "toggle_welcome", {
		"kind": "visitor", "value": "On" if s.autoWelcome else "Off",
		"detail": "Workers join when a bed is free. You decide on veterans, songs and trades."
	})


static func work(s: Dictionary) -> Array:
	var result := []
	var idle := Rules.idle(s)
	var kinds := ["farm", "wood", "stone", "forage", "relic"]
	if Rules.is_coast(s.map):
		kinds.append_array(Rules.SALVAGE.keys())
	if not Rules.research_lock(s, "fishery"):
		kinds.append("fishery")
	if Rules.Tech.QUARRYING in s.tech:
		kinds.append("quarry")
	var targets := Rules.work_targets(s, kinds + ["bloom"] if Rules.bloom_time(s) else kinds)
	for kind: String in kinds:
		var target: Variant = targets[kind]
		var title: String
		var detail: String
		var unavailable := "No free sites"
		match kind:
			"planks", "mussels":
				title = resource_action(kind)
				var goods: String = Rules.RESOURCES[Rules.cargo_kind(kind)].name.to_lower()
				detail = "Gales bring %d %s per site. A Forward Campfire shortens the haul." % [Rules.SALVAGE[kind], goods]
				unavailable = "No free loads  ·  Gales bring more"
			"forage":
				var bloom: Variant = targets.get("bloom")
				if bloom and Rules.distance(s.hearth, bloom) <= 12 * Rules.TILE:
					target = bloom
				kind = target.kind if target else ("ashroot" if Rules.is_ashlands(s.map) else "berries")
				title = "Forage  ·  " + Rules.RESOURCES[kind].name if target else "Forage"
				detail = "Gather food from the nearest ripe plant."
				if kind == "bloom":
					detail = "Pick %d food in the next %ds. The trip home can finish later." % [target.amount, Rules.bloom_time(s)]
				elif kind == "ashroot":
					detail = "Pick shoots for %d food. Regrows in %ds. Visit the plant to dig up the root." % [Rules.PLANTS.ashroot.food, Rules.PLANTS.ashroot.seconds]
				elif target:
					detail = "Gather %d food from the nearest ripe bush. Ready again in %ds." % [target.amount, Rules.PLANTS[kind].seconds]
				unavailable = "No ripe plants available"
			"farm":
				title = "Tend plantation"
				detail = "Grow %s on the nearest free plot." % target.crop if target else "Keep one settler on each plot."
				detail += " Wildheart speeds up growth." if Rules.is_ashlands(s.map) else " Rain and Wildheart speed up growth."
				unavailable = "No free plantations"
			"fishery":
				title = "Go fishing"
				detail = "Fish from shore or by boat. If nobody can haul, fishers deliver when the hut fills."
				unavailable = "No free fishing huts"
			"quarry":
				title = "Work a quarry"
				detail = "Haul stone from the nearest free quarry."
				if target:
					detail = "%d stone left. Haul it until the quarry runs out." % target.amount
				unavailable = "No free quarries with stone"
			"wood":
				title = resource_action(kind)
				detail = "Fell a tree, split the log and carry the timber home."
				if has_building(s, "mill"):
					detail = "Workers bring in %d%% more timber when a Lumber Mill is closer." % Rules.bonus(s, Rules.Tech.MILLING)
				elif has_building(s, "woodcutter_hut"):
					detail = "Workers take timber to the nearest drop-off."
			_:
				title = resource_action(kind)
				detail = "Work the nearest free site. Goods count on delivery at the hearth or a campfire."
		var issue := ""
		if not target:
			issue = unavailable
		elif not idle and not Rules.Depot.local_workers(s, target):
			issue = "No idle settlers"
		result.append(row(title, "assign", {
			"kind": kind, "target": target, "detail": detail, "issue": issue
		}))
	if Rules.Tech.CARTWRIGHT in s.tech:
		result.append(row("Build a cart", "make_cart", {
			"kind": "cart", "detail": "Add one cart to stock. Use it to build Storage beyond the fires.",
			"cost": Rules.Cart.COST, "issue": Rules.missing(s, Rules.Cart.COST)
		}))
	var site := {}
	for kind: String in Rules.TROOPS:
		site = Rules.training_site(s, kind)
		if site:
			break
	result.append(row("Train troops", "train", {
		"kind": site.get("kind", "barracks"),
		"detail": "Train guards at the Barracks, archers at the Archery Range and priests at the Chapel.",
		"issue": "" if site else "Build a Barracks, Archery Range or Chapel"
	}))
	result.append(row("Mend hearth", "repair", {
		"kind": "fire", "detail": "Restore %d health to the hearth." % Rules.repair_amount(s), "cost": Rules.REPAIR,
		"issue": "Already at full health" if s.hearth.hp >= s.hearth.maxHp else Rules.missing(s, Rules.REPAIR)
	}))
	result.append(_auto_welcome(s))
	var guests := Rules.waiting(s)
	if guests:
		var title := "Meet traveler" if guests.size() == 1 else "Meet %d travelers" % guests.size()
		result.append(row(title, "visitor", {
			"kind": "visitor", "value": departure(s), "detail": "Meet the travelers waiting in your settlement."
		}))
	return result


static func roster(s: Dictionary) -> Array:
	var result := []
	for person: Dictionary in s.people:
		var job: Variant = Rules.employed_at(s, person) if person.job else null
		var dropoff: String = s.buildings[person.dropoff].kind if person.has("dropoff") else ""
		var soldier: bool = person.kind != "settler"
		var role: String = Rules.UNITS[person.kind].name if soldier else "Idle"
		if person.has("post"):
			role = "Hunter" if Rules.assigned_post(s, person).kind == "hunting_hut" else "Posted " + role.to_lower()
		elif job and s.sites.has(person.job):
			role = "Building " + Rules.BUILDINGS[job.kind].name
		elif job and job.kind in Rules.WILDLIFE:
			role = "%s  ·  +%d food" % [Rules.Tavern.DISHES[job.kind], person.load]
		elif job:
			match job.kind:
				"fire": role = "Returning to hearth"
				"farm": role = "Farmer"
				"fishery": role = "Fisherman" if person.job == job.id or person.has("fishery") else "Fish  ·  +%d food" % person.load
				"ashroot": role = "Digging Ashroot" if person.has("dig") else "Ashroot shoots"
				"cart": role = Rules.Cart.LOADS[job.id].name
				"storage": role = "Storage crew"
				"quarry": role = "Quarry  ·  %d stone left" % job.amount
				"woodcutter_hut": role = "%d timber to hearth" % person.load
				"wood":
					role = "Timber"
					if dropoff == "mill":
						role = "Timber to mill"
					elif dropoff == "woodcutter_hut":
						role = "Timber to hut"
				_: role = Rules.RESOURCES[job.kind].name
		var issue := ""
		if person.has("storage") and not s.sites.has(person.job):
			var depot := Rules.Depot.station(s, person)
			if depot.has("cart"):
				role = storage_status(s, depot)
				if Rules.Depot.crew(s, depot).size() == 2:
					issue = "Wait for the cart to return"
			elif person.carrying:
				issue = "Delivering to Storage"
			elif job.kind != "storage":
				role += " for Storage"
		elif job and job.kind == "cart" and job.id in Rules.Cart.OUTBOUND:
			role += " · To lighthouse" if job.has("trail") else " · Loading"
		elif job and job.kind == "cart" and job.has("trail"):
			issue = "Pushing cart home" if person.id == job.pusher else "Pulling cart home"
		elif dropoff == "campfire":
			issue = "Delivering to the campfire"
		elif person.carrying:
			var to_hut: bool = (soldier and Rules.Hunting.needs_hunter(job)) or (job.kind == "fishery" and person.job == job.id)
			issue = "Returning to the hut" if to_hut else "Returning with cargo"
		elif person.has("recall"):
			issue = "Rowing back to shore"
		elif not job and not soldier:
			issue = "Awaiting work"
		var hunger := "Starving" if person.hunger >= Rules.MEAL else "Fed"
		var detail := "%s  ·  %s  ·  %d/%d health." % [Rules.trade_name(person), hunger, ceili(person.hp), person.maxHp]
		if s.sites.has(person.job):
			detail += " Select to pause construction. Resume at the site."
		elif job and job.kind == "fire":
			detail += " Select to make this worker available now."
		elif job and not issue:
			detail += " Select to recall both settlers." if job.kind == "cart" else " Select to recall this worker."
		if person.kind == "priest":
			detail += " Manage spells or return to work."
		elif soldier:
			detail += " Return to work. No refund."
		var action := "spells" if person.kind == "priest" else "release"
		result.append(row(person.name + "   ·   " + role, action, {
			"kind": person.kind, "target": person, "detail": detail, "issue": issue
		}))
	return result


static func research(s: Dictionary) -> Array:
	var result := []
	for id: int in Rules.Tech.NODES:
		var item := Rules.tech_data(s, id)
		result.append(row(item.name, "research", {
			"tech": id, "cost": item.cost, "issue": Rules.tech_error(s, id), "detail": item.text.format(item),
			"locked": not Rules.prerequisites(s, id).is_empty()
		}))
	return result


static func training(s: Dictionary) -> Array:
	var result := []
	for kind: String in Rules.TROOPS:
		var unit: Dictionary = Rules.UNITS[kind]
		var recruit := row(unit.name, "recruit", {
			"kind": kind, "cost": unit.cost, "detail": unit.text, "issue": Rules.training_error(s, kind)
		})
		if Rules.training_site(s, kind):
			recruit.value = "%d/%d" % [Rules.trained_count(s, kind), Rules.troop_limit(s, kind)]
		result.append(recruit)
	var chapel := Rules.chapel(s)
	if not chapel:
		return result
	if chapel.level < Rules.CHAPEL_LEVELS.size():
		var upgrade: Dictionary = Rules.CHAPEL_LEVELS[chapel.level]
		result.append(row("Upgrade Chapel", "upgrade_chapel", {
			"kind": "chapel", "value": "Level %d" % (chapel.level + 1),
			"detail": "+1 priest slot, +1 prayer slot. %s %s" % [upgrade.spell.id.capitalize(), spell_description(s, upgrade.spell)],
			"cost": upgrade.cost, "issue": Rules.chapel_upgrade_error(s)
		}))
	for p in s.people:
		if p.kind == "priest":
			result.append(row(p.name + "   ·   Spells", "spells", {
				"kind": "priest", "target": p, "value": "%d mana" % floori(p.mana),
				"detail": "Choose which spells this priest casts automatically or return them to work."
			}))
	return result


static func spell_description(s: Dictionary, spell: Dictionary) -> String:
	var amount := Rules.spell_health(s, spell)
	match spell.id:
		"mercy": return "restores %d health to an ally at or below one third health." % amount
		"hymn": return "heals each nearby ally for %d when at least two are hurt." % amount
	return "restores %d health to the ally with the lowest share of health." % amount


static func priest_status(s: Dictionary, p: Dictionary) -> String:
	if p.has("prayerSlot"):
		return "Praying"
	if Rules.needs_prayer(s, p):
		var chapel := Rules.chapel(s)
		if Rules.prayer_slots(s).size() == chapel.level and Rules.distance(p, chapel) <= Rules.PRAYER_WAIT_RADIUS:
			return "Waiting to pray"
		return "Returning to Chapel"
	if Rules.rallied(s, p):
		return "Rallied"
	if p.has("post"):
		return "On watch" if Rules.manning_deck(s, p) else "Going to post"
	return "Guarding hearth"


static func priest_choices(s: Dictionary, p: Dictionary) -> Array:
	var choices := []
	for i in Rules.CHAPEL_LEVELS.size():
		var spell: Dictionary = Rules.CHAPEL_LEVELS[i].spell
		var learned: bool = p.autocast.has(spell.id)
		var enabled: bool = p.autocast.get(spell.id, false)
		choices.append(row(spell.id.capitalize(), "toggle_spell", {
			"kind": "priest", "spell": spell.id, "enabled": enabled, "mana": Rules.spell_mana(s, p, spell),
			"value": ("On" if enabled else "Off") if learned else "Level %d" % (i + 1),
			"detail": spell.id.capitalize() + " " + spell_description(s, spell), "issue": "" if learned else "Upgrade the Chapel to unlock"
		}))
	choices.append(row("Return to work", "release", {
		"kind": "settler", "target": p, "detail": "End %s's training and free them for work. No refund." % p.name
	}))
	return choices


static func post_choices(s: Dictionary, post: Dictionary) -> Array:
	var place: String = {"hunting_hut": "hut", "campfire": "campfire"}.get(post.kind, "tower")
	var choices := []
	var unavailable := []
	var recalls := []
	var slots: Dictionary = Rules.POST_SLOTS[post.kind]
	for kind: String in slots:
		var slot: String = slots[kind]
		var posted := Rules.posted_troop(s, post, slot)
		if posted:
			if posted.kind == kind:
				recalls.append(row("Recall " + posted.name, "recall", {
					"kind": kind, "value": Rules.UNITS[kind].name, "slot": slot
				}))
			continue
		var troops := Rules.free_troops(s, kind)
		if troops.is_empty():
			var role := "an archer" if kind == "archer" else "a " + kind
			var issue := "Need an unposted " + kind
			if not has_building(s, Rules.UNITS[kind].building):
				issue = "Train at the " + Rules.BUILDINGS[Rules.UNITS[kind].building].name
			unavailable.append(row("Post " + role, "post", {"kind": kind, "issue": issue}))
		else:
			choices.append(row("Post " + troops[0].name, "post", {
				"kind": kind, "value": Rules.UNITS[kind].name, "target": troops[0], "troops": troops
			}))
	choices.append_array(unavailable)
	if post.kind in Rules.ARCHER_TOWERS and Rules.perch_available(s):
		choices.append(row("Add second perch", "perch", {"issue": Rules.perch_error(s, post)}))
	choices.append_array(recalls)
	choices.append(row("Leave the " + place, ""))
	return choices


static func _dismiss_row(s: Dictionary, depot: Dictionary, person := {}) -> Dictionary:
	var label := "Send %s to hearth" % person.name if person else "Send crew to hearth"
	return row(label, "dismiss_storage", {
		"target": depot, "person": person, "issue": Rules.Depot.dismiss_error(s, depot, person)
	})


static func gather_choices(s: Dictionary, node: Dictionary) -> Array:
	var choices := []
	var person: Variant = Rules.worker(s, node)
	if person:
		if person.has("storage"):
			var dismiss := _dismiss_row(s, Rules.Depot.station(s, person), person)
			choices.append(row("Recall %s to Storage" % person.name, "release", {"target": person, "issue": dismiss.issue}))
			choices.append(dismiss)
		else:
			choices.append(row("Recall " + person.name, "release", {
				"target": person, "issue": "Wait for delivery" if person.carrying else ""
			}))
	elif node.amount:
		var action := "Assign a miner" if node.kind == "quarry" else resource_action(node.kind)
		if node.kind == "ashroot":
			action = "Pick shoots"
		choices.append(row(action, "assign", {
			"target": node, "issue": "" if Rules.candidates(s, node) else "No idle settlers"
		}))
		if node.kind == "ashroot":
			choices[0].value = "%d food" % node.amount
			choices.append(row("Dig up root", "assign", {
				"target": node, "dig": true, "value": "%d food" % Rules.ROOT_FOOD, "issue": choices[0].issue
			}))
	if node.kind == "quarry":
		choices.append(row("Leave the quarry", ""))
		return choices
	if node.kind not in Rules.PLANTS:
		choices.append(row("Leave", ""))
		return choices
	var leave := row("Leave it growing", "")
	var chance := "%d%% sapling chance" % (Rules.SAPLING_CHANCE * 100)
	var uproot := row("Transplant" if node.kind in ["ashroot", "bloom"] else "Uproot", "uproot", {
		"value": "Guaranteed sapling" if Rules.Tech.GREEN_THUMB in s.tech else chance,
		"issue": Rules.uproot_error(s, node)
	})
	# Never default to destroying a bare plant.
	return [leave, uproot] if choices.is_empty() else choices + [uproot, leave]


static func farm_choices(s: Dictionary, plot: Dictionary) -> Array:
	var choices := []
	var person: Variant = Rules.worker(s, plot)
	if not person:
		choices.append(row("Assign a farmer", "assign", {
			"target": plot, "issue": "" if Rules.idle(s) else "No idle settlers"
		}))
	for crop: String in Rules.CROPS:
		choices.append(row("Grow " + crop, "crop", {
			"crop": crop, "value": "Planted" if crop == plot.crop else ""
		}))
	if person:
		choices.append(row("Recall " + person.name, "release", {"target": person}))
	choices.append(row("Leave the plantation", ""))
	return choices


static func hut_choices(s: Dictionary, hut: Dictionary) -> Array:
	var choices := []
	var person: Variant = Rules.worker(s, hut)
	if not person:
		choices.append(row("Assign a fisherman", "assign", {
			"target": hut, "issue": "" if Rules.idle(s) else "No idle settlers"
		}))
	if hut.level == 1:
		choices.append(row("Upgrade hut", "upgrade_hut", {
			"value": "%d timber  ·  %d stone" % [Rules.HUT_UPGRADE.wood, Rules.HUT_UPGRADE.stone],
			"issue": Rules.hut_error(s, hut, false)
		}))
	elif not hut.get("boat", false):
		choices.append(row("Build a boat", "boat", {
			"value": "%d timber" % Rules.BOAT_COST.wood, "issue": Rules.hut_error(s, hut, true)
		}))
	if person:
		var issue := "Wait for delivery" if person.carrying else ""
		if person.has("recall"):
			issue = "Rowing back to shore"
		choices.append(row("Recall " + person.name, "release", {"target": person, "issue": issue}))
	choices.append(row("Leave the hut", ""))
	return choices


static func menu(ui: RefCounted) -> Array:
	var s: Dictionary = ui.game
	match ui.panel:
		"title":
			var choices := [
				row("New Journey", "select"), row("Load Journey", "journeys"),
				row("Settings", "settings"), row("Quit", "quit")
			]
			if ui.journeys:
				choices.push_front(row("Continue", "load", {"slot": ui.journeys[0].slot}))
			return choices
		"journeys":
			var choices := []
			for journey: Dictionary in ui.journeys:
				choices.append(row(Rules.HEROES[journey.hero].name, "load", journey))
			return choices
		"delete":
			return [row("Cancel", "back"), row("Delete journey", "delete")]
		"select":
			var choices := []
			for kind: String in Rules.HEROES:
				choices.append(row(Rules.HEROES[kind].name, "begin", {"kind": kind}))
			return choices
		"discard":
			return [row("Resume", ""), row("Quit without saving" if ui.exiting else "Leave without saving", "discard")]
		"pause":
			return [
				row("Resume", ""), row("Field Guide", "guide"), row("Settings", "settings"),
				row("Save & return to title", "title"), row("Save & quit", "quit")
			]
		"settings":
			var o: Dictionary = ui.options
			return [
				row("Sound", "volume", {"value": "%d%%" % (o.volume * 10)}),
				row("Guidance", "adjust", {"value": "On" if o.hints else "Off"}),
				row("Lightning flashes", "adjust", {"value": "On" if o.flashes else "Off"}),
				row("Button prompts", "adjust", {"value": "Shapes" if o.shapes else "ABXY"}),
				row("Full screen", "fullscreen", {"value": "On" if o.fullscreen else "Off"}),
				row("World zoom", "adjust", {"value": "%d%%" % o.zoom}),
				row("Frame rate", "adjust", {"value": ui.frame_rate_label()}),
				row("Show FPS", "adjust", {"value": "On" if o.showFps else "Off"}),
				row("Show net food", "adjust", {"value": "On" if o.showNetFood else "Off"}),
				row("Back", "back")
			]
		"build":
			return construction(s, ui.tab == 1, ui.free_build)
		"barrier":
			return [row("Leave standing", ""), row("Dismantle", "dismantle")]
		"council":
			match ui.tab:
				Tab.RESEARCH: return research(s)
				Tab.WORK: return work(s)
				Tab.PEOPLE: return roster(s)
		"train":
			return training(s)
		"priest":
			return priest_choices(s, ui.priest)
		"fishery": return hut_choices(s, ui.hut)
		"tavern":
			var choices := []
			if Rules.waiting(s):
				choices.append(row("Meet travelers", "visitor", {"value": departure(s)}))
			choices.append(row("Leave the Tavern", ""))
			return choices
		"plant": return gather_choices(s, ui.plant)
		"resource": return gather_choices(s, ui.resource)
		"quarry": return gather_choices(s, ui.quarry)
		"storage":
			var choices := []
			var team := Rules.Depot.crew(s, ui.depot)
			if team.size() < 2:
				choices.append(row("Staff Storage", "staff_storage", {"issue": Rules.Depot.staff_error(s, ui.depot)}))
			else:
				choices.append(row("Send cart now", "send_storage", {"issue": Rules.send_error(s, ui.depot)}))
			if team:
				choices.append(_dismiss_row(s, ui.depot))
			return choices + [row("Leave", "")]
		"farm": return farm_choices(s, ui.farm)
		"visitor":
			var visitor: Dictionary = ui.guests[ui.tab]
			var automatic: bool = s.autoWelcome and not visitor.role
			var later := row("Resume" if automatic else "Decide later", "", {"value": departure(s)})
			if visitor.has("brotherId"):
				var pupil := Rules.idle_person(s, ui.candidate_id)
				var lesson := "Teach %s  ·  %s" % [pupil.name, Rules.trade_name(pupil)] if pupil else "Teach an idle settler"
				return [
					row("Take them both", "take_both", {
						"value": "%d food  ·  2 beds" % Rules.HOUSEHOLD_COST.food,
						"visitor": visitor, "issue": Rules.watch_error(s, visitor, "take_both")
					}),
					row(lesson, "teach", {
						"value": "%d timber" % Rules.TEACH_COST.wood, "pupil": pupil,
						"visitor": visitor, "issue": Rules.watch_error(s, visitor, "teach", pupil)
					}),
					row("Release the debt", "release_debt", {"value": "Free", "visitor": visitor}),
					later
				]
			if visitor.role == "merchant":
				var give := Rules.Tavern.lot(visitor.give)
				var receive := Rules.Tavern.lot(visitor.receive)
				return [
					row("Trade %s for %s" % [give, receive], "barter", {"issue": Rules.barter_error(s, visitor)}),
					row("Wave the merchant on", "refuse"),
					later
				]
			if visitor.role == "bard":
				var cost := Rules.Tavern.SONG_COST
				return [
					row("Pay for a song", "song", {"value": "%d food" % cost.food, "issue": Rules.missing(s, cost)}),
					row("Send the bard away", "refuse"),
					later
				]
			var choices := [
				row("Welcome as a " + Rules.trade_name(visitor).to_lower(), "welcome", {
					"issue": "No beds. Build a cottage." if Rules.free_beds(s) < 1 else ""
				})
			]
			if visitor.role:
				choices.append(row("Enlist " + visitor.role, "enlist", {
					"value": "%d food" % Rules.ENLIST_COST.food, "issue": Rules.enlist_error(s, visitor)
				}))
			else:
				choices.append(_auto_welcome(s))
			return choices + [row("Turn away", "refuse"), later]
		"cart":
			var send := row("Send two settlers", "dispatch", {"issue": Rules.Cart.issue(s, ui.cart)})
			if not send.issue:
				var available := Rules.idle(s)
				var count := available.size()
				# Cycle the lead first, then change partners so every pairing is available.
				var lead: int = ui.tab % count
				var offset := 1 + floori(float(ui.tab) / count)
				send.puller = available[lead]
				send.pusher = available[(lead + offset) % count]
				send.name = "Send %s & %s" % [send.puller.name, send.pusher.name]
			return [send, row("Leave the boar" if ui.cart.id == "boar" else "Leave the cart", "")]
		"tower", "hunting_hut", "campfire": return post_choices(s, ui.post)
		"beacon":
			var command := Rules.beacon_action(s)
			var choices := []
			if command:
				var labels := {"restore": "Send supply cart", "light": "Send relic cart", "guide": "Guide boat in", "prepare": "Prepare evacuation"}
				var action := "evacuation" if command == "prepare" else "beacon_order"
				choices.append(row(labels[command], action, {"order": command, "issue": Rules.beacon_issue(s)}))
			choices.append(row("Leave the lighthouse", ""))
			return choices
		"evacuation":
			return [row("Decide later", ""), row("Commit to evacuation", "beacon_order", {
				"order": "prepare", "issue": Rules.beacon_issue(s)
			})]
		"altar":
			var choices := [row("Leave in peace", ""), row("World map", "travel")]
			if not s.hearth or s.sacrificed:
				return choices
			var idle := Rules.idle(s)
			var person: String = idle[0].name if idle else "a settler"
			choices.append(row("Offer " + person, "sacrifice", {
				"issue": "Need a spare idle settler" if not idle or s.people.size() < 2 else ""
			}))
			return choices
		"travel":
			return [row("Stay here", "back"), row("Travel to " + Rules.REGIONS[Rules.destination(s.map)], "depart")]
		"lost":
			return [row("Retry " + Rules.region_name(s.map), "retry"), row("Return to title", "title")]
		"won":
			return [row("Keep playing", "endless"), row("Return to title", "title")]
	return []
