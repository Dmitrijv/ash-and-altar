extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Menus = preload("res://ui/menus.gd")
const ResearchMap = preload("res://ui/research_map.gd")
const Saves = preload("res://platform/saves.gd")
const World = preload("res://world/world.gd")
const VISIBLE_JOURNEYS := 7
const RALLY_HOLD := 0.35
const GATHER_HOLD := 0.35
const ZOOM_DURATION := 0.24
const SKILL_ACTIONS = ["skill_one", "skill_two", "power", "ultimate"]
const OFFSETS = {"left": Vector2i.LEFT, "right": Vector2i.RIGHT, "up": Vector2i.UP, "down": Vector2i.DOWN}

var platform: Object
var initial_seed: Variant
var seed: int
var region := "valley"
var map_size := Rules.LARGE_MAP
var game: Dictionary = {}
var slot := 1
var journeys: Array[Dictionary]
var first_journey := 0
var delete_index := 0
var options: Dictionary
var first_windowed := true
var exiting := false

var panel: String
var console_enabled := OS.is_debug_build() or "--dev-console" in OS.get_cmdline_user_args()
var command := ""
var free_build := false
var rows: Array
var index := 0
var tab := 0
var cursor: Dictionary = {}
var storage_plan: Rules.SitePlan
var post: Dictionary = {}
var barrier: Dictionary = {}
var hut: Dictionary = {}
var farm: Dictionary = {}
var quarry: Dictionary = {}
var cart: Dictionary = {}
var depot: Dictionary = {}
var plant: Dictionary = {}
var resource: Dictionary = {}
var priest: Dictionary = {}
var priest_origin: Dictionary = {}
var guests: Array = []
var candidate_id := 0
var targets: Array = []
var pointer_pos := Vector2.INF
var research_map := ResearchMap.new()
var context: Dictionary = {}
var camera := Vector2.ZERO
var hand := Vector2.ZERO
var _zoom_from := 1.0
var _zoom_elapsed := ZOOM_DURATION
var _site_pointer := Vector2.ZERO
var _site_anchor := Vector2.ZERO
var move := {"x": 0.0, "y": 0.0}
var aim_stick := Vector2.ZERO
var attack_source := ""
var released_aim := Vector2.INF
var rally_source := ""
var rally_time := 0.0
var gather_source := ""
var gather_time := 0.0
var gather_target: Dictionary = {}
var pad := false
var speed := 1
var error_time := 0.0
var error_text := ""
var cues: Array[String] = []
var journey_loader: Callable = enter_journey


func _init(storage: Object, fixed_seed: Variant = null) -> void:
	platform = storage
	initial_seed = fixed_seed
	options = platform.load_settings()
	_set_fullscreen(options.fullscreen)
	_apply_frame_rate()
	journeys = platform.list_games()
	open("title")


func world_state(elapsed: float) -> Dictionary:
	context = Menus.nearby(game) if game and panel.is_empty() else {}
	var state := {
		"panel": panel, "cursor": cursor, "free_build": free_build,
		"context": context, "time": elapsed, "hero": game.hero,
	}
	if storage_plan:
		state.storage_plan = storage_plan
	if not panel and game.hearth:
		if attack_source == "mouse":
			state.aim_pointer = pointer_pos / world_scale()
		elif attack_source or (pad and aim_stick):
			state.aim = attack_direction()
	return state


func world_scale() -> float:
	var target: float = options.zoom / 100.0
	if _zoom_elapsed >= ZOOM_DURATION:
		return target
	return lerpf(_zoom_from, target, smoothstep(0.0, ZOOM_DURATION, _zoom_elapsed))


func advance_zoom(dt: float) -> void:
	if _zoom_elapsed >= ZOOM_DURATION or dt <= 0.0:
		return
	_zoom_elapsed += dt
	if panel != "place" or not cursor.has("mouse_camera"):
		return

	# Keep the world point under the wheel fixed until the map edge intervenes.
	var scale := world_scale()
	cursor.mouse_camera = _site_anchor - _site_pointer / scale
	var view := {"panel": panel, "cursor": cursor}
	camera = World.camera(game, view, Vector2(1280, 720) / scale)
	if camera != cursor.mouse_camera:
		point(_site_pointer)


func change_zoom(delta: int, pointer := Vector2.INF) -> void:
	var levels := Saves.ZOOM_LEVELS
	var next := levels.find(options.zoom) + delta
	if panel == "settings":
		next = posmod(next, levels.size())
	elif next < 0 or next >= levels.size():
		return

	_zoom_from = world_scale()
	_zoom_elapsed = 0.0 if game else ZOOM_DURATION
	options.zoom = levels[next]
	if panel == "place":
		if pointer.is_finite():
			point(pointer)
		else:
			cursor.erase("mouse_camera")
	settings_changed()


func open(destination: String, target: Dictionary = {}) -> void:
	if destination == "visitor":
		guests = Rules.waiting(game)
		if not guests:
			return
	else:
		guests.clear()
	clear_attack()
	clear_rally_press()
	clear_gather_press()
	panel = destination
	if panel != "place":
		storage_plan = null
	if panel not in ["build", "place"]:
		free_build = false
	targets.clear()
	context = {}
	if panel != "place":
		tab = 0
	if panel == "visitor" and target:
		tab = guests.find(target)
	elif panel == "council":
		tab = Menus.Tab.RESEARCH if target.get("kind") == "fire" else Menus.Tab.WORK
	candidate_id = 0
	farm = target if panel == "farm" else {}
	depot = target if panel == "storage" else {}
	post = target if panel in Rules.POST_SLOTS else {}
	barrier = target if panel == "barrier" else {}
	if panel != "fishery":
		hut = {}
	if panel != "quarry":
		quarry = {}
	if panel != "cart":
		cart = {}
	plant = target if panel == "plant" else {}
	resource = target if panel == "resource" else {}
	if panel != "priest":
		priest = {}
	error_time = 0
	if panel == "title":
		first_journey = 0
	if panel == "select":
		seed = initial_seed if initial_seed != null else randi_range(100000, 999999)
		region = "valley"
		map_size = Rules.LARGE_MAP
	if panel in ["pause", "won", "lost"]:
		persist()
	_reset_selection()


func _reset_selection() -> void:
	index = 0
	rows = Menus.menu(self)
	if on_research_tab():
		var last: int = game.tech.back() if game.tech else Rules.Tech.ORIGIN
		var active: int = game.hearth.get("research", {}).get("id", last)
		index = rows.find_custom(func(row): return row.tech == active)
		research_map.follow(active, true)


func autosave_ready() -> bool:
	if platform.autosaving():
		return false
	if not platform.finish_autosave():
		error("Could not save your journey to disk.")
	return true


func persist(background := false) -> bool:
	if not game or platform.save_game(game, background, slot):
		return true
	error("Could not save your journey to disk.")
	return false


func pause() -> void:
	if game:
		if panel.is_empty():
			open("pause")
		else:
			persist()


func quit() -> void:
	to_title(true)


func to_title(exit_app: bool = false) -> void:
	exiting = exit_app
	if not persist() and game.status == "playing":
		open("discard")
	else:
		leave()


func leave() -> void:
	if exiting:
		platform.quit()
	else:
		game = {}
		journeys = platform.list_games()
		open("title")


func next_region() -> String:
	var regions := Rules.REGIONS.keys()
	return regions[(regions.find(region) + 1) % regions.size()]


func start_fresh(kind: String, world_seed: int, biome := "valley", size := Rules.LARGE_MAP) -> void:
	slot = platform.new_slot()
	start(Rules.create_game(world_seed, kind, biome, size))


func start(run: Dictionary) -> void:
	_enter_map(run)
	persist()


func _enter_map(run: Dictionary) -> void:
	game = run
	_zoom_elapsed = ZOOM_DURATION
	speed = 1
	open("")
	cues.append("settle")


func travel() -> void:
	var next := Rules.travel(game)
	if not next:
		error("Approach the Old Altar")
		return
	# Keep the settlement playable if the new map cannot replace this save.
	if not platform.save_game(next, false, slot):
		error("Could not save your journey. You stayed here.")
		return
	_enter_map(next)


func load_journey(selected: int) -> void:
	var run: Dictionary = platform.load_game(selected)
	if not run:
		error("Could not load this journey.")
		return
	slot = selected
	start(run)


func delete_journey() -> void:
	if not platform.delete_game(journeys[delete_index].slot):
		error("Could not delete this journey.")
		return
	journeys.remove_at(delete_index)
	back()


func focus(next: int) -> void:
	if next != index:
		index = next
		if panel == "journeys":
			first_journey = clampi(first_journey, index - VISIBLE_JOURNEYS + 1, index)
		error_time = 0
		if not on_research_tab():
			cues.append("move")


func candidate() -> Dictionary:
	if rows and rows[index].action == "teach":
		return rows[index].pupil
	if not rows or rows[index].action not in ["assign", "recruit"]:
		return {}
	var available := candidates()
	for p in available:
		if p.id == candidate_id:
			return p
	return available.front() if available else {}


func candidates() -> Array:
	if rows[index].action == "assign":
		return Rules.candidates(game, rows[index].target)
	return Rules.idle(game)


func cycle_candidate() -> void:
	if panel == "visitor" and guests[tab].has("brotherId"):
		focus(rows.find_custom(func(row): return row.action == "teach"))
	if panel == "cart" and rows[index].action == "dispatch" and not rows[index].issue:
		var count := Rules.idle(game).size()
		tab = (tab + 1) % (count * (count - 1))
		rows = Menus.menu(self)
		cues.append("move")
		return
	if post and rows[index].get("troops", []).size() > 1:
		var row: Dictionary = rows[index]
		var next: int = (row.troops.find(row.target) + 1) % row.troops.size()
		row.target = row.troops[next]
		row.name = "Post " + row.target.name
		cues.append("move")
		return
	var current := candidate()
	if not current:
		return
	var available := candidates()
	if available.size() > 1:
		var next := (available.find(current) + 1) % available.size()
		candidate_id = available[next].id
		if rows[index].action == "teach":
			rows = Menus.menu(self)
		error_time = 0
		cues.append("move")


func error(message: String) -> void:
	error_time = 2.4
	error_text = message
	cues.append("error")


func resolve(issue: String) -> void:
	if issue:
		error(issue)
	else:
		open("")


func settings_changed() -> void:
	if platform.save_settings(options):
		cues.append("move")
	else:
		error("Could not save settings to disk.")
	if panel == "settings":
		rows = Menus.menu(self)


func adjust(delta: int) -> void:
	match index:
		0: options.volume = clampi(options.volume + delta, 0, 10)
		1: options.hints = not options.hints
		2: options.flashes = not options.flashes
		3: options.shapes = not options.shapes
		5:
			change_zoom(delta)
			return
		6:
			var next := Saves.FRAME_RATES.find(options.fps) + delta
			options.fps = Saves.FRAME_RATES[posmod(next, Saves.FRAME_RATES.size())]
			_apply_frame_rate()
		7: options.showFps = not options.showFps
		8: options.showNetFood = not options.showNetFood
		_: return
	settings_changed()


func _apply_frame_rate() -> void:
	var auto: bool = options.fps == Saves.AUTO_FPS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if auto else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if auto else options.fps


func frame_rate_label() -> String:
	if options.fps == Saves.AUTO_FPS:
		var hz := roundi(DisplayServer.screen_get_refresh_rate())
		return "Auto · %d Hz" % hz if hz > 0 else "Auto · VSync"
	return "%d FPS" % options.fps if options.fps else "Uncapped"


func _set_fullscreen(enabled: bool) -> bool:
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)
	if DisplayServer.window_get_mode() != mode:
		return false
	# After a fullscreen boot Windows counts the frame in the initial 1280 × 720.
	if not enabled and first_windowed:
		DisplayServer.window_set_size(Vector2i(1280, 720))
		first_windowed = false
	return true


func fullscreen() -> void:
	if not _set_fullscreen(not options.fullscreen):
		error("Could not switch display mode.")
		return
	options.fullscreen = not options.fullscreen
	_apply_frame_rate()
	settings_changed()


func _within_site_limits(site: Dictionary) -> bool:
	if site.x < 0 or site.y < 0 or site.x >= game.map.cols * Rules.TILE or site.y >= game.map.rows * Rules.TILE:
		return false
	return cursor.kind in ["quarry", "storage"] or Rules.in_build_range(game.buildings, site, cursor.kind, Rules.TILE)


func move_site(x: float, y: float) -> void:
	var site := {"x": x, "y": y}
	if not _within_site_limits(site):
		if _within_site_limits(cursor):
			return
		# The mouse can preview tiles beyond the directional cursor's reach.
		site = Rules.suggested_site(game, cursor.kind)
	site.kind = cursor.kind
	cursor = site
	error_time = 0


func point(position: Vector2) -> void:
	_site_pointer = position
	_site_anchor = camera + position / world_scale()
	var x := Rules.center(_site_anchor.x)
	var y := Rules.center(_site_anchor.y)
	if cursor.get("x") != x or cursor.get("y") != y:
		cursor.erase("queued")
	cursor.x = x
	cursor.y = y
	cursor.mouse_camera = camera
	error_time = 0


func return_to_build() -> void:
	var build_tab := tab
	open("build")
	if build_tab == 1:
		tab = build_tab
		rows = Menus.menu(self)
	index = maxi(0, rows.find_custom(func(row): return row.kind == cursor.kind))


func back() -> void:
	cues.append("back")
	match panel:
		"place": return_to_build()
		"world": open("map")
		"travel": open("altar")
		"evacuation": open("beacon")
		"delete":
			open("journeys")
			index = mini(delete_index, maxi(0, journeys.size() - 1))
			first_journey = mini(first_journey, maxi(0, journeys.size() - VISIBLE_JOURNEYS))
		"journeys":
			open("title")
			index = rows.find_custom(func(row): return row.action == "journeys")
		"priest":
			open(priest_origin.panel)
			tab = priest_origin.tab
			index = priest_origin.index
			candidate_id = priest_origin.candidate
			rows = Menus.menu(self)
		"settings", "guide": open("pause" if game else "title")
		"lost", "won", "title": return
		_: open("" if game else "title")


func open_training(building: String) -> void:
	open("train")
	index = Rules.TROOPS.find_custom(func(kind): return Rules.UNITS[kind].building == building)


func interact(source := "") -> void:
	if gather_source:
		return
	var nearby := Menus.nearby(game)
	if not nearby:
		open("council")
		return
	if is_same(nearby.get("target"), game.altar):
		open("altar")
		return
	if not game.hearth:
		var pos := {"x": Rules.center(game.hero.x), "y": Rules.center(game.hero.y)}
		var issue := Rules.build(game, "fire", pos)
		if issue:
			error(issue)
			return
		# Make room for the hearth within its verified dry footprint.
		game.hero.x = pos.x - 18
		game.hero.y = pos.y + 16
		game.hero.dash = 0
		return
	var target: Dictionary = nearby.target
	if nearby.get("gather", false):
		if source:
			gather_source = source
			gather_target = target
		else:
			_toggle_gather(target)
		return
	if target.has("remaining"):
		if target.has("paused"):
			resolve(Rules.resume_site(game, target))
		elif Rules.worker(game, target):
			resolve(Rules.release(game, Rules.worker(game, target)))
		else:
			open("council")
			tab = Menus.Tab.PEOPLE
			_reset_selection()
		return
	if target.kind in Rules.FORTIFICATIONS:
		open("barrier", target)
		return
	if target.kind in Rules.TOWERS:
		open("tower", target)
		return
	match target.kind:
		"lighthouse": open("beacon")
		"visitor": open("visitor", target)
		"tavern": open("tavern")
		"farm": open("farm", target)
		"storage": open("storage", target)
		"cart":
			cart = target
			open("cart")
		"hunting_hut", "campfire": open(target.kind, target)
		"fishery":
			hut = target
			open("fishery")
		"quarry":
			quarry = target
			open("quarry")
		"windmill":
			var pairs := Rules.windmill_pairs(game, target, false)
			for i in range(0, pairs.size(), 2):
				var first: bool = Rules.worker(game, pairs[i]) != null
				var second: bool = Rules.worker(game, pairs[i + 1]) != null
				if first != second:
					open("farm", pairs[i + 1] if first else pairs[i])
					return
			for plot in pairs + Rules.windmill_plots(game, target):
				if not Rules.worker(game, plot):
					open("farm", plot)
					return
			open("council")
		"mill", "woodcutter_hut":
			open("council")
			index = rows.find_custom(func(row): return row.kind == "wood")
			rows[index].target = Rules.find_work(game, "wood", target)
		"barracks", "archery", "chapel": open_training(target.kind)
		_: open("council", target)


func _toggle_gather(target: Dictionary) -> void:
	var person: Variant = Rules.worker(game, target)
	resolve(Rules.release(game, person) if person else Rules.assign(game, target))


func clear_gather_press() -> void:
	gather_source = ""
	gather_time = 0.0
	gather_target = {}


func advance_gather(dt: float) -> void:
	if not gather_source:
		return
	gather_time += dt
	if gather_time >= GATHER_HOLD:
		finish_gather(gather_source, true)


func finish_gather(source: String, menu := false) -> void:
	if source != gather_source:
		return
	var target := gather_target
	clear_gather_press()
	if not is_same(target, Menus.nearby(game).get("target")):
		return
	if menu:
		open("plant" if target.kind in Rules.PLANTS else "resource", target)
	else:
		_toggle_gather(target)


func begin_rally(source: String) -> void:
	if panel or rally_source:
		return
	if not game.hearth or not Rules.troop_counts(game).total:
		play("rally")
		return
	rally_source = source


func attack_direction() -> Vector2:
	if attack_source == "mouse":
		return pointer_pos / world_scale() - hand
	if pad and aim_stick:
		return aim_stick
	return Vector2(move.x, move.y)


func begin_attack(source: String) -> void:
	if not panel and game and game.hearth and not attack_source:
		attack_source = source


func release_attack(source: String) -> void:
	if attack_source != source:
		return
	# Save short taps between ticks, including a press just before recovery ends.
	if game.hero.cooldown <= 0.15 and not game.hero.dash:
		released_aim = attack_direction()
	attack_source = ""


func clear_attack() -> void:
	attack_source = ""
	released_aim = Vector2.INF
	if game:
		game.hero.erase("drawTime")


func step_input() -> Dictionary:
	if released_aim.is_finite() and game.hero.cooldown <= Rules.STEP + 0.00001:
		var aim := released_aim
		released_aim = Vector2.INF
		return move.merged({"attack": "release", "aim": aim})
	if attack_source:
		return move.merged({"attack": "hold", "aim": attack_direction()})
	return move


func advance_rally(dt: float) -> void:
	if not rally_source:
		return
	rally_time += dt
	if rally_time < RALLY_HOLD:
		return
	clear_rally_press()
	if not Rules.troop_counts(game).total:
		return
	game.rallyAll = not game.rallyAll
	cues.append("rally" if game.rallyAll else "back")


func clear_rally_press() -> void:
	rally_source = ""
	rally_time = 0.0


func release_rally(source: String) -> void:
	if source != rally_source:
		return
	clear_rally_press()
	play("rally")


func play(name: String) -> void:
	if name == "pause" or (name == "back" and not pad):
		pause()
	elif name in ["dodge", "back"]:
		if not game.hero.dodge:
			clear_attack()
		Rules.dodge(game, move)
	elif name == "map":
		open("map")
	elif name == "accept":
		interact()
	elif not game.hearth:
		error("Light the hearth first")
	elif name == "rally":
		var issue := Rules.toggle_rally(game)
		if issue:
			error(issue)
	elif name == "speed":
		speed = 2 if speed == 1 else 1
	elif name in ["build", "council", "visitor"]:
		open(name)
	elif name in SKILL_ACTIONS:
		var aim := {"x": aim_stick.x, "y": aim_stick.y} if pad and aim_stick else move
		var issue := Rules.use_skill(game, SKILL_ACTIONS.find(name), aim)
		if issue == Rules.NO_FOE_IN_REACH and error_time <= 0:
			error(issue)


func place(name: String, direction: Vector2i) -> void:
	if direction:
		move_site(cursor.x + direction.x * Rules.TILE, cursor.y + direction.y * Rules.TILE)
	elif name == "accept":
		var issue := Rules.build(game, cursor.kind, cursor, free_build)
		if issue:
			error(issue)
		elif cursor.kind in Rules.FORTIFICATIONS:
			cursor.queued = true
			cues.append("confirm")
			error_time = 0
		elif free_build:
			return_to_build()
		else:
			open("")


func on_research_tab() -> bool:
	return panel == "council" and tab == Menus.Tab.RESEARCH


func select_tab(next: int) -> void:
	tab = next
	candidate_id = 0
	targets.clear()
	error_time = 0
	_reset_selection()
	cues.append("move")


func console_name() -> String:
	return command.strip_edges().get_slice(" ", 0).to_lower()


func console_size() -> String:
	var parts := command.strip_edges().split(" ", false, 1)
	if parts.size() > 1:
		return parts[1].strip_edges().to_upper()
	return "" if console_name() == "migrants" else "S"


func console_action(name: String) -> void:
	var key := console_name()
	if name in ["dev_console", "back", "pause"]:
		open("")
	elif name == "build":
		var commands := Menus.CONSOLE_COMMANDS.keys()
		command = commands[(commands.find(key) + 1) % commands.size()]
		error_time = 0
	elif name in ["council", "map"] and key in ["raid", "wave", "migrants"]:
		var sizes := Rules.CONSOLE_MIGRANTS.keys() if key == "migrants" else Rules.CONSOLE_RAIDS.keys()
		var delta := 1 if name == "map" else -1
		var size: String = sizes[posmod(sizes.find(console_size()) + delta, sizes.size())]
		command = key + " " + size if size else key
		error_time = 0
	elif name == "accept":
		if key == "migrants":
			resolve(Rules.trigger_migrants(game, console_size()))
			return
		if key in ["raid", "wave"]:
			resolve(Rules.trigger_raid(game, key == "wave", console_size()))
			return
		match command.strip_edges().to_lower():
			"hunter": resolve(Rules.trigger_hunter(game))
			"build":
				if not game.hearth:
					error("Light the hearth first")
					return
				Rules.unlock_all_research(game)
				free_build = true
				open("build")
			_: error("Unknown command")


func action(name: String, pointer := Vector2.INF) -> void:
	if name in ["zoom_in", "zoom_out"]:
		if game and panel in ["", "place"]:
			change_zoom(1 if name == "zoom_in" else -1, pointer)
		return
	if panel == "console":
		console_action(name)
		return
	if name == "dev_console":
		if console_enabled and not panel and game:
			command = "raid" if pad else ""
			open("console")
		return
	if name == "full":
		fullscreen()
		return
	if panel.is_empty():
		play(name)
		return
	if name == "back" or (name == "pause" and panel == "pause"):
		back()
		return
	var direction: Vector2i = OFFSETS.get(name, Vector2i.ZERO)
	var delta := direction.x + direction.y
	if panel == "place":
		place(name, direction)
	elif panel == "map" and name == "build":
		open("world")
	elif panel in ["map", "world"] and name in ["map", "accept"]:
		back()
	elif panel == "guide" and name == "accept":
		back()
	elif panel == "journeys" and name == "build" and rows:
		delete_index = index
		open("delete")
	elif panel == "select" and name == "build":
		seed = randi_range(100000, 999999)
		cues.append("move")
	elif panel == "select" and name == "council":
		map_size = Rules.SMALL_MAP if map_size == Rules.LARGE_MAP else Rules.LARGE_MAP
		cues.append("move")
	elif panel == "select" and name == "map":
		region = next_region()
		cues.append("move")
	elif panel == "visitor" and guests.size() > 1 and (name == "build" or direction.x):
		tab = posmod(tab + (-1 if name == "left" else 1), guests.size())
		index = 0
		error_time = 0
		targets.clear()
		rows = Menus.menu(self)
		cues.append("move")
	elif name == "build":
		cycle_candidate()
	elif on_research_tab() and direction:
		focus(ResearchMap.neighbor(rows, index, direction))
		research_map.follow(rows[index].tech)
	elif panel == "build" and direction:
		focus(Menus.build_neighbor(rows, index, direction))
	elif panel in ["council", "guide", "build"] and (direction.x or name in ["council", "map"]):
		if not delta:
			delta = 1 if name == "map" else -1
		select_tab(posmod(tab + delta, Menus.tabs(panel, game).size()))
	elif panel == "settings" and direction.x:
		adjust(delta)
	elif delta and rows:
		focus(posmod(index + delta, rows.size()))
	elif name == "accept" and rows:
		choose(rows[index], pointer)


func enter_journey(row: Dictionary) -> void:
	match row.action:
		"load": load_journey(row.slot)
		"begin": start_fresh(row.kind, seed, region, map_size)
		"retry": start(Rules.retry(game))
		"depart": travel()


func choose(row: Dictionary, pointer: Vector2) -> void:
	if row.issue:
		error(row.issue)
		return
	if row.action in ["load", "begin", "retry", "depart"]:
		journey_loader.call(row)
		return

	var ui_count := cues.size()
	var game_count: int = game.sounds.size() if game else 0
	match row.action:
		"delete": delete_journey()
		"endless":
			game.endless = true
			game.status = "playing"
			open("")
		"title": to_title()
		"quit": quit()
		"discard": leave()
		"back": back()
		"volume":
			options.volume = (int(options.volume) + 1) % 11
			settings_changed()
		"adjust": adjust(1)
		"fullscreen": fullscreen()
		"place":
			cursor = {}
			if row.kind == "storage":
				storage_plan = Rules.site_plan(game, row.kind)
			if pointer == Vector2.INF or row.kind == "quarry":
				cursor = Rules.suggested_site(game, row.kind, storage_plan)
			else:
				point(pointer)
			cursor.kind = row.kind
			open("place")
		"assign": resolve(Rules.assign(game, row.target, candidate().get("id", 0), row.get("dig", false)))
		"make_cart": resolve(Rules.make_cart(game))
		"staff_storage": resolve(Rules.Depot.staff(game, depot))
		"send_storage": resolve(Rules.send_storage(game, depot))
		"dismiss_storage": resolve(Rules.Depot.dismiss(game, row.target, row.person))
		"dismantle":
			Rules.remove_barrier(game, barrier)
			open("")
		"dispatch": resolve(Rules.Cart.dispatch(game, cart, row.puller.id, row.pusher.id))
		"uproot": resolve(Rules.uproot(game, plant))
		"release": resolve(Rules.release(game, row.target))
		"repair": resolve(Rules.repair(game))
		"research": resolve(Rules.research(game, row.tech))
		"train": open_training(row.kind)
		"recruit": resolve(Rules.train(game, row.kind, candidate_id))
		"upgrade_chapel": resolve(Rules.upgrade_chapel(game))
		"upgrade_hut", "boat":
			var issue := Rules.improve_hut(game, hut, row.action == "boat")
			if issue:
				error(issue)
			elif row.action == "upgrade_hut":
				rows = Menus.menu(self)
			else:
				open("")
		"spells":
			priest = row.target
			priest_origin = {"panel": panel, "tab": tab, "index": index, "candidate": candidate_id}
			open("priest")
		"toggle_spell":
			var issue := Rules.toggle_autocast(game, priest, row.spell)
			if issue:
				error(issue)
			else:
				rows = Menus.menu(self)
		"post": resolve(Rules.post_troop(game, post, row.target))
		"recall": resolve(Rules.recall_troop(game, post, row.slot))
		"perch": resolve(Rules.add_perch(game, post))
		"toggle_welcome":
			game.autoWelcome = not game.autoWelcome
			rows = Menus.menu(self)
		"welcome", "refuse": resolve(Rules.welcome(game, guests[tab], row.action == "welcome"))
		"enlist": resolve(Rules.enlist(game, guests[tab]))
		"take_both", "teach", "release_debt":
			resolve(Rules.settle_watch(game, row.visitor, row.action, row.get("pupil", {})))
		"crop":
			var issue := Rules.select_crop(game, farm, row.crop)
			if issue:
				error(issue)
			elif Rules.worker(game, farm):
				open("")
			else:
				_reset_selection()
		"song": resolve(Rules.hire_bard(game, guests[tab]))
		"barter": resolve(Rules.barter(game, guests[tab]))
		"sacrifice": resolve(Rules.sacrifice(game))
		"beacon_order": resolve(Rules.beacon_order(game, row.order))
		_: open(row.action)

	if cues.size() == ui_count and (not game or game.sounds.size() == game_count):
		cues.append("confirm")
