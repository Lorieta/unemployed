extends RealmForgeUI

## Hearthmere — The Lamplight Forge: broad anvil-row commissions. Each piece is
## laid across the page with its smith's note and a single commission button.

func _configure() -> void:
	panel_size = Vector2(960.0, 700.0)
	theme_id = "lantern"

func _compose() -> void:
	var top := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	info.add_child(_text("%d commissions on the anvil  ·  %s" % [gear_entries.size(), str(forge_data.get("flavor", ""))], MUTED, 11, true))
	top.add_child(info)
	top.add_child(_gold_line())
	content_box.add_child(top)
	content_box.add_child(_rule())
	for raw in gear_entries:
		var entry: Dictionary = raw
		var card := _card(Color(0.09, 0.064, 0.038, 0.74), 0.38, 6)
		var row := _row(14)
		var body := _col(3)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text("%s   ·   %s" % [str(entry.get("name", "")), str(entry.get("slot", "")).to_upper()], accent.lightened(0.3), 14))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		body.add_child(_text(_gear_bonus_text(entry), PARCHMENT, 11))
		row.add_child(body)
		var craft := _col(4)
		craft.custom_minimum_size = Vector2(250.0, 0.0)
		craft.add_child(_text(_material_text(entry), MUTED, 11))
		craft.add_child(_craft_button(entry))
		row.add_child(craft)
		card.add_child(row)
		content_box.add_child(card)
	if not note.is_empty():
		content_box.add_child(_text(note, MUTED, 11, true))
