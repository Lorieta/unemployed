extends Node

## Temporary visual capture harness. Renders posed frames of the player rig to
## PNGs so the animation can be inspected outside the running game.

const PLAYER := preload("res://scenes/player/tiny_human.tscn")
const OUT := "C:/Users/Ryan/AppData/Local/Temp/opencode/animshots"

var _viewport: SubViewport
var _camera: Camera3D
var _player: Node3D

func _ready() -> void:
	_setup()
	await _capture_all()
	get_tree().quit(0)

func _setup() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(640, 780)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.own_world_3d = true
	add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.18, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.92)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := World3D.new()
	world.environment = env
	_viewport.world_3d = world

	_camera = Camera3D.new()
	_camera.fov = 30.0
	_viewport.add_child(_camera)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.55
	key.light_color = Color(1.0, 0.95, 0.86)
	key.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.55
	rim.light_color = Color(0.55, 0.72, 1.0)
	rim.rotation_degrees = Vector3(-18.0, 142.0, 0.0)
	_viewport.add_child(rim)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12.0, 12.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.26, 0.29, 0.33)
	mat.roughness = 0.96
	ground.material_override = mat
	_viewport.add_child(ground)

	_player = PLAYER.instantiate()
	_viewport.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.global_position = Vector3.ZERO

func _update_camera(view: String) -> void:
	match view:
		"front":
			_camera.global_position = Vector3(0.0, 1.15, -4.1)
		"side":
			_camera.global_position = Vector3(4.1, 1.05, 0.0)
		"back":
			_camera.global_position = Vector3(0.0, 1.15, 4.1)
		_:
			_camera.global_position = Vector3(2.85, 1.55, -3.55)
	_camera.look_at(Vector3(0.0, 0.86, 0.0), Vector3.UP)

func _settle(frames: int) -> void:
	for i in frames:
		_player.call("_animate", 1.0 / 60.0)

func _pose_locomotion(speed: float, phase: float) -> void:
	_player.set("_attack_active", false)
	_player.set("_skill_active", false)
	_player.set("velocity", Vector3(0.0, 0.0, -speed))
	for i in 120:
		_player.call("_animate", 1.0 / 60.0)
	_player.set("_walk_phase", phase)
	_player.call("_animate", 0.0)

func _pose_attack(combo: int, t: float) -> void:
	_player.set("velocity", Vector3.ZERO)
	for i in 90:
		_player.call("_animate", 1.0 / 60.0)
	_player.set("_combo_index", combo)
	_player.set("_attack_active", true)
	_player.set("_attack_duration", 1.0)
	_player.set("_attack_time", t)
	_player.call("_animate", 0.0)
	_player.set("_attack_active", false)

func _shot(name: String, view: String) -> void:
	_update_camera(view)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	image.save_png(OUT + "/" + name + ".png")
	print("saved ", name)

func _capture_all() -> void:
	for weapon in ["sword", "bow", "staff", "dagger", "kitsune"]:
		_player.call("equip_weapon", weapon)
		# Idle.
		_player.set("velocity", Vector3.ZERO)
		_settle(120)
		await _shot(weapon + "_idle_3q", "3q")
		await _shot(weapon + "_idle_side", "side")
		# Walk: contact (leg reaching forward) and passing (foot under body).
		_pose_locomotion(2.6, PI * 0.5)
		await _shot(weapon + "_walk_contact", "side")
		await _shot(weapon + "_walk_contact_3q", "3q")
		_pose_locomotion(2.6, 0.0)
		await _shot(weapon + "_walk_pass", "side")
		# Run: same two beats.
		_pose_locomotion(4.7, PI * 0.5)
		await _shot(weapon + "_run_contact", "side")
		await _shot(weapon + "_run_contact_3q", "3q")
		_pose_locomotion(4.7, 0.0)
		await _shot(weapon + "_run_pass", "side")
		# Attack beats: wind-up, strike, follow-through.
		_pose_attack(0, 0.34)
		await _shot(weapon + "_atk_a", "3q")
		_pose_attack(0, 0.46)
		await _shot(weapon + "_atk_b", "3q")
		_pose_attack(0, 0.62)
		await _shot(weapon + "_atk_c", "3q")
		if weapon == "sword" or weapon == "dagger":
			var combos := 3 if weapon == "sword" else 4
			for combo in combos:
				for beat in [[0.30, "a"], [0.48, "b"]]:
					_pose_attack(combo, float(beat[0]))
					await _shot("%s_c%d_%s" % [weapon, combo, beat[1]], "3q")
				_pose_attack(combo, 0.48)
				await _shot("%s_c%d_side" % [weapon, combo], "side")
		if weapon == "bow":
			_pose_attack(0, 0.40)
			await _shot("bow_draw_side", "side")
			_pose_attack(0, 0.62)
			await _shot("bow_release_side", "side")
