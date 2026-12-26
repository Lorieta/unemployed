extends RealmShopUI

## Northwatch — Provisioners: a quartermaster's ledger table with column
## headings, alternating row tints and compact order buttons.

func _configure() -> void:
	panel_size = Vector2(940.0, 680.0)
	theme_id = "watch"

func _compose() -> void:
	content_box.add_theme_constant_override("separation", 5)
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	var head := _row(10)
	var cols := [["WARE", 300.0], ["ON HAND", 96.0], ["PRICE", 80.0], ["ORDER", 170.0]]
	for spec in cols:
		var label := _text(str(spec[0]), accent.lightened(0.2), 10)
		if float(spec[1]) > 0.0:
			label.custom_minimum_size = Vector2(float(spec[1]), 0.0)
		head.add_child(label)
	content_box.add_child(head)
	content_box.add_child(_rule())
	var stripe := 0
	for raw in shop_data.get("stock", []):
		var entry: Dictionary = raw
		var fill := Color(0.058, 0.068, 0.086, 0.72) if stripe % 2 == 0 else Color(0.04, 0.048, 0.062, 0.72)
		var card := _card(fill, 0.22, 3)
		var row := _row(10)
		var body := _col(1)
		body.custom_minimum_size = Vector2(300.0, 0.0)
		body.add_child(_text(str(entry.get("name", "")), PARCHMENT, 13))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 10, true))
		row.add_child(body)
		var own := _text(_own_text(entry), MUTED, 11)
		own.custom_minimum_size = Vector2(96.0, 0.0)
		row.add_child(own)
		var price := _text("%d G" % int(entry.get("price", 0)), accent.lightened(0.3), 13)
		price.custom_minimum_size = Vector2(80.0, 0.0)
		row.add_child(price)
		row.add_child(_buy_button(entry))
		card.add_child(row)
		content_box.add_child(card)
		stripe += 1
	content_box.add_child(_text("%s  ·  %s" % [_stock_summary(), note], MUTED, 11, true))
