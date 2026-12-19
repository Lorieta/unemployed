extends Node

func _ready() -> void:
	var weapon := ""
	var face := "front"
	var shot := "hero"
	var dist := 2.8
	var pitch := 2.0
	var at := "0,31"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weapon="): weapon = a.substr(9)
		elif a.begins_with("--face="): face = a.substr(7)
		elif a.begins_with("--shot="): shot = a.substr(7)
		elif a.begins_with("--dist="): dist = float(a.substr(7))
		elif a.begins_with("--pitch="): pitch = float(a.substr(8))
		elif a.begins_with("--at="): at = a.substr(5)
	var save := get_node("/root/SaveManager")
	save.call("start_new_game", "knight", "Aldrin")
	save.call("save_progress", {"level": 10, "realms": {"current": "hearthmere", "visited": ["hearthmere"]}, "world_progress": {"arrival": {"from": "", "to": ""}}})
	var ps: Node = load("res://scenes/world/regional_map.tscn").instantiate()
	add_child(ps)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var parts := at.split(",")
	if parts.size() >= 2 and hero != null:
		var world := get_tree().get_first_node_in_group("regional_world")
		var wx := float(parts[0]); var wz := float(parts[1])
		var wy := 0.0
		if world != null and world.has_method("surface_height"): wy = float(world.call("surface_height", wx, wz))
		hero.global_position = Vector3(wx, wy + 0.2, wz)
		hero.velocity = Vector3.ZERO
	if hero != null and weapon != "" and hero.has_method("equip_weapon"):
		hero.call("equip_weapon", weapon)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		cam.set("lock_mouse", false)
		cam.set("_yaw", 0.0); cam.set("_target_yaw", 0.0)
		cam.set("_pitch", deg_to_rad(pitch)); cam.set("_target_pitch", deg_to_rad(pitch))
		cam.set("_distance", dist); cam.set("_target_distance", dist)
	await get_tree().create_timer(1.2).timeout
	if hero != null:
		if cam != null:
			cam.set_process(false)
		hero.set_physics_process(false)
		var angle := 0.0
		match face:
			"front": angle = PI
			"left": angle = PI * 0.5
			"right": angle = -PI * 0.5
			"backq": angle = PI * 0.75
			_: angle = 0.0
		hero.rotation.y = angle
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path("res://tests/_shot_%s.png" % shot))
		print("SHOT_SAVED ", shot)
	else:
		print("SHOT_FAILED")
	get_tree().quit()
