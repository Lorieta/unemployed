extends RealmShopUI

## Ashen Rest — The Ember Exchange: one featured flask shown large at the top in
## a glowing basalt frame, with the rest of the stock below in twin shelves.

func _configure() -> void:
	panel_size = Vector2(960.0, 700.0)
	theme_id = "cinder"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	var stock: Array = shop_data.get("stock", [])
	if stock.is_empty():
		content_box.add_child(_text("The shelves are bare tonight.", MUTED, 13))
		return
	var featured: Dictionary = stock[0]
	var hero := _card(Color(0.11, 0.038, 0.024, 0.86), 0.7, 10)
	var hero_row := _row(14)
	var hero_body := _col(3)
	hero_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_body.add_child(_text("FEATURED FLASK  ·  %s" % str(featured.get("name", "")).to_upper(), accent.lightened(0.3), 11))
	hero_body.add_child(_text(str(featured.get("desc", "")), PARCHMENT, 13, true))
	hero_body.add_child(_text("%s   ·   %d GOLD" % [_own_text(featured), int(featured.get("price", 0))], MUTED, 11))
	hero_row.add_child(hero_body)
	hero_row.add_child(_buy_button(featured))
	hero.add_child(hero_row)
	content_box.add_child(hero)
	content_box.add_child(_rule())
	var shelves := _row(14)
	var columns: Array = [_col(6), _col(6)]
	for i in range(1, stock.size()):
		var entry: Dictionary = stock[i]
		var col: VBoxContainer = columns[(i - 1) % 2]
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := _row(8)
		var body := _col(1)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text(str(entry.get("name", "")), PARCHMENT, 12))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 10, true))
		row.add_child(body)
		var side := _col(2)
		side.add_child(_text(_own_text(entry), MUTED, 10))
		side.add_child(_buy_button(entry))
		row.add_child(side)
		col.add_child(row)
		col.add_child(_rule())
	for col in columns:
		shelves.add_child(col as Control)
	content_box.add_child(shelves)
	content_box.add_child(_text("%s  ·  %s" % [str(shop_data.get("flavor", "")), note], MUTED, 11, true))
