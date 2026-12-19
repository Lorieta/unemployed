class_name RealmPortal
extends Node3D

## A free-standing rune-carved waygate: stepped stone dais, ring of masonry
## blocks, an animated shader membrane, drifting glyphs, twin braziers and a
## softly flickering accent light. Interacting with it opens the realm travel
## chart owned by the RealmPortals manager.

const PORTAL_SHADER: Shader = preload("res://scenes/world/realm_portal.gdshader")
const PORTAL_RADIUS := 1.52
const PORTAL_HEIGHT := 1.54

var realm_id := ""
var realm_title := ""
var accent := Color(0.55, 0.8, 1.0)
var _manager: Node
var _index := 0
var _portal_mat: ShaderMaterial
var _glow_mat: StandardMaterial3D
var _light: OmniLight3D
var _glyph_ring: Node3D
var _crystal: MeshInstance3D
var _label: Label3D
var _time := 0.0
var _base_energy := 1.2
var _current_realm := false
var _pulse_timer := 0.0
var _built := false

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("waygate")
	if not _built:
		set_process(VFXKit.enabled())

func setup(realm: Dictionary, manager: Node, index: int) -> void:
	realm_id = str(realm.get("id", ""))
	realm_title = str(realm.get("title", "Waygate"))
	var c: Color = realm.get("accent", Color(0.55, 0.8, 1.0))
	accent = c
	_manager = manager
	_index = index
	name = "Waygate_%s" % realm_id
	_build()
	set_process(VFXKit.enabled())

func can_interact() -> bool:
	return true

func get_interaction_range() -> float:
	return 3.6

func get_interaction_prompt() -> String:
	return "[ E ]     Enter the waygate to %s" % realm_title

func interact(_player: Node) -> void:
	pulse()
	if _manager != null and is_instance_valid(_manager) and _manager.has_method("open_travel"):
		_manager.call("open_travel", realm_id)

## Marks the gate the hero is currently standing beside. The active gate burns
## a little brighter and its marquee reads "CURRENT REALM".
func set_current_realm(value: bool) -> void:
	_current_realm = value
	if _label != null:
		_label.text = ("%s\n·  YOU ARE HERE  ·" % realm_title) if value else realm_title
		_label.modulate = accent.lightened(0.55) if value else accent.lightened(0.38)
	_base_energy = 1.55 if value else 1.15

func pulse() -> void:
	_pulse_timer = 0.9
	if not VFXKit.enabled():
		return
	VFXKit.flash(self, global_position + Vector3(0.0, PORTAL_HEIGHT, 0.45), accent, 2.4, 0.24)
	VFXKit.ring_burst(self, global_position + Vector3(0.0, 0.14, 0.0), accent, 2.1, 0.5, {"amount": 30})
	VFXKit.sparks(self, global_position + Vector3(0.0, PORTAL_HEIGHT, 0.3), accent.lightened(0.25), {
		"scale": 1.2,
		"amount": 18,
		"speed": 4.6,
		"lifetime": 0.5,
		"radius": 0.8,
		"spread": 180.0,
		"direction": Vector3(0.0, 0.2, 1.0),
		"gravity": Vector3(0.0, -3.0, 0.0),
		"quad": "glow",
		"align": false,
	})
	if _light != null:
		_light.light_energy = _base_energy + 2.2

func _process(delta: float) -> void:
	_time += delta
	if _pulse_timer > 0.0:
		_pulse_timer = maxf(0.0, _pulse_timer - delta)
	var pulse_boost := 0.0
	if _pulse_timer > 0.0:
		pulse_boost = (_pulse_timer / 0.9) * 1.6
	var breathe := 0.5 + 0.5 * sin(_time * 1.7 + float(_index) * 1.3)
	if _portal_mat != null:
		_portal_mat.set_shader_parameter("intensity", 0.95 + 0.12 * breathe + pulse_boost)
	if _light != null:
		var flicker := 0.14 * sin(_time * 6.1 + float(_index)) + 0.08 * sin(_time * 11.7 + float(_index) * 2.1)
		_light.light_energy = _base_energy + 0.18 * breathe + flicker + pulse_boost
	if _glyph_ring != null:
		_glyph_ring.rotation.z = _time * (0.24 if not _current_realm else 0.36)
	if _crystal != null:
		var bob := 0.05 * sin(_time * 2.2 + float(_index))
		_crystal.position.y = 3.84 + bob
		_crystal.rotation.y = _time * 0.8

# ---------------------------------------------------------------------------
# Geometry
# ---------------------------------------------------------------------------

func _build() -> void:
	_built = true
	var stone := SurfaceKit.make(Color(0.38, 0.37, 0.35), 0.95, 0.0, SurfaceKit.KIND_RUNE_STONE, {
		"detail": 0.95, "bump": 0.42, "noise_offset": 0.7 + float(_index) * 0.37,
	})
	var stone_dark := SurfaceKit.make(Color(0.25, 0.25, 0.24), 0.98, 0.0, SurfaceKit.KIND_MASONRY, {
		"detail": 0.9, "bump": 0.36, "noise_offset": 2.1 + float(_index) * 0.23,
	})
	var stone_light := SurfaceKit.make(Color(0.5, 0.48, 0.43), 0.93, 0.0, SurfaceKit.KIND_RUNE_STONE, {
		"detail": 0.9, "bump": 0.34, "noise_offset": 4.4 + float(_index) * 0.19,
	})
	var stone_tint := SurfaceKit.make(accent.darkened(0.62).lerp(Color(0.32, 0.3, 0.28), 0.5), 0.94, 0.0, SurfaceKit.KIND_RUNE_STONE, {
		"detail": 0.9, "bump": 0.38, "noise_offset": 5.7 + float(_index) * 0.29,
	})
	var iron := SurfaceKit.make(Color(0.16, 0.16, 0.18), 0.46, 0.72, SurfaceKit.KIND_METAL, {
		"detail": 0.8, "bump": 0.25, "patina": 0.65,
	})
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.albedo_color = accent.lightened(0.42)
	_glow_mat.disable_fog = true

	# Stepped dais, low enough to walk straight over.
	_add_mesh("cylinder", Vector3(0.0, 0.035, 0.0), Vector3(2.24, 2.4, 0.07), stone_dark)
	_add_mesh("cylinder", Vector3(0.0, 0.09, 0.0), Vector3(1.94, 2.08, 0.06), stone)
	_add_mesh("cylinder", Vector3(0.0, 0.13, 0.0), Vector3(1.66, 1.76, 0.045), stone_tint)
	var ring := _add_mesh("torus", Vector3(0.0, 0.16, 0.0), Vector3(1.46, 1.38, 0.0), _glow_mat)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Arch: a tight ring of alternating masonry blocks around the membrane.
	# Each block's local X runs radially, local Y tangentially.
	var segments := 14
	for i in segments:
		var angle := TAU * float(i) / float(segments)
		var block_mat: Material = stone if i % 2 == 0 else stone_light
		if i == 3 or i == 10:
			block_mat = stone_tint
		var block := _add_mesh("box", Vector3(
			cos(angle) * (PORTAL_RADIUS + 0.04),
			PORTAL_HEIGHT + sin(angle) * (PORTAL_RADIUS + 0.04),
			-0.02
		), Vector3(0.46, 0.64, 0.5), block_mat)
		block.rotation.z = angle
		# Inner rune seam on every second block.
		if i % 2 == 0:
			var seam := _add_mesh("box", Vector3(
				cos(angle) * (PORTAL_RADIUS + 0.04),
				PORTAL_HEIGHT + sin(angle) * (PORTAL_RADIUS + 0.04),
				0.245
			), Vector3(0.34, 0.10, 0.05), _glow_mat)
			seam.rotation.z = angle
			seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Keystone slab and floating crystal finial.
	var key_y := PORTAL_HEIGHT + PORTAL_RADIUS + 0.30
	var key := _add_mesh("box", Vector3(0.0, key_y, 0.0), Vector3(0.64, 0.9, 0.58), stone_dark)
	key.rotation.z = PI * 0.5
	var key_glow := _add_mesh("box", Vector3(0.0, key_y, 0.31), Vector3(0.34, 0.34, 0.08), _glow_mat)
	key_glow.rotation.z = PI * 0.5
	key_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crystal = _add_mesh("prism", Vector3(0.0, 3.84, 0.02), Vector3(0.26, 0.5, 0.26), _glow_mat)
	_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Flanking pillars, plinths and caps. These two carry solid colliders.
	for side in [-1.0, 1.0]:
		var px := 2.02 * float(side)
		_add_mesh("box", Vector3(px, 0.11, 0.0), Vector3(0.84, 0.22, 0.84), stone_dark)
		_add_mesh("cylinder", Vector3(px, 0.88, 0.0), Vector3(0.29, 0.39, 1.5), stone)
		_add_mesh("box", Vector3(px, 1.66, 0.0), Vector3(0.86, 0.2, 0.86), stone_light)
		_add_mesh("box", Vector3(px, 1.85, 0.0), Vector3(0.6, 0.18, 0.6), stone_tint)
		var stripe := _add_mesh("box", Vector3(px - 0.39 * float(side), 0.88, 0.0), Vector3(0.05, 0.78, 0.14), _glow_mat)
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		body.position = Vector3(px, 0.0, 0.0)
		add_child(body)
		var shape := CylinderShape3D.new()
		shape.radius = 0.46
		shape.height = 1.95
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(0.0, 0.98, 0.0)
		body.add_child(collider)

	# Portal membrane.
	var quad := QuadMesh.new()
	quad.size = Vector2(2.72, 2.72)
	_portal_mat = ShaderMaterial.new()
	_portal_mat.shader = PORTAL_SHADER
	_portal_mat.set_shader_parameter("accent", accent)
	_portal_mat.set_shader_parameter("accent_bright", accent.lightened(0.68))
	_portal_mat.set_shader_parameter("seed", float(_index) * 1.37 + 0.41)
	_portal_mat.set_shader_parameter("spin_speed", 0.62 + 0.05 * float(_index % 4))
	_portal_mat.render_priority = 1
	quad.material = _portal_mat
	var membrane := MeshInstance3D.new()
	membrane.name = "Membrane"
	membrane.mesh = quad
	membrane.position = Vector3(0.0, PORTAL_HEIGHT, -0.06)
	membrane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(membrane)

	# Slow orbiting glyph shards in front of the membrane.
	_glyph_ring = Node3D.new()
	_glyph_ring.name = "GlyphRing"
	_glyph_ring.position = Vector3(0.0, PORTAL_HEIGHT, 0.16)
	add_child(_glyph_ring)
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.085, 0.24, 0.035)
		box.material = _glow_mat
		shard.mesh = box
		shard.position = Vector3(cos(angle) * 0.98, sin(angle) * 0.98, 0.0)
		shard.rotation.z = angle + PI * 0.5
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glyph_ring.add_child(shard)

	# Twin braziers on the dais edge.
	for side in [-1.0, 1.0]:
		var bx := 2.62 * float(side)
		var bz := 0.5
		_add_mesh("cylinder", Vector3(bx, 0.1, bz), Vector3(0.42, 0.48, 0.2), stone_dark)
		_add_mesh("cylinder", Vector3(bx, 0.6, bz), Vector3(0.08, 0.13, 0.9), iron)
		_add_mesh("cylinder", Vector3(bx, 1.1, bz), Vector3(0.32, 0.19, 0.25), iron)
		var coals := _add_mesh("sphere", Vector3(bx, 1.25, bz), Vector3(0.17, 0.09, 0.17), _glow_mat)
		coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		VFXKit.ambient_emitter(self, Vector3(bx, 1.34, bz), accent, {
			"amount": 10,
			"lifetime": 1.15,
			"scale": 0.1,
			"radius": 0.16,
			"speed_min": 0.25,
			"speed_max": 0.9,
			"gravity": Vector3(0.0, 0.9, 0.0),
			"spread": 30.0,
			"shape": "sphere",
		})
	# Faint drifting motes around the whole gate.
	VFXKit.ambient_emitter(self, Vector3(0.0, PORTAL_HEIGHT, 0.4), accent.lightened(0.18), {
		"amount": 16,
		"lifetime": 2.0,
		"scale": 0.13,
		"radius": 1.05,
		"speed_min": 0.12,
		"speed_max": 0.45,
		"gravity": Vector3(0.0, 0.22, 0.0),
		"spread": 180.0,
		"shape": "sphere",
		"turbulence": 0.5,
	})

	# Accent light and marquee.
	_light = OmniLight3D.new()
	_light.light_color = accent
	_light.light_energy = _base_energy
	_light.omni_range = 7.5
	_light.omni_attenuation = 1.5
	_light.light_specular = 0.4
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, PORTAL_HEIGHT + 0.25, 0.85)
	add_child(_light)

	_label = Label3D.new()
	_label.text = realm_title
	_label.font_size = 58
	_label.pixel_size = 0.0040
	_label.outline_size = 16
	_label.outline_modulate = Color(0.05, 0.03, 0.02, 1.0)
	_label.modulate = accent.lightened(0.4)
	_label.position = Vector3(0.0, 4.16, 0.1)
	_label.no_depth_test = false
	add_child(_label)

func _add_mesh(shape: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: PrimitiveMesh
	match shape:
		"cylinder":
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = size.x
			cylinder.bottom_radius = size.y
			cylinder.height = size.z
			cylinder.radial_segments = 12
			cylinder.rings = 2
			mesh = cylinder
		"sphere":
			var sphere := SphereMesh.new()
			sphere.radius = size.x
			sphere.height = size.y * 2.0
			sphere.radial_segments = 12
			sphere.rings = 6
			mesh = sphere
		"prism":
			var prism := PrismMesh.new()
			prism.size = size
			mesh = prism
		"torus":
			var torus := TorusMesh.new()
			torus.inner_radius = size.y
			torus.outer_radius = size.x
			torus.rings = 32
			torus.ring_segments = 8
			mesh = torus
		_:
			var box := BoxMesh.new()
			box.size = size
			mesh = box
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	add_child(node)
	return node
