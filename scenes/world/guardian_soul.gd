extends StaticBody3D

## The fallen Sigil Sanctuary guardian's soul. Once the realm's colossal
## guardian is defeated the soul appears in the arena. Touching it opens the
## soul dialogue; claiming the Sigil removes the soul from the world.

@export var region_id := "hearthmere"
@export var accent := Color(1.0, 0.72, 0.34)
@export var colossal_name := "The Colossus"

var _time := 0.0
var _orb: Node3D
var _rings: Array[Node3D] = []
var _light: OmniLight3D
var _label: Label3D
var _orb_base_y := 1.85
var _claimed := false

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("guardian_soul")
	_build()

func _build() -> void:
	_orb = Node3D.new()
	_orb.name = "SoulOrb"
	_orb.position = Vector3(0.0, _orb_base_y, 0.0)
	add_child(_orb)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = accent.lightened(0.25)
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.emission_enabled = true
	glow_mat.emission = accent
	glow_mat.emission_energy_multiplier = 2.6
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.62
	sphere.height = 1.24
	sphere.radial_segments = 20
	sphere.rings = 10
	core.mesh = sphere
	core.material_override = glow_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb.add_child(core)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.22)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	halo_mat.emission_enabled = true
	halo_mat.emission = accent
	halo_mat.emission_energy_multiplier = 1.2
	var halo := MeshInstance3D.new()
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 1.05
	halo_mesh.height = 2.1
	halo_mesh.radial_segments = 20
	halo_mesh.rings = 10
	halo.mesh = halo_mesh
	halo.material_override = halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb.add_child(halo)
	for i in 2:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.0 + 0.25 * float(i)
		torus.outer_radius = 1.07 + 0.25 * float(i)
		torus.rings = 32
		torus.ring_segments = 8
		ring.mesh = torus
		ring.material_override = glow_mat
		ring.rotation = Vector3(PI * 0.5 * (0.35 + 0.4 * float(i)), 0.0, 0.25 * float(i))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orb.add_child(ring)
		_rings.append(ring)
	var motes := 7
	for k in motes:
		var a := TAU * float(k) / float(motes)
		var mote := MeshInstance3D.new()
		var mote_mesh := SphereMesh.new()
		mote_mesh.radius = 0.11
		mote_mesh.height = 0.22
		mote_mesh.radial_segments = 8
		mote_mesh.rings = 4
		mote.mesh = mote_mesh
		mote.material_override = glow_mat
		mote.position = Vector3(cos(a) * 1.5, sin(a * 2.0) * 0.55, sin(a) * 1.5)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orb.add_child(mote)
	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, _orb_base_y + 0.2, 0.0)
	_light.light_color = accent
	_light.light_energy = 2.6
	_light.omni_range = 14.0
	add_child(_light)
	# Faint column of light rising from the arena floor so the soul reads
	# from across the sanctuary.
	var pillar := MeshInstance3D.new()
	var pillar_mesh := CylinderMesh.new()
	pillar_mesh.top_radius = 0.55
	pillar_mesh.bottom_radius = 0.95
	pillar_mesh.height = 9.0
	pillar_mesh.radial_segments = 16
	pillar.mesh = pillar_mesh
	pillar.position = Vector3(0.0, 4.5, 0.0)
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.12)
	pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pillar_mat.emission_enabled = true
	pillar_mat.emission = accent
	pillar_mat.emission_energy_multiplier = 0.8
	pillar.material_override = pillar_mat
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pillar)
	_label = Label3D.new()
	_label.text = "SOUL OF %s" % colossal_name.to_upper()
	_label.font_size = 54
	_label.pixel_size = 0.0095
	_label.position = Vector3(0.0, 3.65, 0.0)
	_label.modulate = accent.lightened(0.4)
	_label.outline_size = 12
	_label.outline_modulate = Color(0.02, 0.02, 0.03, 0.95)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)

func can_interact() -> bool:
	return not _claimed

func get_interaction_range() -> float:
	return 5.0

func get_interaction_prompt() -> String:
	if _claimed:
		return ""
	return "[ E ]     Touch the Soul of %s" % colossal_name

func interact(_player: Node) -> void:
	if _claimed:
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_soul_dialogue"):
		hud.call("show_soul_dialogue", region_id)

## Called once the Sigil has been claimed from the soul: the soul is released
## and fades out of the sanctuary.
func on_claimed() -> void:
	if _claimed:
		return
	_claimed = true
	remove_from_group("interactable")
	if _label != null:
		_label.text = "THE SOUL IS AT PEACE"
	var tween := create_tween()
	tween.set_parallel(true)
	if _orb != null:
		tween.tween_property(_orb, "scale", Vector3.ONE * 0.01, 0.9)
		tween.tween_property(_orb, "position:y", _orb.position.y + 3.5, 0.9).set_ease(Tween.EASE_IN)
	if _light != null:
		tween.tween_property(_light, "light_energy", 0.0, 0.9)
	tween.chain().tween_callback(queue_free)

func _process(delta: float) -> void:
	if _claimed:
		return
	_time += delta
	if _orb != null:
		_orb.position.y = _orb_base_y + sin(_time * 1.3) * 0.18
		_orb.rotation.y = _time * 0.5
	for i in _rings.size():
		var ring := _rings[i]
		if ring != null:
			ring.rotation.z += delta * (0.55 + 0.3 * float(i)) * (1.0 if i % 2 == 0 else -1.0)
			ring.rotation.x = sin(_time * 0.7 + float(i)) * 0.35
	if _light != null:
		_light.light_energy = 2.5 + sin(_time * 2.1) * 0.35
