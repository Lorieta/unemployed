extends RealmForgeUI

## Cloudrest — The Windward Smithy: three sky-blueprint panels pinned side by
## side, each with a header strip, stat block and weighted commission pin.

func _configure() -> void:
	panel_size = Vector2(1000.0, 690.0)
	theme_id = "aether"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	var board := _row(14)
	for raw in gear_entries:
		var entry: Dictionary = raw
		var blueprint := _card(Color(0.04, 0.062, 0.086, 0.82), 0.56, 8)
		blueprint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := _col(5)
		var strip := _card(Color(0.08, 0.12, 0.16, 0.9), 0.7, 4)
		var strip_label := _text(str(entry.get("name", "")).to_upper(), accent.lightened(0.32), 12)
		strip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		strip.add_child(strip_label)
		col.add_child(strip)
		var slot := _text("%s  ·  TIER %d  ·  %d GOLD" % [str(entry.get("slot", "")).to_upper(), int(entry.get("tier", 1)), int(entry.get("cost", 0))], MUTED, 10)
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(slot)
		col.add_child(_text(str(entry.get("desc", "")), PARCHMENT, 11, true))
		col.add_child(_rule())
		col.add_child(_text(_gear_bonus_text(entry), accent.lightened(0.2), 11, true))
		col.add_child(_rule())
		col.add_child(_text(_material_text(entry), PARCHMENT, 11, true))
		var btn := _craft_button(entry)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(btn)
		blueprint.add_child(col)
		board.add_child(blueprint)
	if gear_entries.is_empty():
		board.add_child(_text("The drafting table is clear.", MUTED, 12))
	content_box.add_child(board)
	content_box.add_child(_text("%s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
