extends Node

## Shared world progression, portal travel, regional bosses, loot/gathering
## inventory, daily guild contracts and the regional forge. All state lives in
## the active run under `world_progress` / `realms` so travel and continue agree.

const BOSS_VARIANTS := [
	# Sigil Sanctuary colossals (ten): one colossal guardian per realm.
	"briar_colossus", "harvest_colossus", "tide_colossus", "root_colossus", "watch_colossus",
	"frost_colossus", "inferno_colossus", "barrow_colossus", "storm_colossus", "crown_colossus",
	# Regional bosses (twelve)
	"briar_warden", "harvest_tyrant", "moon_tide_wraith", "elder_briar", "dead_king", "ember_tyrant",
	"rimebound_reliquary", "barrow_king", "blueglass_leviathan", "glass_pharaoh", "stormward_colossus", "ashen_sovereign",
	# Regional elites and dungeon wardens (twelve)
	"lantern_revenant", "threshing_reaper", "wreckers_gale", "rootbound_knight", "oathless_captain", "cinder_colossus",
	"rootbound_acolyte", "cairn_champion", "glacier_wraith", "dune_tyrant", "storm_acolyte", "crown_herald",
	# Legacy dungeon names kept for old saves
	"grave_knight", "frost_wraith", "hollow_acolyte",
]
const CONTRACT_KINDS := ["hunt", "gather", "explore", "delve", "elite", "portal", "treasure", "defense"]
const CONTRACTS_PER_REGION := 3
const WORLD_LOOT := preload("res://scenes/world/world_loot.gd")

var _ui_layer: CanvasLayer
var _panel: PanelContainer
var _body: VBoxContainer
var _current_board_region := ""
var _forge_layer: CanvasLayer
var _forge_list: VBoxContainer
var _forge_region := ""
var _traveling := false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect

func _data() -> Dictionary:
	var save := get_node_or_null("/root/SaveManager")
	if save == null or not bool(save.call("active_exists")):
		return {}
	var value: Variant = save.get("active_data")
	return value if value is Dictionary else {}

func _world_data() -> Dictionary:
	return _data().get("world_progress", {})

func _save(patch: Dictionary) -> void:
	var save := get_node_or_null("/root/SaveManager")
	if save != null and bool(save.call("active_exists")):
		save.call("save_progress", patch)

func player_level() -> int:
	return int(_data().get("level", 1))

func current_region() -> String:
	var realms: Dictionary = _data().get("realms", {})
	var current := str(realms.get("current", "hearthmere"))
	if not RegionAtlas.is_active_realm(current):
		current = "hearthmere"
	return current

func current_sub() -> String:
	var realms: Dictionary = _data().get("realms", {})
	var sub := str(realms.get("sub", "city"))
	return sub if RegionAtlas.is_sub_location(sub) else "city"

func current_destination() -> String:
	return RegionAtlas.destination_key(current_region(), current_sub())

func has_discovery(region_id: String, point_id: String) -> bool:
	var discoveries: Dictionary = _world_data().get("discoveries", {})
	var points: Array = discoveries.get(region_id, [])
	return points.has(point_id)

func discoveries(region_id: String) -> Array:
	var found: Dictionary = _world_data().get("discoveries", {})
	return found.get(region_id, [])

func landmark_count(region_id: String) -> int:
	var count := 0
	for item in RegionAtlas.profile(region_id).get("landmarks", []):
		if has_discovery(region_id, str(item[0])):
			count += 1
	return count

## Ten realms run on one ten-level band each. Realm 1 is always open; every
## later realm needs its level band plus the Sigil item of the realm before it.
## The Sigil item is only granted by touching the fallen guardian's soul in
## that realm's Sigil Sanctuary — waygates never unlock for free.
func has_sigil(region_id: String) -> bool:
	var sigils: Variant = _world_data().get("sigils", [])
	return sigils is Array and (sigils as Array).has(region_id)

func sigils() -> Array:
	var sigils_data: Variant = _world_data().get("sigils", [])
	return sigils_data if sigils_data is Array else []

func grant_sigil(region_id: String) -> bool:
	if not RegionAtlas.is_active_realm(region_id) or has_sigil(region_id):
		return false
	var world := _world_data().duplicate(true)
	var list: Array = world.get("sigils", [])
	list.append(region_id)
	world["sigils"] = list
	_save({"world_progress": world})
	var profile := RegionAtlas.profile(region_id)
	_toast("Received the Sigil of %s." % str(profile.get("name", region_id)))
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null:
		if hud.has_method("add_sigil_item"):
			hud.call("add_sigil_item", region_id)
		if hud.has_method("_refresh_quest"):
			hud.call("_refresh_quest")
		if hud.has_method("_play_sfx"):
			hud.call("_play_sfx", "quest")
	return true

## Called when the hero touches/speaks to the fallen guardian's soul in the
## sanctuary. Requires the colossal guardian to have been defeated first.
func claim_realm_sigil(region_id: String) -> bool:
	if not RegionAtlas.is_active_realm(region_id) or has_sigil(region_id):
		return false
	if not defeated_bosses().has(region_id):
		return false
	return grant_sigil(region_id)

func is_unlocked(region_id: String) -> bool:
	if not RegionAtlas.is_active_realm(region_id):
		return false
	var idx := RegionAtlas.realm_index(region_id)
	if idx <= 0:
		return true
	var band := RegionAtlas.realm_band(region_id)
	if player_level() < band.x:
		return false
	var prev := str(RegionAtlas.REGION_ORDER[idx - 1])
	return has_sigil(prev)

func travel_requirement(region_id: String) -> String:
	if not RegionAtlas.is_active_realm(region_id):
		return "That road is lost to the mists."
	var idx := RegionAtlas.realm_index(region_id)
	if idx <= 0:
		return ""
	var band := RegionAtlas.realm_band(region_id)
	if player_level() < band.x:
		return "Requires level %d." % band.x
	var prev := str(RegionAtlas.REGION_ORDER[idx - 1])
	if not has_sigil(prev):
		return "Requires the Sigil of %s (slay its sanctuary guardian and touch its soul)." % str(RegionAtlas.profile(prev).get("name", prev))
	return ""

## Sanctuary access is earned: the realm's waystone, elite, three landmarks
## and main dungeon must all be done first (or its guardian already defeated).
func sub_unlocked(region_id: String, sub: String) -> bool:
	if not RegionAtlas.is_sub_location(sub):
		return false
	if not is_unlocked(region_id):
		return false
	if sub == "sanctuary":
		return is_boss_ready(region_id) or defeated_bosses().has(region_id)
	return true

func sub_requirement(region_id: String, sub: String) -> String:
	if not RegionAtlas.is_sub_location(sub):
		return "No such place."
	if not is_unlocked(region_id):
		return travel_requirement(region_id)
	if sub == "sanctuary" and not sub_unlocked(region_id, sub):
		return "The Sigil Sanctuary opens once the realm is prepared: " + boss_ready_text(region_id)
	return ""

## Destination may be a realm id ("furrows" → its Main City), a realm plus
## sub-location ("furrows:depths"), or a bare sub-location of the context realm
## ("depths"). Sub-location routes are local; realm routes only join Main Cities.
func can_travel(destination: String, from_region := "", from_sub := "") -> bool:
	var src_region := from_region if not from_region.is_empty() else current_region()
	if not RegionAtlas.is_active_realm(src_region):
		return false
	var dest := RegionAtlas.parse_destination(destination, src_region)
	var d_region := str(dest.get("region", ""))
	var d_sub := str(dest.get("sub", "city"))
	if not RegionAtlas.is_active_realm(d_region):
		return false
	if not is_unlocked(d_region):
		return false
	var s_sub := from_sub
	if s_sub.is_empty():
		s_sub = current_sub() if src_region == current_region() else "city"
	if not RegionAtlas.is_sub_location(s_sub):
		s_sub = "city"
	if src_region == d_region:
		if s_sub == d_sub:
			return false
		if not RegionAtlas.sub_routes(s_sub).has(d_sub):
			return false
		return sub_unlocked(d_region, d_sub)
	if s_sub != "city" or d_sub != "city":
		return false
	return RegionAtlas.routes(src_region).has(d_region)

## Called by a physical portal. Validates route + unlock rules, marks the
## destination as current and stores the arrival so the new scene places the
## hero beside the matching return portal.
func try_travel(destination: String, from_region := "", from_sub := "") -> bool:
	if _traveling:
		return false
	var src_region := from_region if not from_region.is_empty() else current_region()
	var dest := RegionAtlas.parse_destination(destination, src_region)
	var d_region := str(dest.get("region", ""))
	var d_sub := str(dest.get("sub", "city"))
	var s_sub := from_sub
	if s_sub.is_empty():
		s_sub = current_sub() if src_region == current_region() else "city"
	if src_region == d_region and s_sub == d_sub:
		_toast("You are already here.")
		return false
	if not can_travel(destination, src_region, s_sub):
		var reason := ""
		if not RegionAtlas.is_active_realm(d_region) or not is_unlocked(d_region):
			reason = travel_requirement(d_region)
		elif src_region == d_region:
			reason = sub_requirement(d_region, d_sub)
		_toast(reason if not reason.is_empty() else "No waygate links these places.")
		return false
	_traveling = true
	var data := _data()
	var realms: Dictionary = data.get("realms", {}).duplicate(true)
	realms["current"] = d_region
	realms["sub"] = d_sub
	var visited: Array = realms.get("visited", [])
	if not visited.has(d_region):
		visited.append(d_region)
	realms["visited"] = visited
	var source_key := RegionAtlas.destination_key(src_region, s_sub)
	var dest_key := RegionAtlas.destination_key(d_region, d_sub)
	var world := _world_data().duplicate(true)
	world["arrival"] = {
		"from": src_region if src_region != d_region else source_key,
		"to": dest_key,
		"from_key": source_key,
		"to_key": dest_key,
		"from_region": src_region,
		"from_sub": s_sub,
		"to_region": d_region,
		"to_sub": d_sub,
	}
	record_waygate_use(src_region, d_region if src_region != d_region else d_sub)
	_save({"realms": realms, "world_progress": world})
	_travel_fade(dest_key)
	return true

func arrival_from() -> String:
	var arrival: Dictionary = _world_data().get("arrival", {})
	if not str(arrival.get("to", "")).is_empty():
		var parsed_to := RegionAtlas.parse_destination(str(arrival.get("to", "")))
		if str(parsed_to.get("region", "")) == current_region() and str(parsed_to.get("sub", "city")) == current_sub():
			return str(arrival.get("from_region", arrival.get("from", "")))
		# Legacy saves stored the bare realm name.
		if str(arrival.get("to", "")) == current_region() and current_sub() == "city":
			return str(arrival.get("from", ""))
	return ""

## Full arrival source key ("furrows" or "furrows:field") for the loaded
## destination, or "" when the hero woke here without travelling.
func arrival_source_key() -> String:
	var arrival: Dictionary = _world_data().get("arrival", {})
	var to_key := str(arrival.get("to_key", arrival.get("to", "")))
	var here := current_destination()
	if to_key == here:
		var from_key := str(arrival.get("from_key", arrival.get("from", "")))
		if not from_key.is_empty() and from_key != here:
			return from_key
	return ""

func _arrival_position(region: String, from_region: String) -> Vector3:
	if from_region.is_empty():
		return Vector3(0.0, 0.0, 10.0)
	return RegionAtlas.gate_position(region, from_region) * 0.90

func _travel_fade(destination: String) -> void:
	var hud_cue := get_tree().get_first_node_in_group("hud")
	if hud_cue != null and hud_cue.has_method("play_world_sfx"):
		hud_cue.call("play_world_sfx", "portal")
	# Reuse a single overlay if a previous fade is still being torn down.
	if _fade_layer != null and is_instance_valid(_fade_layer):
		_fade_layer.queue_free()
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 120
	add_child(_fade_layer)
	var rect := ColorRect.new()
	rect.color = Color(0.02, 0.025, 0.02, 0.0)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(rect)
	_fade_rect = rect
	var tween := create_tween()
	tween.tween_property(rect, "color:a", 1.0, 0.28)
	await tween.finished
	if not is_inside_tree():
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("_save_run"):
		hud.call("_save_run")
	var err := get_tree().change_scene_to_file("res://scenes/world/regional_map.tscn")
	if err != OK:
		push_error("RegionProgression: could not load regional map (%s)" % error_string(err))
	# change_scene_to_file swaps the scene at the end of this frame; wait for
	# the new world to be built before lifting the black curtain.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if _fade_rect != null and is_instance_valid(_fade_rect):
		var clear := create_tween()
		clear.tween_property(_fade_rect, "color:a", 0.0, 0.42)
		await clear.finished
	if _fade_layer != null and is_instance_valid(_fade_layer):
		_fade_layer.queue_free()
	_fade_layer = null
	_fade_rect = null
	_traveling = false

func defeated_bosses() -> Array:
	var entries: Variant = _world_data().get("bosses", [])
	return entries if entries is Array else []

func defeated_elites() -> Array:
	var entries: Variant = _world_data().get("elites", [])
	return entries if entries is Array else []

func cleared_dungeons(region_id: String) -> Array:
	var entries: Dictionary = _world_data().get("dungeons", {})
	return entries.get(region_id, [])

func unlocked_keys() -> Array:
	var entries: Variant = _world_data().get("keys", [])
	return entries if entries is Array else []

func waystone_lit(region_id: String) -> bool:
	return has_discovery(region_id, "waystone")

func is_boss_ready(region_id: String) -> bool:
	return waystone_lit(region_id) \
		and defeated_elites().has(region_id) \
		and landmark_count(region_id) >= 3 \
		and cleared_dungeons(region_id).size() >= 1

func boss_ready_text(region_id: String) -> String:
	var parts: Array[String] = []
	if not waystone_lit(region_id): parts.append("light the regional waystone")
	if not defeated_elites().has(region_id): parts.append("defeat the regional elite")
	if landmark_count(region_id) < 3: parts.append("discover 3 landmarks (%d/3)" % landmark_count(region_id))
	if cleared_dungeons(region_id).is_empty(): parts.append("clear the main dungeon")
	if parts.is_empty(): return ""
	return "Boss rest: " + ", ".join(parts) + "."

func record_kill(region_id: String, variant: String, boss: bool) -> void:
	var world := _world_data().duplicate(true)
	var counts: Dictionary = world.get("kills", {})
	counts[region_id] = int(counts.get(region_id, 0)) + 1
	world["kills"] = counts
	if not boss:
		_bump_quest_progress(world, region_id, "kill_any", 1)
		_bump_quest_progress(world, region_id, "kill:%s" % variant, 1)
	if boss and variant == str(RegionAtlas.profile(region_id).get("colossal", "")):
		var bosses: Array = world.get("bosses", [])
		if not bosses.has(region_id):
			bosses.append(region_id)
			_trial_progress(region_id, "boss")
		world["bosses"] = bosses
	_save({"world_progress": world})
	if not boss:
		_advance_contract(region_id, "hunt", variant)
	_quest_tick(region_id)

func record_elite(region_id: String, variant: String) -> void:
	var world := _world_data().duplicate(true)
	var elites: Array = world.get("elites", [])
	if not elites.has(region_id):
		elites.append(region_id)
	world["elites"] = elites
	_save({"world_progress": world})
	_advance_contract(region_id, "elite", variant)
	_toast("Regional elite defeated. The land stirs.")
	_quest_tick(region_id)

func record_exploration(region_id: String, point_id: String) -> bool:
	var world := _world_data().duplicate(true)
	var found: Dictionary = world.get("discoveries", {})
	var region_points: Array = found.get(region_id, [])
	if region_points.has(point_id):
		return false
	region_points.append(point_id)
	found[region_id] = region_points
	world["discoveries"] = found
	_save({"world_progress": world})
	if point_id == "waystone":
		_trial_progress(region_id, "visit")
		_toast("The waystone of %s wakes. The guild records your arrival." % str(RegionAtlas.profile(region_id).get("name", region_id)))
	else:
		_advance_contract(region_id, "explore", point_id)
	_quest_tick(region_id)
	return true

func gather(region_id: String, material_id: String, amount := 1) -> void:
	var world := _world_data().duplicate(true)
	var materials: Dictionary = world.get("materials", {})
	var gained := maxi(1, amount)
	materials[material_id] = int(materials.get(material_id, 0)) + gained
	world["materials"] = materials
	_bump_quest_progress(world, region_id, "gather:%s" % material_id, gained)
	_save({"world_progress": world})
	_advance_contract(region_id, "gather", material_id, gained)
	_quest_tick(region_id)

func record_waygate_use(region_id: String, destination_id: String) -> void:
	_advance_contract(region_id, "portal", destination_id)

func record_treasure(region_id: String, cache_id: String) -> void:
	var world := _world_data().duplicate(true)
	_bump_quest_progress(world, region_id, "cache", 1)
	_save({"world_progress": world})
	_advance_contract(region_id, "treasure", cache_id)
	_quest_tick(region_id)

func record_world_event(region_id: String, event_id: String) -> void:
	_advance_contract(region_id, "defense", event_id)

func record_dungeon_clear(region_id: String, dungeon_id: String) -> void:
	var world := _world_data().duplicate(true)
	var clears: Dictionary = world.get("dungeons", {})
	var list: Array = clears.get(region_id, [])
	if not list.has(dungeon_id):
		list.append(dungeon_id)
	clears[region_id] = list
	world["dungeons"] = clears
	var def := RegionAtlas.dungeon_def(region_id, dungeon_id)
	var key_spec := str(def.get("key", ""))
	if key_spec.begins_with("sealed_key|"):
		var keys: Array = world.get("keys", [])
		if not keys.has("sealed_key"):
			keys.append("sealed_key")
			world["keys"] = keys
			_toast("Recovered the Ember Key. The sealed vaults will open to you.")
	_save({"world_progress": world})
	_advance_contract(region_id, "delve", dungeon_id)
	_trial_progress(region_id, "dungeon")
	_quest_tick(region_id)

func material_count(material_id: String) -> int:
	return int(_world_data().get("materials", {}).get(material_id, 0))

func equipped_gear_bonus() -> Dictionary:
	var totals := {"power": 0.0, "mitigation": 0.0, "health": 0.0, "mana": 0.0}
	var equipped: Dictionary = _world_data().get("equipped", {})
	for gear_id in equipped.values():
		var gear: Dictionary = WORLD_LOOT.GEAR.get(str(gear_id), {})
		var bonus: Dictionary = gear.get("bonus", {})
		for stat in totals.keys():
			totals[stat] = float(totals[stat]) + float(bonus.get(stat, 0.0))
	return totals

## Slot -> gear id map of everything the hero currently wears from the
## regional forges. Used by the forge screen to flag stronger pieces worn.
func equipped_gear() -> Dictionary:
	var equipped: Variant = _world_data().get("equipped", {})
	return (equipped as Dictionary).duplicate() if equipped is Dictionary else {}

func gear_ids_for_region(region_id: String) -> Array:
	return WORLD_LOOT.gear_for_region(loot_region_id(region_id))

func loot_region_id(region_id: String) -> String:
	return RegionAtlas.loot_region_id(region_id)

func roll_regional_materials(region_id: String, tier: int, boss: bool, rng: RandomNumberGenerator) -> Dictionary:
	var loot_region := loot_region_id(region_id)
	var payload: Dictionary = WORLD_LOOT.roll_boss_bonus(loot_region, tier, rng) if boss else WORLD_LOOT.roll_monster(loot_region, tier, rng)
	return payload.get("materials", {})

## Requirement specs: "" | "level:N" | "item:<mat>:N" | "material:<mat>:N" |
## "discovery:<region>:<id>" | "key:<key_id>" | "boss:<variant>" |
## "sealed_key|Title|Description".
func requirement_met(region_id: String, spec: String) -> bool:
	if spec.is_empty() or spec == "none":
		return true
	if spec.begins_with("sealed_key|"):
		return unlocked_keys().has("sealed_key")
	var parts := spec.split(":")
	match parts[0]:
		"level":
			return player_level() >= int(parts[1])
		"item", "material":
			return material_count(parts[1]) >= int(parts[2])
		"discovery":
			return parts.size() >= 3 and has_discovery(parts[1], parts[2])
		"key":
			return unlocked_keys().has(parts[1])
		"boss":
			# Any region whose boss is that variant, or its own defeated list.
			if parts.size() < 2: return false
			for rid in RegionAtlas.region_ids():
				var rp := RegionAtlas.profile(rid)
				if (str(rp.get("boss", "")) == parts[1] or str(rp.get("colossal", "")) == parts[1]) and defeated_bosses().has(rid):
					return true
			return false
	return true

func requirement_text(spec: String) -> String:
	if spec.is_empty() or spec == "none":
		return ""
	if spec.begins_with("sealed_key|"):
		var parts := spec.split("|")
		return "Requires %s (%s)" % [str(parts[1]) if parts.size() > 1 else "a sealed key", str(parts[2]) if parts.size() > 2 else ""]
	var parts := spec.split(":")
	match parts[0]:
		"level":
			return "Requires level %s" % str(parts[1])
		"item", "material":
			var mat := str(WORLD_LOOT.MATERIALS.get(parts[1], {}).get("name", parts[1]))
			return "Requires %s x%s" % [mat, str(parts[2])]
		"discovery":
			return "Requires a discovered place in %s" % (str(parts[1]) if parts.size() > 1 else "")
		"key":
			return "Requires a sealed key"
		"boss":
			return "Requires the fall of %s" % str(parts[1]).replace("_", " ")
	return spec

func can_enter_dungeon(region_id: String, dungeon_id: String) -> bool:
	var def := RegionAtlas.dungeon_def(region_id, dungeon_id)
	if int(def.get("level", 1)) > player_level():
		return false
	return requirement_met(region_id, str(def.get("key", "")))

func dungeon_requirement_text(region_id: String, dungeon_id: String) -> String:
	var def := RegionAtlas.dungeon_def(region_id, dungeon_id)
	if int(def.get("level", 1)) > player_level():
		return "Requires level %d" % int(def.get("level", 1))
	return requirement_text(str(def.get("key", "")))

func craft_gear(region_id: String, gear_id: String) -> bool:
	if not is_unlocked(region_id):
		return false
	var gear: Dictionary = WORLD_LOOT.GEAR.get(gear_id, {})
	if gear.is_empty() or not gear_ids_for_region(region_id).has(gear_id):
		return false
	var world := _world_data().duplicate(true)
	var materials: Dictionary = world.get("materials", {})
	var recipe: Dictionary = gear.get("materials", {})
	for material_id in recipe.keys():
		if int(materials.get(material_id, 0)) < int(recipe[material_id]):
			_toast("The forge is short on %s." % str(WORLD_LOOT.MATERIALS.get(material_id, {}).get("name", material_id)))
			return false
	var data := _data()
	var cost := int(gear.get("cost", 0))
	if int(data.get("gold", 0)) < cost:
		_toast("You need %d gold to commission %s." % [cost, gear.get("name", gear_id)])
		return false
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("can_apply_regional_gear") or not bool(hud.call("can_apply_regional_gear", cost, recipe)):
		_toast("You cannot afford the commission right now.")
		return false
	var equipped: Dictionary = world.get("equipped", {})
	var slot := str(gear.get("slot", "trinket"))
	var previous_id := str(equipped.get(slot, ""))
	if not previous_id.is_empty():
		var previous: Dictionary = WORLD_LOOT.GEAR.get(previous_id, {})
		if int(previous.get("tier", 0)) >= int(gear.get("tier", 0)):
			_toast("You already carry an equal or stronger %s." % slot)
			return false
	for material_id in recipe.keys():
		materials[material_id] = int(materials[material_id]) - int(recipe[material_id])
	world["materials"] = materials
	equipped[slot] = gear_id
	world["equipped"] = equipped
	_save({"world_progress": world})
	hud.call("apply_regional_gear", cost, recipe)
	_toast("Forged and equipped %s." % gear.get("name", gear_id))
	return true

# ---------------------------------------------------------------------------
# Daily regional contracts (3 per region)
# ---------------------------------------------------------------------------

func contracts_for(region_id: String) -> Array:
	var today := Time.get_date_string_from_system()
	var contracts: Dictionary = _world_data().get("contracts", {})
	var saved: Variant = contracts.get(region_id, null)
	if saved is Array and (saved as Array).size() == CONTRACTS_PER_REGION and not (saved as Array).is_empty() and str((saved as Array)[0].get("day", "")) == today:
		return saved
	if saved is Dictionary and str((saved as Dictionary).get("day", "")) == today:
		# Migrate the old single-contract save shape into the 3-slot board.
		var migrated: Array = [saved]
		for i in CONTRACTS_PER_REGION - 1:
			migrated.append(_roll_contract(region_id, i, today))
		_store_contracts(region_id, migrated)
		return migrated
	var fresh: Array = []
	for i in CONTRACTS_PER_REGION:
		fresh.append(_roll_contract(region_id, i, today))
	_store_contracts(region_id, fresh)
	return fresh

func _store_contracts(region_id: String, list: Array) -> void:
	var world := _world_data().duplicate(true)
	var contracts: Dictionary = world.get("contracts", {})
	contracts[region_id] = list
	world["contracts"] = contracts
	_save({"world_progress": world})

func _roll_contract(region_id: String, slot: int, today: String) -> Dictionary:
	var profile := RegionAtlas.profile(region_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(hash("%s|%s|%d|%s|v2" % [today, region_id, slot, int(profile.get("seed", 1))]))
	var kind: String = str(CONTRACT_KINDS[(slot * 3 + rng.randi_range(0, 2)) % CONTRACT_KINDS.size()])
	if slot == 0 and kind == "delve": kind = "hunt"
	var amount := rng.randi_range(3, 7)
	var target := ""
	var title := ""
	var description := ""
	match kind:
		"hunt":
			var mons: Array = profile.get("monsters", ["mossling"])
			target = str(mons[rng.randi_range(0, mons.size() - 1)])
			title = "Thin the %s packs" % target.replace("_", " ")
			description = "Hunt %d %s in %s." % [amount, target.replace("_", " "), profile.get("name", region_id)]
		"gather":
			var stock: Array = profile.get("materials", ["hearth_herb"])
			target = str(stock[rng.randi_range(0, stock.size() - 1)])
			amount = rng.randi_range(2, 5)
			description = "Gather %d %s." % [amount, str(WORLD_LOOT.MATERIALS.get(target, {}).get("name", target.replace("_", " ")))]
			title = "A field harvest"
		"explore":
			amount = 2
			target = "landmark"
			title = "Chart the old paths"
			description = "Find %d landmarks in %s." % [amount, profile.get("name", region_id)]
		"delve":
			amount = 1
			target = "dungeon"
			title = "Map the depths"
			description = "Clear a dungeon in %s." % profile.get("name", region_id)
		"elite":
			amount = 1
			target = str(profile.get("elite", "briar_warden"))
			title = "Elite bounty: %s" % str(profile.get("elite_name", target)).replace("_", " ")
			description = "Defeat %s." % str(profile.get("elite_name", target))
		"portal":
			var open_routes: Array = []
			for route_id in RegionAtlas.routes(region_id):
				open_routes.append(str(route_id))
			target = str(open_routes[rng.randi_range(0, open_routes.size() - 1)])
			title = "Carry the waystone"
			description = "Travel through the physical waygate to %s." % str(RegionAtlas.profile(target).get("name", target))
		"treasure":
			amount = 1
			target = "cache"
			title = "Find the lost cache"
			description = "Open a concealed regional treasure cache."
		"defense":
			amount = 1
			target = "rift_surge"
			title = "Answer the field alarm"
			description = "Defeat every creature in a roaming rift surge."
	return {
		"day": today, "kind": kind, "target": target, "title": title,
		"description": description, "required": amount, "progress": 0,
		"accepted": false, "complete": false, "claimed": false,
		"xp": 130 + int(profile.get("level", 1)) * 55 + slot * 25,
		"gold": 50 + int(profile.get("level", 1)) * 18 + slot * 10,
	}

func contract_for(region_id: String) -> Dictionary:
	var list := contracts_for(region_id)
	return list[0] if not list.is_empty() else {}

func accept_contract(region_id: String, slot := 0) -> bool:
	var list := contracts_for(region_id).duplicate(true)
	if slot < 0 or slot >= list.size():
		return false
	if bool(list[slot].get("accepted", false)):
		return false
	list[slot]["accepted"] = true
	_store_contracts(region_id, list)
	return true

func claim_contract(region_id: String, slot := 0) -> bool:
	var list := contracts_for(region_id).duplicate(true)
	if slot < 0 or slot >= list.size():
		return false
	var contract: Dictionary = list[slot]
	if not bool(contract.get("complete", false)) or bool(contract.get("claimed", false)):
		return false
	contract["claimed"] = true
	_store_contracts(region_id, list)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("grant_realm_boon"):
		hud.call("grant_realm_boon", "Guild contract", int(contract.get("gold", 0)), float(contract.get("xp", 0)), 0.08, true)
	return true

func _advance_contract(region_id: String, kind: String, target: String, increment := 1) -> void:
	var list := contracts_for(region_id).duplicate(true)
	var changed := false
	for slot in list.size():
		var contract: Dictionary = list[slot]
		if not bool(contract.get("accepted", false)) or bool(contract.get("complete", false)):
			continue
		var contract_kind := str(contract.get("kind", ""))
		var wanted := str(contract.get("target", ""))
		var matches := contract_kind == kind and (kind == "delve" or kind == "treasure" or kind == "defense" or wanted == target)
		if contract_kind == "elite" and kind == "elite" and wanted == target:
			matches = true
		if not matches:
			continue
		contract["progress"] = mini(int(contract.get("required", 1)), int(contract.get("progress", 0)) + maxi(1, increment))
		contract["complete"] = int(contract["progress"]) >= int(contract.get("required", 1))
		list[slot] = contract
		changed = true
		if bool(contract["complete"]):
			_toast("Contract complete: %s. Claim it at the guild board." % str(contract.get("title", "Bounty")))
	if changed:
		_store_contracts(region_id, list)

func mark_dungeon_clear(region_id: String) -> void:
	_advance_contract(region_id, "delve", "dungeon")

# ---------------------------------------------------------------------------
# Regional trials: visit (light waystone) -> clear main dungeon -> defeat boss
# ---------------------------------------------------------------------------

func _trial_progress(region_id: String, step: String) -> void:
	var world := _world_data().duplicate(true)
	var trials: Dictionary = world.get("trials", {})
	var trial: Dictionary = trials.get(region_id, {"visit": false, "dungeon": false, "boss": false, "claimed": false})
	trial[step] = true
	var done := bool(trial.get("visit", false)) and bool(trial.get("dungeon", false)) and bool(trial.get("boss", false))
	if done and not bool(trial.get("claimed", false)):
		trial["claimed"] = true
		trials[region_id] = trial
		world["trials"] = trials
		_save({"world_progress": world})
		var level := int(RegionAtlas.profile(region_id).get("level", 1))
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("grant_realm_boon"):
			hud.call("grant_realm_boon", "%s Trial complete" % str(RegionAtlas.profile(region_id).get("name", region_id)), 180 + level * 30, 320.0 + level * 80.0, 0.35, true)
		_toast("Regional trial complete! The guild grants a rich boon.")
		return
	trials[region_id] = trial
	world["trials"] = trials
	_save({"world_progress": world})

func trial_state(region_id: String) -> Dictionary:
	var trials: Dictionary = _world_data().get("trials", {})
	return trials.get(region_id, {"visit": false, "dungeon": false, "boss": false, "claimed": false})

# ---------------------------------------------------------------------------
# Realm questlines: every realm has a main quest (guildmaster) and a side
# quest (quartermaster). Main progress is derived from real realm state
# (waystone, landmarks, dungeon, elite, guardian) and side progress from the
# confirmed kill / gather counters in `world_progress.quest_progress`.
# ---------------------------------------------------------------------------

const REALM_TRACKS := ["main", "side"]
const SIDE_KILL_REQUIRED := 6
const SIDE_GATHER_REQUIRED := 3

func _bump_quest_progress(world: Dictionary, region_id: String, key: String, amount: int) -> void:
	var qp: Dictionary = world.get("quest_progress", {})
	var rc: Dictionary = qp.get(region_id, {})
	rc[key] = int(rc.get(key, 0)) + maxi(1, amount)
	qp[region_id] = rc
	world["quest_progress"] = qp

func quest_counter(region_id: String, key: String) -> int:
	var qp: Dictionary = _world_data().get("quest_progress", {})
	var rc: Dictionary = qp.get(region_id, {})
	return int(rc.get(key, 0))

func _realm_q_state(region_id: String, track: String) -> Dictionary:
	var rq: Variant = _world_data().get("realm_quests", {})
	if not (rq is Dictionary):
		return {}
	var reg: Variant = (rq as Dictionary).get(region_id, {})
	if not (reg is Dictionary):
		return {}
	var state: Variant = (reg as Dictionary).get(track, {})
	return state if state is Dictionary else {}

func _realm_q_store(region_id: String, track: String, state: Dictionary) -> void:
	var world := _world_data().duplicate(true)
	var rq: Dictionary = world.get("realm_quests", {})
	var reg: Dictionary = rq.get(region_id, {})
	reg[track] = state
	rq[region_id] = reg
	world["realm_quests"] = rq
	_save({"world_progress": world})

## Full read-only view of one realm quest for the HUD, journal and dialogue.
func realm_quest_view(region_id: String, track: String) -> Dictionary:
	if not RegionAtlas.is_active_realm(region_id):
		region_id = "hearthmere"
	if not REALM_TRACKS.has(track):
		track = "main"
	var profile := RegionAtlas.profile(region_id)
	var q := RealmLore.quest(region_id, track)
	var state := _realm_q_state(region_id, track)
	var accepted := bool(state.get("accepted", false))
	var claimed := bool(state.get("claimed", false))
	var steps: Array = []
	var progress_count := 0
	var progress_max := 1
	if track == "main":
		var landmark_n := mini(landmark_count(region_id), 3)
		var texts: Array = q.get("steps", [])
		var done_flags := [
			waystone_lit(region_id),
			landmark_count(region_id) >= 3,
			not cleared_dungeons(region_id).is_empty(),
			defeated_elites().has(region_id),
			defeated_bosses().has(region_id),
		]
		var rites_done := 0
		for i in 5:
			var done := bool(done_flags[i])
			if done:
				rites_done += 1
			var text := str(texts[i]) if i < texts.size() else "Realm rite %d" % (i + 1)
			if i == 1 and not done:
				text += "   %d / 3" % landmark_n
			steps.append({"text": text, "done": done})
		progress_count = rites_done
		progress_max = 5
	else:
		var monsters: Array = profile.get("monsters", ["mossling"])
		var mats: Array = profile.get("materials", ["hearth_herb"])
		var kill_variant := str(monsters[0]) if not monsters.is_empty() else "mossling"
		var material_id := str(mats[0]) if not mats.is_empty() else "hearth_herb"
		var kills := mini(quest_counter(region_id, "kill:%s" % kill_variant), SIDE_KILL_REQUIRED)
		var gathered := mini(quest_counter(region_id, "gather:%s" % material_id), SIDE_GATHER_REQUIRED)
		var variant_name := str(Bestiary.def(kill_variant).get("name", kill_variant.replace("_", " ")))
		var mat_name := str(WORLD_LOOT.MATERIALS.get(material_id, {}).get("name", material_id.replace("_", " ")))
		steps.append({"text": "Cull %s in the wild   %d / %d" % [variant_name, kills, SIDE_KILL_REQUIRED], "done": kills >= SIDE_KILL_REQUIRED})
		steps.append({"text": "Gather %s for the quartermaster   %d / %d" % [mat_name, gathered, SIDE_GATHER_REQUIRED], "done": gathered >= SIDE_GATHER_REQUIRED})
		progress_count = kills + gathered
		progress_max = SIDE_KILL_REQUIRED + SIDE_GATHER_REQUIRED
	var complete := not steps.is_empty()
	for step in steps:
		if not bool((step as Dictionary).get("done", false)):
			complete = false
			break
	var status := "offer"
	if claimed:
		status = "done"
	elif accepted and complete:
		status = "ready"
	elif accepted:
		status = "active"
	elif complete:
		# Every rite already stands; the giver still offers the reward claim.
		status = "offer"
	var giver_role := RealmLore.giver_role(track)
	var lore_realm := RealmLore.realm(region_id)
	var gold := int(lore_realm.get("reward_main_gold" if track == "main" else "reward_side_gold", 0))
	var xp := float(lore_realm.get("reward_main_xp" if track == "main" else "reward_side_xp", 0.0))
	return {
		"region": region_id, "track": track,
		"title": str(q.get("title", "Realm Quest")), "chapter": str(q.get("chapter", "")),
		"summary": str(q.get("summary", "")), "epithet": RealmLore.epithet(region_id),
		"giver_role": giver_role, "giver_name": RealmLore.role_name(region_id, giver_role),
		"accepted": accepted, "complete": complete, "claimed": claimed, "status": status,
		"steps": steps, "steps_done": progress_count if track == "main" else (1 if complete else 0),
		"steps_total": steps.size() if track == "main" else 2,
		"progress": progress_count, "max": progress_max,
		"reward_gold": gold, "reward_xp": xp,
		"offer": str(q.get("offer", "")), "active": str(q.get("active", "")),
		"ready": str(q.get("ready", "")), "done": str(q.get("done", "")),
	}

func accept_realm_quest(region_id: String, track: String) -> bool:
	if not RegionAtlas.is_active_realm(region_id) or not REALM_TRACKS.has(track):
		return false
	var state := _realm_q_state(region_id, track)
	if bool(state.get("accepted", false)) or bool(state.get("claimed", false)):
		return false
	state["accepted"] = true
	_realm_q_store(region_id, track, state)
	var view := realm_quest_view(region_id, track)
	_toast("Quest accepted: %s" % str(view.get("title", "Realm quest")))
	return true

func claim_realm_quest(region_id: String, track: String) -> bool:
	var view := realm_quest_view(region_id, track)
	if not bool(view.get("accepted", false)) or not bool(view.get("complete", false)) or bool(view.get("claimed", false)):
		return false
	var state := _realm_q_state(region_id, track)
	state["accepted"] = true
	state["claimed"] = true
	_realm_q_store(region_id, track, state)
	view = realm_quest_view(region_id, track)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("grant_realm_boon"):
		hud.call("grant_realm_boon", str(view.get("title", "Realm quest")), int(view.get("reward_gold", 0)), float(view.get("reward_xp", 0.0)), 0.12, true)
	return true

func realm_quest_marker(region_id: String, role: String) -> String:
	for track in REALM_TRACKS:
		if RealmLore.giver_role(track) != role:
			continue
		var view := realm_quest_view(region_id, track)
		match str(view.get("status", "")):
			"offer":
				return "!"
			"ready":
				return "?"
		return ""
	return ""

## Called after any counter/state change that can finish a quest. Marks the
## completion toast once per quest so the player knows to return to the giver.
func _quest_tick(region_id: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	for track in REALM_TRACKS:
		var state := _realm_q_state(region_id, track)
		if not bool(state.get("accepted", false)) or bool(state.get("claimed", false)):
			continue
		var view := realm_quest_view(region_id, track)
		if bool(view.get("complete", false)) and not bool(state.get("ready_notified", false)):
			state["ready_notified"] = true
			_realm_q_store(region_id, track, state)
			_toast("Quest complete: %s.  Return to %s." % [str(view.get("title", "Quest")), str(view.get("giver_name", "the quest giver"))])
			if hud != null and hud.has_method("_play_sfx"):
				hud.call("_play_sfx", "quest")
	# Keep the quest box's progress, counters and markers in step with every
	# kill, discovery, clear, gather or elite that advances a realm quest.
	if hud != null and hud.has_method("_refresh_quest"):
		hud.call("_refresh_quest")

# ---------------------------------------------------------------------------
# Town NPCs
# ---------------------------------------------------------------------------

func talk_to_npc(region_id: String, role: String) -> void:
	var profile := RegionAtlas.profile(region_id)
	var hud := get_tree().get_first_node_in_group("hud")
	if role == "healer" or role == "innkeeper":
		record_waystone_if_needed(region_id)
	if hud != null and hud.has_method("show_realm_dialogue"):
		hud.call("show_realm_dialogue", region_id, role)
		return
	var town := str(profile.get("town", region_id))
	match role:
		"healer", "innkeeper":
			var text := "The healer of %s tends your wounds. The regional waystone hums with welcome." % town
			if hud != null:
				if hud.has_method("show_dialogue_choice_line"):
					hud.call("show_dialogue_choice_line", text)
				if hud.has_method("grant_realm_boon"):
					hud.call("grant_realm_boon", "Healer of %s" % town, 0, 0.0, 0.35)
			record_waystone_if_needed(region_id)
		"merchant", "quartermaster":
			if hud != null and hud.has_method("_open_shop"):
				hud.call("_open_shop", "mira")
		"smith", "forge":
			open_forge(region_id)
		"guildmaster":
			open_contract_board(region_id)
		"guide":
			var req := travel_requirement(region_id)
			var ready := boss_ready_text(region_id)
			var text := "%s — %s. %s" % [str(profile.get("name", region_id)), str(profile.get("subtitle", "")), ("Waygates: " + ", ".join(RegionAtlas.routes(region_id).map(func(r): return str(RegionAtlas.profile(r).get("name", r)))) + ".")]
			if not req.is_empty():
				text += " " + req
			elif not ready.is_empty():
				text += " " + ready
			else:
				text += " The Sigil Sanctuary is open at the far arena."
			if hud != null and hud.has_method("show_toast"):
				hud.call("show_toast", text, 6.0)
		_:
			var lore := _lore_line(region_id)
			if hud != null and hud.has_method("show_toast"):
				hud.call("show_toast", lore, 4.5)

func record_waystone_if_needed(region_id: String) -> void:
	if not waystone_lit(region_id):
		record_exploration(region_id, "waystone")

func _lore_line(region_id: String) -> String:
	match region_id:
		"hearthmere": return "Hearthmere keeps the last lanterns before the wild roads. Three waygates stand in its ring."
		"furrows": return "Millcross folk say the Turning Mill still grinds at night, though no hand sets it going."
		"tideglass": return "Saltmere's bell ringers listen for the Moon-Tide Bell beneath the waves."
		"whisperwood": return "The Whisperwood remembers every name spoken beneath its eaves. The fae ring remembers more."
		"greyspire": return "Northwatch was built to hold the causeway. Now its dead keep the watch."
		"cinder": return "Ashen Rest is named for those who did not wake. Mind the warm stone."
		"vault": return "The Vault's reliquaries were sealed from the inside. That is what worries scholars."
		"barrows": return "Nine kings lie beneath the Ashen Barrows. One of them is restless."
		"frostspine": return "Coldharbor's refuge has never once been taken. The glacier climbs to meet it."
		"sunscar": return "Suncleft's people gather glass after lightning storms. It holds the daylight too well."
		"skyhold": return "Cloudrest floats because the storm below refuses to let it fall."
		"crown": return "The Last Vigil watches the Hollow Throne. The Sovereign watches back."
	return "Safe roads, wayfarer."

# ---------------------------------------------------------------------------
# Guild board UI
# ---------------------------------------------------------------------------

func open_contract_board(region_id: String) -> void:
	_current_board_region = region_id
	contracts_for(region_id)
	if _ui_layer == null:
		_build_board_ui()
	_refresh_board()
	_ui_layer.visible = true
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("set_external_overlay_open"):
		hud.call("set_external_overlay_open", "guild_board", true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _refresh_board() -> void:
	for child in _body.get_children():
		child.queue_free()
	var profile := RegionAtlas.profile(_current_board_region)
	var heading := Label.new()
	heading.text = "%s GUILD BOARD  ·  %s" % [str(profile.get("town", "Wayfarer's")).to_upper(), str(profile.get("name", _current_board_region)).to_upper()]
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", Color(0.91, 0.78, 0.5))
	_body.add_child(heading)
	var trial := trial_state(_current_board_region)
	var trial_line := Label.new()
	trial_line.text = "REGIONAL TRIAL   Visit %s  ·  Dungeon %s  ·  Boss %s" % [_tick(trial.get("visit", false)), _tick(trial.get("dungeon", false)), _tick(trial.get("boss", false))]
	trial_line.add_theme_color_override("font_color", Color(0.65, 0.83, 0.72))
	_body.add_child(trial_line)
	var list := contracts_for(_current_board_region)
	for slot in list.size():
		var contract: Dictionary = list[slot]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var label := Label.new()
		label.custom_minimum_size = Vector2(560, 0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var state := "Available"
		if bool(contract.get("claimed", false)):
			state = "Completed"
		elif bool(contract.get("complete", false)):
			state = "Ready to claim"
		elif bool(contract.get("accepted", false)):
			state = "In progress %d / %d" % [int(contract.get("progress", 0)), int(contract.get("required", 1))]
		label.text = "%s\n%s  ·  %s  ·  %d XP  ·  %d gold" % [str(contract.get("title", "Contract")), str(contract.get("description", "")), state, int(contract.get("xp", 0)), int(contract.get("gold", 0))]
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		var action := Button.new()
		action.custom_minimum_size = Vector2(150, 38)
		if bool(contract.get("claimed", false)):
			action.text = "DONE"
			action.disabled = true
		elif bool(contract.get("complete", false)):
			action.text = "CLAIM REWARD"
			action.pressed.connect(_on_contract_action.bind(slot, true))
		elif bool(contract.get("accepted", false)):
			action.text = "ACCEPTED"
			action.disabled = true
		else:
			action.text = "ACCEPT"
			action.pressed.connect(_on_contract_action.bind(slot, false))
		row.add_child(action)
		_body.add_child(row)

func _tick(value: Variant) -> String:
	return "[X]" if bool(value) else "[ ]"

func _build_board_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 35
	add_child(_ui_layer)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -430
	_panel.offset_top = -260
	_panel.offset_right = 430
	_panel.offset_bottom = 260
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.05, 0.045, 0.98)
	style.border_color = Color(0.54, 0.79, 0.57)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	_panel.add_theme_stylebox_override("panel", style)
	_ui_layer.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	_panel.add_child(stack)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	stack.add_child(_body)
	var close := Button.new()
	close.text = "CLOSE BOARD"
	close.custom_minimum_size = Vector2(180, 40)
	close.pressed.connect(close_contract_board)
	stack.add_child(close)
	_ui_layer.visible = false

func _on_contract_action(slot: int, claim: bool) -> void:
	if claim:
		claim_contract(_current_board_region, slot)
	else:
		accept_contract(_current_board_region, slot)
	_refresh_board()

func close_contract_board() -> void:
	if _ui_layer == null:
		return
	_ui_layer.visible = false
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("set_external_overlay_open"):
		hud.call("set_external_overlay_open", "guild_board", false)

# ---------------------------------------------------------------------------
# Regional forge UI
# ---------------------------------------------------------------------------

func open_forge(region_id: String) -> void:
	_forge_region = region_id
	var hud_ui := get_tree().get_first_node_in_group("hud")
	if hud_ui != null and hud_ui.has_method("open_realm_forge"):
		hud_ui.call("open_realm_forge", region_id)
		return
	if _forge_layer == null:
		_build_forge_ui()
	for child in _forge_list.get_children():
		_forge_list.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = "%s  ·  REGIONAL FORGE" % str(RegionAtlas.profile(region_id).get("town", "Settlement")).to_upper()
	title.add_theme_color_override("font_color", Color(0.91, 0.73, 0.4))
	title.add_theme_font_size_override("font_size", 17)
	_forge_list.add_child(title)
	var ids := gear_ids_for_region(region_id)
	for gear_id in ids:
		var gear: Dictionary = WORLD_LOOT.GEAR.get(str(gear_id), {})
		var costs: Dictionary = gear.get("materials", {})
		var requirements: Array[String] = []
		for material_id in costs.keys():
			requirements.append("%d %s" % [int(costs[material_id]), str(WORLD_LOOT.MATERIALS.get(material_id, {}).get("name", material_id))])
		var button := Button.new()
		button.custom_minimum_size = Vector2(460.0, 56.0)
		button.text = "%s  ·  %s  ·  %d gold\n%s" % [str(gear.get("name", gear_id)), str(gear.get("slot", "gear")).to_upper(), int(gear.get("cost", 0)), "  +  ".join(requirements)]
		button.pressed.connect(_on_forge_item_pressed.bind(str(gear_id)))
		_forge_list.add_child(button)
	if ids.is_empty():
		var note := Label.new()
		note.text = "No regional patterns are recorded here yet."
		_forge_list.add_child(note)
	_forge_layer.visible = true
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("set_external_overlay_open"):
		hud.call("set_external_overlay_open", "regional_forge", true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _build_forge_ui() -> void:
	_forge_layer = CanvasLayer.new()
	_forge_layer.layer = 35
	add_child(_forge_layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -300
	panel.offset_top = -320
	panel.offset_right = 300
	panel.offset_bottom = 320
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.05, 0.045, 0.98)
	style.border_color = Color(0.72, 0.49, 0.28)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	_forge_layer.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	panel.add_child(stack)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(530, 500)
	stack.add_child(scroll)
	_forge_list = VBoxContainer.new()
	_forge_list.add_theme_constant_override("separation", 7)
	scroll.add_child(_forge_list)
	var close := Button.new()
	close.text = "CLOSE FORGE"
	close.custom_minimum_size = Vector2(180, 40)
	close.pressed.connect(close_forge)
	stack.add_child(close)
	_forge_layer.visible = false

func _on_forge_item_pressed(gear_id: String) -> void:
	if craft_gear(_forge_region, gear_id):
		open_forge(_forge_region)

func close_forge() -> void:
	if _forge_layer == null:
		return
	_forge_layer.visible = false
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("set_external_overlay_open"):
		hud.call("set_external_overlay_open", "regional_forge", false)

func _toast(message: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", message, 3.0)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	if (event as InputEventKey).keycode != KEY_ESCAPE and not (event as InputEventKey).is_action_pressed("ui_cancel"):
		return
	if _forge_layer != null and _forge_layer.visible:
		close_forge()
		get_viewport().set_input_as_handled()
	elif _ui_layer != null and _ui_layer.visible:
		close_contract_board()
		get_viewport().set_input_as_handled()
