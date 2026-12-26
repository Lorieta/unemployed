extends RealmShopUI

## Millcross — The Sheaf & Sickle: a two-column market-stall grid of hanging
## price cards, like sheaves tied to a rail.

func _configure() -> void:
	panel_size = Vector2(960.0, 700.0)
	theme_id = "harvest"

func _compose() -> void:
	var header := _row(10)
	var title := _col(2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(_keeper_line())
	title.add_child(_text(_stock_summary(), MUTED, 11))
	header.add_child(title)
	header.add_child(_gold_line())
	content_box.add_child(header)
	content_box.add_child(_rule())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for raw in shop_data.get("stock", []):
		var entry: Dictionary = raw
		var card := _card(Color(0.09, 0.072, 0.034, 0.72), 0.4, 8)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := _col(4)
		var head := _row(8)
		var name_label := _text(str(entry.get("name", "")), accent.lightened(0.3), 14)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_label)
		head.add_child(_text(_own_text(entry), MUTED, 10))
		col.add_child(head)
		col.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		var foot := _row(8)
		foot.add_child(_text("%d GOLD" % int(entry.get("price", 0)), PARCHMENT, 12))
		foot.add_child(_spacer())
		foot.add_child(_buy_button(entry))
		col.add_child(foot)
		card.add_child(col)
		grid.add_child(card)
	content_box.add_child(grid)
	content_box.add_child(_rule())
	content_box.add_child(_text("Cobb's chalkboard: %s" % str(shop_data.get("flavor", "")), MUTED, 11, true))
	content_box.add_child(_text(note, MUTED, 11, true))
