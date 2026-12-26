extends CanvasLayer

## Classic adventure HUD: portrait and vitals, a hand-framed minimap, a tracked
## quest, five assignable skill slots, five item slots, XP, coin, and a working
## satchel/journal/map/skills/settings set. Weapons live only in the satchel
## armory; the skill bar holds learned talents from `SkillLibrary`, every slot
## starts empty, and talents are assigned in the gilded school-folder library.
##
## The HUD also owns the story: Hearthmere's townsfolk, the Thorned Field's
## quest counters, Mira and Bran's counters, the zone banner, the Briar Warden's
## bar, and the hero's death and recovery. World objects report events through
## small, forgiving hooks (`on_monster_killed`, `on_shrine_interact`,
## `apply_incoming_damage`) so their scenes stay independent of this layer.

const QUICK_SLOT := preload("res://scenes/hud/quick_slot.tscn")
const JOURNAL_PANEL := preload("res://scenes/hud/journal_panel.gd")
const MAP_PANEL := preload("res://scenes/hud/map_panel.gd")
const SETTINGS_PANEL := preload("res://scenes/hud/settings_panel.gd")
const PAUSE_MENU := preload("res://scenes/hud/pause_menu.gd")
const DIALOGUE_PANEL := preload("res://scenes/hud/dialogue_panel.gd")
const SKILL_LIBRARY := preload("res://scenes/hud/skill_library.gd")
const SKILL_LIST_PANEL := preload("res://scenes/hud/skill_list_panel.gd")
const SHOP_PANEL := preload("res://scenes/hud/shop_panel.gd")
const OFFHAND_LIBRARY := preload("res://scenes/player/offhands/offhand_library.gd")
const GEAR_LIBRARY := preload("res://scenes/player/gear_library.gd")
const REGIONAL_LOOT := preload("res://scenes/world/world_loot.gd")
const SETTINGS_STORE := preload("res://scenes/hud/settings_store.gd")
const SFX_PLAYER := preload("res://scenes/hud/sfx_player.gd")

const ICON_GEM := preload("res://assets/ui/icons/gem.svg")
const ICON_BAG := preload("res://assets/ui/icons/bag.svg")
const ICON_BOOK := preload("res://assets/ui/icons/book.svg")
const ICON_MAP := preload("res://assets/ui/icons/map.svg")
const ICON_GEAR := preload("res://assets/ui/icons/gear.svg")

const SLOT_COUNT := 5
const ITEM_SLOT_COUNT := 5


const BASE_MAX_HEALTH := 160.0
const BASE_MAX_MANA := 120.0
const HEALTH_PER_LEVEL := 14.0
const MANA_PER_LEVEL := 9.0
const POWER_PER_LEVEL := 2.5
const MITIGATION_PER_LEVEL := 0.005
const XP_BASE := 86.0
const LEVEL_CAP := 100
const QUEST_REWARD := 120

const STORY_BEASTS_REQUIRED := 8
const STORY_SIDE_WOLVES_REQUIRED := 4
const STORY_REWARD_A_GOLD := 180
const STORY_REWARD_A_XP := 700.0
const STORY_REWARD_B_GOLD := 320
const STORY_REWARD_B_XP := 1400.0
const SIDE_REWARD_GOLD := 90
const SIDE_REWARD_XP := 320.0
const DEATH_GOLD_LOSS := 40
const SHRINE_BLESSING_COOLDOWN := 90.0

const ZONE_INFO := {
	"town": {"title": "HEARTHMERE", "subtitle": "A LANTERN TOWN IN THE VERDANT REACH"},
	"field": {"title": "THE THORNED FIELD", "subtitle": "BEYOND HEARTHMERE'S GATE"},
	"shrine": {"title": "THE WAYSHRINE", "subtitle": "A QUIET CLEARING IN THE BRIARS"},
	"hollow": {"title": "THE BRIAR HOLLOW", "subtitle": "A CAVE MOUTH IN THE WESTERN ROCKS"},
	"warden": {"title": "THE WARDEN'S CLEARING", "subtitle": "OLD STONE AND LIVING THORNS"},
	"barrows": {"title": "THE ASHEN BARROWS", "subtitle": "THE SCORCHED SOUTH  ·  HERE KINGS SLEEP ANGRY"},
	"crown": {"title": "THE HOLLOW CROWN", "subtitle": "BEYOND THE BARROWS  ·  THE SOVEREIGN'S THRONE"},
	"farmstead": {"title": "THE GOLDEN FURROWS", "subtitle": "TILLED FIELDS AND A TURNING MILL"},
	"castle": {"title": "GREYSPIRE KEEP", "subtitle": "THE OLD KEEP ABOVE THE CAUSEWAY"},
	"cinder_barrow": {"title": "THE CINDER BARROW", "subtitle": "A SCORCHED RING IN THE EASTERN FIELDS"},
	"whisperwood": {"title": "THE WHISPERWOOD", "subtitle": "ELDER TREES AND GLOWING GLADES"},
	"vault": {"title": "THE MOSS-CROWNED VAULT", "subtitle": "A RUINED HALL ABOVE THE ROOTS"},
}

## Surface landmarks used by the zone banner and the map. Keep these in step
## with `world_builder.gd` when a gate or threshold moves.
const HOLLOW_ENTRANCE := Vector3(-20.0, 0.0, -76.0)
const HOLLOW_CROWN_Z := -157.0
const BARROWS_Z := -111.0
const WARDEN_Z := -86.0
const FIELD_Z := -31.0
const SHRINE_POSITION := Vector3(-6.0, 0.0, -74.0)

## Everything the two shopkeepers carry. `whetstone` and `rivet` are permanent
## upgrades fitted by Bran rather than satchel items; every other id is fed to
## the inventory through `add_item`.
const SHOP_STOCK := {
	"mira": {
		"title": "MIRA'S WARES",
		"subtitle": "HEARTHMERE MARKET",
		"description": "Mira keeps the market stall with the red awning. Dried herbs hang from the beams, and the good draughts are kept under the counter where the light cannot sour them.",
		"stock": [
			{"id": "health", "name": "Crimson Draught", "description": "Restores 45 health. Bitter, but it works.", "price": 30, "max": 8},
			{"id": "mana", "name": "Azure Draught", "description": "Restores 40 mana. Tastes of cold rain.", "price": 34, "max": 6},
			{"id": "waybread", "name": "Waybread", "description": "Hearth-baked and honeyed. Restores 25 health on the road.", "price": 18, "max": 6},
			{"id": "moonpetal", "name": "Moonpetal", "description": "A pale herb that opens only at dusk.", "price": 22, "max": 5},
		],
	},
	"bran": {
		"title": "BRAN'S FORGE",
		"subtitle": "HEARTHMERE SMITHY",
		"description": "The forge shed is open to the road. Bran sets down his hammer, wipes his hands on his apron, and looks over your steel with the flat eye of a man who has straightened worse.",
		"stock": [
			{"id": "whetstone", "name": "Forge Whetstone", "description": "Bran hones your weapon: +2 permanent attack power. Limit 4.", "price": 120, "max": 4},
			{"id": "rivet", "name": "Shield Rivet", "description": "A brass rivet set into your guard: +3% permanent damage reduction. Limit 3.", "price": 90, "max": 3},
			{"id": "health", "name": "Crimson Draught", "description": "A forge-hand's pick-me-up. Restores 45 health.", "price": 32, "max": 5},
			{"id": "waybread", "name": "Waybread", "description": "A hard traveler's loaf from the smithy table. Restores 25 health.", "price": 20, "max": 4},
		],
	},
}

const COLOR_PARCHMENT := Color(0.92, 0.87, 0.76, 1.0)
const COLOR_MUTED := Color(0.63, 0.58, 0.48, 1.0)
const COLOR_GOLD := Color(0.84, 0.7, 0.4, 1.0)
const COLOR_GOLD_BRIGHT := Color(0.97, 0.86, 0.58, 1.0)
const COLOR_DONE := Color(0.58, 0.67, 0.5, 1.0)
const COLOR_PENDING := Color(0.48, 0.44, 0.36, 1.0)
const COLOR_OUTLINE := Color(0.035, 0.028, 0.02, 0.95)

@onready var _health_bar: StatBar = $Root/PlayerPanel/HealthBar
@onready var _mana_bar: StatBar = $Root/PlayerPanel/ManaBar
@onready var _health_value: Label = $Root/PlayerPanel/HealthValue
@onready var _mana_value: Label = $Root/PlayerPanel/ManaValue
@onready var _skill_row: HBoxContainer = $Root/Quickbar/SkillRow
@onready var _item_row: HBoxContainer = $Root/Quickbar/ItemRow
@onready var _weapon_label: Label = $Root/Quickbar/WeaponLabel
@onready var _xp_bar: StatBar = $Root/Quickbar/XPBar
@onready var _xp_value: Label = $Root/Quickbar/XPLabel
@onready var _buttons: HBoxContainer = $Root/Buttons
@onready var _inventory: InventoryPanel = $Root/Inventory
@onready var _toast: Label = $Root/Toast
@onready var _prompt: Control = $Root/InteractionPrompt
@onready var _prompt_text: Label = $Root/InteractionPrompt/PromptText
@onready var _hint_panel: Control = $Root/HintPanel
@onready var _vignette: ColorRect = $Root/Vignette
@onready var _objective1: Label = $Root/QuestPanel/Objective1
@onready var _objective2: Label = $Root/QuestPanel/Objective2
@onready var _objective3: Label = $Root/QuestPanel/Objective3
@onready var _reward_label: Label = $Root/QuestPanel/Reward
@onready var _side_reward: Label = $Root/QuestPanel/SideReward
@onready var _quest_title: Label = $Root/QuestPanel/QuestTitle
@onready var _quest_chapter: Label = $Root/QuestPanel/QuestChapter
@onready var _quest_tag: Label = $Root/QuestPanel/QuestTag
@onready var _quest_progress: StatBar = $Root/QuestPanel/QuestProgress
@onready var _side_tag: Label = $Root/QuestPanel/SideTag
@onready var _zone_banner: Control = $Root/ZoneBanner
@onready var _zone_title: Label = $Root/ZoneBanner/ZoneTitle
@onready var _zone_sub: Label = $Root/ZoneBanner/ZoneSub
@onready var _boss_bar: Control = $Root/BossBar
@onready var _boss_name: Label = $Root/BossBar/BossName
@onready var _boss_fill: StatBar = $Root/BossBar/BossFill
@onready var _reticle: Control = $Root/AimReticle

var _health := 122.0
var _mana := 82.0
var _level := 1
var _xp := 0.0
var _max_health := BASE_MAX_HEALTH
var _max_mana := BASE_MAX_MANA
var _max_xp := XP_BASE
var _gold := 60
var _character_id := "knight"
var _character_name := "Aldric"
var _allowed_school := "sword"
var _loading_run := false

var _slots: Array[QuickSlot] = []
var _skill_slots: Array[QuickSlot] = []
var _selected_slot := -1
var _slot_data: Array[Dictionary] = []
var _toast_timer := 0.0

var _player: Node
var _announced_weapon := "sword"
var _current_prompt := ""
var _aim_point := Vector3.ZERO
var _has_aim := false

var _journal: JournalPanel
var _map: MapPanel
var _settings: SettingsPanel
var _pause: PauseMenu
var _dialogue: DialoguePanel
var _skill_list: Node
var _external_overlays: Dictionary = {}
var _overlays: Array[OverlayPanel] = []

var _quest_stage := 0
var _dummies_hit := 0

var _story_stage := 0
var _beasts_culled := 0
var _side_stage := 0
var _wolves_culled := 0
var _shrine_lit := false
var _boss_defeated := false
var _boss: Node = null
## Relics of the Hollow Crown owned by the current hero, in acquisition order.
var _gear: Array = []
var _dead := false
var _orbit_camera := false

var _shop: OverlayPanel
var _realm_shop: RealmShopUI = null
var _realm_shop_region := ""
var _realm_forge: RealmForgeUI = null
var _realm_forge_region := ""
var _purchases := {"mira": {}, "bran": {}}
var _zone_id := ""
var _zone_timer := 0.0
var _shrine_blessing_time := 0.0
var _falling := false
var _death_ui: Control
var _death_title: Label
var _death_body: Label
var _death_button: Button
var _death_pending := false
var _sfx: Node
var _damage_tween: Tween
var _toast_tween: Tween
var _toast_home_y := 0.0
var _combo_count := 0
var _combo_timer := 0.0
var _combo_label: Label
var _combo_tween: Tween

## Bottom-centre combat streak. Hits within the window stack the counter and
## pop the label; taking a hit or letting the window lapse clears it.
func _build_combo_label() -> void:
	_combo_label = Label.new()
	_combo_label.name = "ComboLabel"
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo_label.anchor_left = 0.28
	_combo_label.anchor_right = 0.72
	_combo_label.anchor_top = 0.60
	_combo_label.anchor_bottom = 0.68
	_combo_label.visible = false
	_combo_label.add_theme_font_size_override("font_size", 30)
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.38))
	_combo_label.add_theme_color_override("font_shadow_color", Color(0.12, 0.04, 0.0, 0.9))
	_combo_label.add_theme_constant_override("shadow_offset_x", 2)
	_combo_label.add_theme_constant_override("shadow_offset_y", 3)
	_combo_label.add_theme_constant_override("outline_size", 8)
	_combo_label.add_theme_color_override("font_outline_color", Color(0.1, 0.03, 0.02, 0.9))
	($Root as Control).add_child(_combo_label)

func _show_combo() -> void:
	if _combo_label == null:
		return
	var suffix := ""
	var color := Color(1.0, 0.84, 0.38)
	if _combo_count >= 10:
		suffix = "  ·  SAVAGE"
		color = Color(1.0, 0.36, 0.5)
	elif _combo_count >= 7:
		suffix = "  ·  RELENTLESS"
		color = Color(1.0, 0.55, 0.22)
	elif _combo_count >= 5:
		suffix = "  ·  FEROCIOUS"
		color = Color(1.0, 0.68, 0.26)
	elif _combo_count >= 3:
		suffix = "  ·  CLEAN"
		color = Color(1.0, 0.82, 0.36)
	_combo_label.text = "%d HIT%s" % [_combo_count, suffix]
	_combo_label.add_theme_color_override("font_color", color)
	_combo_label.visible = true
	_combo_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_combo_label.scale = Vector2(1.18, 1.18)
	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo_label, "scale", Vector2.ONE, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _reset_combo() -> void:
	_combo_count = 0
	_combo_timer = 0.0
	if _combo_label != null:
		_combo_label.visible = false

func _ready() -> void:
	add_to_group("hud")
	_sfx = SFX_PLAYER.new()
	add_child(_sfx)
	_build_slot_data()
	_build_quickbar()
	_build_buttons()
	_build_combo_label()
	_build_overlays()
	var prefs := SETTINGS_STORE.load_all()
	_hint_panel.visible = bool(prefs.get("hints", true))
	_vignette.visible = bool(prefs.get("vignette", true))
	_apply_camera_sensitivity(float(prefs.get("camera_sensitivity", 1.0)))
	_resolve_player()
	_apply_run_data()
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null or not bool(save_manager.call("active_exists")):
		_apply_saved_appearance(CharacterLibrary.default_appearance(_character_id))
	_inventory.set_character_class(_character_id)
	_inventory.set_hero_level(_level)
	_inventory.set_gear(_gear)
	_refresh_vitals()
	_refresh_progress()
	_refresh_quest()
	_update_weapon_label(str(_player.get("equipped_weapon")) if _player != null else "sword")
	_toast.modulate.a = 0.0
	_toast_home_y = _toast.position.y
	_prompt.visible = false
	_inventory.closed.connect(_on_inventory_closed)
	_inventory.opened.connect(_on_cursor_panel_opened)
	_inventory.weapon_selected.connect(_on_inventory_weapon_selected)
	_inventory.offhand_selected.connect(_on_inventory_offhand_selected)
	if _inventory.has_signal("item_used"):
		_inventory.item_used.connect(_on_inventory_item_used)
	if _inventory.has_signal("order_changed"):
		_inventory.order_changed.connect(_on_inventory_order_changed)
	if _inventory.has_signal("quick_slots_changed"):
		_inventory.quick_slots_changed.connect(_on_quick_slots_changed)
	_skill_list.set_assigned(_assigned_skills())
	_sync_item_stacks()
	_refresh_quest_markers()
	_boss_bar.visible = false
	_zone_banner.modulate.a = 0.0
	_update_cursor_state()

## Leaving gameplay must never strand the player with a captured, invisible
## pointer (title screen, scene reload, or quit).
func _exit_tree() -> void:
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _build_slot_data() -> void:
	_slot_data.clear()
	# The five skill slots begin empty. Right-click assigns a learned talent.
	for i in SLOT_COUNT:
		_slot_data.append({
			"kind": "skill_slot",
			"skill": "",
			"icon": null,
			"name": "",
			"key": str(i + 1),
			"cooldown": 0.0,
			"stack": 0,
		})
	# The five item slots (6-0) also begin empty. The player assigns consumables
	# by dragging them out of the satchel; right-click clears a slot.
	for i in ITEM_SLOT_COUNT:
		_slot_data.append({
			"kind": "item",
			"item_id": "",
			"icon": null,
			"name": "",
			"key": "0" if i == ITEM_SLOT_COUNT - 1 else str(6 + i),
			"cooldown": 0.0,
			"stack": 0,
		})

func _build_quickbar() -> void:
	for i in _slot_data.size():
		var data: Dictionary = _slot_data[i]
		var slot := QUICK_SLOT.instantiate() as QuickSlot
		var is_skill := str(data["kind"]) == "skill_slot"
		slot.assignable = true
		slot.icon_texture = data.get("icon", null)
		slot.item_name = str(data.get("name", ""))
		slot.hotkey = str(data["key"])
		slot.stack = int(data.get("stack", 0))
		if not is_skill:
			slot.accepts_drop = true
			slot.empty_tooltip = "Quick slot %s.  Drag a consumable here from the satchel.  Right-click to clear." % str(data["key"])
		var row := _skill_row if is_skill else _item_row
		row.add_child(slot)
		slot.activated.connect(_on_slot_activated.bind(i))
		if is_skill:
			slot.assign_requested.connect(_on_slot_assign_requested.bind(i))
			_skill_slots.append(slot)
		else:
			slot.assign_requested.connect(_on_item_slot_clear_requested.bind(i - SLOT_COUNT))
			slot.item_dropped.connect(_on_quick_item_dropped.bind(i - SLOT_COUNT))
		_slots.append(slot)


func _build_buttons() -> void:
	var definitions := [
		[ICON_BAG, "Satchel  (I)", _toggle_inventory],
		[ICON_BOOK, "Journal", _show_journal],
		[ICON_GEM, "Skills  (K)", _show_skills],
		[ICON_MAP, "Map", _show_map],
		[ICON_GEAR, "Settings", _show_settings],
	]
	for definition in definitions:
		var button := _make_icon_button(definition[0], definition[1])
		button.pressed.connect(definition[2])
		button.pressed.connect(_play_ui_sfx)
		_buttons.add_child(button)

func _play_sfx(cue: String) -> void:
	if _sfx != null and _sfx.has_method("play"):
		_sfx.call("play", cue)

func _play_ui_sfx() -> void:
	_play_sfx("ui")

## Public cue entry point for world actors (bosses, portals, shrines, sigils,
## realm transitions). Unknown cues are ignored, so callers stay decoupled.
func play_world_sfx(cue: String) -> void:
	_play_sfx(cue)

## Feeds the follow camera's trauma spring. The camera owns the actual shake so
## the HUD never has to know where the lens is.
func _add_camera_trauma(amount: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.has_method("add_trauma"):
		camera.call("add_trauma", amount)

## A red bloom at the screen edges on a hit, fading back into the normal vignette.
func _pulse_damage_vignette(strength: float) -> void:
	if _vignette == null:
		return
	var material := _vignette.material as ShaderMaterial
	if material == null:
		return
	if _damage_tween != null and _damage_tween.is_valid():
		_damage_tween.kill()
	var peak := clampf(strength, 0.0, 1.0)
	material.set_shader_parameter("damage_flash", peak)
	_damage_tween = create_tween()
	_damage_tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("damage_flash", value),
		peak, 0.0, 0.55
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _build_overlays() -> void:
	_journal = JOURNAL_PANEL.new() as JournalPanel
	_map = MAP_PANEL.new() as MapPanel
	_settings = SETTINGS_PANEL.new() as SettingsPanel
	_pause = PAUSE_MENU.new() as PauseMenu
	_dialogue = DIALOGUE_PANEL.new() as DialoguePanel
	_skill_list = SKILL_LIST_PANEL.new()
	_shop = SHOP_PANEL.new() as OverlayPanel
	_overlays = [_journal, _map, _settings, _dialogue, _shop]
	_overlays.append(_skill_list as OverlayPanel)
	_overlays.append(_pause)
	for panel in _overlays:
		$Root.add_child(panel)
		panel.opened.connect(_on_cursor_panel_opened)
		panel.closed.connect(_on_overlay_closed)
	_shop.connect("purchase_requested", _on_shop_purchase)
	_settings.hints_toggled.connect(_on_hints_toggled)
	_settings.vignette_toggled.connect(_on_vignette_toggled)
	_settings.camera_sensitivity_changed.connect(_on_camera_sensitivity_changed)
	_settings.restart_requested.connect(_on_restart_requested)
	_pause.closed.connect(_on_pause_closed)
	_pause.settings_requested.connect(_on_pause_settings)
	_pause.save_requested.connect(_on_save_requested)
	_pause.quit_to_title_requested.connect(_on_quit_to_title)
	_pause.quit_game_requested.connect(_on_quit_game)
	_dialogue.choice_selected.connect(_on_dialogue_choice)
	_skill_list.connect("skill_chosen", _on_skill_chosen)
	_skill_list.connect("clear_requested", _on_skill_clear_requested)
	_build_death_ui()

func _resolve_player() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return
	_player.weapon_changed.connect(_on_weapon_changed)
	_player.offhand_changed.connect(_on_offhand_changed)
	_player.attack_started.connect(_on_attack_started)
	_player.skill_started.connect(_on_skill_started)
	_player.enemy_hit.connect(_on_enemy_hit)
	_player.combo_finisher.connect(_on_combo_finisher)
	_player.interaction_changed.connect(_on_interaction_changed)
	var equipped := str(_player.get("equipped_weapon"))
	_announced_weapon = equipped
	_update_weapon_label(equipped)
	_inventory.set_equipped_offhand(str(_player.get("equipped_offhand")))
	_player.call("set_aim_facing", true)

func _make_icon_button(icon: Texture2D, tooltip: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(44.0, 44.0)
	button.icon = icon
	button.expand_icon = true
	button.flat = false
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tooltip
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _make_style(Color(0.06, 0.05, 0.035, 0.92), Color(0.46, 0.38, 0.23, 0.95)))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.11, 0.09, 0.06, 0.96), COLOR_GOLD))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.035, 0.028, 0.02, 0.98), Color(0.6, 0.48, 0.27, 1.0)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("icon_normal_color", Color(0.84, 0.74, 0.54, 1.0))
	button.add_theme_color_override("icon_hover_color", COLOR_GOLD_BRIGHT)
	button.add_theme_color_override("icon_pressed_color", COLOR_GOLD)
	return button

func _make_style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.anti_aliasing = true
	return box

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			if not _input_blocked():
				_attack_with_equipped()
				get_viewport().set_input_as_handled()
			return
		if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			if not _input_blocked():
				if mouse_event.pressed:
					_orbit_camera = true
				else:
					_orbit_camera = false
			get_viewport().set_input_as_handled()
			return
		return

	if event is InputEventKey and event.pressed:
		if not _input_blocked():
			match event.keycode:
				KEY_1:
					_activate_slot(0)
					get_viewport().set_input_as_handled()
					return
				KEY_2:
					_activate_slot(1)
					get_viewport().set_input_as_handled()
					return
				KEY_3:
					_activate_slot(2)
					get_viewport().set_input_as_handled()
					return
				KEY_4:
					_activate_slot(3)
					get_viewport().set_input_as_handled()
					return
				KEY_5:
					_activate_slot(4)
					get_viewport().set_input_as_handled()
					return
				KEY_6:
					_activate_slot(5)
					get_viewport().set_input_as_handled()
					return
				KEY_7:
					_activate_slot(6)
					get_viewport().set_input_as_handled()
					return
				KEY_8:
					_activate_slot(7)
					get_viewport().set_input_as_handled()
					return
				KEY_9:
					_activate_slot(8)
					get_viewport().set_input_as_handled()
					return
				KEY_0:
					_activate_slot(9)
					get_viewport().set_input_as_handled()
					return
				KEY_E:
					_interact()
					get_viewport().set_input_as_handled()
					return
				KEY_I:
					_toggle_inventory()
					get_viewport().set_input_as_handled()
					return
				KEY_J:
					_show_journal()
					get_viewport().set_input_as_handled()
					return
				KEY_K:
					_show_skills()
					get_viewport().set_input_as_handled()
					return
				KEY_M:
					_show_map()
					get_viewport().set_input_as_handled()
					return
				KEY_SPACE:
					if not _input_blocked():
						_attack_with_equipped()
						get_viewport().set_input_as_handled()
					return
				KEY_Q:
					if _player != null and _player.has_method("dodge"):
						_player.call("dodge")
					get_viewport().set_input_as_handled()
					return

		if event.is_action_pressed("ui_cancel"):
			if not _any_overlay_open():
				_toggle_pause()
			else:
				_close_overlays()
				_inventory.close()
			get_viewport().set_input_as_handled()
			return
		return

	if not (event is InputEventKey):
		return

	if event.is_action_pressed("ui_cancel"):
		if not _any_overlay_open():
			_toggle_pause()
			get_viewport().set_input_as_handled()
		return

func _toggle_pause() -> void:
	if _pause.visible:
		_pause.close_panel()
		call_deferred("_update_cursor_state")
		return
	if _input_blocked():
		return
	_open_overlay(_pause)
	get_tree().paused = true

## Single source of truth for the pointer. Gameplay uses a captured, hidden
## cursor for camera look; UI uses the engine's free visible cursor so it moves
## wherever the player points. Capturing is decided only after every panel is
## closed, so opening one panel can never hand the pointer back to the camera.
func _update_cursor_state() -> void:
	var capture := not _input_blocked()
	var desired := Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	if Input.get_mouse_mode() != desired:
		Input.set_mouse_mode(desired)

func _on_cursor_panel_opened() -> void:
	_update_cursor_state()

## The pause panel closes itself on ESC or the close button while the tree is
## paused (it runs with PROCESS_MODE_ALWAYS), so unpausing lives on `closed`.
func _on_pause_closed() -> void:
	get_tree().paused = false
	call_deferred("_update_cursor_state")

func _on_pause_settings() -> void:
	# Unpause first: the settings panel and HUD freeze while the tree pauses.
	get_tree().paused = false
	_show_settings()

func _on_quit_to_title() -> void:
	# The paused state survives scene changes, so release it explicitly.
	_save_run()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _on_quit_game() -> void:
	get_tree().quit()

func _activate_slot(index: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	var slot := _slots[index]
	var data: Dictionary = _slot_data[index]
	_select_slot(index)

	if str(data["kind"]) == "skill_slot":
		var skill_id := str(data.get("skill", ""))
		if skill_id.is_empty():
			show_toast("That skill slot is empty.  Open the skill library (K) to assign one.")
			return
		if slot.cooldown_remaining > 0.0:
			show_toast("%s is still recovering." % SKILL_LIBRARY.skill_name(skill_id))
			return
		if not _cast_skill(skill_id):
			return
		slot.start_cooldown(float(data["cooldown"]))
		return

	if slot.cooldown_remaining > 0.0:
		show_toast("That is still recovering.")
		return
	_use_quick_item(index)

## Fires the consumable assigned to item slot `index` (0-4 maps to keys 6-0).
## The cooldown only starts when the item was actually used, so a full-health
## potion or an empty stack never wastes the slot.
func _use_quick_item(index: int) -> void:
	if index < 0 or index >= ITEM_SLOT_COUNT or index + SLOT_COUNT >= _slots.size():
		return
	var slot := _slots[index + SLOT_COUNT]
	var data: Dictionary = _slot_data[index + SLOT_COUNT]
	var item_id := str(data.get("item_id", ""))
	if item_id.is_empty():
		show_toast("That quick slot is empty.  Drag a consumable from your satchel (I) to assign it.")
		return
	if slot.cooldown_remaining > 0.0:
		show_toast("That is still recovering.")
		return
	if _inventory.get_item_count(item_id) <= 0:
		show_toast("You have no %s left." % _inventory.get_item_display_name(item_id).to_lower())
		return
	if not _on_inventory_item_used(item_id):
		return
	var cooldown := float(data.get("cooldown", 0.0))
	if cooldown > 0.0:
		slot.start_cooldown(cooldown)

func _quick_item_cooldown(item_id: String) -> float:
	match item_id:
		"return":
			return 3.0
		"health", "health_greater", "mana", "mana_greater", "waybread", "elixir", "ember_tonic", "frost_salve", "smoke_bomb", "moonpetal":
			return 1.0
	return 0.0

## Paints one assigned item into the HUD quick bar and its data record.
func _apply_quick_item(index: int, item_id: String) -> void:
	if index < 0 or index >= ITEM_SLOT_COUNT or index + SLOT_COUNT >= _slots.size():
		return
	var slot := _slots[index + SLOT_COUNT]
	var data: Dictionary = _slot_data[index + SLOT_COUNT]
	var definition: Dictionary = _inventory.get_item_definition(item_id) if not item_id.is_empty() else {}
	if definition.is_empty():
		data["item_id"] = ""
		data["icon"] = null
		data["name"] = ""
		data["cooldown"] = 0.0
		data["stack"] = 0
		slot.clear_item()
		slot.tooltip_text = slot.empty_tooltip
		return
	var count := _inventory.get_item_count(item_id)
	data["item_id"] = item_id
	data["icon"] = definition["icon"]
	data["name"] = str(definition["name"])
	data["cooldown"] = _quick_item_cooldown(item_id)
	data["stack"] = count
	slot.set_item(definition["icon"], str(definition["name"]), count)
	slot.tooltip_text = "%s  ·  ×%d\nPress %s to use  ·  right-click to clear." % [
		str(definition["name"]), count, str(data["key"]),
	]

func _quick_items_snapshot() -> Array:
	var result: Array = []
	for i in ITEM_SLOT_COUNT:
		result.append(str(_slot_data[SLOT_COUNT + i].get("item_id", "")))
	return result

func _restore_quick_items(items: Array) -> void:
	for i in ITEM_SLOT_COUNT:
		var item_id := str(items[i]) if i < items.size() else ""
		if not item_id.is_empty() and _inventory.get_item_definition(item_id).is_empty():
			item_id = ""
		_apply_quick_item(i, item_id)
	_sync_item_stacks()
	_inventory.set_quick_items(_quick_items_snapshot())

## The satchel's mirrored strip changed a slot. Adopt its arrangement, refresh
## live stack counts and persist immediately.
func _on_quick_slots_changed(items: Array) -> void:
	for i in ITEM_SLOT_COUNT:
		_apply_quick_item(i, str(items[i]) if i < items.size() else "")
	_sync_item_stacks()
	_save_run()

## The HUD bar itself accepts a drag when the satchel is not covering it.
func _on_quick_item_dropped(payload: Variant, index: int) -> void:
	if typeof(payload) != TYPE_DICTIONARY:
		return
	var data: Dictionary = payload
	if str(data.get("origin", "")) != "inventory" or str(data.get("kind", "")) != "item":
		return
	_apply_quick_item(index, str(data.get("id", "")))
	_sync_item_stacks()
	_inventory.set_quick_items(_quick_items_snapshot())
	_save_run()

func _on_item_slot_clear_requested(index: int) -> void:
	_apply_quick_item(index, "")
	_inventory.set_quick_items(_quick_items_snapshot())
	_save_run()

func _cast_skill(skill_id: String) -> bool:
	if _player == null:
		return false
	var skill: Dictionary = SKILL_LIBRARY.SKILLS.get(skill_id, {})
	if skill.is_empty():
		return false
	var skill_name := str(skill["name"])
	var mana_cost := float(skill.get("mana", 0.0))
	if mana_cost > 0.0 and _mana < mana_cost:
		show_toast("Not enough mana for %s.  (%.0f needed)" % [skill_name, mana_cost])
		return false
	if not bool(_player.call("perform_skill", skill_id)):
		show_toast("You are in the middle of something else.")
		return false
	if mana_cost > 0.0:
		_mana = maxf(0.0, _mana - mana_cost)
		_refresh_vitals()
	# The library describes what a talent does; the HUD only applies the parts it
	# owns (vitals and travel). Damage, projectiles and poses belong to the hero.
	match str(skill.get("effect", "")):
		"heal":
			_health = minf(_max_health, _health + float(skill.get("amount", 0.0)))
			_refresh_vitals()
		"mana":
			_mana = minf(_max_mana, _mana + float(skill.get("amount", 0.0)))
			_refresh_vitals()
		"recall":
			_player.call("return_to_spawn")
		"fox_guard":
			_health = minf(_max_health, _health + float(skill.get("amount", 0.0)))
			_refresh_vitals()
		"lantern":
			_health = minf(_max_health, _health + float(skill.get("amount", 0.0)))
			_mana = minf(_max_mana, _mana + float(skill.get("mana_amount", 0.0)))
			_refresh_vitals()
	show_toast(str(skill.get("toast", "%s is cast." % skill_name)))
	return true

func _show_skills() -> void:
	if _skill_list == null:
		return
	if _skill_list.visible:
		_skill_list.close_panel()
		call_deferred("_update_cursor_state")
		return
	if _inventory.visible:
		_inventory.close()
	_skill_list.set_assigned(_assigned_skills())
	_skill_list.open_browser(_school_hint())
	_open_overlay(_skill_list as OverlayPanel)

func _school_hint() -> String:
	if not _allowed_school.is_empty() and SKILL_LIBRARY.SCHOOLS.has(_allowed_school):
		return _allowed_school
	if _player == null:
		return "sword"
	var weapon := str(_player.get("equipped_weapon"))
	return weapon if SKILL_LIBRARY.SCHOOLS.has(weapon) else "sword"

func _assigned_skills() -> Array:
	var result := []
	for i in SLOT_COUNT:
		result.append(str(_slot_data[i].get("skill", "")))
	return result

func _on_slot_assign_requested(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT or _skill_list == null:
		return
	if _inventory.visible:
		_inventory.close()
	_skill_list.set_assigned(_assigned_skills())
	_skill_list.open_for_slot(index, _school_hint())
	_open_overlay(_skill_list as OverlayPanel)

func _on_skill_chosen(skill_id: String, slot_index: int) -> void:
	if not SKILL_LIBRARY.is_valid_skill(skill_id):
		return
	if SKILL_LIBRARY.school_of(skill_id) != _allowed_school:
		show_toast("That talent belongs to another school.  Your studies follow the %s." % str(SKILL_LIBRARY.school(_allowed_school).get("name", _allowed_school)))
		return
	_assign_skill(slot_index, skill_id)
	_skill_list.set_assigned(_assigned_skills())
	_save_run()

func _on_skill_clear_requested(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return
	if str(_slot_data[slot_index].get("skill", "")).is_empty():
		return
	_set_slot_skill(slot_index, "")
	_skill_list.set_assigned(_assigned_skills())
	show_toast("Cleared skill slot %d." % (slot_index + 1))

func _assign_skill(slot_index: int, skill_id: String) -> void:
	var existing := _skill_slot_of(skill_id)
	if existing == slot_index:
		return
	var previous := str(_slot_data[slot_index].get("skill", ""))
	if existing >= 0:
		# Swap rather than duplicate: a talent can only sit in one slot.
		_set_slot_skill(existing, previous)
	_set_slot_skill(slot_index, skill_id)
	show_toast("%s assigned to slot %d.  Right-click a slot to change it." % [SKILL_LIBRARY.skill_name(skill_id), slot_index + 1])

func _set_slot_skill(slot_index: int, skill_id: String) -> void:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return
	var data: Dictionary = _slot_data[slot_index]
	var slot := _skill_slots[slot_index]
	if SKILL_LIBRARY.SKILLS.has(skill_id):
		var skill: Dictionary = SKILL_LIBRARY.SKILLS[skill_id]
		var school: Dictionary = SKILL_LIBRARY.school(str(skill.get("school", "")))
		data["skill"] = skill_id
		data["icon"] = skill["icon"]
		data["name"] = str(skill["name"])
		data["cooldown"] = float(skill["cooldown"])
		slot.set_item(skill["icon"], str(skill["name"]), 0)
		var tag := str(skill.get("tag", ""))
		if bool(skill.get("ultimate", false)) or tag == "ULTIMATE":
			tag = "ULTIMATE"
		var heading := "%s  ·  %s" % [str(school.get("name", "")).to_upper(), str(skill["name"])]
		if not tag.is_empty():
			heading = "%s  [%s]" % [heading, tag]
		slot.tooltip_text = "%s\n%s\n%.0f mana  ·  %.1f s recovery\nRight-click to reassign." % [
			heading,
			str(skill["description"]),
			float(skill.get("mana", 0.0)),
			float(skill.get("cooldown", 0.0)),
		]
	else:
		data["skill"] = ""
		data["icon"] = null
		data["name"] = ""
		data["cooldown"] = 0.0
		slot.clear_item()

func _skill_slot_of(skill_id: String) -> int:
	for i in SLOT_COUNT:
		if str(_slot_data[i].get("skill", "")) == skill_id:
			return i
	return -1

func _attack_with_equipped() -> void:
	if _player == null:
		return
	# A buffered press returns true and fires as soon as the swing recovers, so
	# the old "still recovering" nag only appears when the hero truly cannot act
	# (a cutscene or a skill cinch).
	if not bool(_player.call("attack")):
		show_toast("Steady.  Let this one finish.")

func _on_slot_activated(index: int) -> void:
	_activate_slot(index)

func _select_slot(index: int) -> void:
	_selected_slot = index
	for i in _slots.size():
		_slots[i].set_selected(i == index)

func _on_weapon_changed(weapon_id: String) -> void:
	_announced_weapon = weapon_id
	_update_weapon_label(weapon_id)
	_refresh_journal()
	_inventory.set_equipped(weapon_id)
	if _player != null:
		_inventory.set_equipped_offhand(str(_player.get("equipped_offhand")))
	var data: Dictionary = WeaponLibrary.WEAPONS.get(weapon_id, {})
	if not data.is_empty() and not _loading_run:
		var stance := ""
		if _player != null and _player.has_method("class_style"):
			var style: Dictionary = _player.call("class_style")
			stance = "  %s stance." % str(style.get("name", ""))
		show_toast("Equipped %s.%s" % [str(data["name"]), stance])

func _on_offhand_changed(offhand_id: String) -> void:
	_inventory.set_equipped_offhand(offhand_id)
	_refresh_journal()
	var data: Dictionary = OFFHAND_LIBRARY.get_offhand(offhand_id)
	if not data.is_empty() and not _loading_run:
		show_toast("Off-hand: %s.  %s" % [str(data["name"]), str(data["effect"])])
	if _player != null and str(_player.get("equipped_weapon")) in ["bow", "kitsune"] and not _loading_run:
		show_toast("%s is stowed: this weapon needs both hands." % str(data.get("name", "The off-hand")))
	if not _loading_run:
		_save_run()

func _on_attack_started(weapon_id: String) -> void:
	_update_weapon_label(weapon_id)
	_play_sfx("swing")

func _on_skill_started(skill_id: String) -> void:
	var school := SKILL_LIBRARY.school_of(skill_id)
	var cue := "skill_" + school
	if cue == "skill_":
		cue = "skill"
	_play_sfx(cue)

## The last blow of a chain gets an extra camera kick so the finisher reads
## heavier than the opener without slowing the whole game.
func _on_combo_finisher(_weapon_id: String) -> void:
	_add_camera_trauma(0.30)
	_play_sfx("heavy")

func _update_weapon_label(weapon_id: String) -> void:
	var data: Dictionary = WeaponLibrary.WEAPONS.get(weapon_id, {})
	if data.is_empty():
		_weapon_label.text = ""
		return
	var stance := ""
	if _player != null and _player.has_method("class_style"):
		var style: Dictionary = _player.call("class_style")
		stance = "  ·  %s" % str(style.get("name", "")).to_upper()
	_weapon_label.text = "%s  ·  %s%s" % [str(data["class"]).to_upper(), str(data["name"]).to_upper(), stance]

func _on_enemy_hit(target: Node, amount: float) -> void:
	_add_camera_trauma(clampf(0.10 + amount * 0.0025, 0.10, 0.26))
	_combo_count += 1
	_combo_timer = 1.5
	_show_combo()
	if target != null and target.is_in_group("training_dummy") and _quest_stage == 1:
		_dummies_hit += 1
		_refresh_progress()
		if _dummies_hit >= 3:
			_quest_stage = 2
			show_toast("Three clean strikes.  The Wayfarer is waiting by the well.")
		_refresh_quest()
	_refresh_journal()

func _on_interaction_changed(prompt: String) -> void:
	_current_prompt = prompt
	_prompt_text.text = prompt
	_update_prompt_visibility()

func _interact() -> void:
	if _player == null:
		return
	if not bool(_player.call("interact")):
		show_toast("There is nothing within reach.")

func _damage(amount: float) -> void:
	_health = maxf(1.0, _health - amount)
	_refresh_vitals()
	show_toast("You take %d damage.  (H / J to test)" % int(amount))

func _heal(amount: float) -> void:
	_health = minf(_max_health, _health + amount)
	_refresh_vitals()
	_play_sfx("heal")
	show_toast("You recover %d health." % int(amount))

func _toggle_inventory() -> void:
	if _inventory.visible:
		_inventory.close()
		call_deferred("_update_cursor_state")
		return
	_hide_overlays_immediately()
	_inventory.open()
	_inventory.set_equipped(str(_player.get("equipped_weapon")) if _player != null else "sword")
	_inventory.set_equipped_offhand(str(_player.get("equipped_offhand")) if _player != null else "shield")
	_sync_world_lock()
	_prompt.visible = false
	_update_cursor_state()

func _on_inventory_closed() -> void:
	_sync_world_lock()
	call_deferred("_update_cursor_state")
	_save_run()

## The player rearranged the satchel. Persist the new order immediately so a
## crash or quit cannot undo their chosen layout.
func _on_inventory_order_changed() -> void:
	_save_run()

func _on_inventory_weapon_selected(weapon_id: String) -> void:
	if _player == null:
		return
	# Each wayfarer walks one road: the armory only answers for the hero's own
	# arm, so a knight can never draw the bow.
	if weapon_id != CharacterLibrary.weapon_of(_character_id):
		var info: Dictionary = CharacterLibrary.get_character(_character_id)
		show_toast("The %s answers only to %s.  Your arm is the %s." % [
			str(WeaponLibrary.WEAPONS.get(weapon_id, {}).get("name", weapon_id)),
			_character_name,
			str(info.get("weapon", "sword")),
		])
		return
	_player.call("equip_weapon", weapon_id)
	_inventory.set_equipped(weapon_id)
	_save_run()

func _on_inventory_offhand_selected(offhand_id: String) -> void:
	if _player == null:
		return
	_player.call("equip_offhand", offhand_id)
	_inventory.set_equipped_offhand(offhand_id)

## Uses one carried item. Returns true only when the attempt actually consumed
## or changed something, so the quick bar can start a cooldown only on success.
func _on_inventory_item_used(item_id: String) -> bool:
	if GEAR_LIBRARY.is_gear(item_id):
		var equipped := _use_gear_item(item_id)
		if equipped:
			_sync_item_stacks()
			_save_run()
		return equipped
	var used := false
	match item_id:
		"health":
			used = _use_heal_item(item_id, 45.0, "The crimson draught restores 45 health.")
		"health_greater":
			used = _use_heal_item(item_id, 90.0, "The greater draught closes your wounds.")
		"mana":
			used = _use_mana_item(item_id, 40.0, "The azure draught restores 40 mana.")
		"mana_greater":
			used = _use_mana_item(item_id, 80.0, "The greater draught refills your reserve.")
		"waybread":
			used = _use_heal_item(item_id, 25.0, "The waybread restores 25 health.")
		"elixir":
			if _health >= _max_health - 0.5 and _mana >= _max_mana - 0.5:
				show_toast("You are already whole.")
				return false
			if not _consume_item(item_id):
				return false
			_health = minf(_max_health, _health + 60.0)
			_mana = minf(_max_mana, _mana + 50.0)
			_refresh_vitals()
			show_toast("The elixir restores 60 health and 50 mana.")
			used = true
		"ember_tonic":
			if not _consume_item(item_id):
				return false
			if _player != null:
				_player.call("apply_buff", "power", 6.0, 30.0, "Ember Tonic")
			show_toast("The ember tonic lends your arm +6 power for 30 seconds.")
			used = true
		"frost_salve":
			if not _consume_item(item_id):
				return false
			if _player != null:
				_player.call("apply_buff", "ward", 0.15, 30.0, "Frost Salve")
			show_toast("The frost salve numbs you to 15% of every blow for 30 seconds.")
			used = true
		"smoke_bomb":
			if not _consume_item(item_id):
				return false
			_break_enemy_focus()
			show_toast("Smoke bursts across the hall.  The beasts lose your scent.")
			used = true
		"moonpetal":
			if not _consume_item(item_id):
				return false
			_mana = minf(_max_mana, _mana + 20.0)
			if _player != null:
				_player.call("apply_buff", "mend", 3.0, 8.0, "Moonpetal")
			_refresh_vitals()
			show_toast("The moonpetal restores 20 mana and steadies your breathing.")
			used = true
		"torch":
			if _player != null:
				var on := bool(_player.call("is_torch_on"))
				_player.call("set_torch", not on)
				show_toast("You smother the torch.  The dusk returns." if on else "The pitch torch catches with a warm crackle.")
				used = true
		"return":
			if not _consume_item(item_id):
				return false
			if _player != null:
				_player.call("return_to_spawn")
			show_toast("The scroll's runes flare.  You stand beside the old well again.")
			used = true
		"map":
			_inventory.close()
			_show_map()
			used = true
		"soulstone":
			if not _consume_item(item_id):
				return false
			_health = minf(_max_health, _health + _max_health * 0.5)
			_mana = minf(_max_mana, _mana + _max_mana * 0.5)
			_refresh_vitals()
			show_toast("The soulstone dissolves into warm light.  Your wounds close.")
			used = true
		"ring":
			if not _consume_item(item_id):
				return false
			if _player != null:
				_player.call("upgrade_weapon_power", 2.0)
			show_toast("The band settles on your finger.  +2 attack power for the journey.")
			used = true
		"gold":
			if not _consume_item(item_id):
				return false
			_gold += 50
			_refresh_progress()
			show_toast("You empty the purse.  +50 gold.")
			used = true
		"key":
			show_toast("A cold iron key.  Somewhere below, a lock may still fit it.")
		"shield":
			if _player != null:
				_player.call("equip_offhand", "shield")
				_inventory.set_equipped_offhand("shield")
			show_toast("You take up the oaken shield.  It has seen worse roads.")
			used = true
		_:
			show_toast("You turn the keepsake over in your hand.")
	if used:
		_sync_item_stacks()
		_save_run()
	return used

func _consume_item(item_id: String) -> bool:
	if _inventory.get_item_count(item_id) <= 0:
		show_toast("You have no %s left." % _inventory.get_item_display_name(item_id).to_lower())
		return false
	return _inventory.consume_item(item_id)

func _use_heal_item(item_id: String, amount: float, message: String) -> bool:
	if _health >= _max_health - 0.5:
		show_toast("Your health is already full.")
		return false
	if not _consume_item(item_id):
		return false
	_health = minf(_max_health, _health + amount)
	_refresh_vitals()
	show_toast(message)
	return true

func _use_mana_item(item_id: String, amount: float, message: String) -> bool:
	if _mana >= _max_mana - 0.5:
		show_toast("Your mana is already full.")
		return false
	if not _consume_item(item_id):
		return false
	_mana = minf(_max_mana, _mana + amount)
	_refresh_vitals()
	show_toast(message)
	return true

## Binds a Hollow Crown relic. Relics are permanent stat upgrades rather than
## consumables: equipping one updates the paper-doll and the hero's run totals,
## and saves immediately through the caller's normal autosave.
func _equip_gear(item_id: String, announce := true) -> bool:
	var data := GEAR_LIBRARY.item_by_id(item_id)
	if data.is_empty():
		return false
	if str(data.get("class", "")) != _character_id:
		if announce:
			show_toast("This relic answers another path. Only your own class may bind it.")
		return false
	if _gear.has(item_id):
		return false
	# Only the best relic per slot counts. Binding a higher tier replaces the
	# old piece instead of stacking two heirlooms in the same armour slot.
	var slot := str(data.get("slot", ""))
	var tier := int(data.get("tier", 0))
	for owned_id in _gear.duplicate():
		var old := GEAR_LIBRARY.item_by_id(str(owned_id))
		if old.is_empty():
			continue
		if str(old.get("class", "")) != _character_id or str(old.get("slot", "")) != slot:
			continue
		if int(old.get("tier", 0)) >= tier:
			return false
		_gear.erase(owned_id)
	_gear.append(item_id)
	_apply_gear_stats(data, true)
	if _inventory != null:
		_inventory.set_gear(_gear)
		_inventory.set_hero_level(_level)
	if announce:
		_play_sfx("relic")
		var detail := GEAR_LIBRARY.stat_line(item_id)
		if detail.is_empty():
			show_toast("You bind %s." % str(data.get("name", item_id)), 3.4)
		else:
			show_toast("You bind %s.  %s" % [str(data.get("name", item_id)), detail], 3.8)
	return true

func _use_gear_item(item_id: String) -> bool:
	if GEAR_LIBRARY.class_of(item_id) != _character_id:
		show_toast("This relic answers another path. Only your own class may bind it.")
		return false
	if _gear.has(item_id):
		show_toast("You already carry this relic.")
		return false
	if not _consume_item(item_id):
		return false
	return _equip_gear(item_id)

## Rebuilds the whole standing bonus from the authoritative sources: level
## growth, Bran's forge work and the best owned relic per slot. Recomputing
## instead of adding means tier upgrades can never stack an old heirloom under a
## new one, and loading a save twice stays idempotent.
func _region_progression() -> Node:
	return get_node_or_null("/root/RegionProgression")

func can_apply_regional_gear(cost: int, _recipe: Dictionary) -> bool:
	return _gold >= cost

func apply_regional_gear(cost: int, _recipe: Dictionary) -> void:
	_gold = maxi(0, _gold - cost)
	_recompute_run_stats(false)
	_refresh_progress()
	_save_run()

func _recompute_run_stats(heal := false) -> void:
	var gear_total := GEAR_LIBRARY.total_bonus(_gear)
	var reg: Node = _region_progression()
	var regional: Dictionary = {"power": 0.0, "mitigation": 0.0, "health": 0.0, "mana": 0.0}
	if reg != null and reg.has_method("equipped_gear_bonus"):
		regional = reg.call("equipped_gear_bonus")
	for stat in ["power", "mitigation", "health", "mana"]:
		gear_total[stat] = float(gear_total.get(stat, 0.0)) + float(regional.get(stat, 0.0))
	var whetstones := 0
	var rivets := 0
	for purchase_id in _purchases.keys():
		var shop_ledger: Variant = _purchases[purchase_id]
		if shop_ledger is Dictionary:
			whetstones += int((shop_ledger as Dictionary).get("whetstone", 0))
			rivets += int((shop_ledger as Dictionary).get("rivet", 0))
	var power := POWER_PER_LEVEL * float(_level - 1) \
		+ 2.0 * float(whetstones) + float(gear_total.get("power", 0.0))
	var mitigation := MITIGATION_PER_LEVEL * float(_level - 1) \
		+ 0.03 * float(rivets) + float(gear_total.get("mitigation", 0.0))
	if _player != null:
		_player.call("set_run_bonuses", power, mitigation)
	var old_health := _max_health
	var old_mana := _max_mana
	_max_health = BASE_MAX_HEALTH + HEALTH_PER_LEVEL * float(_level - 1) \
		+ float(gear_total.get("health", 0.0))
	_max_mana = BASE_MAX_MANA + MANA_PER_LEVEL * float(_level - 1) \
		+ float(gear_total.get("mana", 0.0))
	if heal:
		_health = minf(_max_health, _health + maxf(0.0, _max_health - old_health))
		_mana = minf(_max_mana, _mana + maxf(0.0, _max_mana - old_mana))
	else:
		_health = minf(_health, _max_health)
		_mana = minf(_mana, _max_mana)
	_refresh_vitals()

func _apply_gear_stats(_data: Dictionary, heal := false) -> void:
	_recompute_run_stats(heal)

## Resolves a generic chest token such as `gear_head` to the current hero's
## next missing relic. If that slot is already filled, the next empty slot wins.
func _gear_for_token(token: String) -> String:
	var slot := str(token).trim_prefix("gear_")
	var item_id := GEAR_LIBRARY.next_upgrade(_character_id, _gear, slot, _level)
	if item_id.is_empty():
		item_id = GEAR_LIBRARY.next_upgrade(_character_id, _gear, "", _level)
	return item_id

func _grant_boss_hoard(variant: String) -> Array:
	var notes: Array = []
	var gold_bonus := 150
	_gold += gold_bonus
	notes.append("%d gold" % gold_bonus)
	var drops := [["health_greater", 2], ["mana_greater", 1], ["soulstone", 1]]
	if str(variant) == "ashen_sovereign":
		drops.append(["elixir", 2])
	for drop in drops:
		var item_id := str(drop[0])
		var amount := int(drop[1])
		var item_name := _inventory.get_item_display_name(item_id)
		if _inventory.add_item(item_id, amount):
			notes.append("%s ×%d" % [item_name, amount] if amount > 1 else item_name)
	var relic_id := GEAR_LIBRARY.next_upgrade(_character_id, _gear, "", _level)
	if not relic_id.is_empty():
		_equip_gear(relic_id, false)
		var relic_name := str(GEAR_LIBRARY.item_by_id(relic_id).get("name", relic_id))
		notes.append("%s (relic)" % relic_name)
	else:
		_gold += 120
		notes.append("120 gold")
	return notes

func _break_enemy_focus() -> void:
	if _player == null:
		return
	var origin: Vector3 = _player.global_position
	if _player.has_method("apply_buff"):
		_player.call("apply_buff", "haste", 0.25, 3.5, "Smoke Bomb")
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or not enemy is Node3D:
			continue
		var enemy_node := enemy as Node3D
		if enemy_node.global_position.distance_to(origin) > 9.5:
			continue
		var decoy := origin + Vector3(randf_range(-3.5, 3.5), 0.0, randf_range(-3.5, 3.5))
		if enemy.has_method("distract"):
			enemy.call("distract", decoy, 2.6)
		if enemy.has_method("apply_slow"):
			enemy.call("apply_slow", 0.45, 2.2)

## Called by dungeon chests. Adds the rolled haul to the satchel and purse,
## reports it in one toast, and writes the run so a cache cannot be farmed by
## quitting before the next autosave.
func grant_dungeon_loot(entries: Array, gold: int, source := "cache") -> void:
	var notes: Array[String] = []
	if gold > 0:
		_gold += gold
		notes.append("%d gold" % gold)
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item_id := str((entry as Dictionary).get("id", ""))
		var amount := int((entry as Dictionary).get("amount", 1))
		if item_id.is_empty() or amount <= 0:
			continue
		if REGIONAL_LOOT.MATERIALS.has(item_id):
			var reg := _region_progression()
			var world := get_tree().get_first_node_in_group("regional_world")
			if reg != null:
				reg.call("gather", str(world.get("region_id")) if world != null else "hearthmere", item_id, amount)
			var mat_name := str(REGIONAL_LOOT.MATERIALS[item_id].get("name", item_id))
			notes.append("%s ×%d" % [mat_name, amount])
			continue
		# Chests roll generic class tokens so the same cache is useful to every
		# hero. Resolve the token here, bind the relic straight onto the
		# paper-doll, and never let it take a satchel slot.
		if item_id.begins_with("gear_"):
			var relic_id := _gear_for_token(item_id)
			if not relic_id.is_empty():
				var relic_name := str(GEAR_LIBRARY.item_by_id(relic_id).get("name", relic_id))
				_equip_gear(relic_id, false)
				notes.append("%s (relic)" % relic_name)
			else:
				_gold += 90
				notes.append("90 gold (relics complete)")
			continue
		var item_name := _inventory.get_item_display_name(item_id)
		if _inventory.add_item(item_id, amount):
			notes.append("%s ×%d" % [item_name, amount] if amount > 1 else item_name)
		else:
			notes.append("no room for %s" % item_name)
	_refresh_progress()
	_sync_item_stacks()
	_save_run()
	if notes.is_empty():
		show_toast("The %s is empty." % source, 2.6)
		return
	_play_sfx("loot")
	var summary := ""
	for note in notes:
		if not summary.is_empty():
			summary += ", "
		summary += note
	show_toast("The %s yields %s." % [source, summary], 4.2)

func _show_journal() -> void:
	if _journal.visible:
		_journal.close_panel()
		call_deferred("_update_cursor_state")
		return
	_refresh_journal()
	_open_overlay(_journal)

func _refresh_journal() -> void:
	var weapon := str(_player.get("equipped_weapon")) if _player != null else "sword"
	var offhand := str(_player.get("equipped_offhand")) if _player != null else "shield"
	_journal.refresh(_quest_stage, _dummies_hit, weapon, offhand, _story_snapshot())

func _is_regional_world() -> bool:
	return get_tree().get_first_node_in_group("regional_world") != null

func _story_snapshot() -> Dictionary:
	var snap := {
		"story": _story_stage,
		"beasts": _beasts_culled,
		"side": _side_stage,
		"wolves": _wolves_culled,
		"shrine": _shrine_lit,
		"boss": _boss_defeated,
	}
	if _is_regional_world():
		var region := _current_realm_id()
		var reg := _region_progression()
		snap["regional"] = true
		snap["region"] = region
		snap["name"] = _character_name
		if reg != null:
			snap["main"] = reg.call("realm_quest_view", region, "main")
			snap["side"] = reg.call("realm_quest_view", region, "side")
			snap["sigils"] = reg.call("sigils")
	return snap

## The dungeon entrance asks this instead of reading the shrine node alone.
## Once the Rowan/shrine milestone is reached it stays true across saves, so a
## continued journey can always return to the Under-Reach.
func is_dungeon_unlocked() -> bool:
	return _shrine_lit or _story_stage >= 4 or _boss_defeated

func _show_map() -> void:
	if _map.visible:
		_map.close_panel()
		call_deferred("_update_cursor_state")
		return
	_open_overlay(_map)

func _show_settings() -> void:
	if _settings.visible:
		_settings.close_panel()
		call_deferred("_update_cursor_state")
		return
	_settings.set_hints_enabled(_hint_panel.visible)
	_settings.set_vignette_enabled(_vignette.visible)
	_open_overlay(_settings)

func _open_overlay(panel: OverlayPanel) -> void:
	if _inventory.visible:
		_inventory.close()
	for other in _overlays:
		if other != panel and other.visible:
			other.close_panel()
	panel.open()
	_sync_world_lock()
	_prompt.visible = false
	_update_cursor_state()

func _close_overlays() -> void:
	for panel in _overlays:
		if panel.visible:
			panel.close_panel()
	call_deferred("_update_cursor_state")

func _hide_overlays_immediately() -> void:
	for panel in _overlays:
		panel.visible = false
		panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _on_overlay_closed() -> void:
	_sync_world_lock()
	call_deferred("_update_cursor_state")

func _any_overlay_open() -> bool:
	if _overlays.is_empty():
		return false
	for panel in _overlays:
		if is_instance_valid(panel) and panel.visible:
			return true
	return false

func _external_overlay_open() -> bool:
	for key in _external_overlays.keys():
		if bool(_external_overlays[key]):
			return true
	return false

## World systems that own their own screen-space overlay (the waygate travel
## chart) register it here so the HUD releases the pointer and stops combat
## input while the chart is up.
func set_external_overlay_open(key: String, open: bool) -> void:
	if open:
		_external_overlays[key] = true
		if _inventory != null and _inventory.visible:
			_inventory.close()
		for panel in _overlays:
			if is_instance_valid(panel) and panel.visible:
				panel.close_panel()
	else:
		_external_overlays.erase(key)
	_sync_world_lock()
	_update_cursor_state()

func _input_blocked() -> bool:
	return _death_pending or _any_overlay_open() or _external_overlay_open() or (_inventory != null and _inventory.visible)

## Public so gameplay systems (the camera, player controls) can stand down while
## any interactive HUD window owns the pointer.
func is_ui_active() -> bool:
	return _input_blocked()

func _sync_world_lock() -> void:
	var blocked := _input_blocked()
	if _player != null:
		_player.call("set_movement_locked", blocked)
		if blocked:
			_player.call("set_aim_facing", false)
	_update_prompt_visibility()

## The pointer is a true screen-space cursor. The HUD casts a camera ray through
## it onto the ground plane, clamps the hit to the hero's reach and hands that
## world point to the player, so aiming is always exactly where the pointer sits
## while WASD movement stays free. Overlays hide the aim line but never the
## cursor itself.
func _update_aim() -> void:
	if _player == null:
		return
	var viewport := get_viewport()
	var mouse := viewport.get_mouse_position()
	var blocked := _input_blocked()
	if _reticle != null:
		_reticle.call("set_aim_visible", not blocked)
	_player.call("set_aim_facing", not blocked)
	if blocked:
		return
	var camera := viewport.get_camera_3d()
	if camera == null:
		return
	var player_position: Vector3 = _player.global_position
	var screen_center := viewport.get_visible_rect().size * 0.5
	var offset := mouse - screen_center
	var aim: Vector3
	var ray_origin := camera.project_ray_origin(mouse)
	var ray_normal := camera.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, player_position.y).intersects_ray(ray_origin, ray_normal)
	if hit != null:
		aim = hit as Vector3
	else:
		# The pointer is above the horizon: fall back to the camera's ground
		# basis so the hero still turns sensibly instead of snapping.
		if offset.length() < 6.0:
			return
		var camera_basis := camera.global_transform.basis
		var right := camera_basis.x
		right.y = 0.0
		var forward := -camera_basis.z
		forward.y = 0.0
		if right.length_squared() < 0.001 or forward.length_squared() < 0.001:
			return
		var direction := (right.normalized() * offset.x - forward.normalized() * offset.y).normalized()
		aim = player_position + direction * 8.0
	var flat := Vector3(aim.x - player_position.x, 0.0, aim.z - player_position.z)
	if flat.length() > 18.0:
		flat = flat.normalized() * 18.0
	elif flat.length() < 0.35:
		flat = -_player.global_transform.basis.z
		flat.y = 0.0
		flat = flat.normalized() * 3.0
	_aim_point = player_position + flat
	_aim_point.y = player_position.y
	_has_aim = true
	_player.call("set_aim_point", _aim_point)

func _update_prompt_visibility() -> void:
	_prompt.visible = not _input_blocked() and not _current_prompt.is_empty()

func show_wayfarer_dialogue() -> void:
	if _dialogue == null:
		return
	var body := ""
	var choices: Array = []
	match _quest_stage:
		0:
			body = "You have the look of someone between roads, friend. The straw men by the well won't mind a few honest blows. Strike three of them cleanly and I'll pay you a wayfarer's wage."
			choices = [
				{"id": "accept", "label": "I'll take the errand"},
				{"id": "close", "label": "Another time"},
			]
		1:
			body = "Three clean strikes, friend. The dummies don't bite, and the Reach has been quiet all evening. I'll be here when you're done."
			choices = [{"id": "close", "label": "I'll see it done"}]
		2:
			body = "Ah, there you are. The straw men are still standing, which is more than I can say for my purse. A promise is a promise."
			choices = [
				{"id": "reward", "label": "Take the purse"},
				{"id": "close", "label": "Not yet"},
			]
		_:
			body = "The well is deep and the road is long, but you've earned a warm fire and a full purse. Go well, %s. The Reach will remember you." % _character_name
			choices = [{"id": "close", "label": "Go well"}]
	_open_dialogue("The Wayfarer", body, choices)

func show_well_dialogue() -> void:
	_open_dialogue(
		"The Old Well",
		"The water is black and very still. Your lantern light sinks a little way, then is swallowed. Far below, a bucket knocks softly against stone. The rope is frayed, and the air smells of rain.",
		[{"id": "close", "label": "Step back from the well"}]
	)

func show_npc_dialogue(npc_id: String) -> void:
	match npc_id:
		"elder_rowan":
			_show_elder_dialogue()
		"mira":
			_show_mira_dialogue()
		"bran":
			_show_bran_dialogue()
		"tomas":
			_show_tomas_dialogue()
		"nell":
			_open_dialogue(
				"Nell",
				"Elder Rowan keeps the hall at the head of the square. If you mean to go through the south gate, hear him first. The briars have been closer this season than I like.",
				[{"id": "close", "label": "Thank you, Nell"}]
			)
		"garrick":
			_open_dialogue(
				"Old Garrick",
				"The gate road runs south, past the last lamp and under the ruined arch. Bramblehogs in the grass, lantern-moths in the briars, and lights that move when the wind does not. Keep your shield arm loose.",
				[{"id": "close", "label": "I'll mind the road"}]
			)
		"wren":
			_open_dialogue(
				"Wren",
				"The wayshrine used to burn green every dusk. My grandmother said it held the briars back. Now it is cold, and the Warden walks in the far clearing. If Rowan asks you to light it, do not go alone in the dark.",
				[{"id": "close", "label": "I'll remember"}]
			)
		"hollis":
			_show_hollis_dialogue()
		"maelin":
			_show_maelin_dialogue()
		"pip":
			_show_pip_dialogue()
		"tilda":
			_show_tilda_dialogue()
		_:
			_open_dialogue(
				"Townsfolk",
				"Good evening, traveler. Hearthmere has a warm fire and a long road, and you look like you have met both.",
				[{"id": "close", "label": "Good evening"}]
			)

func _show_elder_dialogue() -> void:
	match _story_stage:
		0:
			_open_dialogue(
				"Elder Rowan",
				"You have the look of someone between roads, friend. Hearthmere has a gate that no longer keeps the dark out. Bramblehogs and hollow scarecrows press the Thorned Field, and the old wayshrine has gone cold. Will you take up the watch?",
				[
					{"id": "story_accept", "label": "I'll take up the watch"},
					{"id": "close", "label": "Another time"},
				]
			)
		1:
			_open_dialogue(
				"Elder Rowan",
				"Eight beasts, friend. Not a hunt for sport, but a thinning of the field. Drive them back from the gate road and return to me. The town will sleep easier for it.",
				[{"id": "close", "label": "I'll see it done"}]
			)
		2:
			_open_dialogue(
				"Elder Rowan",
				"You have done what the gate guard could not. Take this purse, and hear the rest. The briars will not truly retreat until the wayshrine burns again.",
				[
					{"id": "story_claim", "label": "Take the first payment"},
					{"id": "close", "label": "Not yet"},
				]
			)
		3:
			_open_dialogue(
				"Elder Rowan",
				"The wayshrine lies southwest of the field, ringed by leaning stones. Carry a light and touch the crystal. When it wakes, the Warden will know, and it will come for you. Be ready.",
				[{"id": "close", "label": "I'll light it"}]
			)
		4:
			_open_dialogue(
				"Elder Rowan",
				"The shrine burns, and the briars are pulling back. But the Briar Warden has woken in the far clearing. End it, and Hearthmere will owe you a debt we cannot quickly repay.",
				[{"id": "close", "label": "I'll end it"}]
			)
		5:
			_open_dialogue(
				"Elder Rowan",
				"The Warden is fallen. I did not think to see the field quiet again. Stand still a moment, friend. Hearthmere has more than coin to give you.",
				[
					{"id": "story_final", "label": "Accept the elder's gift"},
					{"id": "close", "label": "Later"},
				]
			)
		_:
			_open_dialogue(
				"Elder Rowan",
				"The gate stands open and the road is quiet. You have done Hearthmere a great service, %s. Warm your hands at any fire in this town, and know that the Reach remembers." % _character_name,
				[{"id": "close", "label": "Go well, Elder"}]
			)

func _show_mira_dialogue() -> void:
	var extra := " The roads have been unkind to travelers, so I keep the good draughts under the counter."
	if _story_stage >= 3 and not _shrine_lit:
		extra = " If you are going to the shrine, take a light and a spare draught. The briars do not bargain."
	elif _shrine_lit:
		extra = " The green light on the horizon is a fine sight. I have been selling more lantern oil than I know what to do with."
	_open_dialogue(
		"Mira",
		"Potions, waybread and moonpetal, all honest and most of it fresh. Coin first, questions after." + extra,
		[
			{"id": "shop_mira", "label": "Browse Mira's wares"},
			{"id": "close", "label": "Just passing through"},
		]
	)

func _show_bran_dialogue() -> void:
	var extra := " I can hone an edge or set a rivet in that shield of yours. Permanent work, not market polish."
	if _story_stage >= 3 and not _shrine_lit:
		extra = " If you mean to wake the shrine, have your steel seen to first. The Warden does not care how brave you are."
	elif _shrine_lit:
		extra = " That green light means the field is stirring. Good. A forge likes a little work."
	_open_dialogue(
		"Bran",
		"The forge is hot and the anvil is free. What needs mending?" + extra,
		[
			{"id": "shop_bran", "label": "Browse Bran's forge"},
			{"id": "close", "label": "Nothing today"},
		]
	)

func _show_tomas_dialogue() -> void:
	match _side_stage:
		0:
			_open_dialogue(
				"Tomas",
				"The bramblehogs have been at my traps again. Four of them, maybe more, rooting up the field beyond the gate. I would go myself, but someone has to hold this gate. Thin them out and I'll make it worth your while.",
				[
					{"id": "tomas_accept", "label": "I'll hunt the bramblehogs"},
					{"id": "close", "label": "Not now"},
				]
			)
		1:
			_open_dialogue(
				"Tomas",
				"Four bramblehogs. They root along the field and the ruined arch. They charge in a straight line, then have to turn about. Use that.",
				[{"id": "close", "label": "I'll find them"}]
			)
		2:
			_open_dialogue(
				"Tomas",
				"That is the last of them. The traps will hold now. Here, take this. A hunter pays what a hunter promises.",
				[
					{"id": "tomas_claim", "label": "Take the hunter's purse"},
					{"id": "close", "label": "Later"},
				]
			)
		_:
			_open_dialogue(
				"Tomas",
				"The field is quieter for your work, friend. If the briars send more, I know who to call.",
				[{"id": "close", "label": "Good hunting, Tomas"}]
			)

func _show_hollis_dialogue() -> void:
	var extra := " Rooms are clean, the stew is thick, and the fire is banked all night."
	if _story_stage >= 3 and not _shrine_lit:
		extra = " If you are for the shrine, sleep first. The briars do not respect a tired sword arm."
	elif _shrine_lit:
		extra = " Green light over the field and a full common room. Best trade I have had in years."
	_open_dialogue(
		"Hollis",
		"The Wayfarer's Rest is the only roof in Hearthmere that welcomes coin after dark. Pull up a bench and let the road cool off your boots." + extra,
		[{"id": "close", "label": "I'll keep you in mind"}]
	)

func _show_maelin_dialogue() -> void:
	var extra := " The Reach remembers every kindness, even the small ones."
	if _story_stage >= 3 and not _shrine_lit:
		extra = " The shrine is dark, and the briars press close. Light it if Rowan sends you, and come back to give thanks."
	elif _shrine_lit:
		extra = " The green light is back on the horizon. I have not slept this well in a season."
	_open_dialogue(
		"Sister Maelin",
		"This chapel has stood longer than the gate. I keep the candles lit for travelers who do not come back, and for the ones who do." + extra,
		[{"id": "close", "label": "Walk in the light"}]
	)

func _show_pip_dialogue() -> void:
	var extra := " The grey mare is gentle, but she bites if you offer her the wrong apple."
	if _shrine_lit:
		extra = " With the field quiet, Da sent me out to bring the herd in before dusk. First time in weeks."
	_open_dialogue(
		"Pip",
		"I mind the stable. Brushing, feeding, mucking, mostly mucking. If you need a horse, ask Da, not me." + extra,
		[{"id": "close", "label": "Mind the muck, Pip"}]
	)

func _show_tilda_dialogue() -> void:
	var extra := " Wool, linen, and a good blue dye that does not run in the rain."
	if _story_stage >= 3 and not _shrine_lit:
		extra = " I have been weaving warm cloaks. If you mean to go south, take one."
	elif _shrine_lit:
		extra = " The market is busy again. I have sold more cloth this week than all last month."
	_open_dialogue(
		"Tilda",
		"My loom faces the gate road, so I see everyone come and go. You are the one who has been thinning the field, aren't you?" + extra,
		[{"id": "close", "label": "Keep the loom turning"}]
	)

func _open_dialogue(speaker: String, body: String, choices: Array) -> void:
	if _dialogue == null:
		return
	if _inventory.visible:
		_inventory.close()
	for other in _overlays:
		if other != _dialogue and other.visible:
			other.close_panel()
	_dialogue.present(speaker, body, choices)
	_sync_world_lock()
	_prompt.visible = false
	_update_cursor_state()

func _on_dialogue_choice(choice_id: String) -> void:
	var parts := choice_id.split(":")
	if parts.size() >= 2:
		var reg := _region_progression()
		var region := str(parts[parts.size() - 1])
		match str(parts[0]):
			"rs_shop":
				_dialogue.close_panel()
				open_realm_shop(region)
				return
			"rs_forge":
				_dialogue.close_panel()
				open_realm_forge(region)
				return
			"rs_guild":
				_dialogue.close_panel()
				if reg != null and reg.has_method("open_contract_board"):
					reg.call("open_contract_board", region)
				return
			"rs_rest":
				_dialogue.close_panel()
				_realm_rest(region)
				return
			"rs_soul":
				_claim_soul_sigil(region)
				return
			"realm_accept":
				var track := str(parts[1]) if parts.size() >= 3 else "main"
				if reg != null and bool(reg.call("accept_realm_quest", region, track)):
					_play_sfx("quest")
					_refresh_quest()
					show_realm_dialogue(region, RealmLore.giver_role(track))
				return
			"realm_claim":
				var claim_track := str(parts[1]) if parts.size() >= 3 else "main"
				if reg != null and bool(reg.call("claim_realm_quest", region, claim_track)):
					_play_sfx("quest")
					_refresh_quest()
					show_realm_dialogue(region, RealmLore.giver_role(claim_track))
				return
	match choice_id:
		"accept":
			if _quest_stage == 0:
				_quest_stage = 1
				_dummies_hit = 0
				_refresh_quest()
				show_toast("Errand accepted.  Strike the practice dummies three times.")
			_dialogue.present(
				"The Wayfarer",
				"Three clean strikes, friend. The dummies don't bite. I'll be here when you're done.",
				[{"id": "close", "label": "I'll see it done"}]
			)
		"reward":
			if _quest_stage == 2:
				_quest_stage = 3
				_gold += QUEST_REWARD
				_add_xp(500.0)
				_refresh_progress()
				_refresh_quest()
				_play_sfx("quest")
				show_toast("The Wayfarer pays you %d gold.  The errand is complete." % QUEST_REWARD)
			_dialogue.close_panel()
		"story_accept":
			if _story_stage == 0:
				_story_stage = 1
				_beasts_culled = 0
				_refresh_quest()
				show_toast("The Briar Watch begins.  Cull %d beasts in the Thorned Field." % STORY_BEASTS_REQUIRED)
			_dialogue.present(
				"Elder Rowan",
				"Eight beasts, friend. Drive them back from the gate road and return to me. The town will sleep easier for it.",
				[{"id": "close", "label": "I'll see it done"}]
			)
		"story_claim":
			if _story_stage == 2:
				_story_stage = 3
				_gold += STORY_REWARD_A_GOLD
				_add_xp(STORY_REWARD_A_XP)
				_refresh_progress()
				_refresh_quest()
				_play_sfx("quest")
				show_toast("Elder Rowan pays you %d gold and %s experience." % [STORY_REWARD_A_GOLD, _format_number(STORY_REWARD_A_XP)])
			_dialogue.present(
				"Elder Rowan",
				"The wayshrine lies southwest of the field, ringed by leaning stones. Carry a light and touch the crystal. When it wakes, the Warden will know, and it will come for you. Be ready.",
				[{"id": "close", "label": "I'll light it"}]
			)
		"story_final":
			if _story_stage == 5:
				_story_stage = 6
				_gold += STORY_REWARD_B_GOLD
				_add_xp(STORY_REWARD_B_XP)
				_refresh_progress()
				_refresh_quest()
				_play_sfx("quest")
				show_toast("Hearthmere pays its debt: %d gold and %s experience." % [STORY_REWARD_B_GOLD, _format_number(STORY_REWARD_B_XP)])
			_dialogue.present(
				"Elder Rowan",
				"The gate stands open and the road is quiet. You have done Hearthmere a great service, %s. Warm your hands at any fire in this town, and know that the Reach remembers." % _character_name,
				[{"id": "close", "label": "Go well, Elder"}]
			)
		"tomas_accept":
			if _side_stage == 0:
				_side_stage = 1
				_wolves_culled = 0
				_refresh_quest()
				show_toast("Tomas's Hunt begins.  Kill %d bramblehogs in the Thorned Field." % STORY_SIDE_WOLVES_REQUIRED)
			_dialogue.present(
				"Tomas",
				"Four bramblehogs. They root along the field and the ruined arch. They charge in a straight line, then have to turn about. Use that.",
				[{"id": "close", "label": "I'll find them"}]
			)
		"tomas_claim":
			if _side_stage == 2:
				_side_stage = 3
				_gold += SIDE_REWARD_GOLD
				_add_xp(SIDE_REWARD_XP)
				_refresh_progress()
				_refresh_quest()
				_play_sfx("quest")
				show_toast("Tomas pays you %d gold and %s experience." % [SIDE_REWARD_GOLD, _format_number(SIDE_REWARD_XP)])
			_dialogue.close_panel()
		"shop_mira":
			_open_shop("mira")
		"shop_bran":
			_open_shop("bran")
		_:
			_dialogue.close_panel()

func _on_hints_toggled(enabled: bool) -> void:
	_hint_panel.visible = enabled

func _on_vignette_toggled(enabled: bool) -> void:
	_vignette.visible = enabled

func _on_camera_sensitivity_changed(scale: float) -> void:
	_apply_camera_sensitivity(scale)

func _apply_camera_sensitivity(scale: float) -> void:
	var camera := get_tree().get_first_node_in_group("follow_camera")
	if camera == null:
		# The camera may not be registered on the very first frame; wait one
		# frame rather than deferring forever in scenes without a camera.
		await get_tree().process_frame
		if not is_inside_tree():
			return
		camera = get_tree().get_first_node_in_group("follow_camera")
	if camera != null and camera.has_method("set_sensitivity_scale"):
		camera.call("set_sensitivity_scale", scale)

func _on_restart_requested() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

# ---------------------------------------------------------------------------
# Shops
# ---------------------------------------------------------------------------

func _open_shop(shop_id: String) -> void:
	if _shop == null:
		return
	var data: Dictionary = SHOP_STOCK.get(shop_id, {})
	if data.is_empty():
		return
	_shop.call(
		"present",
		shop_id,
		str(data["title"]),
		str(data["subtitle"]),
		str(data["description"]),
		data["stock"],
		_gold,
		_purchases.get(shop_id, {}),
		_shop_note(shop_id)
	)
	_open_overlay(_shop)

func _shop_note(shop_id: String) -> String:
	if shop_id == "bran":
		var bran_ledger: Dictionary = _purchases["bran"]
		var whetstones := int(bran_ledger.get("whetstone", 0))
		var rivets := int(bran_ledger.get("rivet", 0))
		return "Bran's work so far:  %d whetstones (+%d power)  ·  %d rivets (+%d%% guard)." % [
			whetstones, whetstones * 2, rivets, rivets * 3,
		]
	var ledger: Dictionary = _purchases.get(shop_id, {})
	var bought := 0
	for value in ledger.values():
		bought += int(value)
	return "Mira's ledger:  %d purchases this evening." % bought

func _all_purchase_ids() -> Array:
	var ids: Array = ["mira", "bran"]
	for id in RealmServices.shop_ids():
		if not ids.has(str(id)):
			ids.append(str(id))
	return ids

func _purchase_ledger(shop_id: String) -> Dictionary:
	if not _purchases.has(shop_id) or not (_purchases[shop_id] is Dictionary):
		_purchases[shop_id] = {}
	return _purchases[shop_id]

## Adds a realm Sigil to the satchel as an item. Called by RegionProgression
## the moment the hero touches the fallen guardian's soul.
func add_sigil_item(region_id: String) -> void:
	var item_id := "sigil_%s" % region_id
	if _inventory == null or _inventory.get_item_count(item_id) > 0:
		return
	if _inventory.add_item(item_id, 1):
		show_toast("The Sigil of %s is placed in your satchel." % str(RegionAtlas.profile(region_id).get("name", region_id)), 3.4)

## ---------------------------------------------------------------------------
## Dedicated per-realm merchant and forge overlays
## ---------------------------------------------------------------------------

func _detach_realm_overlay(panel: OverlayPanel) -> void:
	if panel == null:
		return
	_overlays.erase(panel)
	if is_instance_valid(panel):
		panel.queue_free()

func _realm_shop_for(region_id: String) -> RealmShopUI:
	if _realm_shop != null and is_instance_valid(_realm_shop) and _realm_shop_region == region_id:
		return _realm_shop
	_detach_realm_overlay(_realm_shop)
	_realm_shop = RealmUIFactory.create_shop(region_id)
	_realm_shop_region = region_id
	$Root.add_child(_realm_shop)
	_realm_shop.opened.connect(_on_cursor_panel_opened)
	_realm_shop.closed.connect(_on_overlay_closed)
	_realm_shop.purchase_requested.connect(_on_realm_shop_purchase.bind(region_id))
	_overlays.append(_realm_shop)
	return _realm_shop

func open_realm_shop(region_id: String) -> void:
	if not RegionAtlas.is_active_realm(region_id):
		region_id = _current_realm_id()
	var ui := _realm_shop_for(region_id)
	var data := RealmServices.shop_for(region_id)
	ui.present(region_id, data, _gold, _purchase_ledger(region_id), _realm_shop_note(region_id))
	_open_overlay(ui)

func _realm_shop_note(region_id: String) -> String:
	var ledger := _purchase_ledger(region_id)
	var bought := 0
	for value in ledger.values():
		bought += int(value)
	var meta := RealmServices.shop_meta(region_id)
	return "%s's ledger:  %d purchases tonight.  %s" % [str(meta.get("keeper", "Keeper")), bought, str(meta.get("flavor", ""))]

func _on_realm_shop_purchase(item_id: String, region_id: String) -> void:
	var data := RealmServices.shop_for(region_id)
	var entry := {}
	for candidate in data.get("stock", []):
		if str((candidate as Dictionary).get("id", "")) == item_id:
			entry = candidate
			break
	if entry.is_empty():
		return
	var ledger := _purchase_ledger(region_id)
	var bought := int(ledger.get(item_id, 0))
	var limit := int(entry.get("max", 0))
	if limit > 0 and bought >= limit:
		_play_sfx("deny")
		show_toast("That is all they will part with tonight.")
		return
	var price := int(entry.get("price", 0))
	if price > _gold:
		_play_sfx("deny")
		show_toast("Not enough gold.  (%d needed)" % price)
		return
	var bought_name := str(entry.get("name", item_id))
	if item_id != "whetstone" and item_id != "rivet":
		if not _inventory.add_item(item_id):
			_play_sfx("deny")
			show_toast("Your satchel has no room for that.")
			return
	_gold -= price
	ledger[item_id] = bought + 1
	_purchases[region_id] = ledger
	_recompute_run_stats(false)
	_refresh_progress()
	_sync_item_stacks()
	_save_run()
	_play_sfx("buy")
	open_realm_shop(region_id)
	var keeper := str(RealmServices.shop_meta(region_id).get("keeper", "The keeper"))
	if item_id == "whetstone":
		show_toast("%s hones your weapon.  +2 attack power." % keeper)
	elif item_id == "rivet":
		show_toast("%s sets a rivet in your guard.  +3%% damage reduction." % keeper)
	else:
		show_toast("You buy %s for %d gold." % [bought_name, price])

func _realm_forge_for(region_id: String) -> RealmForgeUI:
	if _realm_forge != null and is_instance_valid(_realm_forge) and _realm_forge_region == region_id:
		return _realm_forge
	_detach_realm_overlay(_realm_forge)
	_realm_forge = RealmUIFactory.create_forge(region_id)
	_realm_forge_region = region_id
	$Root.add_child(_realm_forge)
	_realm_forge.opened.connect(_on_cursor_panel_opened)
	_realm_forge.closed.connect(_on_overlay_closed)
	_realm_forge.craft_requested.connect(_on_realm_forge_craft.bind(region_id))
	_overlays.append(_realm_forge)
	return _realm_forge

func open_realm_forge(region_id: String) -> void:
	if not RegionAtlas.is_active_realm(region_id):
		region_id = _current_realm_id()
	var ui := _realm_forge_for(region_id)
	var data := RealmServices.forge_for(region_id)
	var counts := {}
	var reg := _region_progression()
	var ids: Array = reg.call("gear_ids_for_region", region_id) if reg != null else []
	for gear_id in ids:
		var gear: Dictionary = REGIONAL_LOOT.GEAR.get(str(gear_id), {})
		for mat_id in (gear.get("materials", {}) as Dictionary).keys():
			if not counts.has(str(mat_id)):
				counts[str(mat_id)] = int(reg.call("material_count", str(mat_id))) if reg != null else 0
	ui.present(region_id, data, _gold, counts, _realm_forge_entries(region_id), _realm_forge_note(region_id))
	_open_overlay(ui)

func _realm_forge_entries(region_id: String) -> Array:
	var entries: Array = []
	var reg := _region_progression()
	if reg == null:
		return entries
	var equipped: Dictionary = reg.call("equipped_gear") if reg.has_method("equipped_gear") else {}
	var ids: Array = reg.call("gear_ids_for_region", region_id)
	for raw_id in ids:
		var gear_id := str(raw_id)
		var gear: Dictionary = REGIONAL_LOOT.GEAR.get(gear_id, {})
		if gear.is_empty():
			continue
		var recipe: Dictionary = gear.get("materials", {})
		var requirements: Array = []
		var materials_ok := true
		for mat_id in recipe.keys():
			var need := int(recipe[mat_id])
			var have := int(reg.call("material_count", str(mat_id)))
			var ok := have >= need
			if not ok:
				materials_ok = false
			var mat_name := str(REGIONAL_LOOT.MATERIALS.get(str(mat_id), {}).get("name", str(mat_id)))
			requirements.append({"name": mat_name, "have": have, "need": need, "ok": ok})
		var slot := str(gear.get("slot", "trinket"))
		var previous_id := str(equipped.get(slot, ""))
		var previous: Dictionary = REGIONAL_LOOT.GEAR.get(previous_id, {})
		var slot_blocked := not previous_id.is_empty() and int(previous.get("tier", 0)) >= int(gear.get("tier", 0))
		entries.append({
			"id": gear_id,
			"name": str(gear.get("name", gear_id)),
			"slot": slot.to_upper(),
			"desc": str(gear.get("desc", "")),
			"cost": int(gear.get("cost", 0)),
			"stat_line": REGIONAL_LOOT.stat_line({"bonus": gear.get("bonus", {})}),
			"requirements": requirements,
			"materials_ok": materials_ok,
			"blocked": slot_blocked,
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int((REGIONAL_LOOT.GEAR.get(str(a["id"]), {}) as Dictionary).get("tier", 1)) != int((REGIONAL_LOOT.GEAR.get(str(b["id"]), {}) as Dictionary).get("tier", 1)):
			return int((REGIONAL_LOOT.GEAR.get(str(a["id"]), {}) as Dictionary).get("tier", 1)) < int((REGIONAL_LOOT.GEAR.get(str(b["id"]), {}) as Dictionary).get("tier", 1))
		return str(a["id"]) < str(b["id"])
	)
	return entries

func _realm_forge_note(region_id: String) -> String:
	var equipped: Dictionary = {}
	var reg := _region_progression()
	if reg != null and reg.has_method("equipped_gear"):
		equipped = reg.call("equipped_gear")
	if equipped.is_empty():
		return "Nothing from this forge is worn yet."
	var names: Array[String] = []
	for gear_id in equipped.values():
		var gear: Dictionary = REGIONAL_LOOT.GEAR.get(str(gear_id), {})
		names.append("%s (%s)" % [str(gear.get("name", gear_id)), str(gear.get("slot", "gear")).to_upper()])
	return "Worn: %s" % "  ·  ".join(names)

func _on_realm_forge_craft(gear_id: String, region_id: String) -> void:
	var reg := _region_progression()
	if reg == null:
		return
	if bool(reg.call("craft_gear", region_id, gear_id)):
		_play_sfx("relic")
	else:
		_play_sfx("deny")
	open_realm_forge(region_id)

## ---------------------------------------------------------------------------
## Realm dialogue (guildmaster / quartermaster / keepers / guide / soul)
## ---------------------------------------------------------------------------

func _lore_fill(text: String) -> String:
	return text.replace("%s", _character_name)

func show_realm_dialogue(region_id: String, role: String) -> void:
	if not RegionAtlas.is_active_realm(region_id):
		region_id = "hearthmere"
	var reg := _region_progression()
	var base_role := role.get_slice(":", 0)
	match base_role:
		"guildmaster", "quartermaster":
			var track := "main" if base_role == "guildmaster" else "side"
			var view: Dictionary = reg.call("realm_quest_view", region_id, track) if reg != null else {}
			var giver := str(view.get("giver_name", RealmLore.role_name(region_id, base_role)))
			var body := ""
			var choices: Array = []
			match str(view.get("status", "offer")):
				"offer":
					body = _lore_fill(str(view.get("offer", "")))
					choices.append({"id": "realm_accept:%s:%s" % [track, region_id], "label": "Accept: %s" % str(view.get("title", "the charge"))})
					choices.append({"id": "close", "label": "Another time"})
				"active":
					body = _lore_fill(str(view.get("active", "")))
					choices.append({"id": "close", "label": "I'll see it done"})
				"ready":
					body = _lore_fill(str(view.get("ready", "")))
					choices.append({"id": "realm_claim:%s:%s" % [track, region_id], "label": "Claim %d gold and %s XP" % [int(view.get("reward_gold", 0)), _format_number(float(view.get("reward_xp", 0.0)))]})
					choices.append({"id": "close", "label": "Not yet"})
				_:
					body = _lore_fill(str(view.get("done", "")))
					choices.append({"id": "close", "label": "Go well"})
			if base_role == "guildmaster" or base_role == "quartermaster":
				var board_first := choices.size() > 0
				var board_choice := {"id": "rs_guild:%s" % region_id, "label": "Study the guild contract board"}
				if board_first:
					choices.insert(0, board_choice)
				else:
					choices.append(board_choice)
			_open_dialogue(giver, body, choices)
		"merchant":
			var data := RealmServices.shop_for(region_id)
			var keeper := str(data.get("keeper", RealmLore.role_name(region_id, "merchant")))
			_open_dialogue(keeper, "%s  \"%s\"" % [str(data.get("description", "")), str(data.get("flavor", ""))], [
				{"id": "rs_shop:%s" % region_id, "label": "Browse the wares"},
				{"id": "close", "label": "Just passing through"},
			])
		"smith", "forge":
			var fdata := RealmServices.forge_for(region_id)
			_open_dialogue(str(fdata.get("keeper", RealmLore.role_name(region_id, "smith"))), "%s  %s" % [str(fdata.get("description", "")), str(fdata.get("flavor", ""))], [
				{"id": "rs_forge:%s" % region_id, "label": "Commission from the forge"},
				{"id": "close", "label": "Nothing today"},
			])
		"healer", "innkeeper":
			var rest_name := "Sister" if base_role == "healer" else "Keeper"
			var speaker := RealmLore.role_name(region_id, base_role)
			var town := str(RegionAtlas.profile(region_id).get("town", region_id))
			_open_dialogue(speaker, "The fire is banked and the waystone of %s hums under the floor. Rest a moment, %s; the road can wait." % [town, _character_name], [
				{"id": "rs_rest:%s" % region_id, "label": "Rest and recover"},
				{"id": "close", "label": "Not now"},
			])
		"guide":
			var next_text := ""
			var index := RegionAtlas.realm_index(region_id)
			if index + 1 < RegionAtlas.REGION_ORDER.size():
				var next_id := str(RegionAtlas.REGION_ORDER[index + 1])
				next_text = " North the waygate waits for %s: %s" % [str(RegionAtlas.profile(next_id).get("name", next_id)), _sigil_gate_text(region_id, next_id)]
			else:
				next_text = " There is no road beyond the Last Vigil."
			var body := "%s — %s. %s%s" % [str(RegionAtlas.profile(region_id).get("name", region_id)), str(RegionAtlas.profile(region_id).get("subtitle", "")), str(RealmLore.lore(region_id)), next_text]
			_open_dialogue(RealmLore.role_name(region_id, "guide"), body, [{"id": "close", "label": "Thank you, guide"}])
		_:
			var villagers := RealmLore.villagers(region_id)
			var speaker := role.get_slice(":", 1) if role.contains(":") else RealmLore.role_name(region_id, base_role)
			var idx := absi(hash(speaker)) % maxi(1, villagers.size())
			if speaker.is_empty() or speaker == base_role:
				speaker = str(villagers[idx]) if not villagers.is_empty() else "Townsfolk"
			_open_dialogue(speaker, str(RealmLore.lore(region_id)), [{"id": "close", "label": "Good day"}])

func _sigil_gate_text(from_region: String, next_region: String) -> String:
	var reg := _region_progression()
	var band := RegionAtlas.realm_band(next_region)
	if reg == null:
		return "The waygate is dark."
	if not bool(reg.call("has_sigil", from_region)):
		return "It is sealed until the Sigil of %s is taken from its sanctuary's fallen guardian. Slay the colossus, then touch its soul." % str(RegionAtlas.profile(from_region).get("name", from_region))
	if _level < band.x:
		return "The Sigil answers, but you must reach level %d before the gate will carry you." % band.x
	return "The Sigil answers. The waygate stands open."

func show_soul_dialogue(region_id: String) -> void:
	if not RegionAtlas.is_active_realm(region_id):
		region_id = "hearthmere"
	var reg := _region_progression()
	var profile := RegionAtlas.profile(region_id)
	var boss_name := str(profile.get("colossal_name", "the Colossus"))
	var speaker := "The Soul of %s" % boss_name
	if reg != null and bool(reg.call("has_sigil", region_id)):
		_open_dialogue(speaker, "The soul's light has already passed into your satchel. The sanctuary is quiet now.", [{"id": "close", "label": "Leave the soul in peace"}])
		return
	if reg == null or not (reg.call("defeated_bosses") as Array).has(region_id):
		_open_dialogue(speaker, "The soul flickers, not yet free. Its colossus still stands guard.", [{"id": "close", "label": "Step back"}])
		return
	_open_dialogue(speaker, "The fallen colossus's soul hangs in the air, pale and waiting. It knows your name. It offers you the Sigil of %s — reach out and touch it to take it." % str(profile.get("name", region_id)), [
		{"id": "rs_soul:%s" % region_id, "label": "Touch the soul and take the Sigil"},
		{"id": "close", "label": "Not yet"},
	])
	_play_sfx("sigil")

func _claim_soul_sigil(region_id: String) -> bool:
	var reg := _region_progression()
	if reg == null:
		return false
	if not bool(reg.call("claim_realm_sigil", region_id)):
		return false
	var profile := RegionAtlas.profile(region_id)
	var index := RegionAtlas.realm_index(region_id)
	var body := "The soul of %s streams into your hand and cools into the Sigil of %s. It is yours now, %s." % [str(profile.get("colossal_name", "the Colossus")), str(profile.get("name", region_id)), _character_name]
	if index + 1 < RegionAtlas.REGION_ORDER.size():
		var next_id := str(RegionAtlas.REGION_ORDER[index + 1])
		body += " The waygate to %s will answer this Sigil once you are ready. %s" % [str(RegionAtlas.profile(next_id).get("name", next_id)), _sigil_gate_text(region_id, next_id)]
	for soul in get_tree().get_nodes_in_group("guardian_soul"):
		if soul != null and str(soul.get("region_id")) == region_id and soul.has_method("on_claimed"):
			soul.call("on_claimed")
	_open_dialogue("The Soul of %s" % str(profile.get("colossal_name", "the Colossus")), body, [{"id": "close", "label": "Carry the Sigil"}])
	_refresh_quest()
	return true

func _realm_rest(region_id: String) -> void:
	var reg := _region_progression()
	if reg != null and reg.has_method("record_waystone_if_needed"):
		reg.call("record_waystone_if_needed", region_id)
	var town := str(RegionAtlas.profile(region_id).get("town", region_id))
	grant_realm_boon("Rest at %s" % town, 0, 0.0, 0.65, false)
	_refresh_quest()

func _on_shop_purchase(shop_id: String, item_id: String) -> void:
	var data: Dictionary = SHOP_STOCK.get(shop_id, {})
	if data.is_empty():
		return
	var entry := {}
	for candidate in data["stock"]:
		if str(candidate.get("id", "")) == item_id:
			entry = candidate
			break
	if entry.is_empty():
		return
	var ledger: Dictionary = _purchases.get(shop_id, {})
	var bought := int(ledger.get(item_id, 0))
	var limit := int(entry.get("max", 0))
	if limit > 0 and bought >= limit:
		_play_sfx("deny")
		show_toast("That is all they will part with tonight.")
		return
	var price := int(entry.get("price", 0))
	if price > _gold:
		_play_sfx("deny")
		show_toast("Not enough gold.  (%d needed)" % price)
		return
	var bought_name := str(entry.get("name", item_id))
	match item_id:
		"whetstone":
			if _player == null:
				return
			_player.call("upgrade_weapon_power", 2.0)
		"rivet":
			if _player == null:
				return
			_player.call("upgrade_mitigation", 0.03)
		_:
			if not _inventory.add_item(item_id):
				_play_sfx("deny")
				show_toast("Your satchel has no room for that.")
				return
	_gold -= price
	ledger[item_id] = bought + 1
	_purchases[shop_id] = ledger
	_refresh_progress()
	_sync_item_stacks()
	_save_run()
	_play_sfx("buy")
	_open_shop(shop_id)
	if item_id == "whetstone":
		show_toast("Bran hones your weapon.  +2 attack power.")
	elif item_id == "rivet":
		show_toast("Bran sets a rivet in your guard.  +3% damage reduction.")
	else:
		show_toast("You buy %s for %d gold." % [bought_name, price])

# ---------------------------------------------------------------------------
# Story events from the world
# ---------------------------------------------------------------------------

func on_monster_killed(monster: Node, variant: String, is_boss: bool, xp_reward: float, gold_reward: int) -> void:
	# Regional world bookkeeping: elite/boss kills, contracts, loot rolls.
	var reg := _region_progression()
	var world := get_tree().get_first_node_in_group("regional_world")
	var region := str(world.get("region_id")) if world != null else ""
	# Summoned adds and mirror decoys are echoes of a real creature: they give
	# no XP, coin, materials, loot, contract credit or trial credit. Otherwise a
	# summoning boss could be farmed forever through its own servants.
	var is_summon := monster != null and bool(monster.get("summoned"))
	if reg != null and not region.is_empty() and not is_summon:
		var is_elite := monster != null and monster.has_meta("regional_elite")
		if not is_boss and not is_elite:
			reg.call("record_kill", region, variant, false)
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var mats: Dictionary = reg.call("roll_regional_materials", region, 1, false, rng)
			for mat_id in mats.keys():
				reg.call("gather", region, str(mat_id), int(mats[mat_id]))
		if is_elite:
			reg.call("record_elite", region, variant)
			reg.call("record_kill", region, variant, false)
			var erng := RandomNumberGenerator.new()
			erng.randomize()
			var emats: Dictionary = reg.call("roll_regional_materials", region, 2, true, erng)
			for mat_id in emats.keys():
				reg.call("gather", region, str(mat_id), int(emats[mat_id]))
		if is_boss:
			reg.call("record_kill", region, variant, true)
			var brng := RandomNumberGenerator.new()
			brng.randomize()
			var bmats: Dictionary = reg.call("roll_regional_materials", region, 3, true, brng)
			for mat_id in bmats.keys():
				reg.call("gather", region, str(mat_id), int(bmats[mat_id]))
	_play_sfx("boss" if is_boss else "hit")
	_add_camera_trauma(0.55 if is_boss else 0.14)
	var xp_gain := 0.0 if is_summon else xp_reward
	var gold_gain := 0 if is_summon else gold_reward
	if _player != null:
		xp_gain *= float(_player.call("xp_multiplier"))
		gold_gain = roundi(float(gold_gain) * float(_player.call("gold_multiplier")))
	_add_xp(xp_gain)
	_gold += gold_gain
	var notes: Array[String] = []

	var regional_world := _is_regional_world()
	if not is_summon:
		if not regional_world:
			if _story_stage == 1 and Bestiary.is_region_mob(variant, "hearthmere"):
				_beasts_culled += 1
				if _beasts_culled >= STORY_BEASTS_REQUIRED:
					_story_stage = 2
					notes.append("The field is thinner.  Return to Elder Rowan.")
			if _side_stage == 1 and variant == "bramblehog":
				_wolves_culled += 1
				if _wolves_culled >= STORY_SIDE_WOLVES_REQUIRED:
					_side_stage = 2
					notes.append("Tomas's bramblehogs are done.  Return to him at the gate.")
			if is_boss and str(variant) == "briar_warden":
				_boss_defeated = true
				if _story_stage == 4:
					_story_stage = 5
					notes.append("The Briar Warden falls.  Return to Elder Rowan.")
				elif _story_stage < 4:
					notes.append("The Briar Warden is fallen, but the wayshrine is still cold.")
		if is_boss and not (regional_world and str(variant) == "briar_warden"):
			var boss_name := str(monster.get("display_name"))
			if boss_name.is_empty():
				boss_name = "The barrow king"
			if regional_world:
				notes.append("%s is cast down!" % boss_name)
			elif not (str(variant) == "briar_warden"):
				notes.append("%s is cast down!" % boss_name)

		# Every boss leaves a hoard. This is deliberately separate from the normal
		# kill reward so a boss fight can never feel empty, even on a bad roll.
		if is_boss:
			notes.append_array(_grant_boss_hoard(str(variant)))
		if is_boss:
			var sigil_note := _awaken_realm_sigil(region, str(variant))
			if not sigil_note.is_empty():
				notes.append(sigil_note)
	else:
		_play_sfx("summon")

	_refresh_progress()
	_refresh_quest()

	if not notes.is_empty():
		var summary := ""
		for note in notes:
			if not summary.is_empty():
				summary += "  "
			summary += str(note)
		show_toast(summary, 3.4)
	else:
		var fallen := str(monster.get("display_name")) if monster != null else "The beast"
		show_toast("%s falls.  +%d XP  ·  +%d gold." % [fallen, roundi(xp_gain), gold_gain], 2.2)

## Called when a realm's guardian falls. Wakes the Sigil monument in the
## sanctuary, plays its fanfare, and reports what the opened waygate means
## for the ten-realm pilgrimage. Returns a short note for the kill toast
## ("" when the fallen creature is not this realm's guardian).
func _awaken_realm_sigil(region: String, variant: String) -> String:
	if region.is_empty() or not RegionAtlas.is_active_realm(region):
		return ""
	var profile := RegionAtlas.profile(region)
	if str(profile.get("colossal", "")) != variant:
		return ""
	var world := get_tree().get_first_node_in_group("regional_world")
	if world != null:
		if world.has_method("on_guardian_fallen"):
			world.call("on_guardian_fallen", region)
		elif world.has_method("awaken_sigil"):
			world.call("awaken_sigil", region)
	_play_sfx("sigil")
	_play_sfx("victory")
	_add_camera_trauma(0.45)
	var boss_name := str(profile.get("colossal_name", "The Colossus"))
	var base := str(profile.get("name", region))
	return "%s falls!  Its soul hangs in the sanctuary — touch it to claim the Sigil of %s." % [boss_name, base]

## Called by a realm's ritual boon. Restores a share of health and mana, adds
## gold, and — only when `allow_xp` is set for a completed quest, contract,
## trial or questline step — experience. World pickups, waystones, landmarks,
## rift surges and environment events never grant XP. Writes the run so the
## blessing cannot be re-rolled by quitting. Returns false only when dead.
func grant_realm_boon(boon_name: String, gold: int, xp: float, heal_fraction: float, allow_xp := false) -> bool:
	if _dead:
		return false
	var before_level := _level
	var missing_health := _max_health - _health
	var missing_mana := _max_mana - _mana
	if heal_fraction > 0.0:
		_health = minf(_max_health, _health + _max_health * heal_fraction)
		_mana = minf(_max_mana, _mana + _max_mana * heal_fraction)
	var gained_gold := maxi(0, gold)
	_gold += gained_gold
	var gained_xp := maxf(0.0, xp) if allow_xp else 0.0
	if gained_xp > 0.0:
		_add_xp(gained_xp)
	_refresh_vitals()
	_refresh_progress()
	_sync_item_stacks()
	_save_run()
	var parts: PackedStringArray = []
	if gained_gold > 0:
		parts.append("+%d gold" % gained_gold)
	if gained_xp > 0.0:
		parts.append("+%d XP" % roundi(gained_xp))
	if missing_health >= 1.0 or missing_mana >= 1.0:
		parts.append("wounds eased")
	if _level > before_level:
		parts.append("LEVEL %d!" % _level)
	_play_sfx("relic")
	if parts.is_empty():
		show_toast("%s answers." % boon_name, 3.2)
	else:
		show_toast("%s answers.  %s" % [boon_name, "  ·  ".join(parts)], 3.8)
	return true

func on_shrine_interact(shrine: Node) -> void:
	if shrine == null:
		return
	if _is_regional_world():
		var region := _current_realm_id()
		var reg := _region_progression()
		if reg != null:
			var first_light := not bool(reg.call("waystone_lit", region))
			reg.call("record_exploration", region, "waystone")
			if first_light:
				_play_sfx("sigil")
				show_toast("The waystone of %s wakes at your touch." % str(RegionAtlas.profile(region).get("town", region)), 3.2)
			var missing_health := _max_health - _health
			var missing_mana := _max_mana - _mana
			if missing_health >= 1.0 or missing_mana >= 1.0:
				_health = _max_health
				_mana = _max_mana
				_refresh_vitals()
				show_toast("The waystone's light mends you.  +%d health  ·  +%d mana." % [roundi(missing_health), roundi(missing_mana)], 2.6)
			_refresh_quest()
		return
	var already_lit := _shrine_lit
	if shrine.has_method("is_lit"):
		already_lit = already_lit or bool(shrine.call("is_lit"))
	if already_lit:
		if _shrine_blessing_time > 0.0:
			show_toast("The wayshrine burns steadily.  Its blessing returns in %d seconds." % ceili(_shrine_blessing_time))
			return
		var missing_health := _max_health - _health
		var missing_mana := _max_mana - _mana
		if missing_health < 1.0 and missing_mana < 1.0:
			show_toast("The wayshrine burns steadily.  You are already whole.")
			return
		_shrine_blessing_time = SHRINE_BLESSING_COOLDOWN
		_health = _max_health
		_mana = _max_mana
		_refresh_vitals()
		show_toast("The wayshrine's blessing restores you.  +%d health  ·  +%d mana." % [roundi(missing_health), roundi(missing_mana)])
		_save_run()
		return
	if _story_stage < 3:
		show_toast("The shrine is cold and dark.  Elder Rowan may know how to wake it.")
		return
	if shrine.has_method("light_up"):
		shrine.call("light_up")
	_shrine_lit = true
	_play_sfx("sigil")
	if _story_stage == 3:
		_story_stage = 4
		if _boss_defeated:
			_story_stage = 5
		for boss in get_tree().get_nodes_in_group("enemy_boss"):
			if boss.has_method("awaken"):
				boss.call("awaken")
		if _boss_defeated:
			show_toast("The shrine wakes.  The Warden is already fallen; return to Elder Rowan.", 3.4)
		else:
			show_toast("The shrine wakes in green fire.  Something vast stirs in the far clearing.", 3.4)
	else:
		show_toast("The wayshrine wakes.  Green light spills across the briars.", 3.0)
	_refresh_quest()

# ---------------------------------------------------------------------------
# Damage, death and recovery
# ---------------------------------------------------------------------------

func apply_incoming_damage(raw: float, _source_position := Vector3.ZERO) -> void:
	if _dead or _falling or _input_blocked():
		return
	# Class evades grant brief i-frames. A clean dodge should read as a dodge,
	# not as a one-point scratch through the mitigation floor.
	if _player != null and _player.has_method("is_evading") and bool(_player.call("is_evading")):
		show_toast("Evaded.", 0.9)
		return
	var dealt := raw
	if _player != null and _player.has_method("mitigate_damage"):
		dealt = float(_player.call("mitigate_damage", raw))
	_health = maxf(0.0, _health - dealt)
	_refresh_vitals()
	_add_camera_trauma(clampf(0.22 + dealt / maxf(_max_health, 1.0) * 1.4, 0.22, 0.7))
	_pulse_damage_vignette(clampf(0.35 + dealt / maxf(_max_health, 1.0) * 2.0, 0.35, 1.0))
	_reset_combo()
	if _health <= 0.0:
		_fall()
	else:
		show_toast("A blow lands for %d damage." % roundi(dealt), 1.4)

func _build_death_ui() -> void:
	# Fallback if called earlier than expected.
	if _death_ui != null:
		return
	_death_ui = Control.new()
	_death_ui.name = "DeathUI"
	_death_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_ui.visible = false
	_death_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	$Root.add_child(_death_ui)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.02, 0.02, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_death_ui.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_ui.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 28)
	pad.add_theme_constant_override("margin_right", 28)
	pad.add_theme_constant_override("margin_top", 26)
	pad.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(pad)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	pad.add_child(inner)

	_death_title = Label.new()
	_death_title.text = "YOU DIED"
	_death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_title.add_theme_font_size_override("font_size", 54)
	_death_title.add_theme_color_override("font_color", Color(0.92, 0.22, 0.18, 1.0))
	_death_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_death_title.add_theme_constant_override("outline_size", 6)
	inner.add_child(_death_title)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = Color(0.7, 0.2, 0.16, 0.8)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(line)

	_death_body = Label.new()
	_death_body.text = "Your strength fails on the road."
	_death_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_death_body.add_theme_font_size_override("font_size", 20)
	_death_body.add_theme_color_override("font_color", Color(0.92, 0.86, 0.78, 0.95))
	inner.add_child(_death_body)

	var hint := Label.new()
	hint.text = "The waystone will pull you back... but the road takes its toll."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.78, 0.7, 0.6, 0.85))
	inner.add_child(hint)

	_death_button = Button.new()
	_death_button.text = "Rise at Waystone"
	_death_button.custom_minimum_size = Vector2(240, 44)
	_death_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_death_button.pressed.connect(_on_death_respawn_pressed)
	inner.add_child(_death_button)

func _show_death_ui(lost_gold: int, home_name: String) -> void:
	if _death_ui == null:
		_build_death_ui()
	var msg := "You fell in battle."
	if lost_gold > 0:
		msg += "\nYou dropped %d gold on the road." % lost_gold
	else:
		msg += "\nYou kept your coin, but not your pride."
	msg += "\n\nYou will awaken at the waystone of %s." % home_name
	_death_body.text = msg
	_death_ui.visible = true
	_death_ui.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(_death_ui, "modulate:a", 1.0, 0.35)
	_sync_world_lock()
	_update_cursor_state()
	_death_button.grab_focus()

func _hide_death_ui() -> void:
	if _death_ui != null:
		_death_ui.visible = false
	_death_pending = false
	_sync_world_lock()
	_update_cursor_state()

func _on_death_respawn_pressed() -> void:
	if not _death_pending:
		return
	_hide_death_ui()
	_perform_respawn()

func _fall() -> void:
	if _falling:
		return
	_falling = true
	_dead = true
	_health = 0.0
	_refresh_vitals()
	if _player != null:
		_player.call("set_movement_locked", true)
		_player.call("set_aim_facing", false)
	_play_sfx("death")
	show_toast("Your strength fails.  The Reach grows dark...", 2.0)
	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree():
		return
	_death_pending = true
	var lost := mini(_gold, DEATH_GOLD_LOSS)
	var home_name := "Hearthmere"
	var reg := _region_progression()
	var world := get_tree().get_first_node_in_group("regional_world")
	if reg != null and world != null:
		home_name = str(RegionAtlas.profile(str(world.get("region_id"))).get("town", home_name))
	# Store penalty preview only; actual deduction happens on respawn.
	_show_death_ui(lost, home_name)

func _perform_respawn() -> void:
	if not is_inside_tree():
		return
	var lost := mini(_gold, DEATH_GOLD_LOSS)
	_gold -= lost
	_health = _max_health * 0.6
	_mana = _max_mana * 0.5
	_dead = false
	_falling = false
	_death_pending = false
	if _player != null:
		_player.call("return_to_spawn")
		_player.call("set_movement_locked", _input_blocked())
	_refresh_vitals()
	_refresh_progress()
	var home_name := "Hearthmere"
	var reg := _region_progression()
	var world := get_tree().get_first_node_in_group("regional_world")
	if reg != null and world != null:
		home_name = str(RegionAtlas.profile(str(world.get("region_id"))).get("town", home_name))
	var message := "You wake at the waystone of %s." % home_name
	if lost > 0:
		message += "  You lost %d gold on the road." % lost
	show_toast(message, 3.2)
	_save_run()

# ---------------------------------------------------------------------------
# Levels and the saved journey
# ---------------------------------------------------------------------------

## XP needed to advance from `level` to `level + 1`. Low levels start brisk
## (86 at level 1, 129 at level 2) and climb smoothly as the hero grows.
func xp_needed_for_level(level: int) -> float:
	var n := float(maxi(1, level))
	return 55.0 + n * 25.0 + n * n * 6.0

func _add_xp(amount: float) -> void:
	if amount <= 0.0:
		return
	_xp += amount
	while _level < LEVEL_CAP and _xp >= _max_xp:
		_xp -= _max_xp
		_level += 1
		_apply_level_up()
	if _level >= LEVEL_CAP:
		_level = LEVEL_CAP
		_xp = minf(_xp, _max_xp)

## Each level: more health, more mana, a heavier arm, thicker hide — and a full
## recovery, the classic reward for the climb.
func _apply_level_up() -> void:
	_max_health += HEALTH_PER_LEVEL
	_max_mana += MANA_PER_LEVEL
	_max_xp = xp_needed_for_level(_level)
	_health = _max_health
	_mana = _max_mana
	if _player != null:
		_player.call("upgrade_weapon_power", POWER_PER_LEVEL)
		_player.call("upgrade_mitigation", MITIGATION_PER_LEVEL)
	if _inventory != null:
		_inventory.set_hero_level(_level)
	if not _loading_run:
		_play_sfx("level")
		var message := "LEVEL %d!  Health, mana and arm strength grow." % _level
		var tier := GEAR_LIBRARY.max_tier_for_level(_level)
		if tier > GEAR_LIBRARY.max_tier_for_level(_level - 1):
			message += "  A new relic tier waits in the deep caches."
		show_toast(message, 3.6)
	_refresh_vitals()
	_refresh_progress()
	_save_run()

## Autoloads are registered as global identifiers only when the project boots
## through its main scene. Looking the singleton up at runtime keeps headless
## harnesses (which boot straight into a SceneTree script) compiling too.
func _save_manager() -> Node:
	return get_node_or_null("/root/SaveManager")

## Called once from `_ready`: pulls SaveManager's active run into the HUD —
## class, name, level, gear, skills, satchel, quest and shop progress, and the
## shrine/Warden state — then locks the armory and skill library to the hero's
## path. A debug run straight from the editor (no active save) is untouched.
## Push the saved skin / hair / eyes / face / stature look onto the hero's
## HeroLook node. Safe to call before or after the hero's _ready.
func _apply_saved_appearance(look: Dictionary) -> void:
	if _player == null:
		return
	var hero_look := _player.get_node_or_null("HeroLook")
	if hero_look != null and hero_look.has_method("apply_appearance"):
		hero_look.call("apply_appearance", look)

func _apply_run_data() -> void:
	var manager := _save_manager()
	if manager == null or not bool(manager.call("active_exists")):
		return
	_loading_run = true
	var saved: Variant = manager.get("active_data")
	if typeof(saved) != TYPE_DICTIONARY or (saved as Dictionary).is_empty():
		_loading_run = false
		return
	var data: Dictionary = saved
	_character_id = str(data.get("character_id", "knight"))
	var info: Dictionary = CharacterLibrary.get_character(_character_id)
	_character_name = str(data.get("character_name", info.get("name", "Aldric")))
	_allowed_school = str(info.get("school", "sword"))
	_apply_saved_appearance(CharacterLibrary.sanitize_appearance(data.get("appearance", {}), _character_id))

	_level = maxi(1, int(data.get("level", 1)))
	_xp = maxf(0.0, float(data.get("xp", 0.0)))
	_max_health = BASE_MAX_HEALTH + HEALTH_PER_LEVEL * float(_level - 1)
	_max_mana = BASE_MAX_MANA + MANA_PER_LEVEL * float(_level - 1)
	_max_xp = xp_needed_for_level(_level)
	_gold = maxi(0, int(data.get("gold", 0)))

	# Shop ledgers must survive a continue so Bran's forge work and Mira's sold
	# stock are not forgotten when relic totals are recomputed later.
	var saved_purchases: Dictionary = data.get("purchases", {})
	_purchases = {}
	for shop_id in _all_purchase_ids():
		var saved_ledger: Variant = saved_purchases.get(shop_id, {})
		_purchases[shop_id] = (saved_ledger as Dictionary).duplicate(true) if saved_ledger is Dictionary else {}

	# Relics are class-bound. A stale or foreign id from another run is ignored
	# rather than letting a knight wear the arcanist's circlet.
	_gear.clear()
	var saved_gear: Variant = data.get("gear", [])
	if typeof(saved_gear) == TYPE_ARRAY:
		for saved_id in saved_gear:
			var gear_id := str(saved_id)
			if GEAR_LIBRARY.is_gear(gear_id) \
					and GEAR_LIBRARY.class_of(gear_id) == _character_id \
					and not _gear.has(gear_id):
				_gear.append(gear_id)
	var gear_total: Dictionary = GEAR_LIBRARY.total_bonus(_gear)
	# New saves store the fully rebuilt run totals (level + forge + relics), so
	# breathing the same save twice cannot stack the same relic twice. Older
	# saves fall through to the legacy level/forge rebuild below.
	var has_totals := data.has("weapon_power") and data.has("mitigation")

	var weapon := str(data.get("weapon", CharacterLibrary.weapon_of(_character_id)))
	if _player != null:
		_player.call("equip_weapon", weapon)
		var offhand := str(data.get("offhand", ""))
		if not offhand.is_empty() and OFFHAND_LIBRARY.has(offhand):
			_player.call("equip_offhand", offhand)
		if has_totals:
			_player.call("set_run_bonuses",
				maxf(0.0, float(data.get("weapon_power", 0.0))),
				maxf(0.0, float(data.get("mitigation", 0.0))))
		else:
			# Rebuild the standing bonuses: level growth, then Bran's forge
			# work, then the class relics.
			if _level > 1:
				_player.call("upgrade_weapon_power", POWER_PER_LEVEL * float(_level - 1))
				_player.call("upgrade_mitigation", MITIGATION_PER_LEVEL * float(_level - 1))
			var purchases: Dictionary = data.get("purchases", {})
			var whetstones := 0
			var rivets := 0
			for shop_id in purchases.keys():
				var shop_ledger: Variant = purchases[shop_id]
				if shop_ledger is Dictionary:
					whetstones += int((shop_ledger as Dictionary).get("whetstone", 0))
					rivets += int((shop_ledger as Dictionary).get("rivet", 0))
			if whetstones > 0:
				_player.call("upgrade_weapon_power", 2.0 * float(whetstones))
			if rivets > 0:
				_player.call("upgrade_mitigation", 0.03 * float(rivets))
			if float(gear_total.get("power", 0.0)) != 0.0:
				_player.call("upgrade_weapon_power", float(gear_total.get("power", 0.0)))
			if float(gear_total.get("mitigation", 0.0)) != 0.0:
				_player.call("upgrade_mitigation", float(gear_total.get("mitigation", 0.0)))

	# Max pools include relic vigour. New saves record the final totals; older
	# saves only need the relic portion added to the level-derived base.
	if data.has("max_health"):
		_max_health = maxf(1.0, float(data.get("max_health", _max_health)))
	else:
		_max_health += float(gear_total.get("health", 0.0))
	if data.has("max_mana"):
		_max_mana = maxf(1.0, float(data.get("max_mana", _max_mana)))
	else:
		_max_mana += float(gear_total.get("mana", 0.0))

	var skills: Dictionary = data.get("skills", {})
	for i in SLOT_COUNT:
		var skill_id := str(skills.get(str(i + 1), ""))
		if not skill_id.is_empty() and SKILL_LIBRARY.is_valid_skill(skill_id):
			_set_slot_skill(i, skill_id)

	_quest_stage = maxi(0, int(data.get("quest_stage", 0)))
	_dummies_hit = maxi(0, int(data.get("dummies_hit", 0)))
	_story_stage = maxi(0, int(data.get("story_stage", 0)))
	_beasts_culled = maxi(0, int(data.get("beasts_culled", 0)))
	_side_stage = maxi(0, int(data.get("side_stage", 0)))
	_wolves_culled = maxi(0, int(data.get("wolves_culled", 0)))
	_shrine_lit = bool(data.get("shrine_lit", false))
	_boss_defeated = bool(data.get("boss_defeated", false))
	# The Rowan milestone is authoritative: story stage 4+ means the shrine was
	# woken, even if an older save omitted the visual flag.
	if _story_stage >= 4:
		_shrine_lit = true

	_health = _max_health
	_mana = _max_mana
	var saved_health := float(data.get("health", -1.0))
	if saved_health >= 0.0:
		_health = clampf(saved_health, 1.0, _max_health)
	var saved_mana := float(data.get("mana", -1.0))
	if saved_mana >= 0.0:
		_mana = clampf(saved_mana, 0.0, _max_mana)

	# An explicitly saved empty satchel must clear the demo inventory. Only a
	# save that never recorded items leaves the starting kit in place.
	if data.has("items"):
		var items: Dictionary = data.get("items", {})
		var item_order: Variant = data.get("item_order", [])
		_inventory.restore_items(items, item_order if item_order is Array else [])
	var saved_slots: Variant = data.get("item_slots", [])
	_restore_quick_items(saved_slots if saved_slots is Array else [])

	_inventory.set_allowed_weapons([CharacterLibrary.weapon_of(_character_id)])
	_inventory.set_character_class(_character_id)
	_inventory.set_hero_level(_level)
	_inventory.set_gear(_gear)
	if _skill_list != null and _skill_list.has_method("set_allowed_school"):
		_skill_list.call("set_allowed_school", _allowed_school)

	# The world remembers: a lit shrine wakes the Warden, a defeated Warden
	# rests where it fell. Boss respawns then carry on from the saved state.
	if _shrine_lit:
		var shrine := get_tree().get_first_node_in_group("shrine")
		if shrine != null and shrine.has_method("restore_lit"):
			shrine.call("restore_lit")
		for boss in get_tree().get_nodes_in_group("enemy_boss"):
			if is_instance_valid(boss) and str(boss.get("variant")) == "briar_warden" \
					and boss.has_method("awaken"):
				boss.call("awaken")
	if _boss_defeated:
		for boss in get_tree().get_nodes_in_group("enemy_boss"):
			if is_instance_valid(boss) and str(boss.get("variant")) == "briar_warden" \
					and boss.has_method("mark_defeated"):
				boss.call("mark_defeated")

	$Root/PlayerPanel/Name.text = _character_name
	var class_label: Label = $Root/PlayerPanel/Class
	if class_label != null:
		class_label.text = "%s  ·  %s" % [str(info.get("title", "THE KNIGHT")), str(info.get("forte", ""))]

	_recompute_run_stats(false)
	_health = minf(_health, _max_health)
	_mana = minf(_mana, _max_mana)
	_refresh_vitals()
	_refresh_progress()
	_refresh_quest()
	_refresh_journal()
	_loading_run = false

func _skills_snapshot() -> Dictionary:
	var snapshot := {}
	for i in SLOT_COUNT:
		snapshot[str(i + 1)] = str(_slot_data[i].get("skill", ""))
	return snapshot

## Pushes the whole run back into SaveManager and writes the file. Called at
## meaningful moments (quest changes, level-ups, purchases, death, quitting)
## rather than every hit.
func _save_run() -> void:
	var manager := _save_manager()
	if _loading_run or manager == null or not bool(manager.call("active_exists")):
		return
	var purchases := {}
	var purchase_ids := _all_purchase_ids()
	for shop_id in _purchases.keys():
		if not purchase_ids.has(str(shop_id)):
			purchase_ids.append(str(shop_id))
	for shop_id in purchase_ids:
		var saved_ledger: Variant = _purchases.get(shop_id, {})
		purchases[str(shop_id)] = (saved_ledger as Dictionary).duplicate() if saved_ledger is Dictionary else {}
	var weapon := "sword"
	var offhand := ""
	if _player != null:
		weapon = str(_player.get("equipped_weapon"))
		offhand = str(_player.get("equipped_offhand"))
	manager.call("save_progress", {
		"character_id": _character_id,
		"character_name": _character_name,
		"level": _level,
		"xp": _xp,
		"health": _health,
		"mana": _mana,
		"gold": _gold,
		"weapon": weapon,
		"offhand": offhand,
		"skills": _skills_snapshot(),
		"items": _inventory.get_save_items(),
		"item_order": _inventory.get_item_order(),
		"item_slots": _quick_items_snapshot(),
		"gear": _gear.duplicate(),
		"weapon_power": float(_player.call("weapon_power_bonus")) if _player != null else 0.0,
		"mitigation": float(_player.call("mitigation_bonus")) if _player != null else 0.0,
		"max_health": _max_health,
		"max_mana": _max_mana,
		"quest_stage": _quest_stage,
		"dummies_hit": _dummies_hit,
		"story_stage": _story_stage,
		"beasts_culled": _beasts_culled,
		"side_stage": _side_stage,
		"wolves_culled": _wolves_culled,
		"shrine_lit": _shrine_lit,
		"boss_defeated": _boss_defeated,
		"purchases": purchases,
	})

func _on_save_requested() -> void:
	_save_run()
	show_toast("The journey is written down.  Continue from the title screen.", 2.8)
	_pause.close_panel()

# ---------------------------------------------------------------------------
# HUD bookkeeping
# ---------------------------------------------------------------------------

func _sync_item_stacks() -> void:
	if _inventory == null or _slots.size() < SLOT_COUNT + ITEM_SLOT_COUNT:
		return
	for i in ITEM_SLOT_COUNT:
		_apply_quick_item(i, str(_slot_data[SLOT_COUNT + i].get("item_id", "")))

func _update_zone(delta: float) -> void:
	if _player == null:
		return
	var position: Vector3 = _player.global_position
	var world := get_tree().get_first_node_in_group("regional_world")
	if world != null and world.has_method("zone_info_at"):
		var zone: Dictionary = world.call("zone_info_at", position)
		var key := str(world.get("region_id")) + "|" + str(zone.get("title", ""))
		if key != _zone_id:
			_zone_id = key
			_zone_title.text = str(zone.get("title", "ELDER SIGIL"))
			_zone_sub.text = str(zone.get("subtitle", ""))
			_zone_banner.modulate.a = 1.0
			_zone_timer = 4.0
		if _zone_timer > 0.0:
			_zone_timer = maxf(0.0, _zone_timer - delta)
			if _zone_timer < 1.0:
				_zone_banner.modulate.a = clampf(_zone_timer, 0.0, 1.0)
		return
	var id := "town"
	if position.x > -93.0 and position.x < -66.5 and position.z > -103.0 and position.z < -85.5:
		id = "vault"
	elif position.x < -31.0:
		id = "whisperwood"
	elif position.distance_to(Vector3(78.0, 0.0, 20.0)) < 15.5:
		id = "cinder_barrow"
	elif position.x >= 50.5 and position.z < 6.0:
		id = "castle"
	elif position.x > 31.0:
		id = "farmstead"
	elif position.z < HOLLOW_CROWN_Z:
		id = "crown"
	elif position.z < BARROWS_Z:
		id = "barrows"
	elif position.z < WARDEN_Z:
		id = "warden"
	elif position.distance_to(HOLLOW_ENTRANCE) < 11.0:
		id = "hollow"
	elif position.distance_to(SHRINE_POSITION) < 14.0:
		id = "shrine"
	elif position.z < FIELD_Z:
		id = "field"
	if id != _zone_id:
		_zone_id = id
		var info: Dictionary = ZONE_INFO.get(id, {})
		_zone_title.text = str(info.get("title", "THE VERDANT REACH"))
		_zone_sub.text = str(info.get("subtitle", ""))
		_zone_banner.modulate.a = 1.0
		_zone_timer = 4.0
	if _zone_timer > 0.0:
		_zone_timer = maxf(0.0, _zone_timer - delta)
		if _zone_timer < 1.0:
			_zone_banner.modulate.a = clampf(_zone_timer, 0.0, 1.0)

func _update_boss_bar() -> void:
	if _boss != null and (not is_instance_valid(_boss) or bool(_boss.get("dormant")) or bool(_boss.call("is_defeated"))):
		_boss = null
	if _boss == null:
		for candidate in get_tree().get_nodes_in_group("enemy_boss"):
			if not is_instance_valid(candidate):
				continue
			if bool(candidate.get("dormant")):
				continue
			if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
				continue
			_boss = candidate
			break
	var show := _boss != null and not _dead
	_boss_bar.visible = show
	if not show:
		return
	_boss_name.text = str(_boss.get("display_name")).to_upper()
	_boss_fill.set_values(float(_boss.get("health")), float(_boss.get("max_health")))


func _current_realm_id() -> String:
	var world := get_tree().get_first_node_in_group("regional_world")
	var region := str(world.get("region_id")) if world != null else "hearthmere"
	return region if RegionAtlas.is_active_realm(region) else "hearthmere"

## Side panel: the current realm's quartermaster side tale, tracked from
## confirmed kills and gathered materials in `RegionProgression`.
func _refresh_side_quest(region: String) -> void:
	var reg := _region_progression()
	if reg == null:
		return
	var view: Dictionary = reg.call("realm_quest_view", region, "side")
	var status := str(view.get("status", "offer"))
	var side_text := ""
	var side_state := "pending"
	var side_reward := ""
	var side_tag := "SIDE QUEST  ·  %s" % str(view.get("title", "SIDE TALE")).to_upper()
	var reward_plain := "REWARD      %d GOLD  ·  %s XP" % [int(view.get("reward_gold", 0)), _format_number(float(view.get("reward_xp", 0.0)))]
	var reward_ready := "REWARD READY      %d GOLD  ·  %s XP" % [int(view.get("reward_gold", 0)), _format_number(float(view.get("reward_xp", 0.0)))]
	match status:
		"offer":
			side_text = "·  Speak to %s about \"%s\"" % [str(view.get("giver_name", "the quartermaster")), str(view.get("title", "the side tale"))]
			side_state = "active"
			side_reward = reward_plain
		"active":
			side_text = "·  " + _next_realm_step_text(view)
			side_state = "active"
			side_reward = reward_plain
		"ready":
			side_text = "✓  Tally full — return to %s" % str(view.get("giver_name", "the quartermaster"))
			side_state = "active"
			side_reward = reward_ready
		_:
			side_text = "✓  %s is complete" % str(view.get("title", "The side tale"))
			side_state = "done"
			side_reward = "COMPLETE      BOUNTY PAID"
	_set_objective(_objective3, side_text, side_state)
	if _side_tag != null:
		_side_tag.text = side_tag
	if _side_reward != null:
		_side_reward.text = side_reward
		_side_reward.add_theme_color_override("font_color", COLOR_DONE if side_state == "done" else COLOR_MUTED)

func _next_realm_step_text(view: Dictionary) -> String:
	for raw in view.get("steps", []):
		var step: Dictionary = raw
		if not bool(step.get("done", false)):
			return str(step.get("text", ""))
	return str(view.get("active", ""))

func _refresh_quest() -> void:
	var region := _current_realm_id()
	var story_mode := not _is_regional_world()

	var first := ""
	var second := ""
	var reward := ""
	var first_state := "pending"
	var second_state := "pending"
	var reward_ready := false
	var completed := false
	var progress_value := 0.0
	var progress_max := 1.0

	if story_mode:
		_quest_tag.text = "MAIN QUEST  ·  THE BRIAR WATCH"
		_quest_title.text = "THE BRIAR WATCH"
		_quest_chapter.text = "CHAPTER II  ·  THE THORNED FIELD"
		progress_value = float(_story_stage)
		progress_max = 6.0
		match _story_stage:
			0:
				first = "·  Seek Elder Rowan in Hearthmere square"
				second = "·  Ask the townsfolk what stirs beyond the gate"
				first_state = "active"
				reward = "REWARD      %d GOLD  ·  %s XP" % [STORY_REWARD_A_GOLD, _format_number(STORY_REWARD_A_XP)]
			1:
				first = "·  Cull beasts in the Thorned Field    %d / %d" % [mini(_beasts_culled, STORY_BEASTS_REQUIRED), STORY_BEASTS_REQUIRED]
				second = "·  Follow the south road through the gate"
				first_state = "active"
				reward = "REWARD      %d GOLD  ·  %s XP" % [STORY_REWARD_A_GOLD, _format_number(STORY_REWARD_A_XP)]
			2:
				first = "✓  The beasts are thinned"
				second = "·  Return to Elder Rowan for the first payment"
				first_state = "done"
				second_state = "active"
				reward_ready = true
				reward = "REWARD READY      %d GOLD  ·  %s XP" % [STORY_REWARD_A_GOLD, _format_number(STORY_REWARD_A_XP)]
			3:
				first = "✓  Elder Rowan's blessing received"
				second = "·  Light the wayshrine in the Thorned Field"
				first_state = "done"
				second_state = "active"
				reward = "REWARD      %d GOLD  ·  %s XP  ·  THE WARDEN" % [STORY_REWARD_B_GOLD, _format_number(STORY_REWARD_B_XP)]
			4:
				first = "✓  The wayshrine burns"
				second = "·  Defeat the Briar Warden in the far clearing"
				first_state = "done"
				second_state = "active"
				reward = "REWARD      %d GOLD  ·  %s XP" % [STORY_REWARD_B_GOLD, _format_number(STORY_REWARD_B_XP)]
			_:
				first = "✓  The Briar Warden is fallen"
				second = "·  Return to Elder Rowan in Hearthmere"
				first_state = "done"
				second_state = "active"
				reward_ready = true
				reward = "REWARD READY      %d GOLD  ·  %s XP" % [STORY_REWARD_B_GOLD, _format_number(STORY_REWARD_B_XP)]
	else:
		# The current realm's guildmaster questline, with live rite progress
		# from RegionProgression and the Sigil carried as a satchel item.
		var reg := _region_progression()
		var view: Dictionary = reg.call("realm_quest_view", region, "main") if reg != null else {}
		var profile := RegionAtlas.profile(region)
		var base := str(profile.get("name", region))
		var index := RegionAtlas.realm_index(region)
		var band := RegionAtlas.realm_band(region)
		var status := str(view.get("status", "offer"))
		var awake := (reg.call("sigils") as Array).size() if reg != null else 0
		var has_sigil_now := reg != null and bool(reg.call("has_sigil", region))
		var reward_gold := int(view.get("reward_gold", 0))
		var reward_xp := float(view.get("reward_xp", 0.0))
		_quest_tag.text = "MAIN QUEST  ·  %s" % str(view.get("title", "REALM QUEST")).to_upper()
		_quest_title.text = str(view.get("title", "REALM QUEST")).to_upper()
		_quest_chapter.text = "REALM %d OF %d  ·  LV %d–%d  ·  SIGILS %d / %d" % [index + 1, RegionAtlas.REGION_ORDER.size(), band.x, band.y, awake, RegionAtlas.REGION_ORDER.size()]
		match status:
			"offer":
				first = "·  Take the oath from %s in %s" % [str(view.get("giver_name", "the guildmaster")), str(profile.get("town", base))]
				second = "·  %s" % str(view.get("summary", ""))
				first_state = "active"
				reward = "REWARD      %s GOLD  ·  %s XP" % [_format_number(reward_gold), _format_number(reward_xp)]
			"active":
				first = "·  " + _next_realm_step_text(view)
				second = "·  %s" % str(view.get("summary", ""))
				first_state = "active"
				reward = "REWARD      %s GOLD  ·  %s XP" % [_format_number(reward_gold), _format_number(reward_xp)]
			"ready":
				first = "✓  Every rite of %s is done" % base
				if has_sigil_now:
					second = "·  Claim your purse from %s" % str(view.get("giver_name", "the guildmaster"))
				else:
					second = "·  Touch %s's soul in the Sigil Sanctuary, then see %s" % [str(profile.get("colossal_name", "the guardian")), str(view.get("giver_name", "the guildmaster"))]
				first_state = "done"
				second_state = "active"
				reward_ready = true
				reward = "REWARD READY      %s GOLD  ·  %s XP" % [_format_number(reward_gold), _format_number(reward_xp)]
			_:
				completed = true
				first = "✓  %s is complete" % str(view.get("title", "The quest"))
				first_state = "done"
				second_state = "done"
				if has_sigil_now:
					second = "✓  The Sigil of %s is in your satchel" % base
				else:
					second = "·  Touch the fallen guardian's soul in the Sigil Sanctuary"
				reward = "COMPLETE      %s GOLD  ·  %s XP" % [_format_number(reward_gold), _format_number(reward_xp)]
		progress_value = float(int(view.get("progress", 0)))
		progress_max = float(maxi(1, int(view.get("max", 1))))

	_set_objective(_objective1, first, first_state)
	_set_objective(_objective2, second, second_state)
	if _quest_progress != null:
		_quest_progress.set_values(progress_value, progress_max)

	if completed:
		_reward_label.add_theme_color_override("font_color", COLOR_DONE)
	elif reward_ready:
		_reward_label.add_theme_color_override("font_color", COLOR_GOLD_BRIGHT)
	else:
		_reward_label.add_theme_color_override("font_color", COLOR_MUTED)
	_reward_label.text = reward

	_refresh_side_quest(region)
	_refresh_quest_markers()
	_refresh_journal()
	if not _loading_run:
		_save_run()

func _set_objective(label: Label, text: String, state: String) -> void:
	if label == null:
		return
	label.text = text
	var color := COLOR_PENDING
	match state:
		"done":
			color = COLOR_DONE
		"active":
			color = COLOR_GOLD
		_:
			color = COLOR_PENDING
	label.add_theme_color_override("font_color", color)

func _refresh_quest_markers() -> void:
	var regional := _is_regional_world()
	var region := _current_realm_id()
	var reg := _region_progression()
	for npc in get_tree().get_nodes_in_group("npc"):
		if not npc.has_method("set_quest_marker"):
			continue
		var marker := ""
		var npc_id := str(npc.get("npc_id"))
		if regional and reg != null:
			var role := npc_id.get_slice(":", 0)
			match role:
				"guildmaster", "quartermaster":
					marker = str(reg.call("realm_quest_marker", region, role))
				"merchant", "smith":
					marker = "$"
		else:
			match npc_id:
				"elder_rowan":
					if _story_stage == 0:
						marker = "!"
					elif _story_stage == 2 or _story_stage == 5:
						marker = "?"
				"tomas":
					if _side_stage == 0:
						marker = "!"
					elif _side_stage == 2:
						marker = "?"
				"mira", "bran":
					marker = "$"
		npc.call("set_quest_marker", marker)

func show_toast(text: String, duration := 2.6) -> void:
	_toast.text = text
	_toast_timer = duration
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.modulate.a = 0.0
	_toast.position.y = _toast_home_y + 8.0
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.16)
	_toast_tween.tween_property(_toast, "position:y", _toast_home_y, 0.24) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	_update_aim()
	_update_zone(delta)
	_update_boss_bar()
	if _shrine_blessing_time > 0.0:
		_shrine_blessing_time = maxf(0.0, _shrine_blessing_time - delta)

	var vitals_changed := false
	if _health < _max_health:
		_health = minf(_max_health, _health + 0.8 * delta)
		vitals_changed = true
	if _mana < _max_mana:
		_mana = minf(_max_mana, _mana + 2.4 * delta)
		vitals_changed = true
	if vitals_changed:
		_refresh_vitals()

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.55:
			_toast.modulate.a = clampf(_toast_timer / 0.55, 0.0, 1.0)

	if _combo_timer > 0.0:
		_combo_timer = maxf(0.0, _combo_timer - delta)
		if _combo_label != null and _combo_label.visible:
			_combo_label.pivot_offset = _combo_label.size * 0.5
			if _combo_timer <= 0.35:
				_combo_label.modulate.a = _combo_timer / 0.35
			if _combo_timer <= 0.0:
				_combo_label.visible = false
				_combo_count = 0

func _refresh_vitals() -> void:
	_health_bar.set_values(_health, _max_health)
	_mana_bar.set_values(_mana, _max_mana)
	_health_value.text = "%d / %d" % [roundi(_health), int(_max_health)]
	_mana_value.text = "%d / %d" % [roundi(_mana), int(_max_mana)]

func _refresh_progress() -> void:
	_xp_bar.set_values(_xp, _max_xp)
	_xp_value.text = "%s / %s XP" % [_format_number(_xp), _format_number(_max_xp)]
	$Root/Quickbar/LevelLabel.text = "LEVEL %d" % _level
	$Root/PlayerPanel/Level.text = "LEVEL %d" % _level
	$Root/GoldPanel/GoldValue.text = _format_number(_gold)
	$Root/Inventory/Panel/GoldValue.text = _format_number(_gold)
	_inventory.set_gold(_gold)

func _format_number(number: float) -> String:
	var digits := str(int(number))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return digits + result
