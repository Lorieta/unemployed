class_name RealmForgeUI
extends OverlayPanel

## Base for the ten dedicated regional forge screens. Each realm subclasses it
## with its own `_configure()` (frame size, theme) and `_compose()` layout.
## Commissioning emits `craft_requested(gear_id)`; the HUD/RegionProgression
## validate, consume materials + gold, equip the piece and re-present the UI.

signal craft_requested(gear_id: String)

var region := ""
var forge_data := {}
var gold := 0
var materials := {}
var gear_entries: Array = []
var note := ""
var accent := Color(1.0, 0.62, 0.28)
var theme_id := "lantern"

func _configure() -> void:
	panel_size = Vector2(940.0, 690.0)
	theme_id = "lantern"

func _ready() -> void:
	_configure()
	title = "REGIONAL FORGE"
	subtitle = ""
	super._ready()
	_apply_theme()

func _build_content() -> void:
	add_paragraph("The coals are being drawn up...", MUTED, 12)

func present(region_id: String, data: Dictionary, gold_amount: int, material_counts: Dictionary, entries: Array, forge_note := "") -> void:
	region = region_id
	forge_data = data
	gold = gold_amount
	materials = material_counts
	gear_entries = entries
	note = forge_note
	theme_id = str(data.get("theme", theme_id))
	accent = data.get("accent", _accent_for(theme_id))
	clear_content()
	set_header(str(data.get("title", "REGIONAL FORGE")), str(data.get("subtitle", "")))
	_apply_theme()
	_compose()

func _accent_for(id: String) -> Color:
	match id:
		"harvest": return Color(0.98, 0.80, 0.34)
		"tide": return Color(0.42, 0.87, 0.96)
		"moss": return Color(0.42, 0.97, 0.78)
		"watch": return Color(0.66, 0.80, 1.0)
		"frost": return Color(0.64, 0.90, 1.0)
		"cinder": return Color(1.0, 0.44, 0.19)
		"barrow": return Color(0.63, 0.87, 1.0)
		"aether": return Color(0.72, 0.84, 1.0)
		"void": return Color(0.77, 0.53, 1.0)
	return Color(1.0, 0.62, 0.28)

func _frame_fill() -> Color:
	match theme_id:
		"harvest": return Color(0.075, 0.056, 0.028, 0.975)
		"tide": return Color(0.02, 0.058, 0.074, 0.975)
		"moss": return Color(0.018, 0.056, 0.038, 0.975)
		"watch": return Color(0.032, 0.04, 0.054, 0.975)
		"frost": return Color(0.036, 0.058, 0.08, 0.975)
		"cinder": return Color(0.075, 0.026, 0.018, 0.975)
		"barrow": return Color(0.03, 0.038, 0.048, 0.975)
		"aether": return Color(0.034, 0.05, 0.07, 0.975)
		"void": return Color(0.052, 0.028, 0.074, 0.975)
	return Color(0.065, 0.045, 0.026, 0.975)

func _apply_theme() -> void:
	if _panel == null:
		return
	_panel.set("fill_color", _frame_fill())
	_panel.set("border_color", accent)
	_panel.set("inner_line_color", Color(accent.r, accent.g, accent.b, 0.28))
	_panel.queue_redraw()
	if _title_label != null:
		_title_label.add_theme_color_override("font_color", accent.lightened(0.4))
	if _subtitle_label != null:
		_subtitle_label.add_theme_color_override("font_color", accent.lerp(Color(0.78, 0.74, 0.68), 0.55))

# ---------------------------------------------------------------------------
# Themed widget helpers shared by the ten per-realm layouts
# ---------------------------------------------------------------------------

func _text(text: String, color := PARCHMENT, size := 13, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 2)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _button(text: String, callback: Callable, min_size := Vector2(170.0, 34.0), enabled := true) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.disabled = not enabled
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", PARCHMENT if enabled else Color(0.5, 0.47, 0.42))
	button.add_theme_color_override("font_hover_color", accent.lightened(0.3))
	button.add_theme_color_override("font_disabled_color", Color(0.48, 0.44, 0.4))
	button.add_theme_stylebox_override("normal", _box(Color(0.07, 0.058, 0.04, 0.95), Color(accent.r, accent.g, accent.b, 0.55)))
	button.add_theme_stylebox_override("hover", _box(Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.22, 0.96), accent))
	button.add_theme_stylebox_override("pressed", _box(Color(0.03, 0.025, 0.02, 0.98), accent))
	button.add_theme_stylebox_override("disabled", _box(Color(0.04, 0.035, 0.03, 0.8), Color(0.24, 0.22, 0.19, 0.8)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if enabled and callback.is_valid():
		button.pressed.connect(callback)
	return button

func _box(fill: Color, border: Color, radius := 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box

func _card(fill := Color(0.07, 0.06, 0.045, 0.72), border_alpha := 0.35, radius := 6) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(fill, Color(accent.r, accent.g, accent.b, border_alpha), radius))
	return card

func _row(sep := 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row

func _col(sep := 6) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", sep)
	return col

func _spacer(width := 0.0, height := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, height)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(accent.r, accent.g, accent.b, 0.24)
	r.custom_minimum_size = Vector2(0.0, 1.0)
	return r

func _keeper_line() -> Label:
	return _text("Smith: %s.  %s" % [str(forge_data.get("keeper", "Smith")), str(forge_data.get("description", ""))], MUTED, 12, true)

func _gold_line() -> Label:
	return _text("PURSE  %d GOLD" % gold, accent.lightened(0.25), 13)

func _material_text(entry: Dictionary) -> String:
	var parts: Array[String] = []
	for req in entry.get("requirements", []):
		var r: Dictionary = req
		parts.append("%s %d/%d" % [str(r.get("name", "?")), int(r.get("have", 0)), int(r.get("need", 0))])
	return "  ·  ".join(parts)

func _material_ok(entry: Dictionary) -> bool:
	for req in entry.get("requirements", []):
		if not bool((req as Dictionary).get("ok", false)):
			return false
	return true

func _craft_button(entry: Dictionary) -> Button:
	var gear_id := str(entry.get("id", ""))
	if bool(entry.get("blocked", false)):
		return _button("STRONGER PIECE WORN", Callable(), Vector2(190.0, 34.0), false)
	if not _material_ok(entry):
		return _button("MATERIALS SHORT", Callable(), Vector2(190.0, 34.0), false)
	var cost := int(entry.get("cost", 0))
	if gold < cost:
		return _button("NEED %d GOLD" % cost, Callable(), Vector2(190.0, 34.0), false)
	return _button("COMMISSION  %d G" % cost, _on_craft.bind(gear_id), Vector2(190.0, 34.0), true)

func _on_craft(gear_id: String) -> void:
	craft_requested.emit(gear_id)

func _gear_bonus_text(entry: Dictionary) -> String:
	return str(entry.get("stat_line", ""))

func _compose() -> void:
	add_paragraph("The forge is quiet.", PARCHMENT, 13)
