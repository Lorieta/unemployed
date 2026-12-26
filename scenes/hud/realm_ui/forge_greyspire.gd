extends RealmForgeUI

## Northwatch — Armory: a garrison armoury table. Columns list the piece, its
## standing bonus, the stores it draws on and a stamped order button.

func _configure() -> void:
	panel_size = Vector2(980.0, 690.0)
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
	var specs := [["PATTERN", 250.0], ["BONUS", 200.0], ["STORES", 200.0]]
	for spec in specs:
		var label := _text(str(spec[0]), accent.lightened(0.2), 10)
		label.custom_minimum_size = Vector2(float(spec[1]), 0.0)
		head.add_child(label)
	head.add_child(_text("ORDER", accent.lightened(0.2), 10))
	content_box.add_child(head)
	content_box.add_child(_rule())
	var stripe := 0
	for raw in gear_entries:
		var entry: Dictionary = raw
		var fill := Color(0.06, 0.07, 0.09, 0.74) if stripe % 2 == 0 else Color(0.042, 0.05, 0.068, 0.74)
		var card := _card(fill, 0.22, 3)
		var row := _row(10)
		var body := _col(1)
		body.custom_minimum_size = Vector2(250.0, 0.0)
		body.add_child(_text("%s  ·  %s" % [str(entry.get("name", "")), str(entry.get("slot", "")).to_upper()], PARCHMENT, 12))
		body.add_child(_text("Tier %d  ·  %d gold" % [int(entry.get("tier", 1)), int(entry.get("cost", 0))], MUTED, 10))
		row.add_child(body)
		var bonus := _text(_gear_bonus_text(entry), accent.lightened(0.18), 11, true)
		bonus.custom_minimum_size = Vector2(200.0, 0.0)
		row.add_child(bonus)
		var stores := _text(_material_text(entry), PARCHMENT, 11, true)
		stores.custom_minimum_size = Vector2(200.0, 0.0)
		row.add_child(stores)
		row.add_child(_craft_button(entry))
		card.add_child(row)
		content_box.add_child(card)
		stripe += 1
	content_box.add_child(_text("Garrison note: %s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
