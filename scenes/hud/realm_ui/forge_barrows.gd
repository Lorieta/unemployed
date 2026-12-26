extends RealmForgeUI

## Lantern's End — Cairn & Tomb Forge: each pattern is carved on its own broad
## tablet, numbered in Roman numerals and lit by cold blue flame accents.

func _configure() -> void:
	panel_size = Vector2(920.0, 720.0)
	theme_id = "barrow"

func _compose() -> void:
	var banner := _card(Color(0.034, 0.044, 0.058, 0.88), 0.55, 2)
	var banner_row := _row(12)
	var info := _col(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_keeper_line())
	banner_row.add_child(info)
	banner_row.add_child(_gold_line())
	banner.add_child(banner_row)
	content_box.add_child(banner)
	var roman := ["I", "II", "III", "IV", "V", "VI"]
	var index := 0
	for raw in gear_entries:
		var entry: Dictionary = raw
		var tablet := _card(Color(0.042, 0.054, 0.07, 0.82), 0.4, 2)
		var col := _col(3)
		var top := _row(10)
		var num := _text("TABLET %s" % str(roman[index % roman.size()]), accent, 10)
		num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(num)
		top.add_child(_text("%s  ·  %s" % [str(entry.get("name", "")), str(entry.get("slot", "")).to_upper()], PARCHMENT, 13))
		col.add_child(top)
		col.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		col.add_child(_text(_gear_bonus_text(entry), accent.lightened(0.2), 11))
		var foot := _row(10)
		var mats := _text(_material_text(entry), PARCHMENT, 11, true)
		mats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(mats)
		foot.add_child(_craft_button(entry))
		col.add_child(foot)
		tablet.add_child(col)
		content_box.add_child(tablet)
		index += 1
	content_box.add_child(_text("Carved note: %s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
