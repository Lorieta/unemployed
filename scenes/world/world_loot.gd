class_name WorldLoot
extends RefCounted

## Regional materials, craftable gear and loot rolls for the Elder Sigil world.
## Materials and world gear live outside the legacy satchel/library so the old
## Verdant Reach run data stays untouched.

const MATERIALS := {
	# Hearthmere
	"hearth_herb": {
		"name": "Moonlit Thistle", "tier": 1, "region": "hearthmere", "value": 9,
		"desc": "A silver-veined herb that closes its leaves when shouted at.",
	},
	"plains_grain": {
		"name": "Golden Barley", "tier": 1, "region": "hearthmere", "value": 7,
		"desc": "Fat heads of barley from the terraces above the Lantern Town.",
	},
	"sheep_wool": {
		"name": "Shepherd's Wool", "tier": 1, "region": "hearthmere", "value": 10,
		"desc": "Thick, rain-shedding fleece gathered from the hill flocks.",
	},
	# Whisperwood
	"whisper_spore": {
		"name": "Whisper Spores", "tier": 1, "region": "whisperwood", "value": 14,
		"desc": "Luminous mushroom dust that hums faintly in a closed hand.",
	},
	"fae_dew": {
		"name": "Fae Dew", "tier": 2, "region": "whisperwood", "value": 20,
		"desc": "Dew gathered from a faerie ring before the sun can steal it.",
	},
	"elder_bark": {
		"name": "Elder Bark", "tier": 2, "region": "whisperwood", "value": 18,
		"desc": "Bark that falls from the eldest trees only when nobody is watching.",
	},
	# Cinder Wastes
	"cinder_slag": {
		"name": "Cinder Slag", "tier": 2, "region": "cinder_wastes", "value": 22,
		"desc": "Glassy furnace dross, still warm to the glove.",
	},
	"ember_bloom": {
		"name": "Ember Bloom", "tier": 2, "region": "cinder_wastes", "value": 26,
		"desc": "A flower that opens in the heat and burns without being consumed.",
	},
	"obsidian_shard": {
		"name": "Obsidian Shard", "tier": 3, "region": "cinder_wastes", "value": 32,
		"desc": "Black volcanic glass with a razor edge straight from the vent.",
	},
	# Tideglass
	"tide_pearl": {
		"name": "Tide Pearl", "tier": 2, "region": "tideglass", "value": 30,
		"desc": "A pearl that rolls up the beach on the evening tide.",
	},
	"salt_crystal": {
		"name": "Salt Crystal", "tier": 2, "region": "tideglass", "value": 20,
		"desc": "Coarse white crystal scraped from the windward rocks.",
	},
	"kelp_silk": {
		"name": "Kelp Silk", "tier": 3, "region": "tideglass", "value": 36,
		"desc": "Fibrous kelp spun by the tide into a cloth that never rots.",
	},
	# Frostspine
	"frost_shard": {
		"name": "Frost Shard", "tier": 3, "region": "frostspine", "value": 40,
		"desc": "A splinter of blue ice that refuses to melt at any hearth.",
	},
	"snow_lotus": {
		"name": "Snow Lotus", "tier": 3, "region": "frostspine", "value": 44,
		"desc": "It blooms on the highest ledge, facing away from the sun.",
	},
	"mammoth_ivory": {
		"name": "Frozen Ivory", "tier": 3, "region": "frostspine", "value": 38,
		"desc": "Ancient tusk ivory prised from the glacier's slow grip.",
	},
	# Sunscar
	"sun_glass": {
		"name": "Sun Glass", "tier": 3, "region": "sunscar", "value": 46,
		"desc": "Sand fused by desert lightning into a lens that holds daylight.",
	},
	"desert_spice": {
		"name": "Dune Spice", "tier": 3, "region": "sunscar", "value": 30,
		"desc": "A pungent crimson pod that grows only in the lee of shrines.",
	},
	"amber_resin": {
		"name": "Amber Resin", "tier": 4, "region": "sunscar", "value": 52,
		"desc": "Resin from a tree that has been fossilising for an age.",
	},
	# Skyhold
	"sky_feather": {
		"name": "Storm Feather", "tier": 4, "region": "skyhold", "value": 58,
		"desc": "A grey feather crackling with the last storm it flew through.",
	},
	"cloud_crystal": {
		"name": "Cloud Crystal", "tier": 4, "region": "skyhold", "value": 62,
		"desc": "A crystal that grew in the belly of a cloud and weighs nothing.",
	},
	"aether_dust": {
		"name": "Aether Dust", "tier": 4, "region": "skyhold", "value": 66,
		"desc": "Fine dust shaken from the roots of the floating isles.",
	},
	# Hollow Crown
	"void_obsidian": {
		"name": "Void Obsidian", "tier": 4, "region": "hollow_crown", "value": 80,
		"desc": "Black glass that swallows torchlight and gives nothing back.",
	},
	"crown_ash": {
		"name": "Crown Ash", "tier": 4, "region": "hollow_crown", "value": 70,
		"desc": "Cold ash from the braziers of the Hollow Throne.",
	},
	"sovereign_tear": {
		"name": "Sovereign Tear", "tier": 4, "region": "hollow_crown", "value": 110,
		"desc": "A single fused drop of royal glass. It is warm, and it remembers.",
	},
	# Golden Furrows
	"windmill_iron": {"name": "Millwright Iron", "tier": 1, "region": "furrows", "value": 12, "desc": "A clean iron tooth recovered from the old turning mill."},
	"apple_honey": {"name": "Orchard Honey", "tier": 1, "region": "furrows", "value": 10, "desc": "Wild honey scented with the last apples of the valley."},
	# Greyspire March
	"keep_steel": {"name": "Northwatch Steel", "tier": 2, "region": "greyspire", "value": 28, "desc": "A bright sliver of the keep's fallen gate chain."},
	"banner_cloth": {"name": "Keep Banner Cloth", "tier": 2, "region": "greyspire", "value": 24, "desc": "Blue cloth that still bears the old watchword."},
	"crypt_mortar": {"name": "Crypt Mortar", "tier": 2, "region": "greyspire", "value": 20, "desc": "Lime and ash scraped from the old catacomb joints."},
	# Moss-Crowned Vault
	"root_copper": {"name": "Rootbound Copper", "tier": 2, "region": "vault", "value": 26, "desc": "Copper folded around a root that never stopped growing."},
	"reliquary_shard": {"name": "Reliquary Shard", "tier": 3, "region": "vault", "value": 42, "desc": "A green crystal splinter from a sealed ancestor vault."},
	"drowned_amber": {"name": "Drowned Amber", "tier": 3, "region": "vault", "value": 38, "desc": "Resin that set under the flooded reliquary, with a pale root caught inside."},
	# Ashen Barrows
	"grave_silver": {"name": "Grave Silver", "tier": 3, "region": "barrows", "value": 44, "desc": "Silver coins fused together by the cold of a king's tomb."},
	"cairn_bone": {"name": "Cairn Bone", "tier": 3, "region": "barrows", "value": 39, "desc": "A carved fragment left beneath the oldest stone piles."},
	"frost_moss": {"name": "Frost Moss", "tier": 3, "region": "barrows", "value": 35, "desc": "Pale moss that keeps the chill of the nine kings' tomb."},
}

const SLOTS := ["weapon", "armor", "trinket", "ring", "boots"]

const GEAR := {
	# Hearthmere (Tier 1)
	"hearthguard_blade": {
		"name": "Hearthguard Blade", "slot": "weapon", "tier": 1, "region": "hearthmere",
		"bonus": {"power": 4.0, "mitigation": 0.0, "health": 15.0, "mana": 0.0},
		"materials": {"hearth_herb": 2, "plains_grain": 2}, "cost": 60,
		"desc": "A plain soldier's sword, re-tempered for the long road by the Lantern Town forge.",
	},
	"shepherds_mantle": {
		"name": "Shepherd's Mantle", "slot": "armor", "tier": 1, "region": "hearthmere",
		"bonus": {"power": 0.0, "mitigation": 0.015, "health": 30.0, "mana": 0.0},
		"materials": {"sheep_wool": 3}, "cost": 55,
		"desc": "A heavy waxed cloak that has turned a thousand storms off the hills.",
	},
	"lantern_charm": {
		"name": "Lantern Charm", "slot": "trinket", "tier": 1, "region": "hearthmere",
		"bonus": {"power": 1.0, "mitigation": 0.0, "health": 12.0, "mana": 10.0},
		"materials": {"hearth_herb": 2, "sheep_wool": 1}, "cost": 45,
		"desc": "A little brass lantern that keeps a sliver of Hearthmere's warmth with you.",
	},
	# Whisperwood (Tier 1-2)
	"thornwood_bow": {
		"name": "Thornwood Bow", "slot": "weapon", "tier": 1, "region": "whisperwood",
		"bonus": {"power": 5.0, "mitigation": 0.0, "health": 10.0, "mana": 0.0},
		"materials": {"whisper_spore": 2, "elder_bark": 1}, "cost": 70,
		"desc": "Cut from a fallen bough that still leans toward moving prey.",
	},
	"faeweave_cloak": {
		"name": "Fae-Weave Cloak", "slot": "armor", "tier": 2, "region": "whisperwood",
		"bonus": {"power": 0.0, "mitigation": 0.02, "health": 34.0, "mana": 18.0},
		"materials": {"fae_dew": 2, "whisper_spore": 2}, "cost": 120,
		"desc": "Woven where the faerie ring touches the mist. It is always slightly damp.",
	},
	"sporecaller_ring": {
		"name": "Sporecaller Ring", "slot": "ring", "tier": 2, "region": "whisperwood",
		"bonus": {"power": 3.0, "mitigation": 0.0, "health": 0.0, "mana": 22.0},
		"materials": {"whisper_spore": 3, "fae_dew": 1}, "cost": 110,
		"desc": "Mushroom caps set in green bronze. The wearer hears the forest think.",
	},
	# Cinder Wastes (Tier 2)
	"cinderfang_edge": {
		"name": "Cinderfang Edge", "slot": "weapon", "tier": 2, "region": "cinder_wastes",
		"bonus": {"power": 8.0, "mitigation": 0.0, "health": 18.0, "mana": 0.0},
		"materials": {"cinder_slag": 3, "ember_bloom": 1}, "cost": 150,
		"desc": "A blade folded with slag from the Cinder Barrow. It hisses when it drinks.",
	},
	"slagplate_cuirass": {
		"name": "Slagplate Cuirass", "slot": "armor", "tier": 2, "region": "cinder_wastes",
		"bonus": {"power": 0.0, "mitigation": 0.03, "health": 46.0, "mana": 0.0},
		"materials": {"cinder_slag": 4, "obsidian_shard": 1}, "cost": 160,
		"desc": "Layered volcanic plate, rough as a quarry floor and twice as stubborn.",
	},
	"emberstep_boots": {
		"name": "Emberstep Boots", "slot": "boots", "tier": 2, "region": "cinder_wastes",
		"bonus": {"power": 3.0, "mitigation": 0.01, "health": 22.0, "mana": 0.0},
		"materials": {"ember_bloom": 2, "cinder_slag": 2}, "cost": 120,
		"desc": "The soles never quite cool. Cold ground complains when you cross it.",
	},
	# Tideglass (Tier 2-3)
	"tidecaller_trident": {
		"name": "Tidecaller Trident", "slot": "weapon", "tier": 2, "region": "tideglass",
		"bonus": {"power": 9.0, "mitigation": 0.0, "health": 0.0, "mana": 15.0},
		"materials": {"tide_pearl": 2, "salt_crystal": 2}, "cost": 170,
		"desc": "Three prongs of salt-white coral that hum when the tide turns.",
	},
	"kelpwoven_robe": {
		"name": "Kelpwoven Robe", "slot": "armor", "tier": 3, "region": "tideglass",
		"bonus": {"power": 0.0, "mitigation": 0.02, "health": 48.0, "mana": 34.0},
		"materials": {"kelp_silk": 3, "salt_crystal": 2}, "cost": 230,
		"desc": "Deep green cloth that sheds seawater and keeps the wearer cool.",
	},
	"pearl_of_tides": {
		"name": "Pearl of Tides", "slot": "trinket", "tier": 3, "region": "tideglass",
		"bonus": {"power": 4.0, "mitigation": 0.02, "health": 20.0, "mana": 24.0},
		"materials": {"tide_pearl": 3, "kelp_silk": 1}, "cost": 220,
		"desc": "Hold it to your ear and hear a coastline that is not this one.",
	},
	# Frostspine (Tier 3)
	"glacier_fang": {
		"name": "Glacier Fang", "slot": "weapon", "tier": 3, "region": "frostspine",
		"bonus": {"power": 12.0, "mitigation": 0.0, "health": 24.0, "mana": 0.0},
		"materials": {"frost_shard": 3, "mammoth_ivory": 1}, "cost": 280,
		"desc": "A curved ivory blade sheathed in eternal rime.",
	},
	"rimebound_plate": {
		"name": "Rimebound Plate", "slot": "armor", "tier": 3, "region": "frostspine",
		"bonus": {"power": 0.0, "mitigation": 0.045, "health": 70.0, "mana": 0.0},
		"materials": {"frost_shard": 2, "mammoth_ivory": 2, "snow_lotus": 1}, "cost": 300,
		"desc": "Frost-rimed plate that turns a killing blow into a cold shove.",
	},
	"snow_lotus_charm": {
		"name": "Snow Lotus Charm", "slot": "ring", "tier": 3, "region": "frostspine",
		"bonus": {"power": 5.0, "mitigation": 0.0, "health": 20.0, "mana": 28.0},
		"materials": {"snow_lotus": 2, "frost_shard": 2}, "cost": 240,
		"desc": "A preserved blossom that steadies the breath in thin mountain air.",
	},
	# Sunscar (Tier 3-4)
	"sunscar_scimitar": {
		"name": "Sunscar Scimitar", "slot": "weapon", "tier": 3, "region": "sunscar",
		"bonus": {"power": 14.0, "mitigation": 0.0, "health": 22.0, "mana": 0.0},
		"materials": {"sun_glass": 2, "amber_resin": 2}, "cost": 320,
		"desc": "Its edge carries a line of captured noon that never dims.",
	},
	"dune_warden_mail": {
		"name": "Dune Warden Mail", "slot": "armor", "tier": 3, "region": "sunscar",
		"bonus": {"power": 0.0, "mitigation": 0.05, "health": 72.0, "mana": 0.0},
		"materials": {"desert_spice": 3, "amber_resin": 2}, "cost": 330,
		"desc": "Lacquered scale armour that scatters the desert's killing heat.",
	},
	"solar_sigil": {
		"name": "Solar Sigil", "slot": "trinket", "tier": 4, "region": "sunscar",
		"bonus": {"power": 8.0, "mitigation": 0.02, "health": 28.0, "mana": 30.0},
		"materials": {"sun_glass": 3, "amber_resin": 1, "desert_spice": 2}, "cost": 420,
		"desc": "A disc of sun glass that throws a halo on the ground at midnight.",
	},
	# Skyhold (Tier 4)
	"stormcaller_staff": {
		"name": "Stormcaller Staff", "slot": "weapon", "tier": 4, "region": "skyhold",
		"bonus": {"power": 18.0, "mitigation": 0.0, "health": 0.0, "mana": 40.0},
		"materials": {"sky_feather": 3, "cloud_crystal": 2}, "cost": 520,
		"desc": "A staff of cloud crystal bound in storm feathers. Thunder answers it.",
	},
	"aetherwoven_vestment": {
		"name": "Aetherwoven Vestment", "slot": "armor", "tier": 4, "region": "skyhold",
		"bonus": {"power": 0.0, "mitigation": 0.04, "health": 80.0, "mana": 50.0},
		"materials": {"cloud_crystal": 2, "aether_dust": 3}, "cost": 540,
		"desc": "Light enough to float. Nothing that strikes it can quite find its weight.",
	},
	"featherfall_boots": {
		"name": "Featherfall Boots", "slot": "boots", "tier": 4, "region": "skyhold",
		"bonus": {"power": 6.0, "mitigation": 0.025, "health": 40.0, "mana": 20.0},
		"materials": {"sky_feather": 2, "aether_dust": 2}, "cost": 460,
		"desc": "Each step lands a fraction later than it should, and softer.",
	},
	# Hollow Crown (Tier 4)
	"sovereigns_bane": {
		"name": "Sovereign's Bane", "slot": "weapon", "tier": 4, "region": "hollow_crown",
		"bonus": {"power": 24.0, "mitigation": 0.0, "health": 40.0, "mana": 0.0},
		"materials": {"void_obsidian": 3, "sovereign_tear": 1, "crown_ash": 2}, "cost": 700,
		"desc": "Forged from a shard of the throne itself. The old king would have hated it.",
	},
	"crownforged_aegis": {
		"name": "Crownforged Aegis", "slot": "armor", "tier": 4, "region": "hollow_crown",
		"bonus": {"power": 0.0, "mitigation": 0.07, "health": 110.0, "mana": 30.0},
		"materials": {"void_obsidian": 2, "crown_ash": 3, "sovereign_tear": 1}, "cost": 720,
		"desc": "A dark mirror of the Sovereign's own guard, hammered thin enough to carry.",
	},
	"hollow_signet": {
		"name": "Hollow Signet", "slot": "ring", "tier": 4, "region": "hollow_crown",
		"bonus": {"power": 10.0, "mitigation": 0.03, "health": 45.0, "mana": 45.0},
		"materials": {"sovereign_tear": 2, "void_obsidian": 2, "crown_ash": 1}, "cost": 650,
		"desc": "It bears a crown with the centre cut out. Wearing it feels like being watched.",
	},
	"millwright_greaves": {
		"name": "Millwright Greaves", "slot": "boots", "tier": 1, "region": "furrows",
		"bonus": {"power": 1.0, "mitigation": 0.01, "health": 24.0, "mana": 0.0},
		"materials": {"windmill_iron": 2, "apple_honey": 2}, "cost": 90,
		"desc": "Leather road boots capped with iron from the valley mill.",
	},
	"northwatch_mail": {
		"name": "Northwatch Mail", "slot": "armor", "tier": 2, "region": "greyspire",
		"bonus": {"power": 0.0, "mitigation": 0.035, "health": 56.0, "mana": 0.0},
		"materials": {"keep_steel": 2, "banner_cloth": 2}, "cost": 210,
		"desc": "A watch captain's field harness, repaired in the keep's lower forge.",
	},
	"rootbound_signet": {
		"name": "Rootbound Signet", "slot": "ring", "tier": 2, "region": "vault",
		"bonus": {"power": 4.0, "mitigation": 0.0, "health": 16.0, "mana": 30.0},
		"materials": {"root_copper": 2, "reliquary_shard": 1}, "cost": 260,
		"desc": "A sealed ring grown around a crystal from the Drowned Reliquary.",
	},
	"barrowward_charm": {
		"name": "Barrowward Charm", "slot": "trinket", "tier": 3, "region": "barrows",
		"bonus": {"power": 5.0, "mitigation": 0.025, "health": 32.0, "mana": 10.0},
		"materials": {"grave_silver": 2, "cairn_bone": 2}, "cost": 360,
		"desc": "A cairn-bone ward bound in grave silver against the waking dead.",
	},
	"millwright_scythe": {
		"name": "Millwright's Scythe", "slot": "weapon", "tier": 1, "region": "furrows",
		"bonus": {"power": 5.0, "mitigation": 0.0, "health": 14.0, "mana": 0.0},
		"materials": {"windmill_iron": 2, "plains_grain": 2}, "cost": 80,
		"desc": "A reaping blade hammered from the mill's own iron.",
	},
	"harvest_locket": {
		"name": "Harvest Locket", "slot": "trinket", "tier": 1, "region": "furrows",
		"bonus": {"power": 1.0, "mitigation": 0.005, "health": 16.0, "mana": 8.0},
		"materials": {"apple_honey": 2, "sheep_wool": 1}, "cost": 70,
		"desc": "It smells of orchard smoke and keeps a little warmth for the road.",
	},
	"northwatch_blade": {
		"name": "Northwatch Blade", "slot": "weapon", "tier": 2, "region": "greyspire",
		"bonus": {"power": 8.0, "mitigation": 0.0, "health": 18.0, "mana": 0.0},
		"materials": {"keep_steel": 3, "crypt_mortar": 1}, "cost": 190,
		"desc": "The watch's standard pattern, still true after a century in the vaults.",
	},
	"oathkeeper_pendant": {
		"name": "Oathkeeper Pendant", "slot": "trinket", "tier": 2, "region": "greyspire",
		"bonus": {"power": 3.0, "mitigation": 0.015, "health": 24.0, "mana": 14.0},
		"materials": {"banner_cloth": 2, "keep_steel": 1}, "cost": 170,
		"desc": "A sealed watchword folded into blue cloth and set in iron.",
	},
	"causeway_boots": {
		"name": "Causeway Boots", "slot": "boots", "tier": 2, "region": "greyspire",
		"bonus": {"power": 2.0, "mitigation": 0.02, "health": 26.0, "mana": 0.0},
		"materials": {"crypt_mortar": 2, "banner_cloth": 1}, "cost": 160,
		"desc": "Masonry dust still clings to the soles; they grip wet stone like iron.",
	},
	"drowned_branch": {
		"name": "Drowned Branch", "slot": "weapon", "tier": 2, "region": "vault",
		"bonus": {"power": 7.0, "mitigation": 0.0, "health": 12.0, "mana": 20.0},
		"materials": {"root_copper": 2, "drowned_amber": 2}, "cost": 230,
		"desc": "A cudgel of petrified root with amber tears caught in the grain.",
	},
	"reliquary_vestment": {
		"name": "Reliquary Vestment", "slot": "armor", "tier": 2, "region": "vault",
		"bonus": {"power": 0.0, "mitigation": 0.03, "health": 44.0, "mana": 26.0},
		"materials": {"reliquary_shard": 2, "drowned_amber": 1}, "cost": 250,
		"desc": "Green crystal plates sewn over drowned cloth, cold and patient.",
	},
	"rootstride_boots": {
		"name": "Rootstride Boots", "slot": "boots", "tier": 2, "region": "vault",
		"bonus": {"power": 3.0, "mitigation": 0.01, "health": 22.0, "mana": 12.0},
		"materials": {"root_copper": 2, "reliquary_shard": 1}, "cost": 210,
		"desc": "The soles flex like living root and never slip on moss.",
	},
	"barrowking_edge": {
		"name": "Barrowking Edge", "slot": "weapon", "tier": 3, "region": "barrows",
		"bonus": {"power": 11.0, "mitigation": 0.0, "health": 22.0, "mana": 0.0},
		"materials": {"grave_silver": 3, "cairn_bone": 2}, "cost": 300,
		"desc": "A cold silver longsword that gleams brighter the darker the night grows.",
	},
	"cairnplate_hauberk": {
		"name": "Cairnplate Hauberk", "slot": "armor", "tier": 3, "region": "barrows",
		"bonus": {"power": 0.0, "mitigation": 0.04, "health": 62.0, "mana": 12.0},
		"materials": {"cairn_bone": 3, "frost_moss": 2}, "cost": 320,
		"desc": "Bone-hardened plates laced with pale moss that keeps the grave chill in.",
	},
	"frostgrave_boots": {
		"name": "Frostgrave Boots", "slot": "boots", "tier": 3, "region": "barrows",
		"bonus": {"power": 4.0, "mitigation": 0.02, "health": 30.0, "mana": 16.0},
		"materials": {"frost_moss": 2, "grave_silver": 2}, "cost": 260,
		"desc": "Every step leaves a thin lace of frost behind.",
	},
}

const REGION_ORDER := [
	"hearthmere", "furrows", "whisperwood", "greyspire", "vault", "cinder_wastes",
	"barrows", "tideglass", "frostspine", "sunscar", "skyhold", "hollow_crown",
]

static func material(id: String) -> Dictionary:
	return MATERIALS.get(id, {})

static func gear(id: String) -> Dictionary:
	return GEAR.get(id, {})

static func is_gear(id: String) -> bool:
	return GEAR.has(id)

static func is_material(id: String) -> bool:
	return MATERIALS.has(id)

static func item_by_id(id: String) -> Dictionary:
	if GEAR.has(id):
		var entry: Dictionary = (GEAR[id] as Dictionary).duplicate()
		entry["kind"] = "gear"
		entry["id"] = id
		return entry
	if MATERIALS.has(id):
		var mat: Dictionary = (MATERIALS[id] as Dictionary).duplicate()
		mat["kind"] = "material"
		mat["id"] = id
		return mat
	return {}

static func total_bonus(gear_ids: Array) -> Dictionary:
	var total := {"power": 0.0, "mitigation": 0.0, "health": 0.0, "mana": 0.0}
	for raw in gear_ids:
		var entry: Dictionary = GEAR.get(str(raw), {})
		if entry.is_empty():
			continue
		var bonus: Dictionary = entry.get("bonus", {})
		total["power"] = float(total["power"]) + float(bonus.get("power", 0.0))
		total["mitigation"] = float(total["mitigation"]) + float(bonus.get("mitigation", 0.0))
		total["health"] = float(total["health"]) + float(bonus.get("health", 0.0))
		total["mana"] = float(total["mana"]) + float(bonus.get("mana", 0.0))
	return total

static func stat_line(entry: Dictionary) -> String:
	var bonus: Dictionary = entry.get("bonus", entry)
	var parts: Array[String] = []
	if float(bonus.get("power", 0.0)) != 0.0:
		parts.append("+%s Power" % _num(float(bonus["power"])))
	if float(bonus.get("mitigation", 0.0)) != 0.0:
		parts.append("+%s%% Guard" % _num(float(bonus["mitigation"]) * 100.0))
	if float(bonus.get("health", 0.0)) != 0.0:
		parts.append("+%s Health" % _num(float(bonus["health"])))
	if float(bonus.get("mana", 0.0)) != 0.0:
		parts.append("+%s Mana" % _num(float(bonus["mana"])))
	return "  ·  ".join(parts)

static func _num(value: float) -> String:
	if absf(value - roundf(value)) < 0.001:
		return str(int(roundf(value)))
	return "%.1f" % value

static func quality_color(tier: int) -> Color:
	match tier:
		1:
			return Color(0.86, 0.84, 0.76)
		2:
			return Color(0.5, 0.9, 0.62)
		3:
			return Color(0.5, 0.78, 1.0)
		_:
			return Color(1.0, 0.74, 0.36)

static func tier_name(tier: int) -> String:
	match tier:
		1:
			return "COMMON"
		2:
			return "FINE"
		3:
			return "RARE"
		_:
			return "LEGENDARY"

static func materials_for_region(region_id: String) -> Array:
	var ids: Array = []
	for id in MATERIALS.keys():
		if str((MATERIALS[id] as Dictionary).get("region", "")) == region_id:
			ids.append(str(id))
	ids.sort()
	return ids

static func gear_for_region(region_id: String) -> Array:
	var ids: Array = []
	for id in GEAR.keys():
		if str((GEAR[id] as Dictionary).get("region", "")) == region_id:
			ids.append(str(id))
	ids.sort()
	return ids

static func craft_cost_text(gear_id: String) -> String:
	var entry: Dictionary = GEAR.get(gear_id, {})
	if entry.is_empty():
		return ""
	var parts: Array[String] = ["%d gold" % int(entry.get("cost", 0))]
	var mats: Dictionary = entry.get("materials", {})
	for mat_id in mats.keys():
		var mat: Dictionary = MATERIALS.get(str(mat_id), {})
		parts.append("%d %s" % [int(mats[mat_id]), str(mat.get("name", str(mat_id)))])
	return "  +  ".join(parts)

## Roll a chest haul for `region_id` at `tier` (1-4).
static func roll_chest(region_id: String, tier: int, rng: RandomNumberGenerator) -> Dictionary:
	var t := clampi(tier, 1, 4)
	var payload := {
		"gold": 14 * t + rng.randi_range(4, 12) * t,
		"xp": 18.0 + 16.0 * float(t),
		"materials": {},
		"items": {},
		"gear": [],
	}
	var mats: Array = materials_for_region(region_id)
	if mats.is_empty():
		mats = ["hearth_herb", "plains_grain", "sheep_wool"]
	var picks := 1 + (1 if t >= 2 else 0) + (1 if t >= 4 else 0)
	for i in picks:
		var mat_id := str(mats[rng.randi_range(0, mats.size() - 1)])
		var amount := rng.randi_range(1, 1 + (t / 2))
		payload["materials"][mat_id] = int(payload["materials"].get(mat_id, 0)) + amount
	if t >= 2:
		payload["items"]["health"] = 1 + (t / 3)
		if t >= 3:
			payload["items"]["mana"] = 1 + ((t - 2) / 2)
	if t >= 4:
		payload["items"]["elixir"] = 1
	# Gear: chests roll one regional piece whose tier sits near the chest tier.
	var gear_chance := 0.34 + 0.09 * float(t)
	if rng.randf() < gear_chance:
		var candidates: Array = []
		var fallback: Array = []
		for id in gear_for_region(region_id):
			var gt := int((GEAR[id] as Dictionary).get("tier", 1))
			if gt <= t + 1:
				candidates.append(str(id))
			if gt <= t:
				fallback.append(str(id))
		if candidates.is_empty():
			candidates = fallback
		if not candidates.is_empty():
			payload["gear"].append(str(candidates[rng.randi_range(0, candidates.size() - 1)]))
	return payload

## Roll a small regional material drop for a slain monster. Empty when nothing drops.
static func roll_monster(region_id: String, tier: int, rng: RandomNumberGenerator) -> Dictionary:
	var t := maxi(1, tier)
	if rng.randf() > 0.26 + 0.05 * float(t):
		return {}
	var mats: Array = materials_for_region(region_id)
	if mats.is_empty():
		return {}
	var mat_id := str(mats[rng.randi_range(0, mats.size() - 1)])
	var amount := rng.randi_range(1, 1 + (1 if t >= 3 else 0))
	return {"materials": {mat_id: amount}}

## Bonus haul for elites and dungeon bosses.
static func roll_boss_bonus(region_id: String, tier: int, rng: RandomNumberGenerator) -> Dictionary:
	var t := clampi(tier, 1, 4)
	var payload := {
		"gold": 25 * t + rng.randi_range(10, 25) * t,
		"xp": 30.0 + 30.0 * float(t),
		"materials": {},
		"gear": [],
	}
	var mats: Array = materials_for_region(region_id)
	if mats.is_empty():
		mats = ["hearth_herb", "plains_grain", "sheep_wool"]
	for i in 2 + (t / 2):
		var mat_id := str(mats[rng.randi_range(0, mats.size() - 1)])
		payload["materials"][mat_id] = int(payload["materials"].get(mat_id, 0)) + rng.randi_range(1, t)
	var candidates: Array = []
	for id in gear_for_region(region_id):
		if int((GEAR[id] as Dictionary).get("tier", 1)) <= t:
			candidates.append(str(id))
	if not candidates.is_empty() and rng.randf() < 0.45 + 0.1 * float(t):
		payload["gear"].append(str(candidates[rng.randi_range(0, candidates.size() - 1)]))
	return payload
