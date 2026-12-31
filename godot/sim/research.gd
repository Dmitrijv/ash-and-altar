extends RefCounted

# These IDs are saved. The first four keep the original hero upgrades.
enum {
	ORIGIN = 0, TALENT = 1, OATH = 2, LEGACY = 3,
	SOWING = 4, IRRIGATION = 5, STEW = 6, BOUNTY = 7,
	BOOTS = 8, TOOLS = 9, PACKS = 10,
	JOINERY = 11, MASONRY = 12, LANTERNS = 13, REKINDLE = 14,
	BEACONS = 15, HIGH_GROUND = 16, SHIELDS = 17, SENTINELS = 18,
	DRILL = 19, STEEL = 20, WAR_HORN = 21,
	DEVOTION = 22, KINDNESS = 23, OFFERINGS = 24, VESPERS = 25,
	STRIDE = 26, REST = 27, FEATHER = 28,
	SUSTAINABLE_LIVING = 29, FARMING = 30, FISHING = 31, BOATBUILDING = 32,
	TOOLCRAFT = 33, MILLING = 34, QUARRYING = 35,
	STOREKEEPING = 36, GREEN_THUMB = 37, CARTWRIGHT = 38,
}

# The two regional harvest slots share costs, times and prerequisites.
const HUNTING = FISHING
const SMOKING = BOATBUILDING
const ASHLANDS = {
	SUSTAINABLE_LIVING: {"text": "Opens the Farming and Hunting research paths."},
	HUNTING: {"name": "Hunting", "text": "Track lizards and rams. Post an archer at a Hunter's Hut to butcher fallen crabs."},
	SMOKING: {"name": "Smoke curing", "text": "Bring home {food} food per lizard or ram and {crab} per magma crab.", "food": 8, "crab": 16},
	STOREKEEPING: {"text": "Each Hunter's Hut holds {bonus} more loads."},
}

# All listed parents are required. The hero supplies the first four names, costs and effects.
const NODES = {
	ORIGIN: {"needs": [], "seconds": 90},
	TALENT: {"needs": [ORIGIN], "seconds": 180},
	OATH: {"needs": [ORIGIN], "seconds": 180},
	LEGACY: {"needs": [TALENT, OATH], "seconds": 300},

	SUSTAINABLE_LIVING: {
		"name": "Sustainable living", "needs": [], "seconds": 4, "cost": {"food": 1},
		"text": "Build a Hunter's Hut. Opens the Farming and Fishing research paths.",
	},
	FARMING: {
		"name": "Farming", "needs": [SUSTAINABLE_LIVING], "seconds": 6, "cost": {"food": 2},
		"text": "Build Plantations, Windmills and a Tavern. Uproot wild plants for a chance at a sapling.",
	},
	GREEN_THUMB: {
		"name": "Green thumb", "needs": [FARMING], "seconds": 150, "cost": {"food": 4},
		"text": "Uprooting a wild food plant always yields a sapling.",
	},
	FISHING: {
		"name": "Fishing", "needs": [SUSTAINABLE_LIVING], "seconds": 6, "cost": {"food": 2},
		"text": "Build a Fisherman's Hut on land within 2 tiles of water.",
	},
	BOATBUILDING: {
		"name": "Boatbuilding", "needs": [FISHING], "seconds": 180, "cost": {"wood": 4, "stone": 2},
		"text": "Upgrade a hut to level 2, then build a boat to fish offshore.",
	},
	STOREKEEPING: {
		"name": "Storekeeping", "needs": [SUSTAINABLE_LIVING], "seconds": 150, "cost": {"wood": 4},
		"bonus": 2, "text": "Hunting and fishing huts each hold {bonus} more loads.",
	},
	SOWING: {
		"name": "Sowing", "needs": [FARMING], "seconds": 150, "cost": {"wood": 4},
		"bonus": 1, "text": "Plantations yield {bonus} more food before hero bonuses.",
	},
	IRRIGATION: {
		"name": "Irrigation", "needs": [SOWING], "seconds": 210, "cost": {"stone": 4},
		"bonus": 20, "text": "Plantations grow {bonus}% faster in any weather.",
	},
	STEW: {
		"name": "Hot stew", "needs": [SOWING], "seconds": 210, "cost": {"food": 5},
		"bonus": 6, "text": "Meals restore {bonus} extra health to workers and troops.",
	},
	BOUNTY: {
		"name": "Bounty", "needs": [IRRIGATION, STEW], "seconds": 300, "cost": {"wood": 7, "stone": 4},
		"bonus": 8, "text": "Gain {bonus} food at every dawn.",
	},

	TOOLCRAFT: {
		"name": "Toolcraft", "needs": [], "seconds": 90, "cost": {"wood": 2},
		"bonus": 25, "text": "Chop and mine {bonus}% faster. Unlock Woodcutter's Huts.",
	},
	MILLING: {
		"name": "Milling", "needs": [TOOLCRAFT], "seconds": 150, "cost": {"wood": 3},
		"bonus": 20, "text": "Build Lumber Mills. Timber delivered there yields {bonus}% more.",
	},
	CARTWRIGHT: {
		"name": "Cartwright", "needs": [MILLING], "seconds": 150, "cost": {"wood": 4},
		"text": "Build carts from timber in Work. Each Storage needs one cart.",
	},
	QUARRYING: {
		"name": "Quarrying", "needs": [TOOLCRAFT], "seconds": 150, "cost": {"wood": 3},
		"bonus": 32, "text": "Build Quarries against mountains. Each holds {bonus} stone.",
	},

	BOOTS: {
		"name": "Trail boots", "needs": [ORIGIN], "seconds": 150, "cost": {"food": 4},
		"bonus": 25, "text": "Workers travel to gathering sites {bonus}% faster.",
	},
	TOOLS: {
		"name": "Fine tools", "needs": [BOOTS], "seconds": 210, "cost": {"stone": 4},
		"gather": 1.5, "text": "Cut gathering time by about a third, including at quarries.",
	},
	PACKS: {
		"name": "Pack frames", "needs": [TOOLS], "seconds": 270, "cost": {"wood": 6, "food": 4},
		"bonus": 30, "text": "Workers carrying goods travel {bonus}% faster.",
	},

	JOINERY: {
		"name": "Joinery", "needs": [ORIGIN], "seconds": 150, "cost": {"wood": 5},
		"bonus": 1, "text": "Cottage capacity increases by {bonus}.",
	},
	MASONRY: {
		"name": "Masonry", "needs": [JOINERY], "seconds": 210, "cost": {"stone": 4},
		"bonus": 30, "text": "Mend hearth restores {bonus} extra health.",
	},
	LANTERNS: {
		"name": "Lanterns", "needs": [JOINERY], "seconds": 210, "cost": {"wood": 4},
		"bonus": 48, "text": "The hearth gains {bonus} night sight.",
	},
	REKINDLE: {
		"name": "Rekindle", "needs": [MASONRY, LANTERNS], "seconds": 300, "cost": {"stone": 8},
		"bonus": 1, "text": "The hearth recovers {bonus} health per second between fights.",
	},

	BEACONS: {
		"name": "Beacons", "needs": [ORIGIN], "seconds": 150, "cost": {"wood": 4},
		"bonus": 48, "text": "Towers gain {bonus} night sight, even when empty.",
	},
	HIGH_GROUND: {
		"name": "High ground", "needs": [BEACONS], "seconds": 210, "cost": {"wood": 6},
		"bonus": 24, "text": "Archers and priests on any tower deck gain {bonus} range.",
	},
	SHIELDS: {
		"name": "Shield wall", "needs": [BEACONS], "seconds": 210, "cost": {"stone": 5},
		"bonus": 15, "text": "Guards take {bonus}% less damage from raiders.",
	},
	SENTINELS: {
		"name": "Sentinels", "needs": [HIGH_GROUND, SHIELDS], "seconds": 300, "cost": {"stone": 6, "food": 4},
		"bonus": 3, "text": "Guards and archers posted at towers deal {bonus} extra damage.",
	},

	DRILL: {
		"name": "Drill", "needs": [ORIGIN], "seconds": 150, "cost": {"food": 4},
		"bonus": 25, "slots": 2, "text": "Guards and archers close in {bonus}% faster. Train {slots} more of each.",
	},
	STEEL: {
		"name": "Honed steel", "needs": [DRILL], "seconds": 210, "cost": {"stone": 5},
		"bonus": 2, "text": "Guards and archers deal {bonus} extra damage.",
	},
	WAR_HORN: {
		"name": "War horn", "needs": [STEEL], "seconds": 270, "cost": {"food": 6, "stone": 3},
		"bonus": 4, "text": "Guards and archers rallied to you deal {bonus} extra damage.",
	},

	DEVOTION: {
		"name": "Devotion", "needs": [ORIGIN], "seconds": 150, "cost": {"food": 4},
		"bonus": 5, "text": "Priests recover {bonus} more mana per second in the Chapel.",
	},
	KINDNESS: {
		"name": "Kindness", "needs": [DEVOTION], "seconds": 210, "cost": {"food": 6},
		"bonus": 3, "text": "Priest spells restore {bonus} extra health to each target.",
	},
	OFFERINGS: {
		"name": "Offerings", "needs": [DEVOTION], "seconds": 210, "cost": {"stone": 4},
		"healing": 10, "damage": 15, "text": "Mercy heals {healing} more. Wrath deals {damage} more damage.",
	},
	VESPERS: {
		"name": "Vespers", "needs": [KINDNESS, OFFERINGS], "seconds": 300, "cost": {"wood": 5, "stone": 5},
		"bonus": 10, "text": "Casting your hero power restores {bonus} mana to every priest.",
	},

	STRIDE: {
		"name": "Swift stride", "needs": [ORIGIN], "seconds": 180, "cost": {"food": 5},
		"bonus": 10, "text": "Your hero walks {bonus}% faster.",
	},
	REST: {
		"name": "Fireside", "needs": [ORIGIN], "seconds": 180, "cost": {"wood": 5},
		"bonus": 3, "text": "Your hero heals {bonus} more per second when resting at the hearth.",
	},
	FEATHER: {
		"name": "Light step", "needs": [STRIDE, REST], "seconds": 270, "cost": {"food": 6, "wood": 5},
		"cooldown": 1.5, "text": "Dodge recovers in {cooldown} seconds instead of 2.",
	},
}
