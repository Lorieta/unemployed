class_name RegionAtlas
extends RefCounted

## The connected world of Elder Sigil. Every region is a standalone open map
## joined to its neighbours by physical waygate portals. Routes are symmetric;
## `atlas_pos` places each region on the world atlas.

const MAP_SIZE := 176.0
const WORLD_SEED := 7041

## Ten realms, each spanning one ten-level band (0–10, 10–20 … 90–100).
## Every realm has four sub-locations: Main City, Normal Field, Deep Field &
## Dungeons, and the Sigil Sanctuary. The two legacy profiles (vault, sunscar)
## remain in PROFILES for old saves and bestiary data but are not part of the
## active realm order.
const REGION_ORDER := [
	"hearthmere", "furrows", "tideglass", "whisperwood", "greyspire",
	"frostspine", "cinder", "barrows", "skyhold", "crown",
]

const REALM_BANDS := [
	Vector2i(0, 10), Vector2i(10, 20), Vector2i(20, 30), Vector2i(30, 40),
	Vector2i(40, 50), Vector2i(50, 60), Vector2i(60, 70), Vector2i(70, 80),
	Vector2i(80, 90), Vector2i(90, 100),
]

const SUBLOCATIONS := ["city", "field", "depths", "sanctuary"]
const SUB_NAMES := {
	"city": "Main City",
	"field": "Normal Field",
	"depths": "Deep Field & Dungeons",
	"sanctuary": "Sigil Sanctuary",
}

## Symmetric sub-location routes inside a realm.
const SUB_ROUTES := {
	"city": ["field"],
	"field": ["city", "depths", "sanctuary"],
	"depths": ["field", "sanctuary"],
	"sanctuary": ["field", "depths"],
}

const PROFILES := {
	"hearthmere": {
		"name": "Hearthmere", "subtitle": "The Lantern Town & the Three Roads", "level": 1,
		"biome": "highland", "landform": "valley", "weather": "clear",
		"environment": {"name": "Lantern Roads", "mechanic": "Hearth-Lantern Warmth", "summary": "Nine warm roadside lanterns along the three roads mend the weary and grant a warding glow."},
		"sky": Color(0.35, 0.52, 0.78), "fog": Color(0.69, 0.72, 0.69),
		"ground": Color(0.30, 0.39, 0.24), "accent": Color(1.0, 0.72, 0.34),
		"town": "Hearthmere", "town_style": "timber",
		"monsters": ["wick_moth", "bramblehog", "hollow_scarecrow"],
		"elite": "lantern_revenant", "elite_name": "The Lantern Revenant",
		"boss": "briar_warden", "boss_name": "The Briar Warden", "boss_pos": Vector2(0, -30),
		"materials": ["hearth_herb", "plains_grain", "sheep_wool"],
		"dungeon": "The Under-Reach",
		"dungeons": [
			{"id": "under_reach", "name": "The Under-Reach", "theme": 0, "floors": 2, "level": 1, "boss": "briar_warden", "key": ""},
			{"id": "lantern_ossuary", "name": "The Lantern Ossuary", "theme": 7, "floors": 2, "level": 3, "boss": "lantern_revenant", "key": "sealed_key|The Ember Key|A bronze key warmed by the Cinder Wastes."},
		],
		"landmarks": [
			["north_cairn", "The Northwind Cairn", -46, -52],
			["east_watch", "The Broken Watchtower", 52, -40],
			["south_spring", "The Singing Spring", 38, 48],
			["west_grove", "The Old Pilgrim Tree", -50, 44],
			["sunrise_shrine", "The Lantern Wayshrine", 58, 18],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Traveller's Stash", "x": -56, "z": 58, "requires": ""},
			{"id": "old_well_cache", "title": "The Old Well Cache", "x": 62, "z": -58, "requires": "level:3"},
		],
		"seed": 1101, "atlas_pos": Vector2(0.5, 0.62),
	},
	"furrows": {
		"name": "The Golden Furrows", "subtitle": "Farm Roads, Windbreaks & the Turning Mill", "level": 1,
		"biome": "farmland", "landform": "terraces", "weather": "sun_shower",
		"environment": {"name": "Golden Wheatfields", "mechanic": "Harvest Tailwind", "summary": "Wind-swept wheat, turning mills and harvest windrows grant a swift tailwind and a sheaf of grain."},
		"sky": Color(0.50, 0.69, 0.88), "fog": Color(0.85, 0.77, 0.56),
		"ground": Color(0.57, 0.49, 0.24), "accent": Color(0.98, 0.80, 0.34),
		"town": "Millcross", "town_style": "farm",
		"monsters": ["golden_shrike", "harvest_effigy", "granary_gnawer"],
		"elite": "threshing_reaper", "elite_name": "The Threshing Reaper",
		"boss": "harvest_tyrant", "boss_name": "The Harvest Tyrant", "boss_pos": Vector2(0, -30),
		"materials": ["plains_grain", "sheep_wool", "windmill_iron", "apple_honey"],
		"dungeon": "The Sunken Granary",
		"dungeons": [
			{"id": "sunken_granary", "name": "The Sunken Granary", "theme": 10, "floors": 2, "level": 2, "boss": "harvest_tyrant", "key": ""},
			{"id": "mill_catacomb", "name": "The Mill-Cellar", "theme": 0, "floors": 2, "level": 4, "boss": "threshing_reaper", "key": "item|millwright_key|The Millwright's Key|Wrought from a broken mill gear."},
		],
		"landmarks": [
			["north_marker", "The Wind-Cut Cairn", -52, -44],
			["east_ruin", "Millwright's Lookout", 54, -34],
			["south_spring", "The Orchard Spring", 44, 50],
			["west_grove", "The Old Boundary Oak", -54, 42],
			["mill_ruin", "The Turning Mill", 60, 4],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Gleaner's Cache", "x": -60, "z": 60, "requires": ""},
			{"id": "hollow_stump", "title": "The Hollow Stump", "x": -62, "z": -60, "requires": "level:4"},
		],
		"seed": 2202, "atlas_pos": Vector2(0.72, 0.55),
	},
	"tideglass": {
		"name": "Tideglass Coast", "subtitle": "Salt Cliffs, Wreckers' Strand & the Moon Tide", "level": 2,
		"biome": "coast", "landform": "shore", "weather": "sun_shower",
		"environment": {"name": "Moon-Tide Shore", "mechanic": "Moon-Tide Pearls", "summary": "The sea breathes with the moon; luminous tide pools and pearls grant grace and speed."},
		"sky": Color(0.36, 0.66, 0.82), "fog": Color(0.60, 0.77, 0.80),
		"ground": Color(0.47, 0.49, 0.39), "accent": Color(0.42, 0.87, 0.96),
		"town": "Saltmere", "town_style": "coastal",
		"monsters": ["saltglass_crab", "moon_tide_jelly", "tideglass_siren"],
		"elite": "wreckers_gale", "elite_name": "The Wrecker's Gale",
		"boss": "moon_tide_wraith", "boss_name": "The Moon-Tide Wraith", "boss_pos": Vector2(0, -30),
		"materials": ["tide_pearl", "salt_crystal", "kelp_silk"],
		"dungeon": "The Drowned Bell Caves",
		"dungeons": [
			{"id": "bell_caves", "name": "The Drowned Bell Caves", "theme": 6, "floors": 2, "level": 2, "boss": "moon_tide_wraith", "key": ""},
			{"id": "wreckers_hollow", "name": "The Wrecker's Hollow", "theme": 6, "floors": 2, "level": 4, "boss": "wreckers_gale", "key": "level:4"},
		],
		"landmarks": [
			["north_marker", "The Moon-Tide Bell", -52, -46],
			["east_ruin", "The Wrecker's Watch", 54, -32],
			["south_spring", "The Saltglass Spring", 42, 50],
			["west_grove", "The Drowned Orchard", -54, 40],
			["moon_ring", "The Moon-Tide Ring", 58, 22],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Smuggler's Cache", "x": -58, "z": 60, "requires": ""},
			{"id": "tide_pool_cache", "title": "The Tide-Pool Cache", "x": 62, "z": -60, "requires": "material:tide_pearl:2"},
		],
		"seed": 9909, "atlas_pos": Vector2(0.18, 0.42),
	},
	"whisperwood": {
		"name": "The Whisperwood", "subtitle": "Old Growth, Lantern Glades & the Fae Ring", "level": 3,
		"biome": "enchanted_forest", "landform": "forest_basin", "weather": "cloudy",
		"environment": {"name": "Lantern Glades", "mechanic": "Spore Blooms", "summary": "Glowing spore groves in the old growth grant a veil of spores, a fae step and healing dew."},
		"sky": Color(0.15, 0.34, 0.36), "fog": Color(0.30, 0.50, 0.43),
		"ground": Color(0.13, 0.30, 0.20), "accent": Color(0.42, 0.97, 0.78),
		"town": "Mosslight Hamlet", "town_style": "moss",
		"monsters": ["foxglove_trickster", "lantern_owl", "mossback_tortoise"],
		"elite": "rootbound_knight", "elite_name": "The Rootbound Knight",
		"boss": "elder_briar", "boss_name": "The Elder Briar", "boss_pos": Vector2(0, -30),
		"materials": ["whisper_spore", "fae_dew", "elder_bark"],
		"dungeon": "The Moss-Crowned Vault",
		"dungeons": [
			{"id": "moss_vault", "name": "The Moss-Crowned Vault", "theme": 7, "floors": 2, "level": 3, "boss": "elder_briar", "key": ""},
			{"id": "fae_barrow", "name": "The Fae Barrow", "theme": 0, "floors": 3, "level": 5, "boss": "rootbound_knight", "key": "discovery:whisperwood:fae_ring"},
		],
		"landmarks": [
			["north_marker", "The Moonmoss Cairn", -56, -42],
			["east_ruin", "The Fae Ring", 54, -38],
			["south_spring", "The Singing Spring", 42, 52],
			["west_grove", "The Elder Root", -58, 36],
			["hidden_dell", "The Lantern Dell", -62, -6],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Sporekeeper's Cache", "x": 58, "z": 60, "requires": ""},
			{"id": "fae_cache", "title": "The Fae Cache", "x": -60, "z": 62, "requires": "item:fae_dew:2"},
		],
		"seed": 4404, "atlas_pos": Vector2(0.28, 0.30),
	},
	"greyspire": {
		"name": "Greyspire March", "subtitle": "The Causeway & the Old Keep", "level": 4,
		"biome": "kingdom", "landform": "ridge", "weather": "cloudy",
		"environment": {"name": "The Old Causeway", "mechanic": "Signal Braziers", "summary": "Light the four causeway braziers to rally the Northwatch; three flames together summon a muster."},
		"sky": Color(0.40, 0.49, 0.67), "fog": Color(0.49, 0.54, 0.62),
		"ground": Color(0.32, 0.35, 0.33), "accent": Color(0.66, 0.80, 1.0),
		"town": "Northwatch", "town_style": "stone",
		"monsters": ["causeway_raven", "causeway_sentry", "tattered_banner"],
		"elite": "oathless_captain", "elite_name": "The Oathless Captain",
		"boss": "dead_king", "boss_name": "The Keep's Dead King", "boss_pos": Vector2(0, -30),
		"materials": ["keep_steel", "banner_cloth", "crypt_mortar"],
		"dungeon": "The King's Road Catacombs",
		"dungeons": [
			{"id": "kings_catacombs", "name": "The King's Road Catacombs", "theme": 8, "floors": 2, "level": 4, "boss": "dead_king", "key": ""},
			{"id": "keep_gaol", "name": "The Keep Gaol", "theme": 8, "floors": 2, "level": 6, "boss": "oathless_captain", "key": "item:keep_steel:2"},
		],
		"landmarks": [
			["north_marker", "The Broken Standard", -50, -48],
			["east_ruin", "Northwatch Beacon", 54, -36],
			["south_spring", "The Causeway Shrine", 44, 48],
			["west_grove", "The Fallen Courtyard", -54, 40],
			["keep_hall", "The Old Keep Hall", 58, 8],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Sentry's Cache", "x": -60, "z": 58, "requires": ""},
			{"id": "armory_cache", "title": "The Sealed Armory", "x": 62, "z": -58, "requires": "level:6"},
		],
		"seed": 3303, "atlas_pos": Vector2(0.62, 0.24),
	},
	"cinder": {
		"name": "The Cinder Wastes", "subtitle": "The Ember Barrens & Glassed Crater", "level": 5,
		"biome": "volcanic", "landform": "caldera", "weather": "storm",
		"environment": {"name": "Ember Caldera", "mechanic": "Ember Vents", "summary": "Cross an ember vent to trigger its eruption, gaining an Ember Surge of power and volcanic slag."},
		"sky": Color(0.48, 0.20, 0.12), "fog": Color(0.57, 0.27, 0.18),
		"ground": Color(0.25, 0.13, 0.10), "accent": Color(1.0, 0.44, 0.19),
		"town": "Ashen Rest", "town_style": "basalt",
		"monsters": ["cinderhound", "ash_imp", "slag_beetle"],
		"elite": "cinder_colossus", "elite_name": "The Cinder Colossus",
		"boss": "ember_tyrant", "boss_name": "The Ember Tyrant", "boss_pos": Vector2(0, -30),
		"materials": ["cinder_slag", "ember_bloom", "obsidian_shard"],
		"dungeon": "The Furnace Below",
		"dungeons": [
			{"id": "furnace_below", "name": "The Furnace Below", "theme": 1, "floors": 2, "level": 5, "boss": "ember_tyrant", "key": ""},
			{"id": "glassfall_vent", "name": "The Glassfall Vent", "theme": 1, "floors": 3, "level": 7, "boss": "cinder_colossus", "key": "material:obsidian_shard:3"},
		],
		"landmarks": [
			["north_marker", "The Ashen Needle", -52, -46],
			["east_ruin", "The Glassfall Crater", 54, -34],
			["south_spring", "The Warmstone Basin", 44, 48],
			["west_grove", "The Charred Colossus", -54, 40],
			["ember_forge", "The Cold Ember Forge", -58, 4],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Scorched Cache", "x": -60, "z": 58, "requires": ""},
			{"id": "vent_cache", "title": "The Vent Cache", "x": 60, "z": -60, "requires": "level:7"},
		],
		"seed": 6606, "atlas_pos": Vector2(0.84, 0.36),
	},
	"vault": {
		"name": "The Moss-Crowned Vault", "subtitle": "Rootbound Reliquaries & Drowned Halls", "level": 5,
		"biome": "ancient_ruins", "landform": "sunken_ruin", "weather": "rain",
		"environment": {"name": "Rootbound Ruins", "mechanic": "Reliquary Glyphs", "summary": "Step onto rune daises among the drowned halls to wake a glyph and claim reliquary blessings and relics."},
		"sky": Color(0.13, 0.22, 0.24), "fog": Color(0.28, 0.43, 0.37),
		"ground": Color(0.23, 0.31, 0.27), "accent": Color(0.56, 0.92, 0.74),
		"town": "Rootward Camp", "town_style": "ruin",
		"monsters": ["reliquary_golem", "drowned_acolyte", "root_crawler"],
		"elite": "rootbound_acolyte", "elite_name": "The Rootbound Acolyte",
		"boss": "rimebound_reliquary", "boss_name": "The Rimebound Reliquary", "boss_pos": Vector2(0, -30),
		"materials": ["root_copper", "reliquary_shard", "drowned_amber"],
		"dungeon": "The Drowned Reliquary",
		"dungeons": [
			{"id": "drowned_reliquary", "name": "The Drowned Reliquary", "theme": 6, "floors": 2, "level": 5, "boss": "rimebound_reliquary", "key": ""},
			{"id": "rootbound_deep", "name": "The Rootbound Deep", "theme": 7, "floors": 3, "level": 8, "boss": "rootbound_acolyte", "key": "discovery:vault:reliquary_door"},
		],
		"landmarks": [
			["north_marker", "The Rootbound Seal", -54, -44],
			["east_ruin", "The Drowned Watch", 54, -36],
			["south_spring", "The Silted Font", 42, 50],
			["west_grove", "The Reliquary Door", -56, 38],
			["sunken_altar", "The Sunken Altar", 60, 2],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Silted Cache", "x": 60, "z": 60, "requires": ""},
			{"id": "reliquary_cache", "title": "The Reliquary Cache", "x": -62, "z": -58, "requires": "key:sealed_key"},
		],
		"seed": 5505, "atlas_pos": Vector2(0.40, 0.18),
	},
	"barrows": {
		"name": "The Ashen Barrows", "subtitle": "Barrow Roads, Cairn Fields & Frost Graves", "level": 7,
		"biome": "haunted_moor", "landform": "moor", "weather": "rain",
		"environment": {"name": "Cairn Fields", "mechanic": "Barrow Wisps", "summary": "Wisps circle the five cairn shrines across the moor, granting a ghostly favor and grave-moss relics."},
		"sky": Color(0.28, 0.34, 0.46), "fog": Color(0.45, 0.52, 0.60),
		"ground": Color(0.28, 0.30, 0.29), "accent": Color(0.63, 0.87, 1.0),
		"town": "Lantern's End", "town_style": "barrow",
		"monsters": ["cairn_wight", "grave_moth", "moor_hound"],
		"elite": "cairn_champion", "elite_name": "The Cairn Champion",
		"boss": "barrow_king", "boss_name": "The Barrow King", "boss_pos": Vector2(0, -30),
		"materials": ["grave_silver", "cairn_bone", "frost_moss"],
		"dungeon": "The Nine Kings' Tomb",
		"dungeons": [
			{"id": "nine_kings", "name": "The Nine Kings' Tomb", "theme": 2, "floors": 3, "level": 7, "boss": "barrow_king", "key": ""},
			{"id": "mourners_crypt", "name": "The Mourner's Crypt", "theme": 8, "floors": 2, "level": 9, "boss": "cairn_champion", "key": "level:8"},
		],
		"landmarks": [
			["north_marker", "The Ninefold Cairn", -54, -46],
			["east_ruin", "The Kingless Watch", 54, -36],
			["south_spring", "The Pale Spring", 42, 50],
			["west_grove", "The Mourner's Stone", -56, 40],
			["kings_barrow", "The King's Barrow", 60, 4],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Grave-Goods Cache", "x": -60, "z": 58, "requires": ""},
			{"id": "kings_cache", "title": "The King's Cache", "x": 62, "z": -58, "requires": "item:cairn_bone:3"},
		],
		"seed": 7707, "atlas_pos": Vector2(0.64, 0.12),
	},
	"frostspine": {
		"name": "Frostspine Range", "subtitle": "Glacier Pass, Snow Lotus Gardens & the High Refuge", "level": 6,
		"biome": "alpine", "landform": "peaks", "weather": "cloudy",
		"environment": {"name": "Glacier Pass", "mechanic": "Thermal Springs & Glacier Ice", "summary": "Warm springs restore and ward against the cold, while glossy ice patches grant a gliding surge."},
		"sky": Color(0.46, 0.64, 0.82), "fog": Color(0.73, 0.82, 0.91),
		"ground": Color(0.58, 0.67, 0.72), "accent": Color(0.64, 0.9, 1.0),
		"town": "Coldharbor", "town_style": "snow",
		"monsters": ["snowback_yeti", "rime_wisp", "glacier_wolf"],
		"elite": "glacier_wraith", "elite_name": "The Glacier Wraith",
		"boss": "blueglass_leviathan", "boss_name": "The Blueglass Leviathan", "boss_pos": Vector2(0, -30),
		"materials": ["frost_shard", "snow_lotus", "mammoth_ivory"],
		"dungeon": "The Blueglass Glacier",
		"dungeons": [
			{"id": "blueglass", "name": "The Blueglass Glacier", "theme": 2, "floors": 2, "level": 6, "boss": "blueglass_leviathan", "key": ""},
			{"id": "mammoth_icehouse", "name": "The Mammoth Icehouse", "theme": 2, "floors": 3, "level": 8, "boss": "glacier_wraith", "key": "material:frost_shard:2"},
		],
		"landmarks": [
			["north_marker", "The Blueglass Cairn", -52, -46],
			["east_ruin", "The High Pass Beacon", 54, -36],
			["south_spring", "The Snow Lotus Pool", 42, 50],
			["west_grove", "The Mammoth Gate", -56, 38],
			["high_refuge", "The High Refuge", 58, 6],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Frozen Cache", "x": -60, "z": 58, "requires": ""},
			{"id": "glacier_cache", "title": "The Glacier Cache", "x": 62, "z": -58, "requires": "level:8"},
		],
		"seed": 10110, "atlas_pos": Vector2(0.78, 0.18),
	},
	"sunscar": {
		"name": "The Sunscar Expanse", "subtitle": "Glass Dunes, Buried Steps & the Red Oasis", "level": 6,
		"biome": "desert", "landform": "dunes", "weather": "clear",
		"environment": {"name": "Glass Dunes", "mechanic": "Oasis & Sunstrider", "summary": "Oases restore the traveller; sun-scorched dune crests grant the fleet-footed Sunstrider boon."},
		"sky": Color(0.84, 0.51, 0.3), "fog": Color(0.91, 0.70, 0.45),
		"ground": Color(0.66, 0.42, 0.22), "accent": Color(1.0, 0.69, 0.34),
		"town": "Suncleft", "town_style": "sandstone",
		"monsters": ["glass_scarab", "dune_asp", "mirage_djinn"],
		"elite": "dune_tyrant", "elite_name": "The Dune Tyrant",
		"boss": "glass_pharaoh", "boss_name": "The Glass Pharaoh", "boss_pos": Vector2(0, -30),
		"materials": ["sun_glass", "desert_spice", "amber_resin"],
		"dungeon": "The Buried Sun Temple",
		"dungeons": [
			{"id": "sun_temple", "name": "The Buried Sun Temple", "theme": 3, "floors": 2, "level": 6, "boss": "glass_pharaoh", "key": ""},
			{"id": "glass_pharaoh", "name": "The Glass Pharaoh's Tomb", "theme": 3, "floors": 3, "level": 9, "boss": "dune_tyrant", "key": "discovery:sunscar:red_oasis"},
		],
		"landmarks": [
			["north_marker", "The Sunken Obelisk", -54, -46],
			["east_ruin", "The Glass Dune Crown", 54, -36],
			["south_spring", "The Red Oasis", 42, 50],
			["west_grove", "The Buried Caravan", -56, 38],
			["sun_gate", "The Sun Gate", 60, 8],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Caravan Cache", "x": -60, "z": 58, "requires": ""},
			{"id": "dune_cache", "title": "The Glass Dune Cache", "x": 60, "z": -60, "requires": "item:sun_glass:2"},
		],
		"seed": 11111, "atlas_pos": Vector2(0.86, 0.62),
	},
	"skyhold": {
		"name": "The Aether Steps", "subtitle": "Floating Isles, Wind Shrines & the Storm Citadel", "level": 9,
		"biome": "sky_isles", "landform": "rift_island", "weather": "storm",
		"environment": {"name": "Floating Isles", "mechanic": "Wind Currents", "summary": "Ride the wind-current rings between the floating isles, gaining Skybound speed and a leaping gust."},
		"sky": Color(0.31, 0.54, 0.84), "fog": Color(0.68, 0.79, 0.90),
		"ground": Color(0.37, 0.45, 0.46), "accent": Color(0.66, 0.87, 1.0),
		"town": "Cloudrest", "town_style": "aether",
		"monsters": ["storm_harpy", "aether_serpent", "cloud_sprite"],
		"elite": "storm_acolyte", "elite_name": "The Storm Acolyte",
		"boss": "stormward_colossus", "boss_name": "The Stormward Colossus", "boss_pos": Vector2(0, -30),
		"materials": ["sky_feather", "cloud_crystal", "aether_dust"],
		"dungeon": "The Stormglass Observatory",
		"dungeons": [
			{"id": "stormglass", "name": "The Stormglass Observatory", "theme": 4, "floors": 2, "level": 9, "boss": "stormward_colossus", "key": ""},
			{"id": "windward_spire", "name": "The Windward Spire", "theme": 4, "floors": 3, "level": 10, "boss": "ashen_sovereign", "key": "item:sky_feather:3"},
		],
		"landmarks": [
			["north_marker", "The Aether Compass", -54, -46],
			["east_ruin", "The Stormward Spire", 54, -36],
			["south_spring", "The Cloudwell", 42, 50],
			["west_grove", "The Broken Skybridge", -56, 38],
			["wind_shrine", "The Wind Shrine", 60, 6],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Skyfarer's Cache", "x": -60, "z": 58, "requires": ""},
			{"id": "storm_cache", "title": "The Storm Cache", "x": 62, "z": -58, "requires": "level:10"},
		],
		"seed": 12112, "atlas_pos": Vector2(0.52, 0.10),
	},
	"crown": {
		"name": "The Hollow Crown", "subtitle": "Blackglass Reach & the Sovereign's Throne", "level": 10,
		"biome": "void", "landform": "rift_island", "weather": "storm",
		"environment": {"name": "Blackglass Reach", "mechanic": "Void Rifts", "summary": "Void rifts among the blackglass monoliths grant Void-Touched power and rare shards of the Crown."},
		"sky": Color(0.12, 0.08, 0.22), "fog": Color(0.27, 0.19, 0.34),
		"ground": Color(0.12, 0.10, 0.18), "accent": Color(0.77, 0.53, 1.0),
		"town": "The Last Vigil", "town_style": "void",
		"monsters": ["null_stalker", "hollow_herald", "obsidian_sentinel"],
		"elite": "crown_herald", "elite_name": "The Crown Herald",
		"boss": "ashen_sovereign", "boss_name": "The Ashen Sovereign", "boss_pos": Vector2(0, -30),
		"materials": ["void_obsidian", "crown_ash", "sovereign_tear"],
		"dungeon": "The Sovereign's Labyrinth",
		"dungeons": [
			{"id": "sovereigns_labyrinth", "name": "The Sovereign's Labyrinth", "theme": 5, "floors": 3, "level": 10, "boss": "ashen_sovereign", "key": ""},
			{"id": "null_sanctum", "name": "The Null Sanctum", "theme": 5, "floors": 3, "level": 11, "boss": "crown_herald", "key": "boss:barrow_king"},
		],
		"landmarks": [
			["north_marker", "The Shattered Crown", -54, -46],
			["east_ruin", "The Null Beacon", 54, -36],
			["south_spring", "The Echoing Pit", 42, 50],
			["west_grove", "The Last Pilgrim", -56, 38],
			["throne_gate", "The Throne Gate", 60, 6],
		],
		"caches": [
			{"id": "buried_cache", "title": "The Usurper's Cache", "x": -60, "z": 58, "requires": ""},
			{"id": "crown_cache", "title": "The Crown Cache", "x": 62, "z": -58, "requires": "boss:barrow_king"},
		],
		"seed": 8808, "atlas_pos": Vector2(0.68, 0.04),
	},
}

## Each realm's Sigil Sanctuary is guarded by its own colossal guardian: a
## new, realm-themed boss variant (dungeon bosses keep their old variants).
const COLOSSALS := {
	"hearthmere": {"variant": "briar_colossus", "name": "The Briar Colossus", "style": "briar"},
	"furrows": {"variant": "harvest_colossus", "name": "The Harvest Colossus", "style": "harvest"},
	"tideglass": {"variant": "tide_colossus", "name": "The Tide Colossus", "style": "tide"},
	"whisperwood": {"variant": "root_colossus", "name": "The Root Colossus", "style": "root"},
	"greyspire": {"variant": "watch_colossus", "name": "The Watch Colossus", "style": "watch"},
	"frostspine": {"variant": "frost_colossus", "name": "The Frost Colossus", "style": "frost"},
	"cinder": {"variant": "inferno_colossus", "name": "The Inferno Colossus", "style": "inferno"},
	"barrows": {"variant": "barrow_colossus", "name": "The Barrow Colossus", "style": "barrow"},
	"skyhold": {"variant": "storm_colossus", "name": "The Storm Colossus", "style": "storm"},
	"crown": {"variant": "crown_colossus", "name": "The Crown Colossus", "style": "crown"},
}

## Symmetric route graph among the ten realms. Every physical waygate in a
## Main City leads to its listed neighbour's Main City.
const ROUTES := {
	"hearthmere": ["furrows", "whisperwood", "tideglass"],
	"furrows": ["hearthmere", "greyspire", "cinder"],
	"tideglass": ["hearthmere", "cinder"],
	"whisperwood": ["hearthmere", "greyspire", "cinder"],
	"greyspire": ["furrows", "whisperwood", "barrows", "frostspine"],
	"frostspine": ["greyspire", "barrows", "skyhold"],
	"cinder": ["furrows", "tideglass", "whisperwood", "barrows"],
	"barrows": ["greyspire", "cinder", "frostspine", "skyhold", "crown"],
	"skyhold": ["barrows", "frostspine", "crown"],
	"crown": ["skyhold", "barrows"],
}

static func profile(region_id: String) -> Dictionary:
	var base: Dictionary = (PROFILES.get(region_id, PROFILES["hearthmere"]) as Dictionary).duplicate(true)
	if not base.has("colossal") and COLOSSALS.has(region_id):
		var col: Dictionary = COLOSSALS[region_id]
		base["colossal"] = str(col.get("variant", ""))
		base["colossal_name"] = str(col.get("name", "The Colossal Guardian"))
		base["colossal_style"] = str(col.get("style", ""))
	return base

static func routes(region_id: String) -> Array:
	return ROUTES.get(region_id, [])

static func region_ids() -> Array:
	return REGION_ORDER.duplicate()

static func loot_region_id(region_id: String) -> String:
	match region_id:
		"cinder":
			return "cinder_wastes"
		"crown":
			return "hollow_crown"
	return region_id

static func dungeon_def(region_id: String, dungeon_id: String) -> Dictionary:
	var dungeons: Array = profile(region_id).get("dungeons", [])
	for entry in dungeons:
		if str(entry.get("id", "")) == dungeon_id:
			return entry
	return dungeons[0] if not dungeons.is_empty() else {}

static func gate_position(region_id: String, destination: String) -> Vector3:
	var neighbors: Array = routes(region_id)
	var index := neighbors.find(destination)
	if index < 0:
		return Vector3(0.0, 0.0, -76.0)
	var angle := TAU * float(index) / maxf(float(neighbors.size()), 1.0) - PI * 0.5
	return Vector3(cos(angle) * 76.0, 0.0, sin(angle) * 76.0)

static func realm_index(region_id: String) -> int:
	return REGION_ORDER.find(region_id)

static func is_active_realm(region_id: String) -> bool:
	return REGION_ORDER.has(region_id)

## Level band (low, high) for a realm, e.g. hearthmere → (0, 10).
static func realm_band(region_id: String) -> Vector2i:
	var idx := REGION_ORDER.find(region_id)
	if idx < 0:
		return Vector2i(0, 10)
	return REALM_BANDS[clampi(idx, 0, REALM_BANDS.size() - 1)]

static func level_range_text(region_id: String) -> String:
	var band := realm_band(region_id)
	return "Lv %d–%d" % [band.x, band.y]

static func is_sub_location(sub: String) -> bool:
	return SUBLOCATIONS.has(sub)

static func sub_routes(sub: String) -> Array:
	return SUB_ROUTES.get(sub, [])

static func sub_display_name(region_id: String, sub: String) -> String:
	var base := profile(region_id)
	var realm_name := str(base.get("base_name", base.get("name", region_id)))
	match sub:
		"city":
			return "%s · %s" % [str(base.get("town", realm_name)), "Main City of " + realm_name]
		"field":
			return "%s · %s" % [realm_name, "Normal Field"]
		"depths":
			return "%s · %s" % [realm_name, "Deep Field & Dungeons"]
		"sanctuary":
			return "%s · %s" % [realm_name, "Sigil Sanctuary"]
	return realm_name

## Returns a profile copy tuned for a realm's sub-location: same realm
## identity and monsters, with a distinct sky/fog/ground mood and subtitle.
static func sub_profile(region_id: String, sub: String) -> Dictionary:
	var base: Dictionary = profile(region_id).duplicate(true)
	var s := sub if SUBLOCATIONS.has(sub) else "city"
	var realm_name := str(base.get("name", region_id))
	base["sub"] = s
	base["sub_name"] = str(SUB_NAMES[s])
	base["base_name"] = realm_name
	var env: Dictionary = base.get("environment", {}).duplicate(true)
	var env_name := str(env.get("name", realm_name))
	var accent: Color = base.get("accent", Color.WHITE)
	var sky: Color = base.get("sky", Color(0.35, 0.52, 0.78))
	var fog: Color = base.get("fog", Color(0.7, 0.72, 0.7))
	var ground: Color = base.get("ground", Color(0.3, 0.35, 0.3))
	match s:
		"city":
			base["subtitle"] = "%s · %s · Safe Haven" % [str(base.get("town", "Settlement")), "Main City"]
			base["sky"] = sky.lerp(Color(0.42, 0.36, 0.3), 0.18).lightened(0.04)
			base["fog"] = fog.lerp(accent, 0.08)
			env["summary"] = "The safe heart of %s: guild board, forge, wayfarer's inn, waystone and the sub-location gates. %s" % [realm_name, str(env.get("summary", ""))]
		"field":
			base["subtitle"] = "%s · Normal Field" % realm_name
			env["name"] = "%s Field" % env_name
			env["summary"] = "Wild country beyond the town walls: roaming packs, gathering nodes, landmarks and concealed caches. %s" % str(env.get("summary", ""))
		"depths":
			base["subtitle"] = "%s · Deep Field & Dungeons" % realm_name
			base["sky"] = sky.darkened(0.5).lerp(accent.darkened(0.72), 0.25)
			base["fog"] = fog.darkened(0.45).lerp(accent.darkened(0.6), 0.2)
			base["ground"] = ground.darkened(0.28).lerp(accent.darkened(0.65), 0.12)
			env["name"] = "The Deep %s" % env_name
			env["mechanic"] = "%s Depths" % str(env.get("mechanic", "Deep Currents"))
			env["summary"] = "A shadowed frontier of the realm: the regional elite prowls here beside both dungeon gates. %s" % str(env.get("summary", ""))
		"sanctuary":
			base["subtitle"] = "%s · Sigil Sanctuary" % realm_name
			base["sky"] = sky.darkened(0.62).lerp(accent.darkened(0.55), 0.32)
			base["fog"] = fog.darkened(0.55).lerp(accent.darkened(0.35), 0.35)
			base["ground"] = ground.darkened(0.4).lerp(accent.darkened(0.6), 0.2)
			env["name"] = "%s Sigil Grounds" % env_name
			env["mechanic"] = "%s Sigil" % str(env.get("mechanic", "Guardian Sigil"))
			env["summary"] = "The core of the realm: the colossal guardian holds the arena before the realm's Elder Sigil. %s" % str(env.get("summary", ""))
	base["environment"] = env
	return base

## Sub-location gate positions around the rim; symmetric per location so the
## return gate always sits where arrivals expect it.
static func sub_gate_position(sub: String, target_sub: String) -> Vector3:
	# The Sigil Sanctuary has its own forecourt east of the maze: the field
	# gate stands directly east of the maze mouth, the dungeon gate south-east
	# of the forecourt steps. Placed on the central sanctuary axis (z = -30).
	if sub == "sanctuary":
		match target_sub:
			"field": return Vector3(58.0, 0.0, -30.0)
			"depths": return Vector3(58.0, 0.0, -18.0)
		return Vector3(58.0, 0.0, -30.0)
	var neighbors: Array = SUB_ROUTES.get(sub, [])
	var index := neighbors.find(target_sub)
	if index < 0:
		return Vector3(0.0, 0.0, -64.0)
	var count := maxf(float(neighbors.size()), 1.0)
	var phase := -PI * 0.5
	match sub:
		"field": phase = PI * 0.5
		"depths": phase = PI * 0.25
		"sanctuary": phase = -PI * 0.25
	var angle := TAU * float(index) / count + phase
	return Vector3(cos(angle) * 64.0, 0.0, sin(angle) * 64.0)

## Parses either "hearthmere" (realm → city), "hearthmere:field", or a bare
## sub-location name resolved against `context_region`.
static func parse_destination(destination: String, context_region := "") -> Dictionary:
	var text := destination.strip_edges()
	if text.contains(":"):
		var parts := text.split(":", true, 1)
		var reg := str(parts[0])
		var sub := str(parts[1]) if parts.size() > 1 else "city"
		if not is_active_realm(reg):
			reg = context_region if is_active_realm(context_region) else "hearthmere"
		if not is_sub_location(sub):
			sub = "city"
		return {"region": reg, "sub": sub, "key": destination_key(reg, sub)}
	if is_active_realm(text):
		return {"region": text, "sub": "city", "key": destination_key(text, "city")}
	if is_sub_location(text):
		var reg2 := context_region if is_active_realm(context_region) else "hearthmere"
		return {"region": reg2, "sub": text, "key": destination_key(reg2, text)}
	return {"region": "", "sub": "", "key": destination}

static func destination_key(region_id: String, sub: String) -> String:
	return region_id if sub == "city" or sub.is_empty() else "%s:%s" % [region_id, sub]

static func destination_label(destination: String, context_region := "") -> String:
	var parsed := parse_destination(destination, context_region)
	var reg := str(parsed.get("region", ""))
	if reg.is_empty():
		return destination
	var sub := str(parsed.get("sub", "city"))
	if sub == "city":
		return str(profile(reg).get("name", reg))
	return sub_display_name(reg, sub)
