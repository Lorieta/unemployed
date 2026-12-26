class_name Projectile
extends Node3D

## Arrows and foxfire wisps. Arrows fly straight, wisps curve after their target.
## Both report a hit back to the caster so quests and damage numbers stay in sync.

signal hit_target(target: Node, amount: float)

var _kind := "arrow"
var _velocity := Vector3.ZERO
var _target: Node3D
var _damage := 10.0
var _color := Color(0.9, 0.85, 0.6, 1.0)
var _life := 3.0
var _hit_radius := 0.85
var _gravity := 0.0
var _turn_rate := 7.0
var _impacted := false
var _options: Dictionary = {}
var _pierce := 0
var _explode_radius := 0.0
var _explode_damage := 0.0
var _slow_factor := 0.0
var _slow_duration := 0.0
var _hit_nodes := {}
var _exploded := false

func configure(kind: String, direction: Vector3, target: Node3D, damage: float, color: Color, options := {}) -> void:
	_kind = kind
	_target = target
	_damage = damage
	_color = color
	_options = options
	_pierce = maxi(0, int(options.get("pierce", 0)))
	_explode_radius = float(options.get("explode_radius", 0.0))
	_explode_damage = float(options.get("explode_damage", 0.0))
	_slow_factor = float(options.get("slow", 0.0))
	_slow_duration = float(options.get("slow_duration", 0.0))
	_turn_rate = float(options.get("homing", 7.0 if kind == "wisp" else 0.0))
	var dir := direction.normalized()
	match kind:
		"arrow":
			_velocity = dir * 26.0
			_gravity = 2.4
			_life = 3.0
			_hit_radius = 0.95
			_build_arrow(dir)
		"rain_arrow":
			_velocity = dir * 20.0
			_gravity = 16.0
			_life = 3.0
			_hit_radius = 0.9
			_build_arrow(dir)
		"dagger":
			_velocity = dir * 22.0
			_gravity = 1.4
			_life = 2.2
			_hit_radius = 0.8
			_build_dagger(dir)
		"wave":
			_velocity = dir * 21.0
			_life = 2.4
			_hit_radius = 1.0
			_pierce = maxi(_pierce, 999)
			_build_wave(dir)
		"bolt":
			_velocity = dir * 23.0
			_life = 2.6
			_hit_radius = 0.95
			_build_orb(0.15, 1.15, true)
			_face(dir)
		"fireball":
			_velocity = dir * 16.0
			_life = 3.4
			_hit_radius = 1.05
			_build_orb(0.22, 1.45, true)
			_face(dir)
		"ice_lance":
			_velocity = dir * 22.0
			_life = 3.0
			_hit_radius = 0.95
			_build_ice_lance(dir)
		_:
			_velocity = dir * 9.5
			_life = 4.0
			_hit_radius = 0.8
			_turn_rate = 8.5
			_build_wisp()
	_attach_vfx_trail()
	_attach_shape_sig()

## Layered GPUParticles3D trail behind the flying body. World-space particles
## smear out into the familiar glowing wake while the mesh keeps its shape.
func _attach_vfx_trail() -> void:
	if not VFXKit.enabled() or not is_inside_tree():
		return
	var c := _color
	var soft := Color(c.r, c.g, c.b, 0.45)
	var softer := Color(c.r, c.g, c.b, 0.3)
	match _kind:
		"arrow", "rain_arrow":
			VFXKit.trail(self, c, {"amount": 7, "lifetime": 0.2, "scale": 0.07, "speed": 0.05, "gravity": Vector3(0.0, 0.2, 0.0), "ramp_mid": soft})
		"dagger":
			VFXKit.trail(self, c, {"amount": 12, "lifetime": 0.28, "scale": 0.15, "speed": 0.1, "gravity": Vector3(0.0, 0.15, 0.0), "ramp_mid": soft, "spin": 60.0})
		"wave":
			VFXKit.trail(self, c, {"amount": 24, "lifetime": 0.34, "scale": 0.34, "speed": 0.28, "gravity": Vector3(0.0, 0.35, 0.0), "spread": 160.0, "ramp_mid": Color(c.r, c.g, c.b, 0.7)})
		"bolt":
			VFXKit.trail(self, c, {"amount": 15, "lifetime": 0.34, "scale": 0.17, "speed": 0.22, "gravity": Vector3(0.0, 0.55, 0.0), "turbulence": 0.7, "ramp_mid": soft})
		"fireball":
			VFXKit.trail(self, c, {"amount": 26, "lifetime": 0.48, "scale": 0.27, "speed": 0.3, "gravity": Vector3(0.0, 1.5, 0.0), "turbulence": 1.2, "spin": 45.0, "color_end": Color(0.55, 0.12, 0.04, 0.0), "ramp_mid": Color(1.0, 0.62, 0.22, 0.9)})
			VFXKit.trail(self, c, {"blend": "mix", "color": Color(0.2, 0.17, 0.15), "amount": 12, "lifetime": 0.65, "scale": 0.5, "speed": 0.22, "quad": "smoke", "gravity": Vector3(0.0, 0.9, 0.0), "alpha": 0.34, "scale_curve": "grow"})
		"ice_lance":
			VFXKit.trail(self, c, {"amount": 17, "lifetime": 0.36, "scale": 0.16, "speed": 0.12, "gravity": Vector3(0.0, -0.15, 0.0), "turbulence": 0.35, "spin": 30.0, "ramp_mid": soft})
			VFXKit.trail(self, c, {"blend": "mix", "color": Color(0.74, 0.88, 1.0), "amount": 8, "lifetime": 0.38, "scale": 0.26, "speed": 0.1, "quad": "smoke", "gravity": Vector3(0.0, -0.1, 0.0), "alpha": 0.24, "scale_curve": "grow"})
		_:
			VFXKit.trail(self, c, {"amount": 17, "lifetime": 0.42, "scale": 0.17, "speed": 0.2, "gravity": Vector3(0.0, 0.45, 0.0), "turbulence": 1.0, "spin": 30.0, "ramp_mid": softer, "ramp_start": Color(c.r, c.g, c.b, 0.9)})

func _attach_shape_sig() -> void:
	# Per-skill shape accent (passed via options.sig). Keeps each skill projectile readable.
	var sig := str(_options.get("sig", ""))
	if sig == "":
		return
	var mat := _make_emissive(_color.lightened(0.2), 1.6)
	match sig:
		"arrow", "diamond":
			var p := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = Vector3(0.18, 0.02, 0.18)
			p.mesh = m
			p.material_override = mat
			p.rotation.y = PI * 0.25
			p.position = Vector3(0.0, 0.0, 0.08)
			add_child(p)
		"flame":
			for i in 3:
				var s := MeshInstance3D.new()
				var m := SphereMesh.new()
				m.radius = 0.05
				m.height = 0.10
				s.mesh = m
				s.material_override = mat
				s.position = Vector3((float(i) - 1.0) * 0.08, 0.0, 0.12 + float(i % 2) * 0.04)
				add_child(s)
		"bolt":
			var b := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = Vector3(0.03, 0.03, 0.28)
			b.mesh = m
			b.material_override = mat
			b.rotation.x = 0.35
			b.position = Vector3(0.0, 0.0, 0.1)
			add_child(b)
		"thorn":
			for i in 2:
				var t := MeshInstance3D.new()
				var m := BoxMesh.new()
				m.size = Vector3(0.03, 0.03, 0.18)
				t.mesh = m
				t.material_override = mat
				t.position = Vector3((float(i) * 2.0 - 1.0) * 0.07, 0.0, 0.0)
				t.rotation.y = (float(i) * 2.0 - 1.0) * 0.5
				add_child(t)
		"hex", "nova", "star":
			var ring := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = 0.09
			t.outer_radius = 0.13
			t.rings = 8
			t.ring_segments = 6 if sig == "hex" else 8
			ring.mesh = t
			ring.material_override = mat
			ring.rotation.x = PI * 0.5
			ring.position = Vector3(0.0, 0.0, 0.06)
			add_child(ring)
		"crescent":
			var c := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = Vector3(0.28, 0.02, 0.06)
			c.mesh = m
			c.material_override = mat
			c.position = Vector3(0.0, 0.0, 0.08)
			add_child(c)
		"spiral":
			for i in 4:
				var a := float(i) * PI * 0.5
				var s := MeshInstance3D.new()
				var m := BoxMesh.new()
				m.size = Vector3(0.04, 0.04, 0.04)
				s.mesh = m
				s.material_override = mat
				s.position = Vector3(cos(a) * 0.09, sin(a) * 0.09, float(i) * 0.04)
				add_child(s)
		_:
			pass

func _face(direction: Vector3) -> void:
	if direction.length_squared() > 0.001:
		look_at(global_position + direction.normalized() * 4.0, Vector3.UP)


func _build_arrow(direction: Vector3) -> void:
	var shaft_material := StandardMaterial3D.new()
	shaft_material.albedo_color = Color(0.62, 0.46, 0.26, 1.0)
	shaft_material.roughness = 0.8

	var shaft := MeshInstance3D.new()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.012
	shaft_mesh.bottom_radius = 0.012
	shaft_mesh.height = 0.72
	shaft_mesh.radial_segments = 5
	shaft.mesh = shaft_mesh
	shaft.material_override = shaft_material
	shaft.rotation.x = PI * 0.5
	add_child(shaft)

	var tip := MeshInstance3D.new()
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.024
	tip_mesh.height = 0.12
	tip_mesh.radial_segments = 4
	tip.mesh = tip_mesh
	tip.material_override = _make_emissive(Color(0.72, 0.78, 0.88, 1.0), 0.25)
	tip.rotation.x = -PI * 0.5
	tip.position = Vector3(0.0, 0.0, -0.4)
	add_child(tip)

	for i in 2:
		var fletch := MeshInstance3D.new()
		var fletch_mesh := BoxMesh.new()
		fletch_mesh.size = Vector3(0.012, 0.07, 0.12)
		fletch.mesh = fletch_mesh
		fletch.material_override = _make_emissive(_color.darkened(0.15), 0.0)
		fletch.position = Vector3(0.0, 0.0, 0.29)
		fletch.rotation.z = float(i) * PI * 0.5 + 0.4
		add_child(fletch)

	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 0.25
	light.omni_range = 1.2
	light.shadow_enabled = false
	add_child(light)
	_add_bloom(0.24, _color, 0.14)

	global_position = global_position - direction * 0.0
	look_at(global_position + direction * 4.0, Vector3.UP)

func _build_dagger(direction: Vector3) -> void:
	var blade := MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.045, 0.012, 0.34)
	blade.mesh = blade_mesh
	blade.material_override = _make_emissive(_color, 1.2)
	blade.position = Vector3(0.0, 0.0, -0.12)
	add_child(blade)

	var tip := MeshInstance3D.new()
	var tip_mesh := PrismMesh.new()
	tip_mesh.size = Vector3(0.05, 0.05, 0.10)
	tip.mesh = tip_mesh
	tip.material_override = _make_emissive(_color.lightened(0.25), 1.8)
	tip.rotation.x = -PI * 0.5
	tip.position = Vector3(0.0, 0.0, -0.34)
	add_child(tip)

	var grip := MeshInstance3D.new()
	var grip_mesh := BoxMesh.new()
	grip_mesh.size = Vector3(0.05, 0.05, 0.10)
	grip.mesh = grip_mesh
	grip.material_override = _make_emissive(Color(0.24, 0.16, 0.12, 1.0), 0.0)
	grip.position = Vector3(0.0, 0.0, 0.08)
	add_child(grip)

	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 0.5
	light.omni_range = 1.5
	light.shadow_enabled = false
	add_child(light)
	_add_bloom(0.42, _color, 0.35)
	_face(direction)

func _build_wave(direction: Vector3) -> void:
	var crescent := MeshInstance3D.new()
	var crescent_mesh := BoxMesh.new()
	crescent_mesh.size = Vector3(1.15, 0.55, 0.09)
	crescent.mesh = crescent_mesh
	crescent.material_override = _make_emissive(_color, 2.4)
	crescent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crescent)

	var core := MeshInstance3D.new()
	var core_mesh := BoxMesh.new()
	core_mesh.size = Vector3(0.72, 0.24, 0.12)
	core.mesh = core_mesh
	core.material_override = _make_glow(_color.lightened(0.25))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 1.3
	light.omni_range = 2.8
	light.shadow_enabled = false
	add_child(light)
	_add_bloom(1.9, _color, 0.30)
	_face(direction)

func _build_orb(radius: float, energy: float, with_tail: bool) -> void:
	var core_col := _color
	var shell_col := _color
	var tail_col := _color
	if _kind == "fireball":
		core_col = Color(1.0, 0.92, 0.62)
		shell_col = Color(1.0, 0.45, 0.12)
		tail_col = Color(1.0, 0.28, 0.06)
	var orb := MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = radius
	orb_mesh.height = radius * 2.0
	orb_mesh.radial_segments = 10
	orb_mesh.rings = 6
	orb.mesh = orb_mesh
	orb.material_override = _make_emissive(core_col if _kind == "fireball" else _color, energy * 2.2)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)

	var halo := MeshInstance3D.new()
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = radius * 1.8
	halo_mesh.height = radius * 3.6
	halo_mesh.radial_segments = 10
	halo_mesh.rings = 6
	halo.mesh = halo_mesh
	halo.material_override = _make_glow(shell_col)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	if with_tail:
		var tail := MeshInstance3D.new()
		var tail_mesh := CylinderMesh.new()
		tail_mesh.top_radius = 0.004
		tail_mesh.bottom_radius = radius * 0.65
		tail_mesh.height = radius * 3.2
		tail_mesh.radial_segments = 6
		tail.mesh = tail_mesh
		tail.material_override = _make_glow(tail_col)
		tail.rotation.x = -PI * 0.5
		tail.position = Vector3(0.0, 0.0, radius * 1.9)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tail)

	if _kind == "fireball":
		# Dark smoke core/trail shell for realism.
		var smoke := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = radius * 0.85
		sm.height = radius * 1.7
		sm.radial_segments = 8
		sm.rings = 5
		smoke.mesh = sm
		var smoke_mat := StandardMaterial3D.new()
		smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke_mat.albedo_color = Color(0.15, 0.12, 0.10, 0.35)
		smoke_mat.roughness = 1.0
		smoke.material_override = smoke_mat
		smoke.position = Vector3(0.0, 0.0, radius * 0.4)
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smoke)

	var light := OmniLight3D.new()
	light.light_color = shell_col
	light.light_energy = 1.2 * energy
	light.omni_range = 2.6 * energy
	light.shadow_enabled = false
	add_child(light)
	_add_bloom(radius * 5.5, shell_col, 0.50)

func _build_ice_lance(direction: Vector3) -> void:
	var shaft := MeshInstance3D.new()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.06
	shaft_mesh.bottom_radius = 0.015
	shaft_mesh.height = 1.0
	shaft_mesh.radial_segments = 6
	shaft.mesh = shaft_mesh
	shaft.material_override = _make_emissive(_color, 2.0)
	shaft.rotation.x = -PI * 0.5
	shaft.position = Vector3(0.0, 0.0, -0.18)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)

	var halo := MeshInstance3D.new()
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.20
	halo_mesh.height = 0.40
	halo_mesh.radial_segments = 8
	halo_mesh.rings = 5
	halo.mesh = halo_mesh
	halo.material_override = _make_glow(_color)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 1.0
	light.omni_range = 2.2
	light.shadow_enabled = false
	add_child(light)
	_add_bloom(0.7, _color, 0.45)
	_face(direction)

func _build_wisp() -> void:
	var orb := MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.11
	orb_mesh.height = 0.22
	orb_mesh.radial_segments = 8
	orb_mesh.rings = 5
	orb.mesh = orb_mesh
	orb.material_override = _make_emissive(_color, 2.8)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)

	var halo := MeshInstance3D.new()
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.2
	halo_mesh.height = 0.4
	halo_mesh.radial_segments = 8
	halo_mesh.rings = 5
	halo.mesh = halo_mesh
	halo.material_override = _make_glow(_color)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	var tail := MeshInstance3D.new()
	var tail_mesh := CylinderMesh.new()
	tail_mesh.top_radius = 0.004
	tail_mesh.bottom_radius = 0.075
	tail_mesh.height = 0.42
	tail_mesh.radial_segments = 6
	tail.mesh = tail_mesh
	tail.material_override = _make_glow(_color)
	tail.rotation.x = -PI * 0.5
	tail.position = Vector3(0.0, 0.0, 0.26)
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tail)

	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 1.1
	light.omni_range = 2.4
	light.shadow_enabled = false
	add_child(light)
	_add_bloom(0.6, _color, 0.50)

static var _proj_style_tex := {}

func _proj_style() -> String:
	var s := str(_options.get("vfx_style", ""))
	if s != "":
		return s
	match _kind:
		"fireball": return "fire"
		"ice_lance": return "ice"
		"bolt": return "lightning"
		"wave": return "wind"
		"arrow", "rain_arrow": return "nature"
		"dagger": return "shadow"
		_: return "arcane"

static func _proj_style_texture(style: String) -> Texture2D:
	if _proj_style_tex.has(style):
		return _proj_style_tex[style]
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + style.hash()
	for y in 96:
		for x in 96:
			var fx := float(x) / 95.0
			var fy := float(y) / 95.0
			var cx := fx - 0.5
			var cy := fy - 0.5
			var d := sqrt(cx * cx + cy * cy)
			var ang := atan2(cy, cx)
			var a := 0.35 + 0.15 * rng.randf()
			match style:
				"fire":
					var flames := maxf(sin(fx * 20.0 + fy * 3.0), 0.0) * (1.0 - fy)
					a = clampf(0.25 + flames * 0.8 + smoothstep(0.7, 0.98, absf(sin((fx + fy * 0.4) * 24.0))) * 0.35, 0.1, 1.0)
				"ice":
					var facets := absf(sin(fx * 24.0)) * absf(sin((fy + fx * 0.35) * 22.0))
					a = clampf(0.25 + smoothstep(0.55, 0.95, facets) * 0.9, 0.1, 1.0)
				"lightning":
					var bolt := 1.0 - smoothstep(0.0, 0.07, absf(cx + sin(fy * 24.0) * 0.09))
					a = clampf(0.12 + bolt * 0.9, 0.05, 1.0)
				"poison":
					var blot := smoothstep(0.35, 0.75, 0.5 + 0.5 * sin(fx * 14.0) * cos(fy * 13.0))
					a = clampf(0.2 + blot * 0.75, 0.08, 1.0)
				"holy":
					var rings := 1.0 - smoothstep(0.02, 0.08, absf(sin(d * 30.0)))
					a = clampf(0.2 + rings * 0.55 + (1.0 - smoothstep(0.2, 0.55, d)) * 0.25, 0.08, 1.0)
				"shadow":
					var smoke := 0.5 + 0.5 * sin(fx * 10.0 + sin(fy * 12.0) * 1.4)
					a = clampf(0.15 + smoke * 0.45, 0.05, 0.85)
				"stone":
					var cracks := smoothstep(0.7, 0.98, absf(sin(fx * 18.0 + fy * 5.0)) * absf(sin(fy * 17.0 - fx * 3.0)))
					a = clampf(0.28 + cracks * 0.6, 0.1, 1.0)
				"wind":
					var streaks := 1.0 - smoothstep(0.0, 0.12, absf(sin((fy * 22.0) + sin(fx * 10.0) * 1.2)))
					a = clampf(0.12 + streaks * 0.7, 0.05, 0.95)
				"nature":
					var veins := 1.0 - smoothstep(0.0, 0.08, absf(sin(fy * 20.0 + sin(fx * 8.0))))
					a = clampf(0.2 + veins * 0.45 + 0.2 * sin(fx * 18.0), 0.08, 1.0)
				_:
					var arcane := 0.5 + 0.5 * sin(fx * 20.0) * cos(fy * 20.0)
					a = clampf(0.2 + arcane * 0.45, 0.08, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_proj_style_tex[style] = tex
	return tex

func _make_emissive(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.35
	material.metallic = 0.1
	var tex := _proj_style_texture(_proj_style())
	material.albedo_texture = tex
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = maxf(energy, 0.15)
	material.emission_texture = tex
	material.uv1_scale = Vector3(1.6, 1.6, 1.6)
	return material

func _make_glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color.r, color.g, color.b, 0.6)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.8
	var tex := _proj_style_texture(_proj_style())
	material.albedo_texture = tex
	material.emission_texture = tex
	material.uv1_scale = Vector3(1.6, 1.6, 1.6)
	return material

## Soft camera-facing bloom attached to a projectile. The additive halo is what
## makes an orb or arrowhead read as a light source instead of a bare mesh.
func _add_bloom(size: float, color: Color, alpha := 0.55) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	quad.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.albedo_texture = _radial_texture()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(quad)
	return quad

func _radial_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.32, 0.68, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.58),
		Color(1.0, 1.0, 1.0, 0.15),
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

func _physics_process(delta: float) -> void:
	if _impacted:
		return
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return

	# Gentle homing for the mage's arcane bolt and spirit wisps: enough to feel
	# like a guided mini missile without taking away the player's aim.
	if _turn_rate > 0.0 and _target != null and is_instance_valid(_target):
		var goal := _target.global_position + Vector3(0.0, 0.85, 0.0)
		var desired := (goal - global_position).normalized() * _velocity.length()
		_velocity = _velocity.lerp(desired, clampf(_turn_rate * delta, 0.0, 1.0))
		_face(_velocity)

	var falling := _kind == "arrow" or _kind == "rain_arrow" or _kind == "dagger"
	if falling:
		_velocity.y -= _gravity * delta
		look_at(global_position + _velocity.normalized() * 2.0, Vector3.UP)
	elif _kind == "wisp":
		scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.03) * 0.08)

	global_position += _velocity * delta

	if falling and global_position.y < 0.12:
		_impact(null)
		return

	for candidate in _damageable_targets():
		if not is_instance_valid(candidate):
			continue
		if not candidate.has_method("take_damage"):
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		if _hit_nodes.has(candidate):
			continue
		var center: Vector3 = candidate.global_position + Vector3(0.0, 0.9, 0.0)
		if global_position.distance_to(center) <= _hit_radius:
			if _pierce > 0:
				_register_hit(candidate)
				if _explode_radius > 0.0:
					_detonate(candidate)
				_pierce -= 1
				_spawn_flash()
				continue
			_impact(candidate)
			return

	# A wisp that reaches its target still connects even if the target moved a
	# little at the last moment.
	if _kind == "wisp" and _target != null and is_instance_valid(_target):
		if global_position.distance_to(_target.global_position + Vector3(0.0, 0.85, 0.0)) < 1.0:
			_impact(_target)

func _impact(target: Node) -> void:
	if _impacted:
		return
	_impacted = true
	if target != null and is_instance_valid(target):
		_register_hit(target)
	if _explode_radius > 0.0:
		_detonate(target)
	_spawn_flash()
	queue_free()

func _register_hit(target: Node) -> void:
	if target == null or not is_instance_valid(target) or _hit_nodes.has(target):
		return
	_hit_nodes[target] = true
	if target.has_method("take_damage"):
		target.take_damage(_damage, global_position)
		hit_target.emit(target, _damage)
	if _slow_factor > 0.0 and target.has_method("apply_slow"):
		target.call("apply_slow", _slow_factor, _slow_duration)

## Explosive arrows and fireballs hurt everything near the impact. The direct
## target already took the projectile's own damage, so it is skipped here.
func _detonate(direct: Node) -> void:
	if _exploded:
		return
	_exploded = true
	for candidate in _damageable_targets():
		if candidate == direct or not is_instance_valid(candidate):
			continue
		if not candidate.has_method("take_damage"):
			continue
		if candidate.has_method("is_defeated") and bool(candidate.call("is_defeated")):
			continue
		var center: Vector3 = candidate.global_position + Vector3(0.0, 0.75, 0.0)
		if global_position.distance_to(center) <= _explode_radius + 0.35:
			candidate.take_damage(_explode_damage, global_position)
			hit_target.emit(candidate, _explode_damage)
	_spawn_burst(_explode_radius)


## Both the practice yard and the field answer to the same arrows and foxfire.
## Targets are de-duplicated so a node carrying both groups is only hit once.
func _damageable_targets() -> Array:
	var result := []
	for group in ["training_dummy", "enemy"]:
		for node in get_tree().get_nodes_in_group(group):
			if not result.has(node):
				result.append(node)
	return result

func _spawn_flash() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var flash := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	mesh.radial_segments = 8
	mesh.rings = 5
	flash.mesh = mesh
	var material := _make_glow(_color)
	flash.material_override = material
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flash)
	flash.global_position = global_position
	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE * 2.8, 0.22)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.22)
	tween.chain().tween_callback(flash.queue_free)
	var vfx_scale := 0.75
	var vfx_opts := {"direction": -_velocity.normalized() if _velocity.length_squared() > 0.01 else Vector3.UP}
	match _kind:
		"fireball":
			vfx_scale = 1.35
			vfx_opts["dust"] = true
			vfx_opts["embers"] = true
		"bolt":
			vfx_scale = 0.95
			vfx_opts["embers"] = true
		"wave":
			vfx_scale = 0.85
		"ice_lance":
			vfx_scale = 0.8
			vfx_opts["dust"] = true
			vfx_opts["dust_color"] = Color(0.74, 0.86, 0.96)
		"wisp":
			vfx_opts["embers"] = true
	VFXKit.impact(parent, global_position, _color, vfx_scale, vfx_opts)

func _spawn_burst(radius: float) -> void:
	if radius <= 0.0:
		return
	var parent := get_parent()
	if parent == null:
		return
	var burst := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.45
	mesh.height = 0.9
	mesh.radial_segments = 12
	mesh.rings = 6
	burst.mesh = mesh
	var material := _make_glow(_color)
	burst.material_override = material
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(burst)
	burst.global_position = global_position
	burst.scale = Vector3.ONE * 0.4
	var tween := burst.create_tween()
	tween.set_parallel(true)
	tween.tween_property(burst, "scale", Vector3.ONE * (radius * 1.7), 0.26).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.30)
	tween.chain().tween_callback(burst.queue_free)
	var opts := {}
	if _kind == "fireball":
		opts["dust_color"] = Color(0.3, 0.26, 0.22)
	VFXKit.explosion(parent, global_position, _color, radius * 1.75, opts)
