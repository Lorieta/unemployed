extends RealmShopUI

## Coldharbor — The Hearth & Flask: a three-by grid of blue ice-cache cards with
## the purse and keeper's warmth pinned above.

func _configure() -> void:
	panel_size = Vector2(980.0, 700.0)
	theme_id = "frost"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	top.add_child(info)
	var purse := _card(Color(0.04, 0.07, 0.095, 0.85), 0.5, 14)
	purse.add_child(_gold_line())
	top.add_child(purse)
	content_box.add_child(top)
	content_box.add_child(_text("Frost-stores  ·  %s" % _stock_summary(), MUTED, 11))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for raw in shop_data.get("stock", []):
		var entry: Dictionary = raw
		var card := _card(Color(0.05, 0.078, 0.1, 0.76), 0.46, 14)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := _col(4)
		var name_label := _text(str(entry.get("name", "")), accent.lightened(0.35), 13)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(name_label)
		var desc := _text(str(entry.get("desc", "")), MUTED, 10, true)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(desc)
		var meta := _text("%s   ·   %d GOLD" % [_own_text(entry), int(entry.get("price", 0))], PARCHMENT, 11)
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(meta)
		var btn := _buy_button(entry)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_child(btn)
		card.add_child(inner)
		grid.add_child(card)
	content_box.add_child(grid)
	content_box.add_child(_rule())
	content_box.add_child(_text("%s  ·  %s" % [str(shop_data.get("flavor", "")), note], MUTED, 11, true))
