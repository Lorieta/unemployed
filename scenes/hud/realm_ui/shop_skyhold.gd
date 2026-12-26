extends RealmShopUI

## Cloudrest — Windmarket: a split two-panel stall. Wares run down the wide left
## rail while the right panel carries the keeper's note, purse and tally.

func _configure() -> void:
	panel_size = Vector2(1000.0, 680.0)
	theme_id = "aether"

func _compose() -> void:
	var split := _row(16)
	var rail := _col(6)
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.size_flags_stretch_ratio = 2.1
	for raw in shop_data.get("stock", []):
		var entry: Dictionary = raw
		var card := _card(Color(0.036, 0.056, 0.078, 0.72), 0.3, 8)
		var row := _row(10)
		var body := _col(1)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text(str(entry.get("name", "")), accent.lightened(0.28), 13))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 10, true))
		row.add_child(body)
		var side := _col(2)
		side.add_child(_text(_own_text(entry), MUTED, 10))
		side.add_child(_buy_button(entry))
		row.add_child(side)
		card.add_child(row)
		rail.add_child(card)
	split.add_child(rail)
	var panel := _card(Color(0.045, 0.066, 0.09, 0.82), 0.5, 12)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side_col := _col(8)
	side_col.add_child(_text("KEEPER'S NOTE", accent.lightened(0.2), 11))
	side_col.add_child(_text(str(shop_data.get("keeper", "Keeper")), PARCHMENT, 15))
	side_col.add_child(_rule())
	side_col.add_child(_text(str(shop_data.get("description", "")), PARCHMENT, 12, true))
	side_col.add_child(_rule())
	side_col.add_child(_text("PURSE", MUTED, 10))
	var gold_big := _text("%d GOLD" % gold, accent.lightened(0.3), 22)
	side_col.add_child(gold_big)
	side_col.add_child(_text(_stock_summary(), MUTED, 11, true))
	side_col.add_child(_rule())
	side_col.add_child(_text(str(shop_data.get("flavor", "")), MUTED, 11, true))
	side_col.add_child(_text(note, MUTED, 11, true))
	panel.add_child(side_col)
	split.add_child(panel)
	content_box.add_child(split)
