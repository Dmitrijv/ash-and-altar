extends SceneTree

const Rules = preload("res://sim/rules.gd")
const Saves = preload("res://platform/saves.gd")


func _initialize() -> void:
	quit(1)
	var errors := run()
	for error in errors:
		printerr(error)
	if errors.is_empty():
		print("Passed plant checks.")
		quit(0)


static func run() -> Array[String]:
	var errors: Array[String] = []
	var issue := _saved_plants()
	if issue:
		errors.append(issue)
	for kind: String in ["berries", "bilberries", "hazel", "ashroot"]:
		var error := _harvest(kind)
		if error:
			errors.append(kind + " harvest: " + error)
		error = _transplant(kind)
		if error:
			errors.append(kind + " transplant: " + error)
	return errors


static func _camp(ashlands := false) -> Dictionary:
	var s := Rules.create_game(42, "warden", "ashlands" if ashlands else "valley")
	Rules.build(s, "fire", s.hero)
	return s


static func _saved_plants() -> String:
	var s := _camp()
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	s.hearth.saplings = {"bilberries": 2, "hazel": 1}
	var shrub: Dictionary = Rules.find_work(s, "bilberries")
	shrub.amount = 0
	shrub.ripeAt = 39
	var hazel: Dictionary = Rules.find_work(s, "hazel")
	Rules.assign(s, hazel)
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.hearth.saplings != {"bilberries": 2, "hazel": 1}:
		return "lost saplings on reload"
	var job: Dictionary = Rules.employed_at(saved, saved.people[0])
	if job.kind != "hazel" or job.id != hazel.id:
		return "lost gathering job on reload"
	for node: Dictionary in saved.map.nodes:
		if node.id == shrub.id and node.kind == "bilberries" and node.get("ripeAt") == 39:
			return ""
	return "lost plant or regrowth timer on reload"


static func _harvest(kind: String) -> String:
	var s := _camp(kind == "ashroot")
	var node: Variant = Rules.find_work(s, kind)
	var p: Dictionary = s.people[1]
	if not node or Rules.assign(s, node, p.id):
		return "no wild plant available before Farming"
	var food: float = s.stock.food
	for tick in 450:
		Rules.step(s)
		if p.carrying:
			break
	if node.amount or not node.has("ripeAt") or not Rules.node_present(node) or s.stock.food != food:
		return "final pick must leave a bare plant without crediting the hearth"
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]
	s.hero.x = node.x
	s.hero.y = node.y
	if not Rules.uproot(s, node) or not Rules.assign(s, node):
		return "interrupted a returning forager"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved:
		return "lost final cargo on reload"
	if kind == "berries":
		node.erase("ripeAt")
		if Saves.decode_run(Saves.encode_run(s)):
			return "accepted missing regrowth timer on final pick"
		Rules.start_growth(s, node)
	p.hp = 0
	Rules.step(s)
	if node.amount != Rules.PLANTS[kind].food or node.has("ripeAt"):
		return "dead worker left a duplicate harvest pending"
	s = saved
	p = s.people[1]
	node = Rules.employed_at(s, p)
	for tick in 360:
		Rules.step(s)
		if not p.job:
			break
	if p.job or s.stock.food != food + Rules.PLANTS[kind].food or not Rules.assign(s, node):
		return "delivery, job release or premature picking"
	if not Rules.site_error(s, node, "tower") or Rules.find_work(s, kind) == node:
		return "bare plant lost its tile or remained in Work"
	# Keep the undefended camp alive through the first night.
	s.waves.clear()
	while s.elapsed + Rules.STEP < node.ripeAt and s.status == "playing":
		Rules.step(s)
	if node.amount:
		return "ripened early"
	Rules.step(s)
	if node.amount != Rules.PLANTS[kind].food or node.has("ripeAt") or Rules.assign(s, node):
		return "second harvest unavailable"
	return ""


static func _transplant(kind: String) -> String:
	var s := _camp(kind == "ashroot")
	var node: Dictionary = Rules.find_work(s, kind)
	s.hero.x = node.x
	s.hero.y = node.y
	var rng: int = s.rng
	if not Rules.uproot(s, node) or s.rng != rng or not node.amount:
		return "uprooted without research"
	if not Rules.research(s, Rules.Tech.GREEN_THUMB):
		return "learned Green thumb without Farming"
	s.tech = [Rules.Tech.SUSTAINABLE_LIVING, Rules.Tech.FARMING]

	var failed := s.duplicate(true)
	failed.rng = 1000
	var guaranteed := failed.duplicate(true)
	var other: Dictionary = Rules.find_work(failed, kind)
	if Rules.uproot(failed, other) or Rules.node_present(other) or failed.hearth.has("saplings"):
		return "failed roll left a plant or rewarded a sapling"

	if Rules.research(guaranteed, Rules.Tech.GREEN_THUMB):
		return "Green thumb should require only Farming"
	for tick in Rules.Tech.NODES[Rules.Tech.GREEN_THUMB].seconds * 30:
		Rules.advance_research(guaranteed)
	other = Rules.find_work(guaranteed, kind)
	if Rules.uproot(guaranteed, other) or Rules.node_present(other) or guaranteed.hearth.get("saplings", {}).get(kind) != 1:
		return "Green thumb did not recover exactly one sapling"
	if guaranteed.rng != 1000 or not Rules.uproot(guaranteed, other):
		return "Green thumb rolled for a sapling or allowed a second uproot"

	node.amount = 0
	node.ripeAt = Rules.PLANTS[kind].seconds
	if Rules.uproot(s, node) or Rules.node_present(node) or s.hearth.saplings.get(kind) != 1:
		return "could not uproot a bare plant"
	rng = s.rng
	if not Rules.uproot(s, node) or s.rng != rng:
		return "same plant rolled twice"
	if Rules.node_present(node) or Rules.site_error(s, node, "tower"):
		return "uprooting did not release the tile"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s or not Rules.plant(s, kind, s.hearth) or s.hearth.saplings[kind] != 1:
		return "lost sapling on reload or invalid site"
	var site := Rules.suggested_site(s, kind)
	if Rules.plant(s, kind, site) or not Rules.plant(s, kind, node) or s.hearth.saplings[kind]:
		return "sapling was not spent exactly once"
	s = Saves.decode_run(Saves.encode_run(s))
	if not s:
		return "planted save rejected"
	var planted: Dictionary = s.map.nodes.back()
	if planted.kind != kind or planted.amount or planted.ripeAt != Rules.PLANTS[kind].seconds or Rules.distance(planted, site):
		return "planted species, location or growth lost"
	var restored := s.duplicate(true)
	restored.elapsed = planted.ripeAt - Rules.STEP
	Rules.step(restored)
	if Rules.find_work(restored, "forage") != restored.map.nodes.back():
		return "replanted crop missing from Work"
	planted.ripeAt = -1
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted invalid growth timer"
	s.hearth.saplings[kind] = -1
	planted.ripeAt = 30
	if Saves.decode_run(Saves.encode_run(s)):
		return "accepted negative sapling count"
	return ""
