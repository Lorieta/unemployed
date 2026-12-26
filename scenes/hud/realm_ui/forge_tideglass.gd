extends RealmForgeUI

## Saltmere — Coral & Pearl Smithy: each piece hangs on its own tall diver's
## rack, with the pearl-price marked at the head and materials listed below.

func _configure() -> void:
	panel_size = Vector2(1000.0, 690.0)
	theme_id = "tide"

func _compose() -> void:
	var header := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	header.add_child(info)
	header.add_child(_gold_line())
	content_box.add_child(header)
	content_box.add_child(_rule())
	var racks := _row(12)
	for raw in gear_entries:
		var entry: Dictionary = raw
		var rack := _card(Color(0.028, 0.072, 0.09, 0.78), 0.48, 14)
		rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := _col(5)
		var slot := _text(str(entry.get("slot", "")).to_upper(), accent, 10)
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(slot)
		var title := _text(str(entry.get("name", "")), accent.lightened(0.35), 14)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(title)
		var desc := _text(str(entry.get("desc", "")), MUTED, 10, true)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(desc)
		col.add_child(_rule())
		col.add_child(_text(_gear_bonus_text(entry), PARCHMENT, 11, true))
		col.add_child(_rule())
		col.add_child(_text(_material_text(entry), PARCHMENT, 11, true))
		var btn := _craft_button(entry)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(btn)
		rack.add_child(col)
		racks.add_child(rack)
	if gear_entries.is_empty():
		racks.add_child(_text("No smith-patterns are recorded for this realm.", MUTED, 12))
	content_box.add_child(racks)
	content_box.add_child(_text("%s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
