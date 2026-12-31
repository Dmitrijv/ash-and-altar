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
const RAID_SIZES = [6, 8, 10, 9, 12, 12, 14, 12, 16, 18, 18, 20, 18, 24, 28]
const NIGHTS = 15
const HEARTH_UPGRADES = [4, 9]
const WEATHER_DURATION = Vector2i(480, 720)
const THUNDER_INTERVAL = 30
const RAIN_GROWTH = 1.15
const GATHER_SCALE = {"wood": 6, "stone": 8}
const TREE_FALL_TIME := 0.65
const STARTING_STOCK = {"wood": 12, "stone": 3, "food": 20.0, "relic": 0, "cart": 0}

const POWER_RADIUS = 128
const COMMON_ALTAR_RADIUS = 96
const TOLL_DURATION = 4
const ULTIMATE_KILLS = 6
const BUILD_RADIUS = 226
const BUILD_RADII = {"fire": BUILD_RADIUS, "campfire": 6 * TILE}
const CAMPFIRE_MARGIN = 5 * TILE
const TOWER_RANGE_BONUS = 60
const RUNE_TOWER_RANGE_BONUS = 4 * TILE
const RUNE_TOWER_MANA_DISCOUNT = 40
const TOWER_SIGHT = 216
const FORGE_BONUS = 25
const MAGMA_BONUS = 50
const POST_RADIUS = 60
const CONFIDENCE = 25
const DECK_HEIGHT = 26

const HEROES = {
	"warden": {
		"name": "The Warden", "title": "Keeper of the wilds", "color": "#81e2ae",
		"building": "grove", "altar": "briar_altar",
		"range": 42, "chargedRange": 60, "damage": 16, "delay": 0.46,
		"primary": "Sweep foes back. Charge for a wider cut that pushes farther and interrupts attacks.",
		"description": "Pin a pack in place and cut through it. Keep your allies alive.",
		"skills": [
			{"name": "Briar Cut", "cooldown": 2.4, "text": "Sweep a wide arc for 32 damage. Snared foes take 54 instead."},
			{"name": "Snare", "cooldown": 7, "text": "Root the nearest pack for 3s and interrupt its attacks."},
			{"name": "Wildheart", "cooldown": 22, "text": "Heal allies for 55 and double the harvest near you and your Briar Altar."},
			{"name": "Stampede", "cooldown": 0, "text": "Carry three waves of thorns into battle. Each stuns foes and heals you."},
		],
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
		"range": 106, "chargedRange": 144, "damage": 12, "delay": 0.5,
		"primary": "Fire a bolt. Charge to blast foes apart on impact or at maximum range.",
		"description": "Burn a path through the ranks and call fire from the sky.",
		"skills": [
			{"name": "Sear", "cooldown": 2.8, "text": "Pierce a line for 30 damage. Foes inside Firebreak take 48 instead."},
			{"name": "Firebreak", "cooldown": 8, "text": "Ignite the ground under the nearest foe. Burn enemies there for 3s."},
			{"name": "Overfire", "cooldown": 24, "text": "Deal 40 damage and hasten troops and defenses near you and your Cinder Altar."},
			{"name": "Starfall", "cooldown": 0, "text": "Rain down five meteors. Each targets the nearest foe and blasts the area."},
		],
		"tech": [
			{"name": "Fire craft", "cost": {"stone": 3}, "text": "Unlock the Sun Forge and Cinder Altar."},
			{"name": "Far sight", "cost": {"wood": 6}, "text": "Defenses and tower sight gain 40 range."},
			{"name": "Hot coals", "cost": {"stone": 6}, "text": "Your firebolts strike for 12 more damage."},
			{"name": "Phoenix", "cost": {"relic": 1}, "text": "Overfire also heals nearby allies for 50."},
		],
	},
	"cantor": {
		"name": "The Cantor", "title": "Voice of the abbey", "color": "#a7c7ff",
		"altar": "hall", # Keep the Muster Hall's saved building ID.
		"range": 92, "chargedRange": 128, "damage": 12, "delay": 0.5,
		"primary": "Push foes back in a line. Charge to strike the same line again after a short delay.",
		"description": "Draw foes together, then send lightning through the crowd.",
		"skills": [
			{"name": "Fork", "cooldown": 3, "text": "Lightning jumps to up to four foes for 23 damage each, or 38 inside Toll."},
			{"name": "Vortex", "cooldown": 8, "text": "Pull nearby foes toward the nearest one for 2s. Interrupt their attacks."},
			{"name": "Toll", "cooldown": 24, "text": "Halt foes near you and your Bell Altar for 4s. They can still attack."},
			{"name": "Requiem", "cooldown": 0, "text": "Four chimes strike surrounding foes with lightning and heal nearby allies."},
		],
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

const TOWER_DETAIL = "Post a lookout to spot raids and migrants. Archers also hunt %s by day."
const ARCHER_TOWERS = ["tower", "stone_tower"]
const TOWERS = ARCHER_TOWERS + ["rune_tower"]
const WALLS = ["wood_wall", "stone_wall"]
const GATES = ["wood_gate", "stone_gate"]
const BRIDGES = ["wood_bridge", "stone_bridge"]
const FORTIFICATIONS = WALLS + GATES + BRIDGES
const WINDMILL_BONUS = 20
const FULL_WINDMILL_BONUS = 30
const WOODCUTTER_RADIUS := 5 * TILE
const WOODCUTTER_BONUS := 20
const TIMBER_BUNDLE := 6

const BUILDINGS = {
	"fire": {"name": "Hearth", "cost": {}},
	"lighthouse": {"name": "Lighthouse", "cost": {"wood": 8, "stone": 4}},
	"farm": {
		"name": "Plantation", "cost": {"wood": 5},
		"text": "One farmer grows %s food every %ds. Choose wheat, rye or cabbage on the plot.",
	},
	"windmill": {
		"name": "Windmill", "cost": {"wood": 6, "stone": 1},
		"text": "Staff wheat on opposite sides for +%d%% growth. Staff all four for +%d%% total.",
	},
	"fishery": {
		"name": "Fisherman's Hut", "cost": {"wood": 5},
		"text": "Build within 2 tiles of water. Idle settlers collect the catch here.",
	},
	"hunting_hut": {
		"name": "Hunter's Hut", "cost": {"wood": 5},
		"text": "An archer brings %s to the hut by day. Idle settlers collect the meat.",
	},
	"woodcutter_hut": {
		"name": "Woodcutter's Hut", "cost": {"wood": 4},
		"text": "Chop %d%% faster within %d tiles. Idle settlers haul stored timber to the hearth.",
	},
	"mill": {
		"name": "Lumber Mill", "cost": {"wood": 5, "stone": 1},
		"text": "Build on two tiles near trees. Gain %d%% more timber when the mill is closer.",
	},
	"quarry": {
		"name": "Quarry", "cost": {"wood": 6},
		"text": "Place at the foot of any mountain. One worker can haul %d stone.",
	},
	"campfire": {
		"name": "Forward Campfire", "cost": {"wood": 4, "stone": 1},
		"text": "Build within %d tiles of this fire. Workers deliver here. Post a guard and an archer.",
	},
	"storage": {
		"name": "Storage", "cost": {"cart": 1, "wood": 4},
		"text": "Build beyond the fires. Two settlers gather within %d tiles and cart loads to the nearest fire.",
	},
	"wood_wall": {
		"name": "Wooden Wall", "cost": {"wood": 1}, "health": 40,
		"text": "Blocks the path for everyone. Raiders can break through.",
	},
	"stone_wall": {
		"name": "Stone Wall", "cost": {"stone": 1}, "health": 100,
		"text": "Blocks the path for everyone. Lasts longer under attack.",
	},
	"wood_gate": {
		"name": "Wooden Gate", "cost": {"wood": 2}, "health": 30,
		"text": "Opens for allies and travelers. Raiders must break it down.",
	},
	"stone_gate": {
		"name": "Stone Gate", "cost": {"stone": 2}, "health": 75,
		"text": "A stronger passage for allies and travelers. Holds back raiders.",
	},
	"wood_bridge": {
		"name": "Wooden Bridge", "cost": {"wood": 1},
		"text": "Cross water one tile at a time. Start at the bank. Wood burns over magma.",
	},
	"stone_bridge": {
		"name": "Stone Bridge", "cost": {"stone": 1},
		"text": "Cross water or magma one tile at a time. Start at the bank.",
	},
	"tower": {
		"name": "Watchtower", "cost": {"wood": 4},
		"text": TOWER_DETAIL,
	},
	"stone_tower": {
		"name": "Stone Tower", "cost": {"stone": 4},
		"text": TOWER_DETAIL,
	},
	"rune_tower": {
		"name": "Rune Tower", "cost": {"stone": 4, "relic": 1},
		"text": "Post one priest. Spells gain %d range and cost %d%% less mana.",
	},
	"barracks": {
		"name": "Barracks", "cost": {"wood": 7, "stone": 3},
		"text": "Train up to %d guards to intercept raiders. Drill raises the limit.",
	},
	"archery": {
		"name": "Archery Range", "cost": {"wood": 7, "stone": 3},
		"text": "Train up to %d archers for towers and hunting huts. Drill raises the limit.",
	},
	"chapel": {
		"name": "Chapel", "cost": {"wood": 6, "stone": 3},
		"text": "Train up to %d priests to heal allies. Upgrade for more priests and spells.",
	},
	"house": {
		"name": "Cottage", "cost": {"wood": 5, "stone": 2},
		"text": "Room for %d more settlers at your hearth.",
	},
	"tavern": {
		"name": "Tavern", "cost": {"wood": 7, "stone": 2},
		"text": "Varied food and rye beer draw more travelers and veterans. One per settlement.",
	},
	"grove": {
		"name": "Healing Grove", "cost": {"wood": 6, "stone": 4},
		"text": "Heals allies in its shade every two seconds.",
		"range": 100, "delay": 2,
	},
	"forge": {
		"name": "Sun Forge", "cost": {"wood": 6, "stone": 5},
		"text": "Better tools speed building, chopping, mining and carts by %d%% town-wide.",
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
const TOWER_SLOTS = {"guard": "guard", "archer": "deck", "priest": "deck"}
const POST_SLOTS = {
	"tower": TOWER_SLOTS,
	"stone_tower": TOWER_SLOTS,
	"rune_tower": {"priest": "deck"},
	"campfire": {"guard": "guard", "archer": "archer"},
	"hunting_hut": {"archer": "hunter"},
}
const PEOPLE = ["settler"] + TROOPS
const UNITS = {
	"guard": {
		"name": "Guard", "building": "barracks", "limit": 3, "cost": {"food": 3, "stone": 2},
		"text": "Intercepts raiders in close combat. 115 health.",
		"health": 115, "range": 24, "damage": 18, "delay": 0.89,
	},
	"archer": {
		"name": "Archer", "building": "archery", "limit": 3, "cost": {"food": 3, "wood": 3},
		"text": "Shoots from range, but has only 65 health.",
		"health": 65, "range": 105, "damage": 12, "delay": 1.02,
	},
	"priest": {
		"name": "Priest", "building": "chapel", "limit": 2, "cost": {"food": 4, "stone": 1},
		"text": "Heals nearby allies every 2s. Returns to the Chapel to recover mana.",
		"health": 60, "range": 105, "mana": 60, "delay": 2.0,
	},
	"wolf": {"health": 43, "range": 17, "damage": 7, "delay": 1.2, "speed": 35},
	"crab": {"health": 100, "range": 23, "damage": 15, "delay": 1.25, "speed": 38},
	"husk": {"health": 65, "range": 19, "damage": 6, "delay": 1.6, "speed": 26},
	"herald": {"health": 54, "range": 20, "damage": 7, "delay": 1.2, "speed": 31},
	"wraith": {"health": 54, "range": 95, "damage": 9, "delay": 1.6, "speed": 28},
	"brute": {"health": 420, "range": 27, "damage": 19, "delay": 1.4, "speed": 21},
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
const ROOT_FOOD = 6
const BLOOM_SECONDS = 90
const SALVAGE = {"planks": 6, "mussels": 8}
const PLANTS = {
	"berries": {"name": "Berry bush", "food": 8, "seconds": 90},
	"bilberries": {"name": "Bilberry bush", "food": 6, "seconds": 75},
	"hazel": {"name": "Hazel bush", "food": 4, "seconds": 60},
	"ashroot": {"name": "Ashroot", "food": 2, "seconds": 120},
	"bloom": {"name": "Cinder bloom", "food": 4},
}

const RESOURCES = {
	"wood": {"name": "Timber", "verb": "Chop", "load": 1},
	"stone": {"name": "Stone", "verb": "Mine", "load": 1},
	"berries": {"name": "Berries", "verb": "Pick", "load": 4},
	"bilberries": {"name": "Bilberries", "verb": "Pick", "load": 4},
	"hazel": {"name": "Hazelnuts", "verb": "Gather", "load": 4},
	"ashroot": {"name": "Ashroot", "verb": "Gather", "load": 2},
	"bloom": {"name": "Cinder blooms", "verb": "Pick", "load": 4},
	"planks": {"name": "Planks", "verb": "Salvage", "load": 3},
	"mussels": {"name": "Mussels", "verb": "Gather", "load": 4},
	"relic": {"name": "Relic", "verb": "Haul", "load": 1},
	"cart": {"name": "Cart", "verb": "Haul", "load": 1},
	"food": {"name": "Food"},
}

const NAMES = [
	"Nell", "Finn", "Aster", "Bryn", "Moss", "Edda", "Oren", "Iris",
	"Sol", "Rue", "Pip", "Anya", "Elm", "Mina", "Kit", "Theo",
]

const CAPACITY = 6
# Both the hearth and Tavern have dry ground just south of the entrance.
const VISITOR_SPOTS = [
	Vector2i(24, 30), Vector2i(-24, 30), Vector2i(0, 24),
	Vector2i(48, 0), Vector2i(-48, 0), Vector2i(48, 24), Vector2i(-48, 24),
]
const BARD_SPOT = 2
const FIRST_STALL = 3
const PAIR_CHANCE = 0.3
const VETERAN_CHANCE = 0.125
const REPAIR = {"wood": 3}
const MEAL = 60
const CROPS = ["wheat", "rye", "cabbage"]
const HARVEST_TIME = 30.0
const HUT_UPGRADE = {"wood": 4, "stone": 2}
const HUT_LOADS = 2
const BOAT_COST = {"wood": 5}
const CAST_TIME = 15.0
const CATCH_CHANCE = 0.75
const CATCH_FOOD = 3
const SCHOOL_FOOD = 5
const SALMON_FOOD = 7
const SCHOOL_BONUS_CHANCE = 0.25
const SCHOOL_INTERVAL = 45.0
const MIN_POND_TILES = 9
const MIN_SCHOOL_TILES = 25
const MIN_BIG_FISH_TILES = 256
const BIG_FISH_CHANCE = 0.2
const BIG_FISH_RADIUS = 3
const BIG_FISH_ESCAPE = 0.25
const FIRE_HEALTH = 240
const SETTLER_HEALTH = 55
const SMALL_MAP := Vector2i(120, 80)
const LARGE_MAP := Vector2i(240, 160)
const VALLEY_VERSION = 3
const REGIONS = {
	"valley": "Valley", "ashlands": "Ashlands", "salt_coast": "Salt Coast",
	"frostmere": "Frostmere", "riverlands": "Riverlands",
}
const WORLD_ROUTE = {
	"valley": "frostmere", "frostmere": "salt_coast", "salt_coast": "riverlands",
	"riverlands": "ashlands", "ashlands": "valley",
}
const FIRST_ARRIVAL = {"number": 1, "techCount": 0, "spire": false}
const INTERACT_REACH = 37


static func map_size(map: Dictionary) -> Vector2i:
	return Vector2i(map.cols, map.rows)


static func area_scale(size: Vector2i) -> int:
	return (size.x * size.y) / (SMALL_MAP.x * SMALL_MAP.y)


static func is_ashlands(map: Dictionary) -> bool:
	return map.get("biome") == "ashlands"


static func is_coast(map: Dictionary) -> bool:
	return map.get("biome") == "salt_coast"


static func is_frostmere(map: Dictionary) -> bool:
	return map.get("biome") == "frostmere"


static func is_riverlands(map: Dictionary) -> bool:
	return map.get("biome") == "riverlands"


static func region_name(map: Dictionary) -> String:
	return REGIONS[map.get("biome", "valley")]


static func walkable(tile: String) -> bool:
	return tile == "grass" or tile == "meadow" or tile == "ash" or tile == "scoria" or tile == "sand"


static func node_present(node: Dictionary) -> bool:
	return node.amount > 0 or node.has("ripeAt") or node.kind == "bloom" or node.kind in SALVAGE


static func cargo_kind(kind: String) -> String:
	if kind in PLANTS or kind == "mussels":
		return "food"
	return "wood" if kind == "planks" else kind


static func bloom_time(s: Dictionary) -> int:
	if s.weather != "cinders":
		return 0
	return maxi(0, ceili(BLOOM_SECONDS - (s.elapsed - s.weatherSince) - 0.000001))


static func random(s: Dictionary) -> float:
	s.rng = (s.rng * 1664525 + 1013904223) & 0xffffffff
	return s.rng / 4294967296.0


static func random_stream(seed: int) -> Callable:
	var stream := {"rng": seed & 0xffffffff}
	return func() -> float: return random(stream)
