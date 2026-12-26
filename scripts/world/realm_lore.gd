class_name RealmLore
extends RefCounted

## Brand-new questlines, keepers and local lore for the ten realms of the
## Sigil Pilgrimage. Nothing here descends from the old Hearthmere story:
## every realm has its own guildmaster (main quest giver), quartermaster (side
## quest giver), merchant, smith, healer, guide, innkeeper and townsfolk.
##
## Quest step indices for the main track are fixed:
##   0 waystone · 1 three landmarks · 2 main dungeon · 3 regional elite · 4 guardian
## The side track asks for a local hunt and a local harvest, counted in
## `world_progress.quest_progress[region]` from confirmed kills and gathers.

const REALMS := {
	"hearthmere": {
		"epithet": "The Lantern Town",
		"lore": "Hearthmere keeps the last lanterns before the wild roads. Its guildhall stands on the old lamplighters' oath: no traveller walks out of the lantern ring unrecorded. The waystone has dimmed since the Briar Warden's shadow fell across the north field.",
		"roles": {
			"guildmaster": "Guildmaster Elowen Ashby", "quartermaster": "Quartermaster Doran Pike",
			"merchant": "Mariel Voss", "smith": "Orrin Blackham", "healer": "Sister Aline",
			"guide": "Fennick Gale", "innkeeper": "Bramwell Crane",
		},
		"villagers": ["Nell Harrow", "Garrick Fen", "Wren Tallow"],
		"main": {
			"title": "The Lantern Oath", "chapter": "Realm I  ·  The Lantern Oath",
			"summary": "Relight Hearthmere's waystone, chart its three landmarks, clear the Under-Reach, break the Lantern Revenant and fell the Briar Colossus in the Sigil Sanctuary.",
			"offer": "The lantern ring is guttering, %s. Walk the old oath with us: wake the waystone, read the land, and face what sleeps beyond the gate.",
			"active": "The oath is taken. Every rite you finish burns a little brighter in Hearthmere.",
			"ready": "All five rites are done. The Sigil of Hearthmere is awake — the guild owes you its lantern purse.",
			"done": "The lanterns burn steady again. Hearthmere will not forget who carried the oath.",
			"steps": [
				"Wake the Hearthmere waystone in the plaza",
				"Chart three landmarks of the Lantern Roads",
				"Clear the Under-Reach beneath the old gate",
				"Break the Lantern Revenant in the Deep Field",
				"Enter the Sigil Sanctuary and fell the Briar Colossus",
			],
		},
		"side": {
			"title": "Thorns at the Gate", "chapter": "Side Tale  ·  Thorns at the Gate",
			"summary": "Thin six wick moths on the Lantern Roads and gather three hearth herbs for the gatewardens.",
			"offer": "The gatewardens are short-handed and the field beyond the wall is crawling. Thin the local pack and bring back what grows out there.",
			"active": "The quartermaster's tally is open. Hunt the field packs and gather the realm's herbs.",
			"ready": "The tally is full. Claim the gatewarden's purse from Quartermaster Doran.",
			"done": "The gate road is safer for your work. The quartermaster's ledger is squared.",
		},
		"reward_main_gold": 140, "reward_main_xp": 420.0,
		"reward_side_gold": 80, "reward_side_xp": 220.0,
	},
	"furrows": {
		"epithet": "The Golden Furrows",
		"lore": "Millcross grew around a turning mill that never stops. Its people measure the year in sheaves and wind, and its guildhall keeps the grain-ledger of every harvest since the first seed was sown.",
		"roles": {
			"guildmaster": "Guildmaster Harrow Finch", "quartermaster": "Quartermaster Greta Loam",
			"merchant": "Cobb Turnstile", "smith": "Hob Millwright", "healer": "Sister Marrow",
			"guide": "Pell Windrow", "innkeeper": "Tilda Barley",
		},
		"villagers": ["Bram Wheatley", "Sera Chaff", "Corin Thresher"],
		"main": {
			"title": "The Turning Mill", "chapter": "Realm II  ·  The Turning Mill",
			"summary": "Set Millcross's waystone turning, survey the golden landmarks, descend into the Sunken Granary and end the Harvest Colossus's long reaping.",
			"offer": "The mill turns by itself again, and the granaries are emptying into the dark. Take the harvest oath, %s, and bring the Threshing Reaper's master to heel.",
			"active": "The mill-ledger is watching you. Wake the waystone and walk the furrows; the Harvest Colossus will not wait.",
			"ready": "The harvest is won and the Sigil of the Furrows is turning. Collect your millwright's due.",
			"done": "Millcross sets a place at the harvest table for you now. The furrows will feed the road again.",
			"steps": [
				"Wake the Millcross waystone beside the turning mill",
				"Survey three landmarks across the Golden Furrows",
				"Clear the Sunken Granary below the grain road",
				"Cut down the Threshing Reaper in the Deep Field",
				"Face the Harvest Colossus in the Sigil Sanctuary",
			],
		},
		"side": {
			"title": "Field Hands Wanted", "chapter": "Side Tale  ·  Field Hands Wanted",
			"summary": "Cull six golden shrikes in the Golden Furrows and bring in three measures of plains grain for the mill.",
			"offer": "Every hand is needed for the harvest, and the field vermin are eating the winter store. Cull the pack and gather the crop for the quartermaster.",
			"active": "The quartermaster's tally is open. Hunt the local packs and glean the realm's harvest.",
			"ready": "The tally is full. The quartermaster has your harvest wage ready.",
			"done": "The winter store is safer and your wage is paid. Good work in the rows.",
		},
		"reward_main_gold": 210, "reward_main_xp": 580.0,
		"reward_side_gold": 120, "reward_side_xp": 310.0,
	},
	"tideglass": {
		"epithet": "The Moon-Tide Coast",
		"lore": "Saltmere's houses are whitewashed against the salt and roofed in teal as a warning to ships. The bell ringers say the Moon-Tide Bell still rings under the water, keeping time with the tide.",
		"roles": {
			"guildmaster": "Guildmaster Ysolde Brine", "quartermaster": "Quartermaster Rook Tallow",
			"merchant": "Nerissa Shell", "smith": "Coralin Vane", "healer": "Sister Undine",
			"guide": "Dax Keel", "innkeeper": "Neris Tide",
		},
		"villagers": ["Maer Shoal", "Ilyra Salt", "Orin Reef"],
		"main": {
			"title": "The Moon-Tide Bell", "chapter": "Realm III  ·  The Moon-Tide Bell",
			"summary": "Wake Saltmere's waystone, chart the coastal landmarks, clear the Drowned Bell Caves, best the Wrecker's Gale and banish the Tide Colossus from the Sigil Sanctuary.",
			"offer": "The tide brings wreckers and worse, %s. Ring the old bell back to life by waking our waystone, and drive the Moon-Tide Wraith from the caves below.",
			"active": "Saltmere's bell ringers are counting on you. The tide will not hold back the Wraith forever.",
			"ready": "The bell rings out over open water and the Sigil of Tideglass gleams. Your shore-purse is waiting.",
			"done": "The coast is quiet and the bell keeps its time. Sailors will sing of you in Saltmere.",
			"steps": [
				"Wake the Saltmere waystone above the harbor",
				"Chart three landmarks of the Tideglass Coast",
				"Clear the Drowned Bell Caves beneath the cliffs",
				"Best the Wrecker's Gale in the Deep Field",
				"Enter the Sigil Sanctuary and banish the Tide Colossus",
			],
		},
		"side": {
			"title": "Wrack and Salvage", "chapter": "Side Tale  ·  Wrack and Salvage",
			"summary": "Break six saltglass crabs along the shore and gather three tide pearls for the harbor quartermaster.",
			"offer": "The daylight packs raid the drying racks and the shore-tithe is short. Hunt the local creatures and bring in the realm's salvage.",
			"active": "The quartermaster's slate is open. Thin the packs and gather what washes up on the coast.",
			"ready": "The slate is full. The quartermaster has your salvage share.",
			"done": "The racks are whole and the slate is cleared. The quartermaster thanks you.",
		},
		"reward_main_gold": 280, "reward_main_xp": 740.0,
		"reward_side_gold": 160, "reward_side_xp": 400.0,
	},
	"whisperwood": {
		"epithet": "The Old Growth",
		"lore": "Mosslight Hamlet hangs in stilts and rope bridges beneath the old-growth canopy. The Whisperwood remembers every name spoken under its eaves, and the fae ring remembers more than names.",
		"roles": {
			"guildmaster": "Guildmaster Saelith", "quartermaster": "Quartermaster Bram Briarfoot",
			"merchant": "Ysolde Fen", "smith": "Corin Root", "healer": "Sister Lira",
			"guide": "Orin Glade", "innkeeper": "Pell Moss",
		},
		"villagers": ["Tovin Leaf", "Wren Thistle", "Maer Spore"],
		"main": {
			"title": "The Fae Ring's Debt", "chapter": "Realm IV  ·  The Fae Ring's Debt",
			"summary": "Wake the Mosslight waystone, walk three landmarks of the old growth, clear the Moss-Crowned Vault and uproot the Root Colossus in the Sigil Sanctuary.",
			"offer": "The wood whispers your name already, %s. Pay its debt: wake our waystone, learn three of its places, root out the Elder Briar from the vault below, and uproot the Root Colossus in the sanctuary.",
			"active": "The fae ring is listening. Every landmark you chart loosens the Root Colossus's hold.",
			"ready": "The wood breathes easy and the Sigil of the Whisperwood is green again. Claim what the ring owes you.",
			"done": "The Whisperwood keeps your name kindly now. Walk its paths without fear.",
			"steps": [
				"Wake the Mosslight waystone under the canopy",
				"Walk three landmarks of the Whisperwood",
				"Clear the Moss-Crowned Vault beneath the roots",
				"Unseat the Rootbound Knight from the Deep Field",
				"Enter the Sigil Sanctuary and uproot the Root Colossus",
			],
		},
		"side": {
			"title": "Kindling and Spores", "chapter": "Side Tale  ·  Kindling and Spores",
			"summary": "Drive off six foxglove tricksters in the Whisperwood and gather three whisper spores for the hamlet.",
			"offer": "The wood's creatures grow bold and the gatherers are afraid to work. Thin the local packs and bring back the forest's yield.",
			"active": "The quartermaster's tally waits. Hunt the creatures and gather the wood's gifts.",
			"ready": "The tally is full. The quartermaster's reward is ready by the rootfire.",
			"done": "The gatherers can work another day. Your share is paid in full.",
		},
		"reward_main_gold": 350, "reward_main_xp": 900.0,
		"reward_side_gold": 200, "reward_side_xp": 490.0,
	},
	"greyspire": {
		"epithet": "The Causeway March",
		"lore": "Northwatch was raised stone by stone to hold the causeway against the old keep. Its dead still keep the watch, and the braziers along the road have not been lit in years.",
		"roles": {
			"guildmaster": "Commander Ysolde Ward", "quartermaster": "Quartermaster Dax Hale",
			"merchant": "Corin Ash", "smith": "Brant Ironhand", "healer": "Sister Neris",
			"guide": "Elowen Grey", "innkeeper": "Pell Stroud",
		},
		"villagers": ["Orin Watch", "Tovin Stane", "Ilyra Gate"],
		"main": {
			"title": "The Watch That Would Not End", "chapter": "Realm V  ·  The Watch That Would Not End",
			"summary": "Relight Northwatch's waystone, walk three landmarks of the march, clear the King's Road Catacombs and lay the Watch Colossus to rest in the Sigil Sanctuary.",
			"offer": "The watch is undermanned and the keep's dead are marching, %s. Relight our waystone, chart the causeway, and end the Dead King's command.",
			"active": "Northwatch stands behind you. The Keep's Dead King grows bolder with every night you delay.",
			"ready": "The watch is kept and the Sigil of Greyspire burns blue. Yours is the commander's purse.",
			"done": "The causeway is safe and the old keep is silent. Northwatch names you friend of the watch.",
			"steps": [
				"Relight the Northwatch waystone in the muster yard",
				"Survey three landmarks along the Greyspire March",
				"Clear the King's Road Catacombs beneath the keep",
				"Defeat the Oathless Captain in the Deep Field",
				"Enter the Sigil Sanctuary and lay the Watch Colossus to rest",
			],
		},
		"side": {
			"title": "Iron and Muster", "chapter": "Side Tale  ·  Iron and Muster",
			"summary": "Fell six causeway ravens on the Grey Spire road and gather three loads of keep steel for the garrison.",
			"offer": "The garrison is stretched thin and the field grows hostile. Break the local packs and bring in the realm's iron for the quartermaster.",
			"active": "The muster roll is open. Hunt the packs and gather what the garrison needs.",
			"ready": "The roll is full. The quartermaster has your muster pay.",
			"done": "The garrison is provisioned and your pay is counted out. Well served.",
		},
		"reward_main_gold": 420, "reward_main_xp": 1060.0,
		"reward_side_gold": 240, "reward_side_xp": 580.0,
	},
	"frostspine": {
		"epithet": "The Glacier Pass",
		"lore": "Coldharbor's refuge has never once been taken. Its roofs are cut steep against the snow, its walls are banked with blue ice, and the glacier climbs closer every winter.",
		"roles": {
			"guildmaster": "Jarl Corin Frost", "quartermaster": "Quartermaster Ilyra Snow",
			"merchant": "Maer Tallow", "smith": "Dax Ember", "healer": "Sister Ysolde",
			"guide": "Tovin Sleet", "innkeeper": "Neris Hearth",
		},
		"villagers": ["Orin Drift", "Pell Star", "Sera Loom"],
		"main": {
			"title": "The Blueglass Thaw", "chapter": "Realm VI  ·  The Blueglass Thaw",
			"summary": "Kindle Coldharbor's waystone, chart three landmarks of the glacier pass, clear the Blueglass Glacier and bring down the Frost Colossus in the Sigil Sanctuary.",
			"offer": "The cold has teeth this season, %s. Kindle our waystone, learn the pass, and drive the Blueglass Leviathan back beneath the ice.",
			"active": "Coldharbor's hearths are banked against the dark. The Leviathan stirs under the glacier.",
			"ready": "The ice is still and the Sigil of Frostspine shines like a winter star. Your thaw-purse is ready.",
			"done": "The pass is open and the refuge keeps its fires. Coldharbor owes you warmth.",
			"steps": [
				"Kindle the Coldharbor waystone beneath the snow lanterns",
				"Chart three landmarks of the Frostspine Range",
				"Clear the Blueglass Glacier below the pass",
				"Bring down the Glacier Wraith in the Deep Field",
				"Enter the Sigil Sanctuary and hunt the Frost Colossus",
			],
		},
		"side": {
			"title": "Stores for the Long Night", "chapter": "Side Tale  ·  Stores for the Long Night",
			"summary": "Hunt six snowback yetis on the Frostspine ice and gather three frost shards before the long night.",
			"offer": "The long night is coming and the stores are not full. Hunt the cold-hardened packs and bring back the realm's frost-gifts.",
			"active": "The quartermaster's ledger is open. Hunt the local packs and gather the cold's harvest.",
			"ready": "The stores are full. The quartermaster has your winter share set aside.",
			"done": "The refuge will last the winter. Your share is paid and the ledger closed.",
		},
		"reward_main_gold": 490, "reward_main_xp": 1220.0,
		"reward_side_gold": 280, "reward_side_xp": 670.0,
	},
	"cinder": {
		"epithet": "The Ember Barrens",
		"lore": "Ashen Rest is named for those who did not wake when the mountain split. Its houses are black basalt, its chimneys never cool, and the stones are always a little too warm to touch.",
		"roles": {
			"guildmaster": "Forgemaster Dax Cinder", "quartermaster": "Quartermaster Orrin Slag",
			"merchant": "Ysolde Ember", "smith": "Bram Anvil", "healer": "Sister Neris",
			"guide": "Corin Ash", "innkeeper": "Pell Kiln",
		},
		"villagers": ["Maer Coal", "Ilyra Spark", "Tovin Vent"],
		"main": {
			"title": "The Ember Ledger", "chapter": "Realm VII  ·  The Ember Ledger",
			"summary": "Ignite Ashen Rest's waystone, survey three landmarks of the barrens, clear the Furnace Below and quench the Inferno Colossus in the Sigil Sanctuary.",
			"offer": "The vents are running hot and something down there is feeding them, %s. Light our waystone, walk the barrens, and put out the Ember Tyrant for good.",
			"active": "Ashen Rest is watching the smoke. The Inferno Colossus's fire grows with every vent you leave open.",
			"ready": "The vents are banked and the Sigil of Cinder burns steady. Collect your forge-purse.",
			"done": "The barrens are cool enough to cross again. Ashen Rest remembers its friends.",
			"steps": [
				"Ignite the Ashen Rest waystone among the vents",
				"Survey three landmarks of the Cinder Wastes",
				"Clear the Furnace Below beneath the basalt",
				"Overthrow the Cinder Colossus in the Deep Field",
				"Enter the Sigil Sanctuary and douse the Inferno Colossus",
			],
		},
		"side": {
			"title": "Slag Runs Deep", "chapter": "Side Tale  ·  Slag Runs Deep",
			"summary": "Put down six cinderhounds in the Cinder Wastes and gather three cinder slag for the smelters.",
			"offer": "The smelters need hands and the ash creatures are raiding the ore carts. Cull the packs and bring in the barrens' slag.",
			"active": "The quartermaster's weight-slate is open. Hunt the packs and gather slag, shard and bloom.",
			"ready": "The slate is full. Your forge-stipend is waiting with the quartermaster.",
			"done": "The ore road is clear and your stipend is paid. The smelters will sing of it.",
		},
		"reward_main_gold": 560, "reward_main_xp": 1380.0,
		"reward_side_gold": 320, "reward_side_xp": 760.0,
	},
	"barrows": {
		"epithet": "The Ashen Barrows",
		"lore": "Nine kings lie beneath the Ashen Barrows, and Lantern's End keeps a lamp burning for each of them. The town's mausoleums lean on stone cairns, and the mist never quite lifts.",
		"roles": {
			"guildmaster": "Gravewarden Orin Hallow", "quartermaster": "Quartermaster Ysolde Cairn",
			"merchant": "Neris Wisp", "smith": "Dax Tomb", "healer": "Sister Ilyra",
			"guide": "Maer Shroud", "innkeeper": "Corin Rest",
		},
		"villagers": ["Tovin Pale", "Wren Candle", "Pell Mourn"],
		"main": {
			"title": "The Ninefold Silence", "chapter": "Realm VIII  ·  The Ninefold Silence",
			"summary": "Tend Lantern's End's waystone, chart three landmarks of the barrows, clear the Nine Kings' Tomb and bind the Barrow Colossus back to its cairn in the Sigil Sanctuary.",
			"offer": "The lamps are guttering one by one, %s. Walk the barrows with me, clear the Nine Kings' Tomb, and send the Barrow King back to his rest.",
			"active": "The cairn-lamps burn low. The Barrow Colossus stirs with every ward you leave unbroken.",
			"ready": "The nine lamps burn true and the Sigil of the Barrows is at peace. Your gravewarden's purse is ready.",
			"done": "The barrows are quiet and the lamps will last another age. Lantern's End honours you.",
			"steps": [
				"Tend the Lantern's End waystone among the cairns",
				"Chart three landmarks of the Ashen Barrows",
				"Clear the Nine Kings' Tomb beneath the moor",
				"Lay the Cairn Champion to rest in the Deep Field",
				"Enter the Sigil Sanctuary and bind the Barrow Colossus",
			],
		},
		"side": {
			"title": "Mourning Tithe", "chapter": "Side Tale  ·  Mourning Tithe",
			"summary": "Lay six cairn wights to rest in the Barrows and gather three grave silver for the mourners.",
			"offer": "The mourners cannot walk the cairn road while the barrow creatures wander. Thin the packs and bring the grave-tithe for the quartermaster.",
			"active": "The quartermaster's cairn-ledger is open. Hunt the packs and gather the barrow's leavings.",
			"ready": "The cairn-ledger is full. Your tithe-share waits with the quartermaster.",
			"done": "The cairn road is passable and your share is paid. The mourners thank you.",
		},
		"reward_main_gold": 630, "reward_main_xp": 1540.0,
		"reward_side_gold": 360, "reward_side_xp": 850.0,
	},
	"skyhold": {
		"epithet": "The Aether Steps",
		"lore": "Cloudrest floats because the storm below refuses to let it fall. Its terraces are pale blue stone, its roofs are observatory domes, and wind chimes sing in a language only the captains understand.",
		"roles": {
			"guildmaster": "Sky-Captain Elowen Gale", "quartermaster": "Quartermaster Tovin Kestrel",
			"merchant": "Pell Aether", "smith": "Orrin Zephyr", "healer": "Sister Ysolde",
			"guide": "Dax Windward", "innkeeper": "Neris Cloud",
		},
		"villagers": ["Corin Vane", "Ilyra Wisp", "Maer Current"],
		"main": {
			"title": "The Windward Vow", "chapter": "Realm IX  ·  The Windward Vow",
			"summary": "Charge Cloudrest's waystone, survey three landmarks of the Aether Steps, clear the Stormglass Observatory and topple the Storm Colossus in the Sigil Sanctuary.",
			"offer": "The storm below has found its voice again, %s. Charge our waystone, climb the steps, and bring the Storm Colossus down from its cloud.",
			"active": "Cloudrest is watching the horizon. The Storm Colossus gathers lightning with every breath.",
			"ready": "The storm is bound and the Sigil of Skyhold burns white. Your windwright's purse is ready.",
			"done": "The isles ride steady again. Cloudrest will carry your name on the wind.",
			"steps": [
				"Charge the Cloudrest waystone on the windward terrace",
				"Survey three landmarks of the Aether Steps",
				"Clear the Stormglass Observatory above the clouds",
				"Unseat the Storm Acolyte in the Deep Field",
				"Enter the Sigil Sanctuary and topple the Storm Colossus",
			],
		},
		"side": {
			"title": "Feathers and Fair Winds", "chapter": "Side Tale  ·  Feathers and Fair Winds",
			"summary": "Scatter six storm harpies from the upper terraces and gather three sky feathers for the quartermaster.",
			"offer": "The sky-beasts are nesting on the supply terraces. Clear the local packs and gather what the wind brings for the quartermaster.",
			"active": "The quartermaster's flight-ledger is open. Hunt the packs and gather sky-feather and aether dust.",
			"ready": "The flight-ledger is full. The quartermaster has your wind-share ready.",
			"done": "The terraces are safe for the supply lifts. Your share is paid.",
		},
		"reward_main_gold": 700, "reward_main_xp": 1700.0,
		"reward_side_gold": 400, "reward_side_xp": 940.0,
	},
	"crown": {
		"epithet": "The Hollow Crown",
		"lore": "The Last Vigil watches the Hollow Throne from a ring of blackglass spires. The Sovereign watches back. Its people speak softly, keep their lamps violet, and never turn their backs on the throne road.",
		"roles": {
			"guildmaster": "Warden Corin Ash", "quartermaster": "Quartermaster Ysolde Vigil",
			"merchant": "Neris Onyx", "smith": "Dax Obsidian", "healer": "Sister Elowen",
			"guide": "Orin Crown", "innkeeper": "Pell Dusk",
		},
		"villagers": ["Tovin Gloom", "Sera Void", "Ilyra Throne"],
		"main": {
			"title": "The Last Vigil", "chapter": "Realm X  ·  The Last Vigil",
			"summary": "Kindle the Last Vigil's waystone, chart three landmarks of the Hollow Crown, clear the Sovereign's Labyrinth and end the Crown Colossus's reign in the Sigil Sanctuary.",
			"offer": "This is the last lamp on the map, %s. Kindle our waystone, walk the blackglass reach, and end the Ashen Sovereign so the ten Sigils may all sleep in peace.",
			"active": "The Last Vigil stands with you. The Crown Colossus knows a challenger has come.",
			"ready": "The Crown Colossus is fallen and the Sigil of the Crown is awake. All ten lamps burn. Claim your final purse.",
			"done": "The Hollow Throne is silent and all ten Sigils shine. The road is yours, Champion of the Vigil.",
			"steps": [
				"Kindle the Last Vigil waystone beneath the blackglass spires",
				"Chart three landmarks of the Hollow Crown",
				"Clear the Sovereign's Labyrinth beneath the throne road",
				"Break the Crown Herald in the Deep Field",
				"Enter the Sigil Sanctuary and end the Crown Colossus",
			],
		},
		"side": {
			"title": "Shards of the Crown", "chapter": "Side Tale  ·  Shards of the Crown",
			"summary": "Cast out six null stalkers from the Hollow Crown and gather three void obsidian for the Vigil.",
			"offer": "The Vigil's lanterns need fuel and the void-kin have grown bold. Cull the packs and gather the crown's leavings for the quartermaster.",
			"active": "The quartermaster's obsidian slate is open. Hunt the packs and gather void obsidian, ash and tears.",
			"ready": "The slate is full. Your final vigil-share is waiting with the quartermaster.",
			"done": "The lamps are fed and the slate is squared. The Last Vigil thanks you.",
		},
		"reward_main_gold": 770, "reward_main_xp": 1860.0,
		"reward_side_gold": 440, "reward_side_xp": 1030.0,
	},
}

static func region_ids() -> Array:
	return [
		"hearthmere", "furrows", "tideglass", "whisperwood", "greyspire",
		"frostspine", "cinder", "barrows", "skyhold", "crown",
	]

static func realm(region_id: String) -> Dictionary:
	return REALMS.get(region_id, REALMS["hearthmere"])

static func epithet(region_id: String) -> String:
	return str(realm(region_id).get("epithet", ""))

static func lore(region_id: String) -> String:
	return str(realm(region_id).get("lore", ""))

static func role_name(region_id: String, role: String) -> String:
	var roles: Dictionary = realm(region_id).get("roles", {})
	if roles.has(role):
		return str(roles[role])
	return role.replace("_", " ").capitalize()

static func villagers(region_id: String) -> Array:
	return realm(region_id).get("villagers", [])

## Main quest giver role and side quest giver role for every realm.
static func giver_role(track: String) -> String:
	return "quartermaster" if track == "side" else "guildmaster"

static func quest(region_id: String, track: String) -> Dictionary:
	var r := realm(region_id)
	if track == "side":
		return r.get("side", {})
	return r.get("main", {})

## Short label used on a quest-box tag, e.g. "MAIN QUEST · THE LANTERN OATH".
static func track_label(track: String) -> String:
	return "SIDE QUEST" if track == "side" else "MAIN QUEST"

## Helpers for the legacy journal callback signature. The journal itself now
## reads RealmLore/RegionProgression directly.
static func all_titles() -> Array:
	var out: Array = []
	for rid in RegionAtlas.REGION_ORDER:
		var q: Dictionary = quest(str(rid), "main")
		out.append({"region": str(rid), "title": str(q.get("title", ""))})
	return out
