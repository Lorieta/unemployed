extends RealmShopUI

## Mosslight Hamlet — The Glade Basket: stock divided into two hanging baskets
## ("Leaf & Dew" and "Root & Flame") shown as side-by-side shelf rows.

func _configure() -> void:
	panel_size = Vector2(980.0, 690.0)
	theme_id = "moss"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	info.add_child(_text(_stock_summary(), MUTED, 11))
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	var stock: Array = shop_data.get("stock", [])
	var half := int(ceil(float(stock.size()) / 2.0))
	var groups := [
		{"name": "LEAF & DEW", "items": stock.slice(0, half)},
		{"name": "ROOT & FLAME", "items": stock.slice(half)},
	]
	var baskets := _row(14)
	for group in groups:
		var basket := _card(Color(0.026, 0.072, 0.048, 0.7), 0.45, 12)
		basket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := _col(6)
		inner.add_child(_text(str(group["name"]), accent.lightened(0.25), 12))
		inner.add_child(_rule())
		for raw in group["items"]:
			var entry: Dictionary = raw
			var row := _row(8)
			var body := _col(1)
			body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			body.add_child(_text(str(entry.get("name", "")), PARCHMENT, 13))
			body.add_child(_text(str(entry.get("desc", "")), MUTED, 10, true))
			row.add_child(body)
			var side := _col(3)
			side.add_child(_text(_own_text(entry), MUTED, 10))
			side.add_child(_buy_button(entry))
			row.add_child(side)
			inner.add_child(row)
			inner.add_child(_rule())
		basket.add_child(inner)
		baskets.add_child(basket)
	content_box.add_child(baskets)
	content_box.add_child(_text("Ysolde's whisper: %s  ·  %s" % [str(shop_data.get("flavor", "")), note], MUTED, 11, true))
