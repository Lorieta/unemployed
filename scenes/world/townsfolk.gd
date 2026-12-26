extends StaticBody3D

## A single reusable townsperson. The scene is just a body and a collision
## capsule; the silhouette, palette, hands and role prop are assembled here so
## Elder Rowan, Mira, Bran, Tomas and the ambient villagers can all share one
## script while still reading as individuals.

const OUTLINE_SHADER := preload("res://scenes/world/character_outline.gdshader")

@export var npc_id := "villager"
@export var display_name := "Townsfolk"
@export var role := "villager"
@export var robe_color := Color(0.28, 0.34, 0.24)
@export var trim_color := Color(0.62, 0.48, 0.24)
@export var skin_color := Color(0.76, 0.58, 0.42)
@export var hair_color := Color(0.2, 0.15, 0.1)
@export var accent_color := Color(0.44, 0.3, 0.16)
@export var hat_style := "hood"
@export var has_beard := false
@export var carries_lantern := false
@export var wander_radius := 0.0
@export var wander_speed := 0.55

var _visual: Node3D
var _marker: Label3D
var _name_label: Label3D
var _lantern_light: OmniLight3D
var _time := 0.0
var _marker_state := ""
var _outline_material: ShaderMaterial
var _home := Vector3.ZERO
var _wander_target := Vector3.ZERO
var _wander_wait := 0.0
var _world_cache: Node3D
var _move_speed := 0.0
var _walk_phase := 0.0
var _is_moving := false
var _facing_yaw := 0.0
var _left_leg: MeshInstance3D
var _right_leg: MeshInstance3D
var _left_arm: MeshInstance3D
var _right_arm: MeshInstance3D
var _left_boot: MeshInstance3D
var _right_boot: MeshInstance3D
var _body_mesh: MeshInstance3D
var _head_mesh: MeshInstance3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("npc")
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_build()
	_build_labels()
	_time = randf() * 4.0
	_home = global_position
	_wander_target = _home
	_wander_wait = randf_range(0.6, 2.4)
	_facing_yaw = _visual.rotation.y if _visual != null else 0.0

func _build() -> void:
	var skin := _material(skin_color, 0.9, 0.0, 0.0, SurfaceKit.KIND_SKIN)
	var robe := _material(robe_color, 0.95, 0.0, 0.0, SurfaceKit.KIND_CLOTH)
	var trim := _material(trim_color, 0.6, 0.35)
	var hair := _material(hair_color, 1.0, 0.0, 0.0, SurfaceKit.KIND_FUR)
	var accent := _material(accent_color, 0.9, 0.0, 0.0, SurfaceKit.KIND_CLOTH)
	var boot := _material(Color(0.16, 0.12, 0.08), 0.95, 0.0, 0.0, SurfaceKit.KIND_LEATHER)
	var dark := _material(Color(0.06, 0.045, 0.03), 0.7, 0.0, 0.0, SurfaceKit.KIND_PLAIN)
	var glow := _material(Color(1.0, 0.72, 0.34), 0.35, 0.0, 1.8)

	_left_leg = _mesh(_visual, "CylinderMesh", Vector3(-0.105, 0.36, 0.0), robe, Vector3(0.078, 0.09, 0.72))
	_left_leg.rotation.z = 0.03
	_left_boot = _mesh(_visual, "BoxMesh", Vector3(-0.105, 0.06, -0.05), boot, Vector3(0.16, 0.12, 0.28))
	_right_leg = _mesh(_visual, "CylinderMesh", Vector3(0.105, 0.36, 0.0), robe, Vector3(0.078, 0.09, 0.72))
	_right_leg.rotation.z = -0.03
	_right_boot = _mesh(_visual, "BoxMesh", Vector3(0.105, 0.06, -0.05), boot, Vector3(0.16, 0.12, 0.28))

	_body_mesh = _mesh(_visual, "CylinderMesh", Vector3(0.0, 0.9, 0.0), robe, Vector3(0.22, 0.38, 1.08))
	_body_mesh.rotation.x = 0.02
	_mesh(_visual, "BoxMesh", Vector3(0.0, 1.08, 0.0), robe, Vector3(0.42, 0.34, 0.28)) # shoulders/chest
	_mesh(_visual, "BoxMesh", Vector3(0.0, 0.78, 0.0), accent, Vector3(0.5, 0.08, 0.32)) # belt
	_mesh(_visual, "BoxMesh", Vector3(0.0, 0.78, -0.17), trim, Vector3(0.08, 0.07, 0.03))
	# A front panel of trim makes each tunic read at a glance.
	_mesh(_visual, "BoxMesh", Vector3(0.0, 1.08, -0.2), trim, Vector3(0.06, 0.46, 0.02))
	_mesh(_visual, "BoxMesh", Vector3(0.0, 0.62, -0.19), trim, Vector3(0.22, 0.04, 0.02))

	if role == "smith":
		_mesh(_visual, "BoxMesh", Vector3(0.0, 0.9, -0.2), _material(Color(0.32, 0.2, 0.11), 0.95, 0.0, 0.0, SurfaceKit.KIND_LEATHER), Vector3(0.36, 0.66, 0.04))
	elif role == "elder":
		_mesh(_visual, "BoxMesh", Vector3(0.0, 1.02, -0.19), trim, Vector3(0.035, 0.5, 0.02))
		_mesh(_visual, "BoxMesh", Vector3(-0.16, 1.18, -0.18), trim, Vector3(0.03, 0.24, 0.02))
		_mesh(_visual, "BoxMesh", Vector3(0.16, 1.18, -0.18), trim, Vector3(0.03, 0.24, 0.02))
	elif role == "merchant":
		_mesh(_visual, "BoxMesh", Vector3(0.0, 0.72, -0.21), _material(Color(0.7, 0.6, 0.36), 0.95, 0.0, 0.0, SurfaceKit.KIND_CLOTH), Vector3(0.44, 0.36, 0.04))

	# Arms, angled so the hands sit naturally at the sides.
	_left_arm = _mesh(_visual, "CylinderMesh", Vector3(-0.33, 1.02, -0.01), robe, Vector3(0.068, 0.082, 0.56))
	_left_arm.rotation.z = 0.24
	_right_arm = _mesh(_visual, "CylinderMesh", Vector3(0.33, 1.02, -0.01), robe, Vector3(0.068, 0.082, 0.56))
	_right_arm.rotation.z = -0.24
	_mesh(_visual, "SphereMesh", Vector3(-0.4, 0.74, -0.04), skin, Vector3(0.075, 0.075, 0.075))
	_mesh(_visual, "SphereMesh", Vector3(0.4, 0.74, -0.04), skin, Vector3(0.075, 0.075, 0.075))

	_mesh(_visual, "CylinderMesh", Vector3(0.0, 1.45, 0.0), skin, Vector3(0.078, 0.095, 0.2))
	_head_mesh = _mesh(_visual, "SphereMesh", Vector3(0.0, 1.62, 0.0), skin, Vector3(0.18, 0.19, 0.17))
	_mesh(_visual, "BoxMesh", Vector3(0.0, 1.58, -0.17), skin, Vector3(0.055, 0.065, 0.07))
	# Eyes are simple dark slits, but they make the face.
	_mesh(_visual, "BoxMesh", Vector3(-0.06, 1.64, -0.16), dark, Vector3(0.03, 0.02, 0.015))
	_mesh(_visual, "BoxMesh", Vector3(0.06, 1.64, -0.16), dark, Vector3(0.03, 0.02, 0.015))
	# Brows + mouth for a less "blank" face.
	_mesh(_visual, "BoxMesh", Vector3(-0.06, 1.675, -0.155), hair, Vector3(0.04, 0.01, 0.01))
	_mesh(_visual, "BoxMesh", Vector3(0.06, 1.675, -0.155), hair, Vector3(0.04, 0.01, 0.01))
	_mesh(_visual, "BoxMesh", Vector3(0.0, 1.545, -0.165), _material(Color(0.32, 0.18, 0.14), 0.9, 0.0, 0.0, SurfaceKit.KIND_PLAIN), Vector3(0.04, 0.008, 0.01))
	if has_beard:
		_mesh(_visual, "CylinderMesh", Vector3(0.0, 1.47, -0.1), hair, Vector3(0.12, 0.04, 0.3))
		_mesh(_visual, "BoxMesh", Vector3(0.0, 1.54, -0.17), _material(Color(0.8, 0.76, 0.68), 1.0, 0.0, 0.0, SurfaceKit.KIND_FUR), Vector3(0.15, 0.06, 0.04))

	match hat_style:
		"hood":
			_mesh(_visual, "SphereMesh", Vector3(0.0, 1.62, 0.03), robe, Vector3(0.2, 0.16, 0.2))
			_mesh(_visual, "CylinderMesh", Vector3(0.0, 1.35, 0.14), robe, Vector3(0.23, 0.19, 0.36))
		"kerchief":
			_mesh(_visual, "SphereMesh", Vector3(0.0, 1.68, 0.02), accent, Vector3(0.18, 0.1, 0.18))
			_mesh(_visual, "BoxMesh", Vector3(0.0, 1.52, 0.17), accent, Vector3(0.2, 0.18, 0.04))
		"cap":
			_mesh(_visual, "CylinderMesh", Vector3(0.0, 1.7, 0.02), accent, Vector3(0.18, 0.19, 0.12))
			_mesh(_visual, "BoxMesh", Vector3(0.0, 1.66, -0.16), accent, Vector3(0.26, 0.03, 0.16))
		"bald":
			_mesh(_visual, "SphereMesh", Vector3(0.0, 1.68, 0.05), skin, Vector3(0.1, 0.06, 0.12))
		_:
			_mesh(_visual, "SphereMesh", Vector3(0.0, 1.64, 0.01), hair, Vector3(0.18, 0.12, 0.18))

	# Hair at the sides under the hat.
	_mesh(_visual, "SphereMesh", Vector3(-0.13, 1.52, 0.05), hair, Vector3(0.06, 0.1, 0.08))
	_mesh(_visual, "SphereMesh", Vector3(0.13, 1.52, 0.05), hair, Vector3(0.06, 0.1, 0.08))

	_build_role_prop(glow)

	if carries_lantern:
		var lantern := Node3D.new()
		lantern.position = Vector3(0.42, 0.86, -0.06)
		_visual.add_child(lantern)
		_mesh(lantern, "BoxMesh", Vector3(0.0, -0.1, 0.0), trim, Vector3(0.13, 0.16, 0.13))
		var bulb := _mesh(lantern, "SphereMesh", Vector3(0.0, -0.1, 0.0), glow, Vector3(0.06, 0.06, 0.06))
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lantern_light = OmniLight3D.new()
		_lantern_light.light_color = Color(1.0, 0.72, 0.36)
		_lantern_light.light_energy = 0.8
		_lantern_light.omni_range = 4.0
		_lantern_light.position = Vector3(0.0, -0.1, 0.0)
		lantern.add_child(_lantern_light)

func _build_role_prop(glow: Material) -> void:
	match role:
		"elder":
			# A tall walking staff, crystal-topped.
			var staff := _mesh(_visual, "CylinderMesh", Vector3(0.46, 1.02, -0.04), _material(Color(0.3, 0.2, 0.1), 0.9, 0.0, 0.0, SurfaceKit.KIND_PLANKS), Vector3(0.024, 0.032, 1.9))
			staff.rotation.z = -0.06
			var crystal := _mesh(_visual, "SphereMesh", Vector3(0.5, 2.02, -0.06), glow, Vector3(0.08, 0.1, 0.08))
			crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"smith":
			# Hammer resting across the shoulder.
			var shaft := _mesh(_visual, "CylinderMesh", Vector3(0.36, 1.16, 0.04), _material(Color(0.32, 0.21, 0.11), 0.9, 0.0, 0.0, SurfaceKit.KIND_PLANKS), Vector3(0.028, 0.028, 0.86))
			shaft.rotation.z = -0.7
			var head := _mesh(_visual, "BoxMesh", Vector3(0.12, 1.48, 0.04), _material(Color(0.3, 0.3, 0.32), 0.45, 0.7, 0.0, SurfaceKit.KIND_METAL), Vector3(0.3, 0.14, 0.16))
			head.rotation.z = -0.7
		"merchant":
			# A shallow basket of wares balanced on the hip.
			var basket := _mesh(_visual, "CylinderMesh", Vector3(-0.36, 0.82, -0.04), _material(Color(0.55, 0.4, 0.2), 0.95, 0.0, 0.0, SurfaceKit.KIND_HAY), Vector3(0.18, 0.14, 0.2))
			basket.rotation.z = 0.1
			for i in 3:
				var apple := _mesh(_visual, "SphereMesh", Vector3(-0.42 + 0.05 * float(i), 0.94, -0.08 + 0.04 * float(i % 2)), _material(Color(0.62, 0.2, 0.12), 0.8, 0.0, 0.0, SurfaceKit.KIND_PLAIN), Vector3(0.045, 0.045, 0.045))
				apple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"hunter":
			# Long spear planted beside the gate.
			var spear := _mesh(_visual, "CylinderMesh", Vector3(-0.5, 1.02, -0.04), _material(Color(0.34, 0.24, 0.13), 0.9, 0.0, 0.0, SurfaceKit.KIND_PLANKS), Vector3(0.022, 0.028, 2.1))
			spear.rotation.z = 0.05
			var tip := _mesh(_visual, "PrismMesh", Vector3(-0.45, 2.12, -0.04), _material(Color(0.72, 0.74, 0.78), 0.35, 0.8, 0.0, SurfaceKit.KIND_METAL), Vector3(0.06, 0.18, 0.06))
			tip.rotation.z = -0.05
		"villager":
			# A woven basket or bundle of herbs.
			_mesh(_visual, "CylinderMesh", Vector3(0.38, 0.82, -0.06), _material(Color(0.56, 0.42, 0.22), 0.95, 0.0, 0.0, SurfaceKit.KIND_HAY), Vector3(0.16, 0.13, 0.22))
			for i in 3:
				_mesh(_visual, "CylinderMesh", Vector3(0.3 + 0.08 * float(i), 0.95, -0.08), _material(Color(0.3, 0.46, 0.22), 0.9, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE), Vector3(0.02, 0.015, 0.3)).rotation.z = -0.3 + 0.2 * float(i)
		_:
			_mesh(_visual, "CylinderMesh", Vector3(0.44, 1.0, -0.05), _material(Color(0.32, 0.21, 0.11), 0.9, 0.0, 0.0, SurfaceKit.KIND_PLANKS), Vector3(0.02, 0.026, 1.7))

func _build_labels() -> void:
	_name_label = Label3D.new()
	_name_label.text = display_name.to_upper()
	_name_label.font_size = 40
	_name_label.pixel_size = 0.003
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.no_depth_test = true
	_name_label.outline_size = 14
	_name_label.outline_modulate = Color(0.05, 0.035, 0.02, 1.0)
	_name_label.modulate = Color(0.92, 0.86, 0.7, 1.0)
	_name_label.position = Vector3(0.0, 2.02, 0.0)
	add_child(_name_label)

	_marker = Label3D.new()
	_marker.font_size = 96
	_marker.pixel_size = 0.0038
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.outline_size = 26
	_marker.outline_modulate = Color(0.06, 0.04, 0.02, 1.0)
	_marker.modulate = Color(1.0, 0.86, 0.42, 1.0)
	_marker.position = Vector3(0.0, 2.42, 0.0)
	_marker.visible = false
	add_child(_marker)

func _process(delta: float) -> void:
	_time += delta
	_wander(delta)

	# Smooth walk cycle / idle pose (no slidey frozen limbs).
	var target_speed := wander_speed if _is_moving else 0.0
	_move_speed = lerpf(_move_speed, target_speed, 1.0 - exp(-6.0 * delta))
	if _is_moving:
		_walk_phase += delta * lerpf(3.2, 5.2, clampf(_move_speed / maxf(wander_speed, 0.01), 0.0, 1.0))
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, 1.0 - exp(-2.0 * delta))

	var swing := sin(_walk_phase * TAU) * 0.32 * clampf(_move_speed / maxf(wander_speed, 0.01), 0.0, 1.0)
	var bob := 0.0
	if _is_moving:
		bob = absf(sin(_walk_phase * TAU)) * 0.018
	else:
		bob = sin(_time * 1.4) * 0.008

	if _visual != null:
		_visual.position.y = bob
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _facing_yaw, 1.0 - exp(-7.0 * delta))
		# Subtle alive lean.
		_visual.rotation.x = lerp_angle(_visual.rotation.x, 0.02 + (_move_speed / maxf(wander_speed, 0.01)) * 0.03, 1.0 - exp(-4.0 * delta))

	if _left_leg != null:
		_left_leg.rotation.x = swing
		_left_leg.position.z = sin(_walk_phase * TAU) * 0.03
	if _right_leg != null:
		_right_leg.rotation.x = -swing
		_right_leg.position.z = -sin(_walk_phase * TAU) * 0.03
	if _left_boot != null:
		_left_boot.position.z = -0.05 + sin(_walk_phase * TAU) * 0.03
		_left_boot.position.y = 0.06 + maxf(0.0, -sin(_walk_phase * TAU)) * 0.015
	if _right_boot != null:
		_right_boot.position.z = -0.05 - sin(_walk_phase * TAU) * 0.03
		_right_boot.position.y = 0.06 + maxf(0.0, sin(_walk_phase * TAU)) * 0.015
	if _left_arm != null:
		_left_arm.rotation.x = -swing * 0.55
		_left_arm.rotation.z = 0.24 + sin(_time * 0.8) * 0.01
	if _right_arm != null:
		_right_arm.rotation.x = swing * 0.55
		_right_arm.rotation.z = -0.24 - sin(_time * 0.8) * 0.01
	if _head_mesh != null:
		_head_mesh.rotation.y = sin(_time * 0.7) * 0.04

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		var distance := global_position.distance_to(player.global_position)
		if _name_label != null:
			_name_label.visible = distance < 10.0
		# Face player when close (natural interaction), but don't snap.
		if distance < 4.5 and not _is_moving:
			var wanted := player.global_position - global_position
			wanted.y = 0.0
			if wanted.length_squared() > 0.001:
				_facing_yaw = lerp_angle(_facing_yaw, atan2(-wanted.x, -wanted.z), 1.0 - exp(-3.5 * delta))
	if _marker != null and _marker.visible:
		_marker.position.y = 2.42 + sin(_time * 3.0) * 0.06
	if _lantern_light != null:
		_lantern_light.light_energy = 0.8 + sin(_time * 9.0) * 0.09 + sin(_time * 14.0 + 1.2) * 0.04

## Bounded, grounded idle wander around the NPC's home anchor. Keeps each
## district alive without letting townsfolk drift through walls, stalls or
## houses: candidate targets are rejected when a probe sphere is obstructed.
func _wander(delta: float) -> void:
	if wander_radius <= 0.01:
		_is_moving = false
		return
	if _wander_wait > 0.0:
		_wander_wait -= delta
		_is_moving = false
		return
	var to := _wander_target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.12:
		_is_moving = false
		_wander_target = _pick_wander_target()
		_wander_wait = randf_range(1.2, 3.2)
		return

	# Face movement direction smoothly.
	var dir := to / dist
	_facing_yaw = lerp_angle(_facing_yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-5.0 * delta))

	# Ease in/out near destination to avoid robotic stops/starts.
	var arrive := clampf(dist / 0.8, 0.2, 1.0)
	var speed := wander_speed * arrive
	var step := minf(dist, speed * delta)
	var next := global_position + dir * step
	next.y = _ground_height_at(next.x, next.z)
	# Never step into a wall, stall or building corner: choose another point
	# inside the wander radius instead.
	if not _probe_free(Vector3(next.x, next.y + 0.9, next.z)):
		_is_moving = false
		_wander_target = _pick_wander_target()
		_wander_wait = randf_range(0.5, 1.4)
		return
	global_position = next
	_is_moving = true

func _pick_wander_target() -> Vector3:
	for attempt in 7:
		var angle := randf() * TAU
		var radius := sqrt(randf()) * wander_radius
		var x := _home.x + cos(angle) * radius
		var z := _home.z + sin(angle) * radius
		var gy := _ground_height_at(x, z)
		if _probe_free(Vector3(x, gy + 0.9, z)):
			return Vector3(x, gy, z)
	return Vector3(_home.x, _ground_height_at(_home.x, _home.z), _home.z)

func _ground_height_at(x: float, z: float) -> float:
	if _world_cache == null or not is_instance_valid(_world_cache):
		_world_cache = get_tree().get_first_node_in_group("regional_world") as Node3D
	if _world_cache != null:
		if _world_cache.has_method("_ground_y"):
			return float(_world_cache.call("_ground_y", x, z))
		if _world_cache.has_method("surface_height"):
			return float(_world_cache.call("surface_height", x, z))
	return global_position.y

func _probe_free(point: Vector3) -> bool:
	var world3d := get_world_3d()
	if world3d == null:
		return true
	var params := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.34
	params.shape = sphere
	params.transform = Transform3D(Basis(), point)
	params.collision_mask = 1
	params.exclude = [get_rid()]
	var hits := world3d.direct_space_state.intersect_shape(params, 1)
	return hits.is_empty()

func get_interaction_prompt() -> String:
	return "[ E ]     Speak with %s" % display_name

func can_interact() -> bool:
	return true

func interact(_player: Node) -> void:
	if npc_id.begins_with("region:"):
		var parts := npc_id.split(":")
		if parts.size() >= 3:
			RegionProgression.talk_to_npc(parts[1], parts[2])
		return
	if npc_id.begins_with("villager:"):
		var vparts := npc_id.split(":")
		if vparts.size() >= 3:
			RegionProgression.talk_to_npc(vparts[1], "villager:%s" % vparts[2])
			return
	if npc_id.contains(":"):
		var role_parts := npc_id.split(":")
		if role_parts.size() >= 2 and RealmLore.REALMS.has(role_parts[1]):
			RegionProgression.talk_to_npc(role_parts[1], role_parts[0])
			return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_npc_dialogue"):
		hud.call("show_npc_dialogue", npc_id)

func set_quest_marker(marker: String) -> void:
	_marker_state = marker
	if _marker == null:
		return
	_marker.visible = not marker.is_empty()
	_marker.text = marker
	match marker:
		"!":
			_marker.modulate = Color(1.0, 0.86, 0.42, 1.0)
		"?":
			_marker.modulate = Color(0.7, 0.86, 0.62, 1.0)
		"$":
			_marker.modulate = Color(0.96, 0.78, 0.36, 1.0)
		_:
			_marker.modulate = Color(0.92, 0.86, 0.7, 1.0)

func get_quest_marker() -> String:
	return _marker_state

func _material(color: Color, roughness: float, metallic := 0.0, emission := 0.0, kind := -1) -> Material:
	if emission > 0.0:
		# Lamps, embers and crystals stay unshaded so they read at dusk.
		var glow := StandardMaterial3D.new()
		glow.albedo_color = color
		glow.roughness = roughness
		glow.metallic = metallic
		glow.emission_enabled = true
		glow.emission = color
		glow.emission_energy_multiplier = emission
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return glow
	var resolved := kind
	if resolved < 0:
		resolved = SurfaceKit.infer_kind(color, roughness, metallic)
	var bump := 0.2 if resolved == SurfaceKit.KIND_SKIN else 0.34
	var material := SurfaceKit.make(color, roughness, metallic, resolved, {
		"rim": 0.24, "rim_tint": 0.58, "detail": 0.84, "bump": bump,
		"noise_offset": float(resolved) * 0.83,
	})
	material.next_pass = _outline_pass()
	return material

## Villagers share one ink pass, matching the hero's contour language.
func _outline_pass() -> ShaderMaterial:
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = OUTLINE_SHADER
		_outline_material.set_shader_parameter("outline_color", Color(0.04, 0.03, 0.04, 1.0))
		_outline_material.set_shader_parameter("outline_width", 0.004)
	return _outline_material

func _mesh(parent: Node3D, mesh_type: String, position: Vector3, material: Material, size: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh: PrimitiveMesh
	match mesh_type:
		"CylinderMesh":
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = size.x
			cylinder.bottom_radius = size.y
			cylinder.height = size.z
			cylinder.radial_segments = 9
			cylinder.rings = 2
			mesh = cylinder
		"BoxMesh":
			var box := BoxMesh.new()
			box.size = size
			mesh = box
		"PrismMesh":
			var prism := PrismMesh.new()
			prism.size = size
			mesh = prism
		_:
			var sphere := SphereMesh.new()
			sphere.radius = size.x
			sphere.height = size.y * 2.0
			sphere.radial_segments = 10
			sphere.rings = 6
			mesh = sphere
	mesh.material = material
	node.mesh = mesh
	node.position = position
	parent.add_child(node)
	return node
