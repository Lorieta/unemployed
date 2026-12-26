class_name CharacterLibrary
extends RefCounted

## The five heroes of the Reach. Each character is bound to one weapon and one
## school of talents, so a playthrough is a class: the Knight always carries the
## longsword and studies the Sword school, the Ranger always carries the bow,
## and so on. The main menu reads this catalogue to build the character cards,
## and the HUD uses it to lock the armory and the skill library to the path.

const ICON_SWORD := preload("res://assets/ui/icons/sword.svg")
const ICON_BOW := preload("res://assets/ui/icons/bow.svg")
const ICON_STAFF := preload("res://assets/ui/icons/staff.svg")
const ICON_DAGGER := preload("res://assets/ui/icons/dagger.svg")
const ICON_KITSUNE := preload("res://assets/ui/icons/kitsune.svg")

const ORDER := ["knight", "ranger", "arcanist", "shadow", "spiritcaller"]

## Default look for each class. Colours are stored as HTML strings so they
## survive the JSON save round-trip unchanged.
const DEFAULT_APPEARANCE := {
	"knight": {"skin": "#eeb58f", "hair": "#4d2811", "eyes": "#3c9a6f", "hair_style": "short", "face": "none", "stature": 1.03},
	"ranger": {"skin": "#e3b38c", "hair": "#613817", "eyes": "#6f8f45", "hair_style": "braid", "face": "none", "stature": 1.0},
	"arcanist": {"skin": "#e8b89a", "hair": "#3a2328", "eyes": "#9a7ad6", "hair_style": "long", "face": "none", "stature": 0.97},
	"shadow": {"skin": "#d8a587", "hair": "#241a14", "eyes": "#c46b5a", "hair_style": "topknot", "face": "scar", "stature": 0.98},
	"spiritcaller": {"skin": "#eddad4", "hair": "#3b2623", "eyes": "#a8b2e2", "hair_style": "short", "face": "none", "stature": 0.96},
}

const HAIR_STYLES := ["short", "long", "braid", "topknot"]
const FACE_FEATURES := ["none", "scar", "war_paint", "beard"]

static func default_appearance(character_id: String) -> Dictionary:
	return (DEFAULT_APPEARANCE.get(character_id, DEFAULT_APPEARANCE["knight"]) as Dictionary).duplicate(true)

## Coerce loose appearance data (menu, save file, older saves) into a complete,
## valid look dictionary for the chosen class.
static func sanitize_appearance(data: Variant, character_id: String) -> Dictionary:
	var result := default_appearance(character_id)
	if typeof(data) != TYPE_DICTIONARY:
		return result
	var source: Dictionary = data
	for key in ["skin", "hair", "eyes"]:
		var value: Variant = source.get(key, null)
		if value is Color:
			result[key] = "#" + (value as Color).to_html(false)
		elif typeof(value) == TYPE_STRING and Color.html_is_valid(str(value)):
			result[key] = str(value)
	var style := str(source.get("hair_style", result["hair_style"]))
	if style in HAIR_STYLES:
		result["hair_style"] = style
	var face := str(source.get("face", result["face"]))
	if face in FACE_FEATURES:
		result["face"] = face
	result["stature"] = clampf(float(source.get("stature", result["stature"])), 0.92, 1.08)
	return result

const CHARACTERS := {
	"knight": {
		"name": "Aldric",
		"title": "WARRIOR",
		"class_label": "Warrior",
		"weapon": "sword",
		"school": "sword",
		"icon": ICON_SWORD,
		"color": Color(0.86, 0.77, 0.56, 1.0),
		"blurb": "A sworn blade who walked away from the banner. Planted, weighty, and hard to move. Heavy battle armor turns aside blows while the longsword answers with crushing, deliberate cuts.",
		"forte": "STEEL  ·  GUARD  ·  HEAVY CUTS",
	},
	"ranger": {
		"name": "Sylva",
		"title": "ARCHER",
		"class_label": "Archer",
		"weapon": "bow",
		"school": "bow",
		"icon": ICON_BOW,
		"color": Color(0.62, 0.79, 0.51, 1.0),
		"blurb": "The Reach raised her and the road taught her the rest. Ranger leathers, a long yew bow and a quiver of keen arrows for everything that stirs in the briars.",
		"forte": "DISTANCE  ·  VOLLEYS  ·  PRECISION",
	},
	"arcanist": {
		"name": "Mereth",
		"title": "MAGE",
		"class_label": "Mage",
		"weapon": "staff",
		"school": "staff",
		"icon": ICON_STAFF,
		"color": Color(0.68, 0.76, 0.94, 1.0),
		"blurb": "A scholar of the old well who learned that the water remembers. Enchanted robes and an arcane crystal staff bend fire, frost and storm to a careful will.",
		"forte": "SPELLS  ·  WARDS  ·  MENDING",
	},
	"shadow": {
		"name": "Vex",
		"title": "ASSASSIN",
		"class_label": "Assassin",
		"weapon": "dagger",
		"school": "dagger",
		"icon": ICON_DAGGER,
		"color": Color(0.83, 0.53, 0.51, 1.0),
		"blurb": "Nobody hires a shadow and nobody catches one. Concealed armor and twin daggers reward patience: close the gap, spend the opening, and be gone before the answer comes.",
		"forte": "SPEED  ·  FLURRIES  ·  POISONS",
	},
	"spiritcaller": {
		"name": "Kira",
		"title": "KITSUNE",
		"class_label": "Kitsune",
		"weapon": "kitsune",
		"school": "kitsune",
		"icon": ICON_KITSUNE,
		"color": Color(0.95, 0.72, 0.44, 1.0),
		"blurb": "The fox-spirit chose her, or she chose it; neither will say. Foxfire hunts on its own beneath a crown of fox ears and nine swaying tails, and the road always leads back to the well.",
		"forte": "FOXFIRE  ·  SPIRITS  ·  TRICKS",
	},
}

static func get_character(character_id: String) -> Dictionary:
	return CHARACTERS.get(character_id, CHARACTERS["knight"])

static func weapon_of(character_id: String) -> String:
	return str(get_character(character_id).get("weapon", "sword"))
