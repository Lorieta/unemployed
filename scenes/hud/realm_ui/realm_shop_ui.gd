class_name RealmShopUI
extends OverlayPanel

## Base for the ten dedicated realm merchant screens. Every realm subclasses
## this with its own `_configure()` (frame size, theme) and its own `_compose()`
## layout. The base only supplies themed widgets and the purchase signal; the
## HUD owns the purse, satchel and save file.

signal purchase_requested(item_id: String)

var region := ""
var shop_data := {}
var gold := 0
var ledger := {}
var note := ""
var accent := Color(1.0, 0.72, 0.34)
var theme_id := "lantern"

func _configure() -> void:
	panel_size = Vector2(900.0, 660.0)
	theme_id = "lantern"

func _ready() -> void:
	_configure()
	title = "MARKET"
	subtitle = ""
	super._ready()
	_apply_theme()

func _build_content() -> void:
	add_paragraph("The keeper is setting out their wares...", MUTED, 12)

func present(region_id: String, data: Dictionary, gold_amount: int, purchase_ledger: Dictionary, shop_note := "") -> void:
	region = region_id
	shop_data = data
	gold = gold_amount
	ledger = purchase_ledger
	note = shop_note
	theme_id = str(data.get("theme", theme_id))
	accent = data.get("accent", _accent_for(theme_id))
	clear_content()
	set_header(str(data.get("title", "MARKET")), str(data.get("subtitle", "")))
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
	return Color(1.0, 0.72, 0.34)

func _frame_fill() -> Color:
	match theme_id:
		"harvest": return Color(0.075, 0.058, 0.03, 0.975)
		"tide": return Color(0.022, 0.06, 0.075, 0.975)
		"moss": return Color(0.02, 0.058, 0.04, 0.975)
		"watch": return Color(0.035, 0.042, 0.055, 0.975)
		"frost": return Color(0.04, 0.06, 0.08, 0.975)
		"cinder": return Color(0.07, 0.028, 0.02, 0.975)
		"barrow": return Color(0.032, 0.04, 0.048, 0.975)
		"aether": return Color(0.036, 0.052, 0.07, 0.975)
		"void": return Color(0.05, 0.03, 0.072, 0.975)
	return Color(0.07, 0.052, 0.032, 0.975)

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

func _button(text: String, callback: Callable, min_size := Vector2(140.0, 32.0), enabled := true) -> Button:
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
	var desc := str(shop_data.get("description", ""))
	return _text("Keeper: %s.  %s" % [str(shop_data.get("keeper", "Shopkeeper")), desc], MUTED, 12, true)

func _gold_line() -> Label:
	return _text("PURSE  %d GOLD" % gold, accent.lightened(0.25), 13)

func _own_count(entry: Dictionary) -> int:
	return int(ledger.get(str(entry.get("id", "")), 0))

func _own_text(entry: Dictionary) -> String:
	var limit := int(entry.get("max", 0))
	var owned := _own_count(entry)
	if limit > 0:
		return "owned %d / %d" % [owned, limit]
	return "owned %d" % owned

func _buy_button(entry: Dictionary) -> Button:
	var item_id := str(entry.get("id", ""))
	var limit := int(entry.get("max", 0))
	var owned := _own_count(entry)
	var price := int(entry.get("price", 0))
	if limit > 0 and owned >= limit:
		return _button("SOLD OUT", Callable(), Vector2(152.0, 32.0), false)
	if gold < price:
		return _button("NEED %d G" % price, Callable(), Vector2(152.0, 32.0), false)
	return _button("BUY  %d G" % price, _on_buy.bind(item_id), Vector2(152.0, 32.0), true)

func _on_buy(item_id: String) -> void:
	purchase_requested.emit(item_id)

func _stock_summary() -> String:
	var count := 0
	var sold_out := 0
	for entry in shop_data.get("stock", []):
		var e: Dictionary = entry
		if int(ledger.get(str(e.get("id", "")), 0)) > 0:
			count += 1
		var limit := int(e.get("max", 0))
		if limit > 0 and int(ledger.get(str(e.get("id", "")), 0)) >= limit:
			sold_out += 1
	return "%d wares · %d kinds bought · %d sold out" % [(shop_data.get("stock", []) as Array).size(), count, sold_out]

## Filled in by every realm's dedicated script with its own arrangement.
func _compose() -> void:
	add_paragraph("The stall is open.", PARCHMENT, 13)
