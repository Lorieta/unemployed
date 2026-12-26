class_name JournalPanel
extends OverlayPanel

## The journal: in the ten-realm world it tracks the current realm's main
## questline, its side contract, the realm's own lore and which Sigils the hero
## carries. When loaded inside the legacy Verdant Reach scene it falls back to
## the old Briar Watch / Wayfarer / Tomas notes so the legacy save path stays
## readable. A field guide to every weapon, off-hand and skill school follows
## the same data the combat and HUD use.

const SKILL_LIBRARY := preload("res://scenes/hud/skill_library.gd")
const OFFHAND_LIBRARY := preload("res://scenes/player/offhands/offhand_library.gd")
const HERO_SCRIPT := preload("res://scenes/player/tiny_human.gd")

const STORY_BEASTS_REQUIRED := 8
const STORY_SIDE_WOLVES_REQUIRED := 4

var _main_heading: Label
var _story_label: Label
var _side_heading: Label
var _tutorial_label: Label
var _lore_heading: Label
var _side_label: Label
var _lore_label: Label
var _equipped_label: Label
var _note_label: Label

func _ready() -> void:
	title = "JOURNAL"
	subtitle = "THE TALE SO FAR"
	panel_size = Vector2(880.0, 620.0)
	super._ready()
	refresh(0, 0, "sword")

func _build_content() -> void:
	_main_heading = add_heading("THE LANTERN OATH")
	_story_label = add_paragraph("The road ahead is written in the realms you have walked.", PARCHMENT, 13)
	add_spacer(4.0)

	_side_heading = add_heading("SIDE TALE")
	_tutorial_label = add_paragraph("No side contract has been taken yet.", MUTED, 12)

	_lore_heading = add_heading("REALM LORE")
	_side_label = add_paragraph("Every realm keeps its own story.", MUTED, 12)
	_lore_label = add_paragraph("", MUTED, 12)
	add_spacer(4.0)

	add_row("EQUIPPED", "", GOLD)
	_equipped_label = add_paragraph("", GOLD_BRIGHT, 12)
	add_spacer(4.0)
	add_rule()

	add_heading("THE SIGIL PILGRIMAGE")
	add_paragraph("Ten realms lie along the waygate roads, each spanning one ten-level band of the journey. In every realm the Sigil Sanctuary shelters a colossal guardian grown to the land's own shape. Slay it in its far arena, then touch the soul it leaves behind to take that realm's Sigil as a satchel item. Only the Sigil of the realm before opens the next waygate (along with the level band). There is no free road: Hearthmere alone stands open at the start.", MUTED, 12)
	add_rule()

	add_heading("WEAPONS OF THE ROAD")
	add_paragraph("Every weapon is drawn from the satchel armory, never from the skill bar. Changing steel changes the whole silhouette: the hero dresses for the trade, then carries a different whole-body idle, walk, run and attack.", MUTED, 12)
	var outfits := {
		"sword": "Knight's blue tabard, plate cuirass, faulds and winged helm",
		"bow": "Hunter's green hood, crossed harness, quiver and wrapped boots",
		"staff": "Wizard's indigo robe, silver beard and tall pointed hat",
		"dagger": "Rogue's charcoal hood, face wrap, harness and belt knives",
		"kitsune": "White kimono, vermilion haori, fox ears and a living tail",
	}
	for weapon_id in WeaponLibrary.ORDER:
		var data: Dictionary = WeaponLibrary.WEAPONS[weapon_id]
		add_row("%s  ·  %s" % [data["name"], data["class"]], "%d DMG" % int(data["damage"]))
		add_paragraph("Outfit: %s." % str(outfits.get(weapon_id, "Traveling clothes")), MUTED, 11)
		var style: Dictionary = HERO_SCRIPT.CLASS_STYLE.get(weapon_id, {})
		if not style.is_empty():
			add_paragraph("Stance: %s. %s" % [str(style["name"]), str(style["passive"])], MUTED, 11)
		add_paragraph("Signature: %s. %s" % [data["skill"], data["description"]], MUTED, 11)
	add_rule()

	add_heading("OFF-HAND ARTS")
	add_paragraph("Five off-hands are carried on the free left arm, chosen on the OFF-HAND page of the satchel armory. The bow and the kitsune need both hands and stow the off-hand while drawn.", MUTED, 12)
	for offhand_id in OFFHAND_LIBRARY.ORDER:
		var offhand: Dictionary = OFFHAND_LIBRARY.OFFHANDS[offhand_id]
		add_row("%s  ·  %s" % [offhand["name"], offhand["class"]], str(offhand["tagline"]).to_upper())
		add_paragraph(str(offhand["effect"]), MUTED, 11)
	add_rule()

	add_heading("THE FIVE SCHOOLS")
	add_paragraph("The five skill slots are filled from the gilded SKILL LIBRARY, filed into five weapon-school folders. A talent may sit in only one slot at a time; assigning it elsewhere moves it rather than copying it.", MUTED, 12)
	for school_id in SKILL_LIBRARY.SCHOOL_ORDER:
		var school: Dictionary = SKILL_LIBRARY.SCHOOLS[school_id]
		var talents := ""
		for skill_id in SKILL_LIBRARY.skills_in_school(school_id):
			if not talents.is_empty():
				talents += "  ·  "
			talents += str(SKILL_LIBRARY.SKILLS[skill_id]["name"])
		add_row("%s  ·  %s" % [school["name"], school["subtitle"]], "3 TALENTS")
		add_paragraph("%s  —  %s" % [talents, school["description"]], MUTED, 11)
	add_rule()

	add_heading("TRAVELER'S NOTES")
	add_paragraph("WASD / ARROWS  walk     SHIFT  run     LEFT CLICK or SPACE  attack     Q  class dodge     E  interact", MUTED, 11)
	add_paragraph("Attacks chain while the rhythm holds; the last blow in each class chain is a finisher. Q dodges with brief invulnerability: the knight steps, the hunter backsteps, the invoker blinks, the assassin rolls and the foxcaller glides on embers.", MUTED, 11)
	add_paragraph("MOUSE  aim: a gilded cursor follows the pointer across the whole screen, a dotted line shows the hero's aim, and the hero turns to match it while standing still.", MUTED, 11)
	add_paragraph("1 - 5  cast the assigned talents     RIGHT-CLICK a skill slot or press K for the SKILL LIBRARY     6 - 0  item slots", MUTED, 11)
	add_paragraph("I  satchel and armory     J  journal     M  map     ESC closes any page     Every realm's merchant, guildmaster and smith keep their own stall, board and forge in the Main City.", MUTED, 11)
	add_paragraph("The five skill slots begin empty. Open the satchel (I) and click a weapon in the armory to equip it; the outfit changes with the weapon. Off-hands live on the second armory page.", MUTED, 11)
	_note_label = add_paragraph("", MUTED, 11)

func refresh(stage: int, hits: int, equipped: String, offhand := "", story := {}) -> void:
	if _story_label == null:
		return
	if bool(story.get("regional", false)):
		_refresh_regional(story)
	else:
		_refresh_legacy(stage, hits, story)
	var data: Dictionary = WeaponLibrary.WEAPONS.get(equipped, {})
	if not data.is_empty():
		var text := "%s  ·  %s  ·  %d damage" % [data["name"], data["class"], int(data["damage"])]
		var off_data: Dictionary = OFFHAND_LIBRARY.get_offhand(offhand)
		if not off_data.is_empty():
			text += "\nOff-hand: %s  ·  %s" % [off_data["name"], off_data["effect"]]
		_equipped_label.text = text

func _refresh_regional(story: Dictionary) -> void:
	var region := str(story.get("region", "hearthmere"))
	var profile := RegionAtlas.profile(region)
	var realm_name := str(profile.get("name", region))
	var main: Dictionary = story.get("main", {})
	var side: Dictionary = story.get("side", {})
	var sigils: Array = story.get("sigils", [])
	var band := RegionAtlas.realm_band(region)
	_main_heading.text = "MAIN QUEST  ·  %s" % str(main.get("title", "Realm Quest")).to_upper()
	_side_heading.text = "SIDE TALE  ·  %s" % str(side.get("title", "Side Quest")).to_upper()
	_lore_heading.text = "%s  ·  %s" % [realm_name.to_upper(), RealmLore.epithet(region).to_upper()]
	var status := str(main.get("status", "offer"))
	var body := ""
	match status:
		"offer":
			body = str(main.get("offer", ""))
		"active":
			body = str(main.get("active", ""))
		"ready":
			body = str(main.get("ready", ""))
		_:
			body = str(main.get("done", ""))
	body = body.replace("%s", str(story.get("name", "friend")))
	var lines: Array[String] = [body, "", "%s   ·   %s" % [str(main.get("chapter", "")), "LV %d–%d" % [band.x, band.y]]]
	var progress := int(main.get("progress", 0))
	var max_progress := maxi(1, int(main.get("max", 1)))
	lines.append("Progress %d / %d   ·   Giver: %s" % [progress, max_progress, str(main.get("giver_name", "Guildmaster"))])
	lines.append("Reward: %d gold  ·  %s XP" % [int(main.get("reward_gold", 0)), _format_number(float(main.get("reward_xp", 0.0)))])
	for raw_step in main.get("steps", []):
		var step: Dictionary = raw_step
		lines.append("%s %s" % ["✓" if bool(step.get("done", false)) else "·", str(step.get("text", ""))])
	_story_label.text = "\n".join(lines)

	var side_lines: Array[String] = []
	var side_body := ""
	match str(side.get("status", "offer")):
		"offer":
			side_body = str(side.get("offer", ""))
		"active":
			side_body = str(side.get("active", ""))
		"ready":
			side_body = str(side.get("ready", ""))
		_:
			side_body = str(side.get("done", ""))
	side_lines.append(side_body.replace("%s", str(story.get("name", "friend"))))
	side_lines.append("Progress %d / %d   ·   Giver: %s" % [int(side.get("progress", 0)), int(side.get("max", 2)), str(side.get("giver_name", "Quartermaster"))])
	side_lines.append("Reward: %d gold  ·  %s XP" % [int(side.get("reward_gold", 0)), _format_number(float(side.get("reward_xp", 0.0)))])
	for raw_step in side.get("steps", []):
		var step: Dictionary = raw_step
		side_lines.append("%s %s" % ["✓" if bool(step.get("done", false)) else "·", str(step.get("text", ""))])
	_tutorial_label.text = "\n".join(side_lines)

	_side_label.text = RealmLore.lore(region)
	var sigil_names: Array[String] = []
	for raw_id in sigils:
		var sid := str(raw_id)
		sigil_names.append(str(RegionAtlas.profile(sid).get("name", sid)))
	var sigil_line := "Sigils carried: %d / %d." % [sigil_names.size(), RegionAtlas.REGION_ORDER.size()]
	if not sigil_names.is_empty():
		sigil_line += "  " + ", ".join(sigil_names) + "."
	_lore_label.text = sigil_line
	_note_label.text = "Colossal guardian of %s: %s.  Slay it in the Sigil Sanctuary, then touch its soul." % [realm_name, str(profile.get("colossal_name", "the Colossus"))]

func _refresh_legacy(stage: int, hits: int, story: Dictionary) -> void:
	_main_heading.text = "THE BRIAR WATCH"
	_side_heading.text = "TOMAS'S HUNT"
	_lore_heading.text = "HEARTHMERE  ·  THE THORNED FIELD"
	_story_label.text = _legacy_story_text(story)
	_tutorial_label.text = _legacy_tutorial_text(stage, hits)
	_side_label.text = _legacy_side_text(story)
	_lore_label.text = ""
	_note_label.text = ""

func _format_number(number: float) -> String:
	return str(int(round(number)))

func _legacy_story_text(story: Dictionary) -> String:
	var beasts := mini(int(story.get("beasts", 0)), STORY_BEASTS_REQUIRED)
	match int(story.get("story", 0)):
		0:
			return "Speak with Elder Rowan in the hall at the head of Hearthmere square. The Briar Watch has not been taken up in a generation."
		1:
			return "Cull the beasts pressing the gate road.   %d / %d beasts felled in the Thorned Field." % [beasts, STORY_BEASTS_REQUIRED]
		2:
			return "The field is thinner. Return to Elder Rowan in Hearthmere for the first payment."
		3:
			return "The elder's blessing is received. Carry a light to the wayshrine southwest of the field and wake its crystal."
		4:
			return "The shrine burns green. The Briar Warden has woken in the far clearing — end it before it reaches the gate."
		5:
			return "The Briar Warden is fallen. Return to Elder Rowan in Hearthmere and accept the town's thanks."
		_:
			return "The Briar Watch is broken. Hearthmere is quiet, the gate stands open, and the road is yours again."

func _legacy_tutorial_text(stage: int, hits: int) -> String:
	match stage:
		0:
			return "Speak with the Wayfarer by the old well."
		1:
			return "Prove your arm: strike the practice dummies.   %d / 3" % mini(hits, 3)
		2:
			return "Return to the Wayfarer and claim your wage."
		_:
			return "The Wayfarer's errand is complete. The old well keeps its quiet."

func _legacy_side_text(story: Dictionary) -> String:
	var wolves := mini(int(story.get("wolves", 0)), STORY_SIDE_WOLVES_REQUIRED)
	match int(story.get("side", 0)):
		0:
			return "Tomas holds the south gate. He has work for a hunter, if you ask."
		1:
			return "Kill four briar wolves in the Thorned Field.   %d / %d" % [wolves, STORY_SIDE_WOLVES_REQUIRED]
		2:
			return "The pack is thinned. Return to Tomas at the south gate for the hunter's purse."
		_:
			return "Tomas's Hunt is complete. The traps will hold."
