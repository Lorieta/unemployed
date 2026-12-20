extends Node

## Persistent regional world smoke test runner.

var _failures := 0

func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok: ", message)
	else:
		_failures += 1
		print("FAIL: ", message)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var loot := preload("res://scenes/world/world_loot.gd")
	_check(RegionAtlas.REGION_ORDER.size() == 12, "twelve regions in atlas")
	for rid in RegionAtlas.REGION_ORDER:
		var info := RegionAtlas.profile(rid)
		_check(not info.is_empty() and str(info.get("name", "")) != "", "profile exists: %s" % rid)
		for route_id in RegionAtlas.routes(rid):
			_check(RegionAtlas.routes(str(route_id)).has(rid), "route symmetric: %s <-> %s" % [rid, str(route_id)])
		for mat_id in info.get("materials", []):
			_check(loot.MATERIALS.has(str(mat_id)), "material defined: %s" % str(mat_id))
		_check(not loot.gear_for_region(str(RegionAtlas.loot_region_id(rid))).is_empty(), "regional gear exists: %s" % rid)
		_check(info.get("dungeons", []).size() >= 2, "two dungeons in %s" % rid)
		_check(info.get("landmarks", []).size() >= 4, "landmarks in %s" % rid)
		_check(info.get("caches", []).size() >= 2, "caches in %s" % rid)
		_check(RegionProgression.BOSS_VARIANTS.has(str(info.get("boss", ""))), "boss variant valid: %s" % rid)
		_check(RegionProgression.BOSS_VARIANTS.has(str(info.get("elite", ""))), "elite variant valid: %s" % rid)
		var env_meta: Dictionary = info.get("environment", {})
		_check(not env_meta.is_empty() and str(env_meta.get("name", "")) != "" and str(env_meta.get("mechanic", "")) != "" and str(env_meta.get("summary", "")) != "", "environment identity present: %s" % rid)
	_check(loot.MATERIALS.has("drowned_amber"), "drowned_amber material present")

	await get_tree().create_timer(1.6).timeout
	var world := get_tree().get_first_node_in_group("regional_world")
	var hud := get_tree().get_first_node_in_group("hud")
	_check(world != null, "regional world loaded")
	_check(hud != null, "hud present")
	if world == null or hud == null:
		_finish()
		return
	_check(str(world.get("region_id")) == "hearthmere", "starts in hearthmere")
	var audio := get_tree().get_first_node_in_group("audio_director")
	_check(audio != null, "audio director present")
	if audio != null:
		_check(str(audio.get("region_id")) == "hearthmere", "audio director follows the loaded region")
		var music := audio.get("music") as ProceduralMusic
		var ambience := audio.get("ambience") as ProceduralAmbience
		_check(music != null and ambience != null, "procedural score and ambience built for the region")
		_check(music != null and not music.plan.is_empty() and absf(float(music.plan.get("bpm", 0.0)) - 84.0) < 0.01, "hearthmere score plan is active")
		_check(not bool(audio.get("live")), "audio playback is skipped on the headless driver")
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	_check(hero != null and hero.is_on_floor() and hero.global_position.y > -0.5, "hero stands on the town ground instead of falling through")
	var portals := get_tree().get_nodes_in_group("region_portal")
	_check(portals.size() == RegionAtlas.routes("hearthmere").size(), "hearthmere has one portal per route")
	_check(RegionProgression.is_unlocked("furrows"), "furrows unlocked at start")
	_check(not RegionProgression.is_unlocked("whisperwood"), "whisperwood locked at level 1")
	_check(not RegionProgression.can_travel("greyspire", "hearthmere"), "greyspire not directly reachable")
	_check(not RegionProgression.try_travel("greyspire", "hearthmere"), "locked/non-adjacent travel refused")

	# Contracts
	var contracts := RegionProgression.contracts_for("hearthmere")
	_check(contracts.size() == 3, "three daily contracts in hearthmere")
	var saved_contracts := RegionProgression.contracts_for("hearthmere")
	_check(saved_contracts.size() == 3 and str(saved_contracts[0].get("day", "")) == contracts[0].get("day", ""), "contracts are stable per day")
	_check(RegionProgression.accept_contract("hearthmere", 0), "accept first contract")
	var c0: Dictionary = RegionProgression.contracts_for("hearthmere")[0]
	var kind := str(c0.get("kind", ""))
	var target := str(c0.get("target", ""))
	if kind == "portal":
		target = "furrows"
	RegionProgression._advance_contract("hearthmere", kind, target, int(c0.get("required", 1)))
	c0 = RegionProgression.contracts_for("hearthmere")[0]
	_check(bool(c0.get("complete", false)), "contract completes on matching progress (%s)" % kind)
	var gold_before := int(hud.get("_gold"))
	_check(RegionProgression.claim_contract("hearthmere", 0), "claim completed contract")
	_check(int(hud.get("_gold")) > gold_before, "contract pays gold")
	_check(not RegionProgression.claim_contract("hearthmere", 0), "contract cannot be claimed twice")

	# Boss readiness
	_check(not RegionProgression.is_boss_ready("hearthmere"), "boss not ready at start")
	RegionProgression.record_exploration("hearthmere", "waystone")
	RegionProgression.record_elite("hearthmere", str(RegionAtlas.profile("hearthmere").get("elite", "")))
	for entry in RegionAtlas.profile("hearthmere").get("landmarks", []):
		RegionProgression.record_exploration("hearthmere", str(entry[0]))
	RegionProgression.record_dungeon_clear("hearthmere", "under_reach")
	_check(RegionProgression.is_boss_ready("hearthmere"), "boss ready after waystone+elite+landmarks+dungeon")
	_check(RegionProgression.cleared_dungeons("hearthmere").has("under_reach"), "dungeon clear recorded")

	# Dungeon descent
	var dm := get_tree().get_first_node_in_group("dungeon_manager")
	_check(dm != null, "dungeon manager present")
	if dm != null:
		dm.call("enter_dungeon", "hearthmere", "under_reach")
		await get_tree().create_timer(1.5).timeout
		_check(bool(dm.get("_dungeon_active")), "dungeon entered")
		_check(int(dm.get("depth")) == 1, "dungeon floor 1 built")
		_check(str(dm.get("_dungeon_id")) == "under_reach", "dungeon id recorded")
		dm.call("exit_dungeon")
		await get_tree().create_timer(0.8).timeout
		_check(not bool(dm.get("_dungeon_active")), "dungeon exited")

	# Travel to Furrows
	RegionProgression.try_travel("furrows", "hearthmere")
	await get_tree().create_timer(2.2).timeout
	world = get_tree().get_first_node_in_group("regional_world")
	hud = get_tree().get_first_node_in_group("hud")
	_check(world != null and str(world.get("region_id")) == "furrows", "travelled to furrows")
	_check(RegionProgression.current_region() == "furrows", "save current region is furrows")
	if world == null or hud == null:
		_finish()
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player != null:
		_check(player.global_position.length() > 20.0, "arrived near the return waygate")
		_check(player.global_position.y > -4.0, "arrival not under terrain")
		_check(player.is_on_floor() and player.global_position.y > -1.6, "hero lands on the furrows terrain after travel")

	# Regional forge
	hud.call("grant_realm_boon", "Test stipend", 600, 0.0, 0.0)
	RegionProgression.gather("furrows", "windmill_iron", 2)
	RegionProgression.gather("furrows", "apple_honey", 2)
	var before_mit := float(RegionProgression.equipped_gear_bonus().get("mitigation", 0.0))
	var hp_before := float(hud.get("_max_health"))
	_check(RegionProgression.craft_gear("furrows", "millwright_greaves"), "regional gear crafted at furrows forge")
	var after_bonus: Dictionary = RegionProgression.equipped_gear_bonus()
	_check(float(after_bonus.get("mitigation", 0.0)) > before_mit, "regional gear bonus registered")
	_check(absf(float(hud.get("_max_health")) - (hp_before + 24.0)) < 0.5, "regional gear applied to HUD health")
	_check(RegionProgression.material_count("windmill_iron") == 0, "forge consumed materials")

	# Furrows content
	var furrow_portals := get_tree().get_nodes_in_group("region_portal")
	_check(furrow_portals.size() == RegionAtlas.routes("furrows").size(), "furrows has one portal per route")
	var furrow_points := get_tree().get_nodes_in_group("regional_point")
	var dungeon_points := 0
	var gather_points := 0
	for p in furrow_points:
		if str(p.get("point_kind")) == "dungeon": dungeon_points += 1
		elif str(p.get("point_kind")) == "gather": gather_points += 1
	_check(dungeon_points == 2, "furrows exposes two dungeon entrances")
	_check(gather_points >= 10, "furrows exposes gather nodes")

	# Unlock logic with a stronger save
	SaveManager.save_progress({"level": 10, "world_progress": {"bosses": ["greyspire", "barrows", "skyhold"]}})
	_check(RegionProgression.is_unlocked("skyhold"), "skyhold unlocks with level 10 + two bosses")
	_check(RegionProgression.is_unlocked("crown"), "crown unlocks with barrows + skyhold bosses")
	_check(RegionProgression.travel_requirement("crown").is_empty(), "crown has no remaining requirement")

	# Ground-contact regression sweep: every region's town spawn and every
	# directed portal arrival must leave the hero standing on solid terrain.
	var grounded_spawns := 0
	var grounded_arrivals := 0
	var env_ok := 0
	var env_triggered := 0
	for rid in RegionAtlas.REGION_ORDER:
		SaveManager.save_progress({"realms": {"current": rid}, "world_progress": {"arrival": {"from": "", "to": ""}}})
		get_tree().change_scene_to_file("res://scenes/world/regional_map.tscn")
		await _physics_frames(28)
		if _hero_grounded(rid, "spawn"):
			grounded_spawns += 1
		if _env_check(rid, "spawn"):
			env_ok += 1
			await _physics_frames(12)
			if _env_triggered(rid):
				env_triggered += 1
	for rid in RegionAtlas.REGION_ORDER:
		for from_id in RegionAtlas.routes(rid):
			SaveManager.save_progress({"realms": {"current": rid}, "world_progress": {"arrival": {"from": str(from_id), "to": rid}}})
			get_tree().change_scene_to_file("res://scenes/world/regional_map.tscn")
			await _physics_frames(28)
			if _hero_grounded(rid, "arrival from %s" % str(from_id)):
				grounded_arrivals += 1
	_check(grounded_spawns == RegionAtlas.REGION_ORDER.size(), "hero stands on ground at all %d town spawns (%d ok)" % [RegionAtlas.REGION_ORDER.size(), grounded_spawns])
	var edge_count := 0
	for rid in RegionAtlas.REGION_ORDER:
		edge_count += RegionAtlas.routes(rid).size()
	_check(grounded_arrivals == edge_count, "hero lands on ground for all %d directed portal arrivals (%d ok)" % [edge_count, grounded_arrivals])
	_check(env_ok == RegionAtlas.REGION_ORDER.size(), "living environment built with sites and set-pieces in all %d realms (%d ok)" % [RegionAtlas.REGION_ORDER.size(), env_ok])
	_check(env_triggered == RegionAtlas.REGION_ORDER.size(), "primary environment mechanic triggers in all %d realms (%d ok)" % [RegionAtlas.REGION_ORDER.size(), env_triggered])
	_finish()

func _physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _env_check(region_id: String, label: String) -> bool:
	var env := get_tree().get_first_node_in_group("regional_world").get_node_or_null("RegionEnvironment")
	if env == null or not env.has_method("env_summary"):
		print("  env missing (%s %s)" % [region_id, label])
		return false
	var summary: Dictionary = env.call("env_summary")
	var features: Array = summary.get("features", [])
	if str(summary.get("id", "")) != region_id or str(summary.get("name", "")) == "" or str(summary.get("mechanic", "")) == "" or int(summary.get("sites", 0)) < 1 or features.is_empty():
		print("  env incomplete (%s): %s" % [region_id, str(summary)])
		return false
	var primary: Vector3 = env.call("primary_site_position")
	var zone: Dictionary = env.call("zone_info_at", primary)
	if str(zone.get("title", "")) == "":
		print("  env zone info missing (%s)" % region_id)
		return false
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null:
		print("  env trigger skipped (%s): missing hero" % region_id)
		return false
	hero.global_position = primary + Vector3(0.0, 0.35, 0.0)
	hero.velocity = Vector3.ZERO
	return true

func _env_triggered(region_id: String) -> bool:
	var world := get_tree().get_first_node_in_group("regional_world")
	var env := world.get_node_or_null("RegionEnvironment") if world != null else null
	if env == null:
		return false
	var triggers := int((env.call("env_summary") as Dictionary).get("triggers", 0))
	if triggers < 1:
		print("  env mechanic did not trigger (%s): %s" % [region_id, str(env.call("env_summary"))])
		return false
	return true

func _hero_grounded(region_id: String, label: String) -> bool:
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var world := get_tree().get_first_node_in_group("regional_world")
	if hero == null or world == null:
		print("  ungrounded (%s %s): missing hero/world" % [region_id, label])
		return false
	if str(world.get("region_id")) != region_id:
		print("  ungrounded (%s %s): wrong region %s" % [region_id, label, str(world.get("region_id"))])
		return false
	var pos := hero.global_position
	var ground := float(world.call("surface_height", pos.x, pos.z))
	if not hero.is_on_floor() or pos.y < -1.6 or absf(pos.y - ground) > 1.2:
		print("  ungrounded (%s %s): pos=%s ground=%.2f floor=%s" % [region_id, label, str(pos), ground, str(hero.is_on_floor())])
		return false
	return true

func _finish() -> void:
	SaveManager.clear_save()
	if _failures == 0:
		print("REGIONAL WORLD SMOKE OK — all checks passed")
		get_tree().quit(0)
	else:
		print("REGIONAL WORLD SMOKE FAILED — %d failures" % _failures)
		get_tree().quit(1)
