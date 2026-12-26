extends RealmForgeUI

## The Last Vigil — The Obsidian Forge: a dark codex of obsidian cards stacked
## down the page, each with a violet edge rule and the commission price set
## apart like a royal seal.

func _configure() -> void:
	panel_size = Vector2(960.0, 720.0)
	theme_id = "void"

func _compose() -> void:
	var slab := _card(Color(0.07, 0.036, 0.095, 0.9), 0.78, 2)
	var slab_col := _col(3)
	var head := _row(12)
	var title := _text("OBSIDIAN CODEX  ·  %d PATTERNS" % gear_entries.size(), accent.lightened(0.3), 11)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_text("%d GOLD" % gold, accent.lightened(0.35), 15))
	slab_col.add_child(head)
	slab_col.add_child(_keeper_line())
	slab.add_child(slab_col)
	content_box.add_child(slab)
	for raw in gear_entries:
		var entry: Dictionary = raw
		var card := _card(Color(0.052, 0.03, 0.075, 0.84), 0.5, 2)
		var row := _row(14)
		var edge := ColorRect.new()
		edge.color = accent
		edge.custom_minimum_size = Vector2(3.0, 0.0)
		row.add_child(edge)
		var body := _col(2)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_text("%s  ·  %s" % [str(entry.get("name", "")), str(entry.get("slot", "")).to_upper()], Color(0.95, 0.9, 1.0), 14))
		body.add_child(_text(str(entry.get("desc", "")), MUTED, 11, true))
		body.add_child(_text(_gear_bonus_text(entry), accent.lightened(0.22), 11))
		row.add_child(body)
		var seal := _col(3)
		seal.custom_minimum_size = Vector2(220.0, 0.0)
		seal.add_child(_text("%d GOLD" % int(entry.get("cost", 0)), accent.lightened(0.35), 14))
		seal.add_child(_text(_material_text(entry), PARCHMENT, 11, true))
		seal.add_child(_craft_button(entry))
		row.add_child(seal)
		card.add_child(row)
		content_box.add_child(card)
	content_box.add_child(_text("%s  %s" % [str(forge_data.get("flavor", "")), note], MUTED, 11, true))
