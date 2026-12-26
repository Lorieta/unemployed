extends RealmShopUI

## Saltmere — Shell Market: wares sorted into three tall tide-racks, each a
## narrow column of shell-pale cards with the price set like a tide mark.

func _configure() -> void:
	panel_size = Vector2(1000.0, 680.0)
	theme_id = "tide"

func _compose() -> void:
	var top := _row(12)
	var left := _col(2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_keeper_line())
	left.add_child(_text("Tide-racks  ·  %s" % _stock_summary(), MUTED, 11))
	top.add_child(left)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	var rack := _row(12)
	var columns: Array = [_col(8), _col(8), _col(8)]
	for col in columns:
		(col as VBoxContainer).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stock: Array = shop_data.get("stock", [])
	for i in stock.size():
		var entry: Dictionary = stock[i]
		var col: VBoxContainer = columns[i % columns.size()]
		var card := _card(Color(0.03, 0.075, 0.09, 0.74), 0.42, 10)
		var inner := _col(2)
		inner.add_child(_text(str(entry.get("name", "")).to_upper(), accent.lightened(0.32), 11))
		inner.add_child(_text(str(entry.get("desc", "")), PARCHMENT, 11, true))
		inner.add_child(_text("%s  ·  %d G" % [_own_text(entry), int(entry.get("price", 0))], MUTED, 10))
		inner.add_child(_buy_button(entry))
		card.add_child(inner)
		col.add_child(card)
	for col in columns:
		rack.add_child(col as Control)
	content_box.add_child(rack)
	content_box.add_child(_rule())
	content_box.add_child(_text("%s  %s" % [str(shop_data.get("flavor", "")), note], MUTED, 11, true))
