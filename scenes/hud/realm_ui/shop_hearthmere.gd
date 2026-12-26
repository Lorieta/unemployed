extends RealmShopUI

## Hearthmere — The Lantern Bazaar: a warm counter-row ledger with the keeper's
## greeting above and each ware laid out along a single lamp-lit shelf.

func _configure() -> void:
	panel_size = Vector2(920.0, 670.0)
	theme_id = "lantern"

func _compose() -> void:
	content_box.add_theme_constant_override("separation", 8)
	var top := _row(14)
	var info := _col(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	info.add_child(_text("Lamplight Market  ·  %s" % _stock_summary(), MUTED, 11))
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	var index := 1
	for raw in shop_data.get("stock", []):
		var entry: Dictionary = raw
		var card := _card(Color(0.085, 0.068, 0.045, 0.66), 0.28)
		var row := _row(12)
		var numeral := _text("%02d" % index, accent.darkened(0.1), 15)
		numeral.custom_minimum_size = Vector2(30.0, 0.0)
		row.add_child(numeral)
		var body := _col(2)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text(str(entry.get("name", "")), PARCHMENT, 14))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		row.add_child(body)
		var owned := _text(_own_text(entry), MUTED, 11)
		owned.custom_minimum_size = Vector2(84.0, 0.0)
		owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(owned)
		row.add_child(_buy_button(entry))
		card.add_child(row)
		content_box.add_child(card)
		index += 1
	content_box.add_child(_rule())
	content_box.add_child(_text("%s  ·  %s" % [str(shop_data.get("flavor", "")), note], MUTED, 11, true))
