extends RefCounted

const Rules = preload("res://sim/rules.gd")
const RUN = "ash-altar.run.v1.json"
const SETTINGS = "ash-altar.settings.v1.json"
const AUTO_FPS := -1
const FRAME_RATES := [AUTO_FPS, 30, 60, 90, 120, 144, 165, 240, 0]
const DEFAULTS = {
	"volume": 6, "hints": true, "flashes": true, "shapes": false,
	"fullscreen": false, "fps": AUTO_FPS, "showFps": false
}
const WEATHER = ["clear", "cloudy", "rain", "snow", "storm"]
const MAX_BYTES = 4 * 1024 * 1024

var directory: String


func _init(folder: String = "user://") -> void:
	directory = ProjectSettings.globalize_path(folder)


static func encode_run(run: Dictionary) -> String:
	var data := run.duplicate()
	data.erase("hearth")
	data.effects = []
	data.sounds = []
	return JSON.stringify(data, "", false, true)


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


# JSON parses every number as a float. Restore only discrete fields.
static func _fields(data: Variant, integers: Array, numbers: Array = []) -> bool:
	if not data is Dictionary:
		return false
	for key: String in integers:
		var value: Variant = data.get(key)
		if not _number(value) or value != int(value):
			return false
		data[key] = int(value)
	for key: String in numbers:
		if not _number(data.get(key)):
			return false
	return true


static func _position(item: Variant) -> bool:
	return _fields(item, [], ["x", "y"]) and item.x >= 0 and item.x < 1920 and item.y >= 0 and item.y < 1440


static func _actor(a: Variant, kinds: Array) -> bool:
	if not _position(a) or a.get("kind") not in kinds or not a.get("moving") is bool:
		return false
	if not _fields(a, ["variant", "facing"], ["attack", "hit", "cooldown", "boost", "hp", "maxHp"]):
		return false
	if a.maxHp <= 0 or a.variant < 0 or not a.has("carrying"):
		return false
	if a.kind != "settler" and a.carrying != null:
		return false
	if a.has("dest") and (not _fields(a, ["dest"]) or not a.has("path")):
		return false
	if not a.get("path", []) is Array or not a.get("stuck", false) is bool:
		return false
	for point: Variant in a.get("path", []):
		if not _position(point):
			return false
	return true


static func _landmark(s: Dictionary, site: Variant, jobs: Dictionary) -> bool:
	if not s.hearth or not _position(site):
		return false
	if Rules.center(site.x) != site.x or Rules.center(site.y) != site.y:
		return false
	var cell: int = floori(site.x / Rules.TILE) + s.map.cols * floori(site.y / Rules.TILE)
	return s.map.tiles[cell] == "grass" and not jobs.has("n" + str(cell))


static func _valley(s: Dictionary, jobs: Dictionary) -> bool:
	var valley: Variant = s.get("map")
	if not _fields(valley, ["seed", "cols", "rows"]) or valley.seed != s.seed or valley.cols != 80 or valley.rows != 60:
		return false
	if not valley.get("tiles") is Array or valley.tiles.size() != 4800 or not valley.get("nodes") is Array:
		return false
	for tile: Variant in valley.tiles:
		if tile not in ["grass", "water"]:
			return false
	for node: Variant in valley.nodes:
		if not _position(node) or not _fields(node, ["amount"]) or node.amount < 0:
			return false
		if node.get("kind") not in ["wood", "stone", "berries", "relic"]:
			return false
		var cell := floori(node.x / 24) + 80 * floori(node.y / 24)
		if node.get("id") != "n" + str(cell) or jobs.has(node.id) or valley.tiles[cell] != "grass":
			return false
		jobs[node.id] = node.kind

	s.hearth = null
	var has_hall := false
	var has_perch := false
	for i in s.buildings.size():
		var b: Variant = s.buildings[i]
		if not _position(b) or b.get("id") != "b" + str(i) or b.get("kind") not in Rules.BUILDINGS or b.kind == "altar":
			return false
		if not _fields(b, ["level"], ["boost", "cooldown"]) or b.level < 1 or b.level > 3:
			return false
		for field in ["hit", "attack", "facing"]:
			if b.has(field) and not _number(b[field]):
				return false
		if b.kind == "fire":
			if i != 0 or not _fields(b, [], ["hp", "maxHp"]) or b.maxHp <= 0:
				return false
			s.hearth = b
		elif b.kind == "farm":
			jobs[b.id] = "farm"
		elif b.kind == "tower" and b.level > 1:
			if has_perch or b.level != 2:
				return false
			has_perch = true
		elif b.kind == "hall":
			if has_hall or s.hero.kind != "cantor" or 0 not in s.tech:
				return false
			has_hall = true
	if valley.has("bell"):
		var bell: Variant = valley.bell
		if not _landmark(s, bell, jobs) or bell.get("kind") != "bell":
			return false
		if bell.get("status") not in ["available", "armed", "spent"] or Rules.distance(s.hearth, bell) <= Rules.Bell.CLEARANCE:
			return false
	if valley.has("cart"):
		var cart: Variant = valley.cart
		if s.day < 2 or not _landmark(s, cart, jobs) or cart.get("kind") != "cart" or cart.get("id") != "cart":
			return false
		if not _fields(cart, ["amount"]) or cart.amount not in [0, 1]:
			return false
		if Rules.distance(s.hearth, cart) < Rules.Cart.CLEARANCE or Rules.distance(s.altar, cart) < Rules.Cart.SEPARATION:
			return false
		if valley.has("bell") and Rules.distance(valley.bell, cart) < Rules.Cart.SEPARATION:
			return false
		# A built perch proves delivery. No carrier may still have the job.
		if not has_perch:
			jobs[cart.id] = "cart"
	if has_perch and (not valley.has("cart") or valley.cart.amount != 0):
		return false
	return s.hearth != null or (not s.buildings and not s.enemies and not s.visitor and not s.elapsed)


static func _priest(p: Dictionary, chapel: Dictionary, occupied: Array[int]) -> bool:
	if not chapel:
		return false
	if not p.has("mana") and not p.has("autocast") and not p.has("prayerSlot"):
		Rules.prepare_priest(p, chapel.level)
	if not _fields(p, [], ["mana"]) or p.mana < 0 or p.mana > Rules.UNITS.priest.mana:
		return false
	if not p.get("autocast") is Dictionary or p.autocast.size() != chapel.level:
		return false
	for i in chapel.level:
		if not p.autocast.get(Rules.CHAPEL_LEVELS[i].spell.id) is bool:
			return false
	if p.has("prayerSlot"):
		if not _fields(p, ["prayerSlot"]) or p.prayerSlot < 0 or p.prayerSlot >= chapel.level:
			return false
		if p.prayerSlot in occupied or Rules.distance(p, Rules.prayer_spot(chapel, p.prayerSlot)) > 0:
			return false
		occupied.append(p.prayerSlot)
	elif p.mana != int(p.mana):
		return false
	return true


static func _population(s: Dictionary, jobs: Dictionary) -> bool:
	var ids := {}
	var towers := {}
	var chapel := {}
	var occupied: Array[int] = []
	for b in s.buildings:
		if b.kind == "tower":
			towers[b.id] = {"guard": true, "deck": true}
		elif b.kind == "chapel":
			if chapel or b.level > Rules.CHAPEL_LEVELS.size():
				return false
			chapel = b
	for p: Variant in s.people:
		if not _actor(p, Rules.PEOPLE) or not _fields(p, ["id", "load"], ["work", "hunger"]):
			return false
		if p.kind == "priest":
			if not _priest(p, chapel, occupied):
				return false
		elif p.has("mana") or p.has("autocast") or p.has("prayerSlot"):
			return false
		if not p.get("name") is String or not p.has("job") or ids.has(p.id) or p.id < 1 or p.id >= s.nextId:
			return false
		ids[p.id] = true
		if p.has("post"):
			if p.kind not in Rules.TROOPS or not towers.has(p.post) or not towers[p.post].erase(Rules.post_slot(p.kind)):
				return false
		if p.carrying == null and p.load != 0:
			return false
		if p.job != null:
			if p.kind != "settler" or not jobs.has(p.job):
				return false
			var kind: String = jobs[p.job]
			if kind == "cart" and (s.map.cart.amount == 0) != (p.carrying == "cart"):
				return false
			if p.carrying != null:
				if kind == "farm" or p.carrying != ("food" if kind == "berries" else kind):
					return false
				if p.load < 1 or p.load > Rules.load_limit(p, kind):
					return false
			jobs.erase(p.job)
		elif p.carrying != null:
			return false
	for e: Variant in s.enemies:
		if not _actor(e, ["wolf", "husk", "wraith", "herald", "brute"]):
			return false
	if s.visitor != null:
		if not _actor(s.visitor, ["visitor"]) or not s.visitor.get("waiting", false) is bool or not s.visitor.get("met", false) is bool:
			return false
	return true


static func _restore(s: Variant) -> bool:
	if not _fields(s, ["seed", "rng", "day", "front", "nextId", "kills", "losses"],
			["elapsed", "clock", "nextWeather", "lightning", "nextVisitor", "messageTime"]):
		return false
	if s.day < 1 or s.rng < 0 or s.rng > 0xffffffff or s.front < 0 or s.get("status") not in ["playing", "won", "lost"]:
		return false
	if not s.has("visitorsResolved"):
		s.visitorsResolved = 0
	if not _fields(s, ["visitorsResolved"]) or s.visitorsResolved < 0:
		return false
	if not s.has("visitor") or not s.get("message") is String or not _fields(s.get("stock"), ["wood", "stone", "relic"], ["food"]):
		return false
	for key in ["sacrificed", "rally", "endless"]:
		if not s.get(key) is bool:
			return false
	for key in ["buildings", "people", "enemies", "waves", "tech"]:
		if not s.get(key) is Array:
			return false
	for wave: Variant in s.waves:
		if not _fields(wave, ["count"], ["time"]) or not wave.get("boss", false) is bool or wave.count < 0 or wave.count > 4 + 2 * s.day:
			return false
	for i in s.tech.size():
		var tech: Variant = s.tech[i]
		if not _number(tech) or tech != int(tech) or tech < 0 or tech > 3:
			return false
		s.tech[i] = int(s.tech[i])
	if not _actor(s.get("hero"), Rules.HEROES.keys()) or not _fields(s.hero, [], ["dash", "dodge", "power"]):
		return false
	if s.hero.dash > 0 and not _fields(s.hero, [], ["dx", "dy"]):
		return false
	if not _position(s.get("altar")) or s.altar.get("kind") != "altar" or not _fields(s.altar, ["level"], ["boost"]):
		return false
	if s.get("weather") not in WEATHER:
		return false
	if s.get("previousWeather") == null:
		s.previousWeather = s.weather
	if s.get("weatherSince") == null:
		s.weatherSince = s.elapsed
	if s.previousWeather not in WEATHER or not _number(s.weatherSince) or s.weatherSince < 0 or s.weatherSince > s.elapsed:
		return false
	s.effects = []
	s.sounds = []
	var jobs := {}
	return _valley(s, jobs) and _population(s, jobs)


static func _resume(run: Variant) -> Dictionary:
	if not _restore(run) or run.status == "lost" or run.people.is_empty():
		return {}
	if run.status == "won":
		run.status = "playing"
		run.endless = true
	return run


static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if not text.is_empty() and json.parse(text) == OK else null


static func decode_run(json: String) -> Dictionary:
	return _resume(_parse(json))


static func _settings(options: Variant) -> Dictionary:
	if not _fields(options, ["volume"]) or options.volume < 0 or options.volume > 10:
		return {}
	var result := DEFAULTS.duplicate()
	result.volume = options.volume
	if options.has("fps") and _fields(options, ["fps"]) and options.fps in FRAME_RATES:
		result.fps = options.fps
	for key in ["hints", "flashes", "shapes", "fullscreen", "showFps"]:
		if key in ["fullscreen", "showFps"] and not options.has(key):
			continue
		if not options.get(key) is bool:
			return {}
		result[key] = options[key]
	return result


static func read_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES:
		return ""
	return file.get_as_text()


static func read_transfer(path: String) -> Dictionary:
	var data: Variant = _parse(read_file(path))
	if not data is Dictionary or data.get("version") != 1:
		return {}
	var options := _settings(data.get("settings"))
	var run := _resume(data.get("run"))
	return {"settings": options, "run": run} if options and run else {}


func _read(name: String) -> String:
	var path := directory.path_join(name)
	return read_file(path if FileAccess.file_exists(path) else path + ".bak")


func load_settings() -> Dictionary:
	var settings := _settings(_parse(_read(SETTINGS)))
	return settings if settings else DEFAULTS.duplicate()


func load_game() -> Dictionary:
	return decode_run(_read(RUN))


func save_game(run: Dictionary) -> bool:
	return _write({RUN: encode_run(run)})


func save_settings(settings: Dictionary) -> bool:
	return _write({SETTINGS: JSON.stringify(settings)})


func import_save(run: Dictionary, settings: Dictionary) -> bool:
	return _write({SETTINGS: JSON.stringify(settings), RUN: encode_run(run)})


# Close and read back every temporary file before touching either live file.
func _write(files: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	for name: String in files:
		var path := directory.path_join(name) + ".tmp"
		var file := FileAccess.open(path, FileAccess.WRITE)
		if not file or not file.store_string(files[name]):
			return false
		file.close()
		var data := read_file(path)
		if data.is_empty() or data != files[name]:
			return false
		var parsed: Variant = _parse(data)
		if not (_restore(parsed) if name == RUN else not _settings(parsed).is_empty()):
			return false

	var replaced: Array[String] = []
	for name: String in files:
		var path := directory.path_join(name)
		if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, path + ".bak") != OK:
			_rollback(replaced)
			return false
		replaced.append(path)
		if DirAccess.rename_absolute(path + ".tmp", path) != OK:
			_rollback(replaced)
			return false
	for path in replaced:
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
	return true


func _rollback(replaced: Array[String]) -> void:
	for path in replaced:
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.rename_absolute(path + ".bak", path)
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
