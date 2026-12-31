extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Menus = preload("res://ui/menus.gd")
const Hud = preload("res://ui/hud.gd")
const WorldMap = preload("res://ui/world_map.gd")
const Crossing = preload("res://world/crossing.gd")
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const TITLES = {
	"settings": "Settings", "pause": "Journey paused", "delete": "Delete journey?",
	"discard": "Save failed", "visitor": "At the hearth",
	"altar": "The Old Altar", "farm": "Plantation", "tavern": "Tavern",
	"fishery": "Fisherman's Hut", "quarry": "Quarry",
	"lost": "Ashes remain", "won": "A new dawn"
}


static func draw(c: Paint) -> void:
	if c.ui.panel == "console":
		console(c)
		return
	c.box(0, 0, 1280, 720, Color("060a0d99"))
	match c.ui.panel:
		"build": construction(c)
		"train", "council", "priest": detail(c)
		"guide": guide(c)
		"map": valley(c)
		"beacon", "evacuation": beacon(c)
		"world", "travel": WorldMap.draw(c)
		_: modal(c)


static func console(c: Paint) -> void:
	c.frame(236, 408, 808, 246)
	c.text("Developer console", 264, 440, Paint.LABEL, Paint.GOLD)
	c.text("Paused", 1016, 440, Paint.BODY, Paint.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	var commands := Menus.CONSOLE_COMMANDS.keys()
	var selected := c.ui.console_name()
	for i in commands.size():
		var key: String = commands[i]
		var x := 264 + i % 2 * 410
		var y := 476 + floori(i / 2.0) * 30
		c.text(key, x, y, Paint.BODY, Paint.MINT if key == selected else Paint.CREAM)
		c.text(Menus.CONSOLE_COMMANDS[key], x + 104, y, Paint.BODY, Paint.MUTED)
	c.box(260, 561, 760, 40, Color("0d0c0b"))
	c.text(">", 274, 582, Paint.LABEL, Paint.GOLD)
	var line := c.ui.command
	c.text(line, 298, 582, Paint.LABEL)
	if not c.ui.pad and fmod(c.time, 1.0) < 0.6:
		c.box(300 + c.width(line, Paint.LABEL), 570, 2, 22, Paint.CREAM)
	if c.ui.pad:
		c.hint("build", "Next command", 264, 626, true)
		if selected == "migrants":
			var size := c.ui.console_size()
			c.hint("map", "Size  ·  " + (size if size else "Auto"), 480, 626, true)
		elif selected in ["raid", "wave"]:
			var size := c.ui.console_size()
			var count: int = Rules.CONSOLE_RAIDS.get(size, 0)
			c.hint("map", "Size  ·  %s (%d)" % [size, count] if count else "Size", 480, 626, true)
	elif selected == "migrants":
		c.text("Optional size    1 or 2", 264, 628, Paint.BODY, Paint.MUTED)
	else:
		var sizes: Array[String] = []
		for size: String in Rules.CONSOLE_RAIDS:
			sizes.append("%s %d" % [size, Rules.CONSOLE_RAIDS[size]])
		c.text("Raid sizes    " + "   ·   ".join(sizes), 264, 628, Paint.BODY, Paint.MUTED)
	c.hint("choose", "Run", 744, 626, true)
	c.hint("back", "Close", 888, 626, true)


static func _tavern(c: Paint, y: int) -> void:
	var s := c.ui.game
	var inn := Rules.Tavern.find(s)
	var appeal := Rules.Tavern.appeal(inn)
	var dishes := Rules.Tavern.dishes(s.map)
	var width := 0.0
	for dish: String in dishes:
		width += 18 + c.width(Rules.Tavern.DISHES[dish], Paint.BODY)
	var gap := floori((528 - width) / (dishes.size() - 1))
	var x := 382
	for dish: String in dishes:
		var served: bool = dish in inn.fare
		c.diamond(x, y + 230, 6, Paint.MINT if served else Color("695b4a"))
		if not served:
			c.diamond(x, y + 230, 4, Paint.INK)
		c.text(Rules.Tavern.DISHES[dish], x + 12, y + 230, Paint.BODY, Paint.MINT if served else Paint.MUTED)
		x += 18 + roundi(c.width(Rules.Tavern.DISHES[dish], Paint.BODY)) + gap
	var chance := appeal * Rules.Tavern.CHANCE
	var pair := roundi(100 * (Rules.PAIR_CHANCE + chance))
	var veteran := 100 * (Rules.VETERAN_CHANCE + chance)
	var odds := "%d%% chance of a pair   ·   %.1f%% veteran" % [pair, veteran]
	var group := "Next group" if s.visitorsResolved else "After the first worker"
	var earlier := appeal * Rules.Tavern.EARLIER
	c.text("%s   ·   Up to %d:%02d sooner" % [group, floori(earlier / 60.0), earlier % 60], 640, y + 268, Paint.LABEL, Paint.GOLD, CENTER)
	c.text(odds, 640, y + 301, Paint.BODY, Paint.MUTED, CENTER)
	var detail := "Grow rye on a Plantation. One harvest fills a keg and draws a bard."
	if inn.brew == "rye":
		detail = "The next harvest will fill the keg."
	elif inn.brew == "beer":
		detail = "Rye beer ready. A bard will come with the next group."
	c.paragraph(detail, 640, y + 340, 512, Paint.BODY, true)


static func _storage(s: Dictionary, hut: Dictionary) -> String:
	var loads := Rules.hut_loads(s, hut).size()
	var food := Rules.stored_food(s, hut)
	var waiting := Rules.waiting_loads(s, hut).size()
	var kind := "Fish" if hut.kind == "fishery" else "Meat"
	var rack := "%s rack %d/%d  ·  %d food" % [kind, waiting, Rules.storage_capacity(s), food]
	if waiting < loads:
		rack += "  ·  %d in transit" % (loads - waiting)
	return rack


static func beacon(c: Paint) -> void:
	var ui := c.ui
	var s := ui.game
	var light: Dictionary = s.beacon
	var confirm := ui.panel == "evacuation"
	var title := "Send the boats tonight?" if confirm else "Beacon Point"
	var command := Rules.beacon_action(s)
	var goal := Rules.beacon_objective(s)
	var body: String
	var note: String
	if confirm or Rules.crossing_tonight(s):
		goal = "Hold the landing, then defend the hearth"
		body = "The pilots will draw the King onto a sandbar. His raiders will strike the landing at dusk and the hearth 35 seconds later."
		note = "Give each boat 12 clear seconds of escort. Get all three away before dawn or lose the settlement."
	elif Rules.Cart.outbound(s):
		body = "Two settlers are bringing the cargo from the hearth. Follow their cart on the map."
		note = "To call them back and recover the cargo, select either settler in People."
	elif command == "restore":
		goal = "Three families are stranded beyond the wrecks"
		body = "Extend campfire reach to the ruin. Two idle settlers bring timber and stone from the hearth. One then rebuilds the tower."
		note = "Send a second cart with one relic to light the beacon. Guide all three families by Day 14."
	elif command == "light":
		goal = "The tower stands dark"
		body = "Send two idle settlers from the hearth with one relic. The beacon lights when the cart reaches the tower."
		note = "Choose Haul relic in Work to bring a relic home. Dispatch carts in daylight."
	elif command == "guide" or light.pending:
		var family: String = Rules.FAMILIES[light.rescued]
		goal = "%s   ·   %d of 3 families ashore" % [family, light.rescued]
		body = "Keep your hero, a guard or an archer within four tiles for 20 safe daylight seconds. Each family needs two beds."
		note = "Guide boats through Day 14. Fuel costs 2 timber in a gale or 6 for a pilot skiff in other weather."
		if light.pending:
			note = "Escort time pauses during raids and at night. Finish before the Day 15 dusk warning."
	elif command == "prepare" or (s.day < Rules.NIGHTS and light.rescued == Rules.FAMILIES.size()):
		goal = "Three families ashore"
		body = "The shipwrights patched the skiffs. The pilots can draw the King onto a sandbar while our families sail to the relief ship."
		note = "Decide before the Day 15 dusk warning. Otherwise the King comes."
	elif s.day == Rules.NIGHTS:
		goal = "No evacuation tonight"
		body = "The crews cannot put out to sea. Hold the hearth until dawn."
		if light.rescued:
			note = "The sheltered families are safe inland."
	else:
		goal = "Wreck Strand"
		body = "The spring tide has passed. The settlement endures."

	c.frame(264, 96, 752, 528)
	c.text(title, 640, 130, Paint.HEADING, Paint.CREAM, CENTER)
	c.rule(288, 160, 704)
	Crossing.tower(c, s, Vector2(349, 331 if Rules.beacon_built(s) else 302), 1.0, 3)
	c.text(goal, 420, 192, Paint.LABEL, Paint.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 570)
	c.paragraph(body, 420, 230, 564, Paint.BODY)
	c.paragraph(note, 420, 312, 564, Paint.BODY)
	c.rule(288, 360, 704)
	var cost := Rules.beacon_cost(s)
	if cost:
		var lines: Array[String] = []
		for kind: String in cost:
			var resource := "timber" if kind == "wood" else kind
			lines.append("%d %s (%d held)" % [cost[kind], resource, floori(s.stock[kind])])
		c.text("Cost    " + "   ·   ".join(lines), 640, 387, Paint.BODY, Paint.CREAM, CENTER, 696)
	elif light.pending:
		c.text("Paid  ·  %d timber and %d food   ·   %s" % [light.pending.wood, Rules.FAMILY_FOOD, Rules.beacon_objective(s)], 640, 387, Paint.BODY, Paint.MINT, CENTER, 696)
	else:
		c.text(Rules.beacon_objective(s), 640, 387, Paint.BODY, Paint.MINT, CENTER, 696)
	c.text("%s  ·  %d free" % [Hud.bed_summary(s), Rules.free_beds(s)], 640, 420, Paint.BODY, Paint.MUTED, CENTER)
	for i in ui.rows.size():
		c.ribbon(i, 288, 452 + 56 * i, 704, 52)
	c.hint("back", "Back", 288, 590, true)
	var issue: String = ui.rows[ui.index].issue
	if issue:
		c.text(issue, 640, 590, Paint.BODY, Paint.CORAL, CENTER, 436)
	else:
		c.hint("choose", "Select", 992 - c.hint_width("choose", "Select"), 590, true)


static func _watch(c: Paint, visitor: Dictionary) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game
	var name := Rules.settler_name(visitor.id)
	var brother := Rules.settler_name(visitor.brotherId)
	var trade := Rules.trade_name({"id": visitor.brotherId})
	c.frame(280, 60, 720, 600)
	c.text("A watch owed  ·  " + name, 640, 96, Paint.HEADING, Paint.CREAM, CENTER)
	c.rule(304, 128, 672)
	c.preview("archer", 348, 216)
	Paint.Sprites.bound_bow(c, Vector2(396, 252), 3)
	c.text("The old leg binding wraps a second bow.", 440, 158, Paint.BODY, Paint.MUTED)
	c.paragraph("“Your folk stood between me and those tusks. My brother’s at the treeline. Take us both, or give me a stave. I’ll leave my bow and train one of yours.”", 440, 192, 532, Paint.BODY)
	c.text("%s  ·  Veteran archer      +      %s  ·  %s" % [name, brother, trade], 640, 290, Paint.LABEL, Paint.CREAM, CENTER)
	var stock := "%d food  ·  %d timber" % [floori(s.stock.food), s.stock.wood]
	var beds := "%d/%d beds used  ·  %d free" % [Rules.occupied_beds(s), Rules.capacity(s), Rules.free_beds(s)]
	c.text("%s      ·      %s" % [stock, beds], 640, 326, Paint.BODY, Paint.MUTED, CENTER)
	for i in ui.rows.size():
		var y := 358 + 60 * i
		var cycle: bool = ui.rows[i].action == "teach" and Rules.idle(s).size() > 1
		c.ribbon(i, 304, y, 560 if cycle else 672, 54)
		if cycle:
			c.hint("build", "Next", 884, y + 27, true)
	c.hint("back", "Back", 304, 624, true)
	var issue: String = ui.rows[ui.index].issue
	if issue:
		c.text(issue, 640, 624, Paint.BODY, Paint.CORAL, CENTER, 432)
	else:
		c.hint("choose", "Select", 976 - c.hint_width("choose", "Select"), 624, true)


static func modal(c: Paint) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game
	var body := ""
	var kind := ""
	var crew := ""
	var show_guard := false
	var totals := ""
	var title: String = TITLES.get(ui.panel, "")
	match ui.panel:
		"barrier":
			kind = ui.barrier.kind
			title = Rules.BUILDINGS[kind].name
			body = "%d / %d health" % [ui.barrier.hp, Rules.BUILDINGS[kind].health]
			totals = "Dismantling returns no materials."
		"resource":
			kind = ui.resource.kind
			title = Rules.RESOURCES[kind].name
			var cargo: String = Rules.RESOURCES[Rules.cargo_kind(kind)].name.to_lower()
			var left: int = ui.resource.amount
			body = "%d %s left" % [left, cargo] if left else "Wait for the next gale"
			var person := ui.candidate()
			if person:
				totals = "%s carries %d %s per trip" % [person.name, mini(left, Rules.load_limit(person, kind)), cargo]
				if kind == "relic" and Rules.matches_trade(person, kind):
					totals = person.name + " returns faster with relics"
		"plant":
			kind = ui.plant.kind
			var plant: Dictionary = Rules.PLANTS[kind]
			title = plant.name
			var person := ui.candidate()
			if ui.rows[ui.index].get("dig", false):
				body = "%s digs up the whole root" % person.name if person else "Dig up the whole root"
				totals = "Destroys the plant  ·  No sapling"
			elif ui.rows[ui.index].action == "uproot":
				body = "Remove the plant and lose any food on it."
				totals = "Replant recovered saplings in Build"
			elif kind == "bloom":
				body = Menus.bloom_label(s, ui.plant)
				totals = "One harvest per fall of cinders"
				if person:
					totals = person.name + " must pick it before it closes"
			elif ui.plant.has("ripeAt"):
				body = Menus.growth_label(s, ui.plant)
				totals = "Grows without a worker"
			else:
				body = "%d food ready" % ui.plant.amount
				if person:
					var cargo := mini(ui.plant.amount, Rules.load_limit(person, kind))
					body += "  ·  %s carries %d this trip" % [person.name, cargo]
				totals = "Ready again in %ds after harvest" % plant.seconds
				if kind == "ashroot" and Rules.Crab.shore(s.map, ui.plant):
					totals = "Regrows in %ds  ·  Ripe shoots lure crabs" % plant.seconds
		"delete":
			var journey: Dictionary = ui.journeys[ui.delete_index]
			body = "Permanently delete journey %d with %s in %s %d on day %d?" % [
				journey.slot, Rules.HEROES[journey.hero].name, journey.region, journey.seed, journey.day
			]
		"discard":
			body = "Your journey could not be saved. Leaving will lose your latest progress."
		"farm":
			var crop: String = ui.rows[ui.index].get("crop", ui.farm.crop)
			kind = "farm" if crop == "wheat" else crop
			var person := ui.candidate()
			body = "One farmer can tend this plot."
			if person:
				body = "%s the %s will tend the %s." % [person.name, Rules.trade_name(person).to_lower(), crop]
			elif ui.rows[ui.index].action == "release":
				body = "Return %s to camp." % ui.rows[ui.index].target.name
			elif crop == "rye":
				body = "One rye harvest fills a Tavern keg."
				totals = "Food when full or without a Tavern."
			else:
				var dish := "greens" if crop == "cabbage" else "grain"
				body = "Each harvest yields %s food." % String.num(Rules.harvest(s)).trim_suffix(".0")
				totals = "Adds %s to the Tavern menu." % dish
			if crop == "wheat" and Rules.windmill_for(s, ui.farm):
				var bonus := Rules.wheat_bonus(s, ui.farm)
				var pairs := Rules.windmill_preview(s, ui.farm)
				if bonus:
					totals = "Windmill  ·  Wheat grows %d%% faster." % bonus
				elif pairs:
					totals = "Windmill  ·  +%d%% with %d wheat farmers." % [Rules.windmill_bonus(pairs), pairs.size()]
				else:
					totals = "Plant wheat opposite this plot for a boost."
		"quarry":
			kind = "quarry"
			var left: int = ui.quarry.amount
			var person := ui.candidate()
			body = "%d stone left" % left if left else "Quarry exhausted"
			if person:
				totals = "%s carries %d stone per trip" % [person.name, mini(left, Rules.load_limit(person, "stone"))]
			elif left:
				totals = "One worker hauls stone"
			elif Rules.worker(s, ui.quarry):
				totals = "Last load on the way"
		"fishery":
			kind = "fishery"
			var hut: Dictionary = ui.hut
			var choice: Dictionary = ui.rows[ui.index]
			var person := ui.candidate()
			var mode := "Boat ready" if hut.get("boat", false) else "Level %d" % hut.level
			totals = "%s  ·  %s" % [mode, _storage(s, hut)]
			if choice.action == "upgrade_hut":
				body = "Level 2 lets you build a boat here."
			elif choice.action == "boat":
				body = "Fish offshore. Big fish can snap the rod."
			elif choice.action == "release" and Rules.stored_food(s, hut):
				body = "If no one is free, the fisher delivers once the hut fills."
			elif Rules.is_frostmere(s.map):
				body = "Fish bite twice as fast during snowfall."
			elif Rules.is_riverlands(s.map):
				body = "Salmon runs yield %d food per cast on the marked fork." % Rules.SALMON_FOOD
			elif person:
				body = "%s will bring fish back here." % person.name
			elif choice.action == "release":
				body = "Idle settlers collect the fish."
			else:
				body = "Schools give larger catches and may yield timber."
		"cart":
			kind = "cart"
			title = Rules.Cart.LOADS[ui.cart.id].name
			body = Rules.Cart.cargo_label(ui.cart.id)
			if ui.cart.id == "cart":
				body += "  ·  Second perch plans"
			var send: Dictionary = ui.rows.front()
			var roles := "One pulls, one pushes"
			if not send.issue:
				roles = "%s pulls, %s pushes" % [send.puller.name, send.pusher.name]
			totals = roles if ui.cart.id == "boar" else roles + "  ·  +1 cart"
		"storage":
			kind = "storage"
			title = Rules.BUILDINGS.storage.name
			var depot := ui.depot
			body = "%s  ·  %d / 2 crew" % [Menus.storage_status(s, depot), Rules.Depot.crew(s, depot).size()]
			var goods := Rules.Depot.totals(depot)
			var labels: Array[String] = []
			for item: String in goods:
				labels.append("%d %s" % [goods[item], Rules.RESOURCES[item].name.to_lower()])
			totals = "  ·  ".join(labels) if labels else "Assign nearby resources to fill the cart."
		"hunting_hut":
			kind = "hunting_hut"
			title = Rules.BUILDINGS[kind].name
			body = "An archer roams for %s by day." % Menus.prey_name(s.map)
			if Rules.is_ashlands(s.map):
				body = "Hunts lizards and rams. Butchers fallen crabs."
			if Rules.stored_food(s, ui.post) and Rules.posted_troop(s, ui.post, "hunter"):
				body = "If no one is free, the hunter delivers once the hut fills."
			totals = "Radius %d  ·  %s" % [Rules.Hunting.hut_radius(s), _storage(s, ui.post)]
		"campfire":
			kind = "campfire"
			title = Rules.BUILDINGS[kind].name
			body = "Workers deliver here if closer."
			totals = "One guard and one archer can stay here"
			if ui.rows[ui.index].get("kind") == "guard":
				body = "Guards patrol around the fire."
				totals = "Patrol radius  %d" % Rules.POST_RADIUS
			elif ui.rows[ui.index].get("kind") == "archer":
				body = "Archers defend the camp on foot."
				totals = "Bow range  %d" % Rules.UNITS.archer.range
		"tower":
			kind = ui.post.kind
			title = Rules.BUILDINGS[kind].name
			var guard := Rules.posted_troop(s, ui.post, "guard")
			show_guard = not guard.is_empty()
			crew = Rules.posted_troop(s, ui.post, "deck").get("kind", "")
			var choice: Dictionary = ui.rows[ui.index]
			if choice.action == "perch":
				body = "A posted archer can shoot two foes at once. Only one tower can gain a second perch."
			elif choice.get("kind") == "guard":
				show_guard = true
				body = "Guard patrol radius  %d" % Rules.POST_RADIUS
				if guard and Rules.boosted_confidence(s, guard):
					totals = "Boosted confidence  ·  Takes %d%% less damage" % Rules.CONFIDENCE
				else:
					totals = "Takes %d%% less damage with someone on deck" % Rules.CONFIDENCE
			elif choice.action in ["post", "recall"]:
				crew = choice.kind
				if kind == "rune_tower":
					body = "Spells cost %d%% less mana." % Rules.RUNE_TOWER_MANA_DISCOUNT
				elif crew == "priest":
					body = "Priests heal allies from the deck."
				else:
					body = "Hunts %s by day." % Menus.prey_name(s.map)
					body += " Shoots two foes at once." if ui.post.level == 2 else " Idle settlers fetch the meat."
				var reach := Rules.post_radius(s, crew, kind)
				var base: int = Rules.UNITS[crew].range
				totals = "Range  %d to %d  (+%d)" % [base, reach, reach - base]
			elif kind == "rune_tower":
				body = "One priest can cast from the deck."
				totals = "Night sight  %d  ·  Spell range  %d" % [Rules.sight_radius(s, ui.post), Rules.post_radius(s, "priest", kind)]
			else:
				body = "Only a posted archer can shoot."
				totals = "Night sight  %d  ·  One guard and one on deck" % Rules.sight_radius(s, ui.post)
		"tavern": kind = "tavern"
		"visitor":
			var visitor: Dictionary = ui.guests[ui.tab]
			if visitor.has("brotherId"):
				_watch(c, visitor)
				return
			var name := Rules.settler_name(visitor.id)
			kind = visitor.role if visitor.role else "visitor"
			var spot: Vector2i = Rules.VISITOR_SPOTS[visitor.variant]
			if visitor.x != s.hearth.x + spot.x or visitor.y != s.hearth.y + spot.y:
				title = "At the Tavern"
			var beds := Hud.bed_summary(s) if Rules.guest_beds(s) else "%d / %d beds used" % [Rules.occupied_beds(s), Rules.capacity(s)]
			totals = "%s   ·   %d food in store" % [beds, floori(s.stock.food)]
			if visitor.has("hunter"):
				title = "The wounded hunter"
				body = "%s binds a torn leg. “I owe you a watch.”" % name
			elif visitor.role == "merchant":
				title = "The traveling merchant"
				body = "“One trade, then I’m off.”"
				totals = "In store   ·   %d timber   ·   %d stone   ·   %d food" % [s.stock.wood, s.stock.stone, floori(s.stock.food)]
			elif visitor.role == "bard":
				title = "The traveling bard"
				body = "The bard eyes the pantry. “A song for supper? Mind the benches on the chorus.”"
				totals = "%d food in store" % floori(s.stock.food)
				if s.visitors.size() > 1:
					totals = "Guests stay %ds longer   ·   " % Rules.Tavern.EXTRA_STAY + totals
			elif visitor.role:
				body = "%s is a veteran %s, ready to serve." % [name, visitor.role]
			elif s.autoWelcome:
				body = "%s can join when a bed is free." % name
			else:
				body = "%s the %s seeks shelter." % [name, Rules.trade_name(visitor).to_lower()]
		"altar":
			kind = "altar"
			body = "Travel to %s for free." % Rules.REGIONS[Rules.destination(s.map)]
			if s.sacrificed:
				body += " The Night Spire is yours."
			elif s.hearth:
				body += " Sacrifice one idle settler to unlock the Night Spire."
		"lost", "won":
			kind = "fire" if ui.panel == "won" else "brute"
			body = Rules.crossing_result(s)
			if body:
				kind = "lighthouse"
			elif ui.panel == "won":
				body = "You held the hearth for %d nights." % Rules.NIGHTS
			elif not s.hero.hp:
				body = "Your hero fell."
			elif not s.people:
				body = "No settlers remain."
			else:
				body = "The hearth went cold."
			var killed := "foe" if s.kills == 1 else "foes"
			var lost := "settler" if s.losses == 1 else "settlers"
			totals = "Day %d   /   %d %s defeated   /   %d %s lost" % [s.day, s.kills, killed, s.losses, lost]
	if ui.panel in ["resource", "plant", "quarry"] and ui.candidate().has("storage"):
		totals += "  ·  To Storage"
	var spacing := 48 if ui.panel == "settings" else 52
	var header := 80
	if kind:
		header += 144
	if kind == "tavern":
		header += 192
	elif kind == "bard":
		header += 112
	elif body:
		header += 80
	if ui.panel == "pause":
		header += 40
	var h := header + ui.rows.size() * spacing + 56
	var y := 360 - h / 2
	c.frame(352, y, 576, h)
	c.text(title, 640, y + 32, Paint.HEADING, Paint.CREAM, CENTER)
	c.rule(376, y + 64, 528)
	if kind == "lighthouse":
		Crossing.tower(c, s, Vector2(640, y + 185), 1.0, 2)
	elif kind:
		c.preview(kind, 640, y + (156 if kind in Rules.TROOPS else 136), crew, show_guard)
	if kind == "tavern":
		_tavern(c, y)
	elif kind == "bard":
		c.paragraph(body, 640, y + 232, 512, Paint.BODY, true)
		c.text(totals, 640, y + 300, Paint.BODY, Paint.MUTED, CENTER)
	elif totals:
		c.text(body, 640, y + 236, Paint.BODY, Paint.CREAM, CENTER, 528)
		c.text(totals, 640, y + 268, Paint.BODY, Paint.MUTED, CENTER, 528)
	elif body:
		c.paragraph(body, 640, y + header - 64, 512, Paint.BODY, true)
	elif ui.panel == "pause":
		var details := "%s  %d    ·    %d × %d    ·    Day %d" % [Rules.region_name(s.map), s.seed, s.map.cols, s.map.rows, s.day]
		c.text(details, 640, y + 92, Paint.BODY, Paint.MUTED, CENTER)

	for i in ui.rows.size():
		var row_y := y + header + i * spacing
		var cycle: bool = i == ui.index and ui.rows[i].get("troops", []).size() > 1
		c.ribbon(i, 376, row_y, 424 if cycle else 528, spacing - 4)
		if cycle:
			c.hint("build", "Next", 816, row_y + (spacing - 4) * 0.5, true)
	if ui.panel == "visitor" and ui.guests.size() > 1:
		c.hint("build", "Next   %d / %d" % [ui.tab + 1, ui.guests.size()], 744, y + 136, true)

	var foot := y + h - 28
	var issue: String = ui.rows[ui.index].issue
	var change := ""
	if ui.panel == "cart" and ui.rows[ui.index].action == "dispatch":
		change = "Next pair"
	elif ui.panel in ["farm", "fishery", "quarry", "plant", "resource"] and ui.candidate() and ui.candidates().size() > 1:
		change = "Next settler"
	if ui.panel not in ["lost", "won"]:
		c.hint("back", "Back", 376, foot, true)
	if issue:
		c.text(issue, 664, foot, Paint.BODY, Paint.CORAL, CENTER, 392)
	else:
		if ui.panel == "settings":
			var action := "move" if ui.pad else "A/D"
			c.hint(action, "Adjust", 640 - c.hint_width(action, "Adjust") / 2, foot)
		elif change:
			c.hint("build", change, 640 - c.hint_width("build", change) / 2, foot, true)
		c.hint("choose", "Select", 904 - c.hint_width("choose", "Select"), foot, true)


static func tabs(c: Paint, top: int) -> void:
	var ui := c.ui
	var labels := Menus.tabs(ui.panel, ui.game)
	c.rule(160, top + 56, 960)
	for i in 2:
		var action := "map" if i else "council"
		var key := action if ui.pad or ui.panel == "build" else ("D" if i else "A")
		var x := 1120 - c.key_width(key) if i else 160.0
		c.hint(key, "", x, top + 28)
		c.action_target(Rect2(x - 8, top + 8, c.key_width(key) + 16, 40), action)
	var spacing: int = {2: 332, 3: 244, 4: 180, 5: 160}[labels.size()]
	for i in labels.size():
		var x := 640 + (i - (labels.size() - 1) * 0.5) * spacing
		var active: bool = ui.tab == i
		c.text(labels[i], x, top + 28, Paint.LABEL, Paint.GOLD if active else Paint.MUTED, CENTER)
		if active:
			c.box(x - 76, top + 54, 152, 3, Paint.GOLD)
		else:
			ui.targets.append({"rect": Rect2(x - spacing / 2, top, spacing, 56), "tab": i})


static func construction(c: Paint) -> void:
	var ui := c.ui
	var s := ui.game
	var selected: Dictionary = ui.rows[ui.index]
	var groups := Menus.build_sections(ui.rows)
	var height := maxi(488, 136 + groups.size() * 76)
	var top := 392 - height / 2
	var mid := top + height / 2
	Hud.inventory(c, s)
	c.frame(136, top, 1008, height)
	tabs(c, top)
	var y := mid - (groups.size() - 1) * 38
	for section: String in groups:
		var active: bool = selected.section == section
		c.text(section, 160, y, Paint.BODY, Paint.GOLD if active else Paint.MUTED)
		var x := 320
		for i: int in groups[section]:
			var row: Dictionary = ui.rows[i]
			var focused := i == ui.index
			c.frame(x - 34, y - 34, 68, 68, focused, Paint.FOCUS if focused else Paint.SURFACE)
			c.scale_around(Vector2(x, y), 0.42)
			c.preview(row.kind, x, y + (8 if row.kind == "barracks" else 0))
			c.scale_around(Vector2.ZERO, 1)
			if row.issue:
				c.box(x - 33, y - 33, 66, 66, Color(Paint.INK, 0.52))
				c.text("!", x + 24, y + 22, Paint.BODY, Paint.CORAL, CENTER, 0, 3)
			elif row.has("value"):
				c.text(row.value, x + 28, y + 22, Paint.SMALL, Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 0, 3)
			if focused:
				c.box(x - 34, y + 31, 68, 3, Paint.GOLD)
			ui.targets.append({"index": i, "rect": Rect2(x - 34, y - 34, 68, 68)})
			x += 76
		y += 76

	c.box(688, top + 80, 1, height - 160, Paint.LINE)
	c.scale_around(Vector2(916, mid - 108), 0.8)
	c.preview(selected.kind, 916, mid - 108)
	c.scale_around(Vector2.ZERO, 1)
	c.text(selected.name, 916, mid - 36, Paint.HEADING, Paint.GOLD, CENTER, 408)
	var summary := "Free build   ·   Instant"
	if not ui.free_build:
		if selected.kind == "storage":
			summary = "2 idle settlers   ·   Bring cart from hearth"
		elif selected.kind in Rules.PLANTS:
			summary = "Saplings in store   ·   %d" % s.hearth.saplings[selected.kind]
		else:
			var labor := "1 idle settler" if Rules.idle_person(s) else "Waits for a settler"
			summary = "%s   ·   %ds" % [labor, ceili(Rules.build_seconds(selected.kind) / Rules.tool_speed(s))]
			if selected.kind in Rules.ALTARS:
				summary += "   ·   One per settlement"
	c.text(summary, 916, mid - 4, Paint.BODY, Paint.MUTED, CENTER)
	c.paragraph(selected.detail, 916, mid + 32, 408, Paint.BODY, true)
	costs(c, selected, 916, mid + 112)
	if selected.issue:
		c.text(selected.issue, 916, mid + 144, Paint.BODY, Paint.CORAL, CENTER, 408)

	var foot := top + height - 28
	c.rule(160, foot - 28, 960)
	c.hint("back", "Exit free build" if ui.free_build else "Back", 160, foot, true)
	c.hint("move", "Navigate", 640 - c.hint_width("move", "Navigate") / 2, foot)
	c.hint("choose", "Choose site", 1120 - c.hint_width("choose", "Choose site"), foot, true)


static func costs(c: Paint, selected: Dictionary, center: int, y: int) -> void:
	var width := 0.0
	for kind: String in selected.cost:
		var label := "%d %s" % [selected.cost[kind], Rules.RESOURCES[kind].name]
		width += 36 + c.width(label, Paint.BODY) + 24
	var x := center - (width - 24) / 2
	for kind: String in selected.cost:
		var amount: int = selected.cost[kind]
		var label := "%d %s" % [amount, Rules.RESOURCES[kind].name]
		var color := Paint.MINT if c.ui.game.stock[kind] >= amount else Paint.CORAL
		c.icon(kind, x + 14, y)
		c.text(label, x + 36, y, Paint.BODY, color)
		x += 36 + c.width(label, Paint.BODY) + 24


static func combat_guide(c: Paint) -> void:
	var s := c.ui.game
	var hero := Rules.hero_data(s)
	var aim := "Aim with the right stick. Tap %s or hold and release." % c.key_name("attack") if c.ui.pad else "Aim and left-click, or press J. Hold and release to charge."
	c.text(aim, 640, 136, Paint.LABEL, Paint.GOLD, CENTER)
	c.text(hero.primary, 640, 168, Paint.BODY, Paint.CREAM, CENTER)
	for slot: int in hero.skills.size():
		var skill: Dictionary = hero.skills[slot]
		var y := 216 + slot * 88
		var cost := "%ss" % skill.cooldown if slot < 3 else "Ultimate  ·  %d kills" % Rules.ULTIMATE_KILLS
		if slot == 2 and not c.ui.pad:
			cost += "  ·  Also bound to Q"
		c.icon(Paint.SKILL_ICONS[s.hero.kind][slot], 208, y + 13, 56)
		c.skill_hint(c.ui.SKILL_ACTIONS[slot], 286, y + 13)
		c.text(skill.name, 346, y, Paint.LABEL, Paint.GOLD)
		c.text(cost, 366 + c.width(skill.name, Paint.LABEL), y, Paint.BODY, Paint.MUTED)
		c.paragraph(skill.text, 346, y + 28, 748, Paint.BODY)
	c.text("Move to aim %s. Stand still without aiming to target the nearest foe." % hero.skills[0].name,
			640, 560, Paint.BODY, Paint.CREAM, CENTER)
	c.text("Light the hearth to unlock attacks. Kills by troops and defenses count too.", 640, 588, Paint.BODY, Paint.MINT, CENTER)


static func guide(c: Paint) -> void:
	c.frame(136, 48, 1008, 624)
	tabs(c, 48)
	c.rule(160, 616, 960)
	c.hint("back", "Back", 160, 644, true)
	var tab: String = Menus.tabs("guide", c.ui.game)[c.ui.tab]
	if tab == "Combat":
		combat_guide(c)
		return
	var mouse_build := "" if c.ui.pad else " Hover bottom left for shortcuts. Click to place, right-click to go back."
	var zoom := "Use the mouse wheel or + and - to zoom."
	if c.ui.pad:
		zoom = "Hold %s and tap %s to zoom out or %s to zoom in." % [c.key_name("visitor"), c.key_name("council"), c.key_name("map")]
	var ashlands: bool = c.ui.game and Rules.is_ashlands(c.ui.game.map)
	var coast: bool = c.ui.game and Rules.is_coast(c.ui.game.map)
	var explore := "Explore the valley"
	var food := "Research Farming or Fishing."
	var prey := Menus.prey_name(c.ui.game.map if c.ui.game else {})
	var hunt := ["Forage and hunt", "Forage in Work. Bushes regrow. After Farming, hold %s at a bush and choose Uproot. Green thumb guarantees a sapling. Replant in Build. Hunt %s for %d food each." % [c.key_name("accept"), prey, Rules.Hunting.FOOD]]
	var research := ["Research", "Learn both parents where paths meet. Drill raises troop limits. Boatbuilding unlocks boats. Storekeeping doubles fish and meat storage. Grow rye to draw bards to the Tavern."]
	if ashlands:
		explore = "Explore the rift"
		food = "Pick Ashroot for %d food every %ds or dig it up once for %d. Farming lets you transplant." % [Rules.PLANTS.ashroot.food, Rules.PLANTS.ashroot.seconds, Rules.ROOT_FOOD]
		hunt = ["Hunt the rift", "Hunting marks lizards and rams. Ripe Ashroot near magma lures crabs. A posted hunter butchers each crab for %d food and delivers from a full hut if nobody is free." % Rules.Hunting.CRAB_FOOD]
		research = ["Cinder blooms", "Cinders draw out lizards and open blooms for %ds. Forage in Work favors nearby blooms. Magma raises the Sun Forge tool and cart bonus to %d%%." % [Rules.BLOOM_SECONDS, Rules.MAGMA_BONUS]]
	elif coast:
		explore = "Explore the coast"
		hunt = ["Hunt the shore", "Post an archer at a tower or Hunter's Hut. Hunt seals and puffins on the beach or deer inland for %d food each. Tower kills need a free settler." % Rules.Hunting.FOOD]
		research = ["Wreck Strand", "Gulls circle before a gale. Find planks and mussels on the map. Send a woodcutter or forager in Work. A Forward Campfire shortens the haul."]
	elif c.ui.game and Rules.is_frostmere(c.ui.game.map):
		explore = "Explore Frostmere"
		food = "Research Fishing. Fish bite twice as fast in snow."
	elif c.ui.game and Rules.is_riverlands(c.ui.game.map):
		explore = "Explore the rivers"
		food = "Research Fishing. Staff a hut on each fork."
		research = ["Three Fords", "One tower can cover the twin fords. Watch for leaping salmon or check the map. A cloudburst brings %d food per cast on the marked fork." % Rules.SALMON_FOOD]
	if not ashlands:
		food += " If nobody is free, hunters and fishers deliver from full huts."
	food += " Windmill wheat grows +%d%% on two opposite sides, +%d%% on four. Eat every %ds. Two missed meals kill." % [Rules.WINDMILL_BONUS, Rules.FULL_WINDMILL_BONUS, Rules.MEAL]
	var mouse_research := "" if c.ui.pad else " Drag the tree or scroll to pan. Shift + scroll moves sideways."
	var sections := [
		[
			["Found a settlement", "Move with %s. Press %s to light the hearth and again for Research. Menus pause time. Survive %d nights." % [c.key_name("move"), c.key_name("accept"), Rules.NIGHTS]],
			["Feed the camp", food],
			hunt,
			["Assign work", "Tap %s at a resource to send or recall a worker. Hold for options. %s opens Council. In Work or training, %s cycles settlers. Match trades for double loads or faster relic runs." % [c.key_name("accept"), c.key_name("council"), c.key_name("build")]],
			["Welcome travelers", "Guests wait a day. %s to meet, %s to cycle. Auto-accept workers in Work. Veterans need 3 food, a bed and no training slot. Merchants trade once. A rescued hunter who leaves returns after three days." % [c.key_name("visitor"), c.key_name("build")]],
			["Build altars", "Your third ability triggers Mercy and Wrath. Your hero's first upgrade unlocks an altar that echoes that ability. Overlapping echoes never stack."]
		],
		[
			["Protect the fire", "Lose your hero, hearth or all settlers and the journey ends. Mend the hearth in Work. Rest near it to heal. Leave gates in walls for your people."],
			["Campfires and Storage", "Extend campfires %d tiles past the green line. Build Storage anywhere reachable. Assign nearby resources and escort the cart. Open Storage to send the crew home." % (Rules.CAMPFIRE_MARGIN / Rules.TILE)],
			["Chapel priests", "Priests refill mana at the Chapel. Upgrade it in Train troops for more spells and slots. Toggle spells in People. Rune Towers add %d range and cut mana costs by %d%%." % [Rules.RUNE_TOWER_RANGE_BONUS, Rules.RUNE_TOWER_MANA_DISCOUNT]],
			["Hold a post", "Staffed towers spot raids and migrants. On wood and stone towers, deck crews gain %d range and shield guards from %d%% damage. Rallying everyone leaves posts unguarded." % [Rules.TOWER_RANGE_BONUS, Rules.CONFIDENCE]],
			["Hold the line", "Dodge out of marked circles. Kill the Herald to slow wolves. Block the King with a guard or hero on Night %d. Lure the boar into a tree to stun it." % Rules.NIGHTS],
			[explore, "Visit the Old Altar to travel or offer a life for the Night Spire. From Day 2, recover carts with two idle settlers by day. Research Cartwright after Milling to build carts in Work."]
		],
		[
			["Move and interact", "%s moves your hero, build selection, site or research focus. %s confirms. %s goes back. %s and %s change tabs.%s" % [c.key_name("move"), c.key_name("accept"), c.key_name("back"), c.key_name("council"), c.key_name("map"), mouse_research]],
			["Settlement", "%s Build. %s Work. %s Map.%s Interact to pause or resume construction. Bridge from a bank. Use stone over magma." % [c.key_name("build"), c.key_name("council"), c.key_name("map"), mouse_build]],
			research,
			["Combat", "Tap %s to attack. Hold and release to charge. %s dodges. Tap %s to rally free troops. Hold for all. Hold again to restore orders." % [c.key_name("attack") if c.ui.pad else "J or left-click", c.key_name("dodge"), c.key_name("rally")]],
			["Time and view", "%s %s toggles double speed. %s pauses and saves. Set zoom and frame rate in Settings." % [zoom, c.key_name("speed"), c.key_name("pause")]]
		]
	]
	if c.ui.console_enabled:
		var sizes := "%s changes size." % c.key_name("map") if c.ui.pad else "Try raid XXL or migrants 2."
		sections[2].append(["Developer console", "Press %s after settling. Use build for all research and free, instant construction. Call the Great Boar with hunter, guests with migrants or raiders with wave (now) or raid (%ds). %s" % [c.key_name("dev_console"), Rules.RAID_WARNING, sizes]])
	var page: Array
	if tab == "Crossing":
		page = [
			["Beacon Point", "Extend campfire reach. At the ruin, send two idle settlers from the hearth with 8 timber and 4 stone. Once rebuilt, send a second cart with 1 relic to light the beacon."],
			["Read the flares", "Net makers signal in the first gale or on Day 2. Shipwrights follow on Day 6, pilots on Day 11. Guide boats in order through Day 14. Gales cut fuel from 6 timber to 2."],
			["Shelter the families", "Each family costs 12 food and reserves two beds. Guests do no work and need no further meals. Keep a hero, guard or archer within four tiles for 20 safe daylight seconds."],
			["Choose the ending", "At the lighthouse, commit before the Day 15 dusk warning. Pay 8 timber, 4 stone and 24 food. Otherwise face the King. Unfinished trips are refunded."],
			["Defend two fronts", "Raiders strike the landing, then the hearth. Each boat needs 12 seconds of escort with no raider within three tiles. Boats start at 0, 30 and 60 seconds. Miss dawn and lose."]
		]
	else:
		page = sections[c.ui.tab]
	var compact := page.size() == 6
	for i in page.size():
		var item: Array = page[i]
		var y := 136 + i * (80 if compact else 96)
		c.text(item[0], 160, y, Paint.LABEL, Paint.GOLD)
		c.paragraph(item[1], 160, y + 28, 960, Paint.BODY)


static func detail(c: Paint) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game
	var selected: Dictionary = ui.rows[ui.index]
	Hud.inventory(c, s)
	c.frame(136, 96, 1008, 584)
	if ui.panel == "council":
		tabs(c, 96)
	else:
		var title := "Train troops"
		if ui.panel == "priest":
			title = ui.priest.name + "  ·  Autocast"
		c.text(title, 640, 124, Paint.HEADING, Paint.CREAM, CENTER, 760)
		c.rule(160, 152, 960)
	var visible_rows := 10 if ui.panel == "council" and ui.tab == Menus.Tab.WORK else 7
	var first := maxi(0, ui.index - visible_rows + 1)
	var spacing := mini(56, floori(428.0 / mini(visible_rows, ui.rows.size())))
	for i in range(first, mini(first + visible_rows, ui.rows.size())):
		c.ribbon(i, 160, 176 + (i - first) * spacing, 456, spacing - 4, Paint.BODY)
	if ui.rows.size() > visible_rows:
		c.box(624, 176, 4, 420, Paint.LINE)
		c.box(624, 176 + 388.0 * ui.index / (ui.rows.size() - 1), 4, 32, Paint.GOLD)
	c.box(640, 176, 1, 424, Paint.LINE)
	var summary := "%d idle   /   %d settlers" % [Rules.idle(s).size(), s.people.size()]
	if ui.panel == "council" and ui.tab == Menus.Tab.PEOPLE and s.has("beacon"):
		summary = Hud.bed_summary(s)
	if ui.panel == "priest":
		var p := ui.priest
		summary = Menus.priest_status(s, p)
		c.text("%d / %d mana" % [floori(p.mana), Rules.UNITS.priest.mana], 388, 501, Paint.LABEL, Color("a6dbff"), CENTER)
		c.box(230, 524, 316, 12, Color("090606"))
		c.box(232, 526, 312.0 * p.mana / Rules.UNITS.priest.mana, 8, Color("549be2"))
		var priority := []
		for row in ui.rows:
			if row.get("enabled", false):
				priority.push_front(row.name)
		var order := ", then ".join(priority) if priority else "Autocast off"
		c.text(order, 388, 567, Paint.BODY, Paint.MUTED, CENTER)
	elif ui.panel == "train" and selected.kind in ["priest", "chapel"]:
		var chapel := Rules.chapel(s)
		if chapel:
			summary = "Chapel %d   ·   Prayer   %d / %d" % [chapel.level, Rules.prayer_slots(s).size(), chapel.level]
	c.text(summary, 880, 200, Paint.BODY, Paint.MUTED, CENTER, 408)
	c.preview(selected.kind, 880, 304)
	var person := ui.candidate()
	var heading: String = selected.name
	if person:
		heading = "%s  ·  %s" % [person.name, Rules.trade_name(person)]
	c.text(heading, 880, 383, Paint.HEADING, Paint.GOLD, CENTER, 408)
	var detail: String = selected.detail
	if selected.kind == "wood" and selected.target and Rules.woodcutter_bonus(s, selected.target):
		detail = "Chop %d%% faster at this tree. Take timber to the nearest drop-off." % Rules.WOODCUTTER_BONUS
	if person.has("storage"):
		detail = "Bring each load to Storage. Both settlers take the cart to the nearest fire."
	c.paragraph(detail, 880, 424, 424, Paint.BODY, true)
	if selected.action == "toggle_spell":
		c.text("%d mana   ·   %ds base cooldown" % [selected.mana, Rules.UNITS.priest.delay], 880, 521, Paint.BODY, Color("a6dbff"), CENTER)
	elif selected.action == "spells":
		var p: Dictionary = selected.target
		var status := "%d / %d mana   ·   %s" % [floori(p.mana), Rules.UNITS.priest.mana, Menus.priest_status(s, p)]
		c.text(status, 880, 541, Paint.BODY, Color("a6dbff"), CENTER, 402)
	if person and selected.action == "assign" and selected.target and selected.target.has("amount"):
		var resource: String = "stone" if selected.kind == "quarry" else selected.kind
		var capacity := Rules.load_limit(person, resource)
		var match_trade := Rules.matches_trade(person, resource)
		var benefit := "%d per trip" % capacity
		if selected.kind == "relic":
			benefit = "Faster return" if match_trade else "Normal return"
		elif selected.target.amount < capacity:
			benefit = "%d left  ·  One trip" % selected.target.amount
		elif match_trade:
			benefit += "  ·  Double load"
		c.text(benefit, 880, 525, Paint.BODY, Paint.MINT if match_trade else Paint.MUTED, CENTER)
	costs(c, selected, 880, 524)
	if selected.issue:
		c.text(selected.issue, 880, 570, Paint.BODY, Paint.CORAL, CENTER, 405)
	c.rule(160, 624, 960)
	c.hint("back", "Back", 160, 652, true)
	if person and ui.candidates().size() > 1:
		c.hint("build", "Next settler", 640 - c.hint_width("build", "Next settler") / 2, 652, true)
	var action := "Select"
	if selected.action == "toggle_spell" and not selected.issue:
		action = "Toggle autocast"
	elif selected.action == "toggle_welcome":
		action = "Toggle"
	elif selected.action == "spells":
		action = "Manage spells"
	c.hint("choose", action, 1120 - c.hint_width("choose", action), 652, true)


static func marker(c: Paint, actor: Dictionary, radius: int, color: Color) -> void:
	var scale: float = 480.0 / (c.ui.game.map.rows * Rules.TILE)
	c.diamond(actor.x * scale, actor.y * scale, radius, color)


static func cart_marker(c: Paint, x: float, y: float, cart: Dictionary) -> void:
	var color := Color(Rules.Cart.LOADS[cart.id].color) if cart.id in Rules.Cart.LOADS else Paint.MINT
	c.box(x - 11, y - 7, 22, 14, Paint.INK)
	c.box(x - 9, y - 5, 18, 9, color)
	for wheel: int in [-6, 6]:
		c.box(x + wheel - 4, y + 4, 8, 7, Paint.INK)
		c.box(x + wheel - 2, y + 5, 4, 4, color)
	if cart.has("trail"):
		c.box(x - 6, y - 3, 12, 4, Paint.INK)


static func valley(c: Paint) -> void:
	var s: Dictionary = c.ui.game
	var map: Dictionary = s.map
	var ashlands := Rules.is_ashlands(map)
	var coast := Rules.is_coast(map)
	var frostmere := Rules.is_frostmere(map)
	var riverlands := Rules.is_riverlands(map)
	var gulls := Rules.gale_soon(s)
	var soon := Rules.salmon_soon(s)
	var fork := Rules.Riverlands.salmon_run(s, soon)
	var salmon := Color("ffac76")
	var tracking: bool = ashlands and Rules.Tech.HUNTING in s.tech
	var cell := floori(480.0 / map.rows)
	var width: int = map.cols * cell
	var terrain := {"water": Color("284857"), "mountain": Color("504c52"), "meadow": Color("87965d")}
	var ground := Color("716b54")
	if ashlands:
		ground = Color("667889")
		terrain = {"magma": Color("de5026"), "mountain": Color("232938"), "scoria": Color("424756")}
	elif frostmere:
		ground = Color("718599")
		terrain = {"water": Color("1d596b"), "mountain": Color("354052"), "meadow": Color("94a9bb")}
	elif coast:
		terrain.water = Color("235765")
		terrain.sand = Color("b79867")
	elif riverlands:
		ground = Color("4a644a")
		terrain.water = Color("136373")
		terrain.meadow = Color("8ba864")
	c.frame(104, 72, 1072, 552)
	c.draw_set_transform(Vector2(138, 107))
	c.box(-1, -1, width + 2, 482, Paint.LINE)
	c.box(0, 0, width, 480, ground)
	for i in map.tiles.size():
		var tile: String = map.tiles[i]
		if tile in ["grass", "ash"]:
			continue
		var x: int = (i % map.cols) * cell
		var y := floori(i / float(map.cols)) * cell
		c.box(x, y, cell, cell, terrain[tile])
		if tile == "mountain" and (i < map.cols or map.tiles[i - map.cols] != tile):
			c.box(x, y, cell, 3, Color("939fad") if ashlands or frostmere else Color("a19d92"))
	for spot in fork:
		var x: int = (spot % map.cols) * cell
		var y := floori(spot / float(map.cols)) * cell
		c.box(x, y, cell, cell, Color(salmon, 0.38))
	for spot in Rules.Riverlands.midstream(fork, map.cols):
		if (spot % map.cols) % 2:
			continue
		var pos := Rules.cell_center(map, spot)
		marker(c, pos, 7, Paint.INK)
		marker(c, pos, 5, salmon)
	var wood := Color("101420") if ashlands else Color("272e24")
	var colors := {"wood": wood, "berries": Color("ed8f7a"), "stone": Color("ced3ce"), "relic": Paint.GOLD}
	var petals := Color("ff8fc9")
	var salvage := {"planks": Color("ffa2de"), "mussels": Color("83fff5")}
	for node: Dictionary in map.nodes:
		if node.kind in Rules.SALVAGE:
			if node.amount or gulls:
				marker(c, node, 7, Paint.INK)
				marker(c, node, 5, salvage[node.kind])
		elif node.amount:
			var color: Color = colors.berries if node.kind in Rules.PLANTS else colors[node.kind]
			if node.kind == "bloom":
				marker(c, node, 5, petals)
			else:
				marker(c, node, 7 if node.kind == "relic" else cell >> 1, color)
	if tracking:
		for animal: Dictionary in s.wildlife.values():
			if animal.hp:
				marker(c, animal, 6, Paint.INK)
				marker(c, animal, 4, Paint.MINT)
	for building: Dictionary in s.buildings:
		marker(c, building, 5, Color("d08b52"))
	for piece: Dictionary in map.structures.values():
		marker(c, piece, 4, Paint.CREAM if piece.kind in Rules.BRIDGES else Color("b18c64"))
	for site: Dictionary in s.sites.values():
		marker(c, site, 4, Paint.GOLD)
	if s.hearth:
		marker(c, s.hearth, 11, Color("ff943e"))
	if s.altar.discovered:
		marker(c, s.altar, 10, Color("dd98ff"))
	var carts: Array = []
	var storage := false
	for depot in s.buildings + s.sites.values():
		if depot.kind != "storage":
			continue
		storage = true
		marker(c, depot, 8, Paint.MINT)
		if depot.has("cart"):
			cart_marker(c, roundf(depot.cart.x * cell / Rules.TILE), roundf(depot.cart.y * cell / Rules.TILE), depot.cart)
	for cart in map.get("carts", {}).values():
		if not cart.amount and not cart.has("trail"):
			continue
		carts.append(cart)
		cart_marker(c, roundf(cart.x * cell / Rules.TILE), roundf(cart.y * cell / Rules.TILE), cart)
	for enemy: Dictionary in Rules.visible_enemies(s):
		marker(c, enemy, 7, Color("ec3239"))
	marker(c, s.hero, 9, Paint.INK)
	marker(c, s.hero, 6, Paint.CREAM)
	if s.has("beacon"):
		var point := Rules.beacon_position(s)
		var base := (Vector2(point.x, point.y) * cell / Rules.TILE).round()
		Crossing.sprite(c, Crossing.MARKER, base + Vector2.UP * 5)
	c.draw_set_transform(Vector2.ZERO)
	if s.has("beacon"):
		var status := Rules.beacon_name(s)
		if Rules.beacon_site(s):
			status = "Under repair"
		if Rules.crossing_tonight(s):
			status = "Boarding point"
		var deadline := "Guide boats through Day 14   ·   Decide before the Day 15 dusk warning"
		if s.endless:
			deadline = "Wreck Strand   ·   Endless journey"
		elif Rules.crossing_tonight(s):
			deadline = "Night 15   ·   Defend the landing and the hearth"
		elif s.day == Rules.NIGHTS:
			deadline = "Night 15   ·   The Hollow King"
			if Rules.beacon_action(s) == "prepare" or s.beacon.pending:
				deadline = "Choose evacuation at the light before the dusk warning"
		Crossing.sprite(c, Crossing.MARKER, Vector2(Paint.EDGE_PADDING + 8, Paint.HEADER_Y + 8))
		c.text(status, Paint.EDGE_PADDING + 32, Paint.HEADER_Y, Paint.LABEL, Paint.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 240, 3)
		c.text(deadline, Paint.RIGHT_EDGE, Paint.HEADER_Y, Paint.BODY, Paint.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 716, 3)
		c.text(Rules.beacon_objective(s), 640, Paint.FOOTER_Y, Paint.BODY, Paint.GOLD, CENTER, 650, 3)
	var legend := 640 + (width >> 1)
	c.text(map.get("layout", Rules.region_name(map)), legend, 120, Paint.LABEL, Paint.GOLD, CENTER, 238)
	c.text("Gale approaching" if gulls else "Seed   %d" % s.seed, legend, 156, Paint.BODY, Paint.MUTED, CENTER)
	c.rule(legend - 104, 187, 208)
	var labels := [
		["Hero", Paint.CREAM], ["Relic", Paint.GOLD], ["Stone", colors.stone],
		["Ashroot" if ashlands else "Berries & nuts", colors.berries], ["Enemies" if ashlands else "Raiders", Color("ec3239")]
	]
	if Rules.bloom_time(s):
		labels.append(["Blooms  %ds" % Rules.bloom_time(s), petals])
	if tracking:
		labels.append(["Lizards & rams", Paint.MINT])
	if coast:
		labels.append_array([["Planks", salvage.planks], ["Mussels", salvage.mussels]])
	if fork:
		labels.append(["Salmon soon" if soon else "Salmon run", salmon])
	if s.altar.discovered:
		labels.insert(1, ["Old Altar", Color("dd98ff")])
	if s.hearth:
		labels.insert(1, ["Hearth", Color("ff943e")])
	if storage:
		labels.append(["Storage", Paint.MINT])
	var first_cart := labels.size()
	for cart in carts:
		labels.append([Rules.Cart.LOADS[cart.id].name, Color(Rules.Cart.LOADS[cart.id].color)])
	var markers := labels.size()
	if ashlands:
		labels.append_array([["Scoria", terrain.scoria], ["Mountain", terrain.mountain], ["Magma", terrain.magma]])
	elif coast:
		labels.append_array([["Meadow", terrain.meadow], ["Beach", terrain.sand], ["Mountain", terrain.mountain], ["Sea", terrain.water]])
	elif frostmere:
		labels.append_array([["Snowdrift", terrain.meadow], ["Mountain", terrain.mountain], ["Spring", terrain.water]])
	else:
		labels.append_array([["Meadow", terrain.meadow], ["Mountain", terrain.mountain], ["River" if riverlands else "Lake", terrain.water]])
	var spacing := mini(47, floori(374.0 / (labels.size() - 1)))
	for i in labels.size():
		var y := 219 + i * spacing
		if i >= first_cart and i < markers:
			cart_marker(c, legend - 86, y, carts[i - first_cart])
		elif i < markers:
			c.diamond(legend - 86, y, 8, labels[i][1])
		else:
			c.box(legend - 94, y - 8, 16, 16, labels[i][1])
		c.text(labels[i][0], legend - 60, y, Paint.BODY, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 214)
	c.hint("back", "Close map", Paint.EDGE_PADDING, Paint.FOOTER_Y, true)
	c.right_hint("build", "World map", Paint.FOOTER_Y, true)
