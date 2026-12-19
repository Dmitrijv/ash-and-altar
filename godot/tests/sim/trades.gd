extends RefCounted

const Rules = preload("res://sim/rules.gd")
const Fixtures = preload("res://tests/fixtures.gd")
const Saves = preload("res://platform/saves.gd")


static func run() -> Array[String]:
	var errors: Array[String] = []
	for kind: String in ["wood", "berries", "stone", "relic"]:
		var issue := _haul(kind)
		if issue:
			errors.append(kind + " trade: " + issue)
	var issue := _training()
	if issue:
		errors.append("Choosing settlers: " + issue)
	return errors


static func _settle() -> Dictionary:
	var s := Rules.create_game(42, "warden")
	Rules.build(s, "fire", s.hero)
	return s


static func _haul(kind: String) -> String:
	var s := _settle()
	var index := ["wood", "berries", "stone", "relic"].find(kind)
	var p: Dictionary = s.people[index]
	var site: Dictionary = Rules.find_work(s, kind)
	var resource := "food" if kind == "berries" else kind
	var stock: Dictionary = s.stock.duplicate()
	var amount: int = site.amount
	var load_size: int = {"wood": 2, "stone": 2, "berries": 8, "relic": 1}[kind]
	if Rules.trade(p) != kind or Rules.assign(s, site, p.id):
		return "wrong specialty or failed assignment"
	if Rules.load_limit(s.people[(index + 1) % 4], kind) != Rules.RESOURCES[kind].load:
		return "wrong trade gained a larger load"
	for tick in 900:
		Rules.step(s)
		if p.carrying:
			break
	if p.carrying != resource or p.load != load_size or site.amount != amount - load_size or s.stock != stock:
		return "pickup must remove one load without crediting the hearth"
	if not Rules.release(s, p):
		return "carrier could be recalled"
	var saved := Saves.decode_run(Saves.encode_run(s))
	if not saved or saved.people[index].load != load_size:
		return "lost cargo on reload"
	p.load += 1
	if Saves.decode_run(Saves.encode_run(s)):
		return "excess cargo accepted"
	p.load -= 1
	p.hp = 0
	Rules.step(s)
	if site.amount != amount or s.stock != stock:
		return "death must restore the whole load"
	var carrier: Dictionary = saved.people[index]
	var start := Rules.distance(carrier, saved.hearth)
	Rules.step(saved)
	var speed := (start - Rules.distance(carrier, saved.hearth)) / Rules.STEP
	if not is_equal_approx(speed, 50.0 if kind == "relic" else 35.0):
		return "unexpected return speed"
	for tick in 300:
		Rules.step(saved)
		if not carrier.carrying:
			break
	stock[resource] += load_size
	if (carrier.job != null) != (amount > load_size) or carrier.load or saved.stock != stock:
		return "one trip should deliver one load and release depleted sites"
	return ""


static func _training() -> String:
	var s := _settle()
	s.stock.stone += 2
	Fixtures.build(s, "barracks", Rules.suggested_site(s))
	var site: Dictionary = Rules.find_work(s, "wood")
	if Rules.assign(s, site) or s.people[0].job != site.id:
		return "default assignment must use first idle settler"
	var stock: Dictionary = s.stock.duplicate()
	for id in [1, 999]:
		if not Rules.train(s, "guard", id) or not Rules.assign(s, Rules.find_work(s, "stone"), id):
			return "invalid candidate fell back to another settler"
	if s.stock != stock or Rules.idle(s).size() != 3:
		return "invalid candidate changed resources or work"
	var p: Dictionary = s.people[2]
	if Rules.train(s, "guard", p.id) or p.kind != "guard" or Rules.release(s, p):
		return "wrong recruit or dismissal"
	s.people.remove_at(0)
	if Rules.trade(p) != "stone" or Rules.trade_name(p) != "Miner":
		return "trade changed with roster order or military service"
	return ""
