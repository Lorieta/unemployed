extends Node3D

## ELDER SIGIL — cinematic main menu, class selection and character creation.
##
## A fully procedural 3D stage (rune dais, standing stones, broken arch, braziers
## and drifting embers) sits behind the UI. The live hero rig from
## `tiny_human.tscn` stands on the dais as an interactive preview: drag to turn
## it, watch it idle and blink, and see every class / appearance change applied
## instantly. New Journey flows straight into class selection and the forge of
## appearance customisation; the chosen look is saved in the run and restored by
## the HUD on load.

const WORLD_SCENE := "res://scenes/world/verdant_reach.tscn"
const MENU_SETTINGS := preload("res://scenes/main/menu_settings.gd")
const HERO_SCENE := preload("res://scenes/player/tiny_human.tscn")
const ICON_CREST := preload("res://assets/ui/icons/crest.svg")

const PARCHMENT := Color(0.94, 0.9, 0.8, 1.0)
const MUTED := Color(0.66, 0.62, 0.54, 1.0)
const GOLD := Color(0.86, 0.71, 0.4, 1.0)
const GOLD_BRIGHT := Color(1.0, 0.89, 0.6, 1.0)
const OUTLINE := Color(0.02, 0.016, 0.012, 0.96)
const PANEL_FILL := Color(0.032, 0.03, 0.05, 0.86)
const PANEL_EMPTY := Color(0.0, 0.0, 0.0, 0.0)

const HAIR_SWATCHES := [
	Color(0.17, 0.1, 0.06), Color(0.33, 0.18, 0.08), Color(0.55, 0.34, 0.14),
	Color(0.80, 0.62, 0.34), Color(0.72, 0.72, 0.78), Color(0.9, 0.9, 0.92),
	Color(0.55, 0.16, 0.12), Color(0.2, 0.36, 0.5), Color(0.3, 0.45, 0.26),
]
const SKIN_SWATCHES := [
	Color(0.98, 0.83, 0.72), Color(0.94, 0.74, 0.58), Color(0.86, 0.64, 0.47),
	Color(0.72, 0.5, 0.35), Color(0.56, 0.37, 0.25), Color(0.38, 0.25, 0.17),
]
const EYE_SWATCHES := [
	Color(0.3, 0.62, 0.45), Color(0.36, 0.56, 0.82), Color(0.62, 0.42, 0.22),
	Color(0.72, 0.3, 0.25), Color(0.72, 0.56, 0.2), Color(0.55, 0.36, 0.72),
]
const STYLE_NAMES := {"short": "Cropped", "long": "Flowing", "braid": "Braided", "topknot": "Topknot"}
const FACE_NAMES := {"none": "Clear", "scar": "Battle Scar", "war_paint": "War Paint", "beard": "Bearded"}
const STATURE_VALUES := [0.94, 1.0, 1.05]
const STATURE_NAMES := ["Slight", "Standard", "Tall"]

# Deferred so CharacterLibrary (class_name) is always resolved on boot.
var _selected_class := "knight"
var _appearance: Dictionary = {}
var _name_edit: LineEdit
var _view_root: Control
var _landing_root: Control
var _creation_root: Control
var _settings: MenuSettingsPanel
var _fade_rect: ColorRect
var _ui_root: Control

var _class_buttons: Dictionary = {}
var _class_title_label: Label
var _class_role_label: Label
var _class_blurb_label: Label
var _class_forte_label: Label
var _class_weapon_label: Label
var _swatch_buttons: Array = []
var _cycle_labels: Dictionary = {}
var _cycle_values: Dictionary = {}
var _cycle_names: Dictionary = {}
var _auto_turn_label: Button

# 3D stage
var _camera: Camera3D
var _preview_pivot: Node3D
var _hero: Node3D
var _hero_look: Node3D
var _yaw := -0.38
var _yaw_target := -0.38
var _dragging := false
var _auto_turn := true
var _time := 0.0
var _title_glow: Label
var _title_main: Label
var _rune_root: Node3D
var _rune_labels: Array[Label3D] = []
var _crystals: Array[Dictionary] = []
var _accent_lights: Array[OmniLight3D] = []
var _brazier_lights: Array[OmniLight3D] = []
var _stage_mats: Array[ShaderMaterial] = []
var _runes_ring_mat: StandardMaterial3D
var _world_env: WorldEnvironment
var _fx_anchor: Node3D
var _fx_timer := 0.0


func _ready() -> void:
	_build_environment()
	_build_stage()
	_build_hero_preview()
	_build_drag_layer()
	_build_ui()
	_show_landing()
	_select_class("knight", true)
	_play_stage_intro()


# ---------------------------------------------------------------------------
# 3D environment
# ---------------------------------------------------------------------------

func _build_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.02, 0.03, 0.075, 1.0)
	sky_material.sky_horizon_color = Color(0.26, 0.17, 0.12, 1.0)
	sky_material.sky_curve = 0.12
	sky_material.ground_bottom_color = Color(0.015, 0.015, 0.03, 1.0)
	sky_material.ground_horizon_color = Color(0.12, 0.09, 0.1, 1.0)
	sky_material.sun_angle_max = 12.0
	sky_material.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.4, 0.62, 1.0)
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.05
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.13, 0.24, 1.0)
	env.fog_density = 0.022
	env.fog_sky_affect = 0.45
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.06
	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	_camera = Camera3D.new()
	_camera.fov = 43.0
	_camera.position = Vector3(0.0, 1.95, 5.15)
	_camera.near = 0.1
	_camera.far = 120.0
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 1.95, 5.15), Vector3(0.0, 1.42, 0.0), Vector3.UP)
	_camera.current = true

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 1.0
	moon.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 26.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(moon)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(1.0, 0.62, 0.34)
	fill.light_energy = 0.26
	fill.rotation_degrees = Vector3(-18.0, -150.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)

	var key_light := OmniLight3D.new()
	key_light.light_color = Color(1.0, 0.78, 0.46)
	key_light.light_energy = 1.72
	key_light.omni_range = 9.0
	key_light.omni_attenuation = 1.4
	key_light.position = Vector3(0.0, 2.35, 1.45)
	add_child(key_light)
	_accent_lights.append(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.light_color = Color(0.35, 0.62, 1.0)
	rim_light.light_energy = 1.45
	rim_light.omni_range = 8.0
	rim_light.omni_attenuation = 1.5
	rim_light.position = Vector3(-2.6, 2.0, -1.8)
	add_child(rim_light)
	_accent_lights.append(rim_light)

	var back_light := OmniLight3D.new()
	back_light.light_color = Color(1.0, 0.5, 0.28)
	back_light.light_energy = 1.1
	back_light.omni_range = 7.5
	back_light.omni_attenuation = 1.5
	back_light.position = Vector3(2.5, 2.1, -1.9)
	add_child(back_light)
	_accent_lights.append(back_light)


func _mat(color: Color, roughness: float, metallic: float, kind: int, opts: Dictionary = {}) -> ShaderMaterial:
	return SurfaceKit.make(color, roughness, metallic, kind, opts)


func _build_stage() -> void:
	var stage := Node3D.new()
	stage.name = "Stage"
	add_child(stage)

	var rock_mat := _mat(Color(0.2, 0.21, 0.25), 0.96, 0.0, SurfaceKit.KIND_ROCK, {
		"secondary": Color(0.1, 0.11, 0.14), "pattern_scale": 0.5, "detail": 1.25, "wetness": 0.18, "bump": 0.6,
	})
	var stone_mat := _mat(Color(0.33, 0.32, 0.33), 0.9, 0.0, SurfaceKit.KIND_MASONRY, {
		"secondary": Color(0.15, 0.15, 0.17), "pattern_scale": 0.62, "detail": 1.15, "wetness": 0.22, "patina": 0.7, "bump": 0.5,
	})
	var rune_stone_mat := _mat(Color(0.24, 0.25, 0.3), 0.78, 0.0, SurfaceKit.KIND_RUNE_STONE, {
		"secondary": Color(0.1, 0.12, 0.16), "pattern_scale": 0.55, "detail": 1.3, "wetness": 0.28, "bump": 0.5,
	})
	var dark_metal := _mat(Color(0.24, 0.22, 0.2), 0.42, 0.8, SurfaceKit.KIND_METAL, {
		"secondary": Color(0.48, 0.34, 0.18), "patina": 0.65,
	})

	# Ground and dais tiers.
	_cylinder(stage, 11.0, 0.24, Vector3(0.0, -0.16, 0.0), rock_mat, 20)
	_cylinder(stage, 2.75, 0.14, Vector3(0.0, 0.0, 0.0), rock_mat, 28)
	_cylinder(stage, 2.35, 0.12, Vector3(0.0, 0.13, 0.0), stone_mat, 28)
	_cylinder(stage, 1.9, 0.11, Vector3(0.0, 0.235, 0.0), rune_stone_mat, 28)
	_cylinder(stage, 1.55, 0.09, Vector3(0.0, 0.31, 0.0), stone_mat, 28)

	# Inlaid glowing rune rings on the dais.
	_runes_ring_mat = StandardMaterial3D.new()
	_runes_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_runes_ring_mat.albedo_color = Color(1.0, 0.82, 0.48, 1.0)
	_runes_ring_mat.emission_enabled = true
	_runes_ring_mat.emission = Color(1.0, 0.76, 0.38, 1.0)
	_runes_ring_mat.emission_energy_multiplier = 2.4
	for entry in [[1.42, 0.022, 0.365], [1.05, 0.014, 0.365], [2.02, 0.012, 0.2]]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = float(entry[0]) - float(entry[1])
		torus.outer_radius = float(entry[0]) + float(entry[1])
		torus.rings = 56
		torus.ring_segments = 4
		ring.mesh = torus
		ring.material_override = _runes_ring_mat
		ring.position = Vector3(0.0, float(entry[2]), 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(ring)
	# Radial rune ticks around the outer ring.
	for i in 24:
		var angle := TAU * float(i) / 24.0
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.028, 0.012, 0.16 if i % 3 == 0 else 0.09)
		tick.mesh = box
		var tick_mat := _runes_ring_mat.duplicate() as StandardMaterial3D
		tick.material_override = tick_mat
		tick.position = Vector3(sin(angle) * 1.24, 0.368, cos(angle) * 1.24)
		tick.rotation.y = angle
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tick.set_meta("rune_tick", float(i))
		stage.add_child(tick)

	# Standing stones in a broken ring behind the dais.
	for i in 9:
		var angle := deg_to_rad(205.0 + float(i) * 16.5)
		if i == 4:
			continue
		var radius := 4.6 + 0.5 * sin(float(i) * 2.3)
		var height := 2.2 + 1.45 * absf(sin(float(i) * 1.7 + 0.4))
		var stone := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(0.78 + 0.2 * float(i % 2), height, 0.52)
		mesh.left_to_right = 0.42
		stone.mesh = mesh
		stone.material_override = rune_stone_mat if i % 3 == 0 else rock_mat
		stone.position = Vector3(sin(angle) * radius, height * 0.5 - 0.05, -cos(angle) * radius - 0.4)
		stone.rotation.y = angle + PI
		stone.rotation.z = sin(float(i) * 3.1) * 0.07
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		stage.add_child(stone)
		if i % 2 == 0:
			# A narrow emissive rune slit carved into the inward face.
			var slit := MeshInstance3D.new()
			var slit_mesh := BoxMesh.new()
			slit_mesh.size = Vector3(0.055, height * 0.42, 0.02)
			slit.mesh = slit_mesh
			var slit_mat := _runes_ring_mat.duplicate() as StandardMaterial3D
			slit_mat.emission = Color(0.55, 0.78, 1.0, 1.0)
			slit_mat.albedo_color = Color(0.55, 0.78, 1.0, 1.0)
			slit.material_override = slit_mat
			slit.position = Vector3(0.0, 0.0, -0.27)
			slit.position = stone.position + Vector3(-sin(angle), 0.0, cos(angle)) * 0.28 + Vector3(0.0, height * 0.08, 0.0)
			slit.rotation.y = angle + PI
			slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stage.add_child(slit)

	# The broken arch behind the hero.
	var arch_root := Node3D.new()
	arch_root.position = Vector3(0.0, 0.0, -2.35)
	stage.add_child(arch_root)
	for side in [-1.0, 1.0]:
		_box(arch_root, Vector3(0.62, 2.9, 0.62), Vector3(1.55 * side, 1.45, 0.0), rune_stone_mat, Vector3(0.0, 0.0, 0.035 * side))
		_box(arch_root, Vector3(0.86, 0.26, 0.86), Vector3(1.55 * side, 0.13, 0.0), stone_mat)
		_box(arch_root, Vector3(0.78, 0.2, 0.78), Vector3(1.55 * side, 2.94, 0.0), stone_mat)
	_box(arch_root, Vector3(1.35, 0.46, 0.7), Vector3(-1.18, 3.24, 0.0), rune_stone_mat, Vector3(0.0, 0.0, 0.04))
	_box(arch_root, Vector3(0.95, 0.44, 0.68), Vector3(0.9, 3.2, 0.0), rune_stone_mat, Vector3(0.0, 0.0, -0.5))
	_box(arch_root, Vector3(0.2, 0.26, 0.72), Vector3(0.28, 2.72, 0.0), stone_mat, Vector3(0.0, 0.0, -0.35))

	# Floating crystals over the arch and stones.
	var crystal_mat_a := _mat(Color(0.32, 0.66, 0.88), 0.18, 0.35, SurfaceKit.KIND_CRYSTAL, {"emission": Color(0.3, 0.66, 0.95), "emission_energy": 1.15, "rim": 0.5, "pattern_scale": 1.5})
	var crystal_mat_b := _mat(Color(0.95, 0.7, 0.32), 0.2, 0.3, SurfaceKit.KIND_CRYSTAL, {"emission": Color(1.0, 0.65, 0.25), "emission_energy": 1.1, "rim": 0.5, "pattern_scale": 1.5})
	_stage_mats.append(crystal_mat_a)
	_stage_mats.append(crystal_mat_b)
	var shard_specs := [
		[Vector3(0.28, 3.05, -2.25), 0.3, crystal_mat_b],
		[Vector3(-3.5, 2.6, -2.6), 0.22, crystal_mat_a],
		[Vector3(3.45, 2.3, -2.2), 0.26, crystal_mat_a],
		[Vector3(-2.2, 3.65, -3.4), 0.18, crystal_mat_b],
		[Vector3(2.35, 3.5, -3.25), 0.2, crystal_mat_b],
	]
	for spec in shard_specs:
		var shard := MeshInstance3D.new()
		var prism := PrismMesh.new()
		var sc: float = float(spec[1]) * 2.6
		prism.size = Vector3(sc * 0.55, sc, sc * 0.55)
		prism.left_to_right = 0.5
		shard.mesh = prism
		shard.material_override = spec[2]
		shard.position = spec[0]
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(shard)
		_crystals.append({"node": shard, "base": spec[0], "phase": randf() * TAU, "speed": randf_range(0.4, 0.9)})

	# Orbiting rune glyphs behind the hero.
	_rune_root = Node3D.new()
	_rune_root.position = Vector3(0.0, 2.05, -1.45)
	stage.add_child(_rune_root)
	var glyphs := "ᚠᚢᚦᚨᚱᚲᚷᚹᚺᚾᛁᛃᛇᛈᛉᛊᛏᛒᛖᛗᛚᛜᛞᛟ"
	for i in 12:
		var label := Label3D.new()
		label.text = glyphs.substr(i % glyphs.length(), 1)
		label.font_size = 96
		label.pixel_size = 0.0052
		label.modulate = Color(0.95, 0.76, 0.42, 0.55)
		label.outline_size = 0
		label.shaded = false
		label.double_sided = true
		label.no_depth_test = false
		label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
		var angle := TAU * float(i) / 12.0
		var radius := 2.65
		label.position = Vector3(cos(angle) * radius, sin(float(i) * 1.9) * 0.55, sin(angle) * radius * 0.55)
		label.modulate.a = 0.5
		_rune_root.add_child(label)
		_rune_labels.append(label)

	# Braziers flanking the dais.
	for side in [-1.0, 1.0]:
		var brazier := Node3D.new()
		brazier.position = Vector3(2.85 * side, 0.0, 0.55)
		stage.add_child(brazier)
		_cylinder(brazier, 0.3, 0.16, Vector3(0.0, 0.08, 0.0), stone_mat, 12)
		_cylinder(brazier, 0.12, 0.85, Vector3(0.0, 0.56, 0.0), dark_metal, 8)
		var bowl := MeshInstance3D.new()
		var bowl_mesh := CylinderMesh.new()
		bowl_mesh.top_radius = 0.42
		bowl_mesh.bottom_radius = 0.18
		bowl_mesh.height = 0.26
		bowl_mesh.radial_segments = 12
		bowl.mesh = bowl_mesh
		bowl.material_override = dark_metal
		bowl.position = Vector3(0.0, 1.04, 0.0)
		brazier.add_child(bowl)
		var glow := MeshInstance3D.new()
		var glow_mesh := SphereMesh.new()
		glow_mesh.radius = 0.18
		glow_mesh.height = 0.22
		glow.mesh = glow_mesh
		var glow_mat := StandardMaterial3D.new()
		glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow_mat.albedo_color = Color(1.0, 0.58, 0.2, 0.9)
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(1.0, 0.55, 0.18, 1.0)
		glow_mat.emission_energy_multiplier = 3.0
		glow.material_override = glow_mat
		glow.position = Vector3(0.0, 1.16, 0.0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		brazier.add_child(glow)
		var fire := VFXKit.ambient_emitter(brazier, Vector3(0.0, 1.14, 0.0), Color(1.0, 0.56, 0.2), {
			"amount": 26,
			"lifetime": 0.85,
			"shape": "sphere",
			"radius": 0.18,
			"spread": 14.0,
			"direction": Vector3.UP,
			"speed_min": 0.5,
			"speed_max": 1.5,
			"gravity": Vector3(0.0, 1.3, 0.0),
			"damping": 0.4,
			"scale": 0.22,
			"quad": "glow",
			"turbulence": 0.7,
			"scale_curve": "swell",
		})
		if fire != null:
			fire.position = Vector3(0.0, 1.14, 0.0)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.58, 0.24)
		light.light_energy = 1.35
		light.omni_range = 5.5
		light.omni_attenuation = 1.6
		light.position = Vector3(0.0, 1.35, 0.0)
		brazier.add_child(light)
		_brazier_lights.append(light)

	# Drifting embers and dust across the whole stage.
	_fx_anchor = Node3D.new()
	_fx_anchor.position = Vector3(0.0, 1.2, -0.6)
	stage.add_child(_fx_anchor)
	var motes := VFXKit.ambient_emitter(_fx_anchor, Vector3.ZERO, Color(1.0, 0.78, 0.42), {
		"amount": 46,
		"lifetime": 5.5,
		"radius": 3.6,
		"spread": 40.0,
		"direction": Vector3.UP,
		"speed_min": 0.08,
		"speed_max": 0.42,
		"gravity": Vector3(0.0, 0.22, 0.0),
		"damping": 0.1,
		"scale": 0.11,
		"turbulence": 1.6,
		"turbulence_scale": 1.4,
		"alpha": 0.75,
		"explosiveness": 0.4,
	})
	if motes != null:
		motes.visibility_aabb = AABB(Vector3(-10.0, -6.0, -10.0), Vector3(20.0, 14.0, 20.0))

	# Low ground mist sheets.
	var mist_tex := VFXKit.smoke_texture()
	var mist_mat := StandardMaterial3D.new()
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.albedo_texture = mist_tex
	mist_mat.albedo_color = Color(0.42, 0.5, 0.72, 0.16)
	mist_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist_mat.disable_receive_shadows = true
	for i in 4:
		var mist := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(11.0 + float(i) * 2.0, 11.0 + float(i) * 2.0)
		mist.mesh = quad
		mist.material_override = mist_mat
		mist.rotation.x = -PI * 0.5
		mist.rotation.z = float(i) * 0.9
		mist.position = Vector3(0.0, 0.05 + 0.11 * float(i), -1.0 - 0.5 * float(i))
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(mist)


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	node.rotation = rot
	parent.add_child(node)
	return node


func _cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, segments := 16) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)
	return node


# ---------------------------------------------------------------------------
# Hero preview
# ---------------------------------------------------------------------------

func _build_hero_preview() -> void:
	_preview_pivot = Node3D.new()
	_preview_pivot.name = "HeroPreviewPivot"
	_preview_pivot.position = Vector3(0.0, 0.36, 0.0)
	add_child(_preview_pivot)
	_hero = HERO_SCENE.instantiate() as Node3D
	if _hero == null:
		return
	_hero.set_physics_process(false)
	_hero.collision_layer = 0
	_hero.collision_mask = 0
	_hero.set("movement_locked", true)
	_hero.scale = Vector3.ONE * 1.6
	_preview_pivot.add_child(_hero)
	_hero.set_physics_process(false)
	_hero.position = Vector3.ZERO
	_hero.rotation = Vector3(0.0, PI, 0.0)
	var shape := _hero.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		shape.disabled = true
	_hero_look = _hero.get_node_or_null("HeroLook") as Node3D
	# A soft contact ring pool under the hero reads as a spotlight.
	var pool := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	pool.mesh = quad
	var pool_mat := StandardMaterial3D.new()
	pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool_mat.albedo_texture = VFXKit.soft_texture()
	pool_mat.albedo_color = Color(1.0, 0.78, 0.4, 0.22)
	pool.material_override = pool_mat
	pool.position = Vector3(0.0, -0.34, 0.0)
	pool.rotation.x = -PI * 0.5
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_pivot.add_child(pool)
	_preview_pivot.set_meta("pool", pool)


func _build_drag_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var drag := Control.new()
	drag.name = "DragArea"
	drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drag.mouse_filter = Control.MOUSE_FILTER_STOP
	drag.mouse_default_cursor_shape = Control.CURSOR_DRAG
	drag.gui_input.connect(_on_drag_input)
	layer.add_child(drag)


func _on_drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw_target -= mm.relative.x * 0.011
		_yaw = _yaw_target
		_auto_turn = false
		_refresh_auto_turn_label()


# ---------------------------------------------------------------------------
# UI construction
# ---------------------------------------------------------------------------

func _make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "Segoe UI Historic", "Segoe UI Symbol"])
	font.font_weight = 500
	font.allow_system_fallback = true
	theme.default_font = font
	theme.default_font_size = 14
	return theme


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.theme = _make_theme()
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui_root)
	_build_backdrop()
	_build_title()
	_view_root = Control.new()
	_view_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_view_root)
	_settings = MENU_SETTINGS.new() as MenuSettingsPanel
	_ui_root.add_child(_settings)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.01, 0.008, 0.012, 1.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.z_index = 90
	_ui_root.add_child(_fade_rect)


func _build_backdrop() -> void:
	# Cinematic vignette.
	var vignette_grad := Gradient.new()
	vignette_grad.offsets = PackedFloat32Array([0.0, 0.55, 0.85, 1.0])
	vignette_grad.colors = PackedColorArray([
		Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0),
		Color(0.01, 0.008, 0.02, 0.42), Color(0.01, 0.008, 0.02, 0.82),
	])
	var vignette_tex := GradientTexture2D.new()
	vignette_tex.gradient = vignette_grad
	vignette_tex.fill = GradientTexture2D.FILL_RADIAL
	vignette_tex.fill_from = Vector2(0.5, 0.46)
	vignette_tex.fill_to = Vector2(1.0, 0.5)
	vignette_tex.width = 256
	vignette_tex.height = 256
	var vignette := TextureRect.new()
	vignette.texture = vignette_tex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(vignette)

	# Darkened foot so bottom controls and the title band stay legible.
	var foot_grad := Gradient.new()
	foot_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	foot_grad.colors = PackedColorArray([
		Color(0.01, 0.008, 0.02, 0.0), Color(0.01, 0.008, 0.02, 0.38), Color(0.01, 0.008, 0.02, 0.86),
	])
	var foot_tex := GradientTexture2D.new()
	foot_tex.gradient = foot_grad
	foot_tex.fill = GradientTexture2D.FILL_LINEAR
	foot_tex.fill_from = Vector2(0.5, 0.0)
	foot_tex.fill_to = Vector2(0.5, 1.0)
	foot_tex.width = 8
	foot_tex.height = 128
	var foot := TextureRect.new()
	foot.texture = foot_tex
	foot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foot.stretch_mode = TextureRect.STRETCH_SCALE
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -270.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(foot)

	# Top band behind the title.
	var top_grad := Gradient.new()
	top_grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	top_grad.colors = PackedColorArray([
		Color(0.01, 0.008, 0.02, 0.86), Color(0.01, 0.008, 0.02, 0.42), Color(0.01, 0.008, 0.02, 0.0),
	])
	var top_tex := GradientTexture2D.new()
	top_tex.gradient = top_grad
	top_tex.fill = GradientTexture2D.FILL_LINEAR
	top_tex.fill_from = Vector2(0.5, 0.0)
	top_tex.fill_to = Vector2(0.5, 1.0)
	top_tex.width = 8
	top_tex.height = 128
	var top := TextureRect.new()
	top.texture = top_tex
	top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top.stretch_mode = TextureRect.STRETCH_SCALE
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 200.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(top)


func _build_title() -> void:
	# Luminous halo copy behind the main wordmark.
	_title_glow = _make_label("ELDER SIGIL", 86, Color(1.0, 0.72, 0.3, 0.4))
	_title_glow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_glow.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title_glow.offset_left = -640.0
	_title_glow.offset_right = 640.0
	_title_glow.offset_top = 26.0
	_title_glow.offset_bottom = 128.0
	_title_glow.add_theme_constant_override("outline_size", 26)
	_title_glow.add_theme_color_override("font_outline_color", Color(1.0, 0.66, 0.26, 0.32))
	_title_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_title_glow)

	_title_main = _make_label("ELDER SIGIL", 86, Color(0.97, 0.92, 0.8, 1.0))
	_title_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_main.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title_main.offset_left = -640.0
	_title_main.offset_right = 640.0
	_title_main.offset_top = 26.0
	_title_main.offset_bottom = 128.0
	_title_main.add_theme_constant_override("outline_size", 10)
	_title_main.add_theme_color_override("font_outline_color", OUTLINE)
	_title_main.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	_title_main.add_theme_constant_override("shadow_offset_x", 0)
	_title_main.add_theme_constant_override("shadow_offset_y", 5)
	_title_main.add_theme_constant_override("shadow_outline_size", 12)
	_title_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_title_main)

	var ornament := _make_label("✦  ───────  THE OATHS OF HEARTHMERE  ───────  ✦", 12, GOLD)
	ornament.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ornament.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ornament.offset_left = -500.0
	ornament.offset_right = 500.0
	ornament.offset_top = 136.0
	ornament.offset_bottom = 158.0
	ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(ornament)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_style(fill: Color, border: Color, border_width := 1, radius := 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


func _make_button(text: String, min_size := Vector2(360.0, 52.0), font_size := 15) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	button.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)
	button.add_theme_stylebox_override("normal", _make_style(Color(0.045, 0.04, 0.06, 0.88), Color(0.46, 0.37, 0.22, 0.9)))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.11, 0.085, 0.06, 0.96), GOLD_BRIGHT, 1, 4))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.03, 0.026, 0.03, 0.98), GOLD_BRIGHT, 1, 4))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


func _make_panel(fill := PANEL_FILL, border := Color(0.72, 0.58, 0.34, 0.55)) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := _make_style(fill, border, 1, 6)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 14
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _clear_view() -> void:
	for child in _view_root.get_children():
		child.queue_free()
	_class_buttons.clear()
	_swatch_buttons.clear()
	_cycle_labels.clear()
	_cycle_values.clear()
	_cycle_names.clear()
	_landing_root = null
	_creation_root = null


# ---------------------------------------------------------------------------
# Landing view
# ---------------------------------------------------------------------------

func _show_landing() -> void:
	_clear_view()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_root.add_child(root)
	_landing_root = root

	var has_save := SaveManager.has_save_file()
	var summary := SaveManager.read_save_summary() if has_save else {}

	# Left: the main menu column.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left.offset_left = 84.0
	left.offset_right = 484.0
	left.offset_top = -166.0
	left.offset_bottom = 190.0
	root.add_child(left)

	var kicker := _make_label("᛭  ENTER THE REALM  ᛭", 11, GOLD)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(kicker)

	if has_save:
		var continue_button := _make_button("CONTINUE", Vector2(400.0, 56.0), 17)
		continue_button.add_theme_stylebox_override("normal", _make_style(Color(0.1, 0.075, 0.04, 0.94), GOLD, 1, 4))
		continue_button.pressed.connect(_on_continue_pressed)
		left.add_child(continue_button)
		var summary_text := "%s   ·   %s   ·   LEVEL %d" % [
			str(summary.get("character_name", "—")).to_upper(),
			str(summary.get("title", "")),
			int(summary.get("level", 1)),
		]
		var summary_label := _make_label(summary_text, 11, MUTED)
		summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		summary_label.custom_minimum_size = Vector2(0.0, 26.0)
		left.add_child(summary_label)

	var new_button := _make_button("NEW JOURNEY", Vector2(400.0, 56.0), 17)
	new_button.pressed.connect(_on_new_journey_pressed)
	left.add_child(new_button)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 3.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(gap)

	var settings_button := _make_button("SETTINGS", Vector2(400.0, 46.0), 13)
	settings_button.pressed.connect(_on_settings_pressed)
	left.add_child(settings_button)

	var quit_button := _make_button("QUIT", Vector2(400.0, 46.0), 13)
	quit_button.pressed.connect(_on_quit_pressed)
	left.add_child(quit_button)

	var sigil := _make_label("ᛉ   ᛟ   ᛊ", 14, Color(0.86, 0.71, 0.4, 0.5))
	sigil.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(sigil)

	# Right: the five class oaths, each one click from its creation screen.
	var right := _make_panel()
	right.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	right.offset_left = -496.0
	right.offset_right = -72.0
	right.offset_top = -190.0
	right.offset_bottom = 200.0
	root.add_child(right)
	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 8)
	right.add_child(right_box)
	var oaths_title := _make_label("CHOOSE YOUR OATH", 18, PARCHMENT)
	oaths_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_box.add_child(oaths_title)
	var oaths_sub := _make_label("Five pathfinders stand at the threshold of the Elder Sigil", 10, MUTED)
	oaths_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	oaths_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_box.add_child(oaths_sub)
	var rule := ColorRect.new()
	rule.color = Color(0.84, 0.7, 0.4, 0.3)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(rule)
	for character_id in CharacterLibrary.ORDER:
		var info: Dictionary = CharacterLibrary.get_character(character_id)
		var row := Button.new()
		row.custom_minimum_size = Vector2(0.0, 62.0)
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_theme_stylebox_override("normal", _make_style(Color(0.05, 0.044, 0.06, 0.6), Color(0.36, 0.3, 0.2, 0.6), 1, 4))
		row.add_theme_stylebox_override("hover", _make_style(Color(0.13, 0.1, 0.065, 0.95), GOLD_BRIGHT, 1, 4))
		row.add_theme_stylebox_override("pressed", _make_style(Color(0.03, 0.026, 0.03, 0.98), GOLD_BRIGHT, 1, 4))
		row.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		row.pressed.connect(_on_landing_class_pressed.bind(character_id))
		right_box.add_child(row)
		var row_h := HBoxContainer.new()
		row_h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_h.offset_left = 14.0
		row_h.offset_right = -12.0
		row_h.add_theme_constant_override("separation", 12)
		row_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(row_h)
		var icon := TextureRect.new()
		icon.texture = info.get("icon")
		icon.custom_minimum_size = Vector2(38.0, 38.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = (info.get("color", GOLD) as Color).lightened(0.25)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_h.add_child(icon)
		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.alignment = BoxContainer.ALIGNMENT_CENTER
		text_col.add_theme_constant_override("separation", 0)
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_h.add_child(text_col)
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 8)
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(name_row)
		var class_lbl := _make_label(str(info.get("title", "")), 15, PARCHMENT)
		name_row.add_child(class_lbl)
		var hero_lbl := _make_label("—  " + str(info.get("name", "")), 11, MUTED)
		name_row.add_child(hero_lbl)
		var forte_lbl := _make_label(str(info.get("forte", "")), 9, (info.get("color", GOLD) as Color).lightened(0.2))
		text_col.add_child(forte_lbl)
		var chevron := _make_label("›", 22, GOLD)
		chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_h.add_child(chevron)

	# Bottom hint strip.
	var hint := _make_label("DRAG TO TURN THE HERO    ·    WASD MOVE    ·    MOUSE AIM    ·    ESC PAUSE", 10, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -500.0
	hint.offset_right = 500.0
	hint.offset_top = -42.0
	hint.offset_bottom = -18.0
	root.add_child(hint)

	_auto_turn = true
	_refresh_auto_turn_label()


func _on_landing_class_pressed(character_id: String) -> void:
	_show_creation(character_id)


# ---------------------------------------------------------------------------
# Character creation view
# ---------------------------------------------------------------------------

func _show_creation(character_id := "") -> void:
	_clear_view()
	_auto_turn = true
	if character_id != "" and CharacterLibrary.CHARACTERS.has(character_id):
		_selected_class = character_id
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_root.add_child(root)
	_creation_root = root

	# --- Left: class selection and lore -----------------------------------
	var left_panel := _make_panel()
	left_panel.anchor_left = 0.0
	left_panel.anchor_right = 0.0
	left_panel.anchor_top = 0.0
	left_panel.anchor_bottom = 1.0
	left_panel.offset_left = 48.0
	left_panel.offset_right = 478.0
	left_panel.offset_top = 168.0
	left_panel.offset_bottom = -78.0
	root.add_child(left_panel)
	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_panel.add_child(left_scroll)
	var left_box := VBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left_box)

	var path_title := _make_label("CHOOSE YOUR CLASS", 18, PARCHMENT)
	path_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_box.add_child(path_title)
	var path_sub := _make_label("Each path binds a weapon, a school and a silhouette", 10, MUTED)
	path_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_box.add_child(path_sub)
	var left_rule := ColorRect.new()
	left_rule.color = Color(0.84, 0.7, 0.4, 0.3)
	left_rule.custom_minimum_size = Vector2(0.0, 1.0)
	left_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_child(left_rule)

	for cid in CharacterLibrary.ORDER:
		left_box.add_child(_make_class_row(cid))

	var divider := ColorRect.new()
	divider.color = Color(0.84, 0.7, 0.4, 0.25)
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_child(divider)

	_class_title_label = _make_label("WARRIOR", 26, GOLD_BRIGHT)
	_class_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_box.add_child(_class_title_label)
	_class_role_label = _make_label("", 11, MUTED)
	_class_role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_box.add_child(_class_role_label)
	_class_forte_label = _make_label("", 10, GOLD)
	_class_forte_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_box.add_child(_class_forte_label)
	_class_blurb_label = _make_label("", 13, PARCHMENT)
	_class_blurb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_class_blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_blurb_label.custom_minimum_size = Vector2(0.0, 96.0)
	left_box.add_child(_class_blurb_label)
	_class_weapon_label = _make_label("", 10, GOLD)
	_class_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_box.add_child(_class_weapon_label)

	# --- Right: appearance forge ------------------------------------------
	var right_panel := _make_panel()
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_top = 0.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -498.0
	right_panel.offset_right = -48.0
	right_panel.offset_top = 168.0
	right_panel.offset_bottom = -78.0
	root.add_child(right_panel)
	var right_scroll := ScrollContainer.new()
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_panel.add_child(right_scroll)
	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_theme_constant_override("separation", 9)
	right_scroll.add_child(right_box)

	var forge_title := _make_label("FORGE YOUR LEGEND", 18, PARCHMENT)
	forge_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_box.add_child(forge_title)
	var forge_sub := _make_label("Shape the face that will carry the Sigil", 10, MUTED)
	forge_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_box.add_child(forge_sub)
	var right_rule := ColorRect.new()
	right_rule.color = Color(0.84, 0.7, 0.4, 0.3)
	right_rule.custom_minimum_size = Vector2(0.0, 1.0)
	right_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.add_child(right_rule)

	# Name.
	var name_caption := _make_label("TRUE NAME", 10, GOLD)
	right_box.add_child(name_caption)
	_name_edit = LineEdit.new()
	var info: Dictionary = CharacterLibrary.get_character(_selected_class)
	_name_edit.text = str(info.get("name", "Aldric"))
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size = Vector2(0.0, 38.0)
	_name_edit.caret_blink = true
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.focus_mode = Control.FOCUS_ALL
	_name_edit.add_theme_font_size_override("font_size", 14)
	_name_edit.add_theme_color_override("font_color", PARCHMENT)
	_name_edit.add_theme_color_override("font_outline_color", OUTLINE)
	_name_edit.add_theme_constant_override("outline_size", 2)
	_name_edit.add_theme_stylebox_override("normal", _make_style(Color(0.025, 0.022, 0.03, 0.92), Color(0.46, 0.37, 0.22, 1.0)))
	_name_edit.add_theme_stylebox_override("focus", _make_style(Color(0.06, 0.05, 0.045, 0.96), GOLD_BRIGHT))
	_name_edit.text_submitted.connect(func(_text: String) -> void: _on_begin_pressed())
	right_box.add_child(_name_edit)

	# Hair style cycle.
	_cycle_values["hair_style"] = ["short", "long", "braid", "topknot"]
	_cycle_names["hair_style"] = STYLE_NAMES
	right_box.add_child(_make_cycle_row("HAIRSTYLE", "hair_style"))

	# Swatches.
	right_box.add_child(_make_swatch_row("HAIR COLOUR", "hair", HAIR_SWATCHES))
	right_box.add_child(_make_swatch_row("SKIN TONE", "skin", SKIN_SWATCHES))
	right_box.add_child(_make_swatch_row("EYES", "eyes", EYE_SWATCHES))

	# Face feature cycle.
	_cycle_values["face"] = ["none", "scar", "war_paint", "beard"]
	_cycle_names["face"] = FACE_NAMES
	right_box.add_child(_make_cycle_row("FACE", "face"))

	# Stature cycle (maps onto the continuous stature value).
	_cycle_values["stature"] = [0.0, 1.0, 2.0]
	_cycle_names["stature"] = [STATURE_NAMES[0], STATURE_NAMES[1], STATURE_NAMES[2]]
	right_box.add_child(_make_cycle_row("STATURE", "stature"))

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 10)
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	right_box.add_child(button_row)
	var randomize := _make_button("RANDOMISE LOOK", Vector2(200.0, 40.0), 11)
	randomize.pressed.connect(_on_randomize_pressed)
	button_row.add_child(randomize)
	var reset := _make_button("CLASS DEFAULT", Vector2(170.0, 40.0), 11)
	reset.pressed.connect(_on_reset_appearance_pressed)
	button_row.add_child(reset)

	var drag_hint := _make_label("Drag the stage to turn the hero  ·  every change appears live", 9, Color(0.66, 0.62, 0.54, 0.85))
	drag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_box.add_child(drag_hint)

	# --- Bottom action bar ------------------------------------------------
	var back := _make_button("‹  BACK", Vector2(190.0, 50.0), 13)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.offset_left = 48.0
	back.offset_right = 238.0
	back.offset_top = -64.0
	back.offset_bottom = -14.0
	back.pressed.connect(_show_landing)
	root.add_child(back)

	var turn_row := HBoxContainer.new()
	turn_row.add_theme_constant_override("separation", 8)
	turn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	turn_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	turn_row.offset_left = -190.0
	turn_row.offset_right = 190.0
	turn_row.offset_top = -64.0
	turn_row.offset_bottom = -14.0
	root.add_child(turn_row)
	var turn_left := _make_button("⟲", Vector2(48.0, 46.0), 18)
	turn_left.pressed.connect(_on_turn_pressed.bind(-0.55))
	turn_row.add_child(turn_left)
	_auto_turn_label = _make_button("AUTO-TURN  ·  ON", Vector2(170.0, 46.0), 10)
	_auto_turn_label.pressed.connect(_on_auto_turn_pressed)
	turn_row.add_child(_auto_turn_label)
	var turn_right := _make_button("⟳", Vector2(48.0, 46.0), 18)
	turn_right.pressed.connect(_on_turn_pressed.bind(0.55))
	turn_row.add_child(turn_right)

	var begin := _make_button("BEGIN THE JOURNEY  ›", Vector2(320.0, 52.0), 16)
	begin.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	begin.offset_left = -368.0
	begin.offset_right = -48.0
	begin.offset_top = -66.0
	begin.offset_bottom = -14.0
	begin.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.085, 0.04, 0.95), GOLD_BRIGHT, 1, 4))
	begin.pressed.connect(_on_begin_pressed)
	root.add_child(begin)

	_select_class(_selected_class, true)
	_refresh_auto_turn_label()


func _make_class_row(character_id: String) -> Button:
	var info: Dictionary = CharacterLibrary.get_character(character_id)
	var accent: Color = info.get("color", GOLD)
	var row := Button.new()
	row.custom_minimum_size = Vector2(0.0, 50.0)
	row.focus_mode = Control.FOCUS_NONE
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.pressed.connect(_on_class_row_pressed.bind(character_id))
	row.set_meta("class_id", character_id)
	row.set_meta("accent", accent)
	_class_buttons[character_id] = row
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12.0
	h.offset_right = -12.0
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	var icon := TextureRect.new()
	icon.texture = info.get("icon")
	icon.custom_minimum_size = Vector2(34.0, 34.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = accent.lightened(0.25)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)
	var name_lbl := _make_label(str(info.get("title", "")), 15, PARCHMENT)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(name_lbl)
	var weapon_lbl := _make_label(str(info.get("forte", "")).split("·")[0].strip_edges(), 9, accent.lightened(0.2))
	weapon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	weapon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(weapon_lbl)
	_apply_class_row_style(row, character_id == _selected_class)
	return row


func _apply_class_row_style(row: Button, selected: bool) -> void:
	var accent: Color = row.get_meta("accent", GOLD)
	if selected:
		row.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.105, 0.06, 0.95), accent.lightened(0.25), 1, 4))
		row.add_theme_stylebox_override("hover", _make_style(Color(0.17, 0.125, 0.07, 0.97), GOLD_BRIGHT, 1, 4))
	else:
		row.add_theme_stylebox_override("normal", _make_style(Color(0.05, 0.044, 0.06, 0.66), Color(0.36, 0.3, 0.2, 0.55), 1, 4))
		row.add_theme_stylebox_override("hover", _make_style(Color(0.11, 0.085, 0.06, 0.94), GOLD, 1, 4))
	row.add_theme_stylebox_override("pressed", _make_style(Color(0.03, 0.026, 0.03, 0.98), GOLD_BRIGHT, 1, 4))
	row.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _make_cycle_row(title: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var caption := _make_label(title, 10, GOLD)
	caption.custom_minimum_size = Vector2(112.0, 34.0)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	var left := _make_button("‹", Vector2(38.0, 34.0), 16)
	left.add_theme_font_size_override("font_size", 16)
	left.pressed.connect(_on_cycle_pressed.bind(key, -1))
	row.add_child(left)
	var value_label := _make_label("", 13, PARCHMENT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.custom_minimum_size = Vector2(0.0, 34.0)
	row.add_child(value_label)
	_cycle_labels[key] = value_label
	var right := _make_button("›", Vector2(38.0, 34.0), 16)
	right.pressed.connect(_on_cycle_pressed.bind(key, 1))
	row.add_child(right)
	return row


func _make_swatch_row(title: String, key: String, colors: Array) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var caption := _make_label(title, 10, GOLD)
	box.add_child(caption)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	box.add_child(row)
	for color in colors:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(30.0, 30.0)
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var col: Color = color
		swatch.add_theme_stylebox_override("hover", _make_style(col.lightened(0.15), GOLD_BRIGHT, 2, 15))
		swatch.add_theme_stylebox_override("pressed", _make_style(col, GOLD_BRIGHT, 2, 15))
		swatch.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		swatch.pressed.connect(_on_swatch_pressed.bind(key, col))
		swatch.set_meta("swatch_group", key)
		swatch.set_meta("swatch_html", "#" + col.to_html(false))
		row.add_child(swatch)
		_swatch_buttons.append(swatch)
	return box


func _on_class_row_pressed(character_id: String) -> void:
	if character_id == _selected_class:
		_preview_flourish()
		return
	_select_class(character_id)


func _select_class(character_id: String, silent := false) -> void:
	var previous_info: Dictionary = CharacterLibrary.get_character(_selected_class)
	var switch_class := str(_selected_class) != character_id
	_selected_class = character_id
	var info: Dictionary = CharacterLibrary.get_character(character_id)
	var accent: Color = info.get("color", GOLD)
	if _appearance.is_empty() or switch_class or silent:
		_appearance = CharacterLibrary.default_appearance(character_id)
		if _name_edit != null and is_instance_valid(_name_edit):
			var current := _name_edit.text.strip_edges()
			if current.is_empty() or current == str(previous_info.get("name", "")) or not switch_class:
				_name_edit.text = str(info.get("name", "Aldric"))
	if _hero != null:
		_hero.call("equip_weapon", CharacterLibrary.weapon_of(character_id))
	_apply_appearance_to_hero()
	_refresh_class_ui()
	_refresh_customization_ui()
	_tint_stage(accent)
	if not silent:
		_preview_flourish()


func _apply_appearance_to_hero() -> void:
	if _hero_look != null and _hero_look.has_method("apply_appearance"):
		_hero_look.call("apply_appearance", _appearance)


func _refresh_class_ui() -> void:
	var info: Dictionary = CharacterLibrary.get_character(_selected_class)
	var accent: Color = info.get("color", GOLD)
	for cid in _class_buttons:
		_apply_class_row_style(_class_buttons[cid] as Button, str(cid) == _selected_class)
	if _class_title_label != null:
		_class_title_label.text = str(info.get("title", "")).to_upper()
		_class_title_label.add_theme_color_override("font_color", accent.lightened(0.35))
	if _class_role_label != null:
		_class_role_label.text = "%s  ·  SWORN TO THE %s" % [str(info.get("name", "")).to_upper(), str(info.get("title", "")).to_upper()]
	if _class_forte_label != null:
		_class_forte_label.text = str(info.get("forte", ""))
	if _class_blurb_label != null:
		_class_blurb_label.text = str(info.get("blurb", ""))
	if _class_weapon_label != null:
		_class_weapon_label.text = "WEAPON  ·  %s        SCHOOL  ·  %s" % [str(info.get("weapon", "")).to_upper(), str(info.get("school", "")).to_upper()]


func _refresh_customization_ui() -> void:
	for key in _cycle_labels:
		var label := _cycle_labels[key] as Label
		if label == null:
			continue
		var values: Array = _cycle_values[key]
		var names: Variant = _cycle_names[key]
		var value: Variant = _appearance.get(key, null)
		var display := "—"
		if key == "stature":
			var idx := _stature_index()
			display = str(STATURE_NAMES[idx])
		elif value != null and names is Dictionary:
			display = str((names as Dictionary).get(str(value), str(value)))
		label.text = display
	for swatch in _swatch_buttons:
		var button := swatch as Button
		if button == null or not is_instance_valid(button):
			continue
		var group := str(button.get_meta("swatch_group", ""))
		var html := str(button.get_meta("swatch_html", ""))
		var current := _appearance_color_html(group)
		var color := Color.html(html) if Color.html_is_valid(html) else Color.WHITE
		if html == current:
			button.add_theme_stylebox_override("normal", _make_style(color, GOLD_BRIGHT, 3, 15))
		else:
			button.add_theme_stylebox_override("normal", _make_style(color, Color(0.2, 0.17, 0.13, 0.9), 1, 15))


func _appearance_color_html(key: String) -> String:
	var value: Variant = _appearance.get(key, "")
	if value is Color:
		return "#" + (value as Color).to_html(false)
	return str(value)


func _stature_index() -> int:
	var stature := clampf(float(_appearance.get("stature", 1.0)), 0.92, 1.08)
	var best := 0
	var best_dist := 999.0
	for i in STATURE_VALUES.size():
		var d := absf(float(STATURE_VALUES[i]) - stature)
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _on_cycle_pressed(key: String, direction: int) -> void:
	var values: Array = _cycle_values.get(key, [])
	if values.is_empty():
		return
	var index := 0
	if key == "stature":
		index = _stature_index()
		index = (index + direction + values.size()) % values.size()
		_set_appearance_value(key, float(STATURE_VALUES[index]))
		return
	var current := str(_appearance.get(key, values[0]))
	index = values.find(current)
	if index < 0:
		index = 0
	index = (index + direction + values.size()) % values.size()
	_set_appearance_value(key, values[index])


func _on_swatch_pressed(key: String, color: Color) -> void:
	_set_appearance_value(key, color)


func _set_appearance_value(key: String, value: Variant) -> void:
	_appearance[key] = value
	_apply_appearance_to_hero()
	_refresh_customization_ui()
	if key == "stature" or key == "hair_style" or key == "face":
		_preview_flourish(true)
	else:
		_spawn_appearance_motes((_appearance_color(key)))


func _appearance_color(key: String) -> Color:
	var value: Variant = _appearance.get(key, Color(1.0, 0.8, 0.4))
	if value is Color:
		return value as Color
	if typeof(value) == TYPE_STRING and Color.html_is_valid(str(value)):
		return Color.html(str(value))
	return Color(1.0, 0.8, 0.4)


func _on_randomize_pressed() -> void:
	var rand := RandomNumberGenerator.new()
	rand.randomize()
	var hair_colors := HAIR_SWATCHES
	var skin_colors := SKIN_SWATCHES
	var eye_colors := EYE_SWATCHES
	_appearance["hair"] = "#" + (hair_colors[rand.randi_range(0, hair_colors.size() - 1)] as Color).to_html(false)
	_appearance["skin"] = "#" + (skin_colors[rand.randi_range(0, skin_colors.size() - 1)] as Color).to_html(false)
	_appearance["eyes"] = "#" + (eye_colors[rand.randi_range(0, eye_colors.size() - 1)] as Color).to_html(false)
	var styles: Array = _cycle_values["hair_style"]
	_appearance["hair_style"] = styles[rand.randi_range(0, styles.size() - 1)]
	var faces: Array = _cycle_values["face"]
	_appearance["face"] = faces[rand.randi_range(0, faces.size() - 1)]
	_appearance["stature"] = STATURE_VALUES[rand.randi_range(0, STATURE_VALUES.size() - 1)]
	_apply_appearance_to_hero()
	_refresh_customization_ui()
	_preview_flourish()


func _on_reset_appearance_pressed() -> void:
	_appearance = CharacterLibrary.default_appearance(_selected_class)
	_apply_appearance_to_hero()
	_refresh_customization_ui()
	_preview_flourish()


# ---------------------------------------------------------------------------
# Stage reactions
# ---------------------------------------------------------------------------

func _tint_stage(accent: Color) -> void:
	# Key stays warm; the two rim lights take the class colour (one tinted
	# toward teal so the silhouette keeps a hot/cold contrast).
	if _accent_lights.size() >= 3:
		_accent_lights[0].light_color = accent.lerp(Color(1.0, 0.86, 0.62), 0.6)
		_accent_lights[1].light_color = accent.lerp(Color(0.38, 0.66, 1.0), 0.55)
		_accent_lights[2].light_color = accent.lerp(Color(1.0, 0.46, 0.22), 0.5)
	_runes_ring_mat.emission = accent.lerp(Color(1.0, 0.86, 0.6), 0.45)
	_runes_ring_mat.albedo_color = accent.lerp(Color(1.0, 0.86, 0.6), 0.45).lightened(0.1)
	for label in _rune_labels:
		label.modulate = accent.lerp(Color(1.0, 0.9, 0.75), 0.45)
		label.modulate.a = 0.55
	if _preview_pivot != null:
		var pool := _preview_pivot.get_meta("pool", null) as MeshInstance3D
		if pool != null:
			var mat := pool.material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color = accent.lerp(Color(1.0, 0.86, 0.6), 0.5)
				mat.albedo_color.a = 0.22


func _preview_flourish(soft := false) -> void:
	if not VFXKit.enabled() or _preview_pivot == null:
		return
	var accent: Color = CharacterLibrary.get_character(_selected_class).get("color", GOLD)
	var ground := Vector3(0.0, 0.44, 0.0)
	if soft:
		VFXKit.motes(self, ground + Vector3(0.0, 1.0, 0.0), accent, {"amount": 12, "radius": 0.7, "scale": 1.0, "lifetime": 1.0})
		return
	VFXKit.ring_burst(self, ground, accent, 1.85, 0.55, {"amount": 32, "scale": 1.0})
	VFXKit.embers(self, ground + Vector3(0.0, 0.15, 0.0), accent, {
		"shape": "ring",
		"ring_radius": 1.0,
		"ring_inner": 0.55,
		"amount": 26,
		"lifetime": 1.3,
		"speed_min": 0.35,
		"speed_max": 1.6,
		"gravity": Vector3(0.0, 1.0, 0.0),
		"scale": 1.0,
		"turbulence": 1.1,
		"tangential": 0.8,
	})
	VFXKit.light_burst(self, ground + Vector3(0.0, 1.1, 0.0), accent, 3.4, 6.0, 0.5)
	VFXKit.flash(self, ground + Vector3(0.0, 1.0, 0.0), accent, 2.2, 0.3)
	_yaw_target = _yaw + 0.12


func _spawn_appearance_motes(color: Color) -> void:
	if not VFXKit.enabled():
		return
	VFXKit.motes(self, Vector3(0.0, 1.4, 0.0), color, {"amount": 10, "radius": 0.55, "lifetime": 0.8, "scale": 0.9, "gravity": Vector3(0.0, 0.7, 0.0)})


func _play_stage_intro() -> void:
	if _fade_rect == null:
		return
	_fade_rect.color = Color(0.01, 0.008, 0.012, 0.0)
	if not VFXKit.enabled():
		_auto_turn = false
		return


func _on_turn_pressed(step: float) -> void:
	_auto_turn = false
	_yaw_target += step
	_refresh_auto_turn_label()


func _on_auto_turn_pressed() -> void:
	_auto_turn = not _auto_turn
	_refresh_auto_turn_label()


func _refresh_auto_turn_label() -> void:
	if _auto_turn_label != null and is_instance_valid(_auto_turn_label):
		_auto_turn_label.text = "AUTO-TURN  ·  %s" % ("ON" if _auto_turn else "OFF")


# ---------------------------------------------------------------------------
# Per-frame animation
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	# Camera breathe.
	if _camera != null:
		_camera.position = Vector3(sin(_time * 0.23) * 0.12, 1.95 + sin(_time * 0.31) * 0.04, 5.15)
		_camera.look_at(Vector3(0.0, 1.42, 0.0), Vector3.UP)
	# Hero rotation, auto-turn and idle bob.
	if _preview_pivot != null:
		if _auto_turn:
			_yaw_target += delta * 0.32
		_yaw = lerpf(_yaw, _yaw_target, 1.0 - exp(-7.5 * delta))
		_preview_pivot.rotation.y = _yaw
		_preview_pivot.position.y = 0.36 + sin(_time * 1.5) * 0.022
	# Title glow pulse.
	if _title_glow != null:
		_title_glow.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_time * 1.1))
	if _title_main != null:
		_title_main.add_theme_color_override("font_color", Color(0.97, 0.92, 0.8, 1.0).lerp(Color(1.0, 0.95, 0.84, 1.0), 0.5 + 0.5 * sin(_time * 0.8)))
	# Orbiting runes.
	if _rune_root != null:
		_rune_root.rotation.y = _time * 0.18
		_rune_root.position.y = 2.05 + sin(_time * 0.6) * 0.08
	for label in _rune_labels:
		if label != null:
			label.modulate.a = 0.34 + 0.28 * (0.5 + 0.5 * sin(_time * 1.4 + float(label.get_index()) * 0.9))
	# Floating crystals.
	for crystal in _crystals:
		var node := crystal["node"] as Node3D
		if node == null:
			continue
		var base: Vector3 = crystal["base"]
		var phase: float = float(crystal["phase"])
		node.position = base + Vector3(0.0, sin(_time * float(crystal["speed"]) + phase) * 0.16, 0.0)
		node.rotation.y = _time * 0.35 + phase
	# Brazier flicker.
	for i in _brazier_lights.size():
		var light := _brazier_lights[i]
		if light != null:
			var phase := float(i) * 2.1
			light.light_energy = 1.3 + 0.3 * sin(_time * 7.3 + phase) + 0.16 * sin(_time * 13.7 + phase * 1.7)
	# Gentle accent key pulse.
	if _accent_lights.size() > 0 and _accent_lights[0] != null:
		_accent_lights[0].light_energy = 1.68 + 0.14 * sin(_time * 1.3)
	# Periodic ambient burst of embers near the arch.
	_fx_timer += delta
	if _fx_timer > 3.5 and VFXKit.enabled():
		_fx_timer = 0.0
		var accent: Color = CharacterLibrary.get_character(_selected_class).get("color", GOLD)
		VFXKit.embers(self, Vector3(0.0, 0.5, -1.4), accent, {
			"amount": 10,
			"lifetime": 2.4,
			"radius": 1.4,
			"spread": 40.0,
			"speed_min": 0.25,
			"speed_max": 0.9,
			"gravity": Vector3(0.0, 0.32, 0.0),
			"damping": 0.15,
			"scale": 0.85,
			"turbulence": 1.3,
			"explosiveness": 0.3,
		})


# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _settings != null and _settings.visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ESCAPE and _creation_root != null:
			_show_landing()
			get_viewport().set_input_as_handled()
		elif key == KEY_LEFT and _creation_root != null and (_name_edit == null or not _name_edit.has_focus()):
			_on_turn_pressed(-0.4)
			get_viewport().set_input_as_handled()
		elif key == KEY_RIGHT and _creation_root != null and (_name_edit == null or not _name_edit.has_focus()):
			_on_turn_pressed(0.4)
			get_viewport().set_input_as_handled()


func _on_continue_pressed() -> void:
	var data := SaveManager.continue_game()
	if data.is_empty():
		_on_new_journey_pressed()
		return
	_begin_transition()


func _on_new_journey_pressed() -> void:
	_show_creation("")


func _on_begin_pressed() -> void:
	var chosen_name := ""
	if _name_edit != null and is_instance_valid(_name_edit):
		chosen_name = _name_edit.text
	SaveManager.start_new_game(_selected_class, chosen_name, _appearance)
	_begin_transition()


func _begin_transition() -> void:
	if _fade_rect == null:
		get_tree().change_scene_to_file(WORLD_SCENE)
		return
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.45).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(WORLD_SCENE))


func _on_settings_pressed() -> void:
	_settings.open()


func _on_quit_pressed() -> void:
	get_tree().quit()
