class_name RealmPortals
extends Node3D

## Owns the waygate network: eight RealmPortal gates, one RealmBoon ritual per
## realm, the travel chart overlay, the fade-to-black transition and the
## visited/current persistence stored under SaveManager's `realms` key.

const ORNATE_PANEL := preload("res://scenes/hud/ornate_panel.gd")

const FADE_OUT := 0.34
const FADE_HOLD := 0.16
const FADE_IN := 0.46
const SCAN_INTERVAL := 0.25

const PARCHMENT := Color(0.94, 0.9, 0.8, 1.0)
const MUTED := Color(0.66, 0.62, 0.54, 1.0)
const GOLD := Color(0.86, 0.71, 0.4, 1.0)
const GOLD_BRIGHT := Color(1.0, 0.89, 0.6, 1.0)
const OUTLINE := Color(0.02, 0.016, 0.012, 0.96)

var _hero: Node3D
var _camera: Camera3D
var _hud: Node
var _portals: Dictionary = {}
var _boons: Dictionary = {}
var _current_id := ""
var _visited: Dictionary = {}
var _boon_used_at: Dictionary = {}
var _scan_timer := 0.0

var _open := false
var _travelling := false
var _ui_layer: CanvasLayer
var _ui_root: Control
var _panel: Control
var _cards_grid: GridContainer
var _status_label: Label
var _fade_rect: ColorRect
var _panel_tween: Tween

func _ready() -> void:
	add_to_group("realm_portals")
	_resolve_refs()
	_build_world()
	_build_ui()
	_load_state()
	_apply_current_state()
	set_process(true)

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func _build_world() -> void:
	var portals_root := Node3D.new()
	portals_root.name = "Waygates"
	add_child(portals_root)
	var boons_root := Node3D.new()
	boons_root.name = "RealmBoons"
	add_child(boons_root)
	var index := 0
	for entry in RealmCatalog.REALMS:
		var realm: Dictionary = entry
		var realm_id := str(realm.get("id", ""))
		var portal_pos: Vector3 = realm.get("portal", Vector3.ZERO)
		var yaw: float = float(realm.get("yaw", 0.0))
		var portal := RealmPortal.new()
		portal.position = portal_pos
		portal.rotation.y = yaw
		portals_root.add_child(portal)
		portal.setup(realm, self, index)
		_portals[realm_id] = portal
		var boon_spec: Dictionary = realm.get("boon", {})
		if not boon_spec.is_empty():
			var boon := RealmBoon.new()
			var boon_pos: Vector3 = boon_spec.get("pos", Vector3.ZERO)
			boon.position = boon_pos
			boons_root.add_child(boon)
			boon.setup(boon_spec, self, realm_id, index)
			_boons[str(boon_spec.get("id", ""))] = boon
		index += 1

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "WaygateChart"
	_ui_layer.layer = 30
	add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.name = "WaygateOverlay"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_root.visible = false
	_ui_layer.add_child(_ui_root)

	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.006, 0.004, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	_ui_root.add_child(dim)

	var panel_size := Vector2(932.0, 676.0)
	_panel = Control.new()
	_panel.set_script(ORNATE_PANEL)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -panel_size.x * 0.5
	_panel.offset_top = -panel_size.y * 0.5
	_panel.offset_right = panel_size.x * 0.5
	_panel.offset_bottom = panel_size.y * 0.5
	_panel.set("fill_color", Color(0.05, 0.041, 0.03, 0.975))
	_panel.set("border_color", Color(0.8, 0.65, 0.35, 1.0))
	_panel.set("top_gem", true)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.pivot_offset = panel_size * 0.5
	_ui_root.add_child(_panel)

	var title := _make_label("THE WAYGATES OF ELDER SIGIL", 24, PARCHMENT, 5)
	title.position = Vector2(36.0, 16.0)
	title.size = Vector2(panel_size.x - 120.0, 34.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(title)

	var subtitle := _make_label("EIGHT REALMS  ·  CHOOSE A SIGIL TO WALK BETWEEN THEM", 10, MUTED, 2)
	subtitle.position = Vector2(36.0, 50.0)
	subtitle.size = Vector2(panel_size.x - 72.0, 18.0)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(subtitle)

	var divider := ColorRect.new()
	divider.color = Color(0.84, 0.7, 0.4, 0.32)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.position = Vector2(40.0, 76.0)
	divider.size = Vector2(panel_size.x - 80.0, 1.0)
	_panel.add_child(divider)

	_status_label = _make_label("", 11, GOLD, 3)
	_status_label.position = Vector2(40.0, 86.0)
	_status_label.size = Vector2(panel_size.x - 80.0, 20.0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_status_label)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 2
	_cards_grid.add_theme_constant_override("h_separation", 14)
	_cards_grid.add_theme_constant_override("v_separation", 10)
	_cards_grid.position = Vector2(40.0, 114.0)
	_cards_grid.size = Vector2(panel_size.x - 80.0, 476.0)
	_panel.add_child(_cards_grid)

	var footer := _make_label("Press ESC or × to close  ·  Every waygate stands open to a sigil-bearer", 9, Color(0.5, 0.46, 0.38, 1.0), 2)
	footer.position = Vector2(36.0, panel_size.y - 34.0)
	footer.size = Vector2(panel_size.x - 72.0, 18.0)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(footer)

	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -46.0
	close.offset_top = 12.0
	close.offset_right = -14.0
	close.offset_bottom = 40.0
	close.add_theme_font_size_override("font_size", 18)
	close.add_theme_color_override("font_color", GOLD)
	close.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	close.add_theme_stylebox_override("normal", _make_style(Color(0.05, 0.04, 0.03, 0.9), Color(0.44, 0.36, 0.22, 0.95)))
	close.add_theme_stylebox_override("hover", _make_style(Color(0.12, 0.1, 0.065, 0.96), GOLD))
	close.add_theme_stylebox_override("pressed", _make_style(Color(0.03, 0.024, 0.018, 0.98), GOLD))
	close.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	close.pressed.connect(close_travel)
	_panel.add_child(close)

	# Fade layer sits above everything (including the HUD) for waygate travel.
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "WaygateFade"
	fade_layer.layer = 40
	add_child(fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.008, 0.007, 0.01, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.modulate.a = 0.0
	_fade_rect.visible = false
	fade_layer.add_child(_fade_rect)

func _make_label(text: String, font_size: int, color: Color, outline: int = 3) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", outline)
	return label

func _make_style(fill: Color, border: Color, left_edge := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	if left_edge > 0:
		box.border_width_left = left_edge
	box.set_corner_radius_all(4)
	box.anti_aliasing = true
	return box

# ---------------------------------------------------------------------------
# State and persistence
# ---------------------------------------------------------------------------

func _resolve_refs() -> void:
	if _hero == null or not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group("player") as Node3D
	if _hud == null or not is_instance_valid(_hud):
		_hud = get_tree().get_first_node_in_group("hud")
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()

func _load_state() -> void:
	var manager := get_node_or_null("/root/SaveManager")
	var saved: Dictionary = {}
	if manager != null and bool(manager.call("active_exists")):
		var data: Variant = manager.get("active_data")
		if typeof(data) == TYPE_DICTIONARY:
			var saved_realms: Variant = (data as Dictionary).get("realms", {})
			if typeof(saved_realms) == TYPE_DICTIONARY:
				saved = saved_realms as Dictionary
	var saved_visited: Variant = saved.get("visited", [])
	if typeof(saved_visited) == TYPE_ARRAY:
		for item in saved_visited as Array:
			var id := str(item)
			if not id.is_empty():
				_visited[id] = true
	var saved_boons: Variant = saved.get("boons", {})
	if typeof(saved_boons) == TYPE_DICTIONARY:
		var used: Dictionary = saved_boons as Dictionary
		for key in used.keys():
			_boon_used_at[str(key)] = float(used[key])
	var saved_current := str(saved.get("current", ""))
	if not _portals.has(saved_current):
		saved_current = ""
	if saved_current.is_empty() and _hero != null:
		saved_current = RealmCatalog.realm_for_position(_hero.global_position)
	if saved_current.is_empty():
		saved_current = "hearthmere"
	_current_id = saved_current
	_visited[_current_id] = true
	# Restore boon cooldowns from wall-clock timestamps.
	var now := Time.get_unix_time_from_system()
	for key in _boon_used_at.keys():
		var boon_id := str(key)
		var boon := _boons.get(boon_id) as RealmBoon
		if boon == null:
			continue
		var last_used := float(_boon_used_at[key])
		var elapsed := maxf(0.0, now - last_used)
		var remaining := boon.cooldown_total - elapsed
		if remaining > 0.0:
			boon.set_cooldown_remaining(remaining)

func _save_realms() -> void:
	var manager := get_node_or_null("/root/SaveManager")
	if manager == null or not bool(manager.call("active_exists")):
		return
	var visited_list: Array = []
	for key in _visited.keys():
		visited_list.append(str(key))
	visited_list.sort()
	manager.call("save_progress", {
		"realms": {
			"current": _current_id,
			"visited": visited_list,
			"boons": _boon_used_at.duplicate(),
		},
	})

func _apply_current_state() -> void:
	for key in _portals.keys():
		var portal := _portals[key] as RealmPortal
		if portal != null:
			portal.set_current_realm(str(key) == _current_id)

func _set_current(realm_id: String) -> void:
	if not _portals.has(realm_id):
		return
	var changed := false
	if _current_id != realm_id:
		_current_id = realm_id
		changed = true
	if not _visited.has(realm_id):
		_visited[realm_id] = true
		changed = true
	_apply_current_state()
	if changed:
		_save_realms()

func _process(delta: float) -> void:
	if _hero == null or not is_instance_valid(_hero) or _hud == null or not is_instance_valid(_hud):
		_resolve_refs()
	if _hero == null or not is_instance_valid(_hero):
		return
	if _travelling:
		return
	_scan_timer -= delta
	if _scan_timer > 0.0:
		return
	_scan_timer = SCAN_INTERVAL
	var id := RealmCatalog.realm_for_position(_hero.global_position)
	if id != _current_id:
		_set_current(id)

# ---------------------------------------------------------------------------
# Travel chart overlay
# ---------------------------------------------------------------------------

func is_open() -> bool:
	return _open

func open_travel(_near_realm_id: String = "") -> void:
	if _open or _travelling:
		return
	_open = true
	_ui_root.visible = true
	_ui_root.modulate.a = 0.0
	_panel.scale = Vector2(0.965, 0.965)
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	_panel_tween = create_tween()
	_panel_tween.set_parallel(true)
	_panel_tween.tween_property(_ui_root, "modulate:a", 1.0, 0.15)
	_panel_tween.tween_property(_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_refresh_cards()
	if _hud != null and _hud.has_method("set_external_overlay_open"):
		_hud.call("set_external_overlay_open", "waygates", true)
		_hud.call("_play_ui_sfx")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func close_travel() -> void:
	if not _open:
		return
	_open = false
	_ui_root.visible = false
	if _hud != null and is_instance_valid(_hud):
		if _hud.has_method("set_external_overlay_open"):
			_hud.call("set_external_overlay_open", "waygates", false)

func _refresh_cards() -> void:
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()
	if _status_label != null:
		_status_label.text = "CURRENT REALM  ·  %s" % RealmCatalog.realm_title(_current_id)
	for entry in RealmCatalog.REALMS:
		var realm: Dictionary = entry
		_cards_grid.add_child(_make_card(realm))

func _make_card(realm: Dictionary) -> Button:
	var realm_id := str(realm.get("id", ""))
	var accent: Color = realm.get("accent", Color(0.86, 0.71, 0.4))
	var is_current := realm_id == _current_id
	var visited := _visited.has(realm_id)
	var boon_spec: Dictionary = realm.get("boon", {})
	var boon_name := str(boon_spec.get("name", ""))

	var button := Button.new()
	button.custom_minimum_size = Vector2(410.0, 111.0)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal_fill := Color(0.075, 0.062, 0.044, 0.95)
	if is_current:
		normal_fill = Color(accent.r * 0.14 + 0.04, accent.g * 0.14 + 0.035, accent.b * 0.14 + 0.03, 0.97)
	button.add_theme_stylebox_override("normal", _make_style(normal_fill, accent.darkened(0.28), 4))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.14, 0.115, 0.078, 0.98), accent.lightened(0.18), 4))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.04, 0.033, 0.024, 0.99), accent.lightened(0.3), 4))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(_on_card_pressed.bind(realm_id))

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	button.add_child(box)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 18.0
	box.offset_right = -12.0
	box.offset_top = 8.0
	box.offset_bottom = -8.0

	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 8)
	box.add_child(title_row)

	var gem := ColorRect.new()
	gem.color = accent
	gem.custom_minimum_size = Vector2(9.0, 9.0)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(gem)

	var title_label := _make_label(str(realm.get("title", "")), 15, accent.lightened(0.36), 3)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title_label)

	if is_current:
		var here := _make_label("YOU ARE HERE", 9, GOLD_BRIGHT, 2)
		here.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(here)

	var subtitle_label := _make_label(str(realm.get("subtitle", "")), 10, PARCHMENT, 2)
	subtitle_label.clip_text = true
	subtitle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(subtitle_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 6.0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)

	var status := ""
	var status_color := accent.lightened(0.2)
	if is_current:
		status = "WAYGATE READY  ·  RITUAL: %s" % boon_name.to_upper()
	elif visited:
		status = "VISITED  ·  RITUAL: %s" % boon_name.to_upper()
	else:
		status = "UNVISITED  ·  WAYGATE OPEN  ·  RITUAL: %s" % boon_name.to_upper()
		status_color = MUTED
	var status_label := _make_label(status, 9, status_color, 2)
	status_label.clip_text = true
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(status_label)
	return button

func _on_card_pressed(realm_id: String) -> void:
	if _travelling:
		return
	if _hud != null and is_instance_valid(_hud) and _hud.has_method("_play_ui_sfx"):
		_hud.call("_play_ui_sfx")
	close_travel()
	_travel_to(realm_id)

func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		close_travel()

func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_ESCAPE or key_event.is_action_pressed("ui_cancel"):
			close_travel()
			get_viewport().set_input_as_handled()

# ---------------------------------------------------------------------------
# Travel
# ---------------------------------------------------------------------------

func _travel_to(realm_id: String) -> void:
	if _travelling:
		return
	var realm := RealmCatalog.realm_by_id(realm_id)
	if realm.is_empty():
		return
	_travelling = true
	_resolve_refs()
	var accent: Color = realm.get("accent", Color.WHITE)
	var source_portal := _portals.get(_current_id) as RealmPortal
	if source_portal != null:
		source_portal.pulse()
	if _hero != null and is_instance_valid(_hero):
		_hero.call("set_movement_locked", true)
		if _hero is CharacterBody3D:
			(_hero as CharacterBody3D).velocity = Vector3.ZERO

	if _fade_rect != null:
		_fade_rect.visible = true
		var fade_in_tween := create_tween()
		fade_in_tween.tween_property(_fade_rect, "modulate:a", 1.0, FADE_OUT).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await fade_in_tween.finished
	else:
		await get_tree().process_frame

	_place_hero_in_realm(realm, true)

	if _fade_rect != null:
		await get_tree().create_timer(FADE_HOLD).timeout
		var fade_out_tween := create_tween()
		fade_out_tween.tween_property(_fade_rect, "modulate:a", 0.0, FADE_IN).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		await fade_out_tween.finished
		_fade_rect.visible = false
	else:
		await get_tree().process_frame

	if _hero != null and is_instance_valid(_hero):
		var locked := false
		if _hud != null and is_instance_valid(_hud) and _hud.has_method("is_ui_active"):
			locked = bool(_hud.call("is_ui_active"))
		_hero.call("set_movement_locked", locked)
	if _hud != null and is_instance_valid(_hud) and _hud.has_method("show_toast"):
		_hud.call("show_toast", "You step through the waygate into %s." % str(realm.get("title", "the realm")), 2.6)
	# Arrival burst is spawned after the reveal so the particles are visible.
	_spawn_arrival_vfx(realm, accent)
	_travelling = false

## Instant version used by headless checks / debug tools: no fade or awaits.
func travel_immediate(realm_id: String) -> bool:
	var realm := RealmCatalog.realm_by_id(realm_id)
	if realm.is_empty():
		return false
	if _open:
		close_travel()
	_resolve_refs()
	_place_hero_in_realm(realm, false)
	return true

func _place_hero_in_realm(realm: Dictionary, with_vfx: bool) -> void:
	var realm_id := str(realm.get("id", ""))
	var arrival: Vector3 = realm.get("arrival", Vector3.ZERO)
	var yaw: float = float(realm.get("yaw", 0.0))
	if _hero != null and is_instance_valid(_hero):
		_hero.global_position = arrival
		_hero.rotation.y = yaw
		if _hero.has_method("set_camera_yaw"):
			_hero.call("set_camera_yaw", yaw)
		if _hero is CharacterBody3D:
			(_hero as CharacterBody3D).velocity = Vector3.ZERO
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()
	if _camera != null and is_instance_valid(_camera):
		# Drop the lens to a lower arrival angle so the waygate arch reads as a
		# full silhouette on the horizon instead of just its dais in the dirt.
		var arrival_pitch := deg_to_rad(-10.0)
		_camera.set("_yaw", yaw)
		_camera.set("_target_yaw", yaw)
		_camera.set("_pitch", arrival_pitch)
		_camera.set("_target_pitch", arrival_pitch)
		_camera.global_position = arrival + Vector3(sin(yaw) * 4.6, 1.9, cos(yaw) * 4.6)
	_set_current(realm_id)
	_scan_timer = SCAN_INTERVAL
	if with_vfx:
		var accent: Color = realm.get("accent", Color.WHITE)
		_spawn_arrival_vfx(realm, accent)

func _spawn_arrival_vfx(realm: Dictionary, accent: Color) -> void:
	if not VFXKit.enabled():
		return
	var arrival: Vector3 = realm.get("arrival", Vector3.ZERO)
	VFXKit.ring_burst(self, arrival + Vector3(0.0, 0.14, 0.0), accent, 2.3, 0.55, {"amount": 30})
	VFXKit.motes(self, arrival + Vector3(0.0, 1.1, 0.0), accent.lightened(0.2), {
		"amount": 22,
		"scale": 0.85,
		"speed_min": 0.35,
		"speed_max": 1.8,
		"lifetime": 1.4,
	})
	VFXKit.flash(self, arrival + Vector3(0.0, 1.25, 0.0), accent, 1.9, 0.34)
	VFXKit.light_burst(self, arrival + Vector3(0.0, 1.5, 0.0), accent, 2.6, 6.0, 0.5)

# ---------------------------------------------------------------------------
# Boons
# ---------------------------------------------------------------------------

func claim_boon(boon: RealmBoon) -> bool:
	_resolve_refs()
	if _hud != null and is_instance_valid(_hud) and _hud.has_method("grant_realm_boon"):
		return bool(_hud.call("grant_realm_boon", boon.title, boon.gold_reward, boon.xp_reward, boon.heal_fraction))
	print("[RealmBoon] %s claimed (no HUD attached)" % boon.title)
	return true

func on_boon_claimed(boon: RealmBoon) -> void:
	_boon_used_at[boon.boon_id] = Time.get_unix_time_from_system()
	_save_realms()

# ---------------------------------------------------------------------------
# Introspection helpers (tests / HUD)
# ---------------------------------------------------------------------------

func current_realm() -> String:
	return _current_id

func visited_realms() -> Array:
	var list: Array = []
	for key in _visited.keys():
		list.append(str(key))
	list.sort()
	return list

func portal_for(realm_id: String) -> RealmPortal:
	return _portals.get(realm_id) as RealmPortal

func boon_for(realm_id: String) -> RealmBoon:
	var realm := RealmCatalog.realm_by_id(realm_id)
	if realm.is_empty():
		return null
	var spec: Dictionary = realm.get("boon", {})
	return _boons.get(str(spec.get("id", ""))) as RealmBoon
