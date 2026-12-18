class_name Shockwave
extends Node3D

## An expanding ring of light used by the staff slam and heavy impacts. Three
## layers travel together: a hot core ring, a wide additive halo and a ground
## pool that washes out under the caster. Stacked light reads as a finished
## spell pulse rather than a single wire hoop.

var _ring: MeshInstance3D
var _halo: MeshInstance3D
var _pool: MeshInstance3D
var _core_material: StandardMaterial3D
var _halo_material: StandardMaterial3D
var _pool_material: StandardMaterial3D
var _age := 0.0
var _duration := 0.55
var _max_radius := 3.0
var _start_radius := 0.35
var _light: OmniLight3D
var _color := Color(1.0, 1.0, 1.0, 1.0)
var _vfx_started := false

func setup(color: Color, max_radius := 3.0, duration := 0.55) -> void:
	_max_radius = max_radius
	_duration = duration
	_color = color
	_core_material = _additive(color, 0.9, 0.92)
	_halo_material = _additive(color, 0.35, 0.30)
	_pool_material = _additive(color, 0.22, 0.20)
	_pool_material.albedo_texture = _radial_texture()

	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 5
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.material_override = _core_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.scale = Vector3.ONE * _start_radius
	add_child(_ring)

	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 0.66
	halo_mesh.outer_radius = 1.0
	halo_mesh.rings = 32
	halo_mesh.ring_segments = 4
	_halo = MeshInstance3D.new()
	_halo.mesh = halo_mesh
	_halo.material_override = _halo_material
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.scale = Vector3.ONE * _start_radius
	add_child(_halo)

	_pool = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.2)
	_pool.mesh = quad
	_pool.material_override = _pool_material
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.rotation.x = -PI * 0.5
	_pool.position = Vector3(0.0, -0.04, 0.0)
	_pool.scale = Vector3.ONE * _start_radius
	add_child(_pool)

	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = 2.2
	_light.omni_range = maxf(max_radius, 2.5)
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.4, 0.0)
	add_child(_light)

func _additive(color: Color, energy: float, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	material.emission_energy_multiplier = energy
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func _radial_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.55),
		Color(1.0, 1.0, 1.0, 0.14),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture

func _process(delta: float) -> void:
	_age += delta
	# setup() runs before add_child() in several call sites, so the particle
	# layers are spawned on the first tick once we are in the tree.
	if not _vfx_started:
		_vfx_started = true
		_start_vfx()
	var t := clampf(_age / _duration, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 2.4)
	var radius := lerpf(_start_radius, _max_radius, eased)
	_ring.scale = Vector3(radius, 0.55 + eased * 0.35, radius)
	_halo.scale = Vector3(radius * 1.04, 0.42 + eased * 0.24, radius * 1.04)
	_halo.rotation.y = eased * 0.9
	_pool.scale = Vector3.ONE * radius * 0.72
	var fade := 1.0 - t
	_core_material.albedo_color.a = fade * 0.9
	_core_material.emission_energy_multiplier = fade * 0.9
	_halo_material.albedo_color.a = fade * 0.32
	_pool_material.albedo_color.a = fade * 0.12
	_light.light_energy = fade * 1.6
	if t >= 1.0:
		queue_free()

func _start_vfx() -> void:
	if not VFXKit.enabled():
		return
	var parent := get_parent()
	if parent == null or not parent.is_inside_tree():
		return
	var color := _color
	# Faint telegraph rings (alpha ~0.3) should not throw bright sparks; scale
	# the particle weight by opacity and radius.
	var strength := clampf((color.a - 0.25) / 0.65, 0.0, 1.0)
	if _max_radius < 0.5 or strength <= 0.02:
		return
	var ground := global_position + Vector3(0.0, 0.05, 0.0)
	VFXKit.ring_burst(parent, ground, color, _max_radius, _duration, {
		"amount": roundi(lerpf(12.0, 36.0, strength)),
		"scale": lerpf(0.6, 1.05, strength),
	})
	if strength >= 0.55 and _max_radius >= 1.2:
		VFXKit.embers(parent, ground, color, {
			"shape": "ring",
			"ring_radius": _max_radius * 0.55,
			"ring_inner": _max_radius * 0.34,
			"amount": roundi(lerpf(6.0, 16.0, strength)),
			"lifetime": 0.85,
			"speed_min": 0.25,
			"speed_max": 1.2,
			"gravity": Vector3(0.0, 0.7, 0.0),
			"scale": lerpf(0.5, 0.9, strength),
		})
