extends RefCounted

const Controller = preload("res://ui/controller.gd")
const Controls = preload("res://input/controls.gd")
const Menus = preload("res://ui/menus.gd")
const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")
const Test = preload("res://tests/ui/controller_test.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	for check in [_construction, _fortifications, _stone_tower, _rune_tower, _people, _research, _industry, _windmill, _fishery, _ashlands, _salt_coast, _travel, _chapel, _tower, _deck, _hunting_hut, _campfire, _cart, _depot, _perch, _merchant, _hero_skills]:
		var issue: String = check.call()
		if issue:
			errors.append("%s: %s" % [check.get_method(), issue])
	return errors


static func _left_trigger(input: Controls, value: float) -> void:
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = value
	input.handle(trigger)


static func _hero_skills() -> String:
	for pad in [false, true]:
		var ui := Controller.new(Test.Memory.new())
		var input := Controls.new(ui)
		ui.start_fresh("warden", 42)
		var s := ui.game
		Test._tap(input, KEY_3)
		if s.hero.power or not ui.error_time:
			return "skills should require a lit hearth"
		ui.action("accept")
		ui.error_time = 0
		Test._tap(input, KEY_1)
		if s.hero.skillOne or ui.error_text != Rules.NO_FOE_IN_REACH:
			return "an empty cast should explain the miss and stay ready"
		s.enemies.append(Rules.actor("husk", {"x": s.hero.x + 46, "y": s.hero.y}, 180))
		s.hero.charge = Rules.ULTIMATE_KILLS
		if pad:
			_left_trigger(input, 1)
			_pad(input, [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y])
			if s.hero.power:
				return "LT + Y also cast the altar power"
			_left_trigger(input, 0)
			_pad(input, [JOY_BUTTON_Y])
		else:
			for key: Key in [KEY_2, KEY_1, KEY_4, KEY_3]:
				Test._tap(input, key)
		if ui.panel or s.hero.charge or not s.hero.has("ultimate") or not s.hero.power \
				or not s.hero.skillOne or not s.hero.skillTwo:
			return "all four abilities should fire without opening a menu"
		ui.open("guide")
		ui.action("council")
		if ui.tab != 3:
			return "the last guide page should show the hero's abilities"
		ui.action("map")
		if ui.tab != 0:
			return "cycle from combat back to settling"
	return ""


static func _merchant() -> String:
	var ui := Controller.new(Test.Memory.new())
	ui.start_fresh("warden", 471064, "valley", Rules.SMALL_MAP)
	var s := ui.game
	ui.action("accept")
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Fixtures.build(s, "tavern", Rules.suggested_site(s, "tavern"))
	s.stock.wood = 18
	s.stock.stone = 0
	s.visitorsResolved = 1
	s.rng = s.seed
	Rules._arrive(s)
	for tick in 900:
		Rules.step(s)
	var input := Controls.new(ui)
	Test._tap(input, KEY_V)
	if ui.panel != "visitor" or ui.rows[ui.index].action != "barter" or ui.rows.back().action:
		return "merchant must offer trade first and defer last"
	Test._tap(input, KEY_UP)
	Test._tap(input, KEY_ENTER)
	_left_trigger(input, 1)
	_pad(input, [JOY_BUTTON_Y])
	_left_trigger(input, 0)
	if ui.panel or s.hero.power:
		return "an uncharged ultimate opened a visitor or cast the altar power"
	_left_trigger(input, 1)
	_left_trigger(input, 0)
	_pad(input, [JOY_BUTTON_A])
	if ui.panel or s.stock.wood != 15 or s.stock.stone != 2 or s.visitors.size() != 1:
		return "gamepad trade changed the other guest or charged the wrong stock"
	return ""


static func _ashlands() -> String:
	var ui := Controller.new(Test.Memory.new(), 471064)
	ui.action("accept")
	var input := Controls.new(ui)
	Test._tap(input, KEY_C)
	Test._tap(input, KEY_M)
	if ui.region != "ashlands" or ui.seed != 471064 or ui.map_size != Rules.SMALL_MAP:
		return "M should switch the region and keep the seed and size"
	ui.action("build")
	if ui.region != "ashlands" or ui.map_size != Rules.SMALL_MAP:
		return "reroll lost the region or size"
	ui.seed = 471064
	Test.actions(ui, ["left", "accept", "accept"])
	var s := ui.game
	if not Rules.is_ashlands(s.map) or not s.hearth or s.hero.kind != "cantor":
		return "could not settle with the Cantor"
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.HUNTING, Rules.Tech.SMOKING]
	for option in Menus.work(s) + Menus.construction(s):
		if option.get("kind") == "fishery":
			return "offered fishing in the Ashlands"
	s.hero.x = s.wildlife.lizard0.x
	s.hero.y = s.wildlife.lizard0.y
	if Menus.nearby(s).get("target") == s.wildlife.lizard0:
		return "live game should not intercept interaction"
	var root: Dictionary = Rules.find_work(s, "ashroot")
	s.hero.x = root.x
	s.hero.y = root.y
	s.news.clear()
	ui.interact("key")
	input.poll(Controller.GATHER_HOLD)
	Test.actions(ui, ["down", "build", "accept"])
	if ui.panel or s.people[1].job != root.id or not s.people[1].has("dig"):
		return "did not send the selected settler to dig"
	if s.news:
		return "assigning a digger should not add feed entries"
	Rules.release(s, s.people[1])
	Test._tap(input, KEY_E)
	if ui.panel or s.people[0].job != root.id or s.people[0].has("dig"):
		return "ordinary gathering must preserve the plant"
	s.hero.hp = 0
	Rules.step(s)
	ui.open("lost")
	ui.action("accept")
	if ui.game.map != Rules.generate_map(471064, "ashlands", Rules.SMALL_MAP) or ui.game.hearth:
		return "retry lost the rift"
	ui.to_title()
	ui.open("select")
	return "the Valley must remain the default" if ui.region != "valley" else ""


static func _salt_coast() -> String:
	var ui := Controller.new(Test.Memory.new(), 471064)
	ui.action("accept")
	var input := Controls.new(ui)
	for expected: String in ["ashlands", "salt_coast", "frostmere", "riverlands", "valley", "ashlands", "salt_coast"]:
		Test._tap(input, KEY_M)
		if ui.region != expected or ui.seed != 471064:
			return "M should cycle all regions without changing the seed"
	Test.actions(ui, ["accept", "accept", "council"])
	var s := ui.game
	if not Rules.is_coast(s.map) or not s.hearth:
		return "could not settle the coast"
	ui.focus(ui.rows.find_custom(func(row): return row.kind == "planks"))
	ui.action("accept")
	var wreck: Dictionary = Rules.employed_at(s, s.people[0])
	if ui.panel or wreck.kind != "planks":
		return "no salvage order from Work"
	s.hero.x = wreck.x
	s.hero.y = wreck.y
	ui.action("accept")
	if s.people[0].job or not Rules.find_work(s, "planks"):
		return "could not recall a salvager at the wreck"
	s.hero.hp = 0
	Rules.step(s)
	ui.open("lost")
	ui.action("accept")
	if ui.game.map != Rules.generate_map(471064, "salt_coast") or ui.game.hearth:
		return "retry lost the coast"
	ui.to_title()
	return "missing Salt Coast save label" if ui.journeys[0].region != "Salt Coast" else ""


static func _travel() -> String:
	var memory := Test.Memory.new()
	var ui := Controller.new(memory)
	var input := Controls.new(ui)
	ui.start_fresh("warden", 42)
	ui.to_title()
	ui.start_fresh("cantor", 471064, "valley", Rules.SMALL_MAP)
	var s := ui.game
	if Rules.travel(s):
		return "travel was available away from the altar"
	_pad(input, [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_X])
	if ui.panel != "world" or ui.rows:
		return "the world preview should be read-only"
	_pad(input, [JOY_BUTTON_B, JOY_BUTTON_B, JOY_BUTTON_A])
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FISHING, Rules.Tech.BOATBUILDING]
	s.hero.x = s.altar.x
	s.hero.y = s.altar.y
	Rules.step(s)
	if Rules.sacrifice(s):
		return "could not unlock the Night Spire"
	ui.persist()
	var before := memory.saved.duplicate()
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A])
	if ui.panel != "travel" or ui.index != 0:
		return "world map must default to staying"
	_pad(input, [JOY_BUTTON_DPAD_RIGHT])
	if ui.rows[ui.index].action != "depart":
		return "right should focus the destination"
	_pad(input, [JOY_BUTTON_DPAD_LEFT])
	if ui.index != 0:
		return "left should focus staying"
	_pad(input, [JOY_BUTTON_B])
	if ui.panel != "altar" or ui.index != 0 or not is_same(ui.game, s) or memory.saved != before:
		return "back from the route changed the settlement"
	memory.writable = false
	_pad(input, [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A])
	if not ui.error_time or ui.panel != "travel" or not is_same(ui.game, s) or memory.saved != before:
		return "save failure lost the current settlement"
	memory.writable = true
	for region: String in ["frostmere", "salt_coast", "riverlands", "ashlands", "valley"]:
		if not ui.panel:
			s.hero.x = s.altar.x
			s.hero.y = s.altar.y
			Rules.step(s)
			_pad(input, [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN])
		_pad(input, [JOY_BUTTON_A])
		if ui.panel or ui.slot != 2 or memory.saved[1] != before[1] or ui.game.map.get("biome", "valley") != region:
			return "wrong destination or slot for " + region
		var saved := memory.load_game(2)
		if not saved or saved.seed != ui.game.seed or saved.seed == s.seed or saved.arrival.number != s.arrival.number + 1:
			return "crossing not persisted on " + region
		if Rules.map_size(saved.map) != Rules.SMALL_MAP:
			return "crossing changed map size on " + region
		if saved.hero.kind != "cantor" or saved.tech != s.tech or not saved.sacrificed or saved.altar.discovered:
			return "lost unlocks or revealed the altar on " + region
		if saved.hearth or saved.people.size() != 4 or saved.day != 1 or saved.stock != Rules.STARTING_STOCK or saved.elapsed:
			return "settlement leaked across maps"
		ui.load_journey(2)
		s = ui.game
	if s.seed == 471064 or s.arrival.number != 6:
		return "the next circuit reused the starting valley"
	s.tech.append(Rules.Tech.FARMING)
	ui.open("lost")
	ui.action("accept")
	if ui.game.arrival != s.arrival or ui.game.seed != s.seed or not ui.game.sacrificed or ui.game.tech != s.tech.slice(0, 3):
		return "retry did not restore the last arrival"
	return ""


static func _settle() -> Controller:
	var ui := Controller.new(Test.Memory.new())
	ui.start_fresh("warden", 42)
	ui.game.stock.wood = 24
	ui.game.stock.stone = 7
	ui.action("accept")
	return ui


static func _fortifications() -> String:
	var ui := _settle()
	var s := ui.game
	s.stock.wood = 2
	Test.actions(ui, ["build", "map"])
	if ui.rows.map(func(option): return option.kind) != Rules.WALLS + Rules.GATES + Rules.TOWERS + Rules.BRIDGES:
		return "missing fortification choices"
	ui.action("accept")
	if ui.panel != "place" or ui.cursor.kind != "wood_wall":
		return "wall selection"
	ui.move_site(s.hearth.x + 48, s.hearth.y)
	Test.actions(ui, ["accept", "down", "accept"])
	if ui.panel != "place" or s.sites.size() != 2 or s.stock.wood:
		return "could not queue consecutive wall tiles"
	Test.actions(ui, ["down", "accept"])
	if not ui.error_time or s.sites.size() != 2 or s.stock.wood:
		return "charged for an unaffordable wall"
	ui.action("back")
	if ui.panel != "build" or ui.tab != 1 or not ui.rows[0].issue:
		return "lost selection or stale cost after placing walls"
	ui.action("back")
	Fixtures.finish(s)
	s.hero.x = s.hearth.x + 33
	s.hero.y = s.hearth.y
	Test.actions(ui, ["accept", "accept"])
	if ui.panel or s.map.structures.size() != 2:
		return "dismantling should default to leaving"
	Test.actions(ui, ["accept", "down", "accept"])
	if ui.panel or s.map.structures.size() != 1 or s.stock.wood:
		return "could not open a path through the wall"
	return ""


static func _stone_tower() -> String:
	var ui := _settle()
	var s := ui.game
	s.stock.stone = 4
	Test.actions(ui, ["build", "map", "up", "up", "right", "accept", "back"])
	if ui.panel != "build" or ui.tab != 1 or ui.rows[ui.index].kind != "stone_tower":
		return "cancelling a tower should keep its Fortifications selection"
	ui.action("accept")
	ui.move_site(s.hearth.x + 48, s.hearth.y)
	ui.action("accept")
	if ui.panel or s.sites.size() != 1 or s.stock.stone:
		return "a stone tower should reserve one site for four stone"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or Rules.build(s, "wood_wall", {"x": s.hearth.x + 72, "y": s.hearth.y}):
		return "a wall should fit against the unfinished tower after reload"
	Fixtures.finish(s)
	var tower: Dictionary = s.buildings.back()
	if tower.kind != "stone_tower" or Rules.sight_radius(s, tower) != Rules.TOWER_SIGHT:
		return "the stone tower should grant Watchtower sight"
	return ""


static func _rune_tower() -> String:
	var ui := _settle()
	var s := ui.game
	s.stock.stone = 9
	s.stock.relic = 1
	var input := Controls.new(ui)
	_pad(input, [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_UP,
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_A])
	if ui.panel != "place" or ui.cursor.kind != "rune_tower":
		return "could not select the Rune Tower in Fortifications"
	_pad(input, [JOY_BUTTON_A])
	_visit_finished(ui)
	if ui.panel != "tower" or ui.rows.size() != 2 or ui.rows[0].issue != "Train at the Chapel" or ui.rows.back().action:
		return "the Rune Tower should offer Post a priest before Leave"
	var tower := ui.post
	ui.action("back")
	Fixtures.build(s, "chapel", Rules.suggested_site(s, "chapel"))
	Rules.train(s, "priest")
	Rules.train(s, "priest")
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_A])
	if ui.panel or Rules.posted_troop(s, tower, "deck") != s.people[1]:
		return "could not choose the second priest"
	for tick in 90:
		Rules.step(s)
	if Menus.priest_choices(s, s.people[1])[0].mana != 6 or Menus.priest_choices(s, s.people[0])[0].mana != 10:
		return "only the priest on deck should show a lower mana cost"
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_A])
	return "could not recall the priest" if ui.panel or s.people[1].has("post") else ""


static func _construction() -> String:
	var ui := _settle()
	var s := ui.game
	Test.actions(ui, ["build", "right", "accept", "accept"])
	if ui.panel or s.sites.size() != 1 or Rules.training_site(s, "guard"):
		return "placing a Barracks should return to play with a site"
	var site: Dictionary = s.sites.values()[0]
	var builder: Dictionary = Rules.worker(s, site)
	if "Building Barracks" not in Menus.roster(s)[s.people.find(builder)].name:
		return "builder missing in People"
	for tick in 90:
		Rules.step(s)
	s.hero.x = site.x
	s.hero.y = site.y
	ui.action("accept")
	if ui.panel or not site.has("paused") or builder.job:
		return "interact did not pause construction and free the builder"
	ui.action("accept")
	if not Rules.worker(s, site):
		return "interact did not resume construction"
	for tick in 300:
		Rules.step(s)
	ui.action("accept")
	if ui.panel != "train":
		return "finished Barracks did not offer training"
	return ""


static func _visit_finished(ui: Controller) -> void:
	Fixtures.finish(ui.game)
	var building: Dictionary = ui.game.buildings.back()
	ui.game.hero.x = building.x
	ui.game.hero.y = building.y
	ui.action("accept")


static func _research() -> String:
	var ui := _settle()
	ui.action("accept")
	if not ui.on_research_tab() or ui.tab != 0 or ui.rows.size() != Rules.Tech.NODES.size():
		return "the hearth should open Research as the first tab"
	var areas: Array[Rect2] = []
	for row in ui.rows:
		if row.tech not in Controller.ResearchMap.NODES or "{" in row.detail:
			return "missing layout or unfilled bonus in " + row.name
		var area := Controller.ResearchMap.bounds(row.tech)
		if not Rect2(Vector2.ZERO, Controller.ResearchMap.EXTENT).encloses(area):
			return "research outside the tree at " + row.name
		for other in areas:
			if area.intersects(other):
				return "overlapping research at " + row.name
		areas.append(area)
		for parent: int in Rules.Tech.NODES[row.tech].needs:
			if Controller.ResearchMap.bounds(parent).end.x >= area.position.x:
				return "parent must be to the left of " + row.name

	var reachable := [ui.index]
	var visited := 0
	while visited < reachable.size():
		for direction: String in Controller.OFFSETS:
			ui.focus(reachable[visited])
			ui.action(direction)
			if not ui.on_research_tab():
				return "direction changed the tab"
			ui.research_map.advance(1.0)
			var rect := ui.research_map.screen_rect(ui.rows[ui.index].tech)
			if not Controller.ResearchMap.VIEW.encloses(rect):
				return "camera lost focus on " + ui.rows[ui.index].name
			if ui.index not in reachable:
				reachable.append(ui.index)
		visited += 1
	if reachable.size() != ui.rows.size():
		return "unreachable research node"
	Test.actions(ui, ["council", "map", "right", "up"])
	if ui.rows[ui.index].tech != Rules.Tech.TALENT:
		return "could not move between hero upgrades"
	ui.cues.clear()
	ui.action("left")
	if ui.cues:
		return "research navigation should be silent"
	ui.action("accept")
	if ui.panel or not ui.game.hearth.has("research"):
		return "could not start research"
	for tick in Rules.Tech.NODES[0].seconds * 30:
		Rules.step(ui.game)
	Test.actions(ui, ["council", "left", "up", "accept"])
	for tick in 120:
		Rules.step(ui.game)
	Test.actions(ui, ["council", "left", "right", "accept"])
	for tick in 180:
		Rules.step(ui.game)
	Test.actions(ui, ["council", "left", "right", "accept", "accept"])
	if not ui.on_research_tab() or ui.rows[ui.index].tech != Rules.Tech.SOWING or ui.game.hearth.research.id != Rules.Tech.SOWING:
		return "lost the active branch on reopening"
	ui.action("right")
	if ui.rows[ui.index].tech != Rules.Tech.IRRIGATION:
		return "did not follow the link to irrigation"
	ui.action("left")
	if ui.rows[ui.index].tech != Rules.Tech.SOWING:
		return "did not return to the prerequisite"
	ui.action("up")
	if ui.rows[ui.index].tech != Rules.Tech.GREEN_THUMB or ui.rows[ui.index].locked:
		return "Green thumb should be beside Sowing and unlocked by Farming"
	ui.action("left")
	if ui.rows[ui.index].tech != Rules.Tech.FARMING:
		return "Green thumb should lead back to Farming"
	ui.action("map")
	return "next tab did not return to Work" if ui.tab != Menus.Tab.WORK else ""


static func _industry() -> String:
	var ui := _settle()
	var s := ui.game
	Test.actions(ui, ["council", "left", "down"])
	if ui.rows[ui.index].tech != Rules.Tech.TOOLCRAFT:
		return "missing Toolcraft root below the hero"
	Test.actions(ui, ["right", "down"])
	if ui.rows[ui.index].tech != Rules.Tech.QUARRYING or not ui.rows[ui.index].issue:
		return "missing locked quarry research"
	s.tech = [Rules.Tech.TOOLCRAFT, Rules.Tech.QUARRYING, Rules.Tech.MILLING]
	Test.actions(ui, ["back", "build", "down", "down", "left", "accept"])
	if ui.panel != "place" or ui.cursor.kind != "quarry" or Rules.site_error(s, ui.cursor):
		return "quarry suggestion"
	Test.actions(ui, ["right", "left", "accept"])
	_visit_finished(ui)
	Test.actions(ui, ["build", "build", "accept"])
	var quarry: Dictionary = s.buildings.back()
	if ui.panel or s.people[2].job != quarry.id or "32 stone" not in Menus.roster(s)[2].name:
		return "quarry worker selection or reserves"
	s.hero.x = quarry.x
	s.hero.y = quarry.y
	Test.actions(ui, ["accept", "accept", "council", "down", "down", "down", "down", "down", "accept"])
	if s.people[0].job != quarry.id or s.people[2].job:
		return "recall at quarry or reassignment from Work"
	Test.actions(ui, ["build", "down", "down", "right", "accept", "accept"])
	Fixtures.finish(s)
	var mill: Dictionary = s.buildings.back()
	s.hero.x = mill.x + Rules.TILE
	s.hero.y = mill.y
	ui.action("accept")
	if mill.kind != "mill" or ui.panel != "council" or ui.rows[ui.index].target != Rules.find_work(s, "wood", mill):
		return "mill did not offer nearby timber"
	ui = _settle()
	s = ui.game
	s.tech = [Rules.Tech.TOOLCRAFT]
	Test.actions(ui, ["build", "down", "down", "accept", "accept"])
	_visit_finished(ui)
	var hut: Dictionary = s.buildings.back()
	if hut.kind != "woodcutter_hut" or ui.panel != "council" or ui.rows[ui.index].target != Rules.find_work(s, "wood", hut):
		return "Woodcutter's Hut did not offer nearby timber"
	hut.amount = 8
	if "8 timber waiting" not in Menus.nearby(s).label:
		return "missing timber count above a full rack"
	return ""


static func _windmill() -> String:
	var ui := _settle()
	var s := ui.game
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Test.actions(ui, ["build", "accept", "accept"])
	Fixtures.finish(s)
	var plot: Dictionary = s.buildings.back()
	ui.action("build")
	var row := ui.rows.find_custom(func(option): return option.kind == "windmill")
	if row < 0:
		return "Farming did not unlock the Windmill"
	ui.action("right")
	ui.action("accept")
	if ui.panel != "place" or Rules.windmill_plots(s, ui.cursor) != [plot]:
		return "Windmill placement missed nearby wheat"
	ui.action("accept")
	_visit_finished(ui)
	if ui.panel != "farm" or ui.farm != plot:
		return "Windmill did not offer to staff the neighboring plot"
	ui.action("accept")
	var mill: Dictionary = s.buildings.back()
	if ui.panel or Rules.windmill_active(s, mill):
		return "a single farmer turned the sails"
	Test.actions(ui, ["build", "accept"])
	if ui.panel != "place" or Rules.windmill_preview(s, ui.cursor).size() != 2:
		return "Plantation placement did not suggest the opposite side"
	ui.action("accept")
	Fixtures.finish(s)
	Test.actions(ui, ["accept", "accept"])
	if ui.panel or not Rules.windmill_active(s, mill) or "+20%" not in Menus.nearby(s).label:
		return "staffing the second farm through the mill did not start the pair"
	return ""


static func _fishery() -> String:
	var ui := _settle()
	var s := ui.game
	Test.actions(ui, ["council", "left", "up", "accept"])
	for i in 120:
		Rules.step(s)
	Test.actions(ui, ["council", "left", "right", "down", "accept"])
	for i in 180:
		Rules.step(s)
	Test.actions(ui, ["build", "accept", "accept"])
	_visit_finished(ui)
	ui.action("build")
	if ui.panel != "fishery" or ui.candidate() != s.people[1] or not ui.rows[1].issue:
		return "hut placement, candidate or locked upgrade"
	var hut := ui.hut
	Test.actions(ui, ["accept", "council", "left", "right", "accept"])
	if s.people[1].job != hut.id or s.hearth.research.id != Rules.Tech.BOATBUILDING:
		return "assign or start Boatbuilding"
	for i in Rules.Tech.NODES[Rules.Tech.BOATBUILDING].seconds * 30:
		Rules.step(s)
	for i in 300:
		if not s.people[1].carrying:
			break
		Rules.step(s)
	s.hero.x = hut.x
	s.hero.y = hut.y
	Test.actions(ui, ["accept", "accept"])
	if hut.level != 2 or ui.panel != "fishery" or ui.rows.map(func(row): return row.action) != ["boat", "release", ""]:
		return "upgrade should offer a separate boat"
	Test.actions(ui, ["accept", "council", "right", "down"])
	if not hut.get("boat", false) or "Fisherman" not in ui.rows[ui.index].name:
		return "missing boat or People role"
	Test.actions(ui, ["accept", "council", "down", "down", "down", "down", "down", "accept"])
	if s.people[0].job != hut.id:
		return "could not reassign from Work"
	return ""


static func _people() -> String:
	var ui := _settle()
	var s := ui.game
	var input := Controls.new(ui)
	Test.actions(ui, ["council", "down", "down"])
	if ui.candidate() != s.people[0]:
		return "Work must start with the first idle settler"
	var key := InputEventKey.new()
	key.physical_keycode = KEY_B
	var pad := InputEventJoypadButton.new()
	pad.device = 0
	pad.button_index = JOY_BUTTON_X
	for event in [key, pad]:
		for pressed in [true, false]:
			event.pressed = pressed
			input.handle(event)
	if ui.candidate() != s.people[2] or ui.index != 2 or not ui.pad:
		return "keyboard and pad must cycle workers without changing tasks"
	var stone: Dictionary = ui.rows[ui.index].target
	ui.action("accept")
	if ui.panel or s.people[2].job != stone.id or ui.candidate():
		return "selected miner not dispatched"
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	Test.actions(ui, ["build", "accept", "accept"])
	_visit_finished(ui)
	Test.actions(ui, ["build", "build"])
	if ui.panel != "farm" or ui.candidate() != s.people[3]:
		return "farm must skip busy settlers"
	Test.actions(ui, ["accept", "accept"])
	if ui.panel != "farm" or ui.rows.map(func(row): return row.action) != ["crop", "crop", "crop", "release", ""]:
		return "a staffed plantation should offer crops before Recall and Leave"
	Test.actions(ui, ["back", "council", "right"])
	if not s.people[3].job or ui.candidate() or "Courier" not in ui.rows[3].detail:
		return "roster must show worker trade"
	Fixtures.build(s, "barracks", Rules.suggested_site(s))
	Test.actions(ui, ["back", "council", "up", "up", "up", "accept", "build", "build", "build", "accept"])
	if s.people[1].kind != "guard" or ui.panel:
		return "training must wrap and recruit the selected person"
	Test.actions(ui, ["council", "down", "build", "accept", "council", "down", "build", "accept"])
	if ui.candidate() or ui.error_text != "No idle settlers":
		return "empty roster must block assignment"
	return ""


static func _pad(input: Controls, buttons: Array) -> void:
	for button: int in buttons:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		for pressed in [true, false]:
			event.pressed = pressed
			input.handle(event)


static func _hunting_hut() -> String:
	var ui := _settle()
	var s := ui.game
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING]
	ui.action("build")
	var index := ui.rows.find_custom(func(row): return row.kind == "hunting_hut")
	if index < 0 or "deer" not in ui.rows[index].detail:
		return "missing deer hunting in the Valley"
	ui.focus(index)
	Test.actions(ui, ["accept", "accept"])
	_visit_finished(ui)
	if ui.panel != "hunting_hut" or ui.index != 0 or ui.rows.size() != 2 or ui.rows[0].issue != "Train at the Archery Range":
		return "the empty hut must show how to post an archer first"
	var hut: Dictionary = ui.post
	ui.action("back")
	Fixtures.build(s, "archery", Rules.suggested_site(s, "archery"))
	Rules.train(s, "archer")
	Rules.train(s, "archer")
	var input := Controls.new(ui)
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_A])
	if ui.panel or Rules.posted_troop(s, hut, "hunter") != s.people[1] or "Hunter" not in Menus.roster(s)[1].name:
		return "could not choose the second archer on the controller"
	Test.actions(ui, ["rally", "accept"])
	if not s.rally or Rules.troop_counts(s).free != 1 or ui.rows[0].name != "Recall Finn":
		return "the hunter should stay assigned through a rally"
	_pad(input, [JOY_BUTTON_A])
	return "recall should free the archer" if ui.panel or Rules.free_troops(s, "archer").size() != 2 else ""


static func _campfire() -> String:
	var ui := Controller.new(Test.Memory.new())
	ui.start_fresh("warden", 471064, "valley", Rules.SMALL_MAP)
	var s := ui.game
	var input := Controls.new(ui)
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A])
	if ui.panel != "place" or ui.cursor.kind != "campfire" or Rules.site_error(s, ui.cursor):
		return "could not select a campfire by gamepad"
	ui.move_site(s.hearth.x + 9 * Rules.TILE, s.hearth.y)
	for i in 5:
		_pad(input, [JOY_BUTTON_DPAD_RIGHT])
	if ui.cursor.x != s.hearth.x + 14 * Rules.TILE or Rules.site_error(s, ui.cursor):
		return "gamepad cursor could not reach the campfire limit"
	_pad(input, [JOY_BUTTON_A])
	_visit_finished(ui)
	if ui.panel != "campfire" or ui.rows.back().action or ui.rows[1].issue != "Train at the Archery Range":
		return "campfire should explain how to post an archer before Leave"
	_pad(input, [JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT])
	if ui.panel != "place" or Rules.distance(ui.cursor, s.hearth) <= Rules.BUILD_RADIUS or Rules.site_error(s, ui.cursor):
		return "gamepad cursor could not move into the new territory"
	_pad(input, [JOY_BUTTON_A])
	return "forward tower placement failed" if ui.panel or s.sites.size() != 1 else ""


static func _chapel() -> String:
	var ui := _settle()
	var s := ui.game
	Test.actions(ui, ["build", "left", "accept", "accept"])
	Fixtures.finish(s)
	Test.actions(ui, ["council", "up", "up", "up", "accept"])
	if ui.panel != "train" or ui.rows[ui.index].kind != "priest" or ui.rows[0].issue != "Build a Barracks first":
		return "Work must offer priest training with only a Chapel"
	ui.action("back")
	var chapel: Dictionary = s.buildings.back()
	s.hero.x = chapel.x
	s.hero.y = chapel.y
	var input := Controls.new(ui)
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_LEFT_SHOULDER,
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A, JOY_BUTTON_A])
	if not ui.pad or s.people[1].kind != "priest" or "Priest" not in Menus.roster(s)[1].name:
		return "the Chapel must train the selected settler as a mobile priest"
	if ui.panel != "priest" or s.people[1].autocast.heal or ui.rows[0].enabled:
		return "the pad should toggle Heal for the selected priest"
	Test.actions(ui, ["down", "accept"])
	if not ui.error_time or s.people[1].autocast.has("hymn"):
		return "selecting a locked spell should explain the upgrade"
	ui.action("back")
	if ui.panel != "council" or ui.tab != Menus.Tab.PEOPLE or ui.index != 1:
		return "Back should restore the selected priest in People"
	Test.actions(ui, ["back", "rally", "accept", "down", "accept", "accept", "down", "down", "accept"])
	if chapel.level != 2 or not s.rally or ui.panel != "priest" or not ui.rows[1].enabled or ui.rows[0].enabled:
		return "the Chapel should offer the same spell controls after upgrading"
	ui.action("back")
	if ui.panel != "train" or ui.rows[ui.index].target != s.people[1]:
		return "Back should restore the training menu"
	Test.actions(ui, ["accept", "up", "accept"])
	if ui.panel or s.rally or s.people[1].kind != "settler":
		return "the priest's spell menu must still allow returning to work"
	return ""


static func _tower() -> String:
	var ui := _settle()
	var s := ui.game
	Fixtures.build(s, "tower", Rules.suggested_site(s))
	var tower: Dictionary = s.buildings.back()
	s.hero.x = tower.x
	s.hero.y = tower.y
	Test.actions(ui, ["accept", "accept"])
	if ui.panel != "tower" or ui.error_text != "Train at the Barracks":
		return "unguarded tower must explain how to post"
	ui.action("back")
	Fixtures.build(s, "barracks", Rules.suggested_site(s))
	s.stock.stone = 2
	Rules.train(s, "guard")
	Test.actions(ui, ["accept", "up", "accept", "accept"])
	if ui.panel != "tower" or ui.index != 0 or ui.rows[0].name != "Post Nell" or Rules.posted_troop(s, tower, "guard"):
		return "tower must open on the guard and leave without posting from the last row"
	Test.actions(ui, ["accept", "rally"])
	if s.rally or "posted" not in ui.error_text or "Posted" not in Menus.roster(s)[0].name:
		return "posted guard incorrectly rallied or missing from roster"
	ui.action("accept")
	if ui.rows[-2].name != "Recall Nell" or ui.rows.back().action:
		return "tower must put guard recall after posting and before Leave"
	Test.actions(ui, ["up", "up", "accept", "rally"])
	if not s.rally or Rules.posted_troop(s, tower, "guard"):
		return "recalled guard must rejoin rally"
	return ""


static func _deck() -> String:
	var ui := _settle()
	var s := ui.game
	s.stock.wood = 35
	s.stock.stone = 15
	for kind: String in ["tower", "barracks", "archery", "chapel"]:
		Fixtures.build(s, kind, Rules.suggested_site(s, kind))
	for kind: String in ["archer", "archer", "priest", "guard"]:
		Rules.train(s, kind)
	var tower: Dictionary = s.buildings[1]
	s.hero.x = tower.x
	s.hero.y = tower.y
	Test.actions(ui, ["accept", "down", "build"])
	if ui.rows[ui.index].name != "Post Finn" or ui.rows[ui.index].value != "Archer":
		return "tower must cycle only free archers"
	Test.actions(ui, ["accept", "rally", "accept"])
	if not s.rally or ui.rows.size() != 3 or ui.rows[1].name != "Recall Finn":
		return "tower must hold the chosen archer during rally"
	Test.actions(ui, ["accept", "accept"])
	if Rules.posted_troop(s, tower, "guard") != s.people[3] or ui.rows[1].name != "Recall Finn":
		return "guard should join the archer at the same tower"
	Test.actions(ui, ["down", "accept", "accept", "down", "accept"])
	if Rules.posted_troop(s, tower, "deck") != s.people[2] or "Posted priest" not in Menus.roster(s)[2].name:
		return "tower must allow a priest after recalling the archer"
	var rows := Menus.training(s)
	if rows[0].value != "1/3" or rows[1].value != "2/3" or rows[2].value != "1/2":
		return "training counts must include posted troops"
	if Rules.posted_troop(s, tower, "guard") != s.people[3]:
		return "changing the crew recalled the guard"
	return ""


static func _cart() -> String:
	var ui := _settle()
	var s := ui.game
	s.day = Rules.Cart.LOADS.reliquary.day
	Rules.Cart.reveal(s)
	s.hero.x = s.map.carts.cart.x
	s.hero.y = s.map.carts.cart.y
	s.clock = Rules.DUSK
	Test.actions(ui, ["accept", "accept"])
	if ui.panel != "cart" or ui.error_text != "Return in daylight":
		return "cart must explain daylight requirement"
	s.clock = 0
	Test.actions(ui, ["back", "accept", "down", "accept", "accept"])
	if ui.panel != "cart" or ui.index != 0 or ui.rows[0].name != "Send Nell & Finn" or Rules.worker(s, s.map.carts.cart):
		return "cart must open on the crew and leave without dispatch from the last row"
	Test.actions(ui, ["down", "build", "up"])
	if ui.rows[0].puller != s.people[0]:
		return "cycling on Leave must have no effect"
	ui.action("build")
	if ui.rows[0].name != "Send Finn & Aster":
		return "cart must show the selected pair"
	s.news.clear()
	Test.actions(ui, ["accept", "accept", "accept"])
	if s.news:
		return "assigning a cart crew should not add feed entries"
	if s.people[1].job != "cart" or s.people[2].job != "cart" or Rules.idle(s).size() != 2 or ui.error_text != "Already staffed":
		return "cart should dispatch the chosen pair once"
	ui.action("back")
	var other: Dictionary = s.map.carts.provisions
	s.hero.x = other.x
	s.hero.y = other.y
	Test.actions(ui, ["accept", "build", "accept"])
	if ui.panel or Rules.worker(s, other) != s.people[3] or "Provision Cart" not in Menus.roster(s)[0].name:
		return "cycling workers at another cart changed the target"
	s.hero.x = s.map.carts.reliquary.x
	s.hero.y = s.map.carts.reliquary.y
	Test.actions(ui, ["accept", "build", "accept"])
	if ui.panel != "cart" or ui.rows[0].name != "Send two settlers" or ui.error_text != "Need two idle settlers":
		return "failed to explain the missing crew"
	return ""


static func _depot() -> String:
	var ui := Controller.new(Test.Memory.new())
	var input := Controls.new(ui)
	ui.start_fresh("warden", 471064, "valley", Rules.SMALL_MAP)
	var s := ui.game
	s.tech = [Rules.Tech.TOOLCRAFT, Rules.Tech.MILLING]
	s.people.resize(2)
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT])
	if not ui.on_research_tab() or ui.rows[ui.index].tech != Rules.Tech.CARTWRIGHT:
		return "Cartwright should be right of Milling"
	_pad(input, [JOY_BUTTON_A])
	s.hearth.research.remaining = Rules.STEP
	Rules.advance_research(s)
	Test._tap(input, KEY_C)
	ui.focus(ui.rows.find_custom(func(row): return row.action == "make_cart"))
	Test._tap(input, KEY_ENTER)
	if ui.panel or s.stock.cart != 1:
		return "craft a cart from Work with the keyboard"
	s.hero.x = s.hearth.x + 16 * Rules.TILE
	s.hero.y = s.hearth.y
	_pad(input, [JOY_BUTTON_X, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_A])
	if ui.panel != "place" or ui.cursor.kind != "storage" or Rules.distance(ui.cursor, s.hero):
		return "preview Storage near a remote hero"
	_pad(input, [JOY_BUTTON_DPAD_RIGHT])
	if ui.cursor.x != s.hero.x + Rules.TILE:
		return "the hearth radius blocked the directional cursor"
	_pad(input, [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_A])
	if ui.panel or s.stock.cart or Rules.idle(s) or s.sites.size() != 1:
		return "spend one cart and reserve two builders"
	Fixtures.finish(s)
	var stone := preload("res://tests/sim/depot.gd")._resource(s, 19, "stone", 2)
	s.hero.x = stone.x
	ui.open("resource", stone)
	if not ui.candidate().has("storage") or ui.rows[0].issue:
		return "allow a local order with no idle settlers"
	var first := ui.candidate()
	_pad(input, [JOY_BUTTON_X, JOY_BUTTON_A])
	if ui.panel or not Rules.worker(s, stone) or Rules.worker(s, stone) == first:
		return "cycle between posted workers"
	_pad(input, [JOY_BUTTON_A])
	if Rules.worker(s, stone) or Rules.idle(s):
		return "recall should return the worker to Storage"
	Rules.release(s, first)
	s.hero.x = s.buildings.back().x
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_A])
	if ui.panel or Rules.idle(s) or Rules.Depot.crew(s, s.buildings.back()).size() != 2:
		return "replace a missing crew member at Storage"

	var depot: Dictionary = s.buildings.back()
	first.x = stone.x
	first.y = stone.y
	Rules.assign(s, stone, first.id)
	ui.open("resource", stone)
	Test._tap(input, KEY_DOWN)
	Test._tap(input, KEY_ENTER)
	if ui.panel or Rules.worker(s, stone) or first.job != s.hearth.id or Rules.Depot.crew(s, depot).size() != 1:
		return "send just the selected gatherer home from a resource"
	ui.open("council")
	ui.select_tab(Menus.Tab.PEOPLE)
	ui.focus(ui.rows.find_custom(func(row): return is_same(row.target, first)))
	_pad(input, [JOY_BUTTON_A])
	if ui.panel or Rules.idle(s) != [first]:
		return "make a returning worker available early from People"

	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_B])
	if ui.panel or Rules.Depot.crew(s, depot).size() != 1:
		return "back out of dismissing the last worker"
	_pad(input, [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A])
	if ui.panel or Rules.idle(s).size() != 2 or Rules.Depot.crew(s, depot):
		return "send the remaining crew home from Storage"
	_pad(input, [JOY_BUTTON_A])
	if ui.rows.size() != 2 or ui.rows[0].action != "staff_storage":
		return "vacant Storage should only offer staffing and leaving"
	return ""


static func _perch() -> String:
	var ui := _settle()
	var s := ui.game
	s.stock.stone = 8
	s.stock.relic = 1
	for kind: String in Rules.TOWERS:
		if Fixtures.build(s, kind, Rules.suggested_site(s, kind)):
			return "could not build " + kind
	s.day = Rules.Cart.LOADS.reliquary.day
	ui.start(Saves.decode_run(Saves.encode_run(s)))
	s = ui.game
	var tower: Dictionary = s.buildings[2]
	s.hero.x = tower.x
	s.hero.y = tower.y
	ui.action("accept")
	if ui.panel != "tower" or ui.rows.size() != 4 or tower.level != 1:
		return "a journey without a cart should keep its old towers"
	ui.action("back")
	Rules.Cart.reveal(s)
	s.hero.x = s.map.carts.cart.x
	s.hero.y = s.map.carts.cart.y
	Test.actions(ui, ["accept", "accept"])
	s.hero.x = tower.x
	s.hero.y = tower.y
	var carrier: Dictionary = s.people[0]
	for tick in 450:
		Rules.step(s)
		if carrier.carrying:
			break
	ui.action("accept")
	if not carrier.carrying or ui.panel != "tower" or ui.rows.size() != 4:
		return "a load in transit must not unlock an upgrade"
	ui.action("back")
	for tick in 720:
		Rules.step(s)
		if not carrier.job:
			break
	var runes: Dictionary = s.buildings.back()
	s.hero.x = runes.x
	s.hero.y = runes.y
	ui.action("accept")
	if ui.panel != "tower" or ui.rows.size() != 2 or not Rules.add_perch(s, runes):
		return "a Rune Tower should never offer or accept the archer upgrade"
	ui.action("back")
	runes.level = 2
	if Saves.decode_run(Saves.encode_run(s)):
		return "loaded an archer perch on a Rune Tower"
	runes.level = 1
	s.hero.x = tower.x
	s.hero.y = tower.y
	ui.action("accept")
	if ui.panel != "tower" or ui.index != 0 or ui.rows.size() != 5 or ui.rows[-2].name != "Add second perch":
		return "delivery should add the upgrade after posting and before Leave"
	var stock: Dictionary = s.stock.duplicate()
	Test.actions(ui, ["up", "up", "accept"])
	if ui.panel or s.buildings[1].level != 1 or tower.level != 2 or s.stock != stock:
		return "upgrade should affect the selected tower once at no cost"
	ui.action("accept")
	if ui.panel != "tower" or ui.index != 0 or ui.rows.size() != 4 or s.stock != stock:
		return "double confirm should reopen without another upgrade"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or s.buildings[2].level != 2 or Rules.perch_available(s):
		return "reloading an upgraded stone tower should keep the plans spent"
	s.buildings[1].level = 2
	return "accepted a second perch on both materials" if Saves.decode_run(Saves.encode_run(s)) else ""
