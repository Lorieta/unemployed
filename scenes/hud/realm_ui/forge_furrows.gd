extends RealmForgeUI

## Millcross — Millwright's Wheel Forge: two meshing columns of gear cards, each
## framed like a mill wheel spoke with materials hung beneath the piece.

func _configure() -> void:
	panel_size = Vector2(980.0, 700.0)
	theme_id = "harvest"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for raw in gear_entries:
		var entry: Dictionary = raw
		var card := _card(Color(0.095, 0.074, 0.032, 0.76), 0.46, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := _col(4)
		col.add_child(_text(str(entry.get("name", "")), accent.lightened(0.32), 15))
		col.add_child(_text("%s  ·  TIER %d" % [str(entry.get("slot", "")).to_upper(), int(entry.get("tier", 1))], MUTED, 10))
		col.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		col.add_child(_text(_gear_bonus_text(entry), PARCHMENT, 11))
		col.add_child(_rule())
		col.add_child(_text(_material_text(entry), PARCHMENT, 11))
		var foot := _row(8)
		foot.add_child(_text("%d GOLD" % int(entry.get("cost", 0)), accent, 12))
		foot.add_child(_spacer())
		foot.add_child(_craft_button(entry))
		col.add_child(foot)
		card.add_child(col)
		grid.add_child(card)
	content_box.add_child(grid)
	content_box.add_child(_text("%s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
