extends "res://sim/state.gd"

const DISHES = {
	"farm": "Grain", "cabbage": "Greens", "forage": "Forage", "fishery": "Fish",
	"deer": "Venison", "seal": "Seal", "lizard": "Lizard", "crab": "Crab",
	"pheasant": "Pheasant", "hare": "Hare", "beaver": "Beaver", "puffin": "Puffin", "ram": "Mutton",
}
const EARLIER = 45
const CHANCE = 0.05
const SONG_COST = {"food": 3}
const SONG_LENGTH = 30
const EXTRA_STAY = 120
const SONGS = ["chorus", "brawl", "theft"]
const BENCH_REPAIR = 12.0
const MERCHANT_CHANCE = 1.0 / 3.0
const LOTS = {"wood": 3, "stone": 2, "food": 4}
const UNFOLD = 0.8


static func dishes(map: Dictionary) -> Array:
	var menu := ["farm", "cabbage", "forage"]
	if not is_ashlands(map):
		menu.append("fishery")
	return menu + wildlife_kinds(map)


static func find(s: Dictionary) -> Dictionary:
	for b in s.buildings:
		if b.kind == "tavern":
			return b
	return {}


static func appeal(inn: Dictionary) -> int:
	if not inn:
		return 0
	return 1 + inn.fare.size() + (2 if inn.brew == "beer" else 0)


static func serve(inn: Dictionary, source: String) -> void:
	var dish := "forage" if source in PLANTS or source == "mussels" else source
	if inn and dish in DISHES and dish not in inn.fare:
		inn.fare.append(dish)


static func will_brew(inn: Dictionary, plot: Dictionary) -> bool:
	# Honor a single harvest already ordered in a pre-crop journey.
	return inn and (inn.brew == "rye" or (plot.crop == "rye" and not inn.brew))


static func offer(stock: Dictionary) -> Dictionary:
	var most := 0.0
	var least := 1.0
	var give := ""
	var receive := ""
	for kind: String in LOTS:
		var lots: float = float(stock[kind]) / LOTS[kind]
		if lots > most:
			most = lots
			give = kind
		if lots < least:
			least = lots
			receive = kind
	if most < 2 or not receive:
		return {}
	return {"give": give, "receive": receive}


static func valid_offer(guest: Dictionary) -> bool:
	return guest.get("give") in LOTS and guest.get("receive") in LOTS and guest.give != guest.receive


static func lot(kind: String) -> String:
	return "%d %s" % [LOTS[kind], RESOURCES[kind].name.to_lower()]


static func finish_song(s: Dictionary, inn: Dictionary) -> void:
	var message: String
	inn.cooldown = 0.0
	match inn.song:
		"chorus":
			for plot in s.buildings:
				if plot.kind == "farm":
					plot.boost = 60.0
			message = "The fields ring with the chorus  ·  Double growth for 60s"
		"brawl":
			var timber := mini(s.stock.wood, 2)
			s.stock.wood -= timber
			message = "A brawl broke out. The bench held."
			if timber:
				inn.cooldown = BENCH_REPAIR
				message = "A brawl broke the bench  ·  Lost %d timber" % timber
		"theft":
			var food := mini(floori(s.stock.food), 4)
			s.stock.food -= food
			message = "The bard found the pantry bare and left."
			if food:
				message = "The bard slipped out with %d food" % food
	inn.erase("song")
	announce(s, message, "arrival", 6)
