extends RealmForgeUI

## Coldharbor — The Blueforge: three tall ice columns, each holding one piece
## frozen in a blue frame with the material tally beneath like frost marks.

func _configure() -> void:
	panel_size = Vector2(1000.0, 700.0)
	theme_id = "frost"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	var columns := _row(12)
	for raw in gear_entries:
		var entry: Dictionary = raw
		var col_card := _card(Color(0.042, 0.07, 0.094, 0.78), 0.5, 12)
		col_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := _col(5)
		col.add_child(_text(str(entry.get("slot", "")).to_upper(), accent, 10))
		col.add_child(_text(str(entry.get("name", "")), accent.lightened(0.35), 15))
		col.add_child(_text(str(entry.get("desc", "")), MUTED, 10, true))
		col.add_child(_rule())
		col.add_child(_text(_gear_bonus_text(entry), PARCHMENT, 11, true))
		col.add_child(_rule())
		col.add_child(_text("REQUIRES  %d GOLD" % int(entry.get("cost", 0)), accent.lightened(0.15), 11))
		col.add_child(_text(_material_text(entry), PARCHMENT, 11, true))
		col.add_child(_craft_button(entry))
		col_card.add_child(col)
		columns.add_child(col_card)
	if gear_entries.is_empty():
		columns.add_child(_text("The ice holds no patterns yet.", MUTED, 12))
	content_box.add_child(columns)
	content_box.add_child(_text("%s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
