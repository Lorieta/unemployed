extends SceneTree

## Headless regression for the Hollow Crown relic system:
##   godot --headless -s res://scripts/dungeon/debug_gear.gd
## Starts a ranger run, resolves chest tokens into class relics, checks the
## player/HUD stat deltas, confirms a boss always leaves a hoard, and verifies
## that re-applying the save does not stack the same relic twice.

const WorldScene := preload("res://scenes/world/verdant_reach.tscn")
const GEAR := preload("res://scenes/player/gear_library.gd")

var _failures := 0
var _backup: PackedByteArray = []
var _had_save := false

func _initialize() -> void:
	_run()

func _run() -> void:
	_backup_save()
	var save := root.get_node_or_null("SaveManager")
	if save == null:
		_finish()
		return
	save.set("active_data", {
		"character_id": "ranger",
		"character_name": "Sylva",
		"level": 1,
		"xp": 0.0,
		"health": -1.0,
		"mana": -1.0,
		"gold": 100,
		"weapon": "bow",
		"offhand": "",
		"skills": {},
		"items": {},
		"gear": [],
		"quest_stage": 0,
		"dummies_hit": 0,
		"story_stage": 0,
		"beasts_culled": 0,
		"side_stage": 0,
		"wolves_culled": 0,
		"shrine_lit": false,
		"boss_defeated": false,
		"purchases": {"mira": {}, "bran": {}},
	})

	var world := WorldScene.instantiate()
	root.add_child(world)
	current_scene = world
	await _wait_frames(30)

	var hud := get_first_node_in_group("hud")
	var player := get_first_node_in_group("player")
	_check("HUD and hero present", hud != null and player != null)
	if hud == null or player == null:
		_finish()
		return

	# Keep the test from touching the real save file while still exercising the
	# same snapshot code paths.
	hud.set("_loading_run", true)
	_check("ranger starts without relics", (hud.get("_gear") as Array).is_empty())
	_check("class is locked to the ranger", str(hud.get("_character_id")) == "ranger")

	var power_before := float(player.call("weapon_power_bonus"))
	var ward_before := float(player.call("mitigation_bonus"))
	var health_before := float(hud.get("_max_health"))
	var mana_before := float(hud.get("_max_mana"))

	# A weapon token should resolve to the ranger's first missing weapon relic.
	hud.call("grant_dungeon_loot", [{"id": "gear_weapon", "amount": 1}], 0, "test cache")
	await _wait_frames(2)
	var gear_now: Array = hud.get("_gear")
	_check("weapon token binds one relic", gear_now.size() == 1)
	_check("weapon token picks the ranger relic", gear_now.has("crown_longbow"))
	_check(
		"relic power reaches the hero",
		is_equal_approx(float(player.call("weapon_power_bonus")), power_before + 17.0)
	)
	_check(
		"relic ward reaches the hero",
		is_equal_approx(float(player.call("mitigation_bonus")), ward_before + 0.005)
	)
	_check(
		"relic vigour raises max health",
		is_equal_approx(float(hud.get("_max_health")), health_before + 12.0)
	)
	_check(
		"relic focus raises max mana",
		is_equal_approx(float(hud.get("_max_mana")), mana_before + 6.0)
	)

	# Head and body tokens fill their own slots and the paper-doll mirrors them.
	hud.call("grant_dungeon_loot", [
		{"id": "gear_head", "amount": 1},
		{"id": "gear_body", "amount": 1},
	], 0, "test cache")
	await _wait_frames(2)
	gear_now = hud.get("_gear")
	_check("three relics are now owned", gear_now.size() == 3)
	_check("head relic bound", gear_now.has("crown_hood"))
	_check("body relic bound", gear_now.has("crown_scale"))
	var inventory = hud.get("_inventory")
	_check(
		"paper-doll receives the relics",
		inventory != null and (inventory.get("_gear_ids") as Array).size() == 3
	)

	# A boss kill must always grant the next missing relic plus a hoard.
	var gold_before := int(hud.get("_gold"))
	var boss := _boss_node("ashen_sovereign")
	_check("ashen sovereign is present", boss != null)
	if boss != null:
		hud.call("on_monster_killed", boss, "ashen_sovereign", true, 100.0, 50)
		await _wait_frames(2)
		gear_now = hud.get("_gear")
		_check("boss hoard grants a fourth relic", gear_now.size() == 4)
		_check("boss hoard follows the slot order", gear_now.has("crown_grips"))
		_check("boss hoard pays gold", int(hud.get("_gold")) > gold_before)
		_check(
			"boss hoard drops greater potions",
			int(inventory.call("get_item_count", "health_greater")) >= 2
		)

	# Filling the last slot means the next boss awards gold instead of an empty
	# relic slot.
	hud.call("grant_dungeon_loot", [{"id": "gear_feet", "amount": 1}], 0, "test cache")
	await _wait_frames(2)
	_check("all five relics owned", (hud.get("_gear") as Array).size() == 5)
	var gold_before_duplicate := int(hud.get("_gold"))
	if boss != null:
		hud.call("on_monster_killed", boss, "ashen_sovereign", true, 100.0, 50)
		await _wait_frames(2)
		_check(
			"complete relic set falls back to gold",
			int(hud.get("_gold")) > gold_before_duplicate
		)

	# Level-scaled relic tiers: a high-level hero is offered a stronger heirloom,
	# and owning both tiers must never stack the lower one underneath it.
	var high_id := str(GEAR.next_upgrade("ranger", [], "", 10))
	_check("level 10 offers a tiered relic", not high_id.is_empty() and high_id != "crown_longbow")
	var high_data: Dictionary = GEAR.item_by_id(high_id)
	_check(
		"tiered relic is stronger than the base",
		float(high_data.get("bonus", {}).get("power", 0.0)) > 17.0
	)
	_check("tiered relic is level-gated", int(high_data.get("level", 99)) <= 10)
	var stacked: Dictionary = GEAR.total_bonus(["crown_longbow", high_id])
	_check(
		"only the best tier counts in totals",
		is_equal_approx(float(stacked.get("power", 0.0)), float(high_data.get("bonus", {}).get("power", 0.0)))
	)

	# A level-10 token should replace the owned weapon tier instead of adding a
	# sixth relic in the same slot.
	var upgraded_id := str(GEAR.next_upgrade("ranger", hud.get("_gear"), "weapon", 10))
	hud.set("_level", 10)
	hud.call("grant_dungeon_loot", [{"id": "gear_weapon", "amount": 1}], 0, "tier cache")
	await _wait_frames(2)
	var after_upgrade: Array = hud.get("_gear")
	_check(
		"high level token replaces the weapon tier",
		not upgraded_id.is_empty() and after_upgrade.has(upgraded_id) and after_upgrade.size() == 5
	)
	_check("upgrade keeps one relic per slot", not after_upgrade.has("crown_longbow"))

	# The save snapshot carries the relics and final totals. Re-applying it must
	# be idempotent: the same five relics cannot stack their bonuses twice.
	hud.set("_loading_run", false)
	hud.call("_save_run")
	var active: Dictionary = save.get("active_data")
	_check("save records the relic list", (active.get("gear", []) as Array).size() == 5)
	_check("save records final max health", active.has("max_health"))
	_check("save records the standing power", active.has("weapon_power"))
	var power_saved := float(player.call("weapon_power_bonus"))
	var health_saved := float(hud.get("_max_health"))
	hud.set("_loading_run", true)
	hud.call("_apply_run_data")
	await _wait_frames(2)
	_check(
		"re-applying the save does not stack power",
		is_equal_approx(float(player.call("weapon_power_bonus")), power_saved)
	)
	_check(
		"re-applying the save does not stack health",
		is_equal_approx(float(hud.get("_max_health")), health_saved)
	)

	_finish()

func _boss_node(variant: String) -> Node:
	for boss in get_nodes_in_group("enemy_boss"):
		if is_instance_valid(boss) and str(boss.get("variant")) == variant:
			return boss
	return null

func _check(label: String, passes: bool) -> void:
	if passes:
		print("  ok    %s" % label)
		return
	_failures += 1
	printerr("  FAIL  %s" % label)

func _backup_save() -> void:
	_had_save = FileAccess.file_exists("user://savegame.json")
	if _had_save:
		_backup = FileAccess.get_file_as_bytes("user://savegame.json")

func _restore_save() -> void:
	if not _had_save:
		if FileAccess.file_exists("user://savegame.json"):
			DirAccess.remove_absolute("user://savegame.json")
		return
	var file := FileAccess.open("user://savegame.json", FileAccess.WRITE)
	if file != null:
		file.store_buffer(_backup)
		file.close()

func _finish() -> void:
	_restore_save()
	if _failures == 0:
		print("dungeon gear check: OK")
	else:
		printerr("dungeon gear check: %d FAILED" % _failures)
	quit(0 if _failures == 0 else 1)

func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame
