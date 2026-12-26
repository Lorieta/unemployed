extends Node

## Bestiary smoke test: every one of the 70 region creatures (including the ten
## Sigil Sanctuary colossals) is instantiated through creature.tscn, its rig is
## built, and every attack preset in its kit is played out against a dummy
## target so planning, timelines, effect ticks and all pose animations are
## exercised headlessly.

const CREATURE := preload("res://scenes/world/creature.tscn")

class Dummy extends Node3D:
	var velocity := Vector3.ZERO
	var equipped_weapon := "sword"

var _fails := 0
var _attacks_tested := 0
var _poses_seen := {}

func _ready() -> void:
	_run()

func _fail(msg: String) -> void:
	_fails += 1
	print("FAIL: ", msg)

func _run() -> void:
	var ids: Array = Bestiary.all_ids()
	if ids.size() != 70:
		_fail("expected 70 creatures, got %d" % ids.size())
	var regions := {}
	for id in ids:
		var spec: Dictionary = Bestiary.def(String(id))
		if spec.is_empty():
			_fail("missing spec %s" % id)
			continue
		regions[String(spec.get("region", ""))] = int(regions.get(String(spec.get("region", "")), 0)) + 1
		var atk: Array = spec.get("attacks", [])
		if atk.is_empty():
			_fail("%s has no attacks" % id)
		for key in atk:
			var preset: Array = Bestiary.attack(String(key))
			if preset.size() < 10:
				_fail("%s unknown/incomplete attack %s" % [id, key])
			var p: Dictionary = preset[9]
			var variant_key := String(p.get("variant", ""))
			if variant_key != "" and not Bestiary.is_bestiary(variant_key):
				_fail("%s attack %s summons unknown variant %s" % [id, key, variant_key])
			var fx: Dictionary = Bestiary.fx(String(preset[8]))
			if not fx.has("g"):
				_fail("%s attack %s bad fx style %s" % [id, key, preset[8]])
	if regions.size() != 12:
		_fail("expected 12 regions, got %d (%s)" % [regions.size(), str(regions)])
	for r in regions.keys():
		if int(regions[r]) != 5 and int(regions[r]) != 6:
			_fail("region %s has %d creatures (expected 5, or 6 with a colossal guardian)" % [r, regions[r]])

	var stage := Node3D.new()
	stage.name = "Stage"
	add_child(stage)
	var dummy := Dummy.new()
	dummy.name = "Dummy"
	dummy.add_to_group("player")
	stage.add_child(dummy)

	for id in ids:
		var c: Node = CREATURE.instantiate()
		c.set("variant", String(id))
		c.set("auto_stats", true)
		c.set("dormant", false)
		stage.add_child(c)
		if not c.has_method("_start_attack"):
			_fail("%s did not instantiate creature.gd" % id)
			c.queue_free()
			continue
		c.set_physics_process(false)
		var rig: Dictionary = c.get("_rig")
		if rig.is_empty():
			_fail("%s rig is empty" % id)
		var meshes := 0
		for ch in (c.get("_rig_root") as Node).find_children("*", "MeshInstance3D", true, false):
			meshes += 1
		if meshes < 2:
			_fail("%s rig has only %d meshes" % [id, meshes])
		if (c.get("_legs") as Array).size() == 0 and (c.get("_arm_pivots") as Array).size() == 0 and (c.get("_wings") as Array).size() == 0 and (c.get("_orb_meshes") as Array).size() == 0:
			_fail("%s rig has no animated parts" % id)

		dummy.global_position = Vector3(0.0, 0.0, -2.4)
		c.set("_player", dummy)
		c.global_position = Vector3.ZERO
		c.rotation = Vector3.ZERO

		# Phase transitions should not error.
		var max_hp := float(c.get("max_health"))
		c.set("health", max_hp * 0.3)
		if c.has_method("_check_phase"):
			c.call("_check_phase")

		for key in (c.get("_spec") as Dictionary).get("attacks", []):
			var k := String(key)
			c.set("health", float(c.get("max_health")))
			c.set("_dead", false)
			c.set("_active_move", "")
			c.set("_burrowed", false)
			c.set("_swing", 0.0)
			c.call("_clear_effects")
			c.global_position = Vector3.ZERO
			c.rotation = Vector3.ZERO
			c.call("_start_attack", k)
			_attacks_tested += 1
			var poses: Array = []
			var dt := 1.0 / 60.0
			for step in 220:
				if float(c.get("_swing")) > 0.0:
					c.call("_update_swing", dt)
				c.call("_tick_effects", dt)
				var before := int(c.get("_event_i"))
				c.call("_animate", dt, 2.4)
				var pose := String(c.get("_attack_pose"))
				if pose != "" and not poses.has(pose):
					poses.append(pose)
					_poses_seen[pose] = true
			c.call("_clear_effects")
			c.call("_clear_adds")
			c.set("_swing", 0.0)
			if (c.get("_events") as Array).is_empty() and String(c.get("_attack_kind")) not in ["charge", "blink_strike", "leap_slam"]:
				print("note: %s / %s (%s) planned no events" % [id, k, c.get("_attack_kind")])
		c.queue_free()
		await get_tree().process_frame

	print("attacks tested: ", _attacks_tested, "  poses: ", _poses_seen.keys().size())
	if _fails == 0:
		print("BESTIARY SMOKE PASS")
	else:
		print("BESTIARY SMOKE FAIL: %d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
