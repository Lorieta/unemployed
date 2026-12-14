extends Camera3D

## Third-person RPG camera with mouse-locked center control.
## Mouse movement rotates the camera; character faces camera direction.
## WASD movement is relative to camera.
##
## The rig smooths yaw, pitch and zoom separately, then resolves the final
## camera position against world geometry so it can never sink through a wall,
## a gate jamb or the floor. Collision is handled with a short fan of rays from
## the hero's shoulder to the desired camera spot; the nearest hit pulls the
## camera in toward the hero.

@export var target_path: NodePath
@export var camera_distance := 4.8
@export var camera_height := 2.6
@export var look_height := 1.0
@export var follow_smoothing := 10.0
@export var look_smoothing := 14.0
@export var rotation_smoothing := 18.0
@export var zoom_smoothing := 10.0
@export var mouse_sensitivity := 0.003
@export var vertical_sensitivity := 0.002
## Pitch is measured as the camera's height above the hero: a positive value
## lifts the lens and looks down, a negative one drops it and looks up.
@export var start_pitch := 12.0
@export var min_pitch := -38.0
@export var max_pitch := 62.0
@export var min_zoom := 2.2
@export var max_zoom := 9.0
@export var zoom_step := 0.55
@export var collision_enabled := true
@export var collision_margin := 0.34
@export var collision_mask := 1
@export var lock_mouse := true
## Seconds of hero velocity the focus point leads by. Keeps a sprint framed
## instead of letting the hero slide to the edge of the screen.
@export var look_ahead := 0.14
## Extra field of view at full sprint. The rig eases into it so the speed reads
## as motion rather than a snap.
@export var sprint_fov_kick := 7.0
@export var fov_smoothing := 6.0
## Trauma-based screen shake. Add trauma on a hit; the offset falls off as the
## square of the remaining trauma so a big blow thumps and a light one taps.
@export var shake_strength := 0.20
@export var shake_decay := 1.9

var _target: Node3D
var _trauma := 0.0
var _shake_time := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _target_yaw := 0.0
var _target_pitch := 0.0
var _distance := 4.8
var _target_distance := 4.8
var _look_target := Vector3.ZERO
var _camera_offset := Vector3.ZERO
var _sensitivity_scale := 1.0
var _base_fov := 70.0
var _exclude: Array[RID] = []

func _ready() -> void:
	add_to_group("follow_camera")
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("FollowCamera: target_path does not point to a Node3D.")
		return
	if lock_mouse and not _ui_active():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Initialize yaw from target
	_yaw = _target.rotation.y
	_target_yaw = _yaw
	_pitch = start_pitch
	_target_pitch = start_pitch
	_pitch = clampf(_pitch, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
	_target_pitch = _pitch
	_distance = clampf(camera_distance, min_zoom, max_zoom)
	_target_distance = _distance
	_base_fov = fov
	_look_target = _target.global_position + Vector3(0.0, look_height, 0.0)
	_cache_excludes()

## The HUD owns cursor capture: while any interactive panel is open the pointer
## belongs to the UI, so the camera must neither read it nor grab it back.
func _ui_active() -> bool:
	var hud := get_tree().get_first_node_in_group("hud")
	return hud != null and hud.is_node_ready() and hud.has_method("is_ui_active") and bool(hud.call("is_ui_active"))

## Lets the settings page tune mouse look without editing the scene.
func set_sensitivity_scale(scale: float) -> void:
	_sensitivity_scale = clampf(scale, 0.25, 2.5)

## Called by the HUD when a blow lands or is taken. Trauma accumulates and is
## clamped, so a flurry of hits reads as one sustained rumble rather than a
## stack of disconnected jolts.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + maxf(0.0, amount), 0.0, 1.0)

func get_sensitivity_scale() -> float:
	return _sensitivity_scale

func _cache_excludes() -> void:
	_exclude.clear()
	if _target is CollisionObject3D:
		_exclude.append((_target as CollisionObject3D).get_rid())

func _input(event: InputEvent) -> void:
	if _ui_active():
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_target_yaw -= motion.relative.x * mouse_sensitivity * _sensitivity_scale
		# Mouse up must look up: raising the pointer lowers the orbit, so the
		# pitch value (camera height) decreases rather than increases.
		_target_pitch += motion.relative.y * vertical_sensitivity * _sensitivity_scale
		_target_pitch = clampf(_target_pitch, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_distance = maxf(min_zoom, _target_distance - zoom_step)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_distance = minf(max_zoom, _target_distance + zoom_step)

func _process(delta: float) -> void:
	if _target == null:
		return

	var target_pos := _target.global_position
	var planar_velocity := Vector3.ZERO
	if _target is CharacterBody3D:
		var body_velocity: Vector3 = (_target as CharacterBody3D).velocity
		planar_velocity = Vector3(body_velocity.x, 0.0, body_velocity.z)
	# Lead the orbit slightly in the direction of travel so a sprint stays
	# centred in frame instead of pulling away from the lens.
	var lead := planar_velocity * look_ahead
	lead = lead.limit_length(1.2)
	var focus := target_pos + Vector3(0.0, look_height, 0.0) + lead

	# Smooth look angles and zoom independently so the mouse never snaps the
	# rig and the wheel glides instead of stepping.
	var turn := 1.0 - exp(-rotation_smoothing * delta)
	_yaw = lerp_angle(_yaw, _target_yaw, turn)
	_pitch = lerpf(_pitch, _target_pitch, turn)
	_distance = lerpf(_distance, _target_distance, 1.0 - exp(-zoom_smoothing * delta))
	camera_distance = _distance

	# Widen the lens as the hero picks up speed; the eased kick reads as a
	# rush of motion without ever distorting a standstill shot.
	var speed := planar_velocity.length()
	var sprint := clampf((speed - 3.2) / 2.2, 0.0, 1.0)
	var target_fov := _base_fov + sprint_fov_kick * sprint
	fov = lerpf(fov, target_fov, 1.0 - exp(-fov_smoothing * delta))

	# Desired orbit position before collision.
	var flat := _distance * cos(_pitch)
	var desired_pos := Vector3(
		target_pos.x + flat * sin(_yaw),
		target_pos.y + camera_height + _distance * sin(_pitch),
		target_pos.z + flat * cos(_yaw)
	)
	var safe_pos := _resolve_camera(focus, desired_pos)

	# Ease toward the safe spot, then resolve once more. The second pass keeps
	# the camera out of a wall even while the smoothing is still catching up.
	var follow := 1.0 - exp(-follow_smoothing * delta)
	var next_pos := global_position.lerp(safe_pos, follow)
	if collision_enabled:
		next_pos = _resolve_camera(focus, next_pos)

	# Never let the lens dip below the local floor (surface or dungeon).
	next_pos.y = maxf(next_pos.y, target_pos.y + 0.32)
	_shake_time += delta
	var shake := _trauma * _trauma
	if shake > 0.0001:
		var t := _shake_time
		next_pos += Vector3(sin(t * 43.0), sin(t * 57.0 + 1.3), sin(t * 71.0 + 2.1)) \
			* shake_strength * shake
	global_position = next_pos

	# Look at the hero with a little smoothing of its own.
	var look_follow := 1.0 - exp(-look_smoothing * delta)
	_look_target = _look_target.lerp(focus, look_follow)
	if global_position.distance_squared_to(_look_target) > 0.0004:
		look_at(_look_target, Vector3.UP)
	if shake > 0.0001:
		# A touch of camera roll sells the impact without spinning the view.
		rotate_object_local(Vector3.BACK, sin(_shake_time * 49.0) * 0.030 * shake)
	_trauma = maxf(0.0, _trauma - shake_decay * delta)

	# Make character face the camera's horizontal direction.
	if _target.has_method("set_camera_yaw"):
		_target.call("set_camera_yaw", _yaw)
	elif _target is Node3D:
		var camera_forward := -global_transform.basis.z
		camera_forward.y = 0.0
		if camera_forward.length_squared() > 0.001:
			_target.rotation.y = atan2(camera_forward.x, camera_forward.z)

## Pulls `desired` toward the hero until it is clear of level geometry. A small
## fan of rays catches corners that a single center ray would slip past.
func _resolve_camera(focus: Vector3, desired: Vector3) -> Vector3:
	if not collision_enabled:
		return desired
	var world := get_world_3d()
	if world == null:
		return desired
	var delta := desired - focus
	var distance := delta.length()
	if distance < 0.05:
		return desired
	var forward := delta / distance
	var right := forward.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()

	var space := world.direct_space_state
	var nearest := distance
	var offsets: Array[Vector3] = [
		Vector3.ZERO, right * 0.30, right * -0.30, Vector3.UP * 0.22,
	]
	for offset in offsets:
		var from: Vector3 = focus + offset
		var to: Vector3 = desired + offset
		var query := PhysicsRayQueryParameters3D.create(from, to, collision_mask)
		query.exclude = _exclude
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var hit_pos: Vector3 = hit["position"]
		var hit_distance: float = from.distance_to(hit_pos) - collision_margin
		# Offset rays can start closer than the focus, so clamp to the true
		# orbit distance rather than letting them push the camera forward.
		hit_distance = minf(hit_distance, distance)
		if hit_distance < nearest:
			nearest = hit_distance

	nearest = clampf(nearest, 0.28, distance)
	return focus + forward * nearest

func _look_at_focus(target_velocity := Vector3.ZERO) -> void:
	if _target == null:
		return
	var focus := _target.global_position + Vector3(0.0, look_height, 0.0)
	focus += target_velocity.limit_length(6.0) * look_ahead
	look_at(focus, Vector3.UP)
