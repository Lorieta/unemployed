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
		"tunic": Color(0.17, 0.30, 0.17, 1.0),
		"tunic_light": Color(0.26, 0.40, 0.23, 1.0),
		"tunic_dark": Color(0.095, 0.18, 0.10, 1.0),
		"cape": Color(0.25, 0.37, 0.20, 1.0),
		"cape_dark": Color(0.14, 0.23, 0.12, 1.0),
		"pants": Color(0.24, 0.21, 0.16, 1.0),
		"leather": Color(0.46, 0.30, 0.16, 1.0),
		"leather_dark": Color(0.24, 0.15, 0.08, 1.0),
		"boot": Color(0.22, 0.15, 0.09, 1.0),
		"steel": Color(0.60, 0.63, 0.59, 1.0),
		"brass": Color(0.80, 0.63, 0.30, 1.0),
		"hair": Color(0.40, 0.23, 0.10, 1.0),
		"hair_light": Color(0.54, 0.34, 0.15, 1.0),
		"cream": Color(0.91, 0.87, 0.74, 1.0),
		"accent": Color(0.80, 0.66, 0.34, 1.0),
		"cloth": Color(0.24, 0.37, 0.21, 1.0),
		"fur": Color(0.66, 0.54, 0.35, 1.0),
	},
	"staff": {
		# Mage (Mage.png): warm peach skin, dark wine-brown hair, deep charcoal-violet
		# robes with maroon lining, muted plum cloth, and a glowing lavender orb.
		"tunic": Color(0.20, 0.17, 0.22, 1.0),
		"tunic_light": Color(0.30, 0.25, 0.31, 1.0),
		"tunic_dark": Color(0.11, 0.09, 0.13, 1.0),
		"cape": Color(0.24, 0.18, 0.24, 1.0),
		"cape_dark": Color(0.14, 0.10, 0.15, 1.0),
		"pants": Color(0.13, 0.10, 0.14, 1.0),
		"leather": Color(0.30, 0.20, 0.24, 1.0),
		"leather_dark": Color(0.18, 0.12, 0.16, 1.0),
		"boot": Color(0.16, 0.12, 0.15, 1.0),
		"steel": Color(0.72, 0.68, 0.74, 1.0),
		"brass": Color(0.86, 0.68, 0.44, 1.0),
		"hair": Color(0.24, 0.15, 0.17, 1.0),
		"hair_light": Color(0.40, 0.25, 0.29, 1.0),
		"cream": Color(0.90, 0.82, 0.78, 1.0),
		"accent": Color(0.74, 0.56, 0.86, 1.0),
		"cloth": Color(0.27, 0.20, 0.28, 1.0),
		"fur": Color(0.62, 0.42, 0.46, 1.0),
	},
	"dagger": {
		# Assassin: charcoal-plum hooded coat, warm saddle leather, crimson
		# lining and polished steel - dark enough to read as stealth, bright
		# enough that every panel stays legible against the world.
		"tunic": Color(0.19, 0.17, 0.20, 1.0),
		"tunic_light": Color(0.29, 0.26, 0.31, 1.0),
		"tunic_dark": Color(0.12, 0.11, 0.14, 1.0),
		"cape": Color(0.48, 0.14, 0.21, 1.0),
		"cape_dark": Color(0.28, 0.08, 0.13, 1.0),
		"pants": Color(0.15, 0.14, 0.17, 1.0),
		"leather": Color(0.38, 0.25, 0.18, 1.0),
		"leather_dark": Color(0.19, 0.13, 0.11, 1.0),
		"boot": Color(0.14, 0.12, 0.12, 1.0),
		"steel": Color(0.70, 0.72, 0.78, 1.0),
		"brass": Color(0.78, 0.60, 0.32, 1.0),
		"hair": Color(0.16, 0.12, 0.10, 1.0),
		"hair_light": Color(0.27, 0.20, 0.15, 1.0),
		"cream": Color(0.86, 0.82, 0.75, 1.0),
		"accent": Color(0.85, 0.30, 0.36, 1.0),
		"cloth": Color(0.22, 0.19, 0.24, 1.0),
		"fur": Color(0.45, 0.38, 0.36, 1.0),
	},
	"kitsune": {
		# Kitsune (Kira) - clean fantasy-chibi palette drawn from kitsune.png:
		# dark chestnut bob, crisp crimson ears and haori, silky ivory kimono,
		# espresso stockings, warm gold trim and cool lavender-blue spirit light.
		"tunic": Color(0.955, 0.915, 0.895, 1.0),
		"tunic_light": Color(0.985, 0.955, 0.935, 1.0),
		"tunic_dark": Color(0.24, 0.165, 0.155, 1.0),
		"cape": Color(0.70, 0.185, 0.225, 1.0),
		"cape_dark": Color(0.40, 0.095, 0.125, 1.0),
		"pants": Color(0.22, 0.15, 0.145, 1.0),
		"leather": Color(0.36, 0.27, 0.24, 1.0),
		"leather_dark": Color(0.19, 0.13, 0.125, 1.0),
		"boot": Color(0.20, 0.135, 0.13, 1.0),
		"steel": Color(0.82, 0.82, 0.90, 1.0),
		"brass": Color(0.92, 0.78, 0.48, 1.0),
		"hair": Color(0.22, 0.14, 0.13, 1.0),
		"hair_light": Color(0.36, 0.24, 0.22, 1.0),
		"cream": Color(0.975, 0.935, 0.895, 1.0),
		"accent": Color(0.745, 0.78, 0.96, 1.0),
		"cloth": Color(0.88, 0.82, 0.81, 1.0),
		"fur": Color(0.82, 0.48, 0.48, 1.0),
		"blush": Color(0.94, 0.60, 0.63, 1.0),
	},
}

const BLINK_DURATION := 0.16

const CAPE_SCALES := {
	"sword": Vector3(1.0, 1.0, 1.0),
	"bow": Vector3(0.92, 0.88, 1.0),
	"staff": Vector3(1.14, 1.22, 1.0),
	"dagger": Vector3(0.84, 0.78, 1.0),
	"kitsune": Vector3(1.06, 1.12, 1.0),
}

## The kitsune keeps the shared chibi fringe as its chestnut bob; every other
## class has its own sculpted hair, hood or helm, so the generic fringe is hidden
## to keep the face and headgear clean.
const SHOW_COMMON_HAIR := "kitsune"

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
var _left_hand: Node3D
var _right_hand: Node3D
var _left_knee: Node3D
var _right_knee: Node3D

## Rest transforms authored in tiny_human.tscn. The Kitsune swaps to chunkier
## chibi proportions on equip and restores these exactly for every other class.
const RIG_REST := {
	"head_pos": Vector3(0.0, 0.49, 0.0),
	"head_scale": Vector3.ONE * 0.86,
	"shoulder_x": 0.19,
	"shoulder_y": 0.395,
	"shoulder_roll": 0.08,
	"elbow_y": -0.28,
	"hand_y": -0.25,
	"hip_x": 0.10,
	"knee_y": -0.40,
	"foot_y": -0.36,
	"torso_pos": Vector3(0.0, 0.25, 0.0),
	"upper_arm_pos": Vector3(0.0, -0.145, 0.0),
	"lower_arm_pos": Vector3(0.0, -0.13, 0.0),
	"upper_leg_pos": Vector3(0.0, -0.20, 0.0),
	"lower_leg_pos": Vector3(0.0, -0.18, 0.0),
}
var _left_foot: Node3D
var _right_foot: Node3D

var _cape_root: Node3D
var _cape_nodes: Array = []
var _hair_main: Array[MeshInstance3D] = []
var _hair_light: Array[MeshInstance3D] = []
var _hair_extras: Array = []
var _face_extras: Array = []
var _common_hair_visible := false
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
var _tail_light: OmniLight3D

## Drives the nine-tail foxfire flare: every skill lights all nine brushes with
## a cool lavender glow, and the Nine-Tail Requiem pushes it to full brilliance.
## Value is 0..1.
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
var _kitsune_face_hide: Array[MeshInstance3D] = []
var _blink_cooldown := 2.4
var _blink_timer := 0.0

var _current_outfit := ""
var _soft_nose: MeshInstance3D
## Cached rounded-box geometry shared by every hero instance in the scene.
static var _rounded_box_cache: Dictionary = {}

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
	_left_hand = _upper.get_node_or_null("LeftShoulder/Elbow/Hand") as Node3D
	_right_hand = _upper.get_node_or_null("RightShoulder/Elbow/Hand") as Node3D
	_left_knee = _body.get_node_or_null("LeftHip/Knee") as Node3D
	_right_knee = _body.get_node_or_null("RightHip/Knee") as Node3D
	_left_foot = _body.get_node_or_null("LeftHip/Knee/Foot") as Node3D
	_right_foot = _body.get_node_or_null("RightHip/Knee/Foot") as Node3D

	_smooth_base_rig()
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
	_refresh_common_hair(str(appearance.get("hair_style", "short")))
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
		if weapon_id == "kitsune":
			mats["blush"] = _material(Color(0.94, 0.60, 0.63), 0.95)
			mats["eye_white"] = _material(Color(0.995, 0.985, 0.975), 0.30)
			mats["pupil"] = _material(Color(0.025, 0.020, 0.035), 0.30)
		_apply_material_polish(mats, weapon_id)
		_mats[weapon_id] = mats
	_mat = _mats["sword"]

## Modern material finishing: a little clearcoat on metal and leather, and a
## soft rim light on skin, hair and cloth. The rim keeps the silhouette legible
## against the new fog, while the clearcoat gives steel and brass a wet sheen
## without a single texture.
func _apply_material_polish(mats: Dictionary, weapon_id: String) -> void:
	var clean_kitsune := weapon_id == "kitsune"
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
		"mouth": {"kind": SurfaceKit.KIND_PLAIN, "rim": 0.0, "detail": 0.0, "bump": 0.0},
		"blush": {"kind": SurfaceKit.KIND_PLAIN, "rim": 0.0, "detail": 0.0, "bump": 0.0},
	}
	# Clean, finished fantasy-chibi material pass for every class: less noisy
	# bump, softer rim light, and readable surfaces that feel hand-crafted.
	for key in ["tunic", "tunic_light", "tunic_dark", "cloth", "cream", "cape", "cape_dark", "pants", "boot", "fur", "leather", "leather_dark"]:
		if not polish.has(key):
			continue
		var base: Dictionary = (polish[key] as Dictionary).duplicate(true)
		base["detail"] = minf(float(base.get("detail", 0.5)), 0.45)
		base["bump"] = minf(float(base.get("bump", 0.2)), 0.12)
		base["rim"] = maxf(float(base.get("rim", 0.2)), 0.18)
		base["rim_tint"] = maxf(float(base.get("rim_tint", 0.5)), 0.55)
		polish[key] = base
	for key in ["hair", "hair_light"]:
		var hair_polish: Dictionary = (polish[key] as Dictionary).duplicate(true)
		hair_polish["detail"] = minf(float(hair_polish.get("detail", 0.5)), 0.45)
		hair_polish["bump"] = minf(float(hair_polish.get("bump", 0.2)), 0.10)
		hair_polish["rim"] = maxf(float(hair_polish.get("rim", 0.2)), 0.22)
		polish[key] = hair_polish
	var skin_polish: Dictionary = (polish["skin"] as Dictionary).duplicate(true)
	skin_polish["detail"] = 0.10
	skin_polish["bump"] = 0.0
	skin_polish["rim"] = 0.20
	skin_polish["rim_color"] = Color(1.0, 0.93, 0.90)
	polish["skin"] = skin_polish
	var eye_white_polish: Dictionary = (polish["eye_white"] as Dictionary).duplicate(true)
	eye_white_polish["roughness"] = 0.18
	polish["eye_white"] = eye_white_polish
	var iris_polish: Dictionary = (polish["iris"] as Dictionary).duplicate(true)
	iris_polish["detail"] = 0.18
	iris_polish["roughness"] = 0.16
	polish["iris"] = iris_polish
	# Kitsune gets the softest, cleanest finish.
	if clean_kitsune:
		for key in ["tunic", "tunic_light", "tunic_dark", "cloth", "cream", "cape", "cape_dark", "pants", "boot", "fur"]:
			var base: Dictionary = (polish[key] as Dictionary).duplicate(true)
			base["detail"] = 0.22
			base["bump"] = 0.04
			base["rim"] = 0.22 if key == "cape" else 0.16
			base["rim_tint"] = 0.55
			base["rim_color"] = Color(1.0, 0.94, 0.93)
			polish[key] = base
		for key in ["hair", "hair_light"]:
			var hair_polish2: Dictionary = (polish[key] as Dictionary).duplicate(true)
			hair_polish2["detail"] = 0.35
			hair_polish2["bump"] = 0.06
			hair_polish2["rim"] = 0.24
			hair_polish2["rim_color"] = Color(0.94, 0.86, 0.96)
			polish[key] = hair_polish2
		var kskin: Dictionary = (polish["skin"] as Dictionary).duplicate(true)
		kskin["detail"] = 0.08
		kskin["bump"] = 0.0
		kskin["rim"] = 0.18
		kskin["rim_color"] = Color(1.0, 0.94, 0.92)
		polish["skin"] = kskin
		var kiris: Dictionary = (polish["iris"] as Dictionary).duplicate(true)
		kiris["detail"] = 0.18
		kiris["emission"] = Color(0.35, 0.38, 0.62)
		kiris["emission_energy"] = 0.22
		polish["iris"] = kiris
	for key in mats:
		var material := mats[key] as ShaderMaterial
		if material == null:
			continue
		var part := str(key)
		# Eyes and mouth are too small for a hull line â€” an outline there would
		# smear the face, so the ink pass stays on garments, skin and hair.
		if not (part in ["eye_white", "iris", "pupil", "mouth", "blush"]):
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
		_outline_material.set_shader_parameter("outline_width", 0.0036)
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

## Every garment piece uses a softly beveled rounded box instead of a raw sharp
## BoxMesh. Analytic normals make trims, lapels, belts, hair locks and boots read
## as sculpted cloth/armour with clean highlights and a continuous ink outline.
## Meshes are cached by quantized size so repeated pieces share one geometry.
func _rounded_box_mesh(size: Vector3) -> ArrayMesh:
	var s := Vector3(maxf(size.x, 0.002), maxf(size.y, 0.002), maxf(size.z, 0.002))
	var key := Vector3i(int(round(s.x * 2000.0)), int(round(s.y * 2000.0)), int(round(s.z * 2000.0)))
	if _rounded_box_cache.has(key):
		return _rounded_box_cache[key]
	var half := s * 0.5
	var r := minf(minf(half.x, half.y), half.z) * 0.34
	var inner := half - Vector3.ONE * r
	# Two segments per quarter-round bevel: smooth under interpolated normals.
	var axes: Array[PackedFloat32Array] = []
	for a in 3:
		var h := half[a]
		var inn := inner[a]
		var rr := r
		var vals := PackedFloat32Array()
		for k in 3:
			var ang := float(k) * (PI * 0.25)
			vals.append(-inn - rr * cos(ang))
		for k in 3:
			var ang := float(k) * (PI * 0.25)
			vals.append(inn + rr * sin(ang))
		axes.append(vals)
	# (fixed axis, sign, u axis, v axis) ordered so cross(u, v) points outward.
	var faces := [
		[0, 1.0, 1, 2], [0, -1.0, 2, 1],
		[1, 1.0, 2, 0], [1, -1.0, 0, 2],
		[2, 1.0, 0, 1], [2, -1.0, 1, 0],
	]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()
	for face in faces:
		var d: int = int(face[0])
		var sgn: float = float(face[1])
		var ua: int = int(face[2])
		var va: int = int(face[3])
		var uvals: PackedFloat32Array = axes[ua]
		var vvals: PackedFloat32Array = axes[va]
		var nu := uvals.size()
		var nv := vvals.size()
		var base := verts.size()
		for j in nv:
			for i in nu:
				var p := Vector3.ZERO
				p[d] = sgn * half[d]
				p[ua] = uvals[i]
				p[va] = vvals[j]
				var q := Vector3(
					clampf(p.x, -inner.x, inner.x),
					clampf(p.y, -inner.y, inner.y),
					clampf(p.z, -inner.z, inner.z)
				)
				var n := (p - q).normalized()
				verts.append(q + n * r)
				norms.append(n)
				uvs.append(Vector2(uvals[i] / s[ua] + 0.5, vvals[j] / s[va] + 0.5))
		for j in nv - 1:
			for i in nu - 1:
				var a := base + j * nu + i
				var b := a + 1
				var c := a + nu
				var e := c + 1
				inds.append(a)
				inds.append(e)
				inds.append(b)
				inds.append(a)
				inds.append(c)
				inds.append(e)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_rounded_box_cache[key] = mesh
	return mesh

func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _rounded_box_mesh(size)
	node.material_override = material
	node.position = position
	node.rotation = rotation
	parent.add_child(node)
	return node

func _sphere(parent: Node3D, radius: float, position: Vector3, material: Material, scale := Vector3.ONE, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 18
	mesh.rings = 10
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
	mesh.radial_segments = 18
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
	mesh.radial_segments = 16
	mesh.rings = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = position
	node.rotation = rotation
	parent.add_child(node)
	return node

## A slim circular band used for belts, cuffs, collars, hem piping and rims.
func _band(parent: Node3D, radius: float, height: float, position: Vector3, material: Material,
		top_radius := -1.0, rotation := Vector3.ZERO) -> MeshInstance3D:
	return _cylinder(parent, radius, height, position, material, rotation, top_radius)

## A tiny rounded stud or rivet, used to give straps and plates crafted detail.
func _rivet(parent: Node3D, position: Vector3, material: Material, radius := 0.011) -> MeshInstance3D:
	return _sphere(parent, radius, position, material, Vector3(1.0, 0.85, 1.0))

## A flat strap laid across the XY face of the torso (cross-harnesses, sashes,
## bandoliers). The rounded-box ends and consistent depth keep it from reading
## as a pasted-on rectangle.
func _strap(parent: Node3D, from: Vector3, to: Vector3, width: float, depth: float, material: Material) -> MeshInstance3D:
	var delta := to - from
	var angle := atan2(-delta.x, delta.y)
	return _box(parent, Vector3(width, delta.length(), depth), (from + to) * 0.5, material, Vector3(0.0, 0.0, angle))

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
	for node in _kitsune_face_hide:
		node.visible = weapon_id != "kitsune"
	_apply_chibi_rig(true)
	_recolour_base(weapon_id)
	_recolour_cape()
	if _cape_root != null:
		_cape_root.scale = CAPE_SCALES.get(weapon_id, Vector3.ONE)
	if _tail_root != null:
		_tail_root.visible = weapon_id == "kitsune"
	_common_hair_visible = weapon_id == SHOW_COMMON_HAIR
	_refresh_common_hair(str(appearance.get("hair_style", "short")))

## Shared fringe and hair extensions only belong to outfits that do not supply
## their own helm, hood or sculpted hair. The base rig's hair sphere is toggled
## here too so nothing pokes through a hood or steel helm.
func _refresh_common_hair(style := "short") -> void:
	if _head != null:
		_paint(_head, "Hair", _mat.get("hair", _mat.get("skin")), _common_hair_visible)
	for node in _hair_main:
		node.visible = _common_hair_visible
	for node in _hair_light:
		node.visible = _common_hair_visible
	for entry in _hair_extras:
		var node := entry["node"] as Node3D
		if node != null:
			node.visible = _common_hair_visible and str(entry["tag"]) == style

## All heroes use a squat, big-headed chibi silhouette for a cute, readable
## fantasy look. The kitsune gets a slightly larger head.
## Every transform is restored from RIG_REST when disabled, and tiny_human's
## cached leg lengths are refreshed so gait/grounding stay exact.
func _apply_chibi_rig(enabled: bool) -> void:
	if _head == null or _body == null or _upper == null:
		return
	var kitsune := _current_outfit == "kitsune"
	var head_scale := 1.18 if kitsune else 1.14
	_head.position = (RIG_REST["head_pos"] as Vector3) + (Vector3(0.0, -0.07, 0.0) if enabled else Vector3.ZERO)
	_head.scale = Vector3.ONE * (head_scale if enabled else 0.86)
	var sx: float = 0.165 if enabled else float(RIG_REST["shoulder_x"])
	var sy: float = 0.335 if enabled else float(RIG_REST["shoulder_y"])
	var roll: float = 0.12 if enabled else float(RIG_REST["shoulder_roll"])
	if _left_shoulder != null:
		_left_shoulder.position = Vector3(-sx, sy, 0.0)
		_left_shoulder.rotation.z = -roll
	if _right_shoulder != null:
		_right_shoulder.position = Vector3(sx, sy, 0.0)
		_right_shoulder.rotation.z = roll
	var ey: float = -0.20 if enabled else float(RIG_REST["elbow_y"])
	var hy: float = -0.18 if enabled else float(RIG_REST["hand_y"])
	for elbow in [_left_elbow, _right_elbow]:
		if elbow != null:
			elbow.position.y = ey
			var lower := elbow.get_node_or_null("LowerArm") as Node3D
			if lower != null:
				lower.position = (RIG_REST["lower_arm_pos"] as Vector3) + (Vector3(0.0, 0.04, 0.0) if enabled else Vector3.ZERO)
				lower.scale = Vector3(1.10, 0.68, 1.10) if enabled else Vector3.ONE
	if _left_hand != null:
		_left_hand.position.y = hy
	if _right_hand != null:
		_right_hand.position.y = hy
	var hip_x: float = 0.115 if enabled else float(RIG_REST["hip_x"])
	var knee_y: float = -0.25 if enabled else float(RIG_REST["knee_y"])
	var foot_y: float = -0.21 if enabled else float(RIG_REST["foot_y"])
	for side in ["Left", "Right"]:
		var hip := _body.get_node_or_null("%sHip" % side) as Node3D
		if hip != null:
			hip.position.x = -hip_x if side == "Left" else hip_x
			var upper := hip.get_node_or_null("UpperLeg") as Node3D
			if upper != null:
				upper.position = (RIG_REST["upper_leg_pos"] as Vector3) + (Vector3(0.0, 0.05, 0.0) if enabled else Vector3.ZERO)
				upper.scale = Vector3(1.06, 0.58, 1.06) if enabled else Vector3.ONE
			var knee := hip.get_node_or_null("Knee") as Node3D
			if knee != null:
				knee.position.y = knee_y
				var lower := knee.get_node_or_null("LowerLeg") as Node3D
				if lower != null:
					lower.position = (RIG_REST["lower_leg_pos"] as Vector3) + (Vector3(0.0, 0.03, 0.0) if enabled else Vector3.ZERO)
					lower.scale = Vector3(1.02, 0.58, 1.02) if enabled else Vector3.ONE
				var foot := knee.get_node_or_null("Foot") as Node3D
				if foot != null:
					foot.position.y = foot_y
					var foot_mesh := foot.get_node_or_null("FootMesh") as Node3D
					if foot_mesh != null:
						foot_mesh.scale = Vector3(1.08, 0.92, 0.88) if enabled else Vector3.ONE
	var torso := _upper.get_node_or_null("Torso") as Node3D
	if torso != null:
		torso.position = (RIG_REST["torso_pos"] as Vector3) + (Vector3(0.0, -0.025, 0.0) if enabled else Vector3.ZERO)
		torso.scale = Vector3(1.02, 0.78, 0.96) if enabled else Vector3.ONE
	for side in ["Left", "Right"]:
		var arm := _upper.get_node_or_null("%sShoulder/UpperArm" % side) as Node3D
		if arm != null:
			arm.position = (RIG_REST["upper_arm_pos"] as Vector3) + (Vector3(0.0, 0.045, 0.0) if enabled else Vector3.ZERO)
			arm.scale = Vector3(1.12, 0.70, 1.12) if enabled else Vector3.ONE
	var pelvis := _body.get_node_or_null("Pelvis") as Node3D
	if pelvis != null:
		pelvis.scale = Vector3(1.06, 0.92, 1.04) if enabled else Vector3.ONE
	for part in _eye_parts:
		var node := part["node"] as MeshInstance3D
		if node == null:
			continue
		node.scale = (part["kitsune_base"] as Vector3) if enabled else (part["base"] as Vector3)
		node.position = (part["kitsune_pos"] as Vector3) if enabled else (part["base_pos"] as Vector3)
	var parent := get_parent()
	if parent != null and parent.has_method("refresh_leg_metrics"):
		parent.call("refresh_leg_metrics")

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
		if _soft_nose != null:
			_soft_nose.material_override = mats["skin"]
		_paint(_head, "Hair", mats["hair"])
		# The block eyes in the rig are replaced by the expressive eyes above.
		_paint(_head, "EyeLeft", mats["pupil"], false)
		_paint(_head, "EyeRight", mats["pupil"], false)
	var hand_mat: ShaderMaterial = mats["cream"] if weapon_id == "kitsune" else mats["skin"]
	for side in ["Left", "Right"]:
		_paint(_upper, "%sShoulder/ShoulderJoint" % side, mats["skin"])
		_paint(_upper, "%sShoulder/UpperArm" % side, mats["skin"])
		_paint(_upper, "%sShoulder/Elbow/LowerArm" % side, mats["skin"])
		_paint(_upper, "%sShoulder/Elbow/Hand" % side, hand_mat)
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

## Soften the shared rig's primitive meshes so no sharp box or low-poly ball
## leaks through the outfits. Runs once, before the outfit groups are created.
func _smooth_base_rig() -> void:
	var visual := get_parent().get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	var stack: Array[Node] = [visual]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var mesh := mi.mesh
			if mesh is BoxMesh:
				mi.mesh = _rounded_box_mesh((mesh as BoxMesh).size)
			elif mesh is SphereMesh:
				var sm := mesh as SphereMesh
				sm.radial_segments = 18
				sm.rings = 10
			elif mesh is CapsuleMesh:
				var cm := mesh as CapsuleMesh
				cm.radial_segments = 16
				cm.rings = 6
			elif mesh is CylinderMesh:
				(mesh as CylinderMesh).radial_segments = 18
		for child in node.get_children():
			stack.append(child)

func _build_common_head() -> void:
	if _head == null:
		return
	# Replace the rig's square nose block with a soft chibi button nose.
	var base_nose := _head.get_node_or_null("Nose") as MeshInstance3D
	if base_nose != null:
		base_nose.visible = false
	_soft_nose = _sphere(_head, 0.023, Vector3(0.0, 0.126, -0.190), _mat["skin"], Vector3(0.72, 0.48, 0.56))
	_kitsune_face_hide.append(_soft_nose)
	_sphere(_head, 0.058, Vector3(-0.188, 0.150, 0.010), _mat["skin"], Vector3(0.52, 1.0, 0.78), Vector3(0.0, 0.0, 0.18))
	_sphere(_head, 0.058, Vector3(0.188, 0.150, 0.010), _mat["skin"], Vector3(0.52, 1.0, 0.78), Vector3(0.0, 0.0, -0.18))

	for side in [-1.0, 1.0]:
		var x: float = 0.073 * side
		var eye_white := _sphere(_head, 0.048, Vector3(x, 0.178, -0.177), _mat["eye_white"], Vector3(1.0, 1.18, 0.42))
		var iris := _sphere(_head, 0.026, Vector3(x, 0.176, -0.195), _mat["iris"], Vector3(1.0, 1.12, 0.36))
		var pupil := _sphere(_head, 0.014, Vector3(x, 0.174, -0.204), _mat["pupil"], Vector3(1.0, 1.15, 0.30))
		var glint := _sphere(_head, 0.008, Vector3(x - 0.008, 0.190, -0.211), _mat["eye_white"], Vector3(1.0, 1.0, 0.30))
		var eye_parts: Array[MeshInstance3D] = [eye_white, iris, pupil, glint]
		for part in eye_parts:
			var base_pos: Vector3 = part.position
			_eye_parts.append({
				"node": part,
				"base": part.scale,
				"kitsune_base": part.scale * Vector3(1.26, 1.32, 1.0),
				"base_pos": base_pos,
				"kitsune_pos": base_pos + Vector3(0.0, -0.014, -0.003),
			})
		_hair_box(Vector3(0.068, 0.018, 0.016), Vector3(x, 0.252, -0.178), Vector3(0.0, 0.0, -0.16 * side))
		# Generic blush uses the mouth tint and looks muddy on the pale kitsune
		# face; the kitsune draws its own soft blush and crimson whisker marks.
		_kitsune_face_hide.append(_sphere(_head, 0.024, Vector3(x * 1.55, 0.108, -0.166), _mat["mouth"], Vector3(1.0, 0.55, 0.25)))

	_kitsune_face_hide.append(_box(_head, Vector3(0.044, 0.010, 0.012), Vector3(0.0, 0.074, -0.180), _mat["mouth"]))
	_kitsune_face_hide.append(_box(_head, Vector3(0.030, 0.006, 0.010), Vector3(0.0, 0.061, -0.177), _mat["mouth"]))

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

## Shared tailored hood for the hunter and the assassin, built in head-pivot space.
## The dome sits behind the face plane with shaped cheek flaps, a brow arch and a
## piped rim, so the chibi eyes, nose and mouth stay clear and expressive. The
## assassin adds a contoured lower-face half-mask and a slim domino brow band
## instead of the old flat dark slab across the eyes.
func _build_hood(parent: Node3D, assassin: bool) -> void:
	var trim: String = "leather_dark" if assassin else "leather"
	# Back and crown of the hood: a smooth cowl behind the face plane.
	_sphere(parent, 0.238, Vector3(0.0, 0.205, 0.080), _mat["cloth"], Vector3(1.07, 1.06, 0.90))
	_sphere(parent, 0.214, Vector3(0.0, 0.285, 0.095), _mat["cloth"], Vector3(1.02, 0.72, 0.92))
	# Pointed hood tail sweeping back, with a small dress trim.
	_cylinder(parent, 0.112, 0.230, Vector3(0.0, 0.318, 0.188), _mat["cloth"],
		Vector3(0.62, 0.0, 0.0), 0.012)
	_cylinder(parent, 0.038, 0.048, Vector3(0.0, 0.412, 0.255), _mat[trim],
		Vector3(0.62, 0.0, 0.0), 0.016)
	# Shaped cheek flaps frame the face without crowding the eyes.
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.078, 0.230, 0.135), Vector3(0.174 * side, 0.150, -0.095),
			_mat["cloth"], Vector3(0.0, -0.28 * side, -0.06 * side))
		_box(parent, Vector3(0.020, 0.218, 0.022), Vector3(0.140 * side, 0.150, -0.160),
			_mat[trim], Vector3(0.0, -0.28 * side, 0.0))
		_rivet(parent, Vector3(0.140 * side, 0.252, -0.158), _mat["brass"], 0.009)
	# Curved brow arch and piped face opening, kept above the eye line.
	_box(parent, Vector3(0.214, 0.040, 0.050), Vector3(0.0, 0.272, -0.153),
		_mat["cloth"], Vector3(0.26, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.088, 0.036, 0.052), Vector3(0.130 * side, 0.252, -0.140),
			_mat["cloth"], Vector3(0.20, 0.24 * side, -0.22 * side))
	_box(parent, Vector3(0.256, 0.012, 0.018), Vector3(0.0, 0.248, -0.178),
		_mat[trim], Vector3(0.20, 0.0, 0.0))
	# Cowl mantle around the neck, tying the hood into the shoulder cape.
	_band(parent, 0.205, 0.080, Vector3(0.0, -0.055, 0.045), _mat["cloth"], 0.155)
	_band(parent, 0.212, 0.014, Vector3(0.0, -0.092, 0.045), _mat[trim], 0.204)
	_sphere(parent, 0.020, Vector3(0.0, -0.052, -0.160), _mat["brass"], Vector3(1.0, 1.0, 0.50))
	if assassin:
		# Contoured half-mask over the nose and mouth only: big chibi eyes stay visible.
		_sphere(parent, 0.118, Vector3(0.0, 0.062, -0.150), _mat["cloth"], Vector3(0.98, 0.52, 0.64))
		_box(parent, Vector3(0.022, 0.084, 0.024), Vector3(0.0, 0.070, -0.216),
			_mat["leather_dark"], Vector3(0.10, 0.0, 0.0))
		_box(parent, Vector3(0.196, 0.014, 0.016), Vector3(0.0, 0.124, -0.206), _mat["leather_dark"])
		_box(parent, Vector3(0.128, 0.026, 0.020), Vector3(0.0, 0.012, -0.194), _mat["leather_dark"])
		for side in [-1.0, 1.0]:
			_box(parent, Vector3(0.012, 0.068, 0.014), Vector3(0.072 * side, 0.064, -0.200),
				_mat["cape_dark"], Vector3(0.0, 0.0, 0.30 * side))
			_rivet(parent, Vector3(0.076 * side, 0.104, -0.196), _mat["brass"], 0.008)
		# Slim domino brow band above the eyes and a crimson brow jewel.
		_box(parent, Vector3(0.252, 0.024, 0.032), Vector3(0.0, 0.244, -0.166),
			_mat["cloth"], Vector3(0.10, 0.0, 0.0))
		_box(parent, Vector3(0.254, 0.008, 0.012), Vector3(0.0, 0.258, -0.179), _mat["brass"])
		_sphere(parent, 0.014, Vector3(0.0, 0.242, -0.188), _mat["accent"], Vector3(0.85, 1.20, 0.45))
	else:
		# Ranger hood keeps the whole face open with a soft leather chin strap.
		_box(parent, Vector3(0.200, 0.016, 0.018), Vector3(0.0, 0.020, -0.170), _mat["leather"])
		_sphere(parent, 0.014, Vector3(0.0, 0.020, -0.184), _mat["brass"], Vector3(1.0, 1.0, 0.50))

## Knight: royal-blue tabard, sculpted steel cuirass, layered faulds, open-face
## plumed helm and articulated plate armour. Every plate has a brass rim or
## rivet so the silhouette reads as crafted armour rather than stacked blocks.
func _build_knight() -> void:
	var chest := _group(_upper, "sword")
	var hips := _group(_body, "sword")

	# Neck and gorget: a rounded steel collar with a brass lip.
	_cylinder(chest, 0.066, 0.088, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_band(chest, 0.098, 0.044, Vector3(0.0, 0.448, 0.0), _mat["steel"], 0.078)
	_band(chest, 0.102, 0.012, Vector3(0.0, 0.470, 0.0), _mat["brass"], 0.086)

	# Tapered steel cuirass with a raised breastplate and ribbed waist.
	_sphere(chest, 0.164, Vector3(0.0, 0.280, -0.006), _mat["steel"], Vector3(1.02, 1.28, 0.90))
	_sphere(chest, 0.124, Vector3(0.0, 0.332, -0.072), _mat["steel"], Vector3(1.06, 0.84, 0.62))
	_box(chest, Vector3(0.022, 0.280, 0.022), Vector3(0.0, 0.295, -0.153), _mat["brass"])
	_box(chest, Vector3(0.252, 0.018, 0.024), Vector3(0.0, 0.398, -0.122), _mat["brass"])
	_band(chest, 0.146, 0.026, Vector3(0.0, 0.180, 0.0), _mat["brass"], 0.152)
	for side in [-1.0, 1.0]:
		_strap(chest, Vector3(0.118 * side, 0.392, -0.096), Vector3(0.148 * side, 0.205, -0.100),
			0.016, 0.016, _mat["brass"])
	# Heraldic royal-blue tabard, split into front and back panels with piping.
	_box(chest, Vector3(0.138, 0.420, 0.018), Vector3(0.0, 0.192, -0.158), _mat["tunic"])
	for side in [-1.0, 1.0]:
		_box(chest, Vector3(0.014, 0.420, 0.020), Vector3(0.064 * side, 0.192, -0.162), _mat["brass"])
	_box(chest, Vector3(0.146, 0.022, 0.020), Vector3(0.0, 0.008, -0.158), _mat["brass"])
	_sphere(chest, 0.028, Vector3(0.0, 0.260, -0.174), _mat["brass"], Vector3(0.85, 1.15, 0.40))
	_sphere(chest, 0.014, Vector3(0.0, 0.260, -0.186), _mat["accent"], Vector3(0.85, 1.20, 0.35))
	_box(chest, Vector3(0.150, 0.380, 0.018), Vector3(0.0, 0.190, 0.148), _mat["tunic_dark"])
	_box(chest, Vector3(0.158, 0.020, 0.020), Vector3(0.0, 0.006, 0.148), _mat["brass"])

	# Three overlapping faulds front and back, plus riveted hip tassets.
	for i in 3:
		var step := float(i)
		var width := 0.270 - 0.018 * step
		var y := -0.015 - 0.052 * step
		var z := 0.104 + 0.006 * step
		_box(hips, Vector3(width, 0.060, 0.018), Vector3(0.0, y, -z), _mat["steel"], Vector3(0.18, 0.0, 0.0))
		_box(hips, Vector3(width, 0.060, 0.018), Vector3(0.0, y, z), _mat["steel"], Vector3(-0.18, 0.0, 0.0))
		for side in [-1.0, 1.0]:
			_rivet(hips, Vector3((width * 0.42) * side, y, -(z + 0.012)), _mat["brass"], 0.008)
	_box(hips, Vector3(0.304, 0.048, 0.216), Vector3(0.0, 0.055, 0.0), _mat["leather"])
	_box(hips, Vector3(0.312, 0.010, 0.222), Vector3(0.0, 0.076, 0.0), _mat["brass"])
	_box(hips, Vector3(0.062, 0.062, 0.022), Vector3(0.0, 0.055, -0.116), _mat["brass"])
	_sphere(hips, 0.014, Vector3(0.0, 0.055, -0.130), _mat["accent"], Vector3(1.0, 1.0, 0.45))
	for side in [-1.0, 1.0]:
		_box(hips, Vector3(0.086, 0.118, 0.052), Vector3(0.168 * side, -0.028, -0.062 * side),
			_mat["steel"], Vector3(0.0, 0.26 * side, -0.06 * side))
		_box(hips, Vector3(0.092, 0.014, 0.056), Vector3(0.168 * side, 0.026, -0.062 * side),
			_mat["brass"], Vector3(0.0, 0.26 * side, -0.06 * side))
		_rivet(hips, Vector3(0.168 * side, -0.018, -0.092 * side), _mat["brass"], 0.009)
	# Longsword scabbard at the left hip.
	_box(hips, Vector3(0.044, 0.330, 0.028), Vector3(-0.168, 0.068, 0.152), _mat["leather_dark"], Vector3(0.20, 0.0, 0.34))
	_box(hips, Vector3(0.056, 0.032, 0.038), Vector3(-0.168, 0.220, 0.152), _mat["brass"], Vector3(0.20, 0.0, 0.34))
	_box(hips, Vector3(0.052, 0.022, 0.034), Vector3(-0.168, -0.084, 0.152), _mat["brass"], Vector3(0.20, 0.0, 0.34))

	if _head != null:
		var helm := _group(_head, "sword")
		# Open-face sallet: high steel dome behind the brow, brass circlet,
		# slim nasal bar between the eyes and shaped cheek plates.
		_sphere(helm, 0.208, Vector3(0.0, 0.292, 0.022), _mat["steel"], Vector3(1.04, 0.76, 1.02))
		_band(helm, 0.216, 0.022, Vector3(0.0, 0.290, 0.014), _mat["brass"], 0.208)
		_box(helm, Vector3(0.176, 0.038, 0.042), Vector3(0.0, 0.296, -0.170), _mat["steel"], Vector3(0.24, 0.0, 0.0))
		_box(helm, Vector3(0.180, 0.010, 0.016), Vector3(0.0, 0.276, -0.188), _mat["brass"], Vector3(0.18, 0.0, 0.0))
		_box(helm, Vector3(0.024, 0.106, 0.026), Vector3(0.0, 0.226, -0.196), _mat["steel"], Vector3(0.06, 0.0, 0.0))
		_sphere(helm, 0.018, Vector3(0.0, 0.274, -0.202), _mat["accent"], Vector3(0.85, 0.90, 0.45))
		for side in [-1.0, 1.0]:
			_box(helm, Vector3(0.060, 0.118, 0.052), Vector3(0.172 * side, 0.148, -0.098),
				_mat["steel"], Vector3(0.0, -0.24 * side, -0.06 * side))
			_box(helm, Vector3(0.014, 0.112, 0.016), Vector3(0.145 * side, 0.148, -0.142),
				_mat["brass"], Vector3(0.0, -0.24 * side, 0.0))
			_rivet(helm, Vector3(0.174 * side, 0.266, -0.108), _mat["brass"], 0.009)
		# Swept crimson horsehair crest with a gold crest holder.
		_box(helm, Vector3(0.036, 0.040, 0.220), Vector3(0.0, 0.370, 0.068), _mat["brass"], Vector3(-0.18, 0.0, 0.0))
		_sphere(helm, 0.078, Vector3(0.0, 0.452, 0.055), _mat["cape"], Vector3(0.46, 0.82, 2.15))
		_sphere(helm, 0.056, Vector3(0.0, 0.432, 0.190), _mat["cape_dark"], Vector3(0.44, 0.72, 1.65))
		_box(helm, Vector3(0.032, 0.140, 0.026), Vector3(0.0, 0.372, 0.168), _mat["cape"], Vector3(-0.44, 0.0, 0.0))

	for side in [-1.0, 1.0]:
		var shoulder: Node3D = _left_shoulder if side < 0.0 else _right_shoulder
		if shoulder == null:
			continue
		var arm := _group(shoulder, "sword")
		# Two-tier pauldron with brass edging and a blue cloth sleeve beneath.
		_sphere(arm, 0.090, Vector3(0.0, 0.012, 0.0), _mat["steel"], Vector3(1.18, 0.62, 1.04))
		_sphere(arm, 0.074, Vector3(0.016 * side, -0.048, 0.0), _mat["steel"], Vector3(1.10, 0.44, 1.00))
		_band(arm, 0.090, 0.014, Vector3(0.0, 0.050, 0.0), _mat["brass"], 0.084)
		_rivet(arm, Vector3(0.0, 0.056, -0.028), _mat["brass"], 0.010)
		_cylinder(arm, 0.058, 0.205, Vector3(0.0, -0.130, 0.0), _mat["tunic"], Vector3.ZERO, 0.052)

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "sword")
		_cylinder(arm, 0.054, 0.205, Vector3(0.0, -0.145, 0.0), _mat["steel"], Vector3.ZERO, 0.056)
		_band(arm, 0.062, 0.018, Vector3(0.0, -0.055, 0.0), _mat["brass"])
		_band(arm, 0.060, 0.016, Vector3(0.0, -0.238, 0.0), _mat["brass"], 0.056)
		_box(arm, Vector3(0.042, 0.145, 0.014), Vector3(0.0, -0.145, -0.054), _mat["steel"])
		_rivet(arm, Vector3(0.0, -0.100, -0.062), _mat["brass"], 0.008)

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "sword")
		_sphere(leg, 0.068, Vector3(0.0, -0.004, -0.050), _mat["steel"], Vector3(1.0, 0.86, 0.52))
		_sphere(leg, 0.022, Vector3(0.0, -0.004, -0.088), _mat["brass"], Vector3(1.0, 1.0, 0.45))
		_cylinder(leg, 0.066, 0.290, Vector3(0.0, -0.200, 0.0), _mat["steel"], Vector3.ZERO, 0.058)
		_box(leg, Vector3(0.072, 0.190, 0.018), Vector3(0.0, -0.200, -0.064), _mat["brass"])
		_band(leg, 0.068, 0.016, Vector3(0.0, -0.336, 0.0), _mat["brass"], 0.060)

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "sword")
		_box(boot, Vector3(0.148, 0.020, 0.238), Vector3(0.0, -0.048, -0.038), _mat["leather_dark"])
		_sphere(boot, 0.072, Vector3(0.0, -0.030, -0.118), _mat["steel"], Vector3(1.0, 0.58, 0.92))
		_box(boot, Vector3(0.128, 0.016, 0.030), Vector3(0.0, 0.007, -0.054), _mat["brass"])
		for toe in [-1.0, 0.0, 1.0]:
			_box(boot, Vector3(0.026, 0.014, 0.042), Vector3(0.038 * toe, -0.032, -0.156), _mat["steel"])

## Hunter: tailored forest-green hood with a clear open face, suede jerkin,
## crossed leather harness, quiver of fletched arrows and wrapped ranger boots.
func _build_hunter() -> void:
	var chest := _group(_upper, "bow")
	var hips := _group(_body, "bow")

	# Layered collar, high forest-green tunic and fitted leather jerkin.
	_cylinder(chest, 0.066, 0.085, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_band(chest, 0.102, 0.046, Vector3(0.0, 0.444, 0.0), _mat["cloth"], 0.082)
	_cylinder(chest, 0.150, 0.100, Vector3(0.0, 0.440, 0.0), _mat["tunic_dark"], Vector3.ZERO, 0.094)
	_sphere(chest, 0.162, Vector3(0.0, 0.262, -0.004), _mat["leather_dark"], Vector3(1.0, 1.28, 0.90))
	# Cream under-collar and angled forest lapels framing a leather laced placket.
	for side in [-1.0, 1.0]:
		_box(chest, Vector3(0.052, 0.220, 0.016), Vector3(0.048 * side, 0.358, -0.146),
			_mat["cream"], Vector3(0.0, 0.0, 0.42 * side))
		_box(chest, Vector3(0.062, 0.290, 0.018), Vector3(0.088 * side, 0.305, -0.148),
			_mat["tunic"], Vector3(0.0, 0.0, 0.40 * side))
		_box(chest, Vector3(0.014, 0.286, 0.020), Vector3(0.056 * side, 0.305, -0.156),
			_mat["leather"], Vector3(0.0, 0.0, 0.40 * side))
	_box(chest, Vector3(0.048, 0.310, 0.016), Vector3(0.0, 0.268, -0.158), _mat["leather"])
	for i in 3:
		_box(chest, Vector3(0.046, 0.008, 0.012), Vector3(0.0, 0.328 - 0.062 * float(i), -0.168), _mat["brass"])
	# Crossed archer's baldric with a brass buckle and stitched rivets.
	_strap(chest, Vector3(-0.116, 0.404, -0.156), Vector3(0.132, 0.106, -0.156),
		0.032, 0.016, _mat["leather"])
	_rivet(chest, Vector3(-0.088, 0.370, -0.168), _mat["brass"], 0.009)
	_rivet(chest, Vector3(0.104, 0.142, -0.168), _mat["brass"], 0.009)
	_box(chest, Vector3(0.230, 0.120, 0.018), Vector3(0.0, 0.105, -0.156), _mat["tunic"])
	_box(chest, Vector3(0.238, 0.016, 0.020), Vector3(0.0, 0.048, -0.160), _mat["leather"])
	_box(chest, Vector3(0.066, 0.056, 0.022), Vector3(0.0, 0.252, -0.170), _mat["brass"])
	_sphere(chest, 0.012, Vector3(0.0, 0.252, -0.182), _mat["accent"], Vector3(1.0, 1.0, 0.45))

	if _head != null:
		var hood := _group(_head, "bow")
		_build_hood(hood, false)
		# A small gold leaf brooch pins the hood's right cheek flap.
		_sphere(hood, 0.015, Vector3(-0.156, 0.222, -0.130), _mat["brass"], Vector3(0.85, 1.20, 0.45))

	# Quiver with leather rim, shoulder strap and four feathered arrows.
	_cylinder(hips, 0.062, 0.360, Vector3(0.155, 0.185, 0.165), _mat["leather"], Vector3(0.26, 0.0, 0.30))
	_band(hips, 0.068, 0.032, Vector3(0.142, 0.352, 0.150), _mat["leather_dark"], 0.068, Vector3(0.26, 0.0, 0.30))
	_band(hips, 0.066, 0.014, Vector3(0.168, 0.012, 0.180), _mat["brass"], 0.066, Vector3(0.26, 0.0, 0.30))
	_strap(hips, Vector3(0.128, 0.330, 0.110), Vector3(-0.130, 0.055, 0.140),
		0.028, 0.016, _mat["leather_dark"])
	for i in 4:
		var offset := -0.036 + 0.024 * float(i)
		_cylinder(hips, 0.007, 0.270, Vector3(0.135 + offset, 0.380, 0.200 + offset * 0.6),
			_mat["cream"], Vector3(0.26, 0.0, 0.30))
		_box(hips, Vector3(0.032, 0.050, 0.010), Vector3(0.135 + offset, 0.484, 0.200 + offset * 0.6),
			_mat["accent"], Vector3(0.26, 0.0, 0.30))
		_box(hips, Vector3(0.010, 0.036, 0.008), Vector3(0.135 + offset, 0.440, 0.200 + offset * 0.6),
			_mat["cream"], Vector3(0.26, 0.0, 0.30))

	# Utility belt, field pouch, hip knife and arrow-fletching trim.
	_box(hips, Vector3(0.304, 0.048, 0.216), Vector3(0.0, 0.055, 0.0), _mat["leather"])
	_box(hips, Vector3(0.312, 0.012, 0.222), Vector3(0.0, 0.078, 0.0), _mat["leather_dark"])
	_box(hips, Vector3(0.060, 0.060, 0.022), Vector3(0.0, 0.055, -0.116), _mat["brass"])
	_sphere(hips, 0.012, Vector3(0.0, 0.055, -0.130), _mat["accent"], Vector3(1.0, 1.0, 0.45))
	for side in [-1.0, 1.0]:
		_box(hips, Vector3(0.086, 0.104, 0.060), Vector3(0.164 * side, -0.022, -0.068 * side),
			_mat["leather"], Vector3(0.0, 0.28 * side, 0.0))
		_box(hips, Vector3(0.092, 0.016, 0.064), Vector3(0.164 * side, 0.028, -0.068 * side),
			_mat["leather_dark"], Vector3(0.0, 0.28 * side, 0.0))
		_rivet(hips, Vector3(0.164 * side, 0.028, -0.102 * side), _mat["brass"], 0.008)
	# Sheathed hunting knife on the right hip.
	_box(hips, Vector3(0.038, 0.180, 0.024), Vector3(-0.176, -0.056, 0.100), _mat["leather_dark"], Vector3(0.10, 0.0, 0.25))
	_box(hips, Vector3(0.044, 0.058, 0.028), Vector3(-0.176, 0.046, 0.100), _mat["brass"], Vector3(0.10, 0.0, 0.25))
	_box(hips, Vector3(0.028, 0.036, 0.024), Vector3(-0.176, 0.092, 0.100), _mat["leather"], Vector3(0.10, 0.0, 0.25))

	for side in [-1.0, 1.0]:
		var shoulder: Node3D = _left_shoulder if side < 0.0 else _right_shoulder
		if shoulder == null:
			continue
		var arm := _group(shoulder, "bow")
		_sphere(arm, 0.076, Vector3(0.0, 0.002, 0.0), _mat["tunic_dark"], Vector3(1.06, 0.82, 1.02))
		_cylinder(arm, 0.060, 0.220, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.054)
		_band(arm, 0.068, 0.026, Vector3(0.0, -0.026, 0.0), _mat["leather"], 0.062)
		_box(arm, Vector3(0.026, 0.090, 0.016), Vector3(0.0, -0.076, -0.056), _mat["leather_dark"])

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "bow")
		_cylinder(arm, 0.054, 0.200, Vector3(0.0, -0.145, 0.0), _mat["leather"], Vector3.ZERO, 0.047)
		for i in 3:
			_cylinder(arm, 0.057, 0.012, Vector3(0.0, -0.075 - 0.058 * float(i), 0.0), _mat["leather_dark"])
		_band(arm, 0.058, 0.016, Vector3(0.0, -0.238, 0.0), _mat["leather_dark"])
		_box(arm, Vector3(0.040, 0.150, 0.014), Vector3(0.0, -0.145, -0.052), _mat["leather_dark"])

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "bow")
		_cylinder(leg, 0.063, 0.260, Vector3(0.0, -0.200, 0.0), _mat["leather_dark"], Vector3.ZERO, 0.056)
		_box(leg, Vector3(0.128, 0.032, 0.174), Vector3(0.0, -0.055, 0.0), _mat["leather"])
		_sphere(leg, 0.064, Vector3(0.0, -0.004, -0.052), _mat["leather"], Vector3(1.0, 0.78, 0.52))
		_band(leg, 0.064, 0.014, Vector3(0.0, -0.322, 0.0), _mat["leather"])

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "bow")
		_box(boot, Vector3(0.144, 0.020, 0.236), Vector3(0.0, -0.048, -0.038), _mat["leather_dark"])
		_sphere(boot, 0.070, Vector3(0.0, -0.030, -0.118), _mat["boot"], Vector3(1.0, 0.58, 0.92))
		_box(boot, Vector3(0.148, 0.018, 0.042), Vector3(0.0, 0.007, -0.054), _mat["leather"])
		_box(boot, Vector3(0.026, 0.014, 0.036), Vector3(0.0, 0.007, -0.054), _mat["brass"])

## Wizard: indigo robe, long sleeves, silver beard, and a tall pointed hat.
func _build_wizard() -> void:
	var chest := _group(_upper, "staff")
	var hips := _group(_body, "staff")

	# Mage (Mage.png): chibi dark mage with wine-brown hair, peach skin,
	# charcoal-violet robe with maroon lining, and a glowing lavender orb.
	_cylinder(chest, 0.066, 0.088, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_sphere(chest, 0.168, Vector3(0.0, 0.268, -0.006), _mat["tunic"], Vector3(1.04, 1.12, 0.92))
	# Maroon inner robe/front panels.
	_box(chest, Vector3(0.062, 0.250, 0.020), Vector3(-0.062, 0.340, -0.146), _mat["leather"], Vector3(0.0, 0.0, 0.42))
	_box(chest, Vector3(0.062, 0.250, 0.020), Vector3(0.062, 0.340, -0.146), _mat["leather"], Vector3(0.0, 0.0, -0.42))
	_box(chest, Vector3(0.040, 0.235, 0.018), Vector3(-0.034, 0.338, -0.156), _mat["cream"], Vector3(0.0, 0.0, 0.42))
	_box(chest, Vector3(0.040, 0.235, 0.018), Vector3(0.034, 0.338, -0.156), _mat["cream"], Vector3(0.0, 0.0, -0.42))
	# Robe collar/shoulder wrap.
	_box(chest, Vector3(0.330, 0.070, 0.210), Vector3(0.0, 0.430, 0.010), _mat["tunic_light"])
	_box(chest, Vector3(0.320, 0.018, 0.200), Vector3(0.0, 0.398, 0.012), _mat["leather"])
	# Fine gold piping along the maroon lapels, an ornate clasp and pendant.
	for side in [-1.0, 1.0]:
		_box(chest, Vector3(0.012, 0.244, 0.014), Vector3(0.074 * side, 0.338, -0.162),
			_mat["brass"], Vector3(0.0, 0.0, 0.42 * side))
	_sphere(chest, 0.028, Vector3(0.0, 0.332, -0.168), _mat["brass"], Vector3(1.0, 1.0, 0.45))
	_box(chest, Vector3(0.020, 0.040, 0.012), Vector3(0.0, 0.300, -0.166), _mat["brass"])
	_sphere(chest, 0.014, Vector3(0.0, 0.276, -0.168), _mat["accent"], Vector3(1.0, 1.0, 0.5))

	# Long chibi robe skirt, dark with a maroon hem.
	_cylinder(hips, 0.285, 0.640, Vector3(0.0, -0.275, 0.0), _mat["tunic_dark"], Vector3.ZERO, 0.165)
	_cylinder(hips, 0.292, 0.050, Vector3(0.0, -0.585, 0.0), _mat["leather"], Vector3.ZERO, 0.286)
	_cylinder(hips, 0.294, 0.018, Vector3(0.0, -0.548, 0.0), _mat["brass"], Vector3.ZERO, 0.290)
	_box(hips, Vector3(0.085, 0.560, 0.024), Vector3(0.0, -0.280, -0.228), _mat["leather"], Vector3(0.08, 0.0, 0.0))
	_box(hips, Vector3(0.040, 0.520, 0.018), Vector3(0.0, -0.285, -0.242), _mat["tunic_light"], Vector3(0.08, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_box(hips, Vector3(0.010, 0.550, 0.014), Vector3(0.052 * side, -0.280, -0.240), _mat["brass"], Vector3(0.08, 0.0, 0.0))
	# Belt/sash with a hanging gold-trimmed tab.
	_box(hips, Vector3(0.320, 0.050, 0.225), Vector3(0.0, 0.055, 0.0), _mat["leather_dark"])
	_box(hips, Vector3(0.330, 0.018, 0.232), Vector3(0.0, 0.080, 0.0), _mat["brass"])
	_box(hips, Vector3(0.050, 0.190, 0.016), Vector3(0.094, -0.060, -0.164), _mat["tunic_light"], Vector3(0.06, 0.0, -0.10))
	_box(hips, Vector3(0.054, 0.014, 0.018), Vector3(0.094, -0.152, -0.164), _mat["brass"], Vector3(0.06, 0.0, -0.10))
	_box(hips, Vector3(0.062, 0.066, 0.024), Vector3(0.0, 0.050, -0.124), _mat["brass"])
	_sphere(hips, 0.018, Vector3(0.0, 0.050, -0.140), _mat["accent"], Vector3(1.0, 1.0, 0.5))
	# Small side pouch.
	_box(hips, Vector3(0.078, 0.092, 0.052), Vector3(-0.176, -0.020, -0.056), _mat["leather"], Vector3(0.0, 0.28, 0.0))
	_box(hips, Vector3(0.082, 0.018, 0.056), Vector3(-0.176, 0.028, -0.056), _mat["leather_dark"], Vector3(0.0, 0.28, 0.0))

	if _head != null:
		var hair := _group(_head, "staff")
		# Voluminous dark wine-brown hair (Mage.png silhouette), not a pointy hat.
		_sphere(hair, 0.238, Vector3(0.0, 0.220, 0.040), _mat["hair"], Vector3(1.02, 0.96, 0.96))
		_sphere(hair, 0.190, Vector3(0.0, 0.315, 0.020), _mat["hair"], Vector3(1.02, 0.72, 0.92))
		# Soft bangs framing the face.
		for side in [-1.0, 1.0]:
			_box(hair, Vector3(0.085, 0.150, 0.030), Vector3(0.095 * side, 0.265, -0.150), _mat["hair"], Vector3(0.10, 0.0, -0.16 * side))
			_box(hair, Vector3(0.060, 0.190, 0.030), Vector3(0.150 * side, 0.220, -0.095), _mat["hair"], Vector3(0.10, 0.35 * side, -0.10 * side))
			_box(hair, Vector3(0.058, 0.220, 0.040), Vector3(0.198 * side, 0.170, 0.010), _mat["hair_light"], Vector3(0.06, 0.0, -0.08 * side))
			_box(hair, Vector3(0.048, 0.180, 0.034), Vector3(-0.165 * side, 0.120, 0.120), _mat["hair"], Vector3(0.24, 0.0, 0.10 * side))
		_box(hair, Vector3(0.160, 0.060, 0.035), Vector3(0.0, 0.338, -0.108), _mat["hair_light"], Vector3(0.18, 0.0, 0.0))
		# Back hair mass.
		_sphere(hair, 0.170, Vector3(0.0, 0.160, 0.175), _mat["hair"], Vector3(1.10, 1.10, 0.78))
		_box(hair, Vector3(0.180, 0.260, 0.050), Vector3(0.0, 0.060, 0.210), _mat["hair"], Vector3(0.18, 0.0, 0.0))
		# Small robe hood resting behind the head (matches layered dark mage look).
		_sphere(hair, 0.210, Vector3(0.0, 0.170, 0.120), _mat["cape_dark"], Vector3(1.10, 1.00, 0.72))
		_box(hair, Vector3(0.210, 0.150, 0.030), Vector3(0.0, 0.120, 0.235), _mat["cape"], Vector3(0.28, 0.0, 0.0))

	for side in [-1.0, 1.0]:
		var shoulder: Node3D = _left_shoulder if side < 0.0 else _right_shoulder
		if shoulder == null:
			continue
		var arm := _group(shoulder, "staff")
		_sphere(arm, 0.078, Vector3(0.0, 0.002, 0.0), _mat["tunic_light"], Vector3(1.06, 0.86, 1.02))
		_cylinder(arm, 0.062, 0.190, Vector3(0.0, -0.110, 0.0), _mat["tunic"], Vector3.ZERO, 0.058)
		# Maroon shoulder drape.
		_box(arm, Vector3(0.090, 0.060, 0.110), Vector3(0.018 * side, -0.010, 0.010), _mat["leather"], Vector3(0.0, 0.0, 0.12 * side))

	for side in [-1.0, 1.0]:
		var elbow: Node3D = _left_elbow if side < 0.0 else _right_elbow
		if elbow == null:
			continue
		var arm := _group(elbow, "staff")
		_cylinder(arm, 0.084, 0.220, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.052)
		_cylinder(arm, 0.090, 0.030, Vector3(0.0, -0.235, 0.0), _mat["leather"], Vector3.ZERO, 0.082)
		_band(arm, 0.092, 0.010, Vector3(0.0, -0.215, 0.0), _mat["brass"], 0.088)
		_box(arm, Vector3(0.055, 0.150, 0.016), Vector3(0.0, -0.150, -0.084), _mat["cape"], Vector3(0.0, 0.0, 0.05 * side))
		_box(arm, Vector3(0.018, 0.120, 0.012), Vector3(0.028 * side, -0.150, -0.078), _mat["brass"])

	# Floating purple orb in the left hand (signature Mage.png prop).
	if _left_hand != null:
		var orb := _group(_left_hand, "staff")
		var orb_mat := _material(Color(0.72, 0.54, 0.90, 1.0), 0.22, 0.0)
		SurfaceKit.retune(orb_mat, {
			"kind": SurfaceKit.KIND_CRYSTAL, "rim": 0.55, "rim_tint": 0.8,
			"rim_color": Color(0.90, 0.78, 1.0), "detail": 0.18, "bump": 0.02,
			"emission": Color(0.62, 0.42, 0.95), "emission_energy": 1.35,
		})
		var orb_node := _sphere(orb, 0.095, Vector3(0.0, -0.040, -0.030), orb_mat, Vector3.ONE)
		orb_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var orb_core := _material(Color(0.88, 0.76, 1.0, 1.0), 0.18, 0.0)
		SurfaceKit.retune(orb_core, {
			"kind": SurfaceKit.KIND_CRYSTAL, "rim": 0.25, "detail": 0.05, "bump": 0.0,
			"emission": Color(0.82, 0.68, 1.0), "emission_energy": 1.8,
		})
		var core_node := _sphere(orb, 0.052, Vector3(0.012, -0.028, -0.052), orb_core, Vector3.ONE)
		core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# A slim orbital brass ring gives the floating orb a crafted focus frame.
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.100
		ring_mesh.outer_radius = 0.110
		ring_mesh.rings = 20
		ring_mesh.ring_segments = 8
		var ring_node := MeshInstance3D.new()
		ring_node.name = "MageOrbRing"
		ring_node.mesh = ring_mesh
		ring_node.material_override = _mat["brass"]
		ring_node.position = Vector3(0.0, -0.040, -0.030)
		ring_node.rotation = Vector3(0.42, 0.25, 0.20)
		ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.add_child(ring_node)
		var orb_light := OmniLight3D.new()
		orb_light.name = "MageOrbLight"
		orb_light.position = Vector3(0.0, -0.040, -0.030)
		orb_light.light_color = Color(0.72, 0.52, 0.96)
		orb_light.light_energy = 0.35
		orb_light.omni_range = 1.2
		orb_light.shadow_enabled = false
		orb.add_child(orb_light)

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "staff")
		_cylinder(leg, 0.062, 0.240, Vector3(0.0, -0.200, 0.0), _mat["boot"], Vector3.ZERO, 0.056)
		_box(leg, Vector3(0.030, 0.055, 0.028), Vector3(0.0, -0.045, -0.056), _mat["brass"])

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "staff")
		_box(boot, Vector3(0.132, 0.020, 0.224), Vector3(0.0, -0.046, -0.036), _mat["leather_dark"])
		_sphere(boot, 0.066, Vector3(0.0, -0.028, -0.110), _mat["boot"], Vector3(1.0, 0.58, 0.92))
		_box(boot, Vector3(0.120, 0.014, 0.030), Vector3(0.0, 0.006, -0.052), _mat["brass"])

## Assassin: charcoal-plum hood with a contoured lower-face half-mask, crimson
## lined coat, crossed buckled harness, twin dagger sheaths and wrapped bracers.
func _build_rogue() -> void:
	var chest := _group(_upper, "dagger")
	var hips := _group(_body, "dagger")

	# High collar, narrow tailored coat and crimson lining at the lapels.
	_cylinder(chest, 0.066, 0.088, Vector3(0.0, 0.470, 0.0), _mat["cloth"])
	_band(chest, 0.108, 0.046, Vector3(0.0, 0.444, 0.0), _mat["cloth"], 0.088)
	_sphere(chest, 0.146, Vector3(0.0, 0.445, 0.0), _mat["cloth"], Vector3(1.06, 0.50, 1.00))
	_sphere(chest, 0.160, Vector3(0.0, 0.262, -0.004), _mat["tunic_dark"], Vector3(1.02, 1.30, 0.90))
	for side in [-1.0, 1.0]:
		_box(chest, Vector3(0.056, 0.280, 0.016), Vector3(0.060 * side, 0.352, -0.146),
			_mat["cape"], Vector3(0.0, 0.0, 0.42 * side))
		_box(chest, Vector3(0.052, 0.290, 0.018), Vector3(0.094 * side, 0.305, -0.148),
			_mat["tunic"], Vector3(0.0, 0.0, 0.40 * side))
		_box(chest, Vector3(0.012, 0.280, 0.018), Vector3(0.064 * side, 0.305, -0.160),
			_mat["leather"], Vector3(0.0, 0.0, 0.40 * side))
	_box(chest, Vector3(0.044, 0.270, 0.014), Vector3(0.0, 0.270, -0.158), _mat["tunic_light"])
	# Crossed leather harness with polished steel buckles and rivets.
	_strap(chest, Vector3(-0.118, 0.404, -0.158), Vector3(0.130, 0.110, -0.158),
		0.032, 0.016, _mat["leather"])
	_strap(chest, Vector3(0.118, 0.404, -0.158), Vector3(-0.130, 0.110, -0.158),
		0.030, 0.014, _mat["leather_dark"])
	_box(chest, Vector3(0.056, 0.066, 0.022), Vector3(0.0, 0.250, -0.172), _mat["steel"])
	_box(chest, Vector3(0.030, 0.038, 0.010), Vector3(0.0, 0.250, -0.184), _mat["cloth"])
	for side in [-1.0, 1.0]:
		_rivet(chest, Vector3(0.100 * side, 0.354, -0.170), _mat["brass"], 0.008)
		_rivet(chest, Vector3(0.110 * side, 0.154, -0.170), _mat["brass"], 0.008)
	# Split coat tails and a crimson sash peeking from the waist.
	_box(chest, Vector3(0.220, 0.120, 0.016), Vector3(0.0, 0.110, -0.156), _mat["tunic_dark"])
	_box(chest, Vector3(0.226, 0.014, 0.018), Vector3(0.0, 0.052, -0.160), _mat["cape"])
	_box(chest, Vector3(0.150, 0.370, 0.018), Vector3(0.0, 0.190, 0.148), _mat["tunic_dark"])

	if _head != null:
		var hood := _group(_head, "dagger")
		_build_hood(hood, true)

	# Narrow belt, quick-release buckle and twin crossed dagger sheaths.
	_box(hips, Vector3(0.304, 0.048, 0.216), Vector3(0.0, 0.055, 0.0), _mat["leather_dark"])
	_box(hips, Vector3(0.312, 0.010, 0.222), Vector3(0.0, 0.078, 0.0), _mat["leather"])
	_box(hips, Vector3(0.062, 0.062, 0.022), Vector3(0.0, 0.055, -0.116), _mat["steel"])
	_box(hips, Vector3(0.030, 0.030, 0.010), Vector3(0.0, 0.055, -0.128), _mat["accent"])
	for side in [-1.0, 1.0]:
		_box(hips, Vector3(0.082, 0.104, 0.056), Vector3(0.166 * side, -0.024, -0.068),
			_mat["leather"], Vector3(0.0, 0.28 * side, 0.0))
		_box(hips, Vector3(0.088, 0.014, 0.060), Vector3(0.166 * side, 0.026, -0.068),
			_mat["leather_dark"], Vector3(0.0, 0.28 * side, 0.0))
		_rivet(hips, Vector3(0.166 * side, -0.010, -0.098), _mat["brass"], 0.008)
		# Angled back-hip dagger sheath with a steel chape and brass pommel.
		var tilt: float = 0.22 * side
		_box(hips, Vector3(0.040, 0.184, 0.026), Vector3(0.180 * side, -0.032, 0.104),
			_mat["leather_dark"], Vector3(0.15, 0.0, -tilt))
		_box(hips, Vector3(0.046, 0.044, 0.030), Vector3(0.180 * side, 0.056, 0.104),
			_mat["brass"], Vector3(0.15, 0.0, -tilt))
		_box(hips, Vector3(0.036, 0.036, 0.022), Vector3(0.180 * side, -0.140, 0.104),
			_mat["steel"], Vector3(0.15, 0.0, -tilt))
	# Crimson sash tail at the left hip.
	_box(hips, Vector3(0.040, 0.210, 0.016), Vector3(-0.132, -0.120, -0.100), _mat["cape"], Vector3(0.10, 0.0, 0.16))
	_box(hips, Vector3(0.044, 0.014, 0.018), Vector3(-0.140, -0.220, -0.100), _mat["brass"], Vector3(0.10, 0.0, 0.16))

	for side in [-1.0, 1.0]:
		var shoulder: Node3D = _left_shoulder if side < 0.0 else _right_shoulder
		if shoulder == null:
			continue
		var arm := _group(shoulder, "dagger")
		_sphere(arm, 0.076, Vector3(0.0, 0.004, 0.0), _mat["tunic_dark"], Vector3(1.08, 0.76, 1.00))
		_cylinder(arm, 0.058, 0.220, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.052)
		_band(arm, 0.070, 0.022, Vector3(0.0, -0.024, 0.0), _mat["leather"], 0.064)
		_box(arm, Vector3(0.100, 0.018, 0.100), Vector3(0.0, 0.050, 0.0), _mat["leather_dark"], Vector3(0.0, 0.0, 0.10 * side))
		_rivet(arm, Vector3(0.0, 0.060, -0.042), _mat["steel"], 0.009)

	for elbow in [_left_elbow, _right_elbow]:
		if elbow == null:
			continue
		var arm := _group(elbow, "dagger")
		_cylinder(arm, 0.052, 0.200, Vector3(0.0, -0.145, 0.0), _mat["cloth"], Vector3.ZERO, 0.046)
		for i in 3:
			_cylinder(arm, 0.056, 0.012, Vector3(0.0, -0.075 - 0.060 * float(i), 0.0), _mat["leather_dark"])
		_band(arm, 0.058, 0.016, Vector3(0.0, -0.238, 0.0), _mat["leather"])
		_box(arm, Vector3(0.036, 0.120, 0.014), Vector3(0.0, -0.150, -0.050), _mat["leather"])
		_box(arm, Vector3(0.014, 0.100, 0.010), Vector3(0.0, -0.150, -0.060), _mat["steel"])

	for knee in [_left_knee, _right_knee]:
		if knee == null:
			continue
		var leg := _group(knee, "dagger")
		_cylinder(leg, 0.060, 0.250, Vector3(0.0, -0.200, 0.0), _mat["leather_dark"], Vector3.ZERO, 0.052)
		_sphere(leg, 0.062, Vector3(0.0, -0.004, -0.050), _mat["leather"], Vector3(1.0, 0.74, 0.50))
		_box(leg, Vector3(0.116, 0.024, 0.152), Vector3(0.0, -0.055, 0.0), _mat["leather"])
		_box(leg, Vector3(0.120, 0.010, 0.034), Vector3(0.0, -0.055, -0.048), _mat["brass"])
		_band(leg, 0.062, 0.014, Vector3(0.0, -0.318, 0.0), _mat["leather"])

	for foot in [_left_foot, _right_foot]:
		if foot == null:
			continue
		var boot := _group(foot, "dagger")
		_box(boot, Vector3(0.136, 0.020, 0.224), Vector3(0.0, -0.046, -0.036), _mat["leather_dark"])
		_sphere(boot, 0.066, Vector3(0.0, -0.030, -0.110), _mat["boot"], Vector3(1.0, 0.56, 0.90))
		_box(boot, Vector3(0.132, 0.016, 0.034), Vector3(0.0, 0.006, -0.052), _mat["leather"])
		_box(boot, Vector3(0.024, 0.010, 0.030), Vector3(0.0, 0.006, -0.052), _mat["steel"])

## Kitsune (Kira): chibi kimono silhouette from kitsune.png - tall triangular fox
## ears, big-eyed face with cream muzzle and cheek marks, wide furisode sleeves
## with cream paw hands, a short flared skirt and stubby tabi boots.
func _build_kitsune() -> void:
	var chest := _group(_upper, "kitsune")
	var hips := _group(_body, "kitsune")

	# Clean rounded chibi torso: silky ivory kimono under an open crimson haori.
	_cylinder(chest, 0.066, 0.090, Vector3(0.0, 0.470, 0.0), _mat["skin"])
	_sphere(chest, 0.170, Vector3(0.0, 0.255, -0.004), _mat["tunic"], Vector3(1.03, 1.00, 0.90))
	for side in [-1.0, 1.0]:
		_box(chest, Vector3(0.050, 0.215, 0.022), Vector3(0.052 * side, 0.340, -0.150),
			_mat["cream"], Vector3(0.0, 0.0, 0.44 * side))
		_box(chest, Vector3(0.068, 0.255, 0.024), Vector3(0.106 * side, 0.305, -0.140),
			_mat["cape"], Vector3(0.0, 0.0, 0.44 * side))
		_box(chest, Vector3(0.014, 0.255, 0.026), Vector3(0.060 * side, 0.305, -0.158),
			_mat["brass"], Vector3(0.0, 0.0, 0.44 * side))
	_box(chest, Vector3(0.300, 0.225, 0.026), Vector3(0.0, 0.292, 0.142), _mat["cape"])
	_box(chest, Vector3(0.306, 0.032, 0.028), Vector3(0.0, 0.192, 0.145), _mat["cape_dark"])
	# Wide crimson obi with slim gold cords and a compact lavender obijime bow.
	_box(chest, Vector3(0.338, 0.100, 0.228), Vector3(0.0, 0.112, 0.0), _mat["cape"])
	_box(chest, Vector3(0.346, 0.014, 0.236), Vector3(0.0, 0.158, 0.0), _mat["brass"])
	_box(chest, Vector3(0.346, 0.014, 0.236), Vector3(0.0, 0.066, 0.0), _mat["brass"])
	_box(chest, Vector3(0.072, 0.046, 0.024), Vector3(0.0, 0.112, -0.126), _mat["accent"])
	_box(chest, Vector3(0.112, 0.064, 0.026), Vector3(0.0, 0.112, 0.130), _mat["accent"])
	_sphere(chest, 0.020, Vector3(0.0, 0.112, 0.144), _mat["brass"], Vector3(1.0, 1.0, 0.5))

	# Smooth flared kimono skirt with a crisp crimson hem and gold piping.
	_cylinder(hips, 0.285, 0.320, Vector3(0.0, -0.135, 0.0), _mat["tunic"], Vector3.ZERO, 0.165)
	_cylinder(hips, 0.292, 0.044, Vector3(0.0, -0.286, 0.0), _mat["cape"], Vector3.ZERO, 0.282)
	_cylinder(hips, 0.294, 0.012, Vector3(0.0, -0.260, 0.0), _mat["brass"], Vector3.ZERO, 0.286)
	for side in [-1.0, 1.0]:
		_box(hips, Vector3(0.070, 0.285, 0.020), Vector3(0.215 * side, -0.135, -0.105),
			_mat["cape"], Vector3(0.0, 0.0, -0.12 * side))
	# Small gold fox charm at the hip.
	_sphere(hips, 0.046, Vector3(0.222, -0.005, -0.105), _mat["brass"], Vector3(0.90, 1.12, 0.34))
	_box(hips, Vector3(0.012, 0.024, 0.010), Vector3(0.222, -0.036, -0.128), _mat["cape_dark"], Vector3(0.0, 0.0, 0.72))

	if _head != null:
		var fox := _group(_head, "kitsune")
		# Tall clean fox ears: crimson outer, ivory inner, dark tips.
		for side in [-1.0, 1.0]:
			var ear := Node3D.new()
			ear.name = "FoxEarPivot"
			ear.position = Vector3(0.108 * side, 0.285, 0.005)
			ear.rotation = Vector3(0.0, 0.0, -0.20 * side)
			fox.add_child(ear)
			_cylinder(ear, 0.078, 0.275, Vector3(0.0, 0.132, 0.0), _mat["cape"], Vector3.ZERO, 0.006)
			_cylinder(ear, 0.048, 0.202, Vector3(0.002 * side, 0.106, -0.024), _mat["cream"], Vector3.ZERO, 0.004)
			_cylinder(ear, 0.022, 0.062, Vector3(0.0, 0.240, 0.0), _mat["cape_dark"], Vector3.ZERO, 0.004)
			_ear_nodes.append({"pivot": ear, "side": float(side), "base": ear.rotation})
		# Forehead jewel with a slim gold setting and tidy side ribbons.
		_sphere(fox, 0.024, Vector3(0.0, 0.294, -0.184), _mat["accent"], Vector3(1.0, 1.0, 0.42))
		_box(fox, Vector3(0.040, 0.012, 0.014), Vector3(0.0, 0.330, -0.180), _mat["brass"])
		for side in [-1.0, 1.0]:
			_box(fox, Vector3(0.026, 0.110, 0.016), Vector3(0.190 * side, 0.250, -0.040),
				_mat["cape"], Vector3(0.0, 0.0, -0.18 * side))
			_sphere(fox, 0.020, Vector3(0.196 * side, 0.190, -0.042), _mat["brass"], Vector3(0.85, 0.85, 0.45))
		# Clean anime-chibi face: subtle cream muzzle, small nose, soft blush,
		# crisp lashes, double catchlight and twin crimson cheek strokes.
		_sphere(fox, 0.056, Vector3(0.0, 0.112, -0.184), _mat["cream"], Vector3(1.12, 0.56, 0.26))
		_sphere(fox, 0.013, Vector3(0.0, 0.132, -0.204), _mat["pupil"], Vector3(1.15, 0.85, 0.60))
		_box(fox, Vector3(0.028, 0.007, 0.008), Vector3(0.0, 0.102, -0.205), _mat["mouth"])
		for side in [-1.0, 1.0]:
			_box(fox, Vector3(0.094, 0.013, 0.012), Vector3(0.074 * side, 0.238, -0.192),
				_mat["pupil"], Vector3(0.0, 0.0, -0.10 * side))
			_box(fox, Vector3(0.032, 0.009, 0.010), Vector3(0.118 * side, 0.220, -0.184),
				_mat["pupil"], Vector3(0.0, 0.0, -0.46 * side))
			_sphere(fox, 0.005, Vector3(0.062 * side, 0.164, -0.213), _mat["eye_white"], Vector3(1.0, 1.0, 0.4))
			_sphere(fox, 0.030, Vector3(0.130 * side, 0.112, -0.162), _mat["blush"], Vector3(0.88, 0.50, 0.22))
			_box(fox, Vector3(0.052, 0.009, 0.010), Vector3(0.114 * side, 0.136, -0.186),
				_mat["cape"], Vector3(0.0, 0.0, 0.24 * side))
			_box(fox, Vector3(0.040, 0.008, 0.010), Vector3(0.120 * side, 0.116, -0.182),
				_mat["cape"], Vector3(0.0, 0.0, -0.18 * side))

	# Wide hanging furisode sleeves with cream lining and neat fox-paw hands.
	for side in [-1.0, 1.0]:
		var shoulder: Node3D = _left_shoulder if side < 0.0 else _right_shoulder
		if shoulder == null:
			continue
		var arm := _group(shoulder, "kitsune")
		_sphere(arm, 0.076, Vector3(0.0, 0.002, 0.0), _mat["cape"], Vector3(1.04, 0.82, 1.0))
		_cylinder(arm, 0.084, 0.180, Vector3(0.0, -0.095, 0.0), _mat["cape"], Vector3.ZERO, 0.074)
		_cylinder(arm, 0.082, 0.016, Vector3(0.0, -0.020, 0.0), _mat["cream"], Vector3.ZERO, 0.082)
	for side in [-1.0, 1.0]:
		var elbow: Node3D = _left_elbow if side < 0.0 else _right_elbow
		if elbow == null:
			continue
		var arm := _group(elbow, "kitsune")
		_box(arm, Vector3(0.176, 0.210, 0.082), Vector3(0.0, -0.112, 0.012), _mat["cape"],
			Vector3(0.0, 0.0, 0.05 * side))
		_box(arm, Vector3(0.184, 0.026, 0.088), Vector3(0.0, -0.202, 0.012), _mat["cape_dark"],
			Vector3(0.0, 0.0, 0.05 * side))
		_box(arm, Vector3(0.144, 0.012, 0.072), Vector3(0.0, -0.178, -0.022), _mat["cream"],
			Vector3(0.0, 0.0, 0.05 * side))
		_sphere(arm, 0.048, Vector3(0.0, -0.184, -0.032), _mat["cream"], Vector3(1.06, 0.84, 0.92))
		for toe in [-1.0, 0.0, 1.0]:
			_sphere(arm, 0.014, Vector3(0.026 * toe, -0.210, -0.048), _mat["cream"], Vector3(0.9, 0.72, 0.9))
			_sphere(arm, 0.006, Vector3(0.026 * toe, -0.200, -0.068), _mat["blush"], Vector3(1.0, 0.8, 0.4))

	# Short dark stockings and stubby split-toe tabi boots.
	for side in [-1.0, 1.0]:
		var knee: Node3D = _left_knee if side < 0.0 else _right_knee
		if knee == null:
			continue
		var leg := _group(knee, "kitsune")
		_cylinder(leg, 0.052, 0.180, Vector3(0.0, -0.090, 0.0), _mat["tunic_dark"], Vector3.ZERO, 0.044)
		_cylinder(leg, 0.056, 0.026, Vector3(0.0, -0.165, 0.0), _mat["cream"])
	for side in [-1.0, 1.0]:
		var foot: Node3D = _left_foot if side < 0.0 else _right_foot
		if foot == null:
			continue
		var boot := _group(foot, "kitsune")
		_box(boot, Vector3(0.122, 0.044, 0.144), Vector3(0.0, -0.027, -0.044), _mat["boot"])
		_sphere(boot, 0.054, Vector3(0.0, -0.022, -0.102), _mat["cream"], Vector3(1.04, 0.56, 0.80))
		_box(boot, Vector3(0.126, 0.014, 0.030), Vector3(0.0, 0.000, -0.030), _mat["cape"])
		_box(boot, Vector3(0.116, 0.008, 0.018), Vector3(0.0, 0.013, -0.030), _mat["brass"])
		_box(boot, Vector3(0.007, 0.014, 0.020), Vector3(0.0, -0.020, -0.142), _mat["cape_dark"])

# ---------------------------------------------------------------------------
# Kitsune tail
# ---------------------------------------------------------------------------

func _build_tail() -> void:
	if _body == null:
		return
	_tail_root = Node3D.new()
	_tail_root.name = "KitsuneTail"
	_tail_root.position = Vector3(0.0, 0.015, 0.125)
	_body.add_child(_tail_root)

	# Dedicated tail materials: rich crimson fur with blush-ivory tips matching
	# kitsune.png, clean low-noise finish, and zero emission until a skill lights
	# all nine brushes with cool lavender foxfire.
	_tail_fur_mat = _material(Color(0.62, 0.30, 0.33, 1.0), 0.96)
	SurfaceKit.retune(_tail_fur_mat, {
		"kind": SurfaceKit.KIND_FUR, "rim": 0.30, "rim_tint": 0.60,
		"rim_color": Color(1.0, 0.90, 0.96), "pattern_scale": 3.0,
		"detail": 0.42, "bump": 0.10,
		"emission": Color(0.72, 0.56, 0.98), "emission_energy": 0.0,
	})
	_tail_fur_mat.next_pass = _outline_pass()
	_tail_tip_mat = _material(Color(0.96, 0.90, 0.89, 1.0), 0.94)
	SurfaceKit.retune(_tail_tip_mat, {
		"kind": SurfaceKit.KIND_FUR, "rim": 0.34, "rim_tint": 0.55,
		"rim_color": Color(0.90, 0.88, 1.0), "pattern_scale": 3.2,
		"detail": 0.36, "bump": 0.08,
		"emission": Color(0.76, 0.74, 1.0), "emission_energy": 0.0,
	})
	_tail_tip_mat.next_pass = _outline_pass()

	# Full, sweeping nine-tail fan with broad ivory tips, around twice the
	# character's width like the reference silhouette.
	var rings_seg0: Array = [
		Vector2(-0.030, 0.028), Vector2(0.025, 0.052), Vector2(0.085, 0.070),
		Vector2(0.145, 0.080), Vector2(0.195, 0.078), Vector2(0.220, 0.068),
	]
	var rings_seg1: Array = [
		Vector2(-0.035, 0.062), Vector2(0.015, 0.078), Vector2(0.075, 0.086),
		Vector2(0.135, 0.080), Vector2(0.185, 0.066), Vector2(0.220, 0.052),
	]
	var rings_tip_fur: Array = [
		Vector2(-0.035, 0.044), Vector2(0.005, 0.058), Vector2(0.055, 0.066),
		Vector2(0.105, 0.062), Vector2(0.145, 0.056),
	]
	var rings_tip_cream: Array = [
		Vector2(0.125, 0.058), Vector2(0.170, 0.054), Vector2(0.215, 0.044),
		Vector2(0.250, 0.028), Vector2(0.278, 0.014), Vector2(0.300, 0.003),
	]
	var seg0_mesh := _tail_segment_mesh(rings_seg0, 0.0, 0.0, 18, 0.095, 0.020, 3100)
	var seg1_mesh := _tail_segment_mesh(rings_seg1, 0.0, 0.0, 18, 0.100, 0.020, 4700)
	var tip_fur_mesh := _tail_segment_mesh(rings_tip_fur, 0.0, 0.0, 10, 0.076, 0.017, 6200)
	var tip_cream_mesh := _tail_segment_mesh(rings_tip_cream, 0.0, 0.014, 20, 0.090, 0.018, 7900)

	var pivot_z := [0.205, 0.205]
	for i in TAIL_COUNT:
		var centered := float(i - (TAIL_COUNT - 1) * 0.5)
		var outer := absf(centered) / 4.0
		var base_yaw := centered * 0.35
		# Alternate tails between an upper and a lower layer so the fan reads
		# as nine distinct brushes instead of one flat wall of fur.
		var layer := 1.0 if i % 2 == 0 else -1.0
		var chain := Node3D.new()
		chain.name = "TailChain%d" % i
		chain.position = Vector3(centered * 0.030, -0.008 - outer * 0.012, 0.026 - outer * 0.022)
		chain.rotation = Vector3(0.0, base_yaw, 0.0)
		chain.scale = Vector3.ONE * (1.38 - 0.16 * outer)
		_tail_root.add_child(chain)

		var lift0 := -(0.40 + 0.20 * (1.0 - outer)) - 0.07 * layer
		var lift1 := -(0.18 + 0.05 * (1.0 - outer)) - 0.03 * layer
		var lift2 := -(0.24 + 0.06 * (1.0 - outer)) - 0.02 * layer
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
			"freq": randf_range(0.82, 1.28),
			"wander_freq": randf_range(0.31, 0.67),
			"wander_phase": randf_range(0.0, TAU),
			"wander_amp": randf_range(0.05, 0.11),
			"flick_cooldown": randf_range(0.4, 3.2),
			"flick_time": 99.0,
			"flick_amp": 0.0,
			"flick_speed": randf_range(1.6, 2.6),
			"flick_dir": 1.0 if randf() > 0.5 else -1.0,
			"side": signf(centered),
		})

	# Soft lavender foxfire pool from inside the fan so the glow reads on the
	# kimono and ground even when every brush is lit during a skill.
	_tail_light = OmniLight3D.new()
	_tail_light.name = "FoxfireGlow"
	_tail_light.position = Vector3(0.0, 0.38, 0.42)
	_tail_light.light_color = Color(0.82, 0.72, 1.0)
	_tail_light.light_energy = 0.0
	_tail_light.omni_range = 2.6
	_tail_light.shadow_enabled = false
	_tail_root.add_child(_tail_light)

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
	var radial := 12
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
	var kitsune_eyes := _current_outfit == "kitsune"
	for part in _eye_parts:
		var node := part["node"] as MeshInstance3D
		var base := (part["kitsune_base"] as Vector3) if kitsune_eyes else (part["base"] as Vector3)
		node.scale = Vector3(base.x, base.y * (1.0 - 0.9 * closure), base.z)
	if _blink_timer <= 0.0:
		for part in _eye_parts:
			(part["node"] as MeshInstance3D).scale = (part["kitsune_base"] as Vector3) if kitsune_eyes else (part["base"] as Vector3)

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
	# Every skill lights all nine tails; parent drives the exact envelope, and
	# this fallback keeps the foxfire alive if a skill is activated elsewhere.
	var skill_active := false
	if parent != null and parent.has_method("is_skill_active"):
		skill_active = bool(parent.call("is_skill_active"))
	if skill_active:
		_tail_flare_target = maxf(_tail_flare_target, 0.72)
	else:
		_tail_flare_target = lerpf(_tail_flare_target, 0.0, 1.0 - exp(-5.0 * delta))
	_tail_flare = lerpf(_tail_flare, _tail_flare_target, 1.0 - exp(-8.0 * delta))
	var shimmer := 0.88 + 0.12 * sin(_tail_time * 7.5) + 0.06 * sin(_tail_time * 13.0 + 0.7)
	if _tail_fur_mat != null:
		_tail_fur_mat.set_shader_parameter("emission_energy", 0.85 * _tail_flare * shimmer)
	if _tail_tip_mat != null:
		_tail_tip_mat.set_shader_parameter("emission_energy", 3.2 * _tail_flare * shimmer)
	if _tail_light != null:
		_tail_light.light_energy = 2.2 * _tail_flare * shimmer
	_tail_root.scale = Vector3.ONE * (1.0 + 0.10 * _tail_flare)
	var energy := 1.0 + minf(speed * 0.12, 0.75) + 0.55 * _tail_flare
	var streaming := clampf(speed * 0.075, 0.0, 1.0)
	# Realistic brush motion: each tail has its own rhythm, slow wander, and an
	# occasional damped flick. Motion is layered root->mid->tip with extra tip
	# lag/whip so the plume feels heavy and fluffy instead of mechanically waved.
	for i in _tail_chains.size():
		var entry: Dictionary = _tail_chains[i]
		var chain := entry["node"] as Node3D
		var pivots: Array = entry["pivots"]
		var outer := float(entry["outer"])
		var base_yaw := float(entry["yaw"])
		var lifts: Array = entry["lifts"]
		var tail_phase := float(entry["phase"])
		var freq := float(entry["freq"])
		var wander_freq := float(entry["wander_freq"])
		var wander_phase := float(entry["wander_phase"])
		var wander_amp := float(entry["wander_amp"])
		entry["flick_cooldown"] = float(entry["flick_cooldown"]) - delta
		if float(entry["flick_cooldown"]) <= 0.0:
			entry["flick_time"] = 0.0
			entry["flick_amp"] = randf_range(0.06, 0.14)
			entry["flick_dir"] = 1.0 if randf() > 0.5 else -1.0
			entry["flick_speed"] = randf_range(1.2, 2.1)
			entry["flick_cooldown"] = randf_range(1.2, 4.8)
		var flick_time: float = float(entry["flick_time"]) + delta
		entry["flick_time"] = flick_time
		var flick := float(entry["flick_amp"]) * exp(-3.6 * flick_time) \
			* sin(flick_time * TAU * float(entry["flick_speed"])) * float(entry["flick_dir"])
		var wander := sin(_tail_time * wander_freq + wander_phase) * wander_amp \
			+ sin(_tail_time * wander_freq * 1.61 + wander_phase * 1.9) * wander_amp * 0.38 \
			+ sin(_tail_time * wander_freq * 0.57 + wander_phase * 0.6) * wander_amp * 0.22
		var breathe := sin(_tail_time * (0.85 + 0.12 * freq) + tail_phase) * 0.018
		chain.rotation = Vector3(
			wander * 0.42 + flick * 0.22 + breathe,
			base_yaw * (1.0 + 0.16 * _tail_flare) + wander * 0.85 + flick * 0.35,
			wander * 0.38
		)
		var prev_x := 0.0
		var prev_y := 0.0
		var prev_z := 0.0
		for j in pivots.size():
			var pivot := pivots[j] as Node3D
			var seg := float(j)
			var phase := _tail_time * freq * (1.05 + 0.10 * seg) - tail_phase - 0.52 * seg
			var lift := float(lifts[j])
			if j == 0:
				lift += 0.24 * streaming - 0.16 * _tail_flare + breathe * 0.6
			elif j == 1:
				lift += 0.12 * streaming - 0.05 * _tail_flare + prev_x * 0.18
			else:
				lift += 0.06 * streaming + 0.03 * _tail_flare + prev_x * 0.28
			var sway_scale := 0.68 + 0.28 * outer
			var wave := sin(phase * 0.95)
			var wave2 := cos(phase * 0.82 + 0.45)
			var sway_x := wave * (0.050 + 0.040 * streaming) * energy * sway_scale \
				+ flick * (0.30 + 0.35 * seg) + prev_x * (0.10 * seg)
			var sway_z := wave2 * (0.062 + 0.030 * streaming) * energy * sway_scale \
				+ wander * (0.18 + 0.14 * seg) + flick * (0.18 + 0.12 * seg)
			var sway_y := sin(phase * 0.72 + 0.8) * 0.050 * energy * sway_scale + prev_y * (0.12 * seg) + flick * 0.18
			var target_x := lift + sway_x
			var target_y := sway_y
			var target_z := sway_z
			var follow := 10.0 - 2.0 * seg
			pivot.rotation.x = lerpf(pivot.rotation.x, target_x, 1.0 - exp(-follow * delta))
			pivot.rotation.y = lerpf(pivot.rotation.y, target_y, 1.0 - exp(-follow * delta))
			pivot.rotation.z = lerpf(pivot.rotation.z, target_z, 1.0 - exp(-follow * delta))
			prev_x = pivot.rotation.x - lift
			prev_y = pivot.rotation.y
			prev_z = pivot.rotation.z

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
