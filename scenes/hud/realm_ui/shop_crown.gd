extends RealmShopUI

## The Last Vigil — Blackglass Vault: a stately vault ledger with a dark header
## slab, marked Roman numerals, outlined price plinths and violet highlights.

func _configure() -> void:
	panel_size = Vector2(940.0, 720.0)
	theme_id = "void"

func _compose() -> void:
	var slab := _card(Color(0.065, 0.035, 0.09, 0.9), 0.75, 2)
	var slab_col := _col(4)
	var head := _row(12)
	var title := _text("THE BLACKGLASS VAULT  ·  PRICE LEDGER", accent.lightened(0.3), 12)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_text("%d GOLD" % gold, accent.lightened(0.35), 15))
	slab_col.add_child(head)
	slab_col.add_child(_rule())
	slab_col.add_child(_keeper_line())
	slab_col.add_child(_text(_stock_summary(), MUTED, 10))
	slab.add_child(slab_col)
	content_box.add_child(slab)
	var index := 1
	for raw in shop_data.get("stock", []):
		var entry: Dictionary = raw
		var row := _row(12)
		var numeral := _text("%02d" % index, accent.darkened(0.05), 14)
		numeral.custom_minimum_size = Vector2(30.0, 0.0)
		row.add_child(numeral)
		var body := _col(1)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text(str(entry.get("name", "")), Color(0.94, 0.88, 1.0), 13))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 10, true))
		row.add_child(body)
		var plinth := _col(2)
		var price := _text("%d G" % int(entry.get("price", 0)), accent.lightened(0.35), 14)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		plinth.add_child(price)
		var own := _text(_own_text(entry), MUTED, 10)
		own.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		plinth.add_child(own)
		row.add_child(plinth)
		var btn := _buy_button(entry)
		btn.custom_minimum_size = Vector2(146.0, 40.0)
		row.add_child(btn)
		content_box.add_child(row)
		content_box.add_child(_rule())
		index += 1
	content_box.add_child(_text("%s  %s" % [str(shop_data.get("flavor", "")), note], MUTED, 11, true))
