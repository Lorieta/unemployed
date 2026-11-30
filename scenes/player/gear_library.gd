class_name GearLibrary
extends RefCounted

## Class-bound relics of the Hollow Crown. Each hero can find one weapon and four
## armour pieces; every piece is a permanent upgrade rather than a temporary
## consumable. Chests roll "gear_<slot>" tokens which the HUD resolves to the
## current hero's next missing relic, so a cache is always useful to the class
## that opened it.

const ICON_SWORD := preload("res://assets/ui/icons/sword.svg")
const ICON_BOW := preload("res://assets/ui/icons/bow.svg")
const ICON_STAFF := preload("res://assets/ui/icons/staff.svg")
const ICON_DAGGER := preload("res://assets/ui/icons/dagger.svg")
const ICON_KITSUNE := preload("res://assets/ui/icons/kitsune.svg")
const ICON_HELM := preload("res://assets/ui/icons/helm.svg")
const ICON_ARMOR := preload("res://assets/ui/icons/armor.svg")
const ICON_GLOVES := preload("res://assets/ui/icons/gloves.svg")
const ICON_BOOTS := preload("res://assets/ui/icons/boots.svg")

const SLOT_ORDER := ["weapon", "head", "body", "hands", "feet"]
const SLOT_LABELS := {
	"weapon": "MAIN HAND",
	"head": "HEAD",
	"body": "BODY",
	"hands": "HANDS",
	"feet": "FEET",
}
const CLASS_SCHOOLS := {
	"knight": "sword",
	"ranger": "bow",
	"arcanist": "staff",
	"shadow": "dagger",
	"spiritcaller": "kitsune",
}
const WEAPON_ICONS := {
	"sword": ICON_SWORD,
	"bow": ICON_BOW,
	"staff": ICON_STAFF,
	"dagger": ICON_DAGGER,
	"kitsune": ICON_KITSUNE,
}
const SLOT_ICONS := {
	"head": ICON_HELM,
	"body": ICON_ARMOR,
	"hands": ICON_GLOVES,
	"feet": ICON_BOOTS,
}

const SETS := {
	"knight": {
		"weapon": {
			"id": "crown_crownsunder",
			"name": "Crownsunder",
			"description": "A blackened longsword with a seam of crown-gold down the fuller. It bites through obsidian as if through old snow.",
			"bonus": {"power": 15.0, "mitigation": 0.015, "health": 20.0},
		},
		"head": {
			"id": "crown_helm_knight",
			"name": "Crownward Helm",
			"description": "A knight's helm reforged with a circlet of broken crown-spikes. The visor never fogs.",
			"bonus": {"power": 3.0, "mitigation": 0.03, "health": 18.0},
		},
		"body": {
			"id": "crown_plate",
			"name": "Sovereign Plate",
			"description": "Ember-lit plate from the Sovereign's own guard. Heavy, warm, and difficult to argue with.",
			"bonus": {"power": 4.0, "mitigation": 0.05, "health": 36.0},
		},
		"hands": {
			"id": "crown_gauntlets",
			"name": "Emberfist Gauntlets",
			"description": "Knuckles of fused ash and iron. Every blow leaves a faint line of fire behind.",
			"bonus": {"power": 6.0, "mitigation": 0.015, "health": 10.0},
		},
		"feet": {
			"id": "crown_greaves",
			"name": "Ashen Greaves",
			"description": "Greaves that drink the heat of the road. The Hollow Crown's cinders cannot slow them.",
			"bonus": {"power": 2.0, "mitigation": 0.02, "health": 14.0},
		},
	},
	"ranger": {
		"weapon": {
			"id": "crown_longbow",
			"name": "Hollow Longbow",
			"description": "A bow cut from a black-glass rib, strung with a thread of ember-silk. Its arrows sing.",
			"bonus": {"power": 17.0, "mitigation": 0.005, "health": 12.0, "mana": 6.0},
		},
		"head": {
			"id": "crown_hood",
			"name": "Whisper Hood",
			"description": "A stalker's hood lined with ash-fox fur. It swallows the sound of your passing.",
			"bonus": {"power": 4.0, "mitigation": 0.02, "health": 14.0, "mana": 8.0},
		},
		"body": {
			"id": "crown_scale",
			"name": "Ashscale Jerkin",
			"description": "Overlapping scales of heat-cracked basalt. Light enough to draw from and tough enough to matter.",
			"bonus": {"power": 5.0, "mitigation": 0.035, "health": 28.0, "mana": 8.0},
		},
		"hands": {
			"id": "crown_grips",
			"name": "Stalker's Grips",
			"description": "Gloves with black-glass knuckles. The draw comes faster; the release comes cleaner.",
			"bonus": {"power": 6.0, "mitigation": 0.01, "health": 10.0},
		},
		"feet": {
			"id": "crown_treads",
			"name": "Cinder Treads",
			"description": "Soft boots with soles of cooled lava. They leave no print in the ash.",
			"bonus": {"power": 3.0, "mitigation": 0.015, "health": 12.0, "mana": 4.0},
		},
	},
	"arcanist": {
		"weapon": {
			"id": "crown_starstaff",
			"name": "Ashen Starstaff",
			"description": "A staff crowned with a cinder star that never cools. It remembers every spell cast through it.",
			"bonus": {"power": 16.0, "mitigation": 0.005, "health": 10.0, "mana": 22.0},
		},
		"head": {
			"id": "crown_circlet",
			"name": "Hollow Circlet",
			"description": "A thin ring of black glass and gold. Thoughts arrive more quickly beneath it.",
			"bonus": {"power": 3.0, "mitigation": 0.015, "health": 12.0, "mana": 14.0},
		},
		"body": {
			"id": "crown_robes",
			"name": "Sovereign Robes",
			"description": "Layered robes stitched with ember-thread. The hem never quite touches the ground.",
			"bonus": {"power": 4.0, "mitigation": 0.03, "health": 24.0, "mana": 20.0},
		},
		"hands": {
			"id": "crown_wraps",
			"name": "Emberweave Wraps",
			"description": "Thin wraps that channel heat without burning. Every gesture leaves a spark in the air.",
			"bonus": {"power": 5.0, "mitigation": 0.01, "health": 8.0, "mana": 10.0},
		},
		"feet": {
			"id": "crown_slippers",
			"name": "Ashstep Slippers",
			"description": "Slippers that hover a finger's width above the ash. Walking feels like a rumour.",
			"bonus": {"power": 2.0, "mitigation": 0.015, "health": 10.0, "mana": 8.0},
		},
	},
	"shadow": {
		"weapon": {
			"id": "crown_fang",
			"name": "Obsidian Fang",
			"description": "A dagger ground from a single stalker's blade. It is always cold, even in the cinder wind.",
			"bonus": {"power": 18.0, "mitigation": 0.005, "health": 12.0},
		},
		"head": {
			"id": "crown_cowl",
			"name": "Nightglass Cowl",
			"description": "A cowl of woven shadow and black glass. Eyes slide off it and forget what they saw.",
			"bonus": {"power": 4.0, "mitigation": 0.02, "health": 14.0, "mana": 6.0},
		},
		"body": {
			"id": "crown_leathers",
			"name": "Crownshadow Leathers",
			"description": "Supple leather reinforced with obsidian scales. It moves without a sound.",
			"bonus": {"power": 5.0, "mitigation": 0.04, "health": 30.0},
		},
		"hands": {
			"id": "crown_claws",
			"name": "Glassclaw Wraps",
			"description": "Wraps tipped with blades of black glass. They find the seam in any guard.",
			"bonus": {"power": 7.0, "mitigation": 0.01, "health": 8.0},
		},
		"feet": {
			"id": "crown_steps",
			"name": "Silent Steps",
			"description": "Boots whose soles are cut from the Hollow Crown's quietest stone.",
			"bonus": {"power": 3.0, "mitigation": 0.02, "health": 10.0},
		},
	},
	"spiritcaller": {
		"weapon": {
			"id": "crown_kitsune",
			"name": "Sovereign Foxfire",
			"description": "A kitsune relic wreathed in pale crown-fire. The fox within it has stopped pretending to sleep.",
			"bonus": {"power": 15.0, "mitigation": 0.005, "health": 14.0, "mana": 16.0},
		},
		"head": {
			"id": "crown_mask",
			"name": "Hollow Mask",
			"description": "A fox mask of ash-wood and gold. Behind it, the spirit world is a little closer.",
			"bonus": {"power": 3.0, "mitigation": 0.015, "health": 14.0, "mana": 12.0},
		},
		"body": {
			"id": "crown_mantle",
			"name": "Ashen Mantle",
			"description": "A mantle of cinder-feathers that stirs without wind. The dead bow their heads to it.",
			"bonus": {"power": 4.0, "mitigation": 0.03, "health": 28.0, "mana": 18.0},
		},
		"hands": {
			"id": "crown_talismans",
			"name": "Cinder Talismans",
			"description": "A fistful of burning paper charms. They curl and re-form around your fingers.",
			"bonus": {"power": 5.0, "mitigation": 0.01, "health": 10.0, "mana": 12.0},
		},
		"feet": {
			"id": "crown_sandals",
			"name": "Ashroad Sandals",
			"description": "Simple sandals that leave brief, glowing fox prints on the ash.",
			"bonus": {"power": 2.0, "mitigation": 0.015, "health": 12.0, "mana": 8.0},
		},
	},
}

## Relic tiers. Every class/slot has one heirloom per tier; later tiers unlock
## as the hero levels and simply rewrite the base relic's numbers upward. Tier 0
## keeps the original crown ids so old saves keep loading unchanged.
const TIERS := [
	{"tier": 0, "level": 1, "prefix": "", "multiplier": 1.0},
	{"tier": 1, "level": 5, "prefix": "Emberforged", "multiplier": 1.65},
	{"tier": 2, "level": 10, "prefix": "Sovereign", "multiplier": 2.35},
	{"tier": 3, "level": 16, "prefix": "Crownforged", "multiplier": 3.2},
]

const TIER_FLAVOR := {
	1: "Reforged in Bran's forge with ember-steel and a whisper of crown-gold.",
	2: "Taken from the Sovereign's own armory; the metal still remembers the throne.",
	3: "Crownforged, older than the Hollow Crown itself, and warm to the touch.",
}

static var _catalog: Dictionary = {}
static var _catalog_ready := false

static func max_tier_for_level(level: int) -> int:
	var best := 0
	for tier in TIERS:
		if int(tier["level"]) <= level:
			best = maxi(best, int(tier["tier"]))
	return best

## Builds the full relic catalogue once: five classes × five slots × four tiers
## gives every road a level-scaled weapon and four matching armour pieces.
static func _ensure_catalog() -> void:
	if _catalog_ready:
		return
	_catalog.clear()
	for class_id in SETS:
		for slot in SLOT_ORDER:
			var base: Dictionary = SETS[class_id].get(slot, {})
			if base.is_empty():
				continue
			var base_id := str(base.get("id", ""))
			for tier_def in TIERS:
				var tier := int(tier_def["tier"])
				var entry := base.duplicate(true)
				if tier > 0:
					entry["id"] = "%s_t%d" % [base_id, tier + 1]
					entry["name"] = "%s %s" % [str(tier_def["prefix"]), str(base.get("name", base_id))]
					entry["description"] = "%s %s" % [
						str(TIER_FLAVOR.get(tier, "")), str(base.get("description", "")),
					]
					entry["bonus"] = _scale_bonus(base.get("bonus", {}), float(tier_def["multiplier"]))
				entry["tier"] = tier
				entry["tier_name"] = str(tier_def["prefix"]) if tier > 0 else "Crown"
				entry["level"] = int(tier_def["level"])
				entry["base_id"] = base_id
				entry["class"] = class_id
				entry["slot"] = slot
				entry["icon"] = _icon_for(class_id, slot)
				entry["type"] = SLOT_LABELS.get(slot, "RELIC")
				_catalog[str(entry["id"])] = entry
	_catalog_ready = true

static func _scale_bonus(bonus: Dictionary, multiplier: float) -> Dictionary:
	var result := {}
	for key in ["power", "mitigation", "health", "mana"]:
		var value := float(bonus.get(key, 0.0)) * multiplier
		if key == "mitigation":
			result[key] = minf(0.32, value)
		else:
			result[key] = roundf(value)
	return result

static func set_for_class(class_id: String) -> Dictionary:
	return SETS.get(class_id, SETS["knight"])

static func gear_for_slot(class_id: String, slot: String) -> Dictionary:
	return set_for_class(class_id).get(slot, {})

static func item_by_id(item_id: String) -> Dictionary:
	_ensure_catalog()
	if _catalog.has(item_id):
		return (_catalog[item_id] as Dictionary).duplicate(true)
	return {}

static func _icon_for(class_id: String, slot: String) -> Texture2D:
	if slot == "weapon":
		return WEAPON_ICONS.get(str(CLASS_SCHOOLS.get(class_id, "sword")), ICON_SWORD)
	return SLOT_ICONS.get(slot, ICON_ARMOR)

static func item_definitions() -> Dictionary:
	_ensure_catalog()
	var definitions := {}
	for item_id in _catalog:
		var data: Dictionary = _catalog[item_id]
		definitions[str(item_id)] = {
			"icon": data["icon"],
			"name": data["name"],
			"description": "%s\n\n%s  ·  %s\nClick to bind this relic and gain its permanent stats." % [
				data["description"], SLOT_LABELS.get(str(data["slot"]), "RELIC"), _stat_line(data),
			],
			"gear": true,
			"class": data["class"],
			"slot": data["slot"],
		}
	return definitions

static func relic_for(class_id: String, slot: String) -> Dictionary:
	return item_by_id(str(gear_for_slot(class_id, slot).get("id", "")))

static func is_gear(item_id: String) -> bool:
	return not item_by_id(item_id).is_empty()

static func class_of(item_id: String) -> String:
	return str(item_by_id(item_id).get("class", ""))

static func slot_of(item_id: String) -> String:
	return str(item_by_id(item_id).get("slot", ""))

static func tier_of(item_id: String) -> int:
	return int(item_by_id(item_id).get("tier", 0))

static func school_of(item_id: String) -> String:
	return str(CLASS_SCHOOLS.get(class_of(item_id), "sword"))

static func _stat_line(data: Dictionary) -> String:
	var bonus: Dictionary = data.get("bonus", {})
	var parts: Array[String] = []
	var power := float(bonus.get("power", 0.0))
	if power > 0.0:
		parts.append("+%d POWER" % roundi(power))
	var mitigation := float(bonus.get("mitigation", 0.0))
	if mitigation > 0.0:
		parts.append("+%d%% WARD" % roundi(mitigation * 100.0))
	var health := float(bonus.get("health", 0.0))
	if health > 0.0:
		parts.append("+%d HEALTH" % roundi(health))
	var mana := float(bonus.get("mana", 0.0))
	if mana > 0.0:
		parts.append("+%d MANA" % roundi(mana))
	return "  ·  ".join(parts)

static func stat_line(item_id: String) -> String:
	var data := item_by_id(item_id)
	return _stat_line(data) if not data.is_empty() else ""

## Sums only the best owned relic per slot, so upgrading a slot never stacks the
## old tier underneath the new one.
static func total_bonus(owned: Array) -> Dictionary:
	var best := {}
	for item_id in owned:
		var data := item_by_id(str(item_id))
		if data.is_empty():
			continue
		var slot := str(data.get("slot", ""))
		var tier := int(data.get("tier", 0))
		if not best.has(slot) or tier > int((best[slot] as Dictionary).get("tier", 0)):
			best[slot] = data
	var total := {"power": 0.0, "mitigation": 0.0, "health": 0.0, "mana": 0.0}
	for slot in best:
		var bonus: Dictionary = (best[slot] as Dictionary).get("bonus", {})
		total["power"] = float(total["power"]) + float(bonus.get("power", 0.0))
		total["mitigation"] = float(total["mitigation"]) + float(bonus.get("mitigation", 0.0))
		total["health"] = float(total["health"]) + float(bonus.get("health", 0.0))
		total["mana"] = float(total["mana"]) + float(bonus.get("mana", 0.0))
	return total

## Returns the next relic a cache should grant. A missing slot jumps straight to
## the highest tier the hero's level allows; an owned slot upgrades one tier.
## When every slot is already at the unlocked ceiling, returns "" so the HUD can
## pay gold instead.
static func next_upgrade(class_id: String, owned: Array, slot := "", level := 1) -> String:
	var ceiling := max_tier_for_level(level)
	var best_tier := {}
	for item_id in owned:
		var data := item_by_id(str(item_id))
		if data.is_empty() or str(data.get("class", "")) != class_id:
			continue
		var owned_slot := str(data.get("slot", ""))
		best_tier[owned_slot] = maxi(int(best_tier.get(owned_slot, -1)), int(data.get("tier", 0)))
	var slots: Array = [slot] if not slot.is_empty() else SLOT_ORDER
	for candidate in slots:
		var base := gear_for_slot(class_id, str(candidate))
		if base.is_empty():
			continue
		var current := int(best_tier.get(str(candidate), -1))
		var target := ceiling if current < 0 else mini(current + 1, ceiling)
		if target <= current:
			continue
		var base_id := str(base.get("id", ""))
		return base_id if target == 0 else "%s_t%d" % [base_id, target + 1]
	return ""

static func equipped_item(class_id: String, owned: Array, slot: String) -> String:
	var best_id := ""
	var best_tier := -1
	for item_id in owned:
		var data := item_by_id(str(item_id))
		if data.is_empty() or str(data.get("class", "")) != class_id or str(data.get("slot", "")) != slot:
			continue
		var tier := int(data.get("tier", 0))
		if tier > best_tier:
			best_tier = tier
			best_id = str(item_id)
	return best_id
