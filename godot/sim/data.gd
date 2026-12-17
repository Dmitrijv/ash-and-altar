extends RefCounted

const Tech = preload("res://sim/research.gd")

const STEP = 1.0 / 30.0
const TILE = 24
const DUSK = 390
const CYCLE = 480
const FIRST_VISITOR = 120
const FIRST_RAIN = 240
const QUIET_TIME = 60
const DUSK_WARNING = 30
const RAID_WARNING = 10
const HERALD_NIGHT = 3
const RAID_SIZES = [4, 6, 7, 6, 9, 8, 10, 8, 11, 12, 12, 14, 12, 16, 20]
const NIGHTS = 15
const HEARTH_UPGRADES = [4, 9]
const WEATHER_DURATION = Vector2i(480, 720)
const THUNDER_INTERVAL = 30
const RAIN_GROWTH = 1.15
const RESEARCH_SCALE = 15
const GATHER_SCALE = {"wood": 6, "stone": 8}
const STARTING_STOCK = {"wood": 12, "stone": 3, "food": 20.0, "relic": 0}
const DEMO_STOCK = {"wood": 24, "stone": 7, "food": 20.0, "relic": 0}

const POWER_RADIUS = 128
const COMMON_ALTAR_RADIUS = 96
const TOLL_DURATION = 4
const BUILD_RADIUS = 226
const TOWER_RANGE_BONUS = 60
const TOWER_SIGHT = 216
const POST_RADIUS = 60
const CONFIDENCE = 25
const DECK_HEIGHT = 26

const HEROES = {
	"warden": {
		"name": "The Warden", "title": "Keeper of the wilds", "color": "#81e2ae",
		"building": "grove", "altar": "briar_altar",
		"power": "Wildheart", "cooldown": 22, "range": 42, "damage": 22, "delay": 0.62,
		"description": "A close-range guardian. Heal allies and double the harvest near you.",
		"tech": [
			{"name": "Living roots", "cost": {"stone": 3}, "text": "Unlock the Healing Grove and Briar Altar."},
			{"name": "Deep soil", "cost": {"wood": 6}, "text": "Plantations yield 50% more food."},
			{"name": "Briar oath", "cost": {"stone": 6}, "text": "Guards and archers deal 50% more damage."},
			{"name": "Evergreen", "cost": {"relic": 1}, "text": "Wildheart also restores 60 hearth health."},
		],
	},
	"ember": {
		"name": "The Ember", "title": "Daughter of cinders", "color": "#ffac72",
		"building": "forge", "altar": "cinder_altar",
		"power": "Overfire", "cooldown": 24, "range": 106, "damage": 18, "delay": 0.82,
		"description": "A ranged spellcaster. Scorch nearby foes and hasten your troops and defenses.",
		"tech": [
			{"name": "Fire craft", "cost": {"stone": 3}, "text": "Unlock the Sun Forge and Cinder Altar."},
			{"name": "Far sight", "cost": {"wood": 6}, "text": "Defenses and Watchtower sight gain 40 range."},
			{"name": "Hot coals", "cost": {"stone": 6}, "text": "Your firebolts strike for 12 more damage."},
			{"name": "Phoenix", "cost": {"relic": 1}, "text": "Overfire also heals nearby allies for 50."},
		],
	},
	"cantor": {
		"name": "The Cantor", "title": "Voice of the abbey", "color": "#a7c7ff",
		"altar": "hall", # Keep the Muster Hall's saved building ID.
		"power": "Toll", "cooldown": 24, "range": 92, "damage": 17, "delay": 0.76,
		"description": "Halt foes near you and your Bell Altar for 4s. They can still attack.",
		"tech": [
			{"name": "Call to arms", "cost": {"stone": 3}, "text": "Unlock the Bell Altar."},
			{"name": "Far echoes", "cost": {"wood": 6}, "text": "Extend each circle of Toll from 96 to 120 range."},
			{"name": "Sanctuary", "cost": {"stone": 6}, "text": "Troops near the Bell Altar take 25% less damage."},
			{"name": "Last peal", "cost": {"relic": 1}, "text": "The hearth also sounds Toll."},
		],
	},
}

const HERO_ALTARS = [HEROES.warden.altar, HEROES.ember.altar, HEROES.cantor.altar]
const COMMON_ALTARS = ["mercy_altar", "wrath_altar"]
const ALTARS = HERO_ALTARS + COMMON_ALTARS

const BUILDINGS = {
	"fire": {"name": "Hearth", "cost": {}},
	"farm": {
		"name": "Plantation", "cost": {"wood": 5},
		"text": "One worker grows %s food every %ds. Assign after placing.",
	},
	"fishery": {
		"name": "Fisherman's Hut", "cost": {"wood": 5},
		"text": "Place on a dry bank next to water. One fisherman brings catches to the hearth.",
	},
	"mill": {
		"name": "Lumber Mill", "cost": {"wood": 5, "stone": 1},
		"text": "Build on two tiles near trees. Gain %d%% more timber when the mill is closer.",
	},
	"quarry": {
		"name": "Quarry", "cost": {"wood": 6},
		"text": "Place at the foot of any mountain. One worker can haul %d stone to the hearth.",
	},
	"tower": {
		"name": "Watchtower", "cost": {"wood": 4},
		"text": "Reveals raiders at night. Post a guard, archer or priest to spot raids and migrants.",
	},
	"barracks": {
		"name": "Barracks", "cost": {"wood": 7, "stone": 3},
		"text": "Train idle settlers as guards or archers.",
	},
	"chapel": {
		"name": "Chapel", "cost": {"wood": 6, "stone": 3},
		"text": "Train priests to heal allies. Upgrade for more spells and prayer slots.",
	},
	"house": {
		"name": "Cottage", "cost": {"wood": 5, "stone": 2},
		"text": "Room for %d more settlers at your hearth.",
	},
	"grove": {
		"name": "Healing Grove", "cost": {"wood": 6, "stone": 4},
		"text": "Heals allies in its shade every two seconds.",
		"range": 100, "delay": 2,
	},
	"forge": {
		"name": "Sun Forge", "cost": {"wood": 6, "stone": 5},
		"text": "Launches bursts of flame that scorch groups.",
		"range": 98, "damage": 20, "delay": 1.6,
	},
	"briar_altar": {
		"name": "Briar Altar", "cost": {"wood": 6, "stone": 4},
		"text": "Wildheart also heals allies and doubles harvests around this altar.",
	},
	"cinder_altar": {
		"name": "Cinder Altar", "cost": {"wood": 6, "stone": 4},
		"text": "Overfire also scorches foes and hastens allies and defenses here.",
	},
	"hall": {
		"name": "Bell Altar", "cost": {"wood": 6, "stone": 4},
		"text": "Toll also halts foes around this altar for 4s. They can still attack.",
	},
	"mercy_altar": {
		"name": "Mercy Altar", "cost": {"wood": 3, "stone": 2},
		"text": "Cast your power to heal each ally near this altar for %d.",
		"health": 20, "color": "#83eeff",
	},
	"wrath_altar": {
		"name": "Wrath Altar", "cost": {"wood": 3, "stone": 2},
		"text": "Cast your power to deal %d damage to the foe closest to this altar.",
		"damage": 45, "color": "#ff6661",
	},
	"shrine": {
		"name": "Night Spire", "cost": {"stone": 8},
		"text": "A far-reaching bolt of violet lightning.",
		"range": 174, "damage": 32, "delay": 0.95,
	},
	"altar": {"name": "The Old Altar", "cost": {}},
}

const TROOPS = ["guard", "archer", "priest"]
const PEOPLE = ["settler"] + TROOPS
const UNITS = {
	"guard": {
		"name": "Guard", "building": "barracks", "cost": {"food": 3, "stone": 2},
		"text": "Intercepts raiders in close combat. 115 health.",
		"health": 115, "range": 24, "damage": 18, "delay": 0.89,
	},
	"archer": {
		"name": "Archer", "building": "barracks", "cost": {"food": 3, "wood": 3},
		"text": "Shoots from range, but has only 65 health.",
		"health": 65, "range": 105, "damage": 12, "delay": 1.02,
	},
	"priest": {
		"name": "Priest", "building": "chapel", "cost": {"food": 4, "stone": 1},
		"text": "Heals nearby allies every 2s. Returns to the Chapel to recover mana.",
		"health": 60, "range": 105, "mana": 60, "delay": 2.0,
	},
	"wolf": {"health": 43, "range": 17, "damage": 7, "delay": 1.2, "speed": 35},
	"husk": {"health": 65, "range": 19, "damage": 6, "delay": 1.6, "speed": 26},
	"herald": {"health": 54, "range": 20, "damage": 7, "delay": 1.2, "speed": 31},
	"wraith": {"health": 54, "range": 58, "damage": 9, "delay": 1.6, "speed": 28},
	"brute": {"health": 230, "range": 27, "damage": 19, "delay": 1.4, "speed": 21},
}

const HEAL = {"id": "heal", "mana": 10, "health": 12, "color": "#8dffd1"}
const HYMN = {"id": "hymn", "mana": 20, "health": 10, "color": "#8edfff"}
const MERCY = {"id": "mercy", "mana": 20, "health": 30, "color": "#ffda84"}
const PRAYER_RATE := 10.0
const PRAYER_WAIT_RADIUS := 28
const CHAPEL_LEVELS = [
	{"spell": HEAL, "spot": Vector2i(0, 20)},
	{"spell": HYMN, "spot": Vector2i(-18, 12), "cost": {"wood": 5, "stone": 2}},
	{"spell": MERCY, "spot": Vector2i(18, 12), "cost": {"wood": 7, "stone": 4}},
]

const GATHER_REACH = 32
const SAPLING_CHANCE = 0.5
const PLANTS = {
	"berries": {"name": "Berry bush", "food": 8, "seconds": 90},
	"bilberries": {"name": "Bilberry bush", "food": 6, "seconds": 75},
	"hazel": {"name": "Hazel bush", "food": 4, "seconds": 60},
}

const RESOURCES = {
	"wood": {"name": "Timber", "verb": "Chop", "load": 5},
	"stone": {"name": "Stone", "verb": "Mine", "load": 4},
	"berries": {"name": "Berries", "verb": "Pick", "load": 4},
	"bilberries": {"name": "Bilberries", "verb": "Pick", "load": 4},
	"hazel": {"name": "Hazelnuts", "verb": "Gather", "load": 4},
	"relic": {"name": "Relic", "verb": "Haul", "load": 1},
	"cart": {"name": "Cart", "verb": "Haul", "load": 1},
	"food": {"name": "Food"},
}

const NAMES = [
	"Nell", "Finn", "Aster", "Bryn", "Moss", "Edda", "Oren", "Iris",
	"Sol", "Rue", "Pip", "Anya", "Elm", "Mina", "Kit", "Theo",
]

const CAPACITY = 6
# Inside the hearth's dry footprint, clear of a building immediately south.
const VISITOR_SPOTS = [
	Vector2i(24, 30), Vector2i(-24, 30), Vector2i(24, 3),
	Vector2i(-24, 3), Vector2i(24, -24), Vector2i(-24, -24),
]
const DEMO_VISIT_INTERVAL = 43
const VETERAN_CHANCE = 0.125
const REPAIR = {"wood": 3}
const MEAL = 60
const HARVEST_TIME = 30.0
const HUT_UPGRADE = {"wood": 4, "stone": 2}
const BOAT_COST = {"wood": 5}
const CAST_TIME = 15.0
const CATCH_CHANCE = 0.75
const CATCH_FOOD = 3
const SCHOOL_FOOD = 5
const SCHOOL_BONUS_CHANCE = 0.25
const SCHOOL_INTERVAL = 45.0
const MIN_POND_TILES = 9
const MIN_SCHOOL_TILES = 25
const BIG_FISH_CHANCE = 0.2
const BIG_FISH_RADIUS = 3
const BIG_FISH_ESCAPE = 0.25
const FIRE_HEALTH = 240
const SETTLER_HEALTH = 55
const VALLEY_SIZE := Vector2i(120, 80)
const LEGACY_SIZE := Vector2i(80, 60)
const VALLEY_VERSION = 3
const START = {"x": 1452, "y": 972}
const ALTAR = {"x": 1644, "y": 876}
const LEGACY_START = {"x": 972, "y": 732}
const LEGACY_ALTAR = {"x": 1164, "y": 636}


static func walkable(tile: String) -> bool:
	return tile == "grass" or tile == "meadow"


# Journeys saved before the campaign keep their original clock and economy.
static func dusk(s: Dictionary) -> int:
	return DUSK if s.campaign else 80


static func cycle(s: Dictionary) -> int:
	return CYCLE if s.campaign else 125


static func nights(s: Dictionary) -> int:
	return NIGHTS if s.campaign else 3


static func meal(s: Dictionary) -> int:
	return MEAL if s.campaign else 24


static func harvest_time(s: Dictionary) -> float:
	return HARVEST_TIME if s.campaign else 12.0


static func node_present(node: Dictionary) -> bool:
	return node.amount > 0 or node.has("ripeAt")


static func random(s: Dictionary) -> float:
	s.rng = (s.rng * 1664525 + 1013904223) & 0xffffffff
	return s.rng / 4294967296.0


static func random_stream(seed: int) -> Callable:
	var stream := {"rng": seed & 0xffffffff}
	return func() -> float: return random(stream)
