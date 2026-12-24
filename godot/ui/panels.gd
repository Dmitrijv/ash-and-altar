extends RefCounted

const Paint = preload("res://ui/paint.gd")
const Rules = preload("res://sim/rules.gd")
const Menus = preload("res://ui/menus.gd")
const Hud = preload("res://ui/hud.gd")
const WorldMap = preload("res://ui/world_map.gd")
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
	c.box(0, 0, 1280, 720, Color("090707ae"))
	match c.ui.panel:
		"build", "train", "council", "priest": detail(c)
		"guide": guide(c)
		"map": valley(c)
		"world", "travel": WorldMap.draw(c)
		_: modal(c)


static func console(c: Paint) -> void:
	c.frame(236, 408, 808, 246)
	c.text("Developer console", 264, 440, 27, Paint.GOLD)
	c.text("Paused", 1016, 440, 24, Paint.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	var commands := Menus.CONSOLE_COMMANDS.keys()
	var selected := c.ui.console_name()
	for i in commands.size():
		var key: String = commands[i]
		var x := 264 + i % 2 * 410
		var y := 476 + floori(i / 2.0) * 30
		c.text(key, x, y, 25, Paint.MINT if key == selected else Paint.CREAM)
		c.text(Menus.CONSOLE_COMMANDS[key], x + 104, y, 24, Paint.MUTED)
	c.box(260, 561, 760, 40, Color("0d0c0b"))
	c.text(">", 274, 582, 28, Paint.GOLD)
	var line := c.ui.command
	c.text(line, 298, 582, 28)
	if not c.ui.pad and fmod(c.time, 1.0) < 0.6:
		c.box(300 + c.width(line, 28), 570, 2, 22, Paint.CREAM)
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
		c.text("Optional size    1 or 2", 264, 628, 24, Paint.MUTED)
	else:
		var sizes: Array[String] = []
		for size: String in Rules.CONSOLE_RAIDS:
			sizes.append("%s %d" % [size, Rules.CONSOLE_RAIDS[size]])
		c.text("Raid sizes    " + "   ·   ".join(sizes), 264, 628, 24, Paint.MUTED)
	c.hint("choose", "Run", 744, 626, true)
	c.hint("back", "Close", 888, 626, true)


static func _tavern(c: Paint, y: int) -> void:
	var s := c.ui.game
	var inn := Rules.Tavern.find(s)
	var appeal := Rules.Tavern.appeal(inn)
	var x := 376 if Rules.is_coast(s.map) else 404
	for dish: String in Rules.Tavern.dishes(s.map):
		var served: bool = dish in inn.fare
		c.diamond(x, y + 230, 6, Paint.MINT if served else Color("695b4a"))
		if not served:
			c.diamond(x, y + 230, 4, Paint.INK)
		c.text(Rules.Tavern.DISHES[dish], x + 12, y + 230, 24, Paint.MINT if served else Paint.MUTED)
		x += 97
	var chance := appeal * Rules.Tavern.CHANCE
	var pair := roundi(100 * (Rules.PAIR_CHANCE + chance))
	var veteran := 100 * (Rules.VETERAN_CHANCE + chance)
	var odds := "%d%% chance of a pair   ·   %.1f%% veteran" % [pair, veteran]
	var group := "Next group" if s.visitorsResolved else "After the first worker"
	var earlier := appeal * Rules.Tavern.EARLIER
	c.text("%s   ·   Up to %d:%02d sooner" % [group, floori(earlier / 60.0), earlier % 60], 640, y + 268, 27, Paint.GOLD, CENTER)
	c.text(odds, 640, y + 301, 26, Paint.MUTED, CENTER)
	var detail := "Grow rye on a Plantation. One harvest fills a keg and draws a bard."
	if inn.brew == "rye":
		detail = "The next harvest will fill the keg."
	elif inn.brew == "beer":
		detail = "Rye beer ready. A bard will come with the next group."
	c.paragraph(detail, 640, y + 343, 500, 26, true)


static func _storage(s: Dictionary, hut: Dictionary) -> String:
	var loads := Rules.hut_loads(s, hut).size()
	var food := Rules.stored_food(s, hut)
	var status := "%d food waiting" % food if food or not loads else "In transit"
	return "%d/%d baskets  ·  %s" % [loads, Rules.storage_capacity(s), status]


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
			var send: Dictionary = ui.rows[1]
			var roles := "One pulls, one pushes"
			if not send.issue:
				roles = "%s pulls, %s pushes" % [send.puller.name, send.pusher.name]
			totals = roles if ui.cart.id == "boar" else "%s  ·  +%d timber from frame" % [roles, Rules.Cart.FRAME_TIMBER]
		"hunting_hut":
			kind = "hunting_hut"
			title = Rules.BUILDINGS[kind].name
			body = "An archer roams for %s by day." % Menus.prey_name(s.map)
			if Rules.is_ashlands(s.map):
				body = "Hunts lizards and butchers fallen crabs."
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
			var name := Rules.settler_name(visitor.id)
			kind = visitor.role if visitor.role else "visitor"
			var spot: Vector2i = Rules.VISITOR_SPOTS[visitor.variant]
			if visitor.x != s.hearth.x + spot.x or visitor.y != s.hearth.y + spot.y:
				title = "At the Tavern"
			totals = "%d / %d beds used   ·   %d food in store" % [s.people.size(), Rules.capacity(s), floori(s.stock.food)]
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
			if ui.panel == "won":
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
	var spacing := 50 if ui.panel == "settings" else 62
	if ui.panel in ["tower", "farm"] and ui.rows.size() == 5:
		spacing = 54
	var h: int = 162 + ui.rows.size() * spacing + (102 if body else 0) + (76 if kind else 0)
	if kind == "tavern":
		h += 198
	elif kind == "bard":
		h += 62
	var y := 350 - roundi(h * 0.5)
	var group := ui.panel == "visitor" and ui.guests.size() > 1
	c.frame(342, y, 596, h, true)
	c.text(title, 640, y + 57, 35, Paint.CREAM, CENTER, true)
	c.rule(403, y + (90 if kind in Rules.TOWERS or kind in ["campfire", "hunting_hut", "fishery", "bard", "tavern"] else 98), 474)
	if kind:
		c.preview(kind, 640, y + 155, crew, show_guard)
	if kind == "tavern":
		_tavern(c, y)
	elif kind == "bard":
		c.paragraph(body, 640, y + 231, 498, 27, true)
		c.text(totals, 640, y + 326, 26, Paint.MUTED, CENTER)
	elif totals:
		c.text(body, 640, y + 238, 29, Paint.CREAM, CENTER)
		c.text(totals, 640, y + 271, 26, Paint.MUTED, CENTER)
	elif body:
		var offset := 238 if ui.panel == "tower" else (232 if kind else 145)
		c.paragraph(body, 640, y + offset, 490, 28, true)
	var top: int = y + h - ui.rows.size() * spacing - 34
	for i in ui.rows.size():
		var row_y := top + i * spacing
		var cycle: bool = i == ui.index and ui.rows[i].get("troops", []).size() > 1
		c.ribbon(i, 388, row_y, 392 if cycle else 504, spacing - 8)
		if cycle:
			c.hint("build", "Next", 793, row_y + (spacing - 8) * 0.5, true)
	var issue: String = ui.rows[ui.index].issue
	if issue:
		c.text(issue, 640, y + h + 30, 26, Paint.CORAL, CENTER)
	if ui.panel == "settings":
		c.hint("move" if ui.pad else "A/D", "Adjust", 582, y + h + 32)
	if ui.panel == "cart" and ui.rows[ui.index].action == "dispatch" and not issue:
		c.hint("build", "Next pair", 568, y + h + 43, true)
	if ui.panel in ["farm", "fishery", "quarry", "plant"] and not issue and ui.candidate() and Rules.idle(s).size() > 1:
		c.hint("build", "Next settler", 553, y + h + 43, true)
	if group:
		c.hint("build", "Next   %d / %d" % [ui.tab + 1, ui.guests.size()], 728, y + 155, true)
	if ui.panel == "pause":
		var details := "%s  %d    /    %d × %d    /    Day %d" % [Rules.region_name(s.map), s.seed, s.map.cols, s.map.rows, s.day]
		c.text(details, 640, y + h + 40, 27, Paint.CREAM, CENTER)


static func tabs(c: Paint) -> void:
	var ui := c.ui
	var labels := Menus.tabs(ui.panel)
	for i in 2:
		var action := "map" if i else "council"
		var key := c.key_name(action) if ui.pad else ("D" if i else "A")
		var x := 1017 if i else 263
		c.frame(x - 24, 132, 48, 36)
		c.text(key, x, 152, 24, Paint.CREAM, CENTER)
		ui.targets.append({"rect": Rect2(x - 30, 120, 60, 60), "action": action})
	var spacing: int = {2: 332, 3: 244, 4: 180}[labels.size()]
	for i in labels.size():
		var x := 640 + (i - (labels.size() - 1) * 0.5) * spacing
		var active: bool = ui.tab == i
		c.text(labels[i], x, 151, 28, Paint.GOLD if active else Paint.MUTED, CENTER, true)
		if active:
			c.rule(x - 78, 182, 156)
		else:
			var half := minf(132, spacing * 0.45)
			ui.targets.append({"rect": Rect2(x - half, 119, half * 2, 60), "tab": i})


static func combat_guide(c: Paint) -> void:
	var s := c.ui.game
	var hero := Rules.hero_data(s)
	var aim := "Aim with the right stick. Tap %s or hold and release." % c.key_name("attack") if c.ui.pad else "Aim and left-click, or press J. Hold and release to charge."
	c.text(aim, 640, 205, 27, Paint.GOLD, CENTER)
	c.text(hero.primary, 640, 232, 24, Paint.CREAM, CENTER)
	for slot: int in hero.skills.size():
		var skill: Dictionary = hero.skills[slot]
		var y := 268 + slot * 82
		var cost := "%ss" % skill.cooldown if slot < 3 else "Ultimate  ·  %d kills" % Rules.ULTIMATE_KILLS
		if slot == 2 and not c.ui.pad:
			cost += "  ·  Also bound to Q"
		c.icon(Paint.SKILL_ICONS[s.hero.kind][slot], 208, y + 13, 5)
		c.skill_hint(c.ui.SKILL_ACTIONS[slot], 286, y + 13)
		c.text(skill.name, 346, y, 29, Paint.GOLD)
		c.text(cost, 366 + c.width(skill.name, 29), y, 25, Paint.MUTED)
		c.paragraph(skill.text, 346, y + 28, 748, 24)
	c.text("Move to aim %s. Stand still without aiming to target the nearest foe." % hero.skills[0].name,
			640, 590, 23, Paint.CREAM, CENTER)
	c.text("Light the hearth to unlock attacks. Kills by troops and defenses count too.", 640, 617, 23, Paint.MINT, CENTER)


static func guide(c: Paint) -> void:
	c.frame(136, 92, 1008, 552, true)
	tabs(c)
	c.hint("back", "Back", 573, 677, true)
	if Menus.GUIDE_TABS[c.ui.tab] == "Combat":
		combat_guide(c)
		return
	var mouse_build := "" if c.ui.pad else " Hover bottom left for shortcuts. Click to place, right-click to go back."
	var zoom := "Use the mouse wheel or + and - to zoom."
	if c.ui.pad:
		zoom = "Hold %s and tap %s to zoom out or %s to zoom in." % [c.key_name("visitor"), c.key_name("council"), c.key_name("map")]
	var ashlands: bool = c.ui.game and Rules.is_ashlands(c.ui.game.map)
	var coast: bool = c.ui.game and Rules.is_coast(c.ui.game.map)
	var explore := "Explore the valley"
	var food := "Research Farming or Fishing. Idle settlers fetch fish from huts."
	var hunt := ["Forage and hunt", "Forage in Work. Bushes regrow. After Farming, %s uproots them. Green thumb guarantees a sapling. Replant in Build. Idle settlers haul %d food per deer from huts." % [c.key_name("accept"), Rules.Hunting.FOOD]]
	var research := ["Research", "Learn both parents where paths meet. Drill raises troop limits. Boatbuilding unlocks boats. Storekeeping doubles fish and meat storage. Grow rye to draw bards to the Tavern."]
	if ashlands:
		explore = "Explore the rift"
		food = "Pick Ashroot for %d food every %ds or dig it up once for %d. Farming lets you transplant." % [Rules.PLANTS.ashroot.food, Rules.PLANTS.ashroot.seconds, Rules.ROOT_FOOD]
		hunt = ["Hunt the rift", "Hunting marks lizards. Ripe Ashroot near magma lures crabs. Fight one, then let a posted hunter butcher it for %d food. Leave a settler free to haul." % Rules.Hunting.CRAB_FOOD]
		research = ["Cinder blooms", "Cinders draw out lizards and open blooms for %ds. Forage in Work favors nearby blooms. The Ember's Sun Forges fire %d%% faster beside magma." % [Rules.BLOOM_SECONDS, Rules.MAGMA_HASTE]]
	elif coast:
		explore = "Explore the coast"
		hunt = ["Hunt the shore", "Post an archer at a tower or Hunter's Hut. Hunt seals on the beach and deer inland. Idle settlers bring home %d food per catch." % Rules.Hunting.FOOD]
		research = ["Wreck Strand", "Gulls circle before a gale. Find planks and mussels on the map. Send a woodcutter or forager in Work. A Forward Campfire shortens the haul."]
	elif c.ui.game and Rules.is_frostmere(c.ui.game.map):
		explore = "Explore Frostmere"
		food = "Research Fishing. Fish bite twice as fast in snow. Keep a settler free to haul."
	elif c.ui.game and Rules.is_riverlands(c.ui.game.map):
		explore = "Explore the rivers"
		food = "Research Fishing. Staff a hut on each fork. Leave a settler free to haul."
		research = ["Three Fords", "One tower can cover the twin fords. Watch for leaping salmon or check the map. A cloudburst brings %d food per cast on the marked fork." % Rules.SALMON_FOOD]
	food += " Windmill wheat grows +%d%% on two opposite sides, +%d%% on four. Eat every %ds. Two missed meals kill." % [Rules.WINDMILL_BONUS, Rules.FULL_WINDMILL_BONUS, Rules.MEAL]
	var mouse_research := "" if c.ui.pad else " Drag the tree or scroll to pan. Shift + scroll moves sideways."
	var sections := [
		[
			["Found a settlement", "Move with %s. Press %s to light the hearth. Interact with it to open Research. Time stops in menus. Survive %d nights." % [c.key_name("move"), c.key_name("accept"), Rules.NIGHTS]],
			["Feed the camp", food],
			hunt,
			["Assign work", "Open Council with %s. In Work or training, %s cycles settlers. Match trades for double loads or faster relic runs. Recall workers in People." % [c.key_name("council"), c.key_name("build")]],
			["Welcome travelers", "Guests wait a day. %s to meet, %s to cycle. Auto-accept workers in Work. Veterans need 3 food, a bed and no training slot. Tavern merchants trade once." % [c.key_name("visitor"), c.key_name("build")]],
			["Build altars", "Your third ability triggers Mercy and Wrath. Your hero's first upgrade unlocks an altar that echoes that ability. Overlapping echoes never stack."]
		],
		[
			["Protect the fire", "Lose your hero, hearth or all settlers and the journey ends. Mend the hearth in Work. Rest near it to heal. Leave gates in walls for your people."],
			["Campfires and Toolcraft", "Dots mark open sites. Campfires take deliveries up to %d tiles past the mint line. Idle settlers haul timber from huts to the hearth. Mills add timber. Quarries run dry." % (Rules.CAMPFIRE_MARGIN / Rules.TILE)],
			["Chapel priests", "Priests refill mana at the Chapel. Upgrade it in Train troops for more spells and slots. Toggle spells in People. Rune Towers add %d range and cut mana costs by %d%%." % [Rules.RUNE_TOWER_RANGE_BONUS, Rules.RUNE_TOWER_MANA_DISCOUNT]],
			["Hold a post", "Staffed towers spot raids and migrants. On wood and stone towers, deck crews gain %d range and shield guards from %d%% damage. Rallying everyone leaves posts unguarded." % [Rules.TOWER_RANGE_BONUS, Rules.CONFIDENCE]],
			["Hold the line", "Dodge out of marked circles. Kill the Herald to slow wolves. Block the King with a guard or hero on Night %d. Lure the boar into a tree to stun it." % Rules.NIGHTS],
			[explore, "Find the Old Altar to mark it. Open its world map to travel or offer a life for the Night Spire. From Day 2, send two idle settlers to a cart by day."]
		],
		[
			["Move and interact", "%s moves your hero, site or research focus. %s confirms. %s closes menus. %s and %s change tabs.%s" % [c.key_name("move"), c.key_name("accept"), c.key_name("back"), c.key_name("council"), c.key_name("map"), mouse_research]],
			["Settlement", "%s Build. %s Work. %s Map.%s One builder per site. Interact to pause or resume. Bridge from a bank. Use stone over magma." % [c.key_name("build"), c.key_name("council"), c.key_name("map"), mouse_build]],
			research,
			["Combat", "Tap %s to attack. Hold and release to charge. %s dodges. Tap %s to rally free troops. Hold for all. Hold again to restore orders." % [c.key_name("attack") if c.ui.pad else "J or left-click", c.key_name("dodge"), c.key_name("rally")]],
			["Time and view", "%s %s toggles double speed. %s pauses and saves. Set zoom and frame rate in Settings." % [zoom, c.key_name("speed"), c.key_name("pause")]]
		]
	]
	if c.ui.console_enabled:
		var sizes := "%s changes size." % c.key_name("map") if c.ui.pad else "Try raid XXL or migrants 2."
		sections[2].append(["Developer console", "Press %s after settling. Use build for free, instant construction and hunter for the Great Boar. Call migrants or send raiders with wave (now) or raid (%ds). %s" % [c.key_name("dev_console"), Rules.RAID_WARNING, sizes]])
	var page: Array = sections[c.ui.tab]
	var compact := page.size() == 6
	for i in page.size():
		var item: Array = page[i]
		var y := 209 + i * 72 if compact else 216 + i * 84
		c.diamond(192, y, 6, Paint.GOLD)
		c.text(item[0], 214, y, 26 if compact else 29, Paint.GOLD)
		c.paragraph(item[1], 214, y + (23 if compact else 28), 864, 22 if compact else 24)


static func detail(c: Paint) -> void:
	var ui := c.ui
	var s: Dictionary = ui.game
	var selected: Dictionary = ui.rows[ui.index]
	Hud.inventory(c, s, 25)
	c.frame(147, 106, 986, 516, true)
	if ui.panel in ["council", "build"]:
		tabs(c)
	else:
		var title := "Train troops"
		if ui.panel == "priest":
			title = ui.priest.name + "  ·  Autocast"
		c.text(title, 640, 154, 36, Paint.GOLD, CENTER, true, 760)
		c.rule(259, 185, 762)
	var fit := ui.panel == "build" or (ui.panel == "council" and ui.tab == Menus.Tab.WORK)
	var visible_rows := ui.rows.size() if fit else 7
	var first := maxi(0, ui.index - visible_rows + 1)
	var spacing := 54 if ui.rows.size() > 6 else 62
	if fit:
		spacing = floori(384.0 / visible_rows)
	for i in range(first, mini(first + visible_rows, ui.rows.size())):
		var y := 211 + (i - first) * spacing
		if ui.panel == "build" and ui.rows[i].kind in Rules.ALTARS:
			if i == first or ui.rows[i - 1].kind not in Rules.ALTARS:
				c.box(193, y + 1, 405, 1, Color("95744e"))
			y += 8
		c.ribbon(i, 187, y, 417, spacing - (4 if ui.panel == "build" else 6), mini(30, spacing - 1))
	if ui.rows.size() > visible_rows:
		c.box(614, 211, 4, 372, Color("504641"))
		c.box(614, 211 + 342.0 * ui.index / (ui.rows.size() - 1), 4, 30, Paint.GOLD)
	c.box(638, 216, 2, 353, Color("554a3a"))
	var summary := "%d idle   /   %d settlers" % [Rules.idle(s).size(), s.people.size()]
	if ui.panel == "build":
		if ui.free_build:
			summary = "Free build   ·   Instant"
		elif selected.kind in Rules.PLANTS:
			summary = "Saplings in store   ·   %d" % s.hearth.saplings[selected.kind]
		else:
			var labor := "1 idle settler" if Rules.idle_person(s) else "Waits for a settler"
			summary = "%s   ·   %ds" % [labor, Rules.build_seconds(selected.kind)]
			if selected.kind in Rules.ALTARS:
				summary += "   ·   One per settlement"
	elif ui.panel == "priest":
		var p := ui.priest
		summary = Menus.priest_status(s, p)
		c.text("%d / %d mana" % [floori(p.mana), Rules.UNITS.priest.mana], 396, 501, 30, Color("a6dbff"), CENTER)
		c.box(238, 524, 316, 12, Color("090606"))
		c.box(240, 526, 312.0 * p.mana / Rules.UNITS.priest.mana, 8, Color("549be2"))
		var priority := []
		for row in ui.rows:
			if row.get("enabled", false):
				priority.push_front(row.name)
		var order := ", then ".join(priority) if priority else "Autocast off"
		c.text(order, 396, 567, 26, Paint.MUTED, CENTER)
	elif ui.panel == "train" and selected.kind in ["priest", "chapel"]:
		var chapel := Rules.chapel(s)
		if chapel:
			summary = "Chapel %d   ·   Prayer   %d / %d" % [chapel.level, Rules.prayer_slots(s).size(), chapel.level]
	c.text(summary, 865, 226, 27, Paint.MUTED, CENTER, false, 408)
	c.preview(selected.kind, 865, 304)
	var person := ui.candidate()
	var heading: String = selected.name
	if person:
		heading = "%s  ·  %s" % [person.name, Rules.trade_name(person)]
	c.text(heading, 865, 383, 35, Paint.GOLD, CENTER, false, 408)
	var detail: String = selected.detail
	if selected.kind == "wood" and selected.target and Rules.woodcutter_bonus(s, selected.target):
		detail = "Chop %d%% faster at this tree. Take timber to the nearest drop-off." % Rules.WOODCUTTER_BONUS
	c.paragraph(detail, 865, 424, 388, 27, true)
	if selected.action == "toggle_spell":
		c.text("%d mana   ·   %ds base cooldown" % [selected.mana, Rules.UNITS.priest.delay], 865, 521, 27, Color("a6dbff"), CENTER)
	elif selected.action == "spells":
		var p: Dictionary = selected.target
		var status := "%d / %d mana   ·   %s" % [floori(p.mana), Rules.UNITS.priest.mana, Menus.priest_status(s, p)]
		c.text(status, 865, 541, 27, Color("a6dbff"), CENTER, false, 402)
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
		c.text(benefit, 865, 525, 28, Paint.MINT if match_trade else Paint.MUTED, CENTER)
	var costs: Array = selected.cost.keys()
	for i in costs.size():
		var kind: String = costs[i]
		var amount: int = selected.cost[kind]
		var x := 797 + (i - (costs.size() - 1) * 0.5) * 157
		c.icon(kind, x, 519)
		var color := Paint.MINT if s.stock[kind] >= amount else Paint.CORAL
		c.text("%d %s" % [amount, Rules.RESOURCES[kind].name], x + 23, 521, 26, color)
	if selected.issue:
		c.text(selected.issue, 865, 570, 26, Paint.CORAL, CENTER, false, 405)
	if person and Rules.idle(s).size() > 1:
		c.hint("back", "Back", 326, 668, true)
		c.hint("build", "Next settler", 543, 668, true)
		c.hint("choose", "Select", 818, 668, true)
	else:
		c.hint("back", "Exit free build" if ui.free_build else "Back", 437, 668, true)
		var action := "Choose site" if ui.panel == "build" else "Select"
		if selected.action == "toggle_spell" and not selected.issue:
			action = "Toggle autocast"
		elif selected.action == "toggle_welcome":
			action = "Toggle"
		elif selected.action == "spells":
			action = "Manage spells"
		c.hint("choose", action, 684, 668, true)


static func marker(c: Paint, actor: Dictionary, radius: int, color: Color) -> void:
	var scale: float = 480.0 / (c.ui.game.map.rows * Rules.TILE)
	c.diamond(actor.x * scale, actor.y * scale, radius, color)


static func cart_marker(c: Paint, x: float, y: float, cart: Dictionary) -> void:
	var color := Color(Rules.Cart.LOADS[cart.id].color)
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
	c.frame(91, 57, 1098, 583, true)
	c.draw_set_transform(Vector2(138, 107))
	c.box(-3, -3, width + 6, 486, Color("a58051"))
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
	for cart in map.get("carts", {}).values():
		if not cart.amount and not cart.has("trail"):
			continue
		carts.append(cart)
		cart_marker(c, roundf(cart.x * cell / Rules.TILE), roundf(cart.y * cell / Rules.TILE), cart)
	for enemy: Dictionary in Rules.visible_enemies(s):
		marker(c, enemy, 7, Color("ec3239"))
	marker(c, s.hero, 9, Paint.INK)
	marker(c, s.hero, 6, Paint.CREAM)
	c.draw_set_transform(Vector2.ZERO)
	var legend := 640 + (width >> 1)
	c.text(map.get("layout", Rules.region_name(map)), legend, 120, 30, Paint.GOLD, CENTER, true, 238)
	c.text("Gale approaching" if gulls else "Seed   %d" % s.seed, legend, 160, 26, Paint.MUTED, CENTER)
	c.rule(legend - 104, 187, 208)
	var labels := [
		["Hero", Paint.CREAM], ["Relic", Paint.GOLD], ["Stone", colors.stone],
		["Ashroot" if ashlands else "Berries & nuts", colors.berries], ["Enemies" if ashlands else "Raiders", Color("ec3239")]
	]
	if Rules.bloom_time(s):
		labels.append(["Blooms  %ds" % Rules.bloom_time(s), petals])
	if tracking:
		labels.append(["Ash lizard", Paint.MINT])
	if coast:
		labels.append_array([["Planks", salvage.planks], ["Mussels", salvage.mussels]])
	if fork:
		labels.append(["Salmon soon" if soon else "Salmon run", salmon])
	if s.altar.discovered:
		labels.insert(1, ["Old Altar", Color("dd98ff")])
	if s.hearth:
		labels.insert(1, ["Hearth", Color("ff943e")])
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
		c.text(labels[i][0], legend - 57, y + 2, 29, Paint.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, 214)
	c.hint("build", "World map", 435, 675, true)
	c.hint("back", "Close map", 685, 675, true)
