extends RealmForgeUI

## Mosslight Hamlet — Rootbound Forge: each pattern is split into two living
## root-panels: the smith's shaping note on the left and the material nest on
## the right, joined by a green rule.

func _configure() -> void:
	panel_size = Vector2(960.0, 690.0)
	theme_id = "moss"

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
		var panel := _card(Color(0.024, 0.068, 0.046, 0.74), 0.42, 12)
		var split := _row(14)
		var left := _col(2)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_child(_text("%s  ·  %s" % [str(entry.get("name", "")), str(entry.get("slot", "")).to_upper()], accent.lightened(0.3), 14))
		left.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		left.add_child(_text(_gear_bonus_text(entry), PARCHMENT, 11))
		split.add_child(left)
		var divider := ColorRect.new()
		divider.color = Color(accent.r, accent.g, accent.b, 0.3)
		divider.custom_minimum_size = Vector2(1.0, 0.0)
		split.add_child(divider)
		var right := _col(4)
		right.custom_minimum_size = Vector2(260.0, 0.0)
		right.add_child(_text("MATERIAL NEST", accent, 10))
		right.add_child(_text(_material_text(entry), PARCHMENT, 11, true))
		right.add_child(_craft_button(entry))
		split.add_child(right)
		panel.add_child(split)
		content_box.add_child(panel)
	content_box.add_child(_text("Rootfire whispers: %s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
