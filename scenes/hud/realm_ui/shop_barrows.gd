extends RealmShopUI

## Lantern's End — Reliquary: a narrow central aisle of stone offering-cards,
## each numbered like a lamp niche and centred on pale blue light.

func _configure() -> void:
	panel_size = Vector2(900.0, 720.0)
	theme_id = "barrow"

func _compose() -> void:
	var banner := _card(Color(0.035, 0.045, 0.058, 0.86), 0.5, 4)
	var banner_row := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	info.add_child(_text(_stock_summary(), MUTED, 11))
	banner_row.add_child(info)
	banner_row.add_child(_gold_line())
	banner.add_child(banner_row)
	content_box.add_child(banner)
	var roman := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]
	var index := 0
	for raw in shop_data.get("stock", []):
		var entry: Dictionary = raw
		var card := _card(Color(0.04, 0.05, 0.065, 0.78), 0.34, 2)
		var row := _row(12)
		var niche := _text("LAMP %s" % str(roman[index % roman.size()]), accent, 10)
		niche.custom_minimum_size = Vector2(64.0, 0.0)
		row.add_child(niche)
		var body := _col(1)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text(str(entry.get("name", "")), PARCHMENT, 13))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 10, true))
		row.add_child(body)
		var side := _col(2)
		side.add_child(_text(_own_text(entry), MUTED, 10))
		side.add_child(_buy_button(entry))
		row.add_child(side)
		card.add_child(row)
		content_box.add_child(card)
		index += 1
	content_box.add_child(_rule())
	content_box.add_child(_text("%s  ·  %s" % [str(shop_data.get("flavor", "")), note], MUTED, 11, true))
