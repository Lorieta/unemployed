class_name InventoryPanel
extends Control

## The satchel window: a classic paper-doll equipment column, a grid of carried
## items, and a live armory. The armory is the only place weapons are equipped;
## clicking a weapon here draws the same blade the journal and combat use.

signal opened
signal closed
signal weapon_selected(weapon_id: String)
signal offhand_selected(offhand_id: String)
signal item_used(item_id: String)
## Emitted after the player drags items into a new arrangement.
signal order_changed
## Emitted when the player assigns or clears one of the five quick consumable
## slots (6-0). The HUD owns the authoritative copy and mirrors it back.
signal quick_slots_changed(items: Array)

const QUICK_SLOT := preload("res://scenes/hud/quick_slot.tscn")
const OFFHAND_LIBRARY := preload("res://scenes/player/offhands/offhand_library.gd")
const GEAR_LIBRARY := preload("res://scenes/player/gear_library.gd")

const ICON_SWORD := preload("res://assets/ui/icons/sword.svg")
const ICON_SHIELD := preload("res://assets/ui/icons/shield.svg")
const ICON_HELM := preload("res://assets/ui/icons/helm.svg")
const ICON_ARMOR := preload("res://assets/ui/icons/armor.svg")
const ICON_GLOVES := preload("res://assets/ui/icons/gloves.svg")
const ICON_BOOTS := preload("res://assets/ui/icons/boots.svg")
const ICON_POTION_RED := preload("res://assets/ui/icons/potion_red.svg")
const ICON_POTION_BLUE := preload("res://assets/ui/icons/potion_blue.svg")
const ICON_HERB := preload("res://assets/ui/icons/herb.svg")
const ICON_SCROLL := preload("res://assets/ui/icons/scroll.svg")
const ICON_TORCH := preload("res://assets/ui/icons/torch.svg")
const ICON_GEM := preload("res://assets/ui/icons/gem.svg")
const ICON_KEY := preload("res://assets/ui/icons/key.svg")
const ICON_MAP := preload("res://assets/ui/icons/map.svg")
const ICON_COIN := preload("res://assets/ui/icons/coin.svg")
const ICON_RING := preload("res://assets/ui/icons/ring.svg")

const COLOR_PARCHMENT := Color(0.92, 0.87, 0.76, 1.0)
const COLOR_MUTED := Color(0.63, 0.58, 0.48, 1.0)
const COLOR_GOLD := Color(0.84, 0.7, 0.4, 1.0)
const COLOR_GOLD_BRIGHT := Color(0.97, 0.86, 0.58, 1.0)

const GRID_SLOTS := 20
const QUICK_SLOT_COUNT := 5
const QUICK_KEYS := ["6", "7", "8", "9", "0"]
const EQUIPMENT_START_Y := 0.0
const EQUIPMENT_ROW_HEIGHT := 62.0
const ARMORY_START_Y := 0.0
const ARMORY_ROW_HEIGHT := 58.0
const DEFAULT_ITEM_HINT := "Click to use  ·  hold and drag an item to arrange your satchel  ·  hover for details."

## Definitions for item ids that shops, caches and dungeon chests can add to the
## satchel. Existing stacks are simply topped up; a brand-new entry is added to
## the first free grid slot.
const ITEM_DEFINITIONS := {
	"health": {"icon": ICON_POTION_RED, "name": "Crimson Draught", "description": "Restores 45 health. Bitter, but it works."},
	"health_greater": {"icon": ICON_POTION_RED, "name": "Greater Crimson Draught", "description": "Restores 90 health. Thick as syrup and twice as potent."},
	"mana": {"icon": ICON_POTION_BLUE, "name": "Azure Draught", "description": "Restores 40 mana. Tastes of cold rain."},
	"mana_greater": {"icon": ICON_POTION_BLUE, "name": "Greater Azure Draught", "description": "Restores 80 mana. Cold enough to sting the teeth."},
	"elixir": {"icon": ICON_POTION_BLUE, "name": "Wayfarer's Elixir", "description": "Restores 60 health and 50 mana. A road-surgeon's last resort."},
	"ember_tonic": {"icon": ICON_POTION_RED, "name": "Ember Tonic", "description": "+6 attack power for 30 seconds. The heat settles behind the eyes."},
	"frost_salve": {"icon": ICON_POTION_BLUE, "name": "Frost Salve", "description": "-15% damage taken for 30 seconds. Numbs the wound before it lands."},
	"smoke_bomb": {"icon": ICON_HERB, "name": "Smoke Bomb", "description": "Blinds nearby foes and hastens your escape for a few heartbeats."},
	"moonpetal": {"icon": ICON_HERB, "name": "Moonpetal", "description": "Chew the pale herb for 20 mana and a short mending surge."},
	"waybread": {"icon": ICON_HERB, "name": "Waybread", "description": "Hearth-baked and honeyed. Restores 25 health on the road."},
	"return": {"icon": ICON_SCROLL, "name": "Scroll of Return", "description": "Read the runes to return to the old well. Spent on use."},
	"torch": {"icon": ICON_TORCH, "name": "Pitch Torch", "description": "Click to kindle or smother a warm travelling light."},
	"soulstone": {"icon": ICON_GEM, "name": "Verdant Soulstone", "description": "Crush it to release 250 experience. It hums faintly."},
	"key": {"icon": ICON_KEY, "name": "Old Well Key", "description": "A cold iron key. It might open a deeper vault."},
	"map": {"icon": ICON_MAP, "name": "Valley Map", "description": "Unfolds the chart of the Verdant Reach."},
	"ring": {"icon": ICON_RING, "name": "Band of the Wanderer", "description": "Wear it for a permanent +2 attack power on this journey."},
	"gold": {"icon": ICON_COIN, "name": "Coin Purse", "description": "A worn purse holding 50 coins. Click to add them to your gold."},
	"shield": {"icon": ICON_SHIELD, "name": "Travel Shield", "description": "Click to take up the oaken shield in your free hand."},
	"sigil_hearthmere": {"icon": ICON_GEM, "name": "Sigil of Hearthmere", "description": "Torn from the Briar Colossus's soul. Opens the waygate to the Golden Furrows."},
	"sigil_furrows": {"icon": ICON_GEM, "name": "Sigil of the Furrows", "description": "The Harvest Colossus's soul, bound in amber light. Opens the waygate to Tideglass."},
	"sigil_tideglass": {"icon": ICON_GEM, "name": "Sigil of Tideglass", "description": "The Tide Colossus's soul, cold as deep water. Opens the waygate to the Whisperwood."},
	"sigil_whisperwood": {"icon": ICON_GEM, "name": "Sigil of the Whisperwood", "description": "The Root Colossus's soul, green and listening. Opens the waygate to Greyspire."},
	"sigil_greyspire": {"icon": ICON_GEM, "name": "Sigil of Greyspire", "description": "The Watch Colossus's soul, pale as a dead standard. Opens the waygate to the Frostspine."},
	"sigil_frostspine": {"icon": ICON_GEM, "name": "Sigil of the Frostspine", "description": "The Frost Colossus's soul, blazing with blue ice. Opens the waygate to the Cinder Wastes."},
	"sigil_cinder": {"icon": ICON_GEM, "name": "Sigil of the Cinder Wastes", "description": "The Inferno Colossus's soul, molten and never cooling. Opens the waygate to the Barrows."},
	"sigil_barrows": {"icon": ICON_GEM, "name": "Sigil of the Barrows", "description": "The Barrow Colossus's soul, grave-blue and restless. Opens the waygate to Skyhold."},
	"sigil_skyhold": {"icon": ICON_GEM, "name": "Sigil of Skyhold", "description": "The Storm Colossus's soul, crackling in a glassy hush. Opens the waygate to the Crown."},
	"sigil_crown": {"icon": ICON_GEM, "name": "Sigil of the Crown", "description": "The Crown Colossus's soul. The last Sigil; the Hollow Throne is silent."},
}

var _equipment := [
	{"icon": ICON_SWORD, "name": "Wayfarer's Blade", "type": "MAIN HAND"},
	{"icon": ICON_SHIELD, "name": "Oaken Buckler", "type": "OFF HAND"},
	{"icon": ICON_HELM, "name": "Leather Hood", "type": "HEAD"},
	{"icon": ICON_ARMOR, "name": "Ranger's Coat", "type": "BODY"},
	{"icon": ICON_GLOVES, "name": "Worn Gloves", "type": "HANDS"},
	{"icon": ICON_BOOTS, "name": "Trailboots", "type": "FEET"},
]

## The demo satchel. `_items` itself is a fixed-length grid (GRID_SLOTS) with
## null holes so the player can drag a stack into any slot and leave gaps.
const STARTING_ITEMS := [
	{"id": "health", "icon": ICON_POTION_RED, "name": "Crimson Draught", "stack": 4, "description": "Restores 45 health. Bitter, but it works."},
	{"id": "mana", "icon": ICON_POTION_BLUE, "name": "Azure Draught", "stack": 2, "description": "Restores 40 mana. Tastes of cold rain."},
	{"id": "moonpetal", "icon": ICON_HERB, "name": "Moonpetal", "stack": 5, "description": "Chew the pale herb for 20 mana and a short mending surge."},
	{"id": "return", "icon": ICON_SCROLL, "name": "Scroll of Return", "stack": 1, "description": "Read the runes to return to the old well. Spent on use."},
	{"id": "torch", "icon": ICON_TORCH, "name": "Pitch Torch", "stack": 1, "description": "Click to kindle or smother a warm travelling light."},
	{"id": "soulstone", "icon": ICON_GEM, "name": "Verdant Soulstone", "stack": 1, "description": "Crush it to release 250 experience. It hums faintly."},
	{"id": "key", "icon": ICON_KEY, "name": "Old Well Key", "stack": 1, "description": "A cold iron key. It might open a deeper vault."},
	{"id": "map", "icon": ICON_MAP, "name": "Valley Map", "stack": 1, "description": "Unfolds the chart of the Verdant Reach."},
	{"id": "ring", "icon": ICON_RING, "name": "Band of the Wanderer", "stack": 1, "description": "Wear it for a permanent +2 attack power on this journey."},
	{"id": "shield", "icon": ICON_SHIELD, "name": "Travel Shield", "stack": 1, "description": "Click to take up the oaken shield in your free hand."},
]

var _items: Array = []
var _tween: Tween
var _equipped := "sword"
var _equipped_offhand := "shield"
var _class_id := "knight"
var _hero_level := 1
var _gear_ids: Array[String] = []
var _armory_tab := "weapons"
var _allowed_weapons: Array = []
var _weapon_slots := {}
var _offhand_slots := {}
var _equipment_slots: Array[QuickSlot] = []
var _equipment_names: Array[Label] = []
var _equipment_types: Array[Label] = []
var _item_slots: Array[QuickSlot] = []
var _quick_slots: Array[QuickSlot] = []
var _quick_items: Array[String] = ["", "", "", "", ""]
var _main_hand_slot: QuickSlot
var _main_hand_name: Label
var _main_hand_type: Label
var _off_hand_slot: QuickSlot
var _off_hand_name: Label
var _off_hand_type: Label
var _weapon_detail_name: Label
var _weapon_detail_style: Label
var _weapon_detail_stats: Label
var _weapon_detail_desc: Label
var _item_hint: Label

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	$Dim.gui_input.connect(_on_dim_gui_input)
	$Panel/CloseButton.pressed.connect(close)
	_style_close_button()
	_weapon_detail_name = $Panel/WeaponDetailName
	_weapon_detail_style = $Panel/WeaponDetailStyle
	_weapon_detail_stats = $Panel/WeaponDetailStats
	_weapon_detail_desc = $Panel/WeaponDetailDesc
	_item_hint = $Panel/ItemHint
	$Panel/WeaponTab.pressed.connect(_set_tab.bind("weapons"))
	$Panel/OffhandTab.pressed.connect(_set_tab.bind("offhand"))
	if _items.is_empty():
		_items = STARTING_ITEMS.duplicate(true)
	_pad_grid()
	_build_equipment()
	_build_items()
	_build_quick_slots()
	_build_armory()
	_build_offhands()
	$Panel/ItemCount.text = "%d / %d" % [_item_count(), GRID_SLOTS]
	$Panel/GoldValue.text = "1,284"
	_item_hint.text = DEFAULT_ITEM_HINT
	set_equipped("sword")
	set_equipped_offhand("shield")
	_set_tab("weapons")

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	if visible:
		return
	_kill_tween()
	visible = true
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	opened.emit()

func close() -> void:
	if not visible:
		return
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.12)
	_tween.tween_callback(func() -> void:
		visible = false
		modulate = Color(1.0, 1.0, 1.0, 1.0)
		closed.emit()
	)

func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()

func _style_close_button() -> void:
	var button: Button = $Panel/CloseButton
	button.text = "×"
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", COLOR_GOLD)
	button.add_theme_color_override("font_hover_color", COLOR_GOLD_BRIGHT)
	button.add_theme_stylebox_override("normal", _make_style(Color(0.05, 0.04, 0.03, 0.9), Color(0.44, 0.36, 0.22, 0.95)))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.12, 0.1, 0.065, 0.96), COLOR_GOLD))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.03, 0.024, 0.018, 0.98), COLOR_GOLD))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _make_style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.anti_aliasing = true
	return box

func _build_equipment() -> void:
	var parent: Control = $Panel/EquipmentRows
	_equipment_slots.clear()
	_equipment_names.clear()
	_equipment_types.clear()
	for i in _equipment.size():
		var entry: Dictionary = _equipment[i]
		var y := EQUIPMENT_START_Y + float(i) * EQUIPMENT_ROW_HEIGHT

		var slot := QUICK_SLOT.instantiate() as QuickSlot
		slot.icon_texture = entry["icon"]
		slot.item_name = entry["name"]
		slot.position = Vector2(0.0, y)
		slot.size = Vector2(56.0, 56.0)
		parent.add_child(slot)
		slot.tooltip_text = "%s\n%s" % [entry["name"], entry["type"]]
		slot.hover_started.connect(_on_equipment_hover.bind(i))
		slot.hover_ended.connect(_on_slot_hover_end)

		var name_label := _make_label(str(entry["name"]), Vector2(66.0, y + 4.0), Vector2(254.0, 22.0), 12, COLOR_PARCHMENT)
		parent.add_child(name_label)
		var type_label := _make_label(str(entry["type"]), Vector2(66.0, y + 26.0), Vector2(254.0, 18.0), 9, COLOR_GOLD)
		parent.add_child(type_label)

		_equipment_slots.append(slot)
		_equipment_names.append(name_label)
		_equipment_types.append(type_label)

		if i == 0:
			_main_hand_slot = slot
			_main_hand_name = name_label
			_main_hand_type = type_label
		elif i == 1:
			_off_hand_slot = slot
			_off_hand_name = name_label
			_off_hand_type = type_label
	_apply_gear_display()

func _build_items() -> void:
	var grid: GridContainer = $Panel/ItemGrid
	_item_slots.clear()
	for i in GRID_SLOTS:
		var slot := QUICK_SLOT.instantiate() as QuickSlot
		slot.accepts_drop = true
		slot.hover_started.connect(_on_item_hover.bind(i))
		slot.hover_ended.connect(_on_slot_hover_end)
		slot.item_dropped.connect(_on_grid_drop.bind(i))
		var entry: Variant = _entry_at(i)
		if entry != null:
			slot.icon_texture = entry["icon"]
			slot.item_name = entry["name"]
			slot.stack = int(entry["stack"])
			slot.drag_payload = {
				"origin": "inventory",
				"kind": "item",
				"index": i,
				"id": str(entry.get("id", "")),
				"name": str(entry.get("name", "")),
			}
			slot.activated.connect(_on_item_slot_at.bind(i))
			var suffix := ""
			if int(entry["stack"]) > 1:
				suffix = "  ×%d" % int(entry["stack"])
			slot.tooltip_text = "%s%s" % [entry["name"], suffix]
		else:
			slot.tooltip_text = "Empty satchel slot.  Drop an item here to arrange your pack."
		grid.add_child(slot)
		_item_slots.append(slot)

## The mirrored action bar. Item slots 6-0 begin empty and are filled by hand:
## drag a consumable out of the satchel onto a socket, or right-click to clear.
func _build_quick_slots() -> void:
	var row: HBoxContainer = $Panel/QuickRow
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	_quick_slots.clear()
	for i in QUICK_SLOT_COUNT:
		var slot := QUICK_SLOT.instantiate() as QuickSlot
		slot.accepts_drop = true
		slot.assignable = true
		slot.hotkey = QUICK_KEYS[i]
		slot.empty_tooltip = "Quick slot %s.  Drag a consumable here from the satchel.  Right-click to clear." % QUICK_KEYS[i]
		slot.item_dropped.connect(_on_quick_drop.bind(i))
		slot.assign_requested.connect(_on_quick_clear.bind(i))
		slot.activated.connect(_on_quick_slot_used.bind(i))
		slot.hover_started.connect(_on_quick_hover.bind(i))
		slot.hover_ended.connect(_on_slot_hover_end)
		row.add_child(slot)
		_quick_slots.append(slot)
	_refresh_quick_slots()

func set_quick_items(items: Array) -> void:
	for i in QUICK_SLOT_COUNT:
		_quick_items[i] = str(items[i]) if i < items.size() else ""
	_refresh_quick_slots()

func get_quick_items() -> Array:
	return _quick_items.duplicate()

## Public view of the shared item table, so the HUD can name and icon an assigned
## quick item without duplicating the definitions.
func get_item_definition(item_id: String) -> Dictionary:
	return _definition_for(item_id)

func _refresh_quick_slots() -> void:
	for i in mini(QUICK_SLOT_COUNT, _quick_slots.size()):
		var slot := _quick_slots[i] as QuickSlot
		var item_id := _quick_items[i]
		if item_id.is_empty():
			slot.clear_item()
			slot.tooltip_text = slot.empty_tooltip
			continue
		var definition := _definition_for(item_id)
		if definition.is_empty():
			_quick_items[i] = ""
			slot.clear_item()
			slot.tooltip_text = slot.empty_tooltip
			continue
		var count := get_item_count(item_id)
		slot.set_item(definition["icon"], str(definition["name"]), count)
		slot.tooltip_text = "%s  ·  ×%d\nClick to use  ·  right-click to clear this quick slot." % [
			str(definition["name"]), count,
		]

func _on_quick_drop(data: Variant, index: int) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var payload: Dictionary = data
	if str(payload.get("origin", "")) != "inventory" or str(payload.get("kind", "")) != "item":
		return
	var item_id := str(payload.get("id", ""))
	if item_id.is_empty() or _definition_for(item_id).is_empty():
		return
	_assign_quick_item(index, item_id)

func _assign_quick_item(index: int, item_id: String) -> void:
	if index < 0 or index >= QUICK_SLOT_COUNT:
		return
	# One home per item: moving it onto a second socket vacates the first.
	for i in QUICK_SLOT_COUNT:
		if i != index and _quick_items[i] == item_id:
			_quick_items[i] = ""
	_quick_items[index] = item_id
	_refresh_quick_slots()
	quick_slots_changed.emit(get_quick_items())

func _on_quick_clear(index: int) -> void:
	if index < 0 or index >= QUICK_SLOT_COUNT:
		return
	if _quick_items[index].is_empty():
		return
	_quick_items[index] = ""
	_refresh_quick_slots()
	quick_slots_changed.emit(get_quick_items())

func _on_quick_slot_used(index: int) -> void:
	if index < 0 or index >= QUICK_SLOT_COUNT:
		return
	var item_id := _quick_items[index]
	if item_id.is_empty():
		_item_hint.text = "This quick slot is empty.  Drag a consumable here from the satchel."
		return
	if get_item_count(item_id) <= 0:
		_item_hint.text = "You have no %s left." % get_item_display_name(item_id).to_lower()
		return
	item_used.emit(item_id)

func _on_quick_hover(index: int) -> void:
	if index < 0 or index >= QUICK_SLOT_COUNT:
		return
	var item_id := _quick_items[index]
	if item_id.is_empty():
		_show_detail(
			"Quick Slot %s" % QUICK_KEYS[index],
			"ACTION BAR  ·  EMPTY",
			"DRAG A CONSUMABLE HERE",
			"Assign potions, tonics, torches or scrolls to slots 6-0. Click the socket to use it in the field, or right-click to clear it."
		)
		return
	var definition := _definition_for(item_id)
	var count := get_item_count(item_id)
	_show_detail(
		str(definition.get("name", item_id)),
		"QUICK SLOT %s  ·  ×%d" % [QUICK_KEYS[index], count],
		"CLICK TO USE   ·   RIGHT-CLICK TO CLEAR",
		str(definition.get("description", ""))
	)
	if not str(definition.get("description", "")).is_empty():
		_item_hint.text = str(definition["description"])

func _build_armory() -> void:
	var parent: Control = $Panel/ArmoryRows
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	_weapon_slots = {}
	var ids := _armory_weapon_ids()
	for i in ids.size():
		var weapon_id: String = ids[i]
		var data: Dictionary = WeaponLibrary.WEAPONS[weapon_id]
		var y := ARMORY_START_Y + float(i) * ARMORY_ROW_HEIGHT

		var slot := QUICK_SLOT.instantiate() as QuickSlot
		slot.icon_texture = data["icon"]
		slot.item_name = "%s  ·  %s" % [data["class"], data["name"]]
		slot.position = Vector2(0.0, y)
		slot.size = Vector2(52.0, 52.0)
		slot.tooltip_text = "%s\n%s  ·  %s\n%d damage  ·  click to equip" % [data["name"], data["class"], data["skill"], int(data["damage"])]
		slot.activated.connect(_on_weapon_slot.bind(weapon_id))
		slot.hover_started.connect(_on_weapon_hover.bind(weapon_id))
		slot.hover_ended.connect(_on_slot_hover_end)
		parent.add_child(slot)
		_weapon_slots[weapon_id] = slot

		parent.add_child(_make_label(str(data["name"]), Vector2(66.0, y + 4.0), Vector2(166.0, 22.0), 12, COLOR_PARCHMENT))
		parent.add_child(_make_label(str(data["class"]), Vector2(66.0, y + 25.0), Vector2(166.0, 18.0), 9, COLOR_GOLD))

	for id in _weapon_slots:
		(_weapon_slots[id] as QuickSlot).set_selected(str(id) == _equipped)
	if _armory_tab == "weapons":
		_update_weapon_detail(_equipped)

## The weapon ids the armory should list: every weapon until the HUD locks the
## satchel to the hero's class, then only that hero's arm.
func _armory_weapon_ids() -> Array:
	if _allowed_weapons.is_empty():
		return WeaponLibrary.ORDER
	var ids: Array = []
	for weapon_id in WeaponLibrary.ORDER:
		if _allowed_weapons.has(weapon_id):
			ids.append(weapon_id)
	return ids

## Locks the armory to a specific hero. Pass an empty array to show everything
## (debug runs keep the old behaviour).
func set_allowed_weapons(weapon_ids: Array) -> void:
	_allowed_weapons = weapon_ids.duplicate()
	if _weapon_slots.is_empty():
		return
	_build_armory()

## The second page of the armory. Off-hands live on the left arm, so every hero
## can carry one of these from the first minute of the game.
func _build_offhands() -> void:
	var parent: Control = $Panel/OffhandRows
	for i in OFFHAND_LIBRARY.ORDER.size():
		var offhand_id: String = OFFHAND_LIBRARY.ORDER[i]
		var data: Dictionary = OFFHAND_LIBRARY.OFFHANDS[offhand_id]
		var y := ARMORY_START_Y + float(i) * ARMORY_ROW_HEIGHT

		var slot := QUICK_SLOT.instantiate() as QuickSlot
		slot.icon_texture = data["icon"]
		slot.item_name = "%s  ·  %s" % [data["class"], data["name"]]
		slot.position = Vector2(0.0, y)
		slot.size = Vector2(52.0, 52.0)
		slot.tooltip_text = "%s\n%s  ·  %s\n%s\nClick to carry." % [data["name"], data["class"], data["tagline"], data["effect"]]
		slot.activated.connect(_on_offhand_slot.bind(offhand_id))
		slot.hover_started.connect(_on_offhand_hover.bind(offhand_id))
		slot.hover_ended.connect(_on_slot_hover_end)
		parent.add_child(slot)
		_offhand_slots[offhand_id] = slot

		parent.add_child(_make_label(str(data["name"]), Vector2(66.0, y + 4.0), Vector2(166.0, 22.0), 12, COLOR_PARCHMENT))
		parent.add_child(_make_label(str(data["class"]), Vector2(66.0, y + 25.0), Vector2(166.0, 18.0), 9, COLOR_GOLD))

func _set_tab(tab: String) -> void:
	_armory_tab = tab
	var weapons := tab == "weapons"
	$Panel/ArmoryRows.visible = weapons
	$Panel/OffhandRows.visible = not weapons
	_style_tab($Panel/WeaponTab, weapons)
	_style_tab($Panel/OffhandTab, not weapons)
	if weapons:
		_update_weapon_detail(_equipped)
	else:
		_update_offhand_detail(_equipped_offhand)

func set_armory_tab(tab: String) -> void:
	if tab == "offhand" or tab == "weapons":
		_set_tab(tab)

func _style_tab(button: Button, active: bool) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 9)
	button.add_theme_color_override("font_color", COLOR_GOLD_BRIGHT if active else COLOR_MUTED)
	button.add_theme_color_override("font_hover_color", COLOR_GOLD_BRIGHT)
	button.add_theme_stylebox_override("normal", _make_style(
		Color(0.13, 0.105, 0.065, 0.95) if active else Color(0.05, 0.04, 0.03, 0.8),
		COLOR_GOLD if active else Color(0.36, 0.3, 0.19, 0.9)
	))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.15, 0.12, 0.075, 0.96), COLOR_GOLD))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.04, 0.032, 0.022, 0.98), COLOR_GOLD))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func set_equipped(weapon_id: String) -> void:
	if not WeaponLibrary.WEAPONS.has(weapon_id):
		return
	_equipped = weapon_id
	for id in _weapon_slots:
		(_weapon_slots[id] as QuickSlot).set_selected(str(id) == weapon_id)
	_update_main_hand(weapon_id)
	if _armory_tab == "weapons":
		_update_weapon_detail(weapon_id)

func set_equipped_offhand(offhand_id: String) -> void:
	if not OFFHAND_LIBRARY.has(offhand_id):
		return
	_equipped_offhand = offhand_id
	for id in _offhand_slots:
		(_offhand_slots[id] as QuickSlot).set_selected(str(id) == offhand_id)
	_update_off_hand(offhand_id)
	if _armory_tab == "offhand":
		_update_offhand_detail(offhand_id)

func get_equipped() -> String:
	return _equipped

func get_equipped_offhand() -> String:
	return _equipped_offhand

## The paper-doll is class-bound. The HUD tells the satchel which hero is
## wearing the relics before it paints the equipment rows.
func set_character_class(class_id: String) -> void:
	_class_id = class_id
	_apply_gear_display()

## The satchel reads the hero's level so gear rows can show which relic tier is
## unlocked and which tier the next dungeon cache will offer.
func set_hero_level(level: int) -> void:
	_hero_level = maxi(1, level)
	_apply_gear_display()

## Receives the ordered list of owned relic ids and paints each acquired piece
## into its slot. Unacquired slots keep the hero's starting kit.
func set_gear(gear_ids: Array) -> void:
	_gear_ids.clear()
	for item_id in gear_ids:
		var key := str(item_id)
		if GEAR_LIBRARY.is_gear(key) and not _gear_ids.has(key):
			_gear_ids.append(key)
	_apply_gear_display()

func _apply_gear_display() -> void:
	if _equipment_slots.is_empty():
		return
	for i in mini(_equipment.size(), _equipment_slots.size()):
		var entry: Dictionary = _equipment[i]
		var slot := _equipment_slots[i] as QuickSlot
		slot.set_item(entry["icon"], entry["name"], 0)
		slot.tooltip_text = "%s\n%s" % [entry["name"], entry["type"]]
		_equipment_names[i].text = str(entry["name"])
		_equipment_types[i].text = str(entry["type"])

	var slot_rows := {"head": 2, "body": 3, "hands": 4, "feet": 5}
	for slot_id in slot_rows:
		var item_id := GEAR_LIBRARY.equipped_item(_class_id, _gear_ids, str(slot_id))
		if item_id.is_empty():
			continue
		var relic := GEAR_LIBRARY.item_by_id(item_id)
		var index := int(slot_rows[slot_id])
		if index >= _equipment_slots.size():
			continue
		var slot := _equipment_slots[index] as QuickSlot
		var name := str(relic.get("name", item_id))
		var tier_name := str(relic.get("tier_name", ""))
		var type_text := "%s  ·  %s" % [
			str(relic.get("type", "RELIC")),
			tier_name.to_upper() if not tier_name.is_empty() and int(relic.get("tier", 0)) > 0 else "RELIC",
		]
		slot.set_item(relic["icon"], name, 0)
		slot.tooltip_text = "%s\n%s\n%s" % [name, type_text, GEAR_LIBRARY.stat_line(item_id)]
		_equipment_names[index].text = name
		_equipment_types[index].text = type_text

	# A relic weapon is a permanent upgrade to the class arm, so the main-hand
	# row shows its name while the armory still owns the moveset choice.
	_update_main_hand(_equipped)
	_refresh_stat_line()

func _refresh_stat_line() -> void:
	var line := $Panel/StatLine as Label
	if line == null:
		return
	if _gear_ids.is_empty():
		line.text = "ARMOR 42   ·   POWER 18"
		return
	var total := GEAR_LIBRARY.total_bonus(_gear_ids)
	var parts: Array[String] = []
	if float(total.get("power", 0.0)) > 0.0:
		parts.append("POWER +%d" % roundi(float(total["power"])))
	if float(total.get("mitigation", 0.0)) > 0.0:
		parts.append("WARD +%d%%" % roundi(float(total["mitigation"]) * 100.0))
	if float(total.get("health", 0.0)) > 0.0:
		parts.append("HEALTH +%d" % roundi(float(total["health"])))
	if float(total.get("mana", 0.0)) > 0.0:
		parts.append("MANA +%d" % roundi(float(total["mana"])))
	line.text = "RELICS   ·   %s" % "  ·  ".join(parts)

func consume_item(item_id: String) -> bool:
	for i in _items.size():
		var entry: Variant = _entry_at(i)
		if entry == null or str(entry.get("id", "")) != item_id:
			continue
		var count := int(entry["stack"])
		if count <= 0:
			return false
		entry["stack"] = count - 1
		if count - 1 <= 0:
			# Empty stacks become holes, keeping the player's chosen arrangement
			# intact instead of collapsing every stack to the left.
			_items[i] = null
			if i < _item_slots.size():
				_item_slots[i].clear_item()
				_item_slots[i].drag_payload = null
				_item_slots[i].tooltip_text = "Empty satchel slot.  Drop an item here to arrange your pack."
			refresh_counts()
			return true
		if i < _item_slots.size():
			_item_slots[i].set_stack(count - 1)
			var suffix := ""
			if count - 1 > 1:
				suffix = "  ×%d" % (count - 1)
			_item_slots[i].tooltip_text = "%s%s" % [str(entry["name"]), suffix]
		_refresh_quick_slots()
		return true
	return false

## Shop purchases land here: top up an existing stack, or add the definition to
## the first free grid slot and rebuild the grid.
func add_item(item_id: String, amount := 1) -> bool:
	if amount <= 0:
		return false
	for i in _items.size():
		var entry: Variant = _entry_at(i)
		if entry == null or str(entry.get("id", "")) != item_id:
			continue
		var total := int(entry["stack"]) + amount
		entry["stack"] = total
		if i < _item_slots.size():
			_item_slots[i].set_stack(total)
			var suffix := "  ×%d" % total if total > 1 else ""
			_item_slots[i].tooltip_text = "%s%s" % [str(entry["name"]), suffix]
		return true
	var free := _first_free_index()
	if free < 0:
		return false
	var definition := _definition_for(item_id)
	if definition.is_empty():
		return false
	_items[free] = _make_entry(item_id, definition, amount)
	_rebuild_items()
	refresh_counts()
	return true

func get_item_count(item_id: String) -> int:
	for i in _items.size():
		var entry: Variant = _entry_at(i)
		if entry != null and str(entry.get("id", "")) == item_id:
			return int(entry["stack"])
	return 0

func get_item_display_name(item_id: String) -> String:
	var definition := _definition_for(item_id)
	if not definition.is_empty():
		return str(definition["name"])
	for i in _items.size():
		var entry: Variant = _entry_at(i)
		if entry != null and str(entry.get("id", "")) == item_id:
			return str(entry.get("name", item_id))
	return item_id.capitalize()

## Shop stock and consumables live in the static table above; class relics live
## in GearLibrary. Resolving both through one helper keeps the satchel, chests
## and the save file speaking the same item vocabulary.
func _definition_for(item_id: String) -> Dictionary:
	if ITEM_DEFINITIONS.has(item_id):
		return ITEM_DEFINITIONS[item_id]
	var relic := GEAR_LIBRARY.item_by_id(item_id)
	if relic.is_empty():
		return {}
	return {
		"icon": relic["icon"],
		"name": relic["name"],
		"description": "%s\n\n%s  ·  %s\nClick to bind this relic and gain its permanent stats." % [
			relic["description"], str(relic.get("type", "RELIC")), GEAR_LIBRARY.stat_line(item_id),
		],
	}

## A plain id → stack snapshot for SaveManager. Only carried stacks are
## recorded; empty grid slots contribute nothing.
func get_save_items() -> Dictionary:
	var stacks := {}
	for i in _items.size():
		var entry: Variant = _entry_at(i)
		if entry == null:
			continue
		var item_id := str(entry.get("id", ""))
		var count := int(entry.get("stack", 0))
		if item_id.is_empty() or count <= 0:
			continue
		stacks[item_id] = count
	return stacks

## The player-made arrangement, one entry per grid slot with "" marking a hole.
## Saving it separately keeps old saves (which only stored id → stack) valid.
func get_item_order() -> Array:
	var order: Array = []
	for i in _items.size():
		var entry: Variant = _entry_at(i)
		order.append(str(entry.get("id", "")) if entry != null else "")
	return order

## Rebuilds the satchel from a save. The initial demo satchel is discarded;
## whatever the save lists is what the hero is carrying. When an order array is
## supplied the exact grid positions are restored; otherwise stacks fill the
## first free slots. Offerings the save does not know about are skipped.
func restore_items(stacks: Dictionary, order: Array = []) -> void:
	_items.clear()
	_pad_grid()
	var remaining := stacks.duplicate()
	if not order.is_empty():
		for pos in mini(order.size(), GRID_SLOTS):
			var item_id := str(order[pos])
			if item_id.is_empty() or not remaining.has(item_id):
				continue
			var count := int(remaining[item_id])
			remaining.erase(item_id)
			if count <= 0:
				continue
			var definition := _definition_for(item_id)
			if definition.is_empty():
				continue
			_items[pos] = _make_entry(item_id, definition, count)
	for item_id in remaining.keys():
		var count := int(remaining[item_id])
		if count <= 0:
			continue
		var definition := _definition_for(str(item_id))
		if definition.is_empty():
			continue
		var free := _first_free_index()
		if free < 0:
			break
		_items[free] = _make_entry(str(item_id), definition, count)
	_rebuild_items()
	refresh_counts()

func set_gold(value: int) -> void:
	$Panel/GoldValue.text = _format_number(value)

func refresh_counts() -> void:
	$Panel/ItemCount.text = "%d / %d" % [_item_count(), GRID_SLOTS]
	_refresh_quick_slots()

# ---------------------------------------------------------------------------
# Grid helpers: the satchel is a fixed 20-slot grid with null holes.
# ---------------------------------------------------------------------------

func _pad_grid() -> void:
	while _items.size() < GRID_SLOTS:
		_items.append(null)
	if _items.size() > GRID_SLOTS:
		_items.resize(GRID_SLOTS)

func _item_count() -> int:
	var count := 0
	for i in _items.size():
		var entry: Variant = _entry_at(i)
		if entry != null and int(entry.get("stack", 0)) > 0:
			count += 1
	return count

func _entry_at(index: int) -> Variant:
	if index < 0 or index >= _items.size():
		return null
	var entry: Variant = _items[index]
	return entry if entry is Dictionary else null

func _first_free_index() -> int:
	for i in _items.size():
		if _items[i] == null:
			return i
	return -1

func _make_entry(item_id: String, definition: Dictionary, amount: int) -> Dictionary:
	return {
		"id": item_id,
		"icon": definition["icon"],
		"name": definition["name"],
		"stack": amount,
		"description": definition["description"],
	}

func _rebuild_items() -> void:
	var grid: GridContainer = $Panel/ItemGrid
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	_item_slots.clear()
	_build_items()

func _format_number(number: int) -> String:
	var digits := str(number)
	var result := ""
	while digits.length() > 3:
		result = "," + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return digits + result

func _on_weapon_slot(weapon_id: String) -> void:
	_update_weapon_detail(weapon_id)
	if not _weapon_allowed(weapon_id):
		_weapon_detail_desc.text = "%s\n\nThis arm belongs to another road. Only your own weapon may be drawn." % str(WeaponLibrary.WEAPONS[weapon_id]["description"])
		return
	_weapon_slots[weapon_id].set_selected(true)
	weapon_selected.emit(weapon_id)

func _weapon_allowed(weapon_id: String) -> bool:
	return _allowed_weapons.is_empty() or _allowed_weapons.has(weapon_id)

func _on_offhand_slot(offhand_id: String) -> void:
	_update_offhand_detail(offhand_id)
	_offhand_slots[offhand_id].set_selected(true)
	offhand_selected.emit(offhand_id)

func _on_item_slot_at(index: int) -> void:
	var entry: Variant = _entry_at(index)
	if entry == null:
		return
	var description := str(entry.get("description", ""))
	if not description.is_empty():
		_item_hint.text = description
	item_used.emit(str(entry.get("id", "")))

func _on_item_hover(index: int) -> void:
	var entry: Variant = _entry_at(index)
	if entry == null:
		_show_detail(
			"Empty Slot",
			"SATCHEL  ·  FREE SPACE",
			"DROP AN ITEM TO PLACE IT HERE",
			"Hold and drag any carried item to choose where it lives in your pack. Rearranging never consumes a stack."
		)
		return
	var item_id := str(entry.get("id", ""))
	var stack := int(entry.get("stack", 1))
	var subtitle := "CONSUMABLE  ·  ×%d" % stack
	var stats := "STACK  ×%d   ·   CLICK TO USE" % stack
	if GEAR_LIBRARY.is_gear(item_id):
		subtitle = "%s  ·  RELIC" % GEAR_LIBRARY.slot_of(item_id).to_upper()
		stats = GEAR_LIBRARY.stat_line(item_id)
	_show_detail(str(entry.get("name", item_id)), subtitle, stats, str(entry.get("description", "")))
	if not str(entry.get("description", "")).is_empty():
		_item_hint.text = str(entry["description"])

func _on_grid_drop(data: Variant, target_index: int) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var payload: Dictionary = data
	if str(payload.get("origin", "")) != "inventory" or str(payload.get("kind", "")) != "item":
		return
	var source_index := int(payload.get("index", -1))
	if source_index < 0 or source_index >= _items.size():
		return
	if source_index == target_index:
		return
	# Swap (or move into a hole). The player's chosen positions are preserved.
	var temp: Variant = _items[source_index]
	_items[source_index] = _items[target_index]
	_items[target_index] = temp
	call_deferred("_after_grid_drop")

func _after_grid_drop() -> void:
	_rebuild_items()
	refresh_counts()
	order_changed.emit()

## Hovering the paper-doll or armory paints the right-hand DETAILS card so every
## piece of gear is readable before it is equipped.
func _on_equipment_hover(index: int) -> void:
	if index < 0 or index >= _equipment.size():
		return
	if index == 0:
		var relic_id := GEAR_LIBRARY.equipped_item(_class_id, _gear_ids, "weapon")
		if not relic_id.is_empty():
			var relic := GEAR_LIBRARY.item_by_id(relic_id)
			_show_detail(
				str(relic.get("name", relic_id)),
				"MAIN HAND  ·  %s" % _tier_label(relic),
				GEAR_LIBRARY.stat_line(relic_id),
				str(relic.get("description", ""))
			)
			return
		_update_weapon_detail(_equipped)
		return
	if index == 1:
		_update_offhand_detail(_equipped_offhand)
		return
	var slot_ids := {2: "head", 3: "body", 4: "hands", 5: "feet"}
	var slot_id := str(slot_ids.get(index, ""))
	var worn := GEAR_LIBRARY.equipped_item(_class_id, _gear_ids, slot_id)
	if not worn.is_empty():
		var relic := GEAR_LIBRARY.item_by_id(worn)
		_show_detail(
			str(relic.get("name", worn)),
			"%s  ·  %s" % [str(relic.get("type", "RELIC")), _tier_label(relic)],
			GEAR_LIBRARY.stat_line(worn),
			str(relic.get("description", ""))
		)
		return
	var entry: Dictionary = _equipment[index]
	_show_detail(
		str(entry["name"]),
		str(entry["type"]),
		"STARTING KIT   ·   NO RELIC BONUS",
		"%s\n\nFind a %s relic in a dungeon cache to replace this piece." % [
			_starter_description(slot_id), str(entry["type"]).to_lower(),
		]
	)

func _on_weapon_hover(weapon_id: String) -> void:
	_update_weapon_detail(weapon_id)

func _on_offhand_hover(offhand_id: String) -> void:
	_update_offhand_detail(offhand_id)

func _on_slot_hover_end() -> void:
	# Returning the card to the drawn arm keeps the panel from going stale when
	# the cursor leaves a grid or armory slot.
	if _armory_tab == "weapons":
		_update_weapon_detail(_equipped)
	else:
		_update_offhand_detail(_equipped_offhand)

func _show_detail(title: String, style: String, stats: String, description: String) -> void:
	if _weapon_detail_name == null:
		return
	_weapon_detail_name.text = title
	_weapon_detail_style.text = style
	_weapon_detail_stats.text = stats
	_weapon_detail_desc.text = description

func _tier_label(relic: Dictionary) -> String:
	var tier := int(relic.get("tier", 0))
	var tier_name := str(relic.get("tier_name", ""))
	if tier <= 0 or tier_name.is_empty():
		return "CROWN RELIC"
	return "%s  ·  TIER %d" % [tier_name.to_upper(), tier + 1]

func _starter_description(slot_id: String) -> String:
	match slot_id:
		"head":
			return "A soft leather hood worn thin at the brow. It turns rain and little else."
		"body":
			return "A ranger's coat patched at the elbows. Familiar, flexible and only lightly armoured."
		"hands":
			return "Worn gloves with callused grips. They have held worse than a hilt."
		"feet":
			return "Trailboots resoled twice. They know every rut between here and the shrine."
	return "A travelling piece from the hero's starting kit."

func _update_main_hand(weapon_id: String) -> void:
	if _main_hand_slot == null:
		return
	var relic_id := GEAR_LIBRARY.equipped_item(_class_id, _gear_ids, "weapon")
	if not relic_id.is_empty():
		var relic := GEAR_LIBRARY.item_by_id(relic_id)
		var relic_name := str(relic.get("name", relic_id))
		_main_hand_slot.set_item(relic["icon"], relic_name, 0)
		_main_hand_slot.tooltip_text = "%s\nMAIN HAND  ·  RELIC\n%s" % [
			relic_name, GEAR_LIBRARY.stat_line(relic_id),
		]
		_main_hand_name.text = relic_name
		_main_hand_type.text = "MAIN HAND  ·  RELIC"
		return
	var data: Dictionary = WeaponLibrary.WEAPONS.get(weapon_id, {})
	if data.is_empty():
		return
	_main_hand_slot.set_item(data["icon"], data["name"], 0)
	_main_hand_slot.tooltip_text = "%s\nMAIN HAND  ·  %s" % [data["name"], data["class"]]
	_main_hand_name.text = str(data["name"])
	_main_hand_type.text = "MAIN HAND  ·  %s" % str(data["class"])

func _update_weapon_detail(weapon_id: String) -> void:
	var data: Dictionary = WeaponLibrary.WEAPONS.get(weapon_id, {})
	if data.is_empty() or _weapon_detail_name == null:
		return
	_weapon_detail_name.text = str(data["name"])
	_weapon_detail_style.text = "%s  ·  SIGNATURE: %s" % [str(data["class"]), str(data["skill"]).to_upper()]
	_weapon_detail_stats.text = "%d DAMAGE   ·   %.2fs RECOVERY   ·   HERO LEVEL %d" % [
		int(data["damage"]), float(data["cooldown"]), _hero_level,
	]
	_weapon_detail_desc.text = "%s\n\nClick this weapon in the armory to equip it. Relic arms found below the Hollow Crown replace its bite with a level-scaled heirloom." % str(data["description"])

func _update_off_hand(offhand_id: String) -> void:
	var data: Dictionary = OFFHAND_LIBRARY.get_offhand(offhand_id)
	if data.is_empty() or _off_hand_slot == null:
		return
	_off_hand_slot.set_item(data["icon"], data["name"], 0)
	_off_hand_slot.tooltip_text = "%s\nOFF HAND  ·  %s\n%s" % [data["name"], data["class"], data["tagline"]]
	_off_hand_name.text = str(data["name"])
	_off_hand_type.text = "OFF HAND  ·  %s" % str(data["class"])

func _update_offhand_detail(offhand_id: String) -> void:
	var data: Dictionary = OFFHAND_LIBRARY.get_offhand(offhand_id)
	if data.is_empty() or _weapon_detail_name == null:
		return
	_weapon_detail_name.text = str(data["name"])
	_weapon_detail_style.text = "%s  ·  %s" % [str(data["class"]), str(data["tagline"]).to_upper()]
	_weapon_detail_stats.text = str(data["effect"])
	_weapon_detail_desc.text = "%s\n\nThe bow and the kitsune need both hands, so the off-hand is stowed while either is drawn." % str(data["description"])

func _make_label(text: String, position: Vector2, label_size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.size = label_size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.024, 0.018, 0.95))
	label.add_theme_constant_override("outline_size", 3)
	return label
