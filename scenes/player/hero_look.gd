extends Node3D

## Dresses the chibi rig in one of five weapon outfits at runtime.
##
## The rig in `tiny_human.tscn` deliberately keeps its animation pivots simple.
## This script decorates those pivots with layered cloth, leather, steel, fur and
## hair, but groups every garment by weapon so switching from the longsword to
## the bow, staff, dagger or fox relic changes the whole silhouette. Shared
## pieces (face, cape, base body) are recoloured from a per-weapon palette, and
## the kitsune gets a live, swaying tail. None of the walk / run / attack pivots
## are touched: every decoration hangs off a node that already animates.

const WEAPON_ORDER := ["sword", "bow", "staff", "dagger", "kitsune"]
const OUTLINE_SHADER := preload("res://scenes/world/character_outline.gdshader")

## Per-outfit colours for the shared body, cape and cloth pieces.
const PALETTES := {
	"sword": {
		"tunic": Color(0.12, 0.21, 0.42, 1.0),
		"tunic_light": Color(0.19, 0.31, 0.56, 1.0),
		"tunic_dark": Color(0.064, 0.115, 0.26, 1.0),
		"cape": Color(0.46, 0.09, 0.09, 1.0),
		"cape_dark": Color(0.27, 0.05, 0.05, 1.0),
		"pants": Color(0.20, 0.19, 0.17, 1.0),
		"leather": Color(0.33, 0.20, 0.10, 1.0),
		"leather_dark": Color(0.17, 0.10, 0.052, 1.0),
		"boot": Color(0.16, 0.11, 0.07, 1.0),
		"steel": Color(0.66, 0.69, 0.74, 1.0),
		"brass": Color(0.87, 0.68, 0.28, 1.0),
		"hair": Color(0.30, 0.155, 0.065, 1.0),
		"hair_light": Color(0.43, 0.245, 0.10, 1.0),
		"cream": Color(0.92, 0.88, 0.78, 1.0),
		"accent": Color(0.92, 0.74, 0.32, 1.0),
		"cloth": Color(0.17, 0.29, 0.50, 1.0),
		"fur": Color(0.86, 0.84, 0.79, 1.0),
	},
	"bow": {
		"tunic": Color(0.17, 0.28, 0.16, 1.0),
		"tunic_light": Color(0.26, 0.38, 0.22, 1.0),
		"tunic_dark": Color(0.086, 0.16, 0.086, 1.0),
		"cape": Color(0.30, 0.34, 0.17, 1.0),
		"cape_dark": Color(0.16, 0.20, 0.09, 1.0),
		"pants": Color(0.24, 0.21, 0.16, 1.0),
		"leather": Color(0.40, 0.26, 0.13, 1.0),
		"leather_dark": Color(0.21, 0.13, 0.07, 1.0),
		"boot": Color(0.20, 0.14, 0.08, 1.0),
		"steel": Color(0.55, 0.56, 0.52, 1.0),
		"brass": Color(0.72, 0.55, 0.24, 1.0),
		"hair": Color(0.38, 0.22, 0.09, 1.0),
		"hair_light": Color(0.52, 0.32, 0.13, 1.0),
		"cream": Color(0.87, 0.83, 0.69, 1.0),
		"accent": Color(0.66, 0.79, 0.43, 1.0),
		"cloth": Color(0.28, 0.36, 0.20, 1.0),
		"fur": Color(0.56, 0.43, 0.27, 1.0),
	},
	"staff": {
		"tunic": Color(0.11, 0.14, 0.36, 1.0),
		"tunic_light": Color(0.19, 0.24, 0.55, 1.0),
		"tunic_dark": Color(0.052, 0.07, 0.20, 1.0),
		"cape": Color(0.16, 0.18, 0.48, 1.0),
		"cape_dark": Color(0.08, 0.09, 0.28, 1.0),
		"pants": Color(0.12, 0.12, 0.22, 1.0),
		"leather": Color(0.26, 0.21, 0.34, 1.0),
		"leather_dark": Color(0.13, 0.10, 0.19, 1.0),
		"boot": Color(0.12, 0.10, 0.18, 1.0),
		"steel": Color(0.66, 0.68, 0.78, 1.0),
		"brass": Color(0.86, 0.70, 0.34, 1.0),
		"hair": Color(0.70, 0.71, 0.76, 1.0),
		"hair_light": Color(0.86, 0.87, 0.92, 1.0),
		"cream": Color(0.90, 0.90, 0.84, 1.0),
		"accent": Color(0.64, 0.86, 0.98, 1.0),
		"cloth": Color(0.20, 0.24, 0.56, 1.0),
		"fur": Color(0.85, 0.85, 0.90, 1.0),
	},
	"dagger": {
		"tunic": Color(0.16, 0.15, 0.17, 1.0),
		"tunic_light": Color(0.24, 0.23, 0.26, 1.0),
		"tunic_dark": Color(0.08, 0.075, 0.09, 1.0),
		"cape": Color(0.25, 0.11, 0.17, 1.0),
		"cape_dark": Color(0.13, 0.05, 0.09, 1.0),
		"pants": Color(0.13, 0.12, 0.14, 1.0),
		"leather": Color(0.28, 0.19, 0.14, 1.0),
		"leather_dark": Color(0.14, 0.09, 0.07, 1.0),
		"boot": Color(0.11, 0.09, 0.08, 1.0),
		"steel": Color(0.58, 0.60, 0.66, 1.0),
		"brass": Color(0.62, 0.50, 0.26, 1.0),
		"hair": Color(0.14, 0.10, 0.08, 1.0),
		"hair_light": Color(0.24, 0.17, 0.12, 1.0),
		"cream": Color(0.80, 0.77, 0.70, 1.0),
		"accent": Color(0.75, 0.30, 0.34, 1.0),
		"cloth": Color(0.20, 0.11, 0.16, 1.0),
		"fur": Color(0.35, 0.30, 0.28, 1.0),
	},
	"kitsune": {
		# Pearl rather than paper white: warm sunset light plus bloom turned a
		# near-white kimono into a featureless blob, so the silk sits a step down
		# and a touch cool while still reading as white.
		"tunic": Color(0.82, 0.81, 0.79, 1.0),
		"tunic_light": Color(0.90, 0.89, 0.87, 1.0),
		"tunic_dark": Color(0.63, 0.62, 0.61, 1.0),
		"cape": Color(0.72, 0.20, 0.14, 1.0),
		"cape_dark": Color(0.45, 0.10, 0.08, 1.0),
		"pants": Color(0.85, 0.80, 0.70, 1.0),
		"leather": Color(0.45, 0.18, 0.12, 1.0),
		"leather_dark": Color(0.26, 0.10, 0.07, 1.0),
		"boot": Color(0.30, 0.14, 0.10, 1.0),
		"steel": Color(0.85, 0.83, 0.72, 1.0),
		"brass": Color(0.95, 0.76, 0.35, 1.0),
		"hair": Color(0.46, 0.24, 0.10, 1.0),
		"hair_light": Color(0.62, 0.36, 0.15, 1.0),
		"cream": Color(0.88, 0.86, 0.82, 1.0),
		"accent": Color(0.96, 0.72, 0.34, 1.0),
		"cloth": Color(0.82, 0.81, 0.79, 1.0),
		"fur": Color(0.86, 0.85, 0.83, 1.0),
	},
}

const BLINK_DURATION := 0.16

const CAPE_SCALES := {
	"sword": Vector3(1.0, 1.0, 1.0),
	"bow": Vector3(0.94, 0.92, 1.0),
	"staff": Vector3(1.14, 1.22, 1.0),
	"dagger": Vector3(0.90, 0.84, 1.0),
	"kitsune": Vector3(1.06, 1.12, 1.0),
}

var _mats := {}
var _mat := {}
var _groups := {}
var _outline_material: ShaderMaterial

var _body: Node3D
var _upper: Node3D
var _head: Node3D
var _left_shoulder: Node3D
var _right_shoulder: Node3D
var _left_elbow: Node3D
var _right_elbow: Node3D
var _left_knee: Node3D
var _right_knee: Node3D
var _left_foot: Node3D
var _right_foot: Node3D

var _cape_root: Node3D
var _cape_nodes: Array = []
var _hair_main: Array[MeshInstance3D] = []
var _hair_light: Array[MeshInstance3D] = []
var _hair_extras: Array = []
var _face_extras: Array = []
var appearance: Dictionary = {}

const TAIL_COUNT := 9
const TAIL_SEGMENTS := 3

var _tail_root: Node3D
var _tail_chains: Array = []
var _tail_time := 0.0
var _tail_flare := 0.0
var _tail_flare_target := 0.0
var _tail_fur_mat: ShaderMaterial
var _tail_tip_mat: ShaderMaterial

## Drives the nine-tail flare used by the Nine-Tail Requiem cast: the fan opens
## wider, lifts, and the cream tips glow warm gold. Value is 0..1.
func set_tail_flare(value: float) -> void:
	_tail_flare_target = clampf(value, 0.0, 1.0)

## Fox ears are pivoted at the skull so they can perk when running and flick
## independently on an occasional twitch.
var _ear_nodes: Array = []
var _ear_time := 0.0
var _ear_twitch := 0.0
var _ear_twitch_cooldown := 1.2

## Eye meshes and their authored scales, so a blink can squash them in Y and
## then restore them exactly.
var _eye_parts: Array = []
var _blink_cooldown := 2.4
var _blink_timer := 0.0

var _current_outfit := ""

func _ready() -> void:
	_build_materials()
	_body = get_parent().get_node_or_null("Visual/Body") as Node3D
	if _body == null:
		return
	_upper = _body.get_node_or_null("UpperBody") as Node3D
	if _upper == null:
		return
	_head = _upper.get_node_or_null("HeadPivot") as Node3D
	_left_shoulder = _upper.get_node_or_null("LeftShoulder") as Node3D
	_right_shoulder = _upper.get_node_or_null("RightShoulder") as Node3D
	_left_elbow = _upper.get_node_or_null("LeftShoulder/Elbow") as Node3D
	_right_elbow = _upper.get_node_or_null("RightShoulder/Elbow") as Node3D
	_left_knee = _body.get_node_or_null("LeftHip/Knee") as Node3D
	_right_knee = _body.get_node_or_null("RightHip/Knee") as Node3D
	_left_foot = _body.get_node_or_null("LeftHip/Knee/Foot") as Node3D
	_right_foot = _body.get_node_or_null("RightHip/Knee/Foot") as Node3D

	_mat = _mats["sword"]
	_build_common_head()
	_build_cape()
	_build_shared_finish()
	_build_contact_shadow()
	for weapon_id in WEAPON_ORDER:
		_mat = _mats[weapon_id]
		_build_outfit(weapon_id)
	_mat = _mats["kitsune"]
	_build_tail()

	var parent := get_parent()
	var equipped := str(parent.get("equipped_weapon")) if parent != null else "sword"
	_apply_outfit(equipped)
	if parent != null and parent.has_signal("weapon_changed"):
		parent.weapon_changed.connect(_on_weapon_changed)
	if not appearance.is_empty():
		_apply_appearance_now()

func _on_weapon_changed(weapon_id: String) -> void:
	_apply_outfit(weapon_id)

## Appearance customisation (skin, hair colour/style, eyes, face feature and
## stature). Accepts colours either as Color or "#rrggbb" strings so the same
## dictionary can come straight from the menu or the JSON save file.
func apply_appearance(data: Dictionary) -> void:
	appearance = data.duplicate(true)
	if _body != null:
		_apply_appearance_now()

func _color_from(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value as Color
	if typeof(value) == TYPE_STRING and Color.html_is_valid(str(value)):
		return Color.html(str(value))
	return fallback

func _set_albedo(material: Material, color: Color) -> void:
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("albedo_color", color)

func _apply_appearance_now() -> void:
	if appearance.is_empty() or _body == null:
		return
	var skin := _color_from(appearance.get("skin", Color(0.93, 0.71, 0.56)), Color(0.93, 0.71, 0.56))
	var hair := _color_from(appearance.get("hair", Color(0.3, 0.155, 0.065)), Color(0.3, 0.155, 0.065))
	var hair_light := hair.lightened(0.18)
	var eyes := _color_from(appearance.get("eyes", Color(0.17, 0.52, 0.40)), Color(0.17, 0.52, 0.40))
	for weapon_id in WEAPON_ORDER:
		var mats: Dictionary = _mats.get(weapon_id, {})
		if mats.is_empty():
			continue
		_set_albedo(mats.get("skin"), skin)
		_set_albedo(mats.get("hair"), hair)
		_set_albedo(mats.get("hair_light"), hair_light)
		var iris := mats.get("iris") as ShaderMaterial
		if iris != null:
			iris.set_shader_parameter("albedo_color", eyes)
			iris.set_shader_parameter("emission_color", Color(eyes.r * 0.55, eyes.g * 0.55, eyes.b * 0.55, 1.0))
	var style := str(appearance.get("hair_style", "short"))
	for entry in _hair_extras:
		var node := entry["node"] as Node3D
		if node != null:
			node.visible = str(entry["tag"]) == style
	var face := str(appearance.get("face", "none"))
	for entry in _face_extras:
		var node := entry["node"] as Node3D
		if node != null:
			node.visible = str(entry["tag"]) == face
	var stature := clampf(float(appearance.get("stature", 1.0)), 0.92, 1.08)
	_body.scale = Vector3.ONE * stature

func _build_materials() -> void:
	for weapon_id in WEAPON_ORDER:
		var palette: Dictionary = PALETTES[weapon_id]
		var mats := {}
		mats["skin"] = _material(Color(0.93, 0.71, 0.56), 0.78)
		mats["eye_white"] = _material(Color(0.98, 0.96, 0.90), 0.42)
		mats["iris"] = _material(Color(0.17, 0.52, 0.40), 0.26, 0.0, Color(0.06, 0.32, 0.20), 0.25)
		mats["pupil"] = _material(Color(0.035, 0.03, 0.026), 0.5)
		mats["mouth"] = _material(Color(0.52, 0.20, 0.18), 0.7)
		for key in [
			"tunic", "tunic_light", "tunic_dark", "cape", "cape_dark", "pants",
			"leather", "leather_dark", "boot", "steel", "brass", "hair",
			"hair_light", "cream", "accent", "cloth", "fur",
		]:
			var color: Color = palette[key]
			var roughness := 0.9
			var metallic := 0.0
			if key == "steel":
				roughness = 0.32
				metallic = 0.82
			elif key == "brass" or key == "accent":
				roughness = 0.36
				metallic = 0.82
			elif key == "fur":
				roughness = 1.0
			mats[key] = _material(color, roughness, metallic)
		_apply_material_polish(mats)
		_mats[weapon_id] = mats
	_mat = _mats["sword"]

## Modern material finishing: a little clearcoat on metal and leather, and a
## soft rim light on skin, hair and cloth. The rim keeps the silhouette legible
## against the new fog, while the clearcoat gives steel and brass a wet sheen
## without a single texture.
func _apply_material_polish(mats: Dictionary) -> void:
	var polish := {
		"steel": {"kind": SurfaceKit.KIND_METAL, "rim": 0.42, "rim_tint": 0.6, "pattern_scale": 3.4, "detail": 0.9, "patina": 0.35, "secondary": Color(0.46, 0.36, 0.24)},
		"brass": {"kind": SurfaceKit.KIND_METAL, "rim": 0.42, "rim_tint": 0.68, "pattern_scale": 4.2, "detail": 0.85, "patina": 0.45, "secondary": Color(0.3, 0.44, 0.36)},
		"accent": {"kind": SurfaceKit.KIND_METAL, "rim": 0.42, "rim_tint": 0.68, "pattern_scale": 4.0, "detail": 0.85, "patina": 0.45},
		"leather": {"kind": SurfaceKit.KIND_LEATHER, "rim": 0.16, "rim_tint": 0.5, "pattern_scale": 3.0, "detail": 0.9},
		"leather_dark": {"kind": SurfaceKit.KIND_LEATHER, "rim": 0.16, "rim_tint": 0.5, "pattern_scale": 3.0, "detail": 0.9},
		"boot": {"kind": SurfaceKit.KIND_LEATHER, "rim": 0.18, "rim_tint": 0.5, "pattern_scale": 3.0, "detail": 0.95},
		"hair": {"kind": SurfaceKit.KIND_FUR, "rim": 0.3, "rim_tint": 0.7, "pattern_scale": 3.6, "detail": 0.85, "bump": 0.3},
		"hair_light": {"kind": SurfaceKit.KIND_FUR, "rim": 0.3, "rim_tint": 0.7, "pattern_scale": 3.6, "detail": 0.85, "bump": 0.3},
		"skin": {"kind": SurfaceKit.KIND_SKIN, "rim": 0.18, "rim_tint": 0.8, "pattern_scale": 4.0, "detail": 0.45, "bump": 0.08},
		"fur": {"kind": SurfaceKit.KIND_FUR, "rim": 0.24, "rim_tint": 0.6, "pattern_scale": 3.0, "detail": 0.95, "bump": 0.32},
		"cream": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.22, "rim_tint": 0.55, "pattern_scale": 3.2, "detail": 0.6, "bump": 0.14},
		"cloth": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.22, "rim_tint": 0.55, "pattern_scale": 3.0, "detail": 0.75, "bump": 0.18},
		"pants": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.2, "rim_tint": 0.5, "pattern_scale": 2.8, "detail": 0.8, "bump": 0.2},
		"tunic": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.22, "rim_tint": 0.55, "pattern_scale": 2.4, "detail": 0.85, "bump": 0.22},
		"tunic_light": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.22, "rim_tint": 0.55, "pattern_scale": 2.4, "detail": 0.8, "bump": 0.2},
		"tunic_dark": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.2, "rim_tint": 0.5, "pattern_scale": 2.4, "detail": 0.85, "bump": 0.22},
		"cape": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.26, "rim_tint": 0.55, "pattern_scale": 2.0, "detail": 0.95, "bump": 0.26},
		"cape_dark": {"kind": SurfaceKit.KIND_CLOTH, "rim": 0.24, "rim_tint": 0.5, "pattern_scale": 2.0, "detail": 0.95, "bump": 0.26},
		"eye_white": {"kind": SurfaceKit.KIND_PLAIN, "rim": 0.0, "detail": 0.0, "bump": 0.0},
		"iris": {"kind": SurfaceKit.KIND_CRYSTAL, "rim": 0.0, "detail": 0.35, "bump": 0.0, "pattern_scale": 9.0},
		"pupil": {"kind": SurfaceKit.KIND_PLAIN, "rim": 0.0, "detail": 0.0, "bump": 0.0},
		"mouth": {"kind": SurfaceKit.KIND_PLAIN, "rim": 0.0, "detail": 0.15, "bump": 0.0},
	}
	for key in mats:
		var material := mats[key] as ShaderMaterial
		if material == null:
			continue
		var part := str(key)
		# Eyes and mouth are too small for a hull line â€” an outline there would
		# smear the face, so the ink pass stays on garments, skin and hair.
		if not (part in ["eye_white", "iris", "pupil", "mouth"]):
			material.next_pass = _outline_pass()
		if polish.has(part):
			SurfaceKit.retune(material, polish[part])

## A single shared inverted-hull material reused by every garment so the hero
## keeps one crisp ink contour without a texture or a second mesh.
func _outline_pass() -> ShaderMaterial:
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = OUTLINE_SHADER
		_outline_material.set_shader_parameter("outline_color", Color(0.03, 0.02, 0.05, 1.0))
		_outline_material.set_shader_parameter("outline_width", 0.0045)
	return _outline_material

func _material(color: Color, roughness := 0.9, metallic := 0.0, emission := Color(0, 0, 0, 0), energy := 0.0) -> ShaderMaterial:
	var opts := {"local_space": true, "detail": 0.8, "bump": 0.2}
	if emission.a > 0.0:
		opts["emission"] = emission
		opts["emission_energy"] = energy
	return SurfaceKit.make(color, roughness, metallic, SurfaceKit.KIND_PLAIN, opts)

func _paint(parent: Node3D, path: String, material: Material, visible := true) -> MeshInstance3D:
	var node := parent.get_node_or_null(path) as MeshInstance3D
	if node != null:
		node.material_override = material
		node.visible = visible
	return node

func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = position
	node.rotation = rotation
	parent.add_child(node)
	return node

func _sphere(parent: Node3D, radius: float, position: Vector3, material: Material, scale := Vector3.ONE, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = position
	node.scale = scale
	node.rotation = rotation
	parent.add_child(node)
	return node

func _cylinder(parent: Node3D, radius: float, height: float, position: Vector3, material: Material, rotation := Vector3.ZERO, top_radius := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = position
	node.rotation = rotation
	parent.add_child(node)
	return node

func _capsule(parent: Node3D, radius: float, height: float, position: Vector3, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 4
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = position
	node.rotation = rotation
	parent.add_child(node)
	return node

## One visibility group per outfit per animated pivot.
func _group(parent: Node3D, weapon_id: String) -> Node3D:
	var node := Node3D.new()
	node.name = "Outfit_%s" % weapon_id
	node.visible = false
	parent.add_child(node)
	if not _groups.has(weapon_id):
		_groups[weapon_id] = []
	_groups[weapon_id].append(node)
	return node

func _hair_box(size: Vector3, position: Vector3, rotation := Vector3.ZERO, light := false) -> MeshInstance3D:
	var node := _box(_head, size, position, _mat["hair_light"] if light else _mat["hair"], rotation)
	if light:
		_hair_light.append(node)
	else:
		_hair_main.append(node)
	return node

func _hair_sphere(radius: float, position: Vector3, scale := Vector3.ONE) -> MeshInstance3D:
	var node := _sphere(_head, radius, position, _mat["hair"], scale)
	_hair_main.append(node)
	return node

## One cape segment, built from a flat centre panel and two angled side panels.
## The shallow wrap keeps the cloak from reading as a rectangular slab from the
## over-the-shoulder camera while still being cheap boxes, and the pivots let
## the existing cape solver swing all three pieces together.
func _cape_strip(pivot: Node3D, width: float, height: float, y: float) -> void:
	var angle := 0.42
	var centre := width * 0.50
	var side := width * 0.31
	_cape_part(pivot, Vector3(centre, height, 0.018), Vector3(0.0, y, 0.0), "cape")
	for dir in [-1.0, 1.0]:
		var half := side * 0.5
		var offset_x: float = dir * (centre * 0.5 + half * cos(angle))
		var offset_z := -half * sin(angle)
		var lift := height * 0.015
		_cape_part(pivot, Vector3(side, height * 0.97, 0.018),
			Vector3(offset_x, y + lift, offset_z), "cape", Vector3(0.0, dir * angle, 0.0))
		_cape_part(pivot, Vector3(0.024, height * 0.90, 0.020),
			Vector3(offset_x + dir * (half - 0.012) * cos(angle), y + lift,
				offset_z - (half - 0.012) * sin(angle)),
			"cape_dark", Vector3(0.0, dir * angle, 0.0))

func _cape_part(parent: Node3D, size: Vector3, position: Vector3, key: String, rotation := Vector3.ZERO) -> MeshInstance3D:
	var node := _box(parent, size, position, _mat[key], rotation)
	_cape_nodes.append({"node": node, "key": key})
	return node

func _cape_sphere(parent: Node3D, radius: float, position: Vector3, scale: Vector3, key: String) -> MeshInstance3D:
	var node := _sphere(parent, radius, position, _mat[key], scale)
	_cape_nodes.append({"node": node, "key": key})
	return node

func _apply_outfit(weapon_id: String) -> void:
	if not _mats.has(weapon_id):
		weapon_id = "sword"
	_current_outfit = weapon_id
	_mat = _mats[weapon_id]
	for id in _groups:
		var shown: bool = str(id) == weapon_id
		for node in _groups[id]:
			(node as Node3D).visible = shown
	_recolour_base(weapon_id)
	_recolour_cape()
	if _cape_root != null:
		_cape_root.scale = CAPE_SCALES.get(weapon_id, Vector3.ONE)
	if _tail_root != null:
		_tail_root.visible = weapon_id == "kitsune"

func _recolour_base(weapon_id: String) -> void:
	var mats: Dictionary = _mats[weapon_id]
	_paint(_upper, "Torso", mats["tunic"])
	_paint(_body, "Pelvis", mats["pants"])
	_paint(_body, "Belt", mats["leather"])
	_paint(_body, "Buckle", mats["brass"])
	_paint(_body, "Satchel", mats["leather"])
	_paint(_body, "SatchelFlap", mats["leather_dark"])
	_paint(_body, "LeftHip/UpperLeg", mats["pants"])
	_paint(_body, "LeftHip/Knee/LowerLeg", mats["pants"])
	_paint(_body, "RightHip/UpperLeg", mats["pants"])
	_paint(_body, "RightHip/Knee/LowerLeg", mats["pants"])
	_paint(_body, "LeftHip/Knee/Foot/FootMesh", mats["boot"])
	_paint(_body, "RightHip/Knee/Foot/FootMesh", mats["boot"])
	if _head != null:
		_paint(_head, "Head", mats["skin"])
		_paint(_head, "Nose", mats["skin"])
		_paint(_head, "Hair", mats["hair"])
		# The block eyes in the rig are replaced by the expressive eyes above.
		_paint(_head, "EyeLeft", mats["pupil"], false)
		_paint(_head, "EyeRight", mats["pupil"], false)
	for side in ["Left", "Right"]:
		_paint(_upper, "%sShoulder/ShoulderJoint" % side, mats["skin"])
		_paint(_upper, "%sShoulder/UpperArm" % side, mats["skin"])
		_paint(_upper, "%sShoulder/Elbow/LowerArm" % side, mats["skin"])
		_paint(_upper, "%sShoulder/Elbow/Hand" % side, mats["skin"])
	for node in _hair_main:
		node.material_override = mats["hair"]
	for node in _hair_light:
		node.material_override = mats["hair_light"]

func _recolour_cape() -> void:
	for part in _cape_nodes:
		var node := part["node"] as MeshInstance3D
		var key := str(part["key"])
		if _mat.has(key):
			node.material_override = _mat[key]

# ---------------------------------------------------------------------------
# Shared face and hair
# ---------------------------------------------------------------------------

func _build_common_head() -> void:
	if _head == null:
		return
	_sphere(_head, 0.058, Vector3(-0.188, 0.150, 0.010), _mat["skin"], Vector3(0.52, 1.0, 0.78), Vector3(0.0, 0.0, 0.18))
	_sphere(_head, 0.058, Vector3(0.188, 0.150, 0.010), _mat["skin"], Vector3(0.52, 1.0, 0.78), Vector3(0.0, 0.0, -0.18))

	for side in [-1.0, 1.0]:
		var x: float = 0.073 * side
		var eye_white := _sphere(_head, 0.048, Vector3(x, 0.178, -0.177), _mat["eye_white"], Vector3(1.0, 1.18, 0.42))
		var iris := _sphere(_head, 0.026, Vector3(x, 0.176, -0.195), _mat["iris"], Vector3(1.0, 1.12, 0.36))
		var pupil := _sphere(_head, 0.014, Vector3(x, 0.174, -0.204), _mat["pupil"], Vector3(1.0, 1.15, 0.30))
		var glint := _sphere(_head, 0.008, Vector3(x - 0.008, 0.190, -0.211), _mat["eye_white"], Vector3(1.0, 1.0, 0.30))
		for part in [eye_white, iris, pupil, glint]:
			_eye_parts.append({"node": part, "base": part.scale})
		_hair_box(Vector3(0.068, 0.018, 0.016), Vector3(x, 0.252, -0.178), Vector3(0.0, 0.0, -0.16 * side))
		_sphere(_head, 0.024, Vector3(x * 1.55, 0.108, -0.166), _mat["mouth"], Vector3(1.0, 0.55, 0.25))

	_box(_head, Vector3(0.044, 0.010, 0.012), Vector3(0.0, 0.074, -0.180), _mat["mouth"])
	_box(_head, Vector3(0.030, 0.006, 0.010), Vector3(0.0, 0.061, -0.177), _mat["mouth"])

	# Layered hair: swept fringe, side locks, a back mass and a short tail.
	_hair_box(Vector3(0.100, 0.105, 0.060), Vector3(0.0, 0.287, -0.158), Vector3(-0.16, 0.0, 0.0), true)
	_hair_box(Vector3(0.092, 0.130, 0.055), Vector3(-0.093, 0.271, -0.153), Vector3(-0.10, 0.10, 0.28))
	_hair_box(Vector3(0.092, 0.142, 0.055), Vector3(0.094, 0.267, -0.150), Vector3(-0.10, -0.10, -0.30))
	_hair_box(Vector3(0.060, 0.170, 0.050), Vector3(-0.158, 0.215, -0.112), Vector3(0.0, 0.20, 0.34))
	_hair_box(Vector3(0.060, 0.178, 0.050), Vector3(0.160, 0.212, -0.108), Vector3(0.0, -0.20, -0.36), true)
	_hair_box(Vector3(0.045, 0.120, 0.045), Vector3(-0.170, 0.145, -0.060), Vector3(0.0, 0.0, 0.08))
	_hair_box(Vector3(0.045, 0.115, 0.045), Vector3(0.170, 0.148, -0.058), Vector3(0.0, 0.0, -0.08), true)
	_hair_sphere(0.170, Vector3(0.0, 0.180, 0.092), Vector3(1.10, 0.92, 0.78))
	_hair_box(Vector3(0.130, 0.090, 0.050), Vector3(0.0, 0.292, 0.075), Vector3(-0.12, 0.0, 0.0), true)
	_hair_box(Vector3(0.072, 0.168, 0.070), Vector3(0.045, 0.095, 0.175), Vector3(-0.32, 0.0, -0.16))

	# Style extensions ("long", "braid", "topknot") â€” all share the hair
	# materials and are toggled by apply_appearance().
	var long_a := _hair_box(Vector3(0.075, 0.30, 0.060), Vector3(-0.125, 0.03, 0.085), Vector3(-0.10, 0.0, 0.10))
	_hair_extras.append({"node": long_a, "tag": "long"})
	var long_b := _hair_box(Vector3(0.075, 0.30, 0.060), Vector3(0.125, 0.03, 0.085), Vector3(-0.10, 0.0, -0.10))
	_hair_extras.append({"node": long_b, "tag": "long"})
	var long_c := _hair_box(Vector3(0.165, 0.31, 0.050), Vector3(0.0, 0.015, 0.135), Vector3(-0.16, 0.0, 0.0), true)
	_hair_extras.append({"node": long_c, "tag": "long"})
	for i in 4:
		var braid := _hair_sphere(0.052 - 0.006 * float(i), Vector3(0.035 * (1.0 if i % 2 == 0 else -1.0), 0.04 - 0.068 * float(i), 0.185 + 0.012 * float(i)), Vector3(1.0, 1.15, 0.9))
		_hair_extras.append({"node": braid, "tag": "braid"})
	var tie := _hair_box(Vector3(0.070, 0.022, 0.070), Vector3(0.0, -0.175, 0.215), Vector3.ZERO, true)
	_hair_extras.append({"node": tie, "tag": "braid"})
	var bun := _hair_sphere(0.060, Vector3(0.0, 0.398, 0.030), Vector3(1.05, 0.92, 1.0))
	_hair_extras.append({"node": bun, "tag": "topknot"})
	var pin_a := _hair_box(Vector3(0.145, 0.011, 0.011), Vector3(0.0, 0.420, 0.032), Vector3(0.0, 0.0, 0.42), true)
	_hair_extras.append({"node": pin_a, "tag": "topknot"})
	var pin_b := _hair_box(Vector3(0.145, 0.011, 0.011), Vector3(0.0, 0.409, 0.036), Vector3(0.0, 0.0, -0.42), true)
	_hair_extras.append({"node": pin_b, "tag": "topknot"})

	# Face features ("beard", "scar", "war_paint"), hidden unless chosen.
	var beard := _box(_head, Vector3(0.128, 0.082, 0.050), Vector3(0.0, 0.032, -0.148), _mat["hair"])
	_face_extras.append({"node": beard, "tag": "beard"})
	var stache := _box(_head, Vector3(0.088, 0.018, 0.022), Vector3(0.0, 0.086, -0.176), _mat["hair"])
	_face_extras.append({"node": stache, "tag": "beard"})
	var scar := _box(_head, Vector3(0.013, 0.110, 0.013), Vector3(0.108, 0.185, -0.172), _mat["mouth"], Vector3(0.0, 0.0, -0.34))
	_face_extras.append({"node": scar, "tag": "scar"})
	for side in [-1.0, 1.0]:
		var paint := _box(_head, Vector3(0.068, 0.018, 0.013), Vector3(0.090 * side, 0.128, -0.172), _mat["cape"], Vector3(0.0, 0.0, 0.22 * side))
		_face_extras.append({"node": paint, "tag": "war_paint"})
	for entry in _hair_extras + _face_extras:
		var extra := entry["node"] as Node3D
		if extra != null:
			extra.visible = false

# ---------------------------------------------------------------------------
# Cape (shared geometry, recoloured per outfit)
# ---------------------------------------------------------------------------

func _build_cape() -> void:
	if _upper == null:
		return
	_cape_root = Node3D.new()
	_cape_root.name = "CapeRoot"
	_cape_root.position = Vector3(0.0, 0.44, 0.150)
	_upper.add_child(_cape_root)

	_cape_sphere(_upper, 0.042, Vector3(0.0, 0.462, 0.128), Vector3(1.35, 0.85, 0.65), "brass")
	_cape_sphere(_upper, 0.024, Vector3(-0.070, 0.472, 0.122), Vector3(1.0, 1.0, 0.55), "brass")
	_cape_sphere(_upper, 0.024, Vector3(0.070, 0.472, 0.122), Vector3(1.0, 1.0, 0.55), "brass")
	_cape_part(_upper, Vector3(0.090, 0.022, 0.030), Vector3(-0.125, 0.462, 0.112), "leather_dark", Vector3(0.0, 0.0, 0.25))
	_cape_part(_upper, Vector3(0.090, 0.022, 0.030), Vector3(0.125, 0.462, 0.112), "leather_dark", Vector3(0.0, 0.0, -0.25))

	var upper_pivot := Node3D.new()
	upper_pivot.name = "CapeUpper"
	upper_pivot.rotation = Vector3(-0.10, 0.0, 0.0)
	_cape_root.add_child(upper_pivot)
	_cape_strip(upper_pivot, 0.300, 0.205, -0.100)

	var mid_pivot := Node3D.new()
	mid_pivot.name = "CapeMid"
	mid_pivot.position = Vector3(0.0, -0.198, 0.0)
	mid_pivot.rotation = Vector3(-0.055, 0.0, 0.0)
	upper_pivot.add_child(mid_pivot)
	_cape_strip(mid_pivot, 0.340, 0.205, -0.100)
	_cape_part(mid_pivot, Vector3(0.150, 0.018, 0.022), Vector3(0.0, -0.198, -0.004), "cape_dark")

	var lower_pivot := Node3D.new()
	lower_pivot.name = "CapeLower"
	lower_pivot.position = Vector3(0.0, -0.198, 0.0)
	lower_pivot.rotation = Vector3(-0.035, 0.0, 0.0)
	mid_pivot.add_child(lower_pivot)
	_cape_strip(lower_pivot, 0.382, 0.205, -0.100)
	_cape_part(lower_pivot, Vector3(0.180, 0.020, 0.022), Vector3(0.0, -0.198, -0.004), "brass")

# ---------------------------------------------------------------------------
# Shared finishing pieces (neck, collar, shoulder studs, contact shadow)
# ---------------------------------------------------------------------------

## The join between head and torso was the one place the rig showed its seams.
## A skin neck, a leather collar with a brass trim and two shoulder studs are
## built once and recoloured per outfit through the cape-part table.
func _build_shared_finish() -> void:
	if _upper == null:
		return
	_cylinder(_upper, 0.068, 0.100, Vector3(0.0, 0.472, 0.0), _mat["skin"], Vector3.ZERO, 0.062)
	var collar := _cylinder(_upper, 0.163, 0.030, Vector3(0.0, 0.480, 0.0), _mat["leather_dark"], Vector3.ZERO, 0.145)
	_cape_nodes.append({"node": collar, "key": "leather_dark"})
	var trim := _cylinder(_upper, 0.170, 0.012, Vector3(0.0, 0.495, 0.0), _mat["brass"], Vector3.ZERO, 0.158)
	_cape_nodes.append({"node": trim, "key": "brass"})
	for side in [-1.0, 1.0]:
		var stud := _sphere(_upper, 0.018, Vector3(0.118 * side, 0.482, -0.104), _mat["brass"], Vector3(1.0, 0.8, 1.0))
		_cape_nodes.append({"node": stud, "key": "brass"})

## A soft, radial contact shadow under the hero. It is a procedural gradient on
## a flat quad, so it needs no texture and never pops against the ground.
func _build_contact_shadow() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.55))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(0.64, 0.64)
	var node := MeshInstance3D.new()
	node.name = "ContactShadow"
	node.mesh = quad
	node.material_override = material
	node.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	node.position = Vector3(0.0, 0.018, -0.02)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# ---------------------------------------------------------------------------
# Outfits
# ---------------------------------------------------------------------------

func _build_outfit(weapon_id: String) -> void:
	match weapon_id:
		"sword":
			_build_knight()
		"bow":
			_build_hunter()
		"staff":
			_build_wizard()
		"dagger":
			_build_rogue()
		"kitsune":
			_build_kitsune()

## Knight: blue tabard, tapered steel cuirass, faulds, plumed helm and plate boots.
func _build_knight() -> void:
	var chest := _group(_upper, "sword")
	var hips := _group(_body, "sword")

	_cylinder(chest, 0.068, 0.090, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_sphere(chest, 0.098, Vector3(0.0, 0.452, 0.0), _mat["steel"], Vector3(1.14, 0.44, 1.02))
	# A tapered breastplate (wide at the shoulders, pinched at the waist) reads
	# as an armoured torso rather than a ball glued onto the chest capsule.
	_sphere(chest, 0.166, Vector3(0.0, 0.275, -0.006), _mat["steel"], Vector3(1.0, 1.30, 0.90))
	_box(chest, Vector3(0.026, 0.310, 0.026), Vector3(0.0, 0.278, -0.150), _mat["brass"])
	_box(chest, Vector3(0.250, 0.022, 0.026), Vector3(0.0, 0.385, -0.132), _mat["brass"])
	_box(chest, Vector3(0.140, 0.430, 0.018), Vector3(0.0, 0.190, -0.160), _mat["tunic"])
	_box(chest, Vector3(0.042, 0.430, 0.020), Vector3(-0.052, 0.190, -0.164), _mat["brass"])
	_box(chest, Vector3(0.042, 0.430, 0.020), Vector3(0.052, 0.190, -0.164), _mat["brass"])
	_box(chest, Vector3(0.150, 0.380, 0.018), Vector3(0.0, 0.190, 0.150), _mat["tunic_dark"])

	for i in 3:
		var step := float(i)
		var width := 0.265 - 0.020 * step
		var y := -0.020 - 0.055 * step
		var z := 0.100 + 0.006 * step
		_box(hips, Vector3(width, 0.066, 0.020), Vector3(0.0, y, -z), _mat["steel"], Vector3(0.18, 0.0, 0.0))
		_box(hips, Vector3(width, 0.066, 0.020), Vector3(0.0, y, z), _mat["steel"], Vector3(-0.18, 0.0, 0.0))
	_box(hips, Vector3(0.300, 0.045, 0.210), Vector3(0.0, 0.055, 0.0), _mat["leather"])
	_box(hips, Vector3(0.060, 0.060, 0.022), Vector3(0.0, 0.055, -0.112), _mat["brass"])
	_box(hips, Vector3(0.085, 0.105, 0.060), Vector3(-0.165, -0.020, -0.070), _mat["leather"], Vector3(0.0, 0.28, 0.0))
	_box(hips, Vector3(0.070, 0.082, 0.052), Vector3(0.168, -0.018, 0.060), _mat["leather_dark"], Vector3(0.0, -0.30, 0.0))
	_box(hips, Vector3(0.045, 0.330, 0.028), Vector3(-0.165, 0.070, 0.155), _mat["leather_dark"], Vector3(0.20, 0.0, 0.34))
	_box(hips, Vector3(0.058, 0.030, 0.038), Vector3(-0.165, 0.220, 0.155), _mat["brass"], Vector3(0.20, 0.0, 0.34))

	if _head != null:
		var helm := _group(_head, "sword")
		_sphere(helm, 0.208, Vector3(0.0, 0.285, 0.012), _mat["steel"], Vector3(1.02, 0.72, 1.02))
		_box(helm, Vector3(0.034, 0.130, 0.030), Vector3(0.0, 0.232, -0.196), _mat["steel"])
		_box(helm, Vector3(0.350, 0.022, 0.330), Vector3(0.0, 0.328, 0.010), _mat["brass"])
		_box(helm, Vector3(0.096, 0.170, 0.040), Vector3(0.0, 0.320, -0.206), _mat["steel"], Vector3(0.18, 0.0, 0.0))
		# Swept horsehair crest instead of a blocky slab.
		_sphere(helm, 0.066, Vector3(0.0, 0.455, 0.045), _mat["cape"], Vector3(0.50, 0.85, 2.10))
		_box(helm, Vector3(0.030, 0.150, 0.026), Vector3(0.0, 0.380, 0.170), _mat["cape"], Vector3(-0.42, 0.0, 0.0))
		_sphere(helm, 0.025, Vector3(0.0, 0.336, -0.198), _mat["accent"], Vector3(1.0, 0.9, 0.6))

	for shoulder in [_left_shoulder, _right_shoulder]:
		if shoulder == null:
			continue
		var arm := _group(shoulder, "sword")
		_sphere(arm, 0.086, Vector3(0.0, 0.008, 0.0), _mat["steel"], Vector3(1.16, 0.58, 1.02))
		_sphere(arm, 0.022, Vector3(0.0, 0.056, -0.020), _mat["brass"], Vector3(1.0, 0.7, 1.0))
		_cylinder(arm, 0.060, 0.205, Vector3(0.0, -0.130, 0.0), _mat["tunic"], Vector3.ZERO, 0.052)
		_cylinder(arm, 0.076, 0.024, Vector3(0.0, -0.028, 0.0), _mat["steel"], Vector3.ZERO, 0.084)

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "sword")
		_cylinder(arm, 0.052, 0.205, Vector3(0.0, -0.145, 0.0), _mat["steel"], Vector3.ZERO, 0.056)
		_cylinder(arm, 0.060, 0.020, Vector3(0.0, -0.055, 0.0), _mat["brass"])
		_cylinder(arm, 0.060, 0.018, Vector3(0.0, -0.238, 0.0), _mat["brass"], Vector3.ZERO, 0.056)
		_box(arm, Vector3(0.040, 0.150, 0.014), Vector3(0.0, -0.145, -0.054), _mat["steel"])

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "sword")
		_sphere(leg, 0.066, Vector3(0.0, 0.0, -0.050), _mat["steel"], Vector3(1.0, 0.85, 0.50))
		_sphere(leg, 0.022, Vector3(0.0, 0.0, -0.088), _mat["brass"], Vector3(1.0, 1.0, 0.45))
		_cylinder(leg, 0.066, 0.290, Vector3(0.0, -0.200, 0.0), _mat["steel"], Vector3.ZERO, 0.058)
		_box(leg, Vector3(0.072, 0.190, 0.020), Vector3(0.0, -0.200, -0.064), _mat["brass"])

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "sword")
		_box(boot, Vector3(0.146, 0.020, 0.238), Vector3(0.0, -0.048, -0.038), _mat["leather_dark"])
		_sphere(boot, 0.072, Vector3(0.0, -0.030, -0.118), _mat["steel"], Vector3(1.0, 0.58, 0.92))
		_box(boot, Vector3(0.126, 0.016, 0.030), Vector3(0.0, 0.007, -0.054), _mat["brass"])

## Hunter: green hood and cloak, crossed leather harness, quiver and wrapped boots.
func _build_hunter() -> void:
	var chest := _group(_upper, "bow")
	var hips := _group(_body, "bow")

	_cylinder(chest, 0.066, 0.085, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_cylinder(chest, 0.150, 0.100, Vector3(0.0, 0.442, 0.0), _mat["tunic_dark"], Vector3.ZERO, 0.092)
	# Fitted leather jerkin with the tunic showing at the hem.
	_sphere(chest, 0.162, Vector3(0.0, 0.262, -0.004), _mat["leather_dark"], Vector3(1.0, 1.30, 0.90))
	_box(chest, Vector3(0.052, 0.430, 0.016), Vector3(0.0, 0.262, -0.150), _mat["leather"], Vector3(0.0, 0.0, 0.62))
	_box(chest, Vector3(0.052, 0.410, 0.016), Vector3(0.0, 0.262, -0.150), _mat["leather"], Vector3(0.0, 0.0, -0.62))
	_box(chest, Vector3(0.066, 0.056, 0.022), Vector3(0.0, 0.255, -0.162), _mat["brass"])
	_box(chest, Vector3(0.230, 0.120, 0.018), Vector3(0.0, 0.105, -0.156), _mat["tunic"])

	if _head != null:
		var hood := _group(_head, "bow")
		_sphere(hood, 0.218, Vector3(0.0, 0.205, 0.055), _mat["cloth"], Vector3(1.04, 1.08, 0.92))
		_box(hood, Vector3(0.300, 0.050, 0.060), Vector3(0.0, 0.340, -0.150), _mat["cloth"], Vector3(0.35, 0.0, 0.0))
		_box(hood, Vector3(0.100, 0.220, 0.020), Vector3(-0.160, 0.200, -0.155), _mat["cloth"], Vector3(0.0, 0.0, 0.10))
		_box(hood, Vector3(0.100, 0.220, 0.020), Vector3(0.160, 0.200, -0.155), _mat["cloth"], Vector3(0.0, 0.0, -0.10))
		_box(hood, Vector3(0.030, 0.280, 0.050), Vector3(0.200, 0.320, 0.060), _mat["accent"], Vector3(-0.25, 0.20, 0.35))
		_box(hood, Vector3(0.022, 0.050, 0.020), Vector3(0.200, 0.450, 0.060), _mat["accent"], Vector3(-0.25, 0.20, 0.35))

	# Quiver and three arrows on the back.
	_cylinder(hips, 0.055, 0.360, Vector3(0.155, 0.185, 0.165), _mat["leather"], Vector3(0.26, 0.0, 0.30))
	for i in 3:
		var offset := -0.030 + 0.030 * float(i)
		_cylinder(hips, 0.008, 0.270, Vector3(0.135 + offset, 0.380, 0.200 + offset), _mat["cream"], Vector3(0.26, 0.0, 0.30))
		_box(hips, Vector3(0.030, 0.050, 0.010), Vector3(0.135 + offset, 0.480, 0.200 + offset), _mat["accent"], Vector3(0.26, 0.0, 0.30))

	_box(hips, Vector3(0.300, 0.045, 0.210), Vector3(0.0, 0.055, 0.0), _mat["leather_dark"])
	_box(hips, Vector3(0.058, 0.058, 0.020), Vector3(0.0, 0.055, -0.112), _mat["brass"])
	_box(hips, Vector3(0.085, 0.100, 0.060), Vector3(-0.160, -0.020, -0.070), _mat["leather"], Vector3(0.0, 0.28, 0.0))
	_box(hips, Vector3(0.075, 0.095, 0.055), Vector3(0.165, -0.018, 0.060), _mat["leather"], Vector3(0.0, -0.30, 0.0))
	_box(hips, Vector3(0.040, 0.180, 0.025), Vector3(-0.175, -0.060, 0.100), _mat["steel"], Vector3(0.1, 0.0, 0.25))
	_box(hips, Vector3(0.025, 0.060, 0.020), Vector3(-0.175, 0.050, 0.100), _mat["brass"], Vector3(0.1, 0.0, 0.25))

	for shoulder in [_left_shoulder, _right_shoulder]:
		if shoulder == null:
			continue
		var arm := _group(shoulder, "bow")
		_sphere(arm, 0.072, Vector3(0.0, 0.0, 0.0), _mat["tunic_dark"], Vector3(1.04, 0.82, 1.02))
		_cylinder(arm, 0.058, 0.220, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.054)
		_cylinder(arm, 0.064, 0.024, Vector3(0.0, -0.024, 0.0), _mat["leather"], Vector3.ZERO, 0.066)

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "bow")
		_cylinder(arm, 0.052, 0.200, Vector3(0.0, -0.145, 0.0), _mat["leather"], Vector3.ZERO, 0.047)
		_cylinder(arm, 0.058, 0.018, Vector3(0.0, -0.056, 0.0), _mat["leather_dark"])
		_cylinder(arm, 0.056, 0.016, Vector3(0.0, -0.238, 0.0), _mat["leather_dark"])
		_box(arm, Vector3(0.040, 0.150, 0.014), Vector3(0.0, -0.145, -0.052), _mat["leather_dark"])

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "bow")
		_cylinder(leg, 0.063, 0.260, Vector3(0.0, -0.200, 0.0), _mat["leather_dark"], Vector3.ZERO, 0.056)
		_box(leg, Vector3(0.124, 0.028, 0.172), Vector3(0.0, -0.055, 0.0), _mat["leather"])
		_sphere(leg, 0.062, Vector3(0.0, -0.004, -0.052), _mat["leather"], Vector3(1.0, 0.78, 0.52))

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "bow")
		_box(boot, Vector3(0.142, 0.020, 0.236), Vector3(0.0, -0.048, -0.038), _mat["leather_dark"])
		_sphere(boot, 0.070, Vector3(0.0, -0.030, -0.118), _mat["boot"], Vector3(1.0, 0.58, 0.92))
		_box(boot, Vector3(0.146, 0.016, 0.040), Vector3(0.0, 0.007, -0.054), _mat["leather"])

## Wizard: indigo robe, long sleeves, silver beard, and a tall pointed hat.
func _build_wizard() -> void:
	var chest := _group(_upper, "staff")
	var hips := _group(_body, "staff")

	_cylinder(chest, 0.068, 0.090, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_sphere(chest, 0.166, Vector3(0.0, 0.272, -0.006), _mat["tunic"], Vector3(1.0, 1.30, 0.92))
	_box(chest, Vector3(0.048, 0.240, 0.018), Vector3(-0.058, 0.352, -0.150), _mat["cream"], Vector3(0.0, 0.0, 0.50))
	_box(chest, Vector3(0.048, 0.240, 0.018), Vector3(0.058, 0.352, -0.150), _mat["cream"], Vector3(0.0, 0.0, -0.50))
	for i in 3:
		var y := 0.125 + 0.072 * float(i)
		_sphere(chest, 0.014, Vector3(-0.072 + 0.018 * float(i), y, -0.146), _mat["accent"], Vector3(1.0, 1.0, 0.5))
		_sphere(chest, 0.011, Vector3(0.080 - 0.016 * float(i), y + 0.030, -0.146), _mat["brass"], Vector3(1.0, 1.0, 0.5))

	_cylinder(hips, 0.275, 0.680, Vector3(0.0, -0.285, 0.0), _mat["tunic_dark"], Vector3.ZERO, 0.156)
	_cylinder(hips, 0.190, 0.044, Vector3(0.0, -0.005, 0.0), _mat["brass"], Vector3.ZERO, 0.172)
	_box(hips, Vector3(0.055, 0.600, 0.020), Vector3(0.0, -0.280, -0.228), _mat["accent"], Vector3(0.12, 0.0, 0.0))
	_box(hips, Vector3(0.230, 0.040, 0.060), Vector3(0.0, 0.055, -0.100), _mat["leather"])
	_box(hips, Vector3(0.065, 0.070, 0.030), Vector3(0.0, 0.040, -0.132), _mat["brass"])
	_box(hips, Vector3(0.075, 0.100, 0.055), Vector3(-0.170, -0.020, -0.050), _mat["leather"], Vector3(0.0, 0.28, 0.0))

	if _head != null:
		var hat := _group(_head, "staff")
		_cylinder(hat, 0.315, 0.028, Vector3(0.0, 0.345, 0.0), _mat["tunic"], Vector3.ZERO, 0.315)
		_cylinder(hat, 0.140, 0.460, Vector3(0.0, 0.565, 0.015), _mat["tunic"], Vector3.ZERO, 0.012)
		_cylinder(hat, 0.148, 0.048, Vector3(0.0, 0.368, 0.010), _mat["brass"], Vector3.ZERO, 0.144)
		_sphere(hat, 0.026, Vector3(0.0, 0.372, -0.146), _mat["accent"], Vector3(1.0, 1.0, 0.5))
		_sphere(hat, 0.098, Vector3(0.0, 0.020, -0.150), _mat["hair_light"], Vector3(0.98, 1.55, 0.58))
		_box(hat, Vector3(0.130, 0.028, 0.030), Vector3(0.0, 0.100, -0.192), _mat["hair_light"])
		_box(hat, Vector3(0.030, 0.090, 0.030), Vector3(-0.098, 0.060, -0.176), _mat["hair_light"], Vector3(0.0, 0.0, 0.18))
		_box(hat, Vector3(0.030, 0.090, 0.030), Vector3(0.098, 0.060, -0.176), _mat["hair_light"], Vector3(0.0, 0.0, -0.18))

	for shoulder in [_left_shoulder, _right_shoulder]:
		if shoulder == null:
			continue
		var arm := _group(shoulder, "staff")
		_sphere(arm, 0.074, Vector3(0.0, 0.0, 0.0), _mat["tunic"], Vector3(1.04, 0.84, 1.02))
		_cylinder(arm, 0.060, 0.220, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.064)

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "staff")
		_cylinder(arm, 0.086, 0.230, Vector3(0.0, -0.150, 0.0), _mat["tunic"], Vector3.ZERO, 0.050)
		_cylinder(arm, 0.088, 0.024, Vector3(0.0, -0.244, 0.0), _mat["brass"], Vector3.ZERO, 0.078)
		_box(arm, Vector3(0.040, 0.140, 0.014), Vector3(0.0, -0.155, -0.084), _mat["accent"])

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "staff")
		_cylinder(leg, 0.062, 0.250, Vector3(0.0, -0.205, 0.0), _mat["boot"], Vector3.ZERO, 0.056)
		_box(leg, Vector3(0.030, 0.060, 0.030), Vector3(0.0, -0.040, -0.056), _mat["brass"])

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "staff")
		_box(boot, Vector3(0.132, 0.020, 0.224), Vector3(0.0, -0.046, -0.036), _mat["leather_dark"])
		_sphere(boot, 0.066, Vector3(0.0, -0.028, -0.110), _mat["boot"], Vector3(1.0, 0.58, 0.92))
		_box(boot, Vector3(0.120, 0.014, 0.030), Vector3(0.0, 0.006, -0.052), _mat["brass"])

## Rogue: charcoal hood and face wrap, crossed harness, belt knives and soft boots.
func _build_rogue() -> void:
	var chest := _group(_upper, "dagger")
	var hips := _group(_body, "dagger")

	_cylinder(chest, 0.068, 0.090, Vector3(0.0, 0.470, 0.0), _mat["cloth"])
	_sphere(chest, 0.140, Vector3(0.0, 0.445, 0.000), _mat["cloth"], Vector3(1.05, 0.50, 1.00))
	_sphere(chest, 0.160, Vector3(0.0, 0.262, -0.004), _mat["tunic_dark"], Vector3(1.0, 1.30, 0.90))
	_box(chest, Vector3(0.048, 0.420, 0.016), Vector3(0.0, 0.262, -0.156), _mat["leather"], Vector3(0.0, 0.0, 0.66))
	_box(chest, Vector3(0.048, 0.400, 0.016), Vector3(0.0, 0.262, -0.156), _mat["leather_dark"], Vector3(0.0, 0.0, -0.66))
	_box(chest, Vector3(0.058, 0.068, 0.022), Vector3(0.0, 0.250, -0.168), _mat["steel"])
	_box(chest, Vector3(0.220, 0.120, 0.016), Vector3(0.0, 0.110, -0.152), _mat["tunic_dark"])

	if _head != null:
		var hood := _group(_head, "dagger")
		_sphere(hood, 0.216, Vector3(0.0, 0.215, 0.050), _mat["cloth"], Vector3(1.04, 1.06, 0.94))
		_box(hood, Vector3(0.240, 0.120, 0.050), Vector3(0.0, 0.105, -0.184), _mat["cloth"], Vector3(0.10, 0.0, 0.0))
		_box(hood, Vector3(0.160, 0.220, 0.100), Vector3(0.0, 0.320, 0.150), _mat["cloth"], Vector3(-0.40, 0.0, 0.0))
		_box(hood, Vector3(0.300, 0.050, 0.050), Vector3(0.0, 0.300, -0.150), _mat["leather_dark"], Vector3(0.25, 0.0, 0.0))
		_box(hood, Vector3(0.022, 0.070, 0.020), Vector3(0.0, 0.160, -0.205), _mat["accent"])

	_box(hips, Vector3(0.300, 0.045, 0.210), Vector3(0.0, 0.055, 0.0), _mat["leather_dark"])
	_box(hips, Vector3(0.060, 0.060, 0.020), Vector3(0.0, 0.055, -0.112), _mat["steel"])
	_box(hips, Vector3(0.080, 0.100, 0.055), Vector3(-0.165, -0.020, -0.070), _mat["leather"], Vector3(0.0, 0.28, 0.0))
	_box(hips, Vector3(0.080, 0.100, 0.055), Vector3(0.165, -0.020, -0.070), _mat["leather"], Vector3(0.0, -0.28, 0.0))
	_box(hips, Vector3(0.040, 0.180, 0.025), Vector3(-0.178, -0.030, 0.105), _mat["leather_dark"], Vector3(0.15, 0.0, 0.22))
	_box(hips, Vector3(0.040, 0.160, 0.025), Vector3(0.178, -0.040, 0.100), _mat["leather_dark"], Vector3(0.15, 0.0, -0.22))
	_box(hips, Vector3(0.038, 0.060, 0.020), Vector3(-0.178, 0.040, 0.105), _mat["brass"], Vector3(0.15, 0.0, 0.22))
	_box(hips, Vector3(0.038, 0.060, 0.020), Vector3(0.178, 0.030, 0.100), _mat["brass"], Vector3(0.15, 0.0, -0.22))

	for shoulder in [_left_shoulder, _right_shoulder]:
		if shoulder == null:
			continue
		var arm := _group(shoulder, "dagger")
		_sphere(arm, 0.072, Vector3(0.0, 0.004, 0.0), _mat["tunic_dark"], Vector3(1.06, 0.74, 1.00))
		_cylinder(arm, 0.056, 0.220, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.052)
		_box(arm, Vector3(0.108, 0.020, 0.108), Vector3(0.0, 0.052, 0.0), _mat["leather"], Vector3(0.0, 0.0, 0.10))

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "dagger")
		_cylinder(arm, 0.050, 0.200, Vector3(0.0, -0.145, 0.0), _mat["cloth"], Vector3.ZERO, 0.045)
		for i in 3:
			_cylinder(arm, 0.054, 0.012, Vector3(0.0, -0.075 - 0.060 * float(i), 0.0), _mat["leather_dark"])
		_box(arm, Vector3(0.036, 0.120, 0.012), Vector3(0.0, -0.150, -0.050), _mat["leather"])

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "dagger")
		_cylinder(leg, 0.060, 0.250, Vector3(0.0, -0.200, 0.0), _mat["leather_dark"], Vector3.ZERO, 0.052)
		_sphere(leg, 0.060, Vector3(0.0, -0.004, -0.050), _mat["leather"], Vector3(1.0, 0.74, 0.50))
		_box(leg, Vector3(0.112, 0.022, 0.150), Vector3(0.0, -0.055, 0.0), _mat["leather"], Vector3(0.10, 0.0, 0.0))

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "dagger")
		_box(boot, Vector3(0.132, 0.020, 0.222), Vector3(0.0, -0.046, -0.036), _mat["leather_dark"])
		_sphere(boot, 0.064, Vector3(0.0, -0.030, -0.108), _mat["boot"], Vector3(1.0, 0.56, 0.90))
		_box(boot, Vector3(0.128, 0.014, 0.032), Vector3(0.0, 0.006, -0.052), _mat["leather"])

## Kitsune: white kimono, vermilion haori and obi, fox ears and a living tail.
func _build_kitsune() -> void:
	var chest := _group(_upper, "kitsune")
	var hips := _group(_body, "kitsune")

	_cylinder(chest, 0.068, 0.088, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_sphere(chest, 0.166, Vector3(0.0, 0.272, -0.006), _mat["tunic"], Vector3(1.0, 1.30, 0.92))
	_box(chest, Vector3(0.056, 0.240, 0.020), Vector3(-0.066, 0.348, -0.150), _mat["cape"], Vector3(0.0, 0.0, 0.55))
	_box(chest, Vector3(0.056, 0.240, 0.020), Vector3(0.066, 0.348, -0.150), _mat["cape"], Vector3(0.0, 0.0, -0.55))
	_box(chest, Vector3(0.022, 0.240, 0.024), Vector3(0.0, 0.344, -0.156), _mat["brass"], Vector3(0.0, 0.0, 0.0))
	_box(chest, Vector3(0.200, 0.080, 0.018), Vector3(0.0, 0.132, -0.154), _mat["tunic_light"])

	_box(hips, Vector3(0.310, 0.100, 0.220), Vector3(0.0, 0.040, 0.0), _mat["cape"])
	_box(hips, Vector3(0.330, 0.030, 0.230), Vector3(0.0, 0.098, 0.0), _mat["brass"])
	_box(hips, Vector3(0.090, 0.055, 0.030), Vector3(0.0, 0.045, -0.126), _mat["brass"])
	_cylinder(hips, 0.235, 0.420, Vector3(0.0, -0.200, 0.0), _mat["tunic_dark"], Vector3.ZERO, 0.152)
	_box(hips, Vector3(0.045, 0.380, 0.020), Vector3(-0.080, -0.195, -0.206), _mat["cape"], Vector3(0.10, 0.0, 0.06))
	_box(hips, Vector3(0.045, 0.380, 0.020), Vector3(0.080, -0.195, -0.206), _mat["cape"], Vector3(0.10, 0.0, -0.06))

	# Gold fox charm at the hip.
	_sphere(hips, 0.058, Vector3(0.175, -0.020, -0.095), _mat["cream"], Vector3(0.90, 1.10, 0.36))
	_box(hips, Vector3(0.018, 0.014, 0.012), Vector3(0.160, -0.002, -0.128), _mat["cape"])
	_box(hips, Vector3(0.018, 0.014, 0.012), Vector3(0.190, -0.002, -0.128), _mat["cape"])
	_box(hips, Vector3(0.014, 0.030, 0.012), Vector3(0.175, -0.050, -0.128), _mat["cape"], Vector3(0.0, 0.0, 0.78))

	if _head != null:
		var fox := _group(_head, "kitsune")
		for side in [-1.0, 1.0]:
			var ear := Node3D.new()
			ear.name = "FoxEarPivot"
			ear.position = Vector3(0.0921 * side, 0.3016, 0.010)
			ear.rotation = Vector3(0.0, 0.0, -0.18 * side)
			fox.add_child(ear)
			_cylinder(ear, 0.066, 0.200, Vector3(0.0, 0.100, 0.0), _mat["fur"], Vector3.ZERO, 0.008)
			_cylinder(ear, 0.035, 0.130, Vector3(0.0012 * side, 0.0820, -0.032), _mat["cape"], Vector3.ZERO, 0.006)
			_ear_nodes.append({"pivot": ear, "side": float(side), "base": ear.rotation})
		_box(fox, Vector3(0.100, 0.040, 0.080), Vector3(-0.100, 0.310, 0.010), _mat["fur"], Vector3(0.0, 0.0, 0.14))
		_box(fox, Vector3(0.100, 0.040, 0.080), Vector3(0.100, 0.310, 0.010), _mat["fur"], Vector3(0.0, 0.0, -0.14))
		_box(fox, Vector3(0.060, 0.022, 0.020), Vector3(0.0, 0.340, -0.196), _mat["brass"])

	for shoulder in [_left_shoulder, _right_shoulder]:
		if shoulder == null:
			continue
		var arm := _group(shoulder, "kitsune")
		_sphere(arm, 0.074, Vector3(0.0, 0.004, 0.0), _mat["tunic"], Vector3(1.04, 0.80, 1.00))
		_cylinder(arm, 0.062, 0.220, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.068)
		_cylinder(arm, 0.070, 0.024, Vector3(0.0, -0.026, 0.0), _mat["cape"], Vector3.ZERO, 0.074)

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "kitsune")
		_cylinder(arm, 0.086, 0.230, Vector3(0.0, -0.150, 0.0), _mat["tunic"], Vector3.ZERO, 0.050)
		_cylinder(arm, 0.086, 0.026, Vector3(0.0, -0.242, 0.0), _mat["cape"], Vector3.ZERO, 0.076)
		_box(arm, Vector3(0.038, 0.130, 0.014), Vector3(0.0, -0.155, -0.082), _mat["brass"])

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "kitsune")
		_cylinder(leg, 0.060, 0.250, Vector3(0.0, -0.200, 0.0), _mat["tunic_dark"], Vector3.ZERO, 0.054)
		_box(leg, Vector3(0.038, 0.020, 0.028), Vector3(0.0, -0.040, -0.056), _mat["cape"])

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "kitsune")
		_box(boot, Vector3(0.130, 0.020, 0.220), Vector3(0.0, -0.046, -0.036), _mat["leather_dark"])
		_sphere(boot, 0.064, Vector3(0.0, -0.030, -0.108), _mat["boot"], Vector3(1.0, 0.56, 0.90))
		_box(boot, Vector3(0.126, 0.014, 0.030), Vector3(0.0, 0.006, -0.052), _mat["brass"])

# ---------------------------------------------------------------------------
# Kitsune tail
# ---------------------------------------------------------------------------

func _build_tail() -> void:
	if _body == null:
		return
	_tail_root = Node3D.new()
	_tail_root.name = "KitsuneTail"
	_tail_root.position = Vector3(0.0, -0.055, 0.118)
	_body.add_child(_tail_root)

	# Dedicated tail materials: warm golden-fawn fur with ivory tips so the
	# nine brushes read against the white kimono instead of bleaching into it.
	# Emission stays at zero until the requiem flare lights the tips.
	_tail_fur_mat = _material(Color(0.68, 0.48, 0.30, 1.0), 1.0)
	SurfaceKit.retune(_tail_fur_mat, {
		"kind": SurfaceKit.KIND_FUR, "rim": 0.34, "rim_tint": 0.65,
		"pattern_scale": 3.2, "detail": 0.95, "bump": 0.34,
		"emission": Color(1.0, 0.78, 0.48), "emission_energy": 0.0,
	})
	_tail_fur_mat.next_pass = _outline_pass()
	_tail_tip_mat = _material(Color(0.97, 0.88, 0.72, 1.0), 1.0)
	SurfaceKit.retune(_tail_tip_mat, {
		"kind": SurfaceKit.KIND_FUR, "rim": 0.38, "rim_tint": 0.55,
		"pattern_scale": 3.6, "detail": 0.9, "bump": 0.3,
		"emission": Color(1.0, 0.70, 0.30), "emission_energy": 0.0,
	})
	_tail_tip_mat.next_pass = _outline_pass()

	var rings_seg0: Array = [
		Vector2(-0.025, 0.022), Vector2(0.02, 0.040), Vector2(0.08, 0.055),
		Vector2(0.14, 0.062), Vector2(0.19, 0.062), Vector2(0.21, 0.056),
	]
	var rings_seg1: Array = [
		Vector2(-0.035, 0.048), Vector2(0.01, 0.060), Vector2(0.07, 0.066),
		Vector2(0.12, 0.062), Vector2(0.17, 0.052), Vector2(0.20, 0.040),
	]
	var rings_tip_fur: Array = [
		Vector2(-0.035, 0.034), Vector2(0.0, 0.046), Vector2(0.05, 0.050),
		Vector2(0.10, 0.048), Vector2(0.14, 0.044),
	]
	var rings_tip_cream: Array = [
		Vector2(0.125, 0.046), Vector2(0.16, 0.042), Vector2(0.19, 0.032),
		Vector2(0.22, 0.020), Vector2(0.245, 0.010), Vector2(0.262, 0.003),
	]
	var seg0_mesh := _tail_segment_mesh(rings_seg0, 0.0, 0.0, 12, 0.074, 0.016, 3100)
	var seg1_mesh := _tail_segment_mesh(rings_seg1, 0.0, 0.0, 13, 0.078, 0.016, 4700)
	var tip_fur_mesh := _tail_segment_mesh(rings_tip_fur, 0.0, 0.0, 6, 0.058, 0.014, 6200)
	var tip_cream_mesh := _tail_segment_mesh(rings_tip_cream, 0.0, 0.012, 14, 0.068, 0.014, 7900)

	var pivot_z := [0.18, 0.18]
	for i in TAIL_COUNT:
		var centered := float(i - (TAIL_COUNT - 1) * 0.5)
		var outer := absf(centered) / 4.0
		var base_yaw := centered * 0.315
		# Alternate tails between an upper and a lower layer so the fan reads
		# as nine distinct brushes instead of one flat wall of fur. Outer tails
		# shrink slightly so the middle plumes rise tallest.
		var layer := 1.0 if i % 2 == 0 else -1.0
		var chain := Node3D.new()
		chain.name = "TailChain%d" % i
		chain.position = Vector3(centered * 0.022, -0.012 - outer * 0.014, 0.026 - outer * 0.022)
		chain.rotation = Vector3(0.0, base_yaw, 0.0)
		chain.scale = Vector3.ONE * (0.96 - 0.12 * outer)
		_tail_root.add_child(chain)

		var lift0 := -(0.46 + 0.24 * (1.0 - outer)) - 0.08 * layer
		var lift1 := -(0.20 + 0.05 * (1.0 - outer)) - 0.03 * layer
		var lift2 := -(0.28 + 0.06 * (1.0 - outer)) - 0.02 * layer
		var pivots: Array[Node3D] = []
		var parent: Node3D = chain
		for j in TAIL_SEGMENTS:
			var pivot := Node3D.new()
			pivot.name = "Tail%d_Seg%d" % [i, j]
			if j > 0:
				pivot.position = Vector3(0.0, 0.0, float(pivot_z[j - 1]))
			parent.add_child(pivot)
			pivots.append(pivot)
			if j == 0:
				_tail_mesh_node(pivot, seg0_mesh, _tail_fur_mat, 100 + i * 10 + j)
			elif j == 1:
				_tail_mesh_node(pivot, seg1_mesh, _tail_fur_mat, 100 + i * 10 + j)
			else:
				_tail_mesh_node(pivot, tip_fur_mesh, _tail_fur_mat, 100 + i * 10 + j)
				_tail_mesh_node(pivot, tip_cream_mesh, _tail_tip_mat, 500 + i)
			parent = pivot
		_tail_chains.append({
			"node": chain,
			"pivots": pivots,
			"yaw": base_yaw,
			"outer": outer,
			"lifts": [lift0, lift1, lift2],
			"phase": float(i) * 0.61,
			"side": signf(centered),
		})

func _tail_mesh_node(parent: Node3D, mesh: ArrayMesh, material: Material, seed_value: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.rotation = Vector3(0.0, 0.0, seed_value * 0.0137)
	parent.add_child(node)
	return node

## Builds one smooth tapered tail segment along local +Z, closed at both ends
## and studded with small fur tufts so the silhouette reads as a furry brush
## instead of a stack of beads. Deterministic: the same seed gives the same
## tufts every load.
func _tail_segment_mesh(rings: Array, start_extra: float, end_extra: float, tuft_count: int, tuft_len: float, tuft_rad: float, seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radial := 10
	var vcount := 0
	var ring_indices: Array = []
	for ring in rings:
		var z := (ring as Vector2).x
		var radius := (ring as Vector2).y
		var idxs: Array = []
		for s in radial:
			var angle := TAU * float(s) / float(radial)
			st.add_vertex(Vector3(cos(angle) * radius, sin(angle) * radius, z))
			idxs.append(vcount)
			vcount += 1
		ring_indices.append(idxs)
	for r in range(rings.size() - 1):
		var a: Array = ring_indices[r]
		var b: Array = ring_indices[r + 1]
		for s in radial:
			var s2 := (s + 1) % radial
			st.add_index(a[s]); st.add_index(b[s]); st.add_index(a[s2])
			st.add_index(a[s2]); st.add_index(b[s]); st.add_index(b[s2])

	# End caps: flat at the root, softly pointed at the tip.
	var first: Vector2 = rings[0]
	var last: Vector2 = rings[rings.size() - 1]
	var start_center := vcount
	st.add_vertex(Vector3(0.0, 0.0, first.x - start_extra))
	vcount += 1
	var end_center := vcount
	st.add_vertex(Vector3(0.0, 0.0, last.x + end_extra))
	vcount += 1
	var first_ring: Array = ring_indices[0]
	var last_ring: Array = ring_indices[rings.size() - 1]
	for s in radial:
		var s2 := (s + 1) % radial
		st.add_index(start_center); st.add_index(first_ring[s]); st.add_index(first_ring[s2])
		st.add_index(last_ring[s]); st.add_index(end_center); st.add_index(last_ring[s2])

	# Fur tufts: narrow cones rooted just inside the tube, leaning out and
	# toward the tip so they feather the silhouette.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var z_min: float = first.x + 0.035
	var z_max: float = last.x - 0.020
	if z_max <= z_min:
		z_min = first.x
		z_max = maxf(last.x - 0.010, z_min + 0.01)
	for t in tuft_count:
		var z := rng.randf_range(z_min, z_max)
		var angle := rng.randf_range(0.0, TAU)
		var radius := _tail_radius_at(rings, z)
		var radial_dir := Vector3(cos(angle), sin(angle), 0.0)
		var base_center := radial_dir * (radius * 0.70) + Vector3(0.0, 0.0, z)
		var dir := (radial_dir * rng.randf_range(0.62, 0.92) + Vector3(0.0, 0.0, rng.randf_range(0.85, 1.75))).normalized()
		var length := tuft_len * rng.randf_range(0.62, 1.18)
		var tuft_r := tuft_rad * rng.randf_range(0.72, 1.18)
		var side := dir.cross(Vector3(0.0, 0.0, 1.0))
		if side.length() < 0.01:
			side = dir.cross(Vector3(1.0, 0.0, 0.0))
		side = side.normalized()
		var up := dir.cross(side).normalized()
		var tuft_ring: Array = []
		var sides := 5
		for s in sides:
			var a2 := TAU * float(s) / float(sides)
			st.add_vertex(base_center + (side * cos(a2) + up * sin(a2)) * tuft_r)
			tuft_ring.append(vcount)
			vcount += 1
		var tuft_tip := vcount
		st.add_vertex(base_center + dir * length)
		vcount += 1
		for s in sides:
			var s2 := (s + 1) % sides
			st.add_index(tuft_ring[s]); st.add_index(tuft_tip); st.add_index(tuft_ring[s2])

	st.generate_normals()
	return st.commit()

func _tail_radius_at(rings: Array, z: float) -> float:
	for k in range(rings.size() - 1):
		var a: Vector2 = rings[k]
		var b: Vector2 = rings[k + 1]
		if z <= b.x:
			var t := clampf((z - a.x) / maxf(b.x - a.x, 0.0001), 0.0, 1.0)
			return lerpf(a.y, b.y, t)
	return (rings[rings.size() - 1] as Vector2).y

## A quick, irregular blink. The eyeballs squash on Y through a half-sine so
## they close and open smoothly, then snap back to their authored scale.
func _animate_blink(delta: float) -> void:
	if _eye_parts.is_empty():
		return
	if _blink_timer <= 0.0:
		_blink_cooldown -= delta
		if _blink_cooldown <= 0.0:
			_blink_timer = BLINK_DURATION
			_blink_cooldown = randf_range(2.0, 5.4)
		return
	_blink_timer = maxf(0.0, _blink_timer - delta)
	var closure := sin(PI * clampf(1.0 - _blink_timer / BLINK_DURATION, 0.0, 1.0))
	for part in _eye_parts:
		var node := part["node"] as MeshInstance3D
		var base: Vector3 = part["base"]
		node.scale = Vector3(base.x, base.y * (1.0 - 0.9 * closure), base.z)
	if _blink_timer <= 0.0:
		for part in _eye_parts:
			(part["node"] as MeshInstance3D).scale = part["base"]

func _process(delta: float) -> void:
	_animate_blink(delta)
	var kitsune_active := _tail_root != null and _tail_root.visible
	if not kitsune_active:
		return
	var speed := 0.0
	var parent := get_parent()
	if parent != null:
		var velocity = parent.get("velocity")
		if velocity is Vector3:
			speed = Vector2(velocity.x, velocity.z).length()
	_animate_ears(delta, speed)
	_tail_time += delta
	_tail_flare = lerpf(_tail_flare, _tail_flare_target, 1.0 - exp(-8.0 * delta))
	if _tail_fur_mat != null:
		_tail_fur_mat.set_shader_parameter("emission_energy", 0.55 * _tail_flare)
	if _tail_tip_mat != null:
		_tail_tip_mat.set_shader_parameter("emission_energy", 2.1 * _tail_flare)
	_tail_root.scale = Vector3.ONE * (1.0 + 0.09 * _tail_flare)
	var energy := 1.0 + minf(speed * 0.14, 0.9) + 0.6 * _tail_flare
	var streaming := clampf(speed * 0.08, 0.0, 1.0)
	# Nine tails ripple as one fan: each has its own phase offset so the plume
	# breathes in staggered waves instead of pulsing in lockstep. At speed the
	# fan trails lower and streams behind the runner, and the requiem flare
	# spreads and lifts all nine brushes.
	for i in _tail_chains.size():
		var entry: Dictionary = _tail_chains[i]
		var chain := entry["node"] as Node3D
		var pivots: Array = entry["pivots"]
		var outer := float(entry["outer"])
		var base_yaw := float(entry["yaw"])
		var lifts: Array = entry["lifts"]
		var tail_phase := float(entry["phase"])
		chain.rotation = Vector3(0.0, base_yaw * (1.0 + 0.34 * _tail_flare), 0.0)
		for j in pivots.size():
			var pivot := pivots[j] as Node3D
			var phase := _tail_time * (1.42 + 0.16 * float(j)) - tail_phase - 0.44 * float(j)
			var lift := float(lifts[j])
			if j == 0:
				lift += 0.34 * streaming - 0.18 * _tail_flare
			else:
				lift += 0.10 * streaming - 0.04 * _tail_flare
			var sway_scale := 0.72 + 0.34 * outer
			var sway_x := sin(phase * 1.08) * (0.062 + 0.052 * streaming) * energy * sway_scale
			var sway_z := cos(phase * 0.92 + 0.55) * (0.075 + 0.036 * streaming) * energy * sway_scale
			pivot.rotation.x = lift + sway_x
			pivot.rotation.y = sin(phase * 0.78 + 0.9) * 0.065 * energy * sway_scale
			pivot.rotation.z = sway_z

## Ears perk toward the direction of travel when the fox spirit moves, and every
## few seconds one of them flicks on its own so the silhouette never freezes.
func _animate_ears(delta: float, speed: float) -> void:
	if _ear_nodes.is_empty():
		return
	_ear_time += delta
	_ear_twitch_cooldown -= delta
	if _ear_twitch_cooldown <= 0.0:
		_ear_twitch = 1.0
		_ear_twitch_cooldown = randf_range(1.6, 4.2)
	_ear_twitch = maxf(0.0, _ear_twitch - delta * 4.5)
	var alert := clampf(speed * 0.10, 0.0, 1.0)
	var twitch := _ear_twitch * _ear_twitch * sin(_ear_twitch * TAU * 2.0)
	for entry in _ear_nodes:
		var pivot := entry["pivot"] as Node3D
		if pivot == null:
			continue
		var side := float(entry["side"])
		var base: Vector3 = entry["base"]
		pivot.rotation.x = base.x - 0.16 * alert + 0.09 * twitch
		pivot.rotation.z = base.z + side * (sin(_ear_time * 1.4) * 0.030 + 0.10 * alert + 0.12 * twitch)
