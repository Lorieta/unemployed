class_name MapPanel
extends OverlayPanel

## World atlas + live regional map. The atlas shows every region, its routes,
## level and unlock state; the viewport below tracks the hero in the current
## region's generated terrain.

const MINIMAP_OVERLAY := preload("res://scenes/hud/minimap_overlay.gd")

var _camera: Camera3D
var _player: Node3D
var _viewport: SubViewport
var _region_buttons: Dictionary = {}
var _info: Label
var _selected := ""
var _coord: Label
var _refresh_timer := 0.0

func _ready() -> void:
	title = "THE ATLAS OF ELDER SIGIL"
	subtitle = "TEN REALMS  ·  FOUR PLACES EACH  ·  PHYSICAL WAYGATES  ·  THE LIVING WORLD"
	panel_size = Vector2(980.0, 690.0)
	super._ready()

func _reg() -> Node:
	return get_node_or_null("/root/RegionProgression")

func _build_content() -> void:
	add_paragraph("A living atlas drawn by lamplight. Every region is a complete open map joined to its neighbours by physical waygates. Waygates carry level, discovery, item, key and boss requirements; portals and the atlas agree. Each region keeps its own town, guild board, forge, waystone, dungeon entrances, elite, regional boss trial and field event.", MUTED, 11)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	content_box.add_child(grid)
	var reg := _reg()
	for region in RegionAtlas.REGION_ORDER:
		var info := RegionAtlas.profile(region)
		var button := Button.new()
		button.custom_minimum_size = Vector2(292, 42)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_on_region_selected.bind(str(region)))
		grid.add_child(button)
		_region_buttons[str(region)] = button
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(0, 112)
	_info.add_theme_font_size_override("font_size", 12)
	_info.add_theme_color_override("font_color", Color(0.86, 0.84, 0.72))
	content_box.add_child(_info)
	add_rule()
	var head := HBoxContainer.new()
	content_box.add_child(head)
	var live := Label.new()
	live.text = "CURRENT REGION  ·  LIVE VIEW"
	live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live.add_theme_color_override("font_color", GOLD)
	head.add_child(live)
	_coord = Label.new()
	_coord.add_theme_color_override("font_color", GOLD_BRIGHT)
	head.add_child(_coord)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0.0, 250.0)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_child(holder)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(container)
	_viewport = SubViewport.new()
	_viewport.handle_input_locally = false
	_viewport.size = Vector2i(900, 250)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 84.0
	_camera.near = 0.1
	_camera.far = 220.0
	_camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_camera.current = true
	_viewport.add_child(_camera)
	var overlay := Control.new()
	overlay.set_script(MINIMAP_OVERLAY)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(overlay)
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _viewport != null and get_viewport() != null:
		_viewport.world_3d = get_viewport().world_3d
	_selected = str(reg.call("current_region")) if reg != null else "hearthmere"
	_refresh_atlas()
	_show_region(_selected)
	_update_camera()

func open() -> void:
	super.open()
	_refresh_atlas()
	_show_region(_selected)
	_update_camera()

func _on_region_selected(region: String) -> void:
	_selected = region
	_show_region(region)

func _refresh_atlas() -> void:
	var reg := _reg()
	if reg == null:
		return
	var current := str(reg.call("current_region"))
	for region in RegionAtlas.REGION_ORDER:
		var info := RegionAtlas.profile(region)
		var button: Button = _region_buttons.get(str(region))
		if button == null:
			continue
		var unlocked := bool(reg.call("is_unlocked", region))
		var state := "OPEN"
		if region == current:
			state = "HERE"
		elif not unlocked:
			state = "LOCKED"
		var bosses: Variant = reg.call("defeated_bosses")
		var boss_done: bool = bosses is Array and (bosses as Array).has(region)
		var here_sub := ""
		if region == current:
			var sub := str(reg.call("current_sub"))
			here_sub = "  ·  %s" % str(RegionAtlas.SUB_NAMES.get(sub, sub))
		button.text = "%s  ·  %s  ·  %s%s%s" % [str(info.get("name", region)), RegionAtlas.level_range_text(region), state, here_sub, "  ★" if boss_done else ""]
		button.modulate = Color(1.0, 0.9, 0.6) if region == current else (Color(0.82, 0.94, 0.84) if unlocked else Color(0.62, 0.6, 0.62))

func _show_region(region: String) -> void:
	var reg := _reg()
	if _info == null:
		return
	var info := RegionAtlas.profile(region)
	var routes: Array = []
	for r in RegionAtlas.routes(region):
		var rid := str(r)
		routes.append("%s (%s)" % [str(RegionAtlas.profile(rid).get("name", rid)), RegionAtlas.level_range_text(rid)])
	var unlocked := bool(reg.call("is_unlocked", region)) if reg != null else true
	var req := str(reg.call("travel_requirement", region)) if reg != null else ""
	var status := "Unlocked" if unlocked else ("Locked — " + req)
	var dungeon_names: Array = []
	for d in info.get("dungeons", []):
		dungeon_names.append("%s (Lv %d)" % [str(d.get("name", "")), int(d.get("level", 1))])
	var sub_names: Array = []
	for s in RegionAtlas.SUBLOCATIONS:
		var s_name := str(RegionAtlas.SUB_NAMES.get(s, s))
		sub_names.append("%s%s" % [s_name, "" if (reg == null or bool(reg.call("sub_unlocked", region, s))) else " (sealed)"])
	var env_info: Dictionary = info.get("environment", {})
	var env_line := ""
	if not env_info.is_empty():
		env_line = "\nEnvironment — %s  ·  %s\n%s" % [
			str(env_info.get("name", "")), str(env_info.get("mechanic", "")), str(env_info.get("summary", "")),
		]
	_info.text = "%s — %s\n%s  ·  %s\nPlaces: %s\nWaygates: %s\nDungeons: %s  ·  Boss: %s%s" % [
		str(info.get("name", region)).to_upper(), str(info.get("subtitle", "")),
		RegionAtlas.level_range_text(region), status,
		", ".join(sub_names), ", ".join(routes), ", ".join(dungeon_names), str(info.get("boss_name", "?")),
		env_line,
	]

func _process(delta: float) -> void:
	if _camera == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_refresh_timer -= delta
	if _refresh_timer <= 0.0 and visible:
		_refresh_timer = 0.6
		_refresh_atlas()
	_update_camera(delta)

func _update_camera(delta := 0.0) -> void:
	if _camera == null:
		return
	if _player != null:
		var target := Vector3(_player.global_position.x, 60.0, _player.global_position.z)
		if delta <= 0.0 or _camera.global_position.distance_squared_to(target) > 10000.0:
			_camera.global_position = target
		else:
			_camera.global_position = _camera.global_position.lerp(target, 1.0 - exp(-7.0 * delta))
		if _coord != null:
			_coord.text = "%d, %d" % [roundi(_player.global_position.x), roundi(_player.global_position.z)]
	else:
		_camera.global_position = Vector3(0.0, 60.0, 0.0)
