class_name RealmCatalog
extends RefCounted

## Static catalogue for the eight realms of the Verdant Reach and the waygate
## network that stitches them together. Keeping the data in one tiny script
## lets the world, the HUD zone banner and the map panel agree on names and
## bounds without loading the scene.

const REALMS := [
	{
		"id": "hearthmere",
		"title": "HEARTHMERE",
		"short": "The Lantern Town",
		"subtitle": "The Lantern Town  ·  Threshold of the Reach",
		"lore": "Warm windows, a market bell and the last safe hearth before the wilds. Its waygate stands beside the southern approach.",
		"accent": Color(1.0, 0.72, 0.34),
		"portal": Vector3(10.8, 0.0, 22.0),
		"yaw": -PI * 0.5,
		"arrival": Vector3(7.5, 0.0, 22.0),
		"boon": {
			"id": "hearth_oath_brazier",
			"name": "Oath Brazier",
			"verb": "Kindle",
			"kind": "brazier",
			"pos": Vector3(8.2, 0.0, 12.0),
			"accent": Color(1.0, 0.66, 0.28),
			"heal": 0.35,
			"xp": 140.0,
			"gold": 25,
			"cooldown": 75.0,
		},
	},
	{
		"id": "furrows",
		"title": "THE GOLDEN FURROWS",
		"short": "Tilled Fields & Turning Mill",
		"subtitle": "Tilled Fields  ·  Sheep Paddocks  ·  The Turning Mill",
		"lore": "Wheat, barley and a windmill turning over the eastern valley. Its waygate rises where the farm lane leaves Hearthmere.",
		"accent": Color(0.96, 0.8, 0.34),
		"portal": Vector3(48.6, 0.0, 8.0),
		"yaw": -PI * 0.5,
		"arrival": Vector3(45.3, 0.0, 8.0),
		"boon": {
			"id": "furrows_harvest_wreath",
			"name": "Harvest Wreath",
			"verb": "Touch",
			"kind": "wreath",
			"pos": Vector3(52.5, 0.0, 15.0),
			"accent": Color(0.98, 0.82, 0.36),
			"heal": 0.3,
			"xp": 160.0,
			"gold": 30,
			"cooldown": 75.0,
		},
	},
	{
		"id": "greyspire",
		"title": "GREYSPIRE KEEP",
		"short": "The Old Keep Above the Causeway",
		"subtitle": "The Old Keep Above the Causeway  ·  The Grave Knight's Court",
		"lore": "A curtain wall, a cold fountain and a spire that catches the last light. Its waygate turns in the keep's outer courtyard.",
		"accent": Color(0.64, 0.78, 1.0),
		"portal": Vector3(65.5, 4.7, -11.5),
		"yaw": PI,
		"arrival": Vector3(65.5, 4.7, -14.8),
		"boon": {
			"id": "keep_oath_banner",
			"name": "Keep Banner",
			"verb": "Raise",
			"kind": "banner",
			"pos": Vector3(63.2, 4.7, -24.0),
			"accent": Color(0.7, 0.82, 1.0),
			"heal": 0.35,
			"xp": 280.0,
			"gold": 40,
			"cooldown": 90.0,
		},
	},
	{
		"id": "whisperwood",
		"title": "THE WHISPERWOOD",
		"short": "Elder Forest & Fae Ring",
		"subtitle": "Elder Forest  ·  Luminous Glades  ·  The Fae Ring",
		"lore": "Old trees lean close over glowing mushrooms and standing stones. Its waygate opens onto the trail where the forest swallows the field road.",
		"accent": Color(0.42, 0.95, 0.76),
		"portal": Vector3(-46.5, 0.0, -76.8),
		"yaw": 0.61,
		"arrival": Vector3(-44.3, 0.0, -73.7),
		"boon": {
			"id": "whisper_fae_ring",
			"name": "Fae Ring",
			"verb": "Touch",
			"kind": "fae_ring",
			"pos": Vector3(-53.6, 0.0, -71.2),
			"accent": Color(0.5, 0.98, 0.86),
			"heal": 0.4,
			"xp": 230.0,
			"gold": 25,
			"cooldown": 80.0,
		},
	},
	{
		"id": "vault",
		"title": "THE MOSS-CROWNED VAULT",
		"short": "Ruined Hall Above the Roots",
		"subtitle": "Ruined Hall Above the Roots  ·  Reliquaries & the Rimebound Wraith",
		"lore": "A drowned hall of rune-carved stone, its doorway choked in roots. Its waygate waits in the mossy glade before the east door.",
		"accent": Color(0.56, 0.92, 0.74),
		"portal": Vector3(-70.8, 0.0, -95.0),
		"yaw": PI * 0.5,
		"arrival": Vector3(-67.5, 0.0, -95.0),
		"boon": {
			"id": "vault_mossbound_font",
			"name": "Mossbound Font",
			"verb": "Drink",
			"kind": "font",
			"pos": Vector3(-71.0, 0.0, -90.5),
			"accent": Color(0.62, 0.96, 0.8),
			"heal": 0.5,
			"xp": 320.0,
			"gold": 50,
			"cooldown": 100.0,
		},
	},
	{
		"id": "cinder",
		"title": "THE CINDER BARROW",
		"short": "A Scorched Ring in the East",
		"subtitle": "A Scorched Ring in the Eastern Fields  ·  The Ember Tyrant",
		"lore": "Fire-scarred monoliths lean over a bed of embers. Its waygate burns on the farm track west of the ring.",
		"accent": Color(1.0, 0.48, 0.2),
		"portal": Vector3(68.0, 0.0, 24.0),
		"yaw": 1.31,
		"arrival": Vector3(71.0, 0.0, 24.8),
		"boon": {
			"id": "cinder_ember_brazier",
			"name": "Ember Chain Brazier",
			"verb": "Stoke",
			"kind": "chain_brazier",
			"pos": Vector3(84.0, 0.0, 28.5),
			"accent": Color(1.0, 0.55, 0.22),
			"heal": 0.3,
			"xp": 300.0,
			"gold": 45,
			"cooldown": 90.0,
		},
	},
	{
		"id": "barrows",
		"title": "THE ASHEN BARROWS",
		"short": "Where Old Kings Sleep Angry",
		"subtitle": "The Scorched South  ·  Grave-Frost & the Barrow King",
		"lore": "Charred gateposts, leaning markers and a road of bones. Its waygate stands just past the palisade, beside the grave road.",
		"accent": Color(0.62, 0.86, 1.0),
		"portal": Vector3(6.0, 0.0, -114.4),
		"yaw": -PI * 0.5,
		"arrival": Vector3(2.7, 0.0, -114.4),
		"boon": {
			"id": "barrows_grave_lantern",
			"name": "Grave Lantern",
			"verb": "Light",
			"kind": "lantern",
			"pos": Vector3(0.5, 0.0, -123.0),
			"accent": Color(0.64, 0.9, 1.0),
			"heal": 0.35,
			"xp": 380.0,
			"gold": 55,
			"cooldown": 100.0,
		},
	},
	{
		"id": "crown",
		"title": "THE HOLLOW CROWN",
		"short": "Beyond the Glass Threshold",
		"subtitle": "Beyond the Glass Threshold  ·  The Sovereign's Throne",
		"lore": "Black glass, slow rivers of fire and a throne of fused swords. Its waygate opens in the ash gardens just inside the crown-gate.",
		"accent": Color(0.74, 0.46, 1.0),
		"portal": Vector3(3.0, 0.0, -160.6),
		"yaw": -PI * 0.5,
		"arrival": Vector3(-0.3, 0.0, -160.6),
		"boon": {
			"id": "crown_echo_obelisk",
			"name": "Echo Obelisk",
			"verb": "Awaken",
			"kind": "obelisk",
			"pos": Vector3(2.0, 0.0, -166.0),
			"accent": Color(0.76, 0.52, 1.0),
			"heal": 0.5,
			"xp": 540.0,
			"gold": 80,
			"cooldown": 120.0,
		},
	},
]

## Bounds in the same precedence the HUD/map use, collapsed to the eight realm
## ids. Everything north of the field partition belongs to Hearthmere's realm.
static func realm_for_position(position: Vector3) -> String:
	if position.x > -93.0 and position.x < -66.5 and position.z > -103.0 and position.z < -85.5:
		return "vault"
	if position.x < -31.0:
		return "whisperwood"
	if position.distance_to(Vector3(78.0, 0.0, 20.0)) < 15.5:
		return "cinder"
	if position.x >= 50.5 and position.z < 6.0:
		return "greyspire"
	if position.x > 31.0:
		return "furrows"
	if position.z < -157.0:
		return "crown"
	if position.z < -111.0:
		return "barrows"
	return "hearthmere"

static func realm_by_id(realm_id: String) -> Dictionary:
	for entry in REALMS:
		var realm: Dictionary = entry
		if str(realm.get("id", "")) == realm_id:
			return realm
	return {}

static func realm_title(realm_id: String) -> String:
	var realm := realm_by_id(realm_id)
	return str(realm.get("title", "THE VERDANT REACH"))
