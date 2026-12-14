extends Node

## Temporary diagnostics: print hand/weapon transforms for key poses.

const PLAYER := preload("res://scenes/player/tiny_human.tscn")

var _player: Node3D

func _ready() -> void:
	_player = PLAYER.instantiate()
	add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	await get_tree().process_frame
	for weapon in ["sword", "dagger", "staff"]:
		_player.call("equip_weapon", weapon)
		_push_locomotion(0.0, 0.0)
		_report(weapon, "idle")
		_push_locomotion(2.6, 0.35)
		_report(weapon, "walk")
		_push_locomotion(4.7, 0.35)
		_report(weapon, "run")
		_push_attack(0, 0.42)
		_report(weapon, "atk0@.42")
		_push_attack(0, 0.62)
		_report(weapon, "atk0@.62")
	_player.call("equip_weapon", "bow")
	_push_locomotion(0.0, 0.0)
	_report_bow("bow", "idle")
	_push_attack(0, 0.42)
	_report_bow("bow", "atk@.42")
	get_tree().quit(0)

func _push_locomotion(speed: float, phase: float) -> void:
	_player.set("_attack_active", false)
	_player.set("_skill_active", false)
	_player.set("velocity", Vector3(0.0, 0.0, -speed))
	for i in 120:
		_player.call("_animate", 1.0 / 60.0)
	_player.set("_walk_phase", phase)
	_player.call("_animate", 0.0)

func _push_attack(combo: int, t: float) -> void:
	_player.set("velocity", Vector3.ZERO)
	for i in 90:
		_player.call("_animate", 1.0 / 60.0)
	_player.set("_combo_index", combo)
	_player.set("_attack_active", true)
	_player.set("_attack_duration", 1.0)
	_player.set("_attack_time", t)
	_player.call("_animate", 0.0)
	_player.set("_attack_active", false)

func _fmt(v: Vector3) -> String:
	return "(%.3f, %.3f, %.3f)" % [v.x, v.y, v.z]

func _report(weapon: String, label: String) -> void:
	var node: Node3D = _player.get("_" + weapon)
	var hand: Node3D = _player.get("_right_hand")
	var elbow: Node3D = _player.get("_right_elbow")
	var shoulder: Node3D = _player.get("_right_shoulder")
	var gp := Vector3(0.0, 0.075, 0.0) if weapon == "sword" else Vector3(0.0, 0.065, 0.0)
	if weapon == "staff":
		gp = Vector3(0.0, 0.56, 0.0)
	var grip_world := node.global_transform * gp
	var hand_world := hand.global_position
	var fore := (hand_world - elbow.global_position).normalized()
	var blade := node.global_transform.basis.y.normalized()
	var torso := _player.get("_upper_body") as Node3D
	var local_hand := torso.global_transform.affine_inverse() * hand_world
	print("%s %s: hand=%s localHand=%s origin=%.3f gripGap=%.3f blade=%s fore=%s dot=%.2f shoulderHand=%.3f nodePos=%s parentScale=%s" % [
		weapon, label, _fmt(hand_world), _fmt(local_hand),
		node.global_position.distance_to(hand_world), grip_world.distance_to(hand_world),
		_fmt(blade), _fmt(fore), blade.dot(fore),
		shoulder.global_position.distance_to(hand_world),
		_fmt(node.position), _fmt(node.get_parent().global_transform.basis.get_scale()),
	])

func _report_bow(weapon: String, label: String) -> void:
	var node: Node3D = _player.get("_bow")
	var hand: Node3D = _player.get("_left_hand")
	var elbow: Node3D = _player.get("_left_elbow")
	var shoulder: Node3D = _player.get("_left_shoulder")
	var right_hand: Node3D = _player.get("_right_hand")
	var grip_world := node.global_transform * Vector3(0.0, 0.04, 0.0)
	var string_node: Node3D = _player.get("_bow_string")
	var nock := node.global_transform * string_node.position
	var fore := (hand.global_position - elbow.global_position).normalized()
	print("bow %s: hand=%s gripGap=%.3f bowY=%s bowZ=%s fore=%s dotY=%.2f drawHand=%s gap=%.3f" % [
		label, _fmt(hand.global_position), grip_world.distance_to(hand.global_position),
		_fmt(node.global_transform.basis.y.normalized()), _fmt(node.global_transform.basis.z.normalized()),
		_fmt(fore), node.global_transform.basis.y.normalized().dot(fore),
		_fmt(right_hand.global_position), right_hand.global_position.distance_to(nock),
	])
