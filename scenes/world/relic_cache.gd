extends StaticBody3D

## A hidden reliquary cache tucked into the Whisperwood vault and the castle
## keep. Walking up to a sealed chest offers an [ E ] prompt; opening it feeds
## the HUD's loot pipeline so gold, greater draughts and a rare relic (or the
## next gear upgrade) land in the satchel and paper-doll like any dungeon haul.
## Reliquaries are deliberately one-shot per run.

@export var cache_name := "Hidden Reliquary"
@export var gold := 220
@export var loot: Array = ["health_greater", "mana_greater"]
@export var energy_tint := Color(0.46, 0.9, 0.72)
@export var pedestal_height := 0.0

static var _opened_ids: Dictionary = {}

var _opened := false
var _time := 0.0
var _lid: Node3D
var _glow_light: OmniLight3D
var _beam: MeshInstance3D
var _core: MeshInstance3D
var _motes: Array[MeshInstance3D] = []
var _beam_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("relic_cache")
	var key := "%s|%d|%d|%d" % [cache_name, roundi(global_position.x), roundi(global_position.y), roundi(global_position.z)]
	set_meta("cache_key", key)
	if _opened_ids.has(key):
		_opened = true
	_build()
	if _opened:
		_apply_opened_visuals()

func can_interact() -> bool:
	return not _opened

func get_interaction_range() -> float:
	return 3.2

func get_interaction_prompt() -> String:
	if _opened:
		return "%s  -  already emptied" % cache_name
	return "[ E ]     Open %s" % cache_name

func interact(_player: Node) -> void:
	if _opened:
		return
	_opened = true
	_opened_ids[str(get_meta("cache_key", cache_name))] = true
	var hud := get_tree().get_first_node_in_group("hud")
	var entries: Array = []
	for entry in loot:
		var id := str(entry)
		if id.is_empty():
			continue
		entries.append({"id": id, "amount": 1})
	if hud != null and hud.has_method("grant_dungeon_loot"):
		hud.call("grant_dungeon_loot", entries, gold, cache_name)
	else:
		print("[RelicCache] %s opened (no HUD found)" % cache_name)
	_open_animation()

func _material(color: Color, roughness: float, metallic: float, kind: int) -> ShaderMaterial:
	return SurfaceKit.make(color, roughness, metallic, kind, {"detail": 0.9, "bump": 0.3, "noise_offset": float(kind) * 0.7})

func _add_mesh(shape: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: PrimitiveMesh
	match shape:
		"cylinder":
			var c := CylinderMesh.new()
			c.top_radius = size.x
			c.bottom_radius = size.y
			c.height = size.z
			c.radial_segments = 14
			c.rings = 2
			mesh = c
		"sphere":
			var s := SphereMesh.new()
			s.radius = size.x
			s.height = size.y * 2.0
			s.radial_segments = 16
			s.rings = 8
			mesh = s
		_:
			var b := BoxMesh.new()
			b.size = size
			mesh = b
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	add_child(node)
	return node

func _build() -> void:
	var stone := _material(Color(0.3, 0.33, 0.3), 0.92, 0.0, SurfaceKit.KIND_MASONRY)
	var stone_moss := _material(Color(0.24, 0.3, 0.2), 0.96, 0.0, SurfaceKit.KIND_FOLIAGE)
	var wood := _material(Color(0.26, 0.17, 0.1), 0.88, 0.0, SurfaceKit.KIND_PLANKS)
	var gold_metal := _material(Color(0.82, 0.64, 0.26), 0.38, 0.78, SurfaceKit.KIND_METAL)
	var iron := _material(Color(0.16, 0.17, 0.19), 0.48, 0.7, SurfaceKit.KIND_METAL)
	var crystal := _material(Color(0.32, 0.72, 0.62), 0.2, 0.15, SurfaceKit.KIND_CRYSTAL)
	if pedestal_height > 0.001:
		# Step stack for caches that sit on an altar or plinth.
		_add_mesh("cylinder", Vector3(0.0, pedestal_height * 0.5, 0.0), Vector3(0.82, 0.95, pedestal_height), stone)
		_add_mesh("cylinder", Vector3(0.0, pedestal_height + 0.04, 0.0), Vector3(0.9, 0.9, 0.08), stone_moss)
	# A low stone slab under the chest anchors it in the world.
	_add_mesh("box", Vector3(0.0, 0.06, 0.0), Vector3(1.42, 0.12, 0.94), stone_moss)
	var base_y := pedestal_height + 0.12
	# Chest body and iron-bound planks.
	_add_mesh("box", Vector3(0.0, base_y + 0.28, 0.0), Vector3(1.08, 0.56, 0.68), wood)
	for side in [-1.0, 1.0]:
		_add_mesh("box", Vector3(0.42 * side, base_y + 0.28, 0.0), Vector3(0.08, 0.6, 0.72), gold_metal)
		_add_mesh("box", Vector3(0.0, base_y + 0.28, 0.35 * side), Vector3(1.12, 0.08, 0.05), iron)
	_add_mesh("box", Vector3(-0.55, base_y + 0.28, 0.0), Vector3(0.06, 0.5, 0.5), gold_metal)
	_add_mesh("box", Vector3(0.55, base_y + 0.28, 0.0), Vector3(0.06, 0.5, 0.5), gold_metal)
	# Lid on a hinge pivot at the back so it can swing open.
	_lid = Node3D.new()
	_lid.position = Vector3(0.0, base_y + 0.56, -0.34)
	add_child(_lid)
	var lid_body := _add_mesh("box", Vector3(0.0, 0.08, 0.34), Vector3(1.1, 0.18, 0.7), wood)
	lid_body.reparent(_lid, false)
	for side in [-1.0, 1.0]:
		var band := _add_mesh("box", Vector3(0.42 * side, 0.1, 0.34), Vector3(0.08, 0.22, 0.74), gold_metal)
		band.reparent(_lid, false)
	var clasp := _add_mesh("box", Vector3(0.0, 0.02, 0.72), Vector3(0.26, 0.24, 0.08), gold_metal)
	clasp.reparent(_lid, false)
	var keyhole := _add_mesh("sphere", Vector3(0.0, 0.01, 0.77), Vector3(0.055, 0.06, 0.03), iron)
	keyhole.reparent(_lid, false)
	# Crystal lock and drifting motes.
	_core = _add_mesh("sphere", Vector3(0.0, base_y + 0.64, 0.0), Vector3(0.13, 0.16, 0.13), crystal)
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.albedo_color = Color(energy_tint.r, energy_tint.g, energy_tint.b, 0.9)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = energy_tint
	_spark_mat.emission_energy_multiplier = 2.2
	_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 7:
		var angle := TAU * float(i) / 7.0
		var mote := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035 + 0.012 * float(i % 3)
		sm.height = sm.radius * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = _spark_mat
		mote.mesh = sm
		mote.position = Vector3(cos(angle) * 0.62, base_y + 0.55 + 0.16 * float(i % 4), sin(angle) * 0.5)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mote)
		_motes.append(mote)
	# Soft rising soul-beam above the chest.
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.albedo_color = Color(energy_tint.r, energy_tint.g, energy_tint.b, 0.16)
	_beam_mat.emission_enabled = true
	_beam_mat.emission = energy_tint
	_beam_mat.emission_energy_multiplier = 1.6
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_beam = MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.34
	bc.bottom_radius = 0.5
	bc.height = 4.4
	bc.radial_segments = 16
	bc.cap_top = false
	bc.cap_bottom = false
	bc.material = _beam_mat
	_beam.mesh = bc
	_beam.position = Vector3(0.0, base_y + 2.4, 0.0)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_glow_light = OmniLight3D.new()
	_glow_light.light_color = energy_tint
	_glow_light.light_energy = 1.2
	_glow_light.omni_range = 4.2
	_glow_light.position = Vector3(0.0, base_y + 1.05, 0.0)
	add_child(_glow_light)
	# Collision so the hero cannot walk straight through the chest.
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 1.2, 0.9)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, base_y + 0.45, 0.0)
	add_child(col)

func _apply_opened_visuals() -> void:
	if _lid != null:
		_lid.rotation.x = -1.05
	if _beam != null:
		_beam.visible = false
	if _glow_light != null:
		_glow_light.light_energy = 0.0
	if _core != null:
		_core.visible = false
	for mote in _motes:
		mote.visible = false

func _open_animation() -> void:
	set_process(false)
	if _lid != null:
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(_lid, "rotation:x", -1.05, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _beam != null:
		var fade := create_tween()
		fade.tween_property(_beam_mat, "albedo_color:a", 0.0, 0.55)
		fade.parallel().tween_property(_beam_mat, "emission_energy_multiplier", 0.0, 0.55)
		fade.tween_callback(func() -> void:
			if _beam != null:
				_beam.visible = false
		)
	if _glow_light != null:
		var light_tween := create_tween()
		light_tween.tween_property(_glow_light, "light_energy", 0.0, 0.8)
	if _core != null:
		var core_tween := create_tween()
		core_tween.tween_property(_core, "scale", Vector3.ONE * 0.01, 0.35)
		core_tween.tween_callback(func() -> void:
			if _core != null:
				_core.visible = false
		)
	for i in _motes.size():
		var mote := _motes[i]
		if mote == null:
			continue
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(mote, "position:y", mote.position.y + 1.8, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(mote, "scale", Vector3.ZERO, 0.9)
		t.tween_property(_spark_mat, "emission_energy_multiplier", 0.0, 0.9)
		t.tween_callback(func() -> void:
			if mote != null:
				mote.visible = false
		)

func _process(delta: float) -> void:
	_time += delta
	if _core != null and _core.visible:
		_core.position.y += sin(_time * 2.2) * 0.0006
		_core.rotation.y += delta * 0.9
	if _glow_light != null and _glow_light.light_energy > 0.01:
		_glow_light.light_energy = 1.05 + sin(_time * 2.7) * 0.25
	if _beam != null and _beam.visible:
		_beam.rotation.y += delta * 0.35
		_beam.scale = Vector3(1.0 + sin(_time * 1.6) * 0.08, 1.0, 1.0 + sin(_time * 1.6) * 0.08)
	for i in _motes.size():
		var mote := _motes[i]
		if not mote.visible:
			continue
		mote.position.y += sin(_time * 2.1 + float(i) * 1.3) * 0.0016
		var angle := TAU * float(i) / float(_motes.size()) + _time * (0.5 + 0.08 * float(i % 3))
		mote.position.x = cos(angle) * (0.58 + 0.1 * sin(_time * 1.7 + float(i)))
		mote.position.z = sin(angle) * (0.46 + 0.08 * cos(_time * 1.3 + float(i)))
