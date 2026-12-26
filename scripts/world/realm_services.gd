class_name RealmServices
extends RefCounted

## Per-realm merchant stalls and regional forges. Every realm has its own shop
## keeper, stock, prices, colour theme and UI layout key, and its own forge
## name, keeper, description, theme and layout key. The dedicated UI scripts
## live in `scenes/hud/realm_ui/` and read the metadata from here.

const ITEMS := {
	"health": {"name": "Crimson Draught", "desc": "Restores 45 health. Bitter, but it works.", "base": 18, "max": 6},
	"mana": {"name": "Azure Draught", "desc": "Restores 40 mana. Tastes of cold rain.", "base": 20, "max": 6},
	"elixir": {"name": "Wayfarer's Elixir", "desc": "Restores 60 health and 50 mana. A road-surgeon's last resort.", "base": 42, "max": 3},
	"moonpetal": {"name": "Moonpetal", "desc": "Chew the pale herb for 20 mana and a short mending surge.", "base": 24, "max": 5},
	"waybread": {"name": "Waybread", "desc": "Hearth-baked and honeyed. Restores 25 health and 15 mana.", "base": 15, "max": 8},
	"ember_tonic": {"name": "Ember Tonic", "desc": "+6 attack power for 30 seconds. The heat settles behind the eyes.", "base": 34, "max": 4},
	"frost_salve": {"name": "Frost Salve", "desc": "-15% damage taken for 30 seconds. Numbs the wound before it lands.", "base": 34, "max": 4},
	"smoke_bomb": {"name": "Smoke Bomb", "desc": "A blinding burst that drops pursuit and lets you slip away.", "base": 26, "max": 4},
	"health_greater": {"name": "Greater Crimson Draught", "desc": "Restores 90 health. Thick as syrup and twice as potent.", "base": 36, "max": 4},
	"mana_greater": {"name": "Greater Azure Draught", "desc": "Restores 80 mana. Cold enough to sting the teeth.", "base": 38, "max": 4},
	"whetstone": {"name": "Whetstone", "desc": "Permanently hones your weapon: +2 attack power. Three sold per keeper.", "base": 58, "max": 3},
	"rivet": {"name": "Forge Rivet", "desc": "Permanently sets a rivet in your guard: +3% damage reduction. Three sold per keeper.", "base": 54, "max": 3},
}

const SHOPS := {
	"hearthmere": {
		"title": "THE LANTERN BAZAAR", "subtitle": "HEARTHMERE  ·  MARKET ROW",
		"keeper": "Mariel Voss", "theme": "lantern", "layout": "counter_rows",
		"accent": Color(1.0, 0.72, 0.34),
		"description": "Warm lamps swing over Mariel's counter. The shelves smell of honeyed waybread, lamp oil and clean linen.",
		"price_scale": 1.0,
		"stock": ["health", "mana", "waybread", "moonpetal", "elixir", "whetstone", "rivet"],
		"flavor": "Mariel wraps each purchase in waxed paper.  \"Mind the road, friend.\"",
	},
	"furrows": {
		"title": "THE SHEAF & SICKLE", "subtitle": "MILLCROSS  ·  HARVEST MARKET",
		"keeper": "Cobb Turnstile", "theme": "harvest", "layout": "stall_grid",
		"accent": Color(0.98, 0.80, 0.34),
		"description": "Cobb's stall leans under sheaves of wheat and honey jars. Fresh bread cools on the rail beside a row of cordials.",
		"price_scale": 0.95,
		"stock": ["health", "mana", "waybread", "moonpetal", "elixir", "smoke_bomb", "whetstone", "rivet"],
		"flavor": "The harvest is good, so Cobb's prices are the kindest on the road.",
	},
	"tideglass": {
		"title": "SALTMERE SHELL MARKET", "subtitle": "TIDEGLASS COAST  ·  SALT QUAY",
		"keeper": "Nerissa Shell", "theme": "tide", "layout": "tide_columns",
		"accent": Color(0.42, 0.87, 0.96),
		"description": "Net floats and polished shells hang above Nerissa's counter. Salt air and kelp-silk drift through the open awning.",
		"price_scale": 1.15,
		"stock": ["health", "mana", "elixir", "moonpetal", "waybread", "frost_salve", "health_greater", "whetstone", "rivet"],
		"flavor": "Nerissa salts her cordials lightly and swears by the Moon-Tide cure.",
	},
	"whisperwood": {
		"title": "THE GLADE BASKET", "subtitle": "MOSSLIGHT HAMLET  ·  CANOPY WALK",
		"keeper": "Ysolde Fen", "theme": "moss", "layout": "glade_shelves",
		"accent": Color(0.42, 0.97, 0.78),
		"description": "Woven baskets hang by rope from the stilt-house eaves, each filled with dew, spores and sweet pale roots.",
		"price_scale": 1.3,
		"stock": ["health", "mana", "moonpetal", "elixir", "smoke_bomb", "waybread", "mana_greater", "whetstone", "rivet"],
		"flavor": "Ysolde names every bundle before she sells it.  \"This one likes you.\"",
	},
	"greyspire": {
		"title": "NORTHWATCH PROVISIONERS", "subtitle": "GREYSPIRE MARCH  ·  MUSTER YARD",
		"keeper": "Corin Ash", "theme": "watch", "layout": "ledger_table",
		"accent": Color(0.66, 0.80, 1.0),
		"description": "A quartermaster's table under grey canvas. Every flask is stamped with the watch seal and entered in a heavy ledger.",
		"price_scale": 1.5,
		"stock": ["health", "health_greater", "mana", "elixir", "waybread", "ember_tonic", "smoke_bomb", "whetstone", "rivet"],
		"flavor": "Corin keeps the garrison ledger open and the change counted twice.",
	},
	"frostspine": {
		"title": "THE HEARTH & FLASK", "subtitle": "COLDHARBOR  ·  REFUGE HALL",
		"keeper": "Maer Tallow", "theme": "frost", "layout": "ice_cache",
		"accent": Color(0.64, 0.90, 1.0),
		"description": "Blue ice shelves hold row upon row of sealed frost-cordials. A banked hearth keeps the frost salves from freezing solid.",
		"price_scale": 1.65,
		"stock": ["health", "health_greater", "mana", "mana_greater", "elixir", "frost_salve", "waybread", "whetstone", "rivet"],
		"flavor": "Maer chips a little ice from each stopper before handing a bottle over.",
	},
	"cinder": {
		"title": "THE EMBER EXCHANGE", "subtitle": "ASHEN REST  ·  SMELTER ROW",
		"keeper": "Ysolde Ember", "theme": "cinder", "layout": "featured_shelf",
		"accent": Color(1.0, 0.44, 0.19),
		"description": "Glass flasks glow behind a basalt grille. The whole stall smells of hot metal, resin and spiced smoke.",
		"price_scale": 1.85,
		"stock": ["health", "health_greater", "mana", "mana_greater", "elixir", "ember_tonic", "smoke_bomb", "whetstone", "rivet"],
		"flavor": "Ysolde swears the ember tonics are cut with real caldera heat. They are certainly warm.",
	},
	"barrows": {
		"title": "LANTERN'S END RELIQUARY", "subtitle": "ASHEN BARROWS  ·  CAIRN WAY",
		"keeper": "Neris Wisp", "theme": "barrow", "layout": "reliquary_rows",
		"accent": Color(0.63, 0.87, 1.0),
		"description": "Pale blue lanterns light small alcoves in the stone. Each vial sits on a carved rest as though it were an offering.",
		"price_scale": 2.05,
		"stock": ["health", "health_greater", "mana", "mana_greater", "elixir", "frost_salve", "moonpetal", "waybread", "whetstone", "rivet"],
		"flavor": "Neris counts the grave-silver twice and never hurries a sale.",
	},
	"skyhold": {
		"title": "CLOUDREST WINDMARKET", "subtitle": "AETHER STEPS  ·  WINDWARD TERRACE",
		"keeper": "Pell Aether", "theme": "aether", "layout": "two_panel",
		"accent": Color(0.66, 0.87, 1.0),
		"description": "Chimes strung between pale pillars ring over a counter of skyglass flasks. The stall seems to breathe with the wind.",
		"price_scale": 2.3,
		"stock": ["health", "health_greater", "mana", "mana_greater", "elixir", "moonpetal", "ember_tonic", "frost_salve", "smoke_bomb", "waybread", "whetstone", "rivet"],
		"flavor": "Pell insists the wind chooses the price. The wind has expensive taste.",
	},
	"crown": {
		"title": "THE BLACKGLASS VAULT", "subtitle": "THE LAST VIGIL  ·  COURT OF LAMPS",
		"keeper": "Neris Onyx", "theme": "void", "layout": "vault_list",
		"accent": Color(0.77, 0.53, 1.0),
		"description": "Violet lamps burn behind blackglass bars. The finest draughts in the ten realms sit on obsidian plinths, each with a price to match.",
		"price_scale": 2.6,
		"stock": ["health", "health_greater", "mana", "mana_greater", "elixir", "moonpetal", "ember_tonic", "frost_salve", "smoke_bomb", "waybread", "whetstone", "rivet"],
		"flavor": "Neris Onyx watches the throne road through the slit windows even while she counts your coin.",
	},
}

const FORGES := {
	"hearthmere": {
		"title": "THE LAMPLIGHT FORGE", "subtitle": "HEARTHMERE  ·  FORGE LANE",
		"keeper": "Orrin Blackham", "theme": "lantern", "layout": "anvil_rows",
		"accent": Color(1.0, 0.62, 0.28),
		"description": "Orrin's forge opens straight onto the lane. The bellows sigh, the lantern over the anvil sways, and the quench-trough steams.",
		"flavor": "Orrin turns each piece over twice before he lets it leave the anvil.",
	},
	"furrows": {
		"title": "MILLWRIGHT'S WHEEL FORGE", "subtitle": "MILLCROSS  ·  GEAR YARD",
		"keeper": "Hob Millwright", "theme": "harvest", "layout": "gear_grid",
		"accent": Color(0.98, 0.80, 0.34),
		"description": "A stripped mill wheel turns slowly on the wall behind Hob's bench, its wooden teeth shadowing the work.",
		"flavor": "Hob builds everything to turn, swing or carry a harvest.",
	},
	"tideglass": {
		"title": "CORAL & PEARL SMITHY", "subtitle": "SALTMERE  ·  QUAYSIDE",
		"keeper": "Coralin Vane", "theme": "tide", "layout": "diver_racks",
		"accent": Color(0.42, 0.87, 0.96),
		"description": "Salt-crusted tools hang in racks over a driftwood fire. Coral and pearl inlay glitter on half-finished guards.",
		"flavor": "Coralin tempers every blade in brine and lets the sea do half the work.",
	},
	"whisperwood": {
		"title": "ROOTBOUND FORGE", "subtitle": "MOSSLIGHT HAMLET  ·  ROOTFIRE",
		"keeper": "Corin Root", "theme": "moss", "layout": "root_panels",
		"accent": Color(0.42, 0.97, 0.78),
		"description": "The forge is built into a living stump. Root-tendrils curl around the anvil and the embers glow a soft green.",
		"flavor": "Corin asks the wood before he takes a branch. The wood usually agrees.",
	},
	"greyspire": {
		"title": "NORTHWATCH ARMORY", "subtitle": "GREYSPIRE MARCH  ·  THE OLD KEEP",
		"keeper": "Brant Ironhand", "theme": "watch", "layout": "armory_table",
		"accent": Color(0.66, 0.80, 1.0),
		"description": "Racks of stamped plate and shield rims line the wall. Brant works at a scarred table beneath the garrison banner.",
		"flavor": "Brant has re-hafted more watch hammers than he can count.",
	},
	"frostspine": {
		"title": "THE BLUEFORGE", "subtitle": "COLDHARBOR  ·  IZEWRIGHT ROW",
		"keeper": "Dax Ember", "theme": "frost", "layout": "ice_columns",
		"accent": Color(0.64, 0.90, 1.0),
		"description": "A forge cut into the glacier wall, its fire kept white-hot against walls of blue ice. Steam rolls off the anvil in sheets.",
		"flavor": "Dax quenches in snowmelt and swears it makes the steel sing.",
	},
	"cinder": {
		"title": "THE BASALT CRUCIBLE", "subtitle": "ASHEN REST  ·  THE VENTS",
		"keeper": "Bram Anvil", "theme": "cinder", "layout": "furnace_slabs",
		"accent": Color(1.0, 0.44, 0.19),
		"description": "Lava channels glow through slots in the basalt floor. The crucible hangs on a chain, breathing orange light over the slabs.",
		"flavor": "Bram measures heat by the colour of the smoke. He is rarely wrong.",
	},
	"barrows": {
		"title": "CAIRN & TOMB FORGE", "subtitle": "LANTERN'S END  ·  MOURNER'S ROW",
		"keeper": "Dax Tomb", "theme": "barrow", "layout": "tomb_tablets",
		"accent": Color(0.63, 0.87, 1.0),
		"description": "Grave-silver ingots are stacked like prayer tablets. Cold blue flame licks the anvil and the air smells of old stone.",
		"flavor": "Dax works slowly and quietly, as befits a forge beside the tombs.",
	},
	"skyhold": {
		"title": "THE WINDWARD SMITHY", "subtitle": "CLOUDREST  ·  HIGH TERRACE",
		"keeper": "Orrin Zephyr", "theme": "aether", "layout": "sky_blueprints",
		"accent": Color(0.66, 0.87, 1.0),
		"description": "Blueprints weighted with skyglass shards flutter over the anvil. The forge fire burns pale and steady in the thin air.",
		"flavor": "Orrin claims every blade he makes has to earn its place in the wind.",
	},
	"crown": {
		"title": "THE OBSIDIAN FORGE", "subtitle": "THE LAST VIGIL  ·  THRONE ROAD",
		"keeper": "Dax Obsidian", "theme": "void", "layout": "obsidian_cards",
		"accent": Color(0.77, 0.53, 1.0),
		"description": "Blackglass walls mirror a violet flame. The anvil is carved from a single shard of obsidian and hums faintly when struck.",
		"flavor": "Dax Obsidian says the throne once forged its own crown here. He intends to make better.",
	},
}

static func shop_ids() -> Array:
	return SHOPS.keys()

static func shop_meta(region_id: String) -> Dictionary:
	return SHOPS.get(region_id, SHOPS["hearthmere"])

static func forge_meta(region_id: String) -> Dictionary:
	return FORGES.get(region_id, FORGES["hearthmere"])

## Full shop presentation data with computed prices and the keeper's name.
static func shop_for(region_id: String) -> Dictionary:
	var meta: Dictionary = shop_meta(region_id)
	var scale := float(meta.get("price_scale", 1.0))
	var stock: Array = []
	for raw_id in meta.get("stock", []):
		var item_id := str(raw_id)
		var def: Dictionary = ITEMS.get(item_id, {})
		if def.is_empty():
			continue
		var price := maxi(1, roundi(float(def.get("base", 10)) * scale))
		stock.append({
			"id": item_id, "name": str(def.get("name", item_id)), "desc": str(def.get("desc", "")),
			"price": price, "max": int(def.get("max", 5)),
		})
	return {
		"id": region_id, "title": str(meta.get("title", "MARKET")), "subtitle": str(meta.get("subtitle", "")),
		"keeper": str(meta.get("keeper", RealmLore.role_name(region_id, "merchant"))), "theme": str(meta.get("theme", "lantern")),
		"layout": str(meta.get("layout", "counter_rows")), "accent": meta.get("accent", Color(1.0, 0.72, 0.34)),
		"description": str(meta.get("description", "")), "flavor": str(meta.get("flavor", "")), "stock": stock,
	}

static func forge_for(region_id: String) -> Dictionary:
	var meta: Dictionary = forge_meta(region_id)
	return {
		"id": region_id, "title": str(meta.get("title", "REGIONAL FORGE")), "subtitle": str(meta.get("subtitle", "")),
		"keeper": str(meta.get("keeper", "Smith")), "theme": str(meta.get("theme", "lantern")),
		"layout": str(meta.get("layout", "anvil_rows")), "accent": meta.get("accent", Color(1.0, 0.62, 0.28)),
		"description": str(meta.get("description", "")), "flavor": str(meta.get("flavor", "")),
	}
