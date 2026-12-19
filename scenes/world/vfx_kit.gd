class_name VFXKit
extends RefCounted

## Procedural combat / world VFX helpers built on GPUParticles3D, additive
## billboard flashes and pooled OmniLight3D pulses. Everything is generated in
## code (soft radial textures, colour ramps, scale curves) so the project keeps
## its texture-free, asset-free runtime style.
##
## Every helper is a no-op when running headless (DisplayServer "headless") or
## when the parent is not inside the scene tree, so gameplay tests are
## unaffected. One-shot emitters free themselves after their lifetime.

const MAX_LIVE_LIGHTS := 12

const ADD := true
const MIX := false

static var _soft_tex: GradientTexture2D
static var _smoke_tex: GradientTexture2D
static var _glow_mat: StandardMaterial3D
static var _spark_mat: StandardMaterial3D
static var _smoke_mat: StandardMaterial3D
static var _glow_quad: QuadMesh
static var _spark_quad: QuadMesh
static var _smoke_quad: QuadMesh
static var _curve_cache: Dictionary = {}
static var _ramp_cache: Dictionary = {}
static var _live_lights := 0

# ---------------------------------------------------------------------------
# Shared resources
# ---------------------------------------------------------------------------

static func enabled() -> bool:
	return DisplayServer.get_name() != "headless"

static func _make_radial(sharpness: float, edge_alpha: float, mid_alpha: float) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, sharpness, 0.72, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, mid_alpha),
		Color(1.0, 1.0, 1.0, edge_alpha),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	return texture

static func soft_texture() -> GradientTexture2D:
	if _soft_tex == null:
		_soft_tex = _make_radial(0.22, 0.16, 0.62)
	return _soft_tex

static func smoke_texture() -> GradientTexture2D:
	if _smoke_tex == null:
		_smoke_tex = _make_radial(0.42, 0.22, 0.72)
	return _smoke_tex

static func _particle_material(additive: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = soft_texture() if additive else smoke_texture()
	material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	material.disable_fog = true
	return material

static func _make_quad(size: Vector2, material: StandardMaterial3D) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = material
	return quad

static func _ensure_particle_assets() -> void:
	if _glow_mat != null:
		return
	_glow_mat = _particle_material(true)
	_smoke_mat = _particle_material(false)
	_glow_quad = _make_quad(Vector2(1.0, 1.0), _glow_mat)
	_spark_quad = _make_quad(Vector2(0.26, 1.0), _glow_mat)
	_smoke_quad = _make_quad(Vector2(1.0, 1.0), _smoke_mat)

static func _quad_for(kind: String) -> QuadMesh:
	_ensure_particle_assets()
	match kind:
		"spark":
			return _spark_quad
		"smoke":
			return _smoke_quad
	return _glow_quad

static func _scale_curve(key: String) -> CurveTexture:
	if _curve_cache.has(key):
		return _curve_cache[key]
	var curve := Curve.new()
	curve.min_value = 0.0
	curve.max_value = 2.0
	match key:
		"grow":
			curve.add_point(Vector2(0.0, 0.45))
			curve.add_point(Vector2(0.35, 0.9))
			curve.add_point(Vector2(1.0, 1.45))
		"pop":
			curve.add_point(Vector2(0.0, 0.7))
			curve.add_point(Vector2(0.18, 1.25))
			curve.add_point(Vector2(1.0, 0.55))
		"shrink":
			curve.add_point(Vector2(0.0, 1.1))
			curve.add_point(Vector2(1.0, 0.35))
		"swell":
			curve.add_point(Vector2(0.0, 0.3))
			curve.add_point(Vector2(0.5, 1.0))
			curve.add_point(Vector2(1.0, 0.6))
		_:
			curve.add_point(Vector2(0.0, 1.0))
			curve.add_point(Vector2(1.0, 1.0))
	var texture := CurveTexture.new()
	texture.curve = curve
	texture.width = 64
	_curve_cache[key] = texture
	return texture

## Colour ramp over particle lifetime: fade in quickly, hold mid colour, fade
## out at the end. Cached by colour triple.
static func _color_ramp(start: Color, mid: Color, end: Color) -> GradientTexture1D:
	var key := "%s|%s|%s" % [start.to_html(true), mid.to_html(true), end.to_html(true)]
	if _ramp_cache.has(key):
		return _ramp_cache[key]
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
	gradient.colors = PackedColorArray([
		Color(start.r, start.g, start.b, start.a * 0.0),
		start,
		mid,
		end,
	])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	texture.width = 32
	_ramp_cache[key] = texture
	return texture

static func _with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))

static func _boost(color: Color, white_amount: float, alpha := 1.0) -> Color:
	var w := clampf(white_amount, 0.0, 1.0)
	return Color(lerpf(color.r, 1.0, w), lerpf(color.g, 1.0, w), lerpf(color.b, 1.0, w), clampf(alpha, 0.0, 1.0))

static func _auto_free(node: Node, delay: float) -> void:
	if node.get_tree() == null:
		node.queue_free()
		return
	var timer := node.get_tree().create_timer(maxf(delay, 0.05), true, false, false)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(node):
			node.queue_free()
	)

static func _place(parent: Node, node: Node3D, world_pos: Vector3) -> bool:
	parent.add_child(node)
	if parent is Node3D:
		node.global_position = world_pos
	else:
		node.position = world_pos
	return true

# ---------------------------------------------------------------------------
# Generic emitter
# ---------------------------------------------------------------------------

static func _burst(parent: Node, world_pos: Vector3, color: Color, p: Dictionary) -> GPUParticles3D:
	if not enabled():
		return null
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var lifetime: float = maxf(float(p.get("lifetime", 0.5)), 0.05)
	var amount: int = maxi(int(p.get("amount", 16)), 1)
	var one_shot: bool = bool(p.get("one_shot", true))
	var additive: bool = bool(p.get("additive", true))

	var pm := ParticleProcessMaterial.new()
	var shape: String = str(p.get("shape", "sphere"))
	if shape == "ring":
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		var ring_radius: float = maxf(float(p.get("ring_radius", 0.8)), 0.05)
		pm.emission_ring_radius = ring_radius
		pm.emission_ring_inner_radius = maxf(float(p.get("ring_inner", ring_radius * 0.7)), 0.0)
		pm.emission_ring_height = float(p.get("ring_height", 0.05))
		pm.emission_ring_axis = Vector3.UP
	elif shape == "box":
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3.ONE * float(p.get("radius", 0.2))
	elif shape == "point":
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	else:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = float(p.get("radius", 0.1))

	pm.direction = p.get("direction", Vector3.UP)
	pm.spread = float(p.get("spread", 60.0))
	pm.flatness = float(p.get("flatness", 0.0))
	pm.initial_velocity_min = float(p.get("speed_min", 1.0))
	pm.initial_velocity_max = float(p.get("speed_max", 3.0))
	pm.gravity = p.get("gravity", Vector3(0.0, -6.0, 0.0))
	var damp: float = float(p.get("damping", 1.0))
	pm.damping_min = damp
	pm.damping_max = damp * 1.25
	var smin: float = float(p.get("scale_min", 0.1))
	var smax: float = float(p.get("scale_max", 0.2))
	pm.scale_min = smin
	pm.scale_max = smax
	pm.scale_curve = _scale_curve(str(p.get("scale_curve", "flat")))
	var angle: float = float(p.get("angle", 360.0))
	pm.angle_min = -angle * 0.5
	pm.angle_max = angle * 0.5
	var spin: float = float(p.get("spin", 0.0))
	pm.angular_velocity_min = -spin
	pm.angular_velocity_max = spin
	var radial: float = float(p.get("radial", 0.0))
	pm.radial_accel_min = radial
	pm.radial_accel_max = radial * 1.15
	var tangential: float = float(p.get("tangential", 0.0))
	pm.tangential_accel_min = -tangential
	pm.tangential_accel_max = tangential
	var turb: float = float(p.get("turbulence", 0.0))
	if turb > 0.0:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = turb
		pm.turbulence_noise_scale = float(p.get("turbulence_scale", 2.4))
		pm.turbulence_influence_min = 0.05
		pm.turbulence_influence_max = 0.18
	pm.particle_flag_align_y = bool(p.get("align_y", false))
	pm.particle_flag_disable_z = bool(p.get("billboard_flat", false))

	var start: Color = p.get("ramp_start", _boost(color, 0.4, 1.0))
	var mid: Color = p.get("ramp_mid", _with_alpha(color, 0.85))
	var end: Color = p.get("ramp_end", _with_alpha(color.darkened(0.25), 0.0))
	pm.color = Color(1.0, 1.0, 1.0, 1.0)
	pm.color_ramp = _color_ramp(start, mid, end)

	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = one_shot
	particles.explosiveness = float(p.get("explosiveness", 0.9))
	particles.randomness = float(p.get("randomness", 0.55))
	particles.fixed_fps = int(p.get("fixed_fps", 30))
	particles.local_coords = false
	particles.draw_pass_1 = _quad_for(str(p.get("quad", "glow" if additive else "smoke")))
	particles.process_material = pm
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-14.0, -14.0, -14.0), Vector3(28.0, 28.0, 28.0))
	if p.has("preprocess"):
		particles.preprocess = float(p.get("preprocess", 0.0))
	_place(parent, particles, world_pos)
	particles.emitting = true
	if one_shot:
		_auto_free(particles, lifetime + 1.25)
	return particles

# ---------------------------------------------------------------------------
# Convenience burst presets
# ---------------------------------------------------------------------------

## Bright additive streak sparks thrown from a point.
## opts: amount, lifetime, speed, spread, direction, gravity, scale, radius, quad("spark"/"glow"), align, explosiveness.
static func sparks(parent: Node, world_pos: Vector3, color: Color, opts: Dictionary = {}) -> GPUParticles3D:
	var sc: float = float(opts.get("scale", 1.0))
	var spd: float = float(opts.get("speed", 5.0)) * (0.75 + sc * 0.35)
	var life: float = float(opts.get("lifetime", 0.42))
	var quad: String = str(opts.get("quad", "spark"))
	var p := {
		"amount": int(opts.get("amount", roundi(14.0 * minf(sc, 2.0) + 4.0))),
		"lifetime": life,
		"explosiveness": float(opts.get("explosiveness", 0.92)),
		"shape": "sphere",
		"radius": float(opts.get("radius", 0.08)),
		"direction": opts.get("direction", Vector3.UP),
		"spread": float(opts.get("spread", 68.0)),
		"speed_min": spd * 0.45,
		"speed_max": spd * (1.15 + float(opts.get("speed_var", 0.45))),
		"gravity": opts.get("gravity", Vector3(0.0, -11.0, 0.0)),
		"damping": float(opts.get("damping", 1.4)),
		"scale_min": 0.2 * sc,
		"scale_max": 0.42 * sc,
		"scale_curve": str(opts.get("scale_curve", "shrink")),
		"quad": quad,
		"align_y": bool(opts.get("align", quad == "spark")),
		"additive": true,
		"ramp_start": _boost(color, 0.55, 1.0),
		"ramp_mid": _boost(color, 0.15, 0.9),
		"ramp_end": _with_alpha(color.darkened(0.3), 0.0),
		"spin": float(opts.get("spin", 0.0)),
		"turbulence": float(opts.get("turbulence", 0.0)),
	}
	if opts.has("ramp_end"):
		p["ramp_end"] = opts["ramp_end"]
	return _burst(parent, world_pos, color, p)

## Small additive embers / motes drifting upward with flicker via turbulence.
static func embers(parent: Node, world_pos: Vector3, color: Color, opts: Dictionary = {}) -> GPUParticles3D:
	var sc: float = float(opts.get("scale", 1.0))
	var p := {
		"amount": int(opts.get("amount", roundi(14.0 * minf(sc, 2.5) + 4.0))),
		"lifetime": float(opts.get("lifetime", 1.05)),
		"explosiveness": float(opts.get("explosiveness", 0.72)),
		"shape": str(opts.get("shape", "sphere")),
		"radius": float(opts.get("radius", 0.32 * sc)),
		"ring_radius": float(opts.get("ring_radius", 0.8)),
		"ring_inner": float(opts.get("ring_inner", 0.5)),
		"ring_height": float(opts.get("ring_height", 0.08)),
		"radial": float(opts.get("radial", 0.0)),
		"tangential": float(opts.get("tangential", 0.0)),
		"direction": opts.get("direction", Vector3.UP),
		"spread": float(opts.get("spread", 80.0)),
		"speed_min": float(opts.get("speed_min", 0.35)),
		"speed_max": float(opts.get("speed_max", 1.7)),
		"gravity": opts.get("gravity", Vector3(0.0, 1.35, 0.0)),
		"damping": float(opts.get("damping", 0.55)),
		"scale_min": float(opts.get("scale_min", 0.07)) * sc,
		"scale_max": float(opts.get("scale_max", 0.15)) * sc,
		"scale_curve": str(opts.get("scale_curve", "shrink")),
		"quad": str(opts.get("quad", "glow")),
		"align_y": false,
		"additive": true,
		"ramp_start": _boost(color, 0.45, 0.95),
		"ramp_mid": _with_alpha(_boost(color, 0.1, 1.0), float(opts.get("mid_alpha", 0.9))),
		"ramp_end": _with_alpha(color.darkened(0.2), 0.0),
		"spin": float(opts.get("spin", 0.0)),
		"turbulence": float(opts.get("turbulence", 0.9)),
		"turbulence_scale": float(opts.get("turbulence_scale", 2.2)),
	}
	return _burst(parent, world_pos, color, p)

## Soft smoky novelty puff (MIX blend) for footfalls, landings and dust kicks.
## opts: amount, lifetime, speed, scale, radius, direction, color(optional tint), color_end, raising.
static func dust(parent: Node, world_pos: Vector3, color: Color, opts: Dictionary = {}) -> GPUParticles3D:
	var sc: float = float(opts.get("scale", 0.8))
	var p := {
		"amount": int(opts.get("amount", 9)),
		"lifetime": float(opts.get("lifetime", 0.8)),
		"explosiveness": float(opts.get("explosiveness", 0.8)),
		"shape": str(opts.get("shape", "sphere")),
		"radius": float(opts.get("radius", 0.22)),
		"ring_radius": float(opts.get("ring_radius", 0.5)),
		"ring_inner": float(opts.get("ring_inner", 0.3)),
		"ring_height": float(opts.get("ring_height", 0.15)),
		"direction": opts.get("direction", Vector3.UP),
		"spread": float(opts.get("spread", 78.0)),
		"flatness": float(opts.get("flatness", 0.35)),
		"speed_min": float(opts.get("speed_min", 0.45)) * (0.7 + sc * 0.3),
		"speed_max": float(opts.get("speed_max", 1.5)) * (0.7 + sc * 0.3),
		"gravity": opts.get("gravity", Vector3(0.0, 0.3, 0.0)),
		"damping": float(opts.get("damping", 1.7)),
		"scale_min": float(opts.get("scale_min", 0.55)) * sc,
		"scale_max": float(opts.get("scale_max", 1.0)) * sc,
		"scale_curve": str(opts.get("scale_curve", "grow")),
		"quad": "smoke",
		"align_y": false,
		"additive": false,
		"angle": 360.0,
		"spin": float(opts.get("spin", 35.0)),
		"ramp_start": _with_alpha(color, 0.0),
		"ramp_mid": _with_alpha(color, float(opts.get("alpha", 0.42))),
		"ramp_end": _with_alpha(color.darkened(0.18), 0.0),
	}
	return _burst(parent, world_pos, color, p)

## Ambient sparkle motes (rewards, chests, relic pickups, stations).
static func motes(parent: Node, world_pos: Vector3, color: Color, opts: Dictionary = {}) -> GPUParticles3D:
	var o := {
		"lifetime": 1.3,
		"explosiveness": 0.35,
		"radius": 0.38,
		"spread": 55.0,
		"speed_min": 0.25,
		"speed_max": 1.1,
		"gravity": Vector3(0.0, 0.9, 0.0),
		"damping": 0.5,
		"scale_min": 0.07,
		"scale_max": 0.16,
		"amount": 18,
		"turbulence": 1.1,
		"mid_alpha": 0.95,
	}
	o.merge(opts, true)
	return embers(parent, world_pos, color, o)

## Expanding ring of additive motes on the ground plane. Combines naturally
## with a Shockwave mesh ring.
## opts: amount, scale, height.
static func ring_burst(parent: Node, world_pos: Vector3, color: Color, radius: float, duration: float = 0.4, opts: Dictionary = {}) -> GPUParticles3D:
	var r: float = maxf(radius, 0.3)
	var d: float = maxf(duration, 0.1)
	var sc: float = float(opts.get("scale", 1.0))
	var p := {
		"amount": int(opts.get("amount", 26)),
		"lifetime": d * 1.45,
		"explosiveness": 0.9,
		"shape": "ring",
		"ring_radius": r * 0.42,
		"ring_inner": r * 0.3,
		"ring_height": float(opts.get("height", 0.05)),
		"direction": Vector3.UP,
		"spread": 180.0,
		"speed_min": 0.15,
		"speed_max": 0.85,
		"gravity": Vector3(0.0, 0.35, 0.0),
		"damping": 2.2,
		"radial": r / d * 1.25,
		"scale_min": 0.2 * sc,
		"scale_max": 0.38 * sc,
		"scale_curve": "shrink",
		"quad": "glow",
		"align_y": false,
		"additive": true,
		"ramp_start": _boost(color, 0.4, 0.95),
		"ramp_mid": _boost(color, 0.05, 0.8),
		"ramp_end": _with_alpha(color, 0.0),
	}
	return _burst(parent, world_pos, color, p)

# ---------------------------------------------------------------------------
# Combined effect presets
# ---------------------------------------------------------------------------

static func _flash_fade(a: float, material: StandardMaterial3D, color: Color) -> void:
	if is_instance_valid(material):
		material.albedo_color = Color(color.r, color.g, color.b, a)

static func _free_if_valid(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()

## Billboard additive core flash that pops and fades.
static func flash(parent: Node, world_pos: Vector3, color: Color, size: float = 1.0, duration: float = 0.18) -> MeshInstance3D:
	if not enabled():
		return null
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = soft_texture()
	material.albedo_color = _boost(color, 0.35, 1.0)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	material.disable_fog = true
	material.no_depth_test = false
	material.render_priority = 2
	var mesh_instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = material
	mesh_instance.mesh = quad
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.scale = Vector3.ONE * size * 0.55
	_place(parent, mesh_instance, world_pos)
	var tween := mesh_instance.create_tween().set_parallel(true)
	tween.tween_property(mesh_instance, "scale", Vector3.ONE * size * 1.25, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(_flash_fade.bind(material, color), 1.0, 0.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(_free_if_valid.bind(mesh_instance))
	return mesh_instance

## Pooled OmniLight3D pulse that decays to zero and frees itself.
static func light_burst(parent: Node, world_pos: Vector3, color: Color, energy: float = 3.0, radius: float = 6.0, duration: float = 0.3) -> OmniLight3D:
	if not enabled():
		return null
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	if _live_lights >= MAX_LIVE_LIGHTS or energy <= 0.01:
		return null
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = maxf(radius, 1.0)
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	light.light_specular = 0.6
	_live_lights += 1
	light.tree_exited.connect(func() -> void: _live_lights = maxi(_live_lights - 1, 0))
	_place(parent, light, world_pos)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, maxf(duration, 0.05)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(_free_if_valid.bind(light))
	return light

## Lightweight hit / projectile impact: flash + sparks + tiny light.
## opts: dust(bool), light(bool), direction(Vector3), amount(int), big(bool).
static func impact(parent: Node, world_pos: Vector3, color: Color, scale: float = 1.0, opts: Dictionary = {}) -> void:
	if not enabled():
		return
	var sc: float = clampf(scale, 0.35, 3.0)
	var dir: Vector3 = opts.get("direction", Vector3.UP)
	flash(parent, world_pos, color, 0.95 * sc, 0.15)
	sparks(parent, world_pos, color, {
		"scale": 0.72 * sc,
		"speed": 5.6 + 2.4 * sc,
		"lifetime": 0.3 + 0.08 * sc,
		"spread": 80.0,
		"direction": dir,
		"gravity": Vector3(0.0, -9.5, 0.0),
		"amount": int(opts.get("amount", roundi(8.0 + 6.0 * sc))),
	})
	if opts.get("big", false) or sc >= 0.95:
		light_burst(parent, world_pos, color, 2.2 * sc, 3.2 * sc + 1.2, 0.2)
	if opts.get("dust", false):
		dust(parent, world_pos, opts.get("dust_color", Color(0.62, 0.58, 0.52)), {
			"scale": 0.55 * sc,
			"amount": 5,
			"lifetime": 0.55,
			"speed_max": 1.2,
		})
	if opts.get("embers", false):
		embers(parent, world_pos, color, {
			"scale": 0.6 * sc,
			"amount": 8,
			"lifetime": 0.8,
		})

## Full spell detonation: core flash, streak sparks, embers, dust ring, motes
## and a decaying light pulse. Pairs with Shockwave mesh rings.
static func explosion(parent: Node, world_pos: Vector3, color: Color, radius: float = 1.6, opts: Dictionary = {}) -> void:
	if not enabled():
		return
	var r: float = clampf(radius, 0.6, 7.0)
	var sc: float = clampf(r / 1.6, 0.55, 3.2)
	var ground := world_pos
	flash(parent, world_pos + Vector3(0.0, 0.25, 0.0), color, r * 1.9, 0.24)
	flash(parent, world_pos + Vector3(0.0, 0.25, 0.0), _boost(color, 0.65), r * 0.85, 0.14)
	light_burst(parent, world_pos + Vector3(0.0, 0.5, 0.0), color, 4.6 * sc, 3.6 * r, 0.34)
	# Core streak sparks fountaining upward.
	sparks(parent, world_pos + Vector3(0.0, 0.2, 0.0), color, {
		"scale": 1.05 * sc,
		"speed": 6.5 * sqrt(sc),
		"lifetime": 0.5 + 0.1 * sc,
		"spread": 86.0,
		"gravity": Vector3(0.0, -13.0, 0.0),
		"amount": roundi(18.0 * minf(sc, 2.2) + 6.0),
	})
	# Low outward sparks skimming the ground.
	sparks(parent, ground + Vector3(0.0, 0.12, 0.0), color, {
		"scale": 0.62 * sc,
		"speed": 5.2 * sqrt(sc),
		"lifetime": 0.38,
		"spread": 32.0,
		"direction": Vector3.UP,
		"quad": "glow",
		"align": false,
		"gravity": Vector3(0.0, -4.0, 0.0),
		"amount": roundi(12.0 * minf(sc, 2.0) + 4.0),
		"ramp_end": _with_alpha(color, 0.0),
	})
	# Floating embers.
	embers(parent, world_pos + Vector3(0.0, 0.3, 0.0), color, {
		"scale": 0.95 * sc,
		"radius": 0.38 * r,
		"lifetime": 1.15 + 0.25 * minf(sc, 2.0),
		"amount": roundi(16.0 * minf(sc, 2.2) + 4.0),
		"speed_min": 0.5,
		"speed_max": 2.4,
		"gravity": Vector3(0.0, 1.5, 0.0),
	})
	# Ground-hugging dust ring.
	var dust_tint: Color = opts.get("dust_color", Color(0.6, 0.56, 0.5))
	var dust_col := Color(
		lerpf(dust_tint.r, color.r, 0.12),
		lerpf(dust_tint.g, color.g, 0.12),
		lerpf(dust_tint.b, color.b, 0.12)
	)
	dust(parent, ground + Vector3(0.0, 0.18, 0.0), dust_col, {
		"scale": 0.95 * sc,
		"amount": roundi(12.0 * minf(sc, 2.0) + 4.0),
		"lifetime": 0.95,
		"radius": 0.22 * r,
		"speed_min": 1.0,
		"speed_max": 3.2 * sqrt(sc),
		"spread": 85.0,
		"flatness": 0.55,
		"alpha": 0.4,
	})
	ring_burst(parent, ground + Vector3(0.0, 0.06, 0.0), color, r, 0.38, {"scale": 0.75 + 0.3 * sc})

# ---------------------------------------------------------------------------
# Continuous helpers
# ---------------------------------------------------------------------------

## Continuous emitter meant to be parented to a moving projectile / companion.
## Emits world-space particles so they lag behind as a glowing trail.
## opts: amount, lifetime, scale, speed, radius, gravity, quad, direction, spread, blend("add"/"mix"), color_end, life, preprocess, emissive.
static func trail(parent: Node, color: Color, opts: Dictionary = {}) -> GPUParticles3D:
	if not enabled():
		return null
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var additive: bool = str(opts.get("blend", "add")) != "mix" and bool(opts.get("additive", true))
	var sc: float = float(opts.get("scale", 0.16))
	var life: float = float(opts.get("lifetime", 0.45))
	var quad: String = str(opts.get("quad", "glow" if additive else "smoke"))
	var amount: int = maxi(int(opts.get("amount", roundi(12.0 + 14.0 * sc / 0.16 * 0.5))), 3)
	var p := {
		"amount": amount,
		"lifetime": life,
		"one_shot": false,
		"explosiveness": float(opts.get("explosiveness", 0.0)),
		"shape": "sphere",
		"radius": float(opts.get("radius", 0.05)),
		"direction": opts.get("direction", Vector3.UP),
		"spread": float(opts.get("spread", 180.0)),
		"speed_min": float(opts.get("speed", 0.15)) * 0.3,
		"speed_max": float(opts.get("speed", 0.15)) * 1.5,
		"gravity": opts.get("gravity", Vector3(0.0, 0.55, 0.0) if additive else Vector3(0.0, 0.2, 0.0)),
		"damping": float(opts.get("damping", 1.1)),
		"scale_min": sc * float(opts.get("scale_min", 0.6)),
		"scale_max": sc * float(opts.get("scale_max", 1.05)),
		"scale_curve": str(opts.get("scale_curve", "shrink")),
		"quad": quad,
		"align_y": bool(opts.get("align_y", false)),
		"additive": additive,
		"angle": 360.0,
		"spin": float(opts.get("spin", 0.0)),
		"turbulence": float(opts.get("turbulence", 0.25 if additive else 0.0)),
		"turbulence_scale": 2.0,
		"preprocess": life * float(opts.get("preprocess", 0.6)),
	}
	if additive:
		var end_color: Color = opts.get("color_end", _boost(color, 0.0, 0.0))
		p["ramp_start"] = opts.get("ramp_start", _boost(color, 0.4, 1.0))
		p["ramp_mid"] = opts.get("ramp_mid", _with_alpha(_boost(color, 0.12, 1.0), 0.8))
		p["ramp_end"] = _with_alpha(end_color, 0.0)
	else:
		var tint: Color = opts.get("color", Color(0.62, 0.58, 0.52))
		p["ramp_start"] = _with_alpha(tint, 0.0)
		p["ramp_mid"] = _with_alpha(tint, float(opts.get("alpha", 0.35)))
		p["ramp_end"] = _with_alpha(tint.darkened(0.2), 0.0)
	var particles := _burst(parent, Vector3.ZERO, color, p)
	if particles != null:
		particles.position = Vector3.ZERO
	return particles

## Stop a continuous emitter and free it once its live particles have expired.
static func stop_emitter(emitter: GPUParticles3D, linger: float) -> void:
	if emitter == null or not is_instance_valid(emitter):
		return
	emitter.emitting = false
	_auto_free(emitter, maxf(linger, 0.05))

## Add a small constant ember/bubble/drip emitter (non one-shot). Returns the
## emitter so callers can toggle `emitting` or free it.
## opts: amount, lifetime, speed, radius, scale, gravity, shape, spread, turbulence.
static func ambient_emitter(parent: Node, local_pos: Vector3, color: Color, opts: Dictionary = {}) -> GPUParticles3D:
	if not enabled():
		return null
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var sc: float = float(opts.get("scale", 0.14))
	var life: float = float(opts.get("lifetime", 1.6))
	var additive: bool = bool(opts.get("additive", true))
	var p := {
		"amount": int(opts.get("amount", 12)),
		"lifetime": life,
		"one_shot": false,
		"explosiveness": float(opts.get("explosiveness", 0.15)),
		"shape": str(opts.get("shape", "sphere")),
		"radius": float(opts.get("radius", 0.6)),
		"ring_radius": float(opts.get("ring_radius", 0.9)),
		"ring_inner": float(opts.get("ring_inner", 0.6)),
		"ring_height": float(opts.get("ring_height", 0.1)),
		"radial": float(opts.get("radial", 0.0)),
		"tangential": float(opts.get("tangential", 0.0)),
		"direction": opts.get("direction", Vector3.UP),
		"spread": float(opts.get("spread", 35.0)),
		"speed_min": float(opts.get("speed_min", 0.15)),
		"speed_max": float(opts.get("speed_max", 0.8)),
		"gravity": opts.get("gravity", Vector3(0.0, 0.4, 0.0)),
		"damping": float(opts.get("damping", 0.3)),
		"scale_min": sc * 0.6,
		"scale_max": sc,
		"scale_curve": str(opts.get("scale_curve", "swell")),
		"quad": str(opts.get("quad", "glow" if additive else "smoke")),
		"align_y": false,
		"additive": additive,
		"angle": 360.0,
		"spin": float(opts.get("spin", 20.0)),
		"turbulence": float(opts.get("turbulence", 0.6)),
		"preprocess": life * 0.8,
	}
	if additive:
		p["ramp_start"] = _boost(color, 0.3, 0.0)
		p["ramp_mid"] = _with_alpha(_boost(color, 0.12, 1.0), float(opts.get("alpha", 0.85)))
		p["ramp_end"] = _with_alpha(color, 0.0)
	else:
		p["ramp_start"] = _with_alpha(color, 0.0)
		p["ramp_mid"] = _with_alpha(color, float(opts.get("alpha", 0.35)))
		p["ramp_end"] = _with_alpha(color.darkened(0.2), 0.0)
	var particles := _burst(parent, Vector3.ZERO, color, p)
	if particles != null:
		particles.position = local_pos
	return particles
