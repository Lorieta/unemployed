extends RealmForgeUI

## Ashen Rest — The Basalt Crucible: every pattern is a wide furnace slab with
## the piece at the left, glowing material checks in the middle and the pour
## button at the right.

func _configure() -> void:
	panel_size = Vector2(980.0, 700.0)
	theme_id = "cinder"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	for raw in gear_entries:
		var entry: Dictionary = raw
		var slab := _card(Color(0.1, 0.035, 0.022, 0.8), 0.62, 4)
		var row := _row(14)
		var body := _col(2)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text("%s  ·  %s  ·  %d GOLD" % [str(entry.get("name", "")), str(entry.get("slot", "")).to_upper(), int(entry.get("cost", 0))], accent.lightened(0.3), 14))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		body.add_child(_text(_gear_bonus_text(entry), PARCHMENT, 11))
		row.add_child(body)
		var mats := _col(3)
		mats.custom_minimum_size = Vector2(240.0, 0.0)
		mats.add_child(_text("CRUCIBLE CHARGE", accent, 10))
		mats.add_child(_text(_material_text(entry), PARCHMENT, 11, true))
		row.add_child(mats)
		row.add_child(_craft_button(entry))
		slab.add_child(row)
		content_box.add_child(slab)
	content_box.add_child(_text("Bram's note: %s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
