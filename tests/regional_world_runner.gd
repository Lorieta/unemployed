extends Node

## Persistent regional world smoke test runner for the ten-realm structure
## (ten realms x four sub-locations each). Covers per-realm kingdoms and their
## wandering townsfolk, the Sigil Sanctuaries (maze, colossal guardian, soul and
## Sigil claim), Sigil/level gating, realm questlines, shops and forges with
## their dedicated UIs, EXP rules, summon/mirror bounds and a grounding sweep
## over every realm arrival.

class FakeSummon:
	extends Node
	var summoned := true
	var display_name := "Mirror Echo"

class FakeMonster:
	extends Node
	var summoned := false
	var display_name := "Field Bear"

var _failures := 0

func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok: ", message)
	else:
		_failures += 1
		print("FAIL: ", message)

func _note(problems: Array, condition: bool, message: String) -> void:
	if not condition:
		problems.append(message)

func _report(problems: Array, ok_message: String) -> void:
	if problems.is_empty():
		_check(true, ok_message)
		return
	var shown: PackedStringArray = []
	for raw in problems.slice(0, 6):
		shown.append(str(raw))
	_check(false, "%s -- %d problem(s): %s" % [ok_message, problems.size(), "  |  ".join(shown)])

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# Let the bootstrapper's own deferred scene change flush first.
	await get_tree().process_frame
	await get_tree().process_frame
	_static_checks()
	_gating_checks()
	await _quest_exp_checks()
	await _city_sweep()
	await _sanctuary_sweep()
	await _grounding_sweep()
	_finish()

# ---------------------------------------------------------------------------
# Static data checks
# ---------------------------------------------------------------------------

func _static_checks() -> void:
	_check(RegionAtlas.REGION_ORDER.size() == 10, "ten realms in atlas")
	_check(RegionAtlas.SUBLOCATIONS.size() == 4, "four sub-locations per realm")
	_check(RegionAtlas.REALM_BANDS.size() == 10, "ten realm level bands")
	_check(RegionAtlas.COLOSSALS.size() == 10, "ten realm colossal guardian definitions")
	_check(RealmCity.BLUEPRINTS.size() == 10, "ten kingdom blueprints")
	_check(RealmLore.REALMS.size() == 10, "ten realm lore profiles")
	_check(RealmServices.SHOPS.size() == 10, "ten realm shop definitions")
	_check(RealmServices.FORGES.size() == 10, "ten realm forge definitions")
	_static_atlas_checks()
	_static_city_checks()
	_static_shop_checks()
	_static_lore_checks()

func _static_atlas_checks() -> void:
	var loot := preload("res://scenes/world/world_loot.gd")
	var problems: Array = []
	for i in RegionAtlas.REGION_ORDER.size():
		var rid := str(RegionAtlas.REGION_ORDER[i])
		var info := RegionAtlas.profile(rid)
		_note(problems, not info.is_empty() and str(info.get("name", "")) != "", "%s: missing profile" % rid)
		_note(problems, RegionAtlas.realm_band(rid) == Vector2i(i * 10, i * 10 + 10), "%s: wrong level band %s" % [rid, str(RegionAtlas.realm_band(rid))])
		for raw_route in RegionAtlas.routes(rid):
			var route_id := str(raw_route)
			_note(problems, RegionAtlas.routes(route_id).has(rid), "route %s -> %s not symmetric" % [rid, route_id])
		for raw_mat in info.get("materials", []):
			_note(problems, loot.MATERIALS.has(str(raw_mat)), "%s: material %s undefined" % [rid, str(raw_mat)])
		_note(problems, not loot.gear_for_region(str(RegionAtlas.loot_region_id(rid))).is_empty(), "%s: no regional gear" % rid)
		_note(problems, (info.get("dungeons", []) as Array).size() >= 2, "%s: fewer than two dungeons" % rid)
		_note(problems, (info.get("landmarks", []) as Array).size() >= 4, "%s: fewer than four landmarks" % rid)
		_note(problems, (info.get("caches", []) as Array).size() >= 2, "%s: fewer than two caches" % rid)
		_note(problems, (info.get("monsters", []) as Array).size() >= 3, "%s: fewer than three monsters" % rid)
		for raw_mon in info.get("monsters", []):
			var mon_def := Bestiary.def(str(raw_mon))
			_note(problems, not mon_def.is_empty() and str(mon_def.get("region", "")) == rid, "%s: monster %s missing or owned by %s" % [rid, str(raw_mon), str(mon_def.get("region", ""))])
		var boss_v := str(info.get("boss", ""))
		var elite_v := str(info.get("elite", ""))
		var col_v := str(info.get("colossal", ""))
		_note(problems, RegionProgression.BOSS_VARIANTS.has(boss_v), "%s: boss variant invalid (%s)" % [rid, boss_v])
		_note(problems, RegionProgression.BOSS_VARIANTS.has(elite_v), "%s: elite variant invalid (%s)" % [rid, elite_v])
		_note(problems, RegionProgression.BOSS_VARIANTS.has(col_v), "%s: colossal variant invalid (%s)" % [rid, col_v])
		_note(problems, boss_v != elite_v and boss_v != col_v and elite_v != col_v, "%s: boss/elite/colossal variants collide" % rid)
		var col_def: Dictionary = RegionAtlas.COLOSSALS.get(rid, {})
		_note(problems, str(col_def.get("variant", "")) == col_v and str(col_def.get("name", "")) == str(info.get("colossal_name", "")) and str(col_def.get("style", "")) == str(info.get("colossal_style", "")), "%s: profile colossal fields out of sync" % rid)
		var bdef := Bestiary.def(col_v)
		_note(problems, str(bdef.get("name", "")) == str(info.get("colossal_name", "")), "%s: bestiary colossal name mismatch" % rid)
		_note(problems, str(bdef.get("region", "")) == rid, "%s: bestiary colossal region mismatch" % rid)
		_note(problems, str(bdef.get("tier", "")) == "boss", "%s: bestiary colossal is not a boss" % rid)
		_note(problems, str(bdef.get("archetype", "")) == "colossus", "%s: bestiary colossal is not a colossus" % rid)
		_note(problems, bool(bdef.get("colossal", false)), "%s: bestiary colossal flag missing" % rid)
		_note(problems, not Bestiary.def(boss_v).is_empty(), "%s: bestiary boss missing" % rid)
		_note(problems, not Bestiary.def(elite_v).is_empty(), "%s: bestiary elite missing" % rid)
		var env_meta: Dictionary = info.get("environment", {})
		_note(problems, str(env_meta.get("name", "")) != "" and str(env_meta.get("mechanic", "")) != "" and str(env_meta.get("summary", "")) != "", "%s: environment identity incomplete" % rid)
		for raw_sub in RegionAtlas.SUBLOCATIONS:
			var sub_id := str(raw_sub)
			for raw_target in RegionAtlas.sub_routes(sub_id):
				var tgt := str(raw_target)
				_note(problems, RegionAtlas.sub_routes(tgt).has(sub_id), "sub route %s <-> %s not symmetric" % [sub_id, tgt])
		var sub_names := {}
		for raw_sub in RegionAtlas.SUBLOCATIONS:
			var sp := RegionAtlas.sub_profile(rid, str(raw_sub))
			var sp_env: Dictionary = sp.get("environment", {})
			sub_names["%s|%s" % [str(sp_env.get("name", "")), str(sp.get("subtitle", ""))]] = true
		_note(problems, sub_names.size() == 4, "%s: four sub-location identities are not distinct" % rid)
	_report(problems, "atlas profiles, routes, materials, gear, bestiary, colossals and sub-locations valid for all ten realms")
	_check(loot.MATERIALS.has("drowned_amber"), "drowned_amber material present")

func _static_city_checks() -> void:
	var problems: Array = []
	var uniq_kingdom := {}
	var uniq_seat_name := {}
	var uniq_seat_kind := {}
	var uniq_centerpiece := {}
	var uniq_gate := {}
	for raw_rid in RegionAtlas.REGION_ORDER:
		var rid := str(raw_rid)
		var bp: Dictionary = RealmCity.BLUEPRINTS.get(rid, {})
		if bp.is_empty():
			problems.append("%s: no kingdom blueprint" % rid)
			continue
		var kingdom := str(bp.get("kingdom", ""))
		var seat_name := str(bp.get("seat_name", ""))
		var seat_kind := str(bp.get("seat_kind", ""))
		var centerpiece := str(bp.get("centerpiece", ""))
		var gate_name := str(bp.get("gate_name", ""))
		if kingdom == "" or seat_name == "" or seat_kind == "" or centerpiece == "" or gate_name == "":
			problems.append("%s: blueprint identity fields incomplete" % rid)
		var districts: Array = bp.get("districts", [])
		if districts.size() != 4:
			problems.append("%s: blueprint needs four districts" % rid)
		var dset := {}
		for d in districts:
			dset[str(d)] = true
		if dset.size() != 4:
			problems.append("%s: blueprint districts are not distinct" % rid)
		uniq_kingdom[kingdom] = true
		uniq_seat_name[seat_name] = true
		uniq_seat_kind[seat_kind] = true
		uniq_centerpiece[centerpiece] = true
		uniq_gate[gate_name] = true
	_report(problems, "ten kingdom blueprints carry kingdom, seat, seat kind, centerpiece, gate and four distinct districts")
	_check(uniq_kingdom.size() == 10 and uniq_seat_name.size() == 10 and uniq_seat_kind.size() == 10 and uniq_centerpiece.size() == 10 and uniq_gate.size() == 10, "kingdom identity fields are unique across all ten realms")

	problems = []
	var anchors: Array = RealmCity.anchor_list()
	_note(problems, anchors.size() == RealmCity.ANCHORS.size() + RealmCity.VILLAGER_SPOTS.size(), "anchor list size %d != %d" % [anchors.size(), RealmCity.ANCHORS.size() + RealmCity.VILLAGER_SPOTS.size()])
	for a in anchors.size():
		var pa_raw: Vector2 = anchors[a]
		for b in range(a + 1, anchors.size()):
			var pb_raw: Vector2 = anchors[b]
			if pa_raw.distance_to(pb_raw) < 1.5:
				problems.append("anchors %s and %s only %.2f apart" % [str(pa_raw), str(pb_raw), pa_raw.distance_to(pb_raw)])
	_report(problems, "all %d city anchors and villager spots are at least 1.5m apart" % anchors.size())

func _static_shop_checks() -> void:
	var problems: Array = []
	var shop_titles := {}
	var shop_keepers := {}
	var shop_themes := {}
	var forge_titles := {}
	var forge_keepers := {}
	var forge_themes := {}
	var shop_paths := {}
	var forge_paths := {}
	for raw_rid in RegionAtlas.REGION_ORDER:
		var rid := str(raw_rid)
		var data: Dictionary = RealmServices.shop_for(rid)
		for key in ["id", "title", "subtitle", "keeper", "theme", "layout", "description", "flavor"]:
			if str(data.get(key, "")) == "":
				problems.append("%s: shop %s empty" % [rid, key])
		_note(problems, str(data.get("id", "")) == rid, "%s: shop id mismatch" % rid)
		_note(problems, str(data.get("keeper", "")) == RealmLore.role_name(rid, "merchant"), "%s: shop keeper is not the realm merchant" % rid)
		shop_titles[str(data.get("title", ""))] = true
		shop_keepers[str(data.get("keeper", ""))] = true
		shop_themes[str(data.get("theme", ""))] = true
		var stock: Array = data.get("stock", [])
		if stock.is_empty():
			problems.append("%s: shop has no stock" % rid)
		var has_health := false
		var scale := float(RealmServices.shop_meta(rid).get("price_scale", 1.0))
		for raw_item in stock:
			var item: Dictionary = raw_item
			var item_id := str(item.get("id", ""))
			var def: Dictionary = RealmServices.ITEMS.get(item_id, {})
			if def.is_empty():
				problems.append("%s: shop item %s undefined" % [rid, item_id])
				continue
			if item_id == "health":
				has_health = true
			var expect_price := maxi(1, roundi(float(def.get("base", 10)) * scale))
			if int(item.get("price", 0)) != expect_price or expect_price <= 0:
				problems.append("%s: %s price %d != %d" % [rid, item_id, int(item.get("price", 0)), expect_price])
			if int(item.get("max", 0)) <= 0:
				problems.append("%s: %s has no purchase cap" % [rid, item_id])
			if str(item.get("name", "")) == "" or str(item.get("desc", "")) == "":
				problems.append("%s: %s name or description empty" % [rid, item_id])
		if not has_health:
			problems.append("%s: shop does not stock health" % rid)
		var spath := RealmUIFactory.shop_script_id(rid)
		_note(problems, spath.ends_with("shop_%s.gd" % rid) and ResourceLoader.exists(spath), "%s: shop UI script missing (%s)" % [rid, spath])
		shop_paths[spath] = true

		var fdata: Dictionary = RealmServices.forge_for(rid)
		for key in ["id", "title", "subtitle", "keeper", "theme", "layout", "description", "flavor"]:
			if str(fdata.get(key, "")) == "":
				problems.append("%s: forge %s empty" % [rid, key])
		_note(problems, str(fdata.get("id", "")) == rid, "%s: forge id mismatch" % rid)
		_note(problems, str(fdata.get("keeper", "")) == RealmLore.role_name(rid, "smith"), "%s: forge keeper is not the realm smith" % rid)
		forge_titles[str(fdata.get("title", ""))] = true
		forge_keepers[str(fdata.get("keeper", ""))] = true
		forge_themes[str(fdata.get("theme", ""))] = true
		var fpath := RealmUIFactory.forge_script_id(rid)
		_note(problems, fpath.ends_with("forge_%s.gd" % rid) and ResourceLoader.exists(fpath), "%s: forge UI script missing (%s)" % [rid, fpath])
		forge_paths[fpath] = true
	_report(problems, "ten realm shops and forges carry complete, valid stock/pricing/theme metadata and dedicated UI scripts")
	_check(shop_titles.size() == 10 and shop_keepers.size() == 10 and shop_themes.size() == 10, "shop titles, keepers and themes are unique across the ten realms")
	_check(forge_titles.size() == 10 and forge_keepers.size() == 10 and forge_themes.size() == 10, "forge titles, keepers and themes are unique across the ten realms")
	_check(shop_paths.size() == 10 and forge_paths.size() == 10, "every realm binds a distinct shop and a distinct forge UI script")

func _static_lore_checks() -> void:
	var problems: Array = []
	var all_titles := {}
	var all_chapters := {}
	for raw_rid in RegionAtlas.REGION_ORDER:
		var rid := str(raw_rid)
		var lore := RealmLore.realm(rid)
		_note(problems, RealmLore.epithet(rid) != "" and RealmLore.lore(rid) != "", "%s: epithet or lore empty" % rid)
		var roles: Dictionary = lore.get("roles", {})
		var role_names := {}
		for role in ["guildmaster", "quartermaster", "merchant", "smith", "healer", "guide", "innkeeper"]:
			var rname := str(roles.get(role, ""))
			if rname == "":
				problems.append("%s: role %s has no name" % [rid, role])
			role_names[rname] = true
		_note(problems, role_names.size() == 7, "%s: role names are not all distinct" % rid)
		_note(problems, RealmLore.villagers(rid).size() == 3, "%s: expected three villagers" % rid)
		for track in ["main", "side"]:
			var q := RealmLore.quest(rid, track)
			for key in ["title", "chapter", "summary", "offer", "active", "ready", "done"]:
				if str(q.get(key, "")) == "":
					problems.append("%s %s quest: %s empty" % [rid, track, key])
			if track == "main":
				var steps: Array = q.get("steps", [])
				if steps.size() < 5:
					problems.append("%s: main quest needs five steps" % rid)
				for s in steps:
					if str(s) == "":
						problems.append("%s: empty main quest step" % rid)
			if int(lore.get("reward_%s_gold" % track, 0)) <= 0:
				problems.append("%s: %s gold reward missing" % [rid, track])
			if float(lore.get("reward_%s_xp" % track, 0.0)) <= 0.0:
				problems.append("%s: %s XP reward missing" % [rid, track])
			all_titles["%s|%s" % [rid, str(q.get("title", ""))]] = true
			all_chapters[str(q.get("chapter", ""))] = true
	_report(problems, "ten realms carry distinct roles, villagers and complete main/side questlines with gold and XP rewards")
	_check(all_titles.size() == 20, "all twenty realm quest titles (main + side) are distinct")
	_check(all_chapters.size() == 20, "all twenty realm quest chapters are distinct")
	problems = []
	for raw_rid in RegionAtlas.REGION_ORDER:
		var rid := str(raw_rid)
		_note(problems, InventoryPanel.ITEM_DEFINITIONS.has("sigil_%s" % rid), "%s: sigil_%s missing from inventory definitions" % [rid, rid])
	_report(problems, "every realm Sigil has an inventory item definition")

# ---------------------------------------------------------------------------
# Sigil + level gating (save-state checks only; no travel is performed)
# ---------------------------------------------------------------------------

func _gating_checks() -> void:
	var order: Array = RegionAtlas.REGION_ORDER
	_fresh_run(1, [])
	_check(RegionProgression.is_unlocked("hearthmere"), "hearthmere is open at level 1 with no Sigils")
	_check(RegionProgression.travel_requirement("hearthmere").is_empty(), "hearthmere has no travel requirement")
	var locked_at_start := 0
	for i in range(1, order.size()):
		var rid := str(order[i])
		if not RegionProgression.is_unlocked(rid) and not RegionProgression.travel_requirement(rid).is_empty() and not RegionProgression.try_travel(rid, "hearthmere", "city"):
			locked_at_start += 1
	_check(locked_at_start == 9, "all nine later realms are locked at level 1 with no Sigils and refuse travel (%d / 9)" % locked_at_start)
	_fresh_run(100, [])
	var still_locked := 0
	for i in range(1, order.size()):
		if not RegionProgression.is_unlocked(str(order[i])):
			still_locked += 1
	_check(still_locked == 9, "level 100 alone unlocks nothing without the previous realm's Sigil (%d / 9 locked)" % still_locked)

	var band_low := 0
	var band_ok := 0
	var next_sealed := 0
	var next_requires_sigil := 0
	for i in range(1, order.size()):
		var rid := str(order[i])
		var band := RegionAtlas.realm_band(rid)
		var sigils: Array = order.slice(0, i)
		_fresh_run(band.x - 1, sigils)
		if not RegionProgression.is_unlocked(rid):
			band_low += 1
		_fresh_run(band.x, sigils)
		if RegionProgression.is_unlocked(rid) and RegionProgression.travel_requirement(rid).is_empty():
			band_ok += 1
		if i + 1 < order.size():
			var nxt := str(order[i + 1])
			var nband := RegionAtlas.realm_band(nxt)
			_fresh_run(nband.x, sigils)
			if not RegionProgression.is_unlocked(nxt):
				next_sealed += 1
			if RegionProgression.travel_requirement(nxt).contains("Sigil"):
				next_requires_sigil += 1
	_check(band_low == 9, "each later realm stays locked one level below its band even with all prior Sigils (%d / 9)" % band_low)
	_check(band_ok == 9, "each later realm opens at its band's first level with all prior Sigils (%d / 9)" % band_ok)
	_check(next_sealed == 8 and next_requires_sigil == 8, "the following realm stays sealed by the missing realm Sigil at band level (%d sealed, %d name the Sigil)" % [next_sealed, next_requires_sigil])
	_fresh_run(90, order.slice(0, 9))
	_check(RegionProgression.is_unlocked("crown") and RegionProgression.travel_requirement("crown").is_empty(), "crown opens at level 90 with the first nine Sigils")
	_fresh_run(1, ["hearthmere", "furrows"])
	_check(not RegionProgression.is_unlocked("furrows") and not RegionProgression.is_unlocked("tideglass"), "Sigils without the required level never open a realm")

# ---------------------------------------------------------------------------
# Fresh Hearthmere city: quest box, realm dialogue, questlines and EXP rules
# ---------------------------------------------------------------------------

func _quest_exp_checks() -> void:
	var world := await _load_world(1, [], "hearthmere", "city", {}, 0, 30)
	var hud := get_tree().get_first_node_in_group("hud")
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	_check(world != null and hud != null and hero != null, "fresh Hearthmere city loads with world, HUD and hero")
	if world == null or hud == null or hero == null:
		return
	_check(str(world.get("region_id")) == "hearthmere" and str(world.get("sub_location")) == "city", "fresh run opens in Hearthmere's Main City")
	_check(_hero_grounded("hearthmere", "fresh city spawn"), "hero stands on the ground at the Hearthmere spawn")
	_check(Vector2(hero.global_position.x, hero.global_position.z).distance_to(Vector2(0.0, 14.5)) < 1.5, "hero spawns at the Hearthmere plaza gate (0, 14.5)")
	var audio := get_tree().get_first_node_in_group("audio_director")
	_check(audio != null and str(audio.get("region_id")) == "hearthmere", "audio director follows the Hearthmere region")
	if audio != null:
		var music := audio.get("music") as ProceduralMusic
		_check(music != null and not music.plan.is_empty() and absf(float(music.plan.get("bpm", 0.0)) - 84.0) < 0.01, "Hearthmere procedural score plan is active")
		_check(not bool(audio.get("live")), "audio playback is skipped on the headless driver")
	var portals := get_tree().get_nodes_in_group("region_portal")
	_check(portals.size() == RegionAtlas.routes("hearthmere").size() + RegionAtlas.sub_routes("city").size(), "city has realm waygates plus its sub-location gate")
	_check(RegionProgression.is_unlocked("hearthmere"), "hearthmere unlocked at start")
	_check(not RegionProgression.is_unlocked("furrows") and not RegionProgression.is_unlocked("tideglass"), "later realms are locked at start")
	_check(not RegionProgression.can_travel("tideglass", "hearthmere", "city") and not RegionProgression.try_travel("tideglass", "hearthmere", "city"), "non-adjacent or locked travel is refused")

	var hub := world.get_node_or_null("Kingdom_Hearthmere")
	var profile := RegionAtlas.profile("hearthmere")
	var main_title := str(RealmLore.quest("hearthmere", "main").get("title", ""))
	var side_title := str(RealmLore.quest("hearthmere", "side").get("title", ""))
	var gm_name := RealmLore.role_name("hearthmere", "guildmaster")
	var qm_name := RealmLore.role_name("hearthmere", "quartermaster")
	var dialogue := hud.get("_dialogue") as DialoguePanel
	_check(hub != null, "Hearthmere kingdom hub is built")
	if hub == null:
		return

	# --- quest box layout: main + side sections, progress and EXP rewards
	var qtag := hud.get("_quest_tag") as Label
	var qtitle := hud.get("_quest_title") as Label
	var qchapter := hud.get("_quest_chapter") as Label
	var reward_label := hud.get("_reward_label") as Label
	var side_tag := hud.get("_side_tag") as Label
	var side_reward := hud.get("_side_reward") as Label
	var qbar := hud.get("_quest_progress") as StatBar
	_check(qtag != null and qtag.text.contains("MAIN QUEST") and qtag.text.contains(main_title.to_upper()), "quest box labels the realm main questline")
	_check(qtitle != null and qtitle.text == main_title.to_upper(), "quest box titles the main quest")
	_check(qchapter != null and qchapter.text.contains("REALM 1 OF 10") and qchapter.text.contains("LV 0") and qchapter.text.contains("SIGILS 0 / 10"), "quest box shows realm index, level band and Sigil count")
	_check(reward_label != null and reward_label.text.contains("REWARD") and reward_label.text.contains("GOLD") and reward_label.text.contains("XP"), "main quest box shows gold and EXP reward")
	_check(side_tag != null and side_tag.text.contains("SIDE QUEST") and side_tag.text.contains(side_title.to_upper()), "side quest box is separate and labelled")
	_check(side_reward != null and side_reward.text.contains("REWARD") and side_reward.text.contains("GOLD") and side_reward.text.contains("XP"), "side quest box shows its own gold and EXP reward")
	_check(qbar != null and absf(qbar.max_value - 5.0) < 0.01 and absf(qbar.value) < 0.01, "quest box progress bar tracks the five main rites")
	if dialogue == null or qbar == null or reward_label == null or side_reward == null:
		return

	hud.call("_refresh_quest_markers")
	_check(_npc_marker(hub, "Npc_guildmaster") == "!" and _npc_marker(hub, "Npc_quartermaster") == "!", "both quest givers show the offer marker at start")
	_check(_npc_marker(hub, "Npc_merchant") == "$" and _npc_marker(hub, "Npc_smith") == "$", "merchant and smith show their service markers")

	# --- main questline through the guildmaster
	var gm := hub.get_node_or_null("Npc_guildmaster") as StaticBody3D
	var qm := hub.get_node_or_null("Npc_quartermaster") as StaticBody3D
	if gm == null or qm == null:
		_check(false, "Hearthmere quest givers exist in the kingdom hub")
		return
	gm.call("interact", hero)
	_check(dialogue.visible and dialogue.subtitle == gm_name.to_upper(), "guildmaster dialogue opens with the realm guildmaster as speaker")
	hud.call("_on_dialogue_choice", "realm_accept:main:hearthmere")
	var view := RegionProgression.realm_quest_view("hearthmere", "main")
	_check(bool(view.get("accepted", false)) and str(view.get("status", "")) == "active", "main realm quest accepted through the guildmaster dialogue")
	_check(int(view.get("max", 0)) == 5, "main realm quest has five rites")
	_check(not RegionProgression.accept_realm_quest("hearthmere", "main"), "a realm quest cannot be accepted twice")
	hud.call("_on_dialogue_choice", "close")
	await _physics_frames(12)
	_check(not dialogue.visible, "dialogue panel hides after choosing close")

	RegionProgression.record_exploration("hearthmere", "waystone")
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(int(view.get("progress", 0)) == 1 and int(qbar.value) == 1 and not bool(view.get("complete", false)), "waystone rite advances realm quest progress to 1 / 5")
	for li in 3:
		RegionProgression.record_exploration("hearthmere", str((profile.get("landmarks", []) as Array)[li][0]))
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(int(view.get("progress", 0)) == 2 and int(qbar.value) == 2 and not bool(view.get("complete", false)), "three landmarks advance realm quest progress to 2 / 5")
	# A fourth landmark must not over-count the three-landmark rite.
	RegionProgression.record_exploration("hearthmere", str((profile.get("landmarks", []) as Array)[3][0]))
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(int(view.get("progress", 0)) == 2, "extra landmarks do not skip ahead in the realm quest")
	RegionProgression.record_dungeon_clear("hearthmere", str((profile.get("dungeons", []) as Array)[0].get("id", "")))
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(int(view.get("progress", 0)) == 3 and not bool(view.get("complete", false)), "main dungeon clear advances realm quest progress to 3 / 5")
	RegionProgression.record_elite("hearthmere", str(profile.get("elite", "")))
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(int(view.get("progress", 0)) == 4 and not bool(view.get("complete", false)), "regional elite advances realm quest progress to 4 / 5")

	# Only the Sigil Sanctuary's colossal guardian completes the last rite.
	RegionProgression.record_kill("hearthmere", str(profile.get("boss", "")), true)
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(int(view.get("progress", 0)) == 4 and not bool(view.get("complete", false)) and not RegionProgression.defeated_bosses().has("hearthmere"), "the old dungeon/regional boss does not complete the guardian rite")
	_check(not RegionProgression.claim_realm_quest("hearthmere", "main"), "an incomplete main quest cannot be claimed")

	RegionProgression.record_kill("hearthmere", str(profile.get("colossal", "")), true)
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(bool(view.get("complete", false)) and str(view.get("status", "")) == "ready" and int(qbar.value) == 5, "slaying the realm's colossal guardian completes the main quest at 5 / 5")
	var toast := (hud.get("_toast") as Label).text
	_check(toast == "Quest complete: %s.  Return to %s." % [main_title, gm_name], "finishing the main quest announces the return to the guildmaster")
	_check(_npc_marker(hub, "Npc_guildmaster") == "?", "guildmaster shows the ready marker once the main quest is complete")
	_check(reward_label.text.contains("REWARD READY"), "main quest box shows the reward is ready")

	var gold_before := int(hud.get("_gold"))
	var xp_before := float(hud.get("_xp"))
	var level_before := int(hud.get("_level"))
	gm.call("interact", hero)
	hud.call("_on_dialogue_choice", "realm_claim:main:hearthmere")
	view = RegionProgression.realm_quest_view("hearthmere", "main")
	_check(str(view.get("status", "")) == "done" and bool(view.get("claimed", false)), "main realm quest claimed through the guildmaster")
	_check(int(hud.get("_gold")) == gold_before + int(view.get("reward_gold", 0)), "claiming the main quest pays its gold reward (%d G)" % int(view.get("reward_gold", 0)))
	_check(float(hud.get("_xp")) > xp_before or int(hud.get("_level")) > level_before, "claiming the main quest grants its EXP reward")
	_check(not RegionProgression.claim_realm_quest("hearthmere", "main"), "a claimed realm quest cannot be claimed again")
	_check(reward_label.text.contains("COMPLETE"), "main quest box shows the completed state after claiming")
	_check(_npc_marker(hub, "Npc_guildmaster") == "", "guildmaster marker clears once the main quest is done")
	hud.call("_on_dialogue_choice", "close")
	await _physics_frames(12)

	# --- side questline through the quartermaster
	var monsters: Array = profile.get("monsters", [])
	var materials: Array = profile.get("materials", [])
	if monsters.is_empty() or materials.is_empty():
		_check(false, "Hearthmere profile defines monsters and materials")
		return
	var kill_variant := str(monsters[0])
	var mat_id := str(materials[0])
	qm.call("interact", hero)
	_check(dialogue.visible and dialogue.subtitle == qm_name.to_upper(), "quartermaster dialogue opens with the realm quartermaster as speaker")
	hud.call("_on_dialogue_choice", "realm_accept:side:hearthmere")
	view = RegionProgression.realm_quest_view("hearthmere", "side")
	_check(bool(view.get("accepted", false)) and str(view.get("status", "")) == "active" and int(view.get("max", 0)) == 9, "side realm quest accepted with its own kill + gather tally")
	hud.call("_on_dialogue_choice", "close")
	await _physics_frames(12)
	_check(not dialogue.visible, "side quest dialogue closes")

	for k in 5:
		RegionProgression.record_kill("hearthmere", kill_variant, false)
	view = RegionProgression.realm_quest_view("hearthmere", "side")
	_check(int(view.get("progress", 0)) == 5 and not bool(view.get("complete", false)), "five hunted kills do not complete the side quest")
	# Other creatures and the realm's boss must not count toward the hunt tally.
	RegionProgression.record_kill("hearthmere", str(monsters[1]), false)
	RegionProgression.record_kill("hearthmere", str(profile.get("colossal", "")), true)
	view = RegionProgression.realm_quest_view("hearthmere", "side")
	_check(int(view.get("progress", 0)) == 5 and not bool(view.get("complete", false)), "off-target kills do not advance the side hunt tally")
	RegionProgression.record_kill("hearthmere", kill_variant, false)
	view = RegionProgression.realm_quest_view("hearthmere", "side")
	_check(int(view.get("progress", 0)) == 6 and not bool(view.get("complete", false)), "the sixth on-target kill fills the hunt half of the side tally")
	for g in 2:
		RegionProgression.gather("hearthmere", mat_id, 1)
	view = RegionProgression.realm_quest_view("hearthmere", "side")
	_check(int(view.get("progress", 0)) == 8 and not bool(view.get("complete", false)), "two gathers leave the side quest one short")
	RegionProgression.gather("hearthmere", mat_id, 1)
	view = RegionProgression.realm_quest_view("hearthmere", "side")
	_check(bool(view.get("complete", false)) and str(view.get("status", "")) == "ready" and int(view.get("progress", 0)) == 9, "six kills and three gathers complete the side quest at 9 / 9")
	toast = (hud.get("_toast") as Label).text
	_check(toast == "Quest complete: %s.  Return to %s." % [side_title, qm_name], "finishing the side quest announces the return to the quartermaster")
	_check(_npc_marker(hub, "Npc_quartermaster") == "?", "quartermaster shows the ready marker once the side quest is complete")
	_check(side_reward.text.contains("REWARD READY"), "side quest box shows the reward is ready")

	gold_before = int(hud.get("_gold"))
	xp_before = float(hud.get("_xp"))
	level_before = int(hud.get("_level"))
	qm.call("interact", hero)
	hud.call("_on_dialogue_choice", "realm_claim:side:hearthmere")
	view = RegionProgression.realm_quest_view("hearthmere", "side")
	_check(str(view.get("status", "")) == "done" and bool(view.get("claimed", false)), "side realm quest claimed through the quartermaster")
	_check(int(hud.get("_gold")) == gold_before + int(view.get("reward_gold", 0)), "claiming the side quest pays its gold reward (%d G)" % int(view.get("reward_gold", 0)))
	_check(float(hud.get("_xp")) > xp_before or int(hud.get("_level")) > level_before, "claiming the side quest grants its EXP reward")
	_check(not RegionProgression.claim_realm_quest("hearthmere", "side"), "a claimed side quest cannot be claimed again")
	_check(side_reward.text.contains("COMPLETE") and side_reward.text.contains("BOUNTY PAID"), "side quest box shows the paid-out state after claiming")
	_check(_npc_marker(hub, "Npc_quartermaster") == "", "quartermaster marker clears once the side quest is done")
	hud.call("_on_dialogue_choice", "close")
	await _physics_frames(12)
	_check(not dialogue.visible, "quartermaster dialogue closes after claiming")

	# --- EXP rules: only confirmed kills and completed quests/contracts/trials
	var xp0 := float(hud.get("_xp"))
	var lvl0 := int(hud.get("_level"))
	var gold0 := int(hud.get("_gold"))
	hud.call("_on_enemy_hit", null, 120.0)
	_check(is_equal_approx(float(hud.get("_xp")), xp0) and int(hud.get("_level")) == lvl0, "combat damage never grants XP directly")
	hud.call("grant_realm_boon", "Test Cache", 0, 500.0, 0.0)
	_check(is_equal_approx(float(hud.get("_xp")), xp0) and int(hud.get("_level")) == lvl0, "a boon without the quest flag never grants XP")
	hud.call("grant_realm_boon", "Test Quest", 0, 5000.0, 0.0, true)
	_check(float(hud.get("_xp")) > xp0 or int(hud.get("_level")) > lvl0, "an explicit quest/contract boon grants XP")
	SaveManager.save_progress({"xp": 0.0, "level": 1})
	hud.set("_level", 1)
	hud.set("_xp", 0.0)

	var fake := FakeSummon.new()
	add_child(fake)
	xp0 = float(hud.get("_xp"))
	lvl0 = int(hud.get("_level"))
	gold0 = int(hud.get("_gold"))
	var kills0 := _world_kills("hearthmere")
	var bosses0: Array = RegionProgression.defeated_bosses().duplicate()
	var awake0 := bool(world.call("is_sigil_awake"))
	hud.call("on_monster_killed", fake, str(profile.get("boss", "")), true, 5000.0, 500)
	_check(is_equal_approx(float(hud.get("_xp")), xp0) and int(hud.get("_gold")) == gold0 and int(hud.get("_level")) == lvl0, "summoned echo kills pay no XP, gold or levels")
	_check(_world_kills("hearthmere") == kills0 and RegionProgression.defeated_bosses() == bosses0, "summoned echo kills never count as kills or bosses")
	_check(bool(world.call("is_sigil_awake")) == awake0 and get_tree().get_nodes_in_group("guardian_soul").is_empty(), "summoned echo kills never wake the Sigil or spawn a soul")
	hud.call("on_monster_killed", fake, str(profile.get("colossal", "")), true, 5000.0, 500)
	_check(is_equal_approx(float(hud.get("_xp")), xp0) and RegionProgression.defeated_bosses() == bosses0 and not bool(world.call("is_sigil_awake")), "a summoned echo wearing the guardian's name still never wakes the Sigil")
	fake.free()

	var regular := FakeMonster.new()
	add_child(regular)
	xp0 = float(hud.get("_xp"))
	lvl0 = int(hud.get("_level"))
	gold0 = int(hud.get("_gold"))
	kills0 = _world_kills("hearthmere")
	hud.call("on_monster_killed", regular, "wick_moth", false, 50.0, 7)
	_check(float(hud.get("_xp")) > xp0 or int(hud.get("_level")) > lvl0, "a confirmed regular kill grants its XP reward")
	_check(int(hud.get("_gold")) > gold0, "a confirmed regular kill grants its gold reward")
	_check(_world_kills("hearthmere") == kills0 + 1, "a confirmed regular kill counts in the realm kill tally")
	regular.free()

	_check(get_tree().get_nodes_in_group("guardian_soul").is_empty(), "no guardian soul exists in the safe city")

func _npc_marker(hub: Node, node_name: String) -> String:
	var npc := hub.get_node_or_null(node_name)
	if npc == null:
		return "<missing %s>" % node_name
	var state: Variant = npc.get("_marker_state")
	return str(state) if state != null else ""

# ---------------------------------------------------------------------------
# Kingdom sweep: every realm's unique Main City
# ---------------------------------------------------------------------------

func _city_sweep() -> void:
	var loot := preload("res://scenes/world/world_loot.gd")
	var roles := ["guildmaster", "quartermaster", "merchant", "smith", "healer", "innkeeper", "guide"]
	var cities_ok := 0
	var npc_ok := 0
	var wander_ok := 0
	var shop_ok := 0
	var forge_ok := 0
	var env_ok := 0
	var env_fail: Array = []
	for i in RegionAtlas.REGION_ORDER.size():
		var rid := str(RegionAtlas.REGION_ORDER[i])
		var profile := RegionAtlas.profile(rid)
		var bp: Dictionary = RealmCity.BLUEPRINTS.get(rid, {})
		var sigils: Array = RegionAtlas.REGION_ORDER.slice(0, i)
		var world := await _load_world(100, sigils, rid, "city", {}, 100000, 30)
		var hud := get_tree().get_first_node_in_group("hud")
		var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
		if world == null or hud == null or hero == null:
			_check(false, "%s: city failed to load world, HUD and hero" % rid)
			continue
		var problems: Array = []
		_note(problems, str(world.get("region_id")) == rid and str(world.get("sub_location")) == "city", "wrong scene region/sub (%s/%s)" % [str(world.get("region_id")), str(world.get("sub_location"))])
		_note(problems, _hero_grounded(rid, "city spawn"), "hero not grounded at spawn")
		_note(problems, Vector2(hero.global_position.x, hero.global_position.z).distance_to(Vector2(0.0, 14.5)) < 1.5, "hero not spawned at the plaza gate (%s)" % str(hero.global_position))

		# --- kingdom blueprint structure
		var info: Dictionary = world.call("kingdom_info")
		_note(problems, str(info.get("region", "")) == rid, "kingdom info region mismatch (%s)" % str(info.get("region", "")))
		_note(problems, int(info.get("gates", 0)) == 4, "kingdom reports %d gates, expected 4" % int(info.get("gates", 0)))
		_note(problems, int(info.get("wall_segments", 0)) > 0, "kingdom has no wall segments")
		_note(problems, int(info.get("house_count", 0)) > 0, "kingdom has no houses")
		_note(problems, int(info.get("district_signs", 0)) == 4, "kingdom reports %d district signs, expected 4" % int(info.get("district_signs", 0)))
		var hub_name := "Kingdom_%s" % str(profile.get("town", "")).replace(" ", "")
		var hub := world.get_node_or_null(hub_name)
		_note(problems, hub != null, "missing kingdom hub node %s" % hub_name)
		var npc_list: Array = []
		var shop_ui: RealmShopUI = null
		var forge_ui: RealmForgeUI = null
		var dialogue := hud.get("_dialogue") as DialoguePanel
		if hub != null:
			for required in [
				"Seat_%s" % str(bp.get("seat_kind", "")),
				"KingdomForge",
				"KingdomInn",
				"KingdomMarketStall",
				"KingdomHealerTent",
				"Centerpiece_%s" % str(bp.get("centerpiece", "")),
				"House_0",
				"KingdomWallColliders",
			]:
				_note(problems, hub.get_node_or_null(required) != null, "missing kingdom landmark node %s" % required)
			var wall_col := hub.get_node_or_null("KingdomWallColliders")
			if wall_col != null:
				var expect_cols := int(info.get("wall_segments", 0)) + 8
				_note(problems, wall_col.get_child_count() == expect_cols, "KingdomWallColliders has %d children, expected %d (walls + gates)" % [wall_col.get_child_count(), expect_cols])
			var all_npcs := get_tree().get_nodes_in_group("npc")
			_note(problems, all_npcs.size() == 10, "expected 10 wandering NPCs, found %d" % all_npcs.size())
			for role in roles:
				var npc := hub.get_node_or_null("Npc_%s" % role) as StaticBody3D
				if npc == null:
					problems.append("missing Npc_%s" % role)
					continue
				npc_list.append([npc, RealmLore.role_name(rid, role), "%s:%s" % [role, rid]])
			var villagers := RealmLore.villagers(rid)
			for vi in RealmCity.VILLAGER_SPOTS.size():
				var vname := str(villagers[vi % villagers.size()]) if not villagers.is_empty() else "Townsfolk"
				var npc_v := hub.get_node_or_null("Villager_%d" % vi) as StaticBody3D
				if npc_v == null:
					problems.append("missing Villager_%d" % vi)
					continue
				npc_list.append([npc_v, vname, "villager:%s:%s" % [rid, vname]])
			for raw_entry in npc_list:
				var npc: StaticBody3D = raw_entry[0]
				var expected_name := str(raw_entry[1])
				var expected_id := str(raw_entry[2])
				if str(npc.get("display_name")) != expected_name:
					problems.append("%s name '%s' != '%s'" % [npc.name, str(npc.get("display_name")), expected_name])
				if str(npc.get("npc_id")) != expected_id:
					problems.append("%s npc_id '%s' != '%s'" % [npc.name, str(npc.get("npc_id")), expected_id])
				if str(npc.call("get_interaction_prompt")) != "[ E ]     Speak with %s" % expected_name:
					problems.append("%s prompt '%s' unexpected" % [npc.name, str(npc.call("get_interaction_prompt"))])
				if not npc.is_in_group("interactable"):
					problems.append("%s missing interactable group" % npc.name)
				if not _npc_grounded(npc, world):
					problems.append("%s not grounded at %s" % [npc.name, str(npc.global_position)])
				# Clearance is checked at the home anchor so wandering mid-path
				# positions do not make the structural check flaky.
				var home: Vector3 = npc.get("_home")
				npc.global_position = Vector3(home.x, float(world.call("_ground_y", home.x, home.z)), home.z)
				if not _probe_clear(npc.global_position + Vector3(0.0, 0.8, 0.0), 0.38, [hero.get_rid(), npc.get_rid()]):
					problems.append("%s anchor %s is blocked (clearance < 0.38)" % [npc.name, str(home)])
		if problems.is_empty():
			cities_ok += 1
		_report(problems, "%s: unique kingdom '%s' built with seat, landmarks, walls, gates and clear NPC anchors" % [rid, str(bp.get("kingdom", ""))])

		# --- every townsfolk interacts into a speaker-correct dialogue
		var npc_problems: Array = []
		if dialogue == null:
			npc_problems.append("dialogue panel missing")
		else:
			for raw_entry in npc_list:
				var npc: StaticBody3D = raw_entry[0]
				var expected_name := str(raw_entry[1])
				npc.call("interact", hero)
				if not dialogue.visible:
					npc_problems.append("%s interact did not open a dialogue" % npc.name)
					continue
				if dialogue.subtitle != expected_name.to_upper():
					npc_problems.append("%s dialogue speaker '%s' != '%s'" % [npc.name, dialogue.subtitle, expected_name.to_upper()])
				hud.call("_on_dialogue_choice", "close")
				await _physics_frames(12)
				if dialogue.visible:
					npc_problems.append("%s dialogue did not close" % npc.name)
					hud.call("_on_dialogue_choice", "close")
					await _physics_frames(12)
		if npc_problems.is_empty() and npc_list.size() == 10:
			npc_ok += 1
		_report(npc_problems, "%s: all 10 townsfolk open speaker-correct dialogues that close cleanly" % rid)

		# --- deterministic wander stay inside each NPC's radius and on the ground
		var wander_problems: Array = []
		seed(4242 + i * 37)
		for raw_entry in npc_list:
			var npc: StaticBody3D = raw_entry[0]
			var home: Vector3 = npc.get("_home")
			var lim: float = float(npc.get("wander_radius"))
			var max_dist := 0.0
			var travelled := 0.0
			var last := Vector2(npc.global_position.x, npc.global_position.z)
			for step in 240:
				npc.call("_wander", 0.25)
				var cur := Vector2(npc.global_position.x, npc.global_position.z)
				travelled += cur.distance_to(last)
				last = cur
				max_dist = maxf(max_dist, cur.distance_to(Vector2(home.x, home.z)))
			if lim <= 0.01:
				wander_problems.append("%s has wander_radius %.2f" % [npc.name, lim])
			if max_dist > lim + 0.25:
				wander_problems.append("%s wandered %.2f from home (radius %.2f)" % [npc.name, max_dist, lim])
			if travelled < 0.1:
				wander_problems.append("%s never wandered" % npc.name)
			if not _npc_grounded(npc, world):
				wander_problems.append("%s ended off the ground at %s" % [npc.name, str(npc.global_position)])
			if not _probe_clear(npc.global_position + Vector3(0.0, 0.8, 0.0), 0.28, [hero.get_rid(), npc.get_rid()]):
				wander_problems.append("%s wandered into an obstacle at %s" % [npc.name, str(npc.global_position)])
		if wander_problems.is_empty() and npc_list.size() == 10:
			wander_ok += 1
		_report(wander_problems, "%s: all 10 townsfolk wander within their radius and stay grounded and clear of obstacles" % rid)

		# --- merchant: dedicated shop UI, purchase cap, ledger, save
		var shop_problems: Array = []
		var merchant := hub.get_node_or_null("Npc_merchant") if hub != null else null
		var shop_data := RealmServices.shop_for(rid)
		if merchant == null or dialogue == null:
			shop_problems.append("merchant NPC or dialogue missing")
		else:
			merchant.call("interact", hero)
			shop_problems.append_array(["merchant dialogue did not open"] if not dialogue.visible else [])
			hud.call("_on_dialogue_choice", "rs_shop:%s" % rid)
			await _physics_frames(2)
			shop_ui = hud.get("_realm_shop") as RealmShopUI
			if shop_ui == null:
				shop_problems.append("realm shop UI was not created")
			else:
				_shop_identity_checks(shop_problems, shop_ui, rid, shop_data, "shop")
				var inv := hud.get("_inventory") as InventoryPanel
				var health_price := -1
				for raw_item in shop_data.get("stock", []):
					var item: Dictionary = raw_item
					if str(item.get("id", "")) == "health":
						health_price = int(item.get("price", 0))
				if inv == null or health_price < 0:
					shop_problems.append("inventory or health stock missing")
				else:
					var gold_start := int(hud.get("_gold"))
					var have_start := inv.get_item_count("health")
					for k in 6:
						hud.call("_on_realm_shop_purchase", "health", rid)
					var purchases: Dictionary = hud.get("_purchases")
					var ledger: Dictionary = purchases.get(rid, {})
					if inv.get_item_count("health") != have_start + 6:
						shop_problems.append("health count %d != %d after six purchases" % [inv.get_item_count("health"), have_start + 6])
					if int(hud.get("_gold")) != gold_start - 6 * health_price:
						shop_problems.append("gold %d != %d after six purchases" % [int(hud.get("_gold")), gold_start - 6 * health_price])
					if int(ledger.get("health", 0)) != 6:
						shop_problems.append("ledger health %d != 6" % int(ledger.get("health", 0)))
					if shop_ui.gold != int(hud.get("_gold")):
						shop_problems.append("UI gold %d out of sync with HUD gold %d" % [shop_ui.gold, int(hud.get("_gold"))])
					var saved := SaveManager.read_save_file()
					var saved_items: Dictionary = saved.get("items", {})
					if int(saved_items.get("health", 0)) != have_start + 6:
						shop_problems.append("save file health %d != %d" % [int(saved_items.get("health", 0)), have_start + 6])
					# seventh purchase is refused by the stock cap
					var gold_cap := int(hud.get("_gold"))
					var count_cap := inv.get_item_count("health")
					hud.call("_on_realm_shop_purchase", "health", rid)
					var ledger_cap: Dictionary = (hud.get("_purchases") as Dictionary).get(rid, {})
					if inv.get_item_count("health") != count_cap or int(hud.get("_gold")) != gold_cap or int(ledger_cap.get("health", 0)) != 6:
						shop_problems.append("seventh purchase was not refused by the cap")
				shop_ui.close_panel()
				await _physics_frames(12)
				if shop_ui.visible:
					shop_problems.append("shop overlay did not close")
		if shop_problems.is_empty():
			shop_ok += 1
		_report(shop_problems, "%s: merchant opens the dedicated %s shop UI, sells to the cap, records the ledger and saves" % [rid, str(shop_data.get("theme", ""))])

		# --- smith: dedicated forge UI, craft consumes materials + gold, equips
		var forge_problems: Array = []
		var smith := hub.get_node_or_null("Npc_smith") if hub != null else null
		var forge_data := RealmServices.forge_for(rid)
		if smith == null or dialogue == null:
			forge_problems.append("smith NPC or dialogue missing")
		else:
			smith.call("interact", hero)
			forge_problems.append_array(["smith dialogue did not open"] if not dialogue.visible else [])
			hud.call("_on_dialogue_choice", "rs_forge:%s" % rid)
			await _physics_frames(2)
			forge_ui = hud.get("_realm_forge") as RealmForgeUI
			if forge_ui == null:
				forge_problems.append("realm forge UI was not created")
			else:
				_shop_identity_checks(forge_problems, forge_ui, rid, forge_data, "forge")
				var gear_ids: Array = RegionProgression.gear_ids_for_region(rid)
				if forge_ui.gear_entries.size() != gear_ids.size() or gear_ids.is_empty():
					forge_problems.append("forge lists %d entries, expected %d" % [forge_ui.gear_entries.size(), gear_ids.size()])
				elif forge_ui.gear_entries.size() > 0:
					var first_entry: Dictionary = forge_ui.gear_entries[0]
					var gear_id := str(first_entry.get("id", ""))
					var gear: Dictionary = loot.GEAR.get(gear_id, {})
					var recipe: Dictionary = gear.get("materials", {})
					var cost := int(gear.get("cost", 0))
					var slot := str(gear.get("slot", "trinket"))
					for mat_key in recipe.keys():
						RegionProgression.gather(rid, str(mat_key), int(recipe[mat_key]))
					var gold_b := int(hud.get("_gold"))
					var xp_b := float(hud.get("_xp"))
					var lvl_b := int(hud.get("_level"))
					var bonus_keys := ["power", "mitigation", "health", "mana"]
					var bonus_b: Dictionary = RegionProgression.equipped_gear_bonus()
					var score_b := 0.0
					for bk in bonus_keys:
						score_b += float(bonus_b.get(bk, 0.0))
					hud.call("_on_realm_forge_craft", gear_id, rid)
					var equipped: Dictionary = RegionProgression.equipped_gear()
					if str(equipped.get(slot, "")) != gear_id:
						forge_problems.append("crafted %s not equipped in %s (has '%s')" % [gear_id, slot, str(equipped.get(slot, ""))])
					for mat_key in recipe.keys():
						if RegionProgression.material_count(str(mat_key)) != 0:
							forge_problems.append("craft left %d of %s" % [RegionProgression.material_count(str(mat_key)), str(mat_key)])
					if int(hud.get("_gold")) != gold_b - cost:
						forge_problems.append("gold %d != %d after craft" % [int(hud.get("_gold")), gold_b - cost])
					if not is_equal_approx(float(hud.get("_xp")), xp_b) or int(hud.get("_level")) != lvl_b:
						forge_problems.append("forging granted XP or levels")
					var bonus_a: Dictionary = RegionProgression.equipped_gear_bonus()
					var score_a := 0.0
					for bk in bonus_keys:
						score_a += float(bonus_a.get(bk, 0.0))
					if not (score_a > score_b):
						forge_problems.append("crafted gear did not raise equipped bonuses (%.2f -> %.2f)" % [score_b, score_a])
					if not forge_ui.note.contains(str(gear.get("name", gear_id))):
						forge_problems.append("forge note does not mention the forged piece ('%s')" % forge_ui.note)
					# Re-forging an equal or lower tier piece in the same slot is refused.
					var gold_r := int(hud.get("_gold"))
					var xp_r := float(hud.get("_xp"))
					hud.call("_on_realm_forge_craft", gear_id, rid)
					if int(hud.get("_gold")) != gold_r or not is_equal_approx(float(hud.get("_xp")), xp_r):
						forge_problems.append("re-forging the same piece was not refused")
					if str((RegionProgression.equipped_gear() as Dictionary).get(slot, "")) != gear_id:
						forge_problems.append("re-forge changed the equipped piece")
				forge_ui.close_panel()
				await _physics_frames(12)
				if forge_ui.visible:
					forge_problems.append("forge overlay did not close")
		if forge_problems.is_empty():
			forge_ok += 1
		_report(forge_problems, "%s: smith opens the dedicated %s forge UI and crafting spends materials + gold and equips the piece" % [rid, str(forge_data.get("theme", ""))])

		# --- living environment still builds and triggers in the city
		if _env_check(rid, "city"):
			await _physics_frames(12)
			if _env_triggered(rid):
				env_ok += 1
			else:
				env_fail.append(rid)
		else:
			env_fail.append(rid)

	_check(cities_ok == 10, "all 10 Main Cities are distinct built kingdoms with their landmarks (%d / 10)" % cities_ok)
	_check(npc_ok == 10, "all 10 kingdoms have 10 speaker-correct interactive townsfolk (%d / 10)" % npc_ok)
	_check(wander_ok == 10, "all townsfolk wander within bounds, grounded and clear (%d / 10)" % wander_ok)
	_check(shop_ok == 10, "all 10 realm merchant shops work through their dedicated UI (%d / 10)" % shop_ok)
	_check(forge_ok == 10, "all 10 realm forges craft through their dedicated UI (%d / 10)" % forge_ok)
	_check(env_ok == 10, "living environment built and its mechanic triggers in all 10 Main Cities (%d / 10%s)" % [env_ok, "" if env_fail.is_empty() else "; failed: " + str(env_fail)])

func _shop_identity_checks(problems: Array, ui: OverlayPanel, rid: String, data: Dictionary, kind: String) -> void:
	if not ui.visible:
		problems.append("%s overlay is not visible" % kind)
	if str(ui.get("region")) != rid:
		problems.append("%s overlay region '%s' != '%s'" % [kind, str(ui.get("region")), rid])
	if ui.title != str(data.get("title", "")) or ui.subtitle != str(data.get("subtitle", "")):
		problems.append("%s overlay title/subtitle '%s' / '%s' does not match metadata" % [kind, ui.title, ui.subtitle])
	if str(ui.get("theme_id")) != str(data.get("theme", "")):
		problems.append("%s overlay theme '%s' != '%s'" % [kind, str(ui.get("theme_id")), str(data.get("theme", ""))])
	var script_obj := ui.get_script() as Script
	var expect_path := RealmUIFactory.shop_script_id(rid) if kind == "shop" else RealmUIFactory.forge_script_id(rid)
	if script_obj == null or script_obj.resource_path != expect_path:
		problems.append("%s overlay script '%s' != '%s'" % [kind, str(script_obj.resource_path) if script_obj != null else "none", expect_path])

func _npc_grounded(npc: Node3D, world: Node) -> bool:
	var p := npc.global_position
	var gy := float(world.call("_ground_y", p.x, p.z))
	return p.y > gy - 0.6 and absf(p.y - gy) < 0.6

# ---------------------------------------------------------------------------
# Sigil Sanctuary sweep: maze, colossal guardian, soul and Sigil claim
# ---------------------------------------------------------------------------

func _sanctuary_sweep() -> void:
	var mazes_ok := 0
	var guardians_ok := 0
	var soul_ok := 0
	var bounds_ok := 0
	var problems: Array = []
	for i in RegionAtlas.REGION_ORDER.size():
		var rid := str(RegionAtlas.REGION_ORDER[i])
		var profile := RegionAtlas.profile(rid)
		var sigils: Array = RegionAtlas.REGION_ORDER.slice(0, i)
		var level := mini(100, (i + 1) * 10)
		var col_v := str(profile.get("colossal", ""))
		var col_name := str(profile.get("colossal_name", ""))
		var landmarks: Array = profile.get("landmarks", [])
		var first_dungeon := str((profile.get("dungeons", []) as Array)[0].get("id", ""))
		var extras: Array = []
		for li in 3:
			extras.append(str(landmarks[li][0]))
		var extra := {
			"discoveries": {rid: ["waystone"] + extras},
			"elites": [rid],
			"dungeons": {rid: [first_dungeon]},
			"arrival": _arrival("%s:field" % rid, "%s:sanctuary" % rid, rid, "field", rid, "sanctuary"),
		}
		var world := await _load_world(level, sigils, rid, "sanctuary", extra, 0, 30)
		var hud := get_tree().get_first_node_in_group("hud")
		var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
		var tag := "sanctuary %s (lv %d)" % [rid, level]
		if world == null or hud == null or hero == null:
			_check(false, "%s: failed to load world, HUD and hero" % tag)
			problems.append("%s: load failed" % rid)
			continue
		# --- arrival beside the field gate, Sigil not yet carried
		var p: Array = []
		_note(p, str(world.get("region_id")) == rid and str(world.get("sub_location")) == "sanctuary", "wrong scene %s/%s" % [str(world.get("region_id")), str(world.get("sub_location"))])
		_note(p, _hero_grounded(rid, "sanctuary arrival"), "hero not grounded at the sanctuary arrival")
		var expect_spawn := RegionAtlas.sub_gate_position("sanctuary", "field") * 0.88
		_note(p, Vector2(hero.global_position.x, hero.global_position.z).distance_to(Vector2(expect_spawn.x, expect_spawn.z)) < 2.5, "arrival at %s, expected near (%.1f, %.1f)" % [str(hero.global_position), expect_spawn.x, expect_spawn.z])
		var portals := get_tree().get_nodes_in_group("region_portal")
		_note(p, portals.size() == RegionAtlas.sub_routes("sanctuary").size(), "%d sanctuary portals, expected %d" % [portals.size(), RegionAtlas.sub_routes("sanctuary").size()])
		var portal_dests := {}
		for portal in portals:
			portal_dests[str(portal.get("destination"))] = true
		_note(p, portal_dests.has("%s:field" % rid) and portal_dests.has("%s:depths" % rid), "sanctuary portals do not lead to field + depths (%s)" % str(portal_dests.keys()))
		_note(p, RegionProgression.can_travel("%s:sanctuary" % rid, rid, "field"), "prepared realm cannot travel field -> sanctuary")
		_note(p, not RegionProgression.has_sigil(rid), "%s Sigil already present before the guardian falls" % rid)
		if i + 1 < RegionAtlas.REGION_ORDER.size():
			var nxt := str(RegionAtlas.REGION_ORDER[i + 1])
			_note(p, not RegionProgression.is_unlocked(nxt) and RegionProgression.travel_requirement(nxt).contains("Sigil"), "%s not sealed behind %s's Sigil" % [nxt, rid])
		_report(p, "%s: arrives on the ground at the sanctuary forecourt with two local gates, Sigil still unclaimed" % tag)

		# --- maze structure, colliders and physical passage checks
		var maze_problems := _maze_problems(world)
		_report(maze_problems, "%s: Sigil Sanctuary maze is a valid, walled, passable 7x5 labyrinth ending at the arena" % tag)
		if maze_problems.is_empty():
			mazes_ok += 1

		# --- colossal guardian of this realm
		var g: Array = []
		var bosses := get_tree().get_nodes_in_group("enemy_boss")
		_note(g, bosses.size() == 1, "expected one sanctuary boss, found %d" % bosses.size())
		var boss: CharacterBody3D = bosses[0] as CharacterBody3D if bosses.size() == 1 else null
		var f := float(i)
		if boss != null:
			_note(g, str(boss.get("variant")) == col_v, "boss variant %s != colossal %s" % [str(boss.get("variant")), col_v])
			_note(g, str(boss.get("display_name")) == col_name, "boss title '%s' != '%s'" % [str(boss.get("display_name")), col_name])
			_note(g, boss.has_meta("regional_boss") and boss.has_meta("sanctuary_guardian"), "boss lacks regional_boss/sanctuary_guardian metadata")
			_note(g, boss.has_meta("regional_elite") == false, "colossal guardian is flagged as an elite")
			var base: Dictionary = Bestiary.base_stats(col_v)
			_note(g, not base.is_empty(), "no bestiary base stats for %s" % col_v)
			_note(g, absf(float(boss.get("scale_multiplier")) - (1.0 + 0.04 * f)) < 0.001, "scale %.3f != %.3f" % [float(boss.get("scale_multiplier")), 1.0 + 0.04 * f])
			_note(g, absf(float(boss.get("max_health")) - float(base.get("health", 0.0)) * (1.0 + 0.07 * f)) < 0.05, "max_health %.1f != scaled %.1f" % [float(boss.get("max_health")), float(base.get("health", 0.0)) * (1.0 + 0.07 * f)])
			_note(g, absf(float(boss.get("damage")) - float(base.get("damage", 0.0)) * (1.0 + 0.035 * f)) < 0.01, "damage %.2f != scaled %.2f" % [float(boss.get("damage")), float(base.get("damage", 0.0)) * (1.0 + 0.035 * f)])
			_note(g, is_equal_approx(float(boss.get("health")), float(boss.get("max_health"))), "guardian starts below full health")
			_note(g, str(boss.get("variant")) != str(profile.get("boss", "")), "sanctuary guardian reuses the old regional boss variant")
		var sigil_label := world.get("_sigil_label") as Label3D
		_note(g, sigil_label != null and sigil_label.text.contains("SIGIL OF") and not sigil_label.text.contains("AWAKENED"), "Sigil monument label not dormant: '%s'" % (sigil_label.text if sigil_label != null else "missing"))
		_note(g, not bool(world.call("is_sigil_awake")), "Sigil already awake before the guardian falls")
		_note(g, get_tree().get_nodes_in_group("guardian_soul").is_empty(), "guardian soul spawned before the guardian fell")
		_note(g, not RegionProgression.claim_realm_sigil(rid), "Sigil claim accepted before the guardian fell")
		_note(g, not bool(hud.call("_claim_soul_sigil", rid)), "soul claim accepted before the guardian fell")
		_report(g, "%s: sanctuary holds the new colossal guardian '%s' with realm-scaled stats, Sigil dormant and no soul" % [tag, col_name])

		if boss == null:
			problems.append("%s: no guardian to carry the soul flow" % rid)
			continue

		# settle the guardian onto the arena floor
		await _physics_frames(60)
		var bg: Array = []
		if not is_instance_valid(boss):
			bg.append("guardian freed while idle")
		else:
			var bpos := boss.global_position
			var bground := float(world.call("_height", bpos.x, bpos.z))
			_note(bg, bpos.y > bground - 1.5, "guardian sank beneath the arena (y %.2f, ground %.2f)" % [bpos.y, bground])
			_note(bg, boss.is_on_floor() or absf(bpos.y - bground) <= 1.0, "guardian is not grounded (y %.2f, ground %.2f)" % [bpos.y, bground])
			_note(bg, Vector2(bpos.x, bpos.z).distance_to(Vector2(0.0, -30.0)) < 2.5, "guardian drifted off the arena centre (%s)" % str(bpos))
		if bg.is_empty():
			guardians_ok += 1
		_report(bg, "%s: colossal guardian stands grounded on the arena floor after physics settles" % tag)

		# Summon / mirror bounds are exercised once (hearthmere).
		if i == 0:
			if await _summon_bounds_check(boss, rid):
				bounds_ok += 1

		# --- guardian falls: Sigil monument wakes and the soul appears
		var k: Array = []
		var toast_label := hud.get("_toast") as Label
		hud.call("on_monster_killed", boss, col_v, true, 0.0, 0)
		_note(k, RegionProgression.defeated_bosses().has(rid), "guardian kill not recorded in defeated bosses")
		_note(k, bool(world.call("is_sigil_awake")), "Sigil monument did not wake on the guardian kill")
		_note(k, sigil_label != null and sigil_label.text.contains("AWAKENED"), "Sigil monument label not awake: '%s'" % (sigil_label.text if sigil_label != null else "missing"))
		var toast_text := toast_label.text if toast_label != null else ""
		_note(k, toast_text.to_lower().contains("soul") and toast_text.to_lower().contains("sigil"), "guardian fall toast does not point to the soul/Sigil: '%s'" % toast_text)
		var souls := get_tree().get_nodes_in_group("guardian_soul")
		_note(k, souls.size() == 1, "expected one guardian soul after the kill, found %d" % souls.size())
		var soul: StaticBody3D = souls[0] as StaticBody3D if souls.size() == 1 else null
		if soul != null:
			var soul_ground := float(world.call("_height", 0.0, -30.0))
			_note(k, Vector2(soul.global_position.x, soul.global_position.z).distance_to(Vector2(0.0, -30.0)) < 0.6 and absf(soul.global_position.y - soul_ground) < 0.2, "soul hangs at %s, expected arena floor (0, %.2f, -30)" % [str(soul.global_position), soul_ground])
			_note(k, soul.is_in_group("interactable") and bool(soul.call("can_interact")), "soul is not interactable after the kill")
			_note(k, str(soul.call("get_interaction_prompt")).contains("Touch the Soul of %s" % col_name), "soul prompt wrong: '%s'" % str(soul.call("get_interaction_prompt")))
			var soul_label := soul.get("_label") as Label3D
			_note(k, soul_label != null and soul_label.text.begins_with("SOUL OF ") and soul_label.text.contains(col_name.to_upper()), "soul label wrong: '%s'" % (soul_label.text if soul_label != null else "missing"))
			var dialogue := hud.get("_dialogue") as DialoguePanel
			if dialogue == null:
				k.append("dialogue panel missing")
			else:
				soul.call("interact", hero)
				_note(k, dialogue.visible and dialogue.subtitle == ("The Soul of %s" % col_name).to_upper(), "soul dialogue did not open with the soul as speaker ('%s')" % dialogue.subtitle)
				hud.call("_on_dialogue_choice", "rs_soul:%s" % rid)
				_note(k, RegionProgression.has_sigil(rid), "touching the soul did not grant the %s Sigil" % rid)
				_note(k, (RegionProgression.sigils() as Array).size() == i + 1, "Sigil count %d != %d" % [(RegionProgression.sigils() as Array).size(), i + 1])
				var inv := hud.get("_inventory") as InventoryPanel
				var sigil_item := "sigil_%s" % rid
				_note(k, inv != null and inv.get_item_count(sigil_item) == 1, "inventory does not hold exactly one %s" % sigil_item)
				var saved := SaveManager.read_save_file()
				var saved_items: Dictionary = saved.get("items", {})
				var saved_world: Dictionary = saved.get("world_progress", {})
				_note(k, int(saved_items.get(sigil_item, 0)) == 1, "save file items[%s] = %s, expected 1" % [sigil_item, str(saved_items.get(sigil_item, "missing"))])
				_note(k, (saved_world.get("sigils", []) as Array).has(rid), "save file world_progress.sigils missing %s" % rid)
				_note(k, dialogue.visible and dialogue.subtitle == ("The Soul of %s" % col_name).to_upper(), "claim dialogue did not reopen from the soul")
				_note(k, not bool(soul.call("can_interact")) and not soul.is_in_group("interactable") and str(soul.call("get_interaction_prompt")) == "", "claimed soul still offers interaction")
				_note(k, not RegionProgression.claim_realm_sigil(rid), "Sigil could be claimed a second time")
				_note(k, not bool(hud.call("_claim_soul_sigil", rid)) and inv != null and inv.get_item_count(sigil_item) == 1, "re-claiming the soul duplicated the Sigil")
				if i + 1 < RegionAtlas.REGION_ORDER.size():
					var next_id := str(RegionAtlas.REGION_ORDER[i + 1])
					_note(k, RegionProgression.is_unlocked(next_id) and RegionProgression.travel_requirement(next_id).is_empty(), "%s did not unlock with the %s Sigil at level %d" % [next_id, rid, level])
				_note(k, (sigil_label != null and sigil_label.text.contains("AWAKENED")) == bool(world.call("is_sigil_awake")), "Sigil visual state inconsistent after the claim")
				# the quest box should now reflect the claimed Sigil
				var chapter := hud.get("_quest_chapter") as Label
				_note(k, chapter != null and chapter.text.contains("SIGILS %d / 10" % (i + 1)), "quest box Sigil count not refreshed: '%s'" % (chapter.text if chapter != null else "missing"))
				hud.call("_on_dialogue_choice", "close")
				await _physics_frames(12)
				_note(k, not dialogue.visible, "soul dialogue did not close")
				# the soul is released and fades out of the sanctuary
				await _physics_frames(80)
				_note(k, not is_instance_valid(soul) or soul.is_queued_for_deletion(), "claimed soul was not released from the sanctuary")
				_note(k, get_tree().get_nodes_in_group("guardian_soul").is_empty(), "claimed soul lingers in the guardian_soul group")
		if k.is_empty() and souls.size() == 1:
			soul_ok += 1
		_report(k, "%s: fallen guardian's soul spawns, grants the %s Sigil item on touch and is released" % [tag, rid])

	_check(mazes_ok == 10, "all 10 Sigil Sanctuary mazes pass structure, symmetry, route and physical wall/passage probes (%d / 10)" % mazes_ok)
	_check(guardians_ok == 10, "all 10 colossal guardians use their own realm variant, name and scaled stats, grounded on the arena floor (%d / 10)" % guardians_ok)
	_check(bounds_ok == 1, "summoned adds and mirror decoys stay capped at five, never recurse and clean up with the owner")
	_check(soul_ok == 10, "all 10 guardian souls spawn on the kill, grant a saved Sigil inventory item and unlock the next realm (%d / 10)" % soul_ok)

func _summon_bounds_check(boss: CharacterBody3D, rid: String) -> bool:
	var problems: Array = []
	boss.call("_clear_adds")
	boss.call("_summon_adds", 12, "wick_moth")
	var adds: Array = (boss.get("_adds") as Array).duplicate()
	if adds.is_empty() or adds.size() > 5:
		problems.append("first summon produced %d adds (expected 1..5)" % adds.size())
	for a in adds:
		if not is_instance_valid(a) or not bool(a.get("summoned")):
			problems.append("summoned add is not flagged summoned")
	boss.call("_summon_adds", 12, "wick_moth")
	if (boss.get("_adds") as Array).size() > 5:
		problems.append("repeated summon exceeded five adds (%d)" % (boss.get("_adds") as Array).size())
	if not adds.is_empty() and is_instance_valid(adds[0]):
		var add := adds[0] as CharacterBody3D
		add.call("_summon_adds", 4, "wick_moth")
		if not (add.get("_adds") as Array).is_empty():
			problems.append("a summoned add summoned further adds")
		add.call("_spawn_mirrors", 4)
		if not (add.get("_adds") as Array).is_empty():
			problems.append("a summoned add spawned mirror decoys")
	await _physics_frames(3)
	boss.call("_clear_adds")
	await _physics_frames(3)
	if not (boss.get("_adds") as Array).is_empty():
		problems.append("owner cleanup did not clear adds")
	boss.call("_spawn_mirrors", 12)
	var mirrors: Array = (boss.get("_adds") as Array).duplicate()
	if mirrors.is_empty() or mirrors.size() > 5:
		problems.append("mirror cast produced %d decoys (expected 1..5)" % mirrors.size())
	for m in mirrors:
		if not is_instance_valid(m) or not bool(m.get("mirror_decoy")):
			problems.append("mirror decoy is not flagged mirror_decoy")
		elif bool(m.get("summoned")) == false:
			problems.append("mirror decoy is not flagged summoned")
	if not mirrors.is_empty() and is_instance_valid(mirrors[0]):
		var mirror := mirrors[0] as CharacterBody3D
		var clone: Variant = mirror.call("_spawn_reinforcement", "wick_moth", mirror.global_position, true, true)
		if clone != null:
			problems.append("a mirror decoy spawned a reinforcement")
			if clone is Node:
				(clone as Node).queue_free()
		mirror.call("_summon_adds", 3, "wick_moth")
		if not (mirror.get("_adds") as Array).is_empty():
			problems.append("a mirror decoy summoned adds")
	boss.call("_spawn_mirrors", 12)
	if (boss.get("_adds") as Array).size() > 5:
		problems.append("repeated mirror cast exceeded five decoys (%d)" % (boss.get("_adds") as Array).size())
	boss.call("_clear_adds")
	await _physics_frames(3)
	if not (boss.get("_adds") as Array).is_empty():
		problems.append("mirror decoys were not cleared with the owner")
	_report(problems, "summons and mirror decoys are bounded at five, never chain, and clean up with their owner (%s)" % rid)
	return problems.is_empty()

func _maze_problems(world: Node) -> Array:
	var problems: Array = []
	var info: Dictionary = world.call("sanctuary_maze_info")
	if info.is_empty():
		problems.append("no maze info")
		return problems
	var cols := int(info.get("cols", 0))
	var rows := int(info.get("rows", 0))
	if cols != 7 or rows != 5:
		problems.append("maze dims %dx%d != 7x5" % [cols, rows])
	if absf(float(info.get("cell", 0.0)) - 5.2) > 0.01:
		problems.append("maze cell %.2f != 5.2" % float(info.get("cell", 0.0)))
	var origin: Vector2 = info.get("origin", Vector2.ZERO)
	if origin.distance_to(Vector2(13.0, -43.0)) > 0.01:
		problems.append("maze origin %s != (13,-43)" % str(origin))
	var start: Vector2i = info.get("entrance_cell", Vector2i(-1, -1))
	var goal: Vector2i = info.get("exit_cell", Vector2i(-1, -1))
	if start != Vector2i(6, 2):
		problems.append("entrance cell %s != (6,2)" % str(start))
	if goal != Vector2i(0, 2):
		problems.append("exit cell %s != (0,2)" % str(goal))
	var arena: Vector3 = info.get("arena", Vector3.ZERO)
	if absf(arena.x) > 0.1 or absf(arena.z + 30.0) > 0.1:
		problems.append("arena %s not at (0,-30)" % str(arena))
	var entrance: Vector3 = info.get("entrance", Vector3.ZERO)
	var exit_pos: Vector3 = info.get("exit", Vector3.ZERO)
	if absf(entrance.x - 49.4) > 0.1 or absf(entrance.z + 30.0) > 0.1:
		problems.append("entrance gate %s not at (49.4,-30)" % str(entrance))
	if absf(exit_pos.x - 13.0) > 0.1 or absf(exit_pos.z + 30.0) > 0.1:
		problems.append("exit gate %s not at (13,-30)" % str(exit_pos))
	var links: Dictionary = info.get("links", {})
	var edge_twice := 0
	for cx in cols:
		for cy in rows:
			var c := Vector2i(cx, cy)
			if not links.has(c):
				problems.append("cell %s missing from links" % str(c))
				continue
			var nbs: Array = links[c]
			edge_twice += nbs.size()
			if nbs.is_empty():
				problems.append("cell %s is isolated" % str(c))
			for raw_nb in nbs:
				var nb: Vector2i = raw_nb
				if nb.x < 0 or nb.x >= cols or nb.y < 0 or nb.y >= rows:
					problems.append("cell %s links out of bounds to %s" % [str(c), str(nb)])
					continue
				if absi(nb.x - c.x) + absi(nb.y - c.y) != 1:
					problems.append("cell %s has a non-orthogonal link to %s" % [str(c), str(nb)])
				if not links.has(nb) or not (links[nb] as Array).has(c):
					problems.append("link %s <-> %s is not symmetric" % [str(c), str(nb)])
	if links.size() != cols * rows:
		problems.append("links holds %d cells, expected %d" % [links.size(), cols * rows])
	var edges := edge_twice / 2
	if edges < 34 or edges > 42:
		problems.append("maze has %d open links, expected 34..42" % edges)

	var route: Array = info.get("route", [])
	var route_cells: Array = info.get("route_cells", [])
	if route.is_empty() or route_cells.is_empty():
		problems.append("maze route is empty")
	else:
		var rc_first: Vector2i = route_cells[0]
		var rc_last: Vector2i = route_cells[route_cells.size() - 1]
		if rc_first != start or rc_last != goal:
			problems.append("route runs %s -> %s, expected %s -> %s" % [str(rc_first), str(rc_last), str(start), str(goal)])
		if route.size() != route_cells.size():
			problems.append("route has %d points for %d cells" % [route.size(), route_cells.size()])
		for k in range(1, route_cells.size()):
			var a: Vector2i = route_cells[k - 1]
			var b: Vector2i = route_cells[k]
			if not (links.get(a, []) as Array).has(b):
				problems.append("route step %s -> %s passes through a wall" % [str(a), str(b)])

	var walls := int(info.get("walls", 0))
	if walls <= 0:
		problems.append("maze has no walls")
	var colliders := world.get_node_or_null("SanctuaryMazeColliders")
	if colliders == null:
		problems.append("SanctuaryMazeColliders node missing")
	elif colliders.get_child_count() != walls + 2:
		problems.append("maze colliders %d != %d walls + 2 gatehouse pillars" % [colliders.get_child_count(), walls + 2])
	if world.get_node_or_null("SanctuaryMaze") == null:
		problems.append("SanctuaryMaze node missing")
	var sign_ok := false
	for child in world.get_children():
		if child is Label3D and (child as Label3D).text.contains("SIGIL SANCTUARY"):
			sign_ok = true
	if not sign_ok:
		problems.append("no SIGIL SANCTUARY sign above the gatehouse")

	# Physical probes: every cell centre is free, every open link is passable,
	# every unlinked internal boundary is walled, and pillars block.
	var centers := {}
	for cx in cols:
		for cy in rows:
			var c := Vector2i(cx, cy)
			var cc: Vector3 = world.call("_maze_cell_center", c)
			centers[c] = cc
			if not _probe_clear(cc + Vector3(0.0, 0.9, 0.0), 0.42, []):
				problems.append("cell %s centre is obstructed" % str(c))
	for cx in cols:
		for cy in rows:
			var c := Vector2i(cx, cy)
			for dir in [Vector2i(1, 0), Vector2i(0, 1)]:
				var nb: Vector2i = c + dir
				if nb.x >= cols or nb.y >= rows:
					continue
				var ca: Vector3 = centers[c]
				var cb: Vector3 = centers[nb]
				var mx := (ca.x + cb.x) * 0.5
				var mz := (ca.z + cb.z) * 0.5
				var my := float(world.call("_height", mx, mz))
				var linked: bool = (links.get(c, []) as Array).has(nb)
				var clear := _probe_clear(Vector3(mx, my + 0.9, mz), 0.42, [])
				if linked and not clear:
					problems.append("open passage %s <-> %s is blocked by a wall" % [str(c), str(nb)])
				elif not linked and clear:
					problems.append("no wall between unlinked cells %s and %s" % [str(c), str(nb)])
	for raw_open in [Vector2(12.2, -30.0), Vector2(13.0, -30.0), Vector2(49.4, -30.0), Vector2(50.0, -30.0)]:
		var op: Vector2 = raw_open
		var oy := float(world.call("_height", op.x, op.y))
		if not _probe_clear(Vector3(op.x, oy + 0.9, op.y), 0.42, []):
			problems.append("maze mouth / gatehouse opening at %s is blocked" % str(op))
	for side in [-1.0, 1.0]:
		var pz: float = -30.0 + float(side) * 3.55
		var py := float(world.call("_height", 50.4, pz)) + 1.0
		if _probe_clear(Vector3(50.4, py, pz), 0.42, []):
			problems.append("gatehouse pillar at z=%.2f has no collider" % pz)
	return problems

# ---------------------------------------------------------------------------
# Grounding + environment sweep over realm arrivals and wild sub-locations
# ---------------------------------------------------------------------------

func _grounding_sweep() -> void:
	var sigils: Array = RegionAtlas.REGION_ORDER.slice(0, 9)
	var edge_count := 0
	var grounded_arrivals := 0
	var arrival_problems: Array = []
	for raw_rid in RegionAtlas.REGION_ORDER:
		var rid := str(raw_rid)
		for raw_from in RegionAtlas.routes(rid):
			var from_id := str(raw_from)
			edge_count += 1
			var extra := {"arrival": _arrival(from_id, rid, from_id, "city", rid, "city")}
			var world := await _load_world(100, sigils, rid, "city", extra, 0, 24)
			var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
			var ok := world != null and str(world.get("region_id")) == rid and str(world.get("sub_location")) == "city" and hero != null and _hero_grounded(rid, "arrival from %s" % from_id)
			if not ok:
				arrival_problems.append("%s <- %s: ungrounded or wrong scene" % [rid, from_id])
				continue
			var expect := RegionAtlas.gate_position(rid, from_id) * 0.88
			var off := Vector2(hero.global_position.x - expect.x, hero.global_position.z - expect.z).length()
			if off > 2.5:
				arrival_problems.append("%s <- %s: landed %.1fm from expected (%.1f, %.1f) at %s" % [rid, from_id, off, expect.x, expect.z, str(hero.global_position)])
				continue
			grounded_arrivals += 1
	_check(edge_count == 32, "route graph has 32 directed realm arrivals (%d)" % edge_count)
	_check(grounded_arrivals == edge_count, "hero lands grounded beside the matching waygate for all %d directed realm arrivals (%d ok)" % [edge_count, grounded_arrivals])
	if not arrival_problems.is_empty():
		print("  arrival problems: ", arrival_problems.slice(0, 10))

	var wild_count := 0
	var wild_ok := 0
	var wild_problems: Array = []
	for raw_rid in RegionAtlas.REGION_ORDER:
		var rid := str(raw_rid)
		var profile := RegionAtlas.profile(rid)
		for sub in ["field", "depths", "sanctuary"]:
			wild_count += 1
			var from_sub := "city" if sub == "field" else "field"
			var from_key := RegionAtlas.destination_key(rid, from_sub)
			var to_key := RegionAtlas.destination_key(rid, sub)
			var extra := {"arrival": _arrival(from_key, to_key, rid, from_sub, rid, sub)}
			var world := await _load_world(100, sigils, rid, sub, extra, 0, 24)
			var label := "%s:%s via %s" % [rid, sub, from_sub]
			if world == null or str(world.get("region_id")) != rid or str(world.get("sub_location")) != sub:
				wild_problems.append("%s: wrong scene loaded" % label)
				continue
			var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
			var ok := hero != null and _hero_grounded(rid, label)
			if not ok:
				wild_problems.append("%s: hero not grounded" % label)
				continue
			var expect := RegionAtlas.sub_gate_position(sub, from_sub) * 0.88
			var off := Vector2(hero.global_position.x - expect.x, hero.global_position.z - expect.z).length()
			if off > 2.5:
				wild_problems.append("%s: landed %.1fm from expected gate (%.1f, %.1f) at %s" % [label, off, expect.x, expect.z, str(hero.global_position)])
				ok = false
			var portals := get_tree().get_nodes_in_group("region_portal")
			if portals.size() != RegionAtlas.sub_routes(sub).size():
				wild_problems.append("%s: %d portals, expected %d" % [label, portals.size(), RegionAtlas.sub_routes(sub).size()])
				ok = false
			var gather_n := 0
			var dungeon_n := 0
			for pt in get_tree().get_nodes_in_group("regional_point"):
				match str(pt.get("point_kind")):
					"gather":
						gather_n += 1
					"dungeon":
						dungeon_n += 1
			match sub:
				"field":
					if gather_n < 10 or dungeon_n != 0:
						wild_problems.append("%s: field content gather=%d dungeons=%d" % [label, gather_n, dungeon_n])
						ok = false
				"depths":
					var elite_n := 0
					for m in get_tree().get_nodes_in_group("enemy"):
						if m.has_meta("regional_elite"):
							elite_n += 1
					if dungeon_n != 2 or elite_n != 1:
						wild_problems.append("%s: depths content dungeons=%d elites=%d" % [label, dungeon_n, elite_n])
						ok = false
				"sanctuary":
					var bosses := get_tree().get_nodes_in_group("enemy_boss")
					var boss_ok := bosses.size() == 1 and str((bosses[0] as Node).get("variant")) == str(profile.get("colossal", ""))
					var maze_ok := not (world.call("sanctuary_maze_info") as Dictionary).is_empty()
					var no_soul := get_tree().get_nodes_in_group("guardian_soul").is_empty()
					if not (boss_ok and maze_ok and no_soul):
						wild_problems.append("%s: sanctuary content guardian=%s maze=%s soul_spawned=%s" % [label, str(boss_ok), str(maze_ok), str(not no_soul)])
						ok = false
			var env := world.get_node_or_null("RegionEnvironment")
			var env_ok := env != null and env.has_method("env_summary")
			if env_ok:
				var summary: Dictionary = env.call("env_summary")
				env_ok = str(summary.get("id", "")) == rid and str(summary.get("name", "")) != "" and str(summary.get("mechanic", "")) != ""
			if not env_ok:
				wild_problems.append("%s: environment summary incomplete" % label)
				ok = false
			if ok:
				wild_ok += 1
	_check(wild_count == 30, "wild sweep loads 30 realm sub-locations (%d)" % wild_count)
	_check(wild_ok == 30, "all 30 wild sub-location loads land grounded at their arrival gate with the right portals and content (%d / 30)" % wild_ok)
	if not wild_problems.is_empty():
		print("  wild problems: ", wild_problems.slice(0, 10))

func _env_check(region_id: String, label: String) -> bool:
	var world := get_tree().get_first_node_in_group("regional_world")
	if world == null:
		return false
	var env := world.get_node_or_null("RegionEnvironment")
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

func _probe_clear(point: Vector3, radius := 0.42, exclude: Array = []) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	params.shape = sphere
	params.transform = Transform3D(Basis(), point)
	params.collision_mask = 1
	params.exclude = exclude
	var hits := get_tree().root.world_3d.direct_space_state.intersect_shape(params, 8)
	return hits.is_empty()

# ---------------------------------------------------------------------------
# Save/load helpers
# ---------------------------------------------------------------------------

func _arrival(from_key: String, to_key: String, from_region: String, from_sub: String, to_region: String, to_sub: String) -> Dictionary:
	return {
		"from": from_key, "to": to_key, "from_key": from_key, "to_key": to_key,
		"from_region": from_region, "from_sub": from_sub,
		"to_region": to_region, "to_sub": to_sub,
	}

func _fresh_run(level: int, sigils: Array, region := "hearthmere", sub := "city", extra_world := {}, gold := 0) -> void:
	SaveManager.start_new_game("knight", "Tester")
	var data: Dictionary = SaveManager.active_data
	data["level"] = level
	data["xp"] = 0.0
	if gold > 0:
		data["gold"] = gold
	data["realms"] = {"current": region, "sub": sub, "visited": [region]}
	var world: Dictionary = data["world_progress"]
	world["sigils"] = sigils.duplicate()
	world["arrival"] = {}
	for key in extra_world.keys():
		world[key] = extra_world[key]
	SaveManager.write_save_file()

func _load_world(level: int, sigils: Array, region := "hearthmere", sub := "city", extra_world := {}, gold := 0, frames := 30) -> Node:
	_fresh_run(level, sigils, region, sub, extra_world, gold)
	var err := get_tree().change_scene_to_file("res://scenes/world/regional_map.tscn")
	if err != OK:
		print("  scene change failed with error %d" % err)
	await _physics_frames(frames)
	return get_tree().get_first_node_in_group("regional_world")

func _world_kills(rid: String) -> int:
	var data: Dictionary = SaveManager.active_data
	var world: Dictionary = data.get("world_progress", {})
	var kills: Dictionary = world.get("kills", {})
	return int(kills.get(rid, 0))

func _physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _finish() -> void:
	SaveManager.clear_save()
	if _failures == 0:
		print("REGIONAL WORLD SMOKE OK -- all checks passed")
		get_tree().quit(0)
	else:
		print("REGIONAL WORLD SMOKE FAILED -- %d failures" % _failures)
		get_tree().quit(1)
