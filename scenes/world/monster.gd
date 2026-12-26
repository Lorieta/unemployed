extends CharacterBody3D

## One script, many silhouettes. Mosslings, briar wolves and foxfire wisps prowl
## the Thorned Field; the Briar Warden wakes when the shrine is lit; the barrows
## keep ember hounds, cinder imps and grave-frost dead; and the Hollow Crown adds
## obsidian stalkers, hollow acolytes, cinder colossi and their Sovereign. Every
## variant shares the same aggro, strike, health-bar, loot and respawn code, so
## the field behaves consistently even though it looks varied.

signal defeated(monster: Node)

const HP_BAR_SHADER := preload("res://scenes/world/monster_hp_bar.gdshader")
const OUTLINE_SHADER := preload("res://scenes/world/character_outline.gdshader")

## Swing timelines, in seconds, per attack type. Every attack runs one of these
## clocks, and pose + damage + effects all key off the same progress.
const ATTACK_TIMELINES := {
	"claw": 0.5,
	"sweep": 0.72,
	"slam": 0.95,
	"volley": 1.05,
	"pounce": 0.75,
	"bolt": 0.7,
	"nova": 1.1,
}

## Per-variant FX colors so every breed's magic reads differently — foxfire is
## green, the barrows burn cold blue, the cinder folk burn orange.
const VARIANT_THEME := {
	"wisp": {"bolt": Color(0.5, 1.0, 0.78, 1.0), "bolt_glow": Color(0.4, 1.0, 0.7, 1.0)},
	"cinder_imp": {"bolt": Color(1.0, 0.5, 0.22, 1.0), "bolt_glow": Color(1.0, 0.4, 0.15, 1.0)},
	"briar_warden": {"arc": Color(1.0, 0.55, 0.25, 0.9), "ring": Color(1.0, 0.45, 0.2, 0.9), "bolt": Color(0.55, 0.85, 0.3, 1.0), "bolt_glow": Color(0.45, 0.85, 0.28, 1.0)},
	"barrow_wight": {"arc": Color(0.6, 0.85, 1.0, 0.85)},
	"barrow_king": {"arc": Color(0.55, 0.85, 1.0, 0.85), "ring": Color(0.5, 0.85, 1.0, 0.9), "bolt": Color(0.75, 0.9, 1.0, 1.0), "bolt_glow": Color(0.6, 0.85, 1.0, 1.0)},
	"grave_knight": {"arc": Color(0.72, 0.78, 0.9, 0.85), "ring": Color(0.6, 0.7, 0.9, 0.9)},
	"ash_revenant": {"arc": Color(1.0, 0.55, 0.25, 0.85), "ring": Color(1.0, 0.4, 0.15, 0.9), "bolt": Color(1.0, 0.65, 0.3, 1.0), "bolt_glow": Color(1.0, 0.5, 0.2, 1.0)},
	"frost_wraith": {"arc": Color(0.55, 0.9, 1.0, 0.85), "ring": Color(0.6, 0.95, 1.0, 0.9), "bolt": Color(0.75, 0.95, 1.0, 1.0), "bolt_glow": Color(0.6, 0.9, 1.0, 1.0)},
	"ember_tyrant": {"arc": Color(1.0, 0.45, 0.16, 0.9), "ring": Color(1.0, 0.32, 0.1, 0.95), "bolt": Color(1.0, 0.62, 0.25, 1.0), "bolt_glow": Color(1.0, 0.45, 0.15, 1.0)},
	"obsidian_stalker": {"arc": Color(1.0, 0.36, 0.12, 0.9), "ring": Color(1.0, 0.28, 0.08, 0.95), "bolt": Color(1.0, 0.55, 0.22, 1.0), "bolt_glow": Color(1.0, 0.35, 0.12, 1.0)},
	"hollow_acolyte": {"arc": Color(0.72, 0.55, 1.0, 0.85), "bolt": Color(0.86, 0.66, 1.0, 1.0), "bolt_glow": Color(0.64, 0.42, 1.0, 1.0)},
	"cinder_colossus": {"arc": Color(1.0, 0.42, 0.12, 0.95), "ring": Color(1.0, 0.28, 0.06, 0.95), "bolt": Color(1.0, 0.58, 0.2, 1.0), "bolt_glow": Color(1.0, 0.34, 0.1, 1.0)},
	"ashen_sovereign": {"arc": Color(1.0, 0.55, 0.18, 0.95), "ring": Color(1.0, 0.35, 0.08, 0.95), "bolt": Color(1.0, 0.72, 0.3, 1.0), "bolt_glow": Color(1.0, 0.48, 0.15, 1.0)},
}

func _theme(key: String, fallback: Color) -> Color:
	var theme: Dictionary = VARIANT_THEME.get(variant, {})
	return theme.get(key, fallback) as Color

@export var variant := "mossling"
@export var display_name := "Mossling"
@export var max_health := 70.0
@export var damage := 9.0
@export var move_speed := 2.4
@export var aggro_range := 13.0
## Once chasing, the monster gives up when the hero slips this far away.
@export var deaggro_range := 21.0
## And it never drags itself this far from its home turf, whatever happens.
@export var leash_range := 25.0
@export var attack_range := 1.9
@export var attack_interval := 1.9
@export var xp_reward := 40.0
@export var gold_reward := 6
@export var boss := false
@export var dormant := false
@export var respawn_delay := 15.0
## Named bosses can be given a long but finite return: the Warden and the
## Barrow King rise again once their arena has been quiet for this long.
## Dungeon bosses leave this off — their floors own the lifecycle.
@export var boss_respawns := false
@export var boss_respawn_delay := 240.0

var health := 70.0

var _dead := false
var _start_dormant := false
var _time := 0.0
var _chasing := false
var _swing := 0.0
var _attack_cooldown := 0.0
var _attack_type := "claw"
var _attack_total := 0.5
var _attack_flags := {}
var _special_cooldown := 0.0
var _pounce_target := Vector3.ZERO
var _colossus_style := ""
var _colossus_combo := 0
var _walk_phase := 0.0
var _legs: Array[Node3D] = []
var _arm_pivots: Array[Node3D] = []
var _head: Node3D
var _tail: Node3D
var _orb_meshes: Array[MeshInstance3D] = []
var _spawn_position := Vector3.ZERO
var _spawn_rotation := 0.0
var _player: Node3D
var _visual: Node3D
var _flash := 0.0
var _flash_color := Color(1.0, 0.92, 0.7)
var _flash_materials: Array[Material] = []
var _outline_material: ShaderMaterial
var _recoil := 0.0
var _recoil_local := Vector3.ZERO
var _bar_root: Node3D
var _bar_material: ShaderMaterial
var _bar_ratio := 1.0
var _bar_ghost := 1.0
var _last_hit_time := -10.0
var _hp_label: Label3D
var _name_label: Label3D
var _collision: CollisionShape3D
var _wisp := false
var _height := 1.2
var _radius := 0.42
var _slow_time := 0.0
var _slow_factor := 1.0
var _distract_time := 0.0
var _distract_point := Vector3.ZERO
var _poison_time := 0.0
var _poison_dps := 0.0
var _poison_tick := 0.0
var _poison_source := Vector3.ZERO

func _ready() -> void:
	add_to_group("enemy")
	if boss:
		add_to_group("enemy_boss")
		# The named elite fights to the edge of its clearing, not the whole map.
		deaggro_range = maxf(deaggro_range, 34.0)
		leash_range = maxf(leash_range, 40.0)
	_spawn_position = global_position
	_spawn_rotation = rotation.y
	_start_dormant = dormant
	health = max_health
	_wisp = variant == "wisp" or variant == "cinder_imp" or variant == "hollow_acolyte"
	match variant:
		"wisp", "hollow_acolyte":
			_flash_color = Color(0.72, 1.0, 0.86)
		"barrow_wight", "barrow_king", "frost_wraith", "ash_revenant":
			_flash_color = Color(0.76, 0.9, 1.0)
		"ember_hound", "cinder_imp", "cinder_colossus", "ember_tyrant", "ashen_sovereign", "obsidian_stalker":
			_flash_color = Color(1.0, 0.7, 0.42)
		_:
			_flash_color = Color(1.0, 0.92, 0.7)
	_collision = get_node_or_null("CollisionShape3D") as CollisionShape3D
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_build_visual()
	_build_body()
	_build_health_bar()
	_update_health_bar()
	_play_idle_pop()

# ---------------------------------------------------------------------------
# Appearance
# ---------------------------------------------------------------------------

func _build_visual() -> void:
	match variant:
		"briar_wolf":
			_build_wolf()
		"wisp":
			_build_wisp()
		"briar_warden":
			_build_warden()
		"ember_hound":
			_build_ember_hound()
		"cinder_imp":
			_build_cinder_imp()
		"barrow_wight":
			_build_barrow_wight()
		"barrow_king":
			_build_barrow_king()
		"grave_knight":
			_build_warden()
		"ash_revenant":
			_build_barrow_king()
		"frost_wraith":
			_build_barrow_wight()
		"ember_tyrant":
			_build_barrow_king()
		"obsidian_stalker":
			_build_obsidian_stalker()
		"hollow_acolyte":
			_build_hollow_acolyte()
		"cinder_colossus":
			_build_cinder_colossus()
		"inferno_colossus":
			_build_realm_colossus("inferno")
		"ashen_sovereign":
			_build_ashen_sovereign()
		"briar_colossus":
			_build_realm_colossus("briar")
		"harvest_colossus":
			_build_realm_colossus("harvest")
		"tide_colossus":
			_build_realm_colossus("tide")
		"root_colossus":
			_build_realm_colossus("root")
		"watch_colossus":
			_build_realm_colossus("watch")
		"frost_colossus":
			_build_realm_colossus("frost")
		"barrow_colossus":
			_build_realm_colossus("barrow")
		"storm_colossus":
			_build_realm_colossus("storm")
		"crown_colossus":
			_build_realm_colossus("crown")
		_:
			_build_mossling()

## Sculpting helpers ---------------------------------------------------------

func _commit(parent: Node3D, s: RpgForms.Sculpt, material: Material, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = s.commit()
	node.material_override = material
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _body_mat(rim := 0.24, rough := 0.9, metallic := 0.0) -> ShaderMaterial:
	var kind := SurfaceKit.KIND_PLAIN
	var detail := 0.8
	match variant:
		"briar_wolf", "ember_hound":
			kind = SurfaceKit.KIND_FUR
			detail = 0.9
		"wisp":
			kind = SurfaceKit.KIND_PLAIN
		"obsidian_stalker":
			kind = SurfaceKit.KIND_SCALES
			detail = 0.85
		"cinder_imp", "ashen_sovereign":
			kind = SurfaceKit.KIND_SCALES
			detail = 0.8
		"cinder_colossus":
			kind = SurfaceKit.KIND_ROCK
			detail = 0.85
		"mossling", "briar_warden":
			kind = SurfaceKit.KIND_FOLIAGE
			detail = 0.8
		"barrow_wight", "barrow_king", "hollow_acolyte", "grave_knight", "ash_revenant", "frost_wraith", "ember_tyrant":
			kind = SurfaceKit.KIND_CLOTH
			detail = 0.75
	var material := RpgForms.sculpt_material(rim, _outline_pass() if boss else null, rough, metallic, kind, detail)
	_flash_materials.append(material)
	return material

func _emit_mat(color: Color, energy := 1.2, alpha := 1.0, additive := false) -> StandardMaterial3D:
	var material := RpgForms.glow_material(color, energy, alpha, additive)
	_flash_materials.append(material)
	return material

func _eye_gem(s: RpgForms.Sculpt, pos: Vector3, w := 0.06, h := 0.04, tilt := 0.0) -> void:
	s.push(RpgForms.xf(pos, Vector3(PI * 0.5, 0.0, tilt)))
	s.gem(Vector3.ZERO, w, 0.03, h, Color.WHITE, 4, Color.WHITE, 0.02)
	s.pop()

func _diamond_plate(s: RpgForms.Sculpt, center: Vector3, w: float, h: float, thick: float, color: Color) -> void:
	s.push(RpgForms.xf(center))
	s.slab(PackedVector2Array([Vector2(0.0, -h), Vector2(w, 0.0), Vector2(0.0, h), Vector2(-w, 0.0)]), thick, color, 0.0, color.darkened(0.12))
	s.pop()

func _plate(s: RpgForms.Sculpt, center: Vector3, outline: PackedVector2Array, thick: float, color: Color, ridge: float, color_back: Color, rot := Vector3.ZERO) -> void:
	s.push(RpgForms.xf(center, rot))
	s.slab(outline, thick, color, ridge, color_back)
	s.pop()

func _blade(s: RpgForms.Sculpt, pos: Vector3, outline: PackedVector2Array, thick: float, color: Color, ridge: float, color_back: Color) -> void:
	s.push(RpgForms.xf(pos, Vector3(0.0, PI * 0.5, 0.0)))
	s.slab(outline, thick, color, ridge, color_back)
	s.pop()

func _ragged_skirt(s: RpgForms.Sculpt, y: float, rx: float, rz: float, count: int, base_len: float, width: float, color_a: Color, color_b: Color, skip_front := 0.0, tilt := 0.16, seed := 1.0, z_off := 0.0) -> void:
	for i in count:
		var ang := TAU * float(i) / float(count) + 0.3
		if skip_front > 0.0 and absf(angle_difference(ang, -PI * 0.5)) < skip_front:
			continue
		var wave := 0.78 + 0.26 * sin(float(i) * 2.3 + seed)
		var length := base_len * wave
		var col := color_a if i % 2 == 0 else color_b
		var pos := Vector3(cos(ang) * rx, y + sin(float(i) * 1.9 + seed) * 0.05, sin(ang) * rz + z_off)
		var yaw := -(ang + PI * 0.5)
		var roll := 0.12 * sin(float(i) * 1.7 + seed)
		s.push(RpgForms.xf(pos, Vector3(tilt, yaw, roll)))
		s.tatter_slab(width * (0.86 + 0.2 * sin(float(i) * 3.1 + seed)), length, col, 0.028, 0.22, 0.035, col.darkened(0.25))
		s.pop()

func _cowl_arch(s: RpgForms.Sculpt, rx: float, ry: float, z_front: float, y_off: float, thick: float, color: Color, z_lean := 0.03) -> void:
	var pts: Array = []
	var rads: Array = []
	var n := 9
	for i in n:
		var t := float(i) / float(n - 1)
		var ang := lerpf(PI * 1.12, -PI * 0.12, t)
		var puff := 0.62 + 0.38 * sin(PI * t)
		pts.append(Vector3(cos(ang) * rx, y_off + sin(ang) * ry, z_front + z_lean * sin(PI * t)))
		rads.append(Vector2(thick * puff, thick * puff * 0.9))
	s.tube(pts, rads, 6, color, true, true, color.lightened(0.08), Vector3.BACK)

func _skull(s: RpgForms.Sculpt, y0: float, sc: float, bone: Color, dark: Color) -> void:
	s.loft([
		[y0, 0.105 * sc, 0.1 * sc, 0.0, -0.015 * sc],
		[y0 + 0.06 * sc, 0.145 * sc, 0.145 * sc, 0.0, -0.025 * sc],
		[y0 + 0.15 * sc, 0.155 * sc, 0.145 * sc, 0.0, -0.012 * sc],
		[y0 + 0.23 * sc, 0.1 * sc, 0.1 * sc, 0.0, 0.01 * sc],
	], 8, bone, true, true, 0.0, bone.lightened(0.08))
	s.loft([
		[y0 - 0.09 * sc, 0.07 * sc, 0.065 * sc, 0.0, -0.07 * sc],
		[y0 - 0.03 * sc, 0.095 * sc, 0.085 * sc, 0.0, -0.05 * sc],
		[y0 + 0.01 * sc, 0.1 * sc, 0.09 * sc, 0.0, -0.03 * sc],
	], 6, bone.darkened(0.14))
	_plate(s, Vector3(0.0, y0 + 0.125 * sc, -0.155 * sc), PackedVector2Array([
		Vector2(-0.15 * sc, 0.02 * sc), Vector2(-0.12 * sc, -0.04 * sc), Vector2(-0.05 * sc, -0.06 * sc), Vector2(0.0, -0.075 * sc),
		Vector2(0.05 * sc, -0.06 * sc), Vector2(0.12 * sc, -0.04 * sc), Vector2(0.15 * sc, 0.02 * sc), Vector2(0.12 * sc, 0.045 * sc),
		Vector2(0.0, 0.035 * sc), Vector2(-0.12 * sc, 0.045 * sc),
	]), 0.05 * sc, bone.lightened(0.04), 0.02 * sc, bone.darkened(0.18))
	for side in [-1, 1]:
		_diamond_plate(s, Vector3(0.062 * sc * side, y0 + 0.085 * sc, -0.172 * sc), 0.058 * sc, 0.042 * sc, 0.02 * sc, dark)

func _eye_pair(parent: Node3D, mat: Material, pos: Vector3, sep: float, w: float, h: float, tilt := 0.0, z_front := 0.0) -> void:
	var s := RpgForms.Sculpt.new()
	_eye_gem(s, Vector3(pos.x - sep, pos.y, pos.z), w, h, -tilt)
	_eye_gem(s, Vector3(pos.x + sep, pos.y, pos.z), w, h, tilt)
	_commit(parent, s, mat, false)

# ---------------------------------------------------------------------------
# Creatures
# ---------------------------------------------------------------------------

func _build_mossling() -> void:
	_height = 1.15
	_radius = 0.45
	var bark := Color(0.27, 0.21, 0.13)
	var bark_light := Color(0.42, 0.34, 0.2)
	var moss := Color(0.3, 0.42, 0.2)
	var moss_light := Color(0.48, 0.6, 0.28)
	var glow := Color(0.76, 1.0, 0.42)
	var mat := _body_mat(0.22)
	var s := RpgForms.Sculpt.new()
	# Gnarled trunk torso.
	s.loft([
		[0.12, 0.24, 0.2, 0.0, 0.02],
		[0.3, 0.32, 0.26, 0.0, 0.05],
		[0.48, 0.36, 0.28, 0.0, 0.03],
		[0.64, 0.3, 0.24, 0.0, 0.0],
		[0.78, 0.22, 0.19, 0.0, -0.02],
	], 9, bark, true, true, 0.0, bark_light)
	# Shingled leaf mantle draped over the shoulders and back.
	for i in 7:
		var ang := TAU * float(i) / 7.0 + 0.2
		if absf(angle_difference(ang, -PI * 0.5)) < 0.45:
			continue
		var yaw := -(ang + PI * 0.5)
		var col := moss if i % 2 == 0 else moss_light
		s.leaf(Vector3(cos(ang) * 0.33, 0.64 + 0.04 * sin(float(i) * 1.7), sin(ang) * 0.27 + 0.02), 0.36 + 0.05 * float(i % 3), 0.21, col, Vector3(0.62, yaw, 0.18 * sin(float(i) * 2.1)))
	# Dead branch stubs on the back.
	for side in [-1, 1]:
		s.spike(Vector3(0.2 * side, 0.7, 0.12), Vector3(0.45 * side, 0.8, 0.5), 0.3, 0.045, 5, bark_light, Vector3(0.04 * side, 0.08, 0.02))
		s.spike(Vector3(0.1 * side, 0.68, 0.2), Vector3(0.2 * side, 1.0, 0.45), 0.22, 0.035, 5, moss, Vector3.ZERO)
		s.spike(Vector3(0.05 * side, 0.14, 0.22), Vector3(0.1 * side, -0.3, 0.9), 0.16, 0.04, 5, bark)
	# Little shelf mushrooms sprouting from the shoulder.
	for i in 3:
		var mx := -0.15 + 0.15 * float(i)
		var mz := 0.1 + 0.05 * float(i % 2)
		var my := 0.76 + 0.04 * float(i % 2)
		s.tube([Vector3(mx, my, mz), Vector3(mx + 0.02, my + 0.07, mz)], [0.018, 0.021], 5, Color(0.78, 0.66, 0.42))
		s.loft([
			[my + 0.06, 0.06, 0.06, mx + 0.02, mz],
			[my + 0.08, 0.078, 0.078, mx + 0.02, mz],
			[my + 0.105, 0.045, 0.045, mx + 0.02, mz],
		], 7, Color(0.72, 0.5, 0.26), false, true, 0.0, Color(0.86, 0.68, 0.4))
	_commit(_visual, s, mat)

	# Head: carved log face with branch antlers and a mossy beard.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.86, -0.02)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	hs.loft([
		[-0.02, 0.16, 0.15, 0.0, -0.05],
		[0.1, 0.22, 0.2, 0.0, -0.09],
		[0.22, 0.2, 0.17, 0.0, -0.07],
		[0.3, 0.11, 0.1, 0.0, -0.02],
	], 9, bark_light, true, true, 0.0, moss)
	hs.tube([
		Vector3(0.0, 0.08, -0.13),
		Vector3(0.0, 0.055, -0.27),
		Vector3(0.0, 0.03, -0.37),
	], [Vector2(0.13, 0.11), Vector2(0.09, 0.08), Vector2(0.06, 0.055)], 6, bark_light, true, true, bark)
	hs.gem(Vector3(0.0, 0.04, -0.4), 0.045, 0.035, 0.03, Color(0.16, 0.12, 0.08), 5)
	# Mossy brows and beard.
	for side in [-1, 1]:
		hs.leaf(Vector3(0.13 * side, 0.17, -0.15), 0.22, 0.11, moss, Vector3(0.9, 0.3 * side, -0.5 * side))
		hs.leaf(Vector3(0.07 * side, -0.04, -0.2), 0.25, 0.1, moss_light, Vector3(2.55, 0.25 * side, 0.2 * side))
		# Branch antlers with tines and leaf buds.
		hs.tube([
			Vector3(0.11 * side, 0.2, 0.0),
			Vector3(0.23 * side, 0.31, 0.02),
			Vector3(0.3 * side, 0.43, 0.04),
			Vector3(0.36 * side, 0.55, 0.07),
		], [0.05, 0.042, 0.03, 0.008], 5, bark, true, true, bark_light)
		hs.tube([
			Vector3(0.23 * side, 0.31, 0.02),
			Vector3(0.15 * side, 0.45, 0.0),
			Vector3(0.13 * side, 0.58, -0.02),
		], [0.034, 0.024, 0.008], 5, bark_light, true, true, bark)
		hs.tube([
			Vector3(0.3 * side, 0.43, 0.04),
			Vector3(0.44 * side, 0.5, 0.04),
			Vector3(0.52 * side, 0.58, 0.02),
		], [0.028, 0.018, 0.007], 5, bark_light, true, true, moss)
		hs.leaf(Vector3(0.36 * side, 0.56, 0.06), 0.14, 0.08, moss_light, Vector3(0.4, 0.4 * side, 0.4))
		hs.leaf(Vector3(0.14 * side, 0.58, -0.02), 0.12, 0.07, moss, Vector3(0.2, 0.3 * side, 0.5))
	_commit(_head, hs, mat)
	var eye_mat := _emit_mat(glow, 1.3)
	_eye_pair(_head, eye_mat, Vector3(0.0, 0.1, -0.265), 0.105, 0.075, 0.05, 0.25)
	var light := OmniLight3D.new()
	light.light_color = Color(0.62, 0.92, 0.42)
	light.light_energy = 0.28
	light.omni_range = 2.2
	light.position = Vector3(0.0, 0.85, -0.3)
	_visual.add_child(light)

	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.34 * side, 0.62, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.0)
		shoulder.set_meta("rest_z", 0.5 * float(side))
		shoulder.set_meta("phase", PI if side < 0 else 0.0)
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		arm.tube([
			Vector3(0.0, 0.03, 0.0),
			Vector3(0.07 * side, -0.16, -0.01),
			Vector3(0.1 * side, -0.33, -0.05),
		], [Vector2(0.085, 0.09), Vector2(0.077, 0.082), Vector2(0.066, 0.07)], 6, bark_light, true, true, bark)
		arm.loft([
			[-0.25, 0.085, 0.085, 0.09 * side, -0.02],
			[-0.2, 0.092, 0.09, 0.085 * side, -0.015],
			[-0.15, 0.06, 0.06, 0.08 * side, -0.01],
		], 6, bark)
		arm.leaf(Vector3(0.07 * side, -0.23, 0.02), 0.24, 0.14, moss, Vector3(0.25, -(0.4 * side), 0.3))
		for f in 3:
			var fx := (float(f) - 1.0) * 0.055
			arm.spike(Vector3(0.1 * side + fx, -0.35, -0.06), Vector3(0.12 * side + fx * 1.5, -0.85, -0.5), 0.17, 0.034, 5, bark_light, Vector3(0.0, -0.05, -0.03), moss_light)
		arm.spike(Vector3(0.05 * side, -0.3, -0.02), Vector3(-0.2 * side, -0.4, -0.5), 0.12, 0.03, 5, bark, Vector3.ZERO, moss)
		_commit(shoulder, arm, mat)

		var hip := Node3D.new()
		hip.position = Vector3(0.18 * side, 0.28, -0.02)
		hip.set_meta("phase", PI if side > 0 else 0.0)
		hip.set_meta("rest", 0.0)
		_visual.add_child(hip)
		_legs.append(hip)
		var leg := RpgForms.Sculpt.new()
		leg.tube([Vector3(0.0, 0.02, 0.0), Vector3(0.02 * side, -0.11, 0.01), Vector3(0.0, -0.2, 0.01)], [0.095, 0.088, 0.082], 6, bark, true, true, bark_light)
		leg.loft([
			[-0.26, 0.13, 0.17, 0.0, -0.05],
			[-0.22, 0.125, 0.18, 0.0, -0.05],
			[-0.16, 0.085, 0.1, 0.0, -0.01],
		], 7, bark, true, true, 0.0, bark_light)
		for t in 3:
			var tx := (float(t) - 1.0) * 0.07
			leg.spike(Vector3(tx, -0.2, -0.12), Vector3(tx * 1.4, -0.3, -1.0), 0.13, 0.035, 5, bark_light, Vector3(0.0, -0.02, 0.0), moss)
		_commit(hip, leg, mat)

func _build_wolf() -> void:
	_height = 1.2
	_radius = 0.48
	var fur := Color(0.17, 0.26, 0.16)
	var fur_light := Color(0.28, 0.4, 0.22)
	var belly := Color(0.42, 0.5, 0.3)
	var bark := Color(0.28, 0.2, 0.12)
	var claw := Color(0.12, 0.1, 0.08)
	var glow := Color(0.76, 1.0, 0.42)
	var mat := _body_mat(0.26, 0.84)
	var s := RpgForms.Sculpt.new()
	# Lean briar-wolf barrel with a shaggy back.
	s.tube([
		Vector3(0.0, 0.74, 0.54), Vector3(0.0, 0.72, 0.3), Vector3(0.0, 0.7, 0.04),
		Vector3(0.0, 0.72, -0.22), Vector3(0.0, 0.78, -0.46),
	], [Vector2(0.13, 0.14), Vector2(0.19, 0.2), Vector2(0.24, 0.24), Vector2(0.27, 0.28), Vector2(0.25, 0.28)], 7, fur, true, true, fur_light)
	# Pale chest and ruff.
	s.loft([
		[0.5, 0.2, 0.17, 0.0, -0.38], [0.64, 0.27, 0.23, 0.0, -0.42],
		[0.82, 0.24, 0.21, 0.0, -0.42], [0.96, 0.15, 0.13, 0.0, -0.4],
	], 8, belly, true, true, 0.0, belly.lightened(0.08))
	s.tube([Vector3(0.0, 0.84, -0.38), Vector3(0.0, 0.92, -0.54), Vector3(0.0, 0.98, -0.64)], [Vector2(0.21, 0.22), Vector2(0.2, 0.2), Vector2(0.16, 0.16)], 7, fur_light, true, true, belly)
	# Briar tufts down the spine and flanks.
	for i in 6:
		var z := -0.34 + float(i) * 0.15
		var by := 0.97 - 0.04 * absf(float(i) - 2.0)
		var col := bark if i % 2 == 0 else fur_light
		s.spike(Vector3(0.0, by, z), Vector3(0.05 * sin(float(i) * 2.0), 0.62, 0.72), 0.26 + 0.08 * float((i + 1) % 2), 0.06, 5, col, Vector3(0.0, 0.03, 0.08), belly if i % 2 == 0 else bark)
		s.leaf(Vector3(0.15 * (1.0 if i % 2 == 0 else -1.0), by - 0.08, z), 0.24, 0.11, fur_light, Vector3(0.5, 0.4, 0.5))
	# Leafy shoulder mantle.
	for i in 5:
		var ang := -PI * 0.5 + (float(i) - 2.0) * 0.58
		var col := belly if i % 2 == 0 else fur_light
		s.leaf(Vector3(cos(ang) * 0.26, 0.82, sin(ang) * 0.22 + 0.02), 0.36, 0.16, col, Vector3(0.7, 0.0, 0.0))
	_commit(_visual, s, mat)

	# Head: long-muzzled briar wolf.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.96, -0.58)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	hs.tube([
		Vector3(0.0, 0.0, 0.06), Vector3(0.0, -0.01, -0.1), Vector3(0.0, -0.045, -0.26),
		Vector3(0.0, -0.075, -0.4), Vector3(0.0, -0.085, -0.48),
	], [Vector2(0.17, 0.16), Vector2(0.18, 0.165), Vector2(0.12, 0.11), Vector2(0.082, 0.076), Vector2(0.056, 0.05)], 6, fur_light, true, true, belly)
	hs.tube([Vector3(0.0, -0.12, -0.12), Vector3(0.0, -0.14, -0.3), Vector3(0.0, -0.13, -0.44)], [Vector2(0.1, 0.052), Vector2(0.072, 0.042), Vector2(0.042, 0.03)], 5, fur, true, true, fur_light)
	hs.gem(Vector3(0.0, -0.09, -0.5), 0.052, 0.042, 0.04, claw, 5)
	for f in 4:
		var fx := (float(f) - 1.5) * 0.036
		hs.spike(Vector3(fx, -0.115, -0.4), Vector3(0.0, -1.0, -0.15), 0.09, 0.02, 4, Color(0.86, 0.84, 0.7))
	for side in [-1, 1]:
		# Tall swept ears with leafy inner tufts.
		hs.loft([
			[-0.02, 0.085, 0.06, 0.12 * side, 0.02],
			[0.12, 0.07, 0.05, 0.15 * side, 0.03],
			[0.3, 0.024, 0.02, 0.19 * side, 0.05],
		], 5, fur, true, true, 0.0, fur_light)
		hs.leaf(Vector3(0.14 * side, 0.05, -0.04), 0.2, 0.09, belly, Vector3(0.2, 0.4 * side, -0.3))
		# Cheek ruff and branch antler nubs.
		hs.leaf(Vector3(0.14 * side, -0.04, -0.04), 0.26, 0.12, belly, Vector3(0.9, 0.5 * side, 0.5))
		hs.tube([
			Vector3(0.11 * side, 0.1, 0.02), Vector3(0.22 * side, 0.22, 0.06), Vector3(0.28 * side, 0.38, 0.1),
		], [0.04, 0.03, 0.008], 5, bark, true, true, fur_light)
		hs.tube([Vector3(0.2 * side, 0.19, 0.05), Vector3(0.12 * side, 0.32, 0.06)], [0.026, 0.008], 5, bark, true, true, bark)
	_commit(_head, hs, mat)
	var glow_mat := _emit_mat(glow, 1.4)
	_eye_pair(_head, glow_mat, Vector3(0.0, 0.01, -0.285), 0.09, 0.06, 0.036, 0.34)

	# Bushy tail.
	_tail = Node3D.new()
	_tail.position = Vector3(0.0, 0.94, 0.46)
	_visual.add_child(_tail)
	var ts := RpgForms.Sculpt.new()
	ts.tube([
		Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.05, 0.16), Vector3(0.0, 0.12, 0.32),
		Vector3(0.0, 0.22, 0.44), Vector3(0.0, 0.32, 0.5),
	], [Vector2(0.075, 0.08), Vector2(0.1, 0.105), Vector2(0.11, 0.115), Vector2(0.08, 0.085), Vector2(0.02, 0.02)], 6, fur, true, true, fur_light)
	for i in 3:
		ts.leaf(Vector3(0.05 * (1.0 if i % 2 == 0 else -1.0), 0.1 + 0.07 * float(i), 0.26 + 0.075 * float(i)), 0.28, 0.13, belly if i % 2 == 0 else fur_light, Vector3(0.75, 0.6, 0.5))
	_commit(_tail, ts, mat)

	for side in [-1, 1]:
		for front in [-1, 1]:
			var hip := Node3D.new()
			hip.position = Vector3(0.2 * float(side), 0.7, 0.32 * float(front))
			hip.set_meta("phase", 0.0 if float(front) * float(side) > 0.0 else PI)
			hip.set_meta("rest", 0.08 * float(front))
			_visual.add_child(hip)
			_legs.append(hip)
			var leg := RpgForms.Sculpt.new()
			_canine_leg(leg, float(side), float(front), fur, fur_light, belly, claw)
			_commit(hip, leg, mat)
	var light := OmniLight3D.new()
	light.light_color = Color(0.66, 0.94, 0.42)
	light.light_energy = 0.35
	light.omni_range = 2.4
	light.position = Vector3(0.0, 0.9, -0.7)
	_visual.add_child(light)

## Jointed canine leg shared by the briar wolf and ember hound. The hip pivot
## sits at the shoulder, so the limb hangs down to a planted paw at ground level.
func _canine_leg(leg: RpgForms.Sculpt, side: float, front: float, base: Color, light: Color, paw: Color, claw: Color) -> void:
	var bend := -0.04 if front < 0.0 else 0.12
	leg.tube([
		Vector3(0.01 * side, 0.03, 0.0),
		Vector3(0.03 * side, -0.14, 0.02 + bend * 0.3),
		Vector3(0.02 * side, -0.3, bend * 0.6),
		Vector3(0.0, -0.46, bend * 0.2),
		Vector3(0.0, -0.6, -0.04),
	], [Vector2(0.13, 0.14), Vector2(0.105, 0.115), Vector2(0.08, 0.085), Vector2(0.06, 0.062), Vector2(0.064, 0.06)], 6, base, true, true, light)
	# Haunch shag.
	leg.leaf(Vector3(0.06 * side, -0.08, 0.04), 0.3, 0.15, light, Vector3(0.5, 0.3 * side, 0.4))
	# Paw with splayed toes.
	leg.loft([
		[-0.68, 0.075, 0.11, 0.0, -0.07],
		[-0.62, 0.085, 0.12, 0.0, -0.07],
		[-0.54, 0.06, 0.07, 0.0, -0.03],
	], 7, base, true, true, 0.0, paw)
	for t in 3:
		var tx := (float(t) - 1.0) * 0.055
		leg.spike(Vector3(tx, -0.65, -0.15), Vector3(tx * 0.7, -0.75, -1.0), 0.11, 0.026, 4, claw, Vector3(0.0, -0.02, 0.0), paw)
	leg.spike(Vector3(0.04 * side, -0.4, 0.05), Vector3(0.35 * side, 0.4, 0.75), 0.14, 0.035, 4, light, Vector3.ZERO, paw)

func _build_wisp() -> void:
	_height = 1.7
	_radius = 0.4
	var teal := Color(0.3, 0.72, 0.58)
	var teal_light := Color(0.5, 0.92, 0.75)
	var lime := Color(0.74, 1.0, 0.42)
	var bone := Color(0.86, 0.9, 0.8)
	var bone_dark := Color(0.65, 0.72, 0.6)
	var mask_ink := Color(0.12, 0.26, 0.24)
	var glow := Color(0.5, 1.0, 0.78)
	var mat := _body_mat(0.26)
	var s := RpgForms.Sculpt.new()
	# Foxfire streamers trailing below and behind the spirit.
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.3
		var sx := cos(a) * 0.18
		var sz := sin(a) * 0.14 + 0.05
		s.tube([
			Vector3(sx, 1.08, sz),
			Vector3(sx * 1.45 + sin(a) * 0.05, 0.88, sz * 1.4),
			Vector3(sx * 1.8 + sin(a + 1.2) * 0.12, 0.64, sz * 1.7 + cos(a) * 0.05),
			Vector3(sx * 2.1 + sin(a + 2.0) * 0.16, 0.38, sz * 1.9),
		], [Vector2(0.065, 0.045), Vector2(0.058, 0.038), Vector2(0.042, 0.03), Vector2(0.008, 0.008)], 5, teal, true, true, lime)
	# Two long whisker-ribbons curling up from the cheeks.
	for side in [-1, 1]:
		s.tube([
			Vector3(0.22 * side, 1.16, -0.16),
			Vector3(0.4 * side, 1.22, -0.12),
			Vector3(0.52 * side, 1.38, -0.02),
			Vector3(0.56 * side, 1.58, 0.08),
		], [Vector2(0.045, 0.045), Vector2(0.04, 0.036), Vector2(0.025, 0.025), Vector2(0.006, 0.006)], 5, teal_light, true, true, lime)
		# Leaf-like ear tufts framing the mask.
		s.leaf(Vector3(0.27 * side, 1.55, -0.06), 0.34, 0.14, teal, Vector3(0.15, 0.35 * side, -0.4 * side))
	# The fox mask: bone-white with teal markings and tall ears.
	s.push(RpgForms.xf(Vector3(0.0, 1.3, -0.2)))
	s.slab(PackedVector2Array([
		Vector2(0.0, -0.3), Vector2(0.1, -0.23), Vector2(0.19, -0.08), Vector2(0.22, 0.06),
		Vector2(0.27, 0.2), Vector2(0.35, 0.46), Vector2(0.14, 0.27), Vector2(0.0, 0.17),
		Vector2(-0.14, 0.27), Vector2(-0.35, 0.46), Vector2(-0.27, 0.2), Vector2(-0.22, 0.06),
		Vector2(-0.19, -0.08), Vector2(-0.1, -0.23),
	]), 0.09, bone, 0.035, bone_dark)
	s.pop()
	# Teal lacquer markings.
	_diamond_plate(s, Vector3(0.0, 1.37, -0.295), 0.05, 0.095, 0.018, teal_light)
	_diamond_plate(s, Vector3(0.0, 1.16, -0.298), 0.032, 0.06, 0.018, teal)
	for side in [-1, 1]:
		_diamond_plate(s, Vector3(0.245 * side, 1.6, -0.272), 0.045, 0.085, 0.018, teal)
		_diamond_plate(s, Vector3(0.125 * side, 1.2, -0.292), 0.026, 0.06, 0.018, teal)
		_diamond_plate(s, Vector3(0.19 * side, 1.29, -0.288), 0.035, 0.022, 0.016, mask_ink)
	_commit(_visual, s, mat)
	# Glowing fox eyes and a nose-spark.
	var es := RpgForms.Sculpt.new()
	_eye_gem(es, Vector3(-0.105, 1.33, -0.307), 0.085, 0.038, -0.32)
	_eye_gem(es, Vector3(0.105, 1.33, -0.307), 0.085, 0.038, 0.32)
	es.gem(Vector3(0.0, 1.16, -0.31), 0.028, 0.022, 0.02, Color.WHITE, 4)
	_commit(_visual, es, _emit_mat(glow, 1.45), false)
	# Core flame: tracked so the bolt charge can pulse it.
	var core := MeshInstance3D.new()
	var core_mesh := RpgForms.flame_mesh(1.0, 0.62, 3, Vector3(0.0, 0.0, 0.18))
	core.mesh = core_mesh
	core.material_override = _emit_mat(glow, 1.5)
	core.position = Vector3(0.0, 0.86, 0.04)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(core)
	_orb_meshes.append(core)
	var halo := MeshInstance3D.new()
	halo.mesh = RpgForms.flame_mesh(1.35, 0.92, 3, Vector3(0.0, 0.0, 0.22))
	halo.material_override = _emit_mat(Color(0.35, 0.92, 0.7), 0.55, 0.35, true)
	halo.position = Vector3(0.0, 0.76, 0.08)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(halo)
	_orb_meshes.append(halo)
	# Drifting firefly sparks.
	var sparks := RpgForms.Sculpt.new()
	for i in 6:
		var ang := float(i) * 2.1
		var c := Vector3(cos(ang) * 0.48, 1.2 + sin(float(i) * 1.7) * 0.34, sin(ang) * 0.44 + 0.06)
		sparks.push(RpgForms.xf(c, Vector3(0.4, float(i), 0.5)))
		sparks.gem(Vector3.ZERO, 0.04, 0.085, 0.04, Color.WHITE, 4, Color.WHITE, 0.03)
		sparks.pop()
	_commit(_visual, sparks, _emit_mat(lime, 1.15), false)
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.72)
	light.light_energy = 1.2
	light.omni_range = 3.4
	light.position = Vector3(0.0, 1.25, 0.0)
	_visual.add_child(light)

func _build_warden() -> void:
	_height = 2.55
	_radius = 0.72
	var knight := variant == "grave_knight"
	var bark := Color(0.2, 0.25, 0.29) if knight else Color(0.2, 0.15, 0.1)
	var bark_light := Color(0.42, 0.47, 0.53) if knight else Color(0.33, 0.26, 0.16)
	var moss := Color(0.27, 0.35, 0.36) if knight else Color(0.32, 0.43, 0.21)
	var moss_light := Color(0.54, 0.63, 0.7) if knight else Color(0.48, 0.6, 0.28)
	var cloak := Color(0.12, 0.13, 0.18) if knight else Color(0.16, 0.22, 0.13)
	var cloak_light := Color(0.2, 0.22, 0.3) if knight else Color(0.24, 0.33, 0.18)
	var trim := Color(0.62, 0.7, 0.82) if knight else Color(0.58, 0.48, 0.27)
	var glow := Color(0.68, 0.84, 1.0) if knight else Color(1.0, 0.45, 0.2)
	var mat := _body_mat(0.26, 0.86)
	var s := RpgForms.Sculpt.new()
	# Trunk torso with broad shoulders.
	s.loft([
		[0.58, 0.42, 0.34, 0.0, 0.02],
		[0.92, 0.36, 0.3, 0.0, 0.02],
		[1.3, 0.34, 0.27, 0.0, 0.0],
		[1.62, 0.44, 0.33, 0.0, -0.01],
		[1.92, 0.58, 0.4, 0.0, -0.02],
		[2.1, 0.4, 0.32, 0.0, 0.0],
	], 11, bark, true, true, 0.0, bark_light)
	# Layered bark breastplate and abdominal lames.
	_plate(s, Vector3(0.0, 1.72, -0.35), PackedVector2Array([
		Vector2(0.0, -0.36), Vector2(0.24, -0.18), Vector2(0.3, 0.1), Vector2(0.18, 0.32),
		Vector2(0.0, 0.38), Vector2(-0.18, 0.32), Vector2(-0.3, 0.1), Vector2(-0.24, -0.18),
	]), 0.09, bark_light, 0.05, bark)
	_plate(s, Vector3(0.0, 1.27, -0.31), PackedVector2Array([
		Vector2(-0.23, -0.16), Vector2(0.23, -0.16), Vector2(0.27, 0.1), Vector2(0.0, 0.18), Vector2(-0.27, 0.1),
	]), 0.075, bark, 0.035, bark.darkened(0.2))
	_plate(s, Vector3(0.0, 0.98, -0.27), PackedVector2Array([
		Vector2(-0.2, -0.13), Vector2(0.2, -0.13), Vector2(0.24, 0.1), Vector2(0.0, 0.16), Vector2(-0.24, 0.1),
	]), 0.07, bark_light, 0.03, bark)
	# A carved heart-knot emblem between the plates.
	_diamond_plate(s, Vector3(0.0, 1.74, -0.415), 0.075, 0.115, 0.03, trim)
	_diamond_plate(s, Vector3(0.0, 1.26, -0.36), 0.055, 0.085, 0.026, trim)
	# Overlapping bark tassets around the waist.
	_ragged_skirt(s, 1.18, 0.4, 0.31, 9, 0.62, 0.3, bark, bark_light, 0.45, 0.14, 2.2, 0.0)
	# A mossy tattered mantle hanging from the shoulders at the back.
	_ragged_skirt(s, 2.04, 0.5, 0.37, 9, 1.1, 0.4, cloak, cloak_light, 1.35, 0.16, 0.8, 0.04)
	# Leaf mantle collar over the shoulders.
	for i in 9:
		var ang := TAU * float(i) / 9.0 + 0.15
		if absf(angle_difference(ang, -PI * 0.5)) < 0.42:
			continue
		var yaw := -(ang + PI * 0.5)
		var col := moss if i % 2 == 0 else moss_light
		s.leaf(Vector3(cos(ang) * 0.5, 1.96 + 0.04 * sin(float(i) * 1.6), sin(ang) * 0.36 - 0.02), 0.44 + 0.06 * float(i % 3), 0.25, col, Vector3(0.7, yaw, 0.16 * sin(float(i) * 2.0)))
	# Twisted thorn growths erupting from the back and shoulders.
	for side in [-1, 1]:
		s.spike(Vector3(0.34 * side, 1.96, 0.24), Vector3(0.45 * side, 1.0, 0.55), 0.58, 0.085, 5, moss, Vector3(0.08 * side, 0.12, 0.16), moss_light)
		s.spike(Vector3(0.24 * side, 1.86, 0.3), Vector3(0.15 * side, 1.0, 0.7), 0.46, 0.07, 5, bark_light, Vector3(0.0, 0.1, 0.12), moss)
		s.spike(Vector3(0.46 * side, 1.22, 0.12), Vector3(0.6 * side, 0.2, 0.5), 0.34, 0.06, 5, moss, Vector3(0.05 * side, -0.05, 0.05), moss_light)
	_commit(_visual, s, mat)

	# Head: antlered bark helm.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 2.38, -0.06)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	hs.loft([
		[-0.02, 0.13, 0.14, 0.0, -0.01],
		[0.08, 0.19, 0.18, 0.0, -0.02],
		[0.2, 0.17, 0.16, 0.0, 0.0],
		[0.28, 0.1, 0.1, 0.0, 0.04],
	], 9, bark, true, true, 0.0, bark_light)
	# Long carved mask / visor.
	_plate(hs, Vector3(0.0, 0.08, -0.175), PackedVector2Array([
		Vector2(-0.14, 0.09), Vector2(0.14, 0.09), Vector2(0.12, -0.02), Vector2(0.06, -0.13),
		Vector2(0.0, -0.17), Vector2(-0.06, -0.13), Vector2(-0.12, -0.02),
	]), 0.07, bark_light, 0.03, bark)
	_plate(hs, Vector3(0.0, 0.2, -0.15), PackedVector2Array([
		Vector2(-0.17, 0.025), Vector2(-0.1, -0.035), Vector2(0.0, -0.05), Vector2(0.1, -0.035), Vector2(0.17, 0.025),
		Vector2(0.1, 0.055), Vector2(0.0, 0.04), Vector2(-0.1, 0.055),
	]), 0.06, trim, 0.02, bark)
	for side in [-1, 1]:
		# Dark visor slits.
		_diamond_plate(hs, Vector3(0.1 * side, 0.05, -0.215), 0.045, 0.018, 0.015, bark.darkened(0.35))
		# Branching antler crown; iron-capped on the grave knight.
		var tip_col := trim if knight else moss_light
		hs.tube([
			Vector3(0.11 * side, 0.22, 0.0),
			Vector3(0.24 * side, 0.37, 0.02),
			Vector3(0.36 * side, 0.56, 0.04),
			Vector3(0.44 * side, 0.76, 0.02),
			Vector3(0.48 * side, 0.92, -0.05),
		], [0.058, 0.05, 0.038, 0.024, 0.008], 5, bark_light if knight else bark, true, true, tip_col)
		hs.tube([
			Vector3(0.24 * side, 0.37, 0.02),
			Vector3(0.13 * side, 0.58, -0.04),
			Vector3(0.1 * side, 0.76, -0.1),
		], [0.036, 0.026, 0.008], 5, bark_light, true, true, tip_col)
		hs.tube([
			Vector3(0.36 * side, 0.56, 0.04),
			Vector3(0.56 * side, 0.66, 0.0),
			Vector3(0.68 * side, 0.8, -0.04),
		], [0.03, 0.022, 0.008], 5, bark_light, true, true, tip_col)
		# Moss / frost beard hanging from the jaw.
		hs.leaf(Vector3(0.055 * side, -0.07, -0.13), 0.26, 0.11, moss_light if knight else moss, Vector3(2.75, 0.25 * side, 0.15 * side))
		hs.leaf(Vector3(0.14 * side, -0.01, -0.06), 0.22, 0.1, moss, Vector3(2.5, -0.5 * side, 0.4 * side))
	_commit(_head, hs, mat)
	var eye_mat := _emit_mat(glow, 1.35)
	_eye_pair(_head, eye_mat, Vector3(0.0, 0.075, -0.24), 0.105, 0.065, 0.03, 0.2)
	var core_s := RpgForms.Sculpt.new()
	core_s.gem(Vector3(0.0, 1.74, -0.46), 0.045, 0.085, 0.03, Color.WHITE, 4)
	core_s.gem(Vector3(0.0, 1.26, -0.42), 0.035, 0.06, 0.025, Color.WHITE, 4)
	_commit(_visual, core_s, eye_mat, false)

	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.58 * side, 2.0, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.12)
		shoulder.set_meta("rest_z", 0.16 * float(side))
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		# Layered pauldron dome with upturned thorns.
		arm.loft([
			[-0.12, 0.2, 0.21, 0.04 * side, 0.0],
			[0.02, 0.27, 0.25, 0.05 * side, 0.0],
			[0.16, 0.21, 0.2, 0.05 * side, 0.01],
			[0.26, 0.09, 0.09, 0.04 * side, 0.03],
		], 8, bark_light, true, true, 0.0, moss if knight else bark)
		_plate(arm, Vector3(0.12 * side, 0.02, -0.17), PackedVector2Array([
			Vector2(-0.17, 0.06), Vector2(0.13, 0.14), Vector2(0.21, 0.0), Vector2(0.08, -0.13), Vector2(-0.14, -0.08),
		]), 0.06, trim, 0.03, bark)
		arm.spike(Vector3(0.16 * side, 0.2, 0.02), Vector3(0.5 * side, 1.0, 0.25), 0.34, 0.06, 5, moss if knight else bark_light, Vector3(0.04 * side, 0.05, 0.02), trim if knight else moss_light)
		arm.spike(Vector3(0.02 * side, 0.24, 0.08), Vector3(0.1 * side, 1.0, 0.4), 0.26, 0.05, 5, moss, Vector3.ZERO, moss_light)
		# Upper arm.
		arm.tube([
			Vector3(0.02 * side, -0.06, 0.0),
			Vector3(0.06 * side, -0.28, 0.01),
			Vector3(0.07 * side, -0.5, -0.02),
		], [Vector2(0.14, 0.14), Vector2(0.12, 0.12), Vector2(0.115, 0.115)], 7, bark, true, true, bark_light)
		arm.spike(Vector3(0.12 * side, -0.46, 0.06), Vector3(0.7 * side, -0.1, 0.7), 0.22, 0.05, 5, bark_light, Vector3.ZERO, moss_light)
		# Bark-wrapped forearm.
		arm.tube([
			Vector3(0.07 * side, -0.5, -0.02),
			Vector3(0.09 * side, -0.72, -0.07),
			Vector3(0.1 * side, -0.96, -0.11),
		], [Vector2(0.115, 0.12), Vector2(0.14, 0.135), Vector2(0.155, 0.145)], 7, bark_light, true, true, bark)
		arm.loft([
			[-0.62, 0.155, 0.15, 0.085 * side, -0.045],
			[-0.58, 0.16, 0.155, 0.083 * side, -0.04],
			[-0.54, 0.14, 0.135, 0.08 * side, -0.035],
		], 7, trim)
		# Gnarled fist and long scythe-claws.
		arm.loft([
			[-1.14, 0.14, 0.13, 0.1 * side, -0.11],
			[-1.05, 0.17, 0.155, 0.1 * side, -0.11],
			[-0.94, 0.15, 0.14, 0.095 * side, -0.1],
		], 7, bark, true, true, 0.0, bark_light)
		for f in 4:
			var fx := (float(f) - 1.5) * 0.065
			var flen := 0.48 - 0.05 * absf(float(f) - 1.0)
			arm.spike(Vector3(0.1 * side + fx, -1.14, -0.16), Vector3(fx * 0.8 + 0.12 * side, -1.0, -0.55), flen, 0.062, 5, bark_light, Vector3(0.0, -0.06, -0.16), trim if knight else moss_light)
		arm.spike(Vector3(0.02 * side, -1.04, -0.08), Vector3(-0.4 * side, -0.5, -0.8), 0.34, 0.055, 5, bark, Vector3(0.0, -0.04, -0.08), moss_light)
		_commit(shoulder, arm, mat)

		var hip := Node3D.new()
		hip.position = Vector3(0.28 * side, 0.62, -0.04)
		hip.set_meta("phase", 0.0 if side < 0 else PI)
		hip.set_meta("rest", 0.0)
		_visual.add_child(hip)
		_legs.append(hip)
		var leg := RpgForms.Sculpt.new()
		leg.tube([
			Vector3(0.0, 0.02, 0.0),
			Vector3(0.02 * side, -0.22, 0.02),
			Vector3(0.0, -0.42, 0.0),
		], [Vector2(0.17, 0.16), Vector2(0.15, 0.145), Vector2(0.125, 0.12)], 7, bark, true, true, bark_light)
		leg.leaf(Vector3(0.04 * side, -0.32, -0.1), 0.3, 0.16, moss, Vector3(0.3, -0.2 * side, 0.2))
		leg.tube([
			Vector3(0.0, -0.4, 0.0),
			Vector3(0.0, -0.5, 0.01),
		], [Vector2(0.135, 0.13), Vector2(0.145, 0.14)], 7, bark_light, true, true, bark)
		# Root-foot stump with clawed toes.
		leg.loft([
			[-0.6, 0.19, 0.27, 0.0, -0.07],
			[-0.54, 0.2, 0.28, 0.0, -0.07],
			[-0.46, 0.14, 0.17, 0.0, -0.02],
		], 8, bark, true, true, 0.0, bark_light)
		for t in 3:
			var tx := (float(t) - 1.0) * 0.1
			leg.spike(Vector3(tx, -0.55, -0.26), Vector3(tx * 0.8, -0.22, -1.0), 0.19, 0.05, 5, bark_light, Vector3(0.0, -0.02, 0.0), trim if knight else moss_light)
		_commit(hip, leg, mat)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.78, 1.0) if knight else Color(1.0, 0.4, 0.2)
	light.light_energy = 0.7
	light.omni_range = 4.0
	light.position = Vector3(0.0, 2.1, -0.4)
	_visual.add_child(light)

func _build_ember_hound() -> void:
	_height = 1.2
	_radius = 0.48
	var char := Color(0.13, 0.08, 0.065)
	var char_light := Color(0.24, 0.14, 0.095)
	var ash := Color(0.36, 0.26, 0.2)
	var ember := Color(1.0, 0.42, 0.12)
	var ember_hot := Color(1.0, 0.72, 0.3)
	var claw := Color(0.16, 0.11, 0.09)
	var mat := _body_mat(0.26, 0.82)
	var s := RpgForms.Sculpt.new()
	# Lean charred barrel.
	s.tube([
		Vector3(0.0, 0.72, 0.52),
		Vector3(0.0, 0.7, 0.28),
		Vector3(0.0, 0.68, 0.04),
		Vector3(0.0, 0.7, -0.22),
		Vector3(0.0, 0.76, -0.46),
	], [Vector2(0.12, 0.13), Vector2(0.18, 0.19), Vector2(0.23, 0.23), Vector2(0.26, 0.27), Vector2(0.24, 0.27)], 7, char, true, true, char_light)
	# Ashen chest and exposed rib ridges.
	s.loft([
		[0.5, 0.19, 0.17, 0.0, -0.37], [0.62, 0.25, 0.22, 0.0, -0.4],
		[0.8, 0.23, 0.2, 0.0, -0.4], [0.94, 0.14, 0.12, 0.0, -0.38],
	], 8, char_light, true, true, 0.0, ash)
	s.tube([Vector3(0.0, 0.8, -0.38), Vector3(0.0, 0.88, -0.52), Vector3(0.0, 0.94, -0.62)], [Vector2(0.2, 0.21), Vector2(0.19, 0.19), Vector2(0.15, 0.15)], 7, char_light, true, true, ash)
	# Charred dorsal spines.
	for i in 6:
		var z := -0.32 + float(i) * 0.15
		var base_y := 0.95 - 0.05 * absf(float(i) - 2.0)
		s.spike(Vector3(0.0, base_y, z), Vector3(0.05 * sin(float(i) * 2.0), 0.8, 0.6), 0.24 + 0.08 * float((i + 1) % 2), 0.06, 5, char_light, Vector3(0.0, 0.04, 0.1), ash)
	# Ember cracks across the flanks.
	for side in [-1, 1]:
		s.tube([
			Vector3(0.21 * side, 0.8, 0.36),
			Vector3(0.27 * side, 0.7, 0.14),
			Vector3(0.3 * side, 0.62, -0.06),
			Vector3(0.25 * side, 0.68, -0.3),
		], [0.03, 0.035, 0.03, 0.018], 5, char_light, true, true, ember.darkened(0.3))
	_commit(_visual, s, mat)

	# Head.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.94, -0.58)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	hs.tube([
		Vector3(0.0, 0.0, 0.06), Vector3(0.0, -0.01, -0.1), Vector3(0.0, -0.045, -0.26),
		Vector3(0.0, -0.075, -0.4), Vector3(0.0, -0.085, -0.48),
	], [Vector2(0.16, 0.15), Vector2(0.17, 0.155), Vector2(0.115, 0.105), Vector2(0.08, 0.075), Vector2(0.055, 0.05)], 6, char_light, true, true, ash)
	hs.tube([Vector3(0.0, -0.12, -0.12), Vector3(0.0, -0.14, -0.3), Vector3(0.0, -0.13, -0.43)], [Vector2(0.095, 0.05), Vector2(0.07, 0.04), Vector2(0.042, 0.03)], 5, char, true, true, char_light)
	hs.gem(Vector3(0.0, -0.09, -0.5), 0.05, 0.04, 0.04, char, 5)
	for f in 4:
		var fx := (float(f) - 1.5) * 0.035
		hs.spike(Vector3(fx, -0.115, -0.4), Vector3(0.0, -1.0, -0.15), 0.085, 0.02, 4, ember_hot)
	for side in [-1, 1]:
		# Swept-back hellish horns.
		hs.tube([
			Vector3(0.1 * side, 0.11, -0.02), Vector3(0.19 * side, 0.26, 0.02),
			Vector3(0.24 * side, 0.4, 0.1), Vector3(0.22 * side, 0.5, 0.2),
		], [0.06, 0.05, 0.035, 0.008], 5, char, true, true, ash)
		hs.tube([
			Vector3(0.14 * side, 0.06, 0.02), Vector3(0.25 * side, 0.15, 0.1), Vector3(0.3 * side, 0.24, 0.18),
		], [0.04, 0.028, 0.008], 5, char_light, true, true, char)
		hs.spike(Vector3(0.12 * side, 0.14, -0.02), Vector3(0.25 * side, 1.0, -0.2), 0.19, 0.045, 5, char, Vector3(0.03 * side, 0.02, 0.03), ember.darkened(0.2))
	_commit(_head, hs, mat)
	var glow_mat := _emit_mat(ember, 1.35)
	_eye_pair(_head, glow_mat, Vector3(0.0, 0.01, -0.285), 0.085, 0.055, 0.034, 0.3)
	# Glowing throat and spine cracks.
	var es := RpgForms.Sculpt.new()
	es.tube([Vector3(0.0, 0.76, -0.55), Vector3(0.0, 0.64, -0.6), Vector3(0.0, 0.5, -0.5)], [0.022, 0.026, 0.018], 5, Color.WHITE)
	for i in 4:
		es.tube([Vector3(0.0, 0.5, -0.4), Vector3(0.0, 0.54 - float(i) * 0.07, -0.56)], [0.018, 0.014], 4, Color.WHITE)
		es.tube([Vector3(0.0, 0.52 - float(i) * 0.1, -0.3), Vector3(0.0, 0.5 - float(i) * 0.11, 0.0 + float(i) * 0.15)], [0.02, 0.014], 4, Color.WHITE)
	_commit(_visual, es, glow_mat, false)
	# Burning mane flames crowning the neck and spine.
	var mane := RpgForms.Sculpt.new()
	for i in 5:
		var z := -0.5 + float(i) * 0.16
		var base_y := 0.98 - 0.03 * absf(float(i) - 1.0)
		mane.flame(Vector3((float(i % 2) - 0.5) * 0.08, base_y, z), 0.3 + 0.08 * float((i + 1) % 3), 0.2, Color.WHITE, Color.WHITE, 2, Vector3(0.0, 0.0, 0.1))
	_commit(_visual, mane, _emit_mat(ember, 1.25), false)

	# Tail with a flame tuft.
	_tail = Node3D.new()
	_tail.position = Vector3(0.0, 0.96, 0.46)
	_visual.add_child(_tail)
	var ts := RpgForms.Sculpt.new()
	ts.tube([
		Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.06, 0.16), Vector3(0.0, 0.14, 0.32),
		Vector3(0.0, 0.26, 0.42), Vector3(0.0, 0.4, 0.48),
	], [Vector2(0.07, 0.075), Vector2(0.065, 0.07), Vector2(0.05, 0.055), Vector2(0.03, 0.035), Vector2(0.008, 0.008)], 5, char, true, true, char_light)
	for i in 2:
		ts.spike(Vector3(0.0, 0.12 + 0.12 * float(i), 0.26 + 0.1 * float(i)), Vector3(0.0, 0.8, 0.6), 0.18, 0.04, 5, char_light, Vector3.ZERO, ash)
	_commit(_tail, ts, mat)
	var tf := RpgForms.Sculpt.new()
	tf.flame(Vector3(0.0, 0.3, 0.44), 0.42, 0.24, Color.WHITE, Color.WHITE, 2, Vector3(0.0, 0.0, 0.12))
	_commit(_tail, tf, glow_mat, false)

	for side in [-1, 1]:
		for front in [-1, 1]:
			var hip := Node3D.new()
			hip.position = Vector3(0.2 * float(side), 0.68, 0.3 * float(front))
			hip.set_meta("phase", 0.0 if float(front) * float(side) > 0.0 else PI)
			hip.set_meta("rest", 0.08 * float(front))
			_visual.add_child(hip)
			_legs.append(hip)
			var leg := RpgForms.Sculpt.new()
			_canine_leg(leg, float(side), float(front), char, char_light, ash, claw)
			_commit(hip, leg, mat)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.2)
	light.light_energy = 0.5
	light.omni_range = 2.6
	light.position = Vector3(0.0, 0.9, -0.7)
	_visual.add_child(light)

func _build_cinder_imp() -> void:
	_height = 1.15
	_radius = 0.38
	var skin := Color(0.36, 0.15, 0.1)
	var skin_light := Color(0.56, 0.24, 0.12)
	var char := Color(0.15, 0.08, 0.07)
	var horn := Color(0.28, 0.2, 0.16)
	var horn_light := Color(0.52, 0.42, 0.32)
	var ember := Color(1.0, 0.45, 0.18)
	var ember_hot := Color(1.0, 0.78, 0.36)
	var mat := _body_mat(0.26, 0.82)
	var s := RpgForms.Sculpt.new()
	# Compact pot-bellied imp torso.
	s.loft([
		[0.68, 0.1, 0.1, 0.0, 0.02],
		[0.82, 0.19, 0.16, 0.0, 0.02],
		[0.98, 0.23, 0.19, 0.0, 0.0],
		[1.12, 0.2, 0.16, 0.0, -0.01],
		[1.22, 0.13, 0.12, 0.0, 0.0],
	], 8, skin, true, true, 0.0, skin_light)
	# Belly plate and smouldering cracks.
	_plate(s, Vector3(0.0, 0.92, -0.18), PackedVector2Array([
		Vector2(-0.12, -0.1), Vector2(0.12, -0.1), Vector2(0.15, 0.06), Vector2(0.0, 0.13), Vector2(-0.15, 0.06),
	]), 0.05, ember_hot.darkened(0.25), 0.02, skin)
	# Bat wings swept back from the shoulder blades.
	for side in [-1, 1]:
		var wx := 0.12 * float(side)
		var wy := 1.08
		var wz := 0.12
		var pts := [
			Vector3(0.0, 0.0, 0.0), Vector3(0.3 * side, 0.34, 0.14), Vector3(0.62 * side, 0.42, 0.22),
			Vector3(0.82 * side, 0.22, 0.28), Vector3(0.64 * side, 0.06, 0.24), Vector3(0.7 * side, -0.16, 0.28),
			Vector3(0.46 * side, -0.08, 0.2), Vector3(0.48 * side, -0.38, 0.24), Vector3(0.26 * side, -0.2, 0.14),
			Vector3(0.2 * side, -0.44, 0.14), Vector3(0.02 * side, -0.18, 0.04),
		]
		# Build the wing sail from bat-wing triangles around the shoulder.
		var cols := [skin.darkened(0.2), char.darkened(0.05), char, char.darkened(0.1)]
		for k in range(1, pts.size() - 1):
			var p0: Vector3 = pts[0] + Vector3(wx, wy, wz)
			var pa: Vector3 = pts[k] + Vector3(wx, wy, wz)
			var pb: Vector3 = pts[k + 1] + Vector3(wx, wy, wz)
			var outward := Vector3(0.0, 0.35, 0.9)
			if side < 0:
				outward.x = 0.0
			var i0 := s.v(p0, cols[0])
			var ia := s.v(pa, cols[min(k, cols.size() - 1)])
			var ib := s.v(pb, cols[min(k + 1, cols.size() - 1) + 0])
			s.face(i0, p0, ia, pa, ib, pb, outward)
			# Back side so wings read from both angles.
			var j0 := s.v(p0, cols[0].darkened(0.2))
			var ja := s.v(pa, cols[min(k, cols.size() - 1)].darkened(0.2))
			var jb := s.v(pb, cols[min(k + 1, cols.size() - 1)].darkened(0.2))
			s.face(j0, p0, jb, pb, ja, pa, -outward)
		# Wing arms and finger spars.
		var base := Vector3(wx, wy, wz)
		s.tube([base, base + Vector3(0.3 * side, 0.34, 0.14), base + Vector3(0.62 * side, 0.42, 0.22)], [0.045, 0.036, 0.02], 5, horn, true, true, horn_light)
		s.tube([base + Vector3(0.22 * side, 0.24, 0.1), base + Vector3(0.46 * side, -0.08, 0.2), base + Vector3(0.48 * side, -0.38, 0.24)], [0.04, 0.03, 0.012], 5, horn, true, true, horn_light)
		s.tube([base + Vector3(0.14 * side, 0.14, 0.06), base + Vector3(0.2 * side, -0.44, 0.14)], [0.035, 0.01], 5, horn, true, true, horn_light)
		# A hooked wing thumb claw.
		s.spike(base + Vector3(0.08 * side, 0.08, 0.06), Vector3(0.45 * side, 0.75, 0.25), 0.18, 0.035, 5, horn_light, Vector3.ZERO, ember_hot)
	# Tail: a curling ember-tipped whip.
	_tail = Node3D.new()
	_tail.position = Vector3(0.0, 0.72, 0.12)
	_visual.add_child(_tail)
	var ts := RpgForms.Sculpt.new()
	ts.tube([
		Vector3(0.0, 0.0, 0.0), Vector3(0.02, -0.12, 0.14), Vector3(0.06, -0.26, 0.24),
		Vector3(0.12, -0.4, 0.28), Vector3(0.16, -0.52, 0.24),
	], [0.055, 0.045, 0.034, 0.024, 0.01], 5, skin, true, true, char)
	ts.spike(Vector3(0.12, -0.4, 0.28), Vector3(0.3, -0.7, 0.2), 0.16, 0.035, 5, char, Vector3.ZERO, ember_hot)
	_commit(_tail, ts, mat)
	var tail_flame := RpgForms.Sculpt.new()
	tail_flame.flame(Vector3(0.16, -0.52, 0.24), 0.3, 0.16, Color.WHITE, Color.WHITE, 2)
	_commit(_tail, tail_flame, _emit_mat(ember, 1.25), false)
	_commit(_visual, s, mat)

	# Head: horned, grinning imp.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 1.24, -0.02)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	hs.loft([
		[-0.04, 0.1, 0.1, 0.0, -0.01],
		[0.06, 0.17, 0.16, 0.0, -0.02],
		[0.18, 0.18, 0.16, 0.0, 0.0],
		[0.27, 0.12, 0.11, 0.0, 0.03],
	], 8, skin, true, true, 0.0, skin_light)
	# Muzzle and pointed chin.
	_plate(hs, Vector3(0.0, -0.02, -0.16), PackedVector2Array([
		Vector2(-0.11, 0.05), Vector2(0.11, 0.05), Vector2(0.08, -0.06), Vector2(0.0, -0.11), Vector2(-0.08, -0.06),
	]), 0.08, skin_light, 0.03, skin)
	# Toothsome grin.
	for f in 4:
		var fx := (float(f) - 1.5) * 0.04
		hs.spike(Vector3(fx, -0.07, -0.17), Vector3(0.0, -1.0, -0.15), 0.055 + 0.02 * float(f % 2), 0.016, 4, ember_hot)
	# Ram horns and pointed ears.
	for side in [-1, 1]:
		hs.tube([
			Vector3(0.12 * side, 0.18, 0.02), Vector3(0.25 * side, 0.27, 0.04),
			Vector3(0.32 * side, 0.4, 0.02), Vector3(0.3 * side, 0.52, -0.08), Vector3(0.22 * side, 0.56, -0.16),
		], [0.07, 0.058, 0.045, 0.03, 0.008], 5, horn, true, true, horn_light)
		hs.tube([
			Vector3(0.15 * side, 0.06, 0.0), Vector3(0.32 * side, 0.12, 0.02), Vector3(0.43 * side, 0.05, 0.0),
		], [0.06, 0.04, 0.008], 5, skin, true, true, char)
		_diamond_plate(hs, Vector3(0.07 * side, 0.06, -0.185), 0.045, 0.03, 0.02, char)
	_commit(_head, hs, mat)
	var glow_mat := _emit_mat(ember_hot, 1.4)
	_eye_pair(_head, glow_mat, Vector3(0.0, 0.075, -0.195), 0.08, 0.052, 0.032, 0.35)

	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.24 * side, 1.0, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.15)
		shoulder.set_meta("rest_z", 0.45 * float(side))
		shoulder.set_meta("phase", PI if side < 0 else 0.0)
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		arm.tube([
			Vector3(0.0, 0.04, 0.0), Vector3(0.06 * side, -0.14, -0.02), Vector3(0.1 * side, -0.32, -0.08),
		], [0.075, 0.066, 0.062], 6, skin, true, true, skin_light)
		# Spiked bracer.
		arm.loft([[-0.28, 0.075, 0.075, 0.09 * side, -0.06], [-0.22, 0.08, 0.08, 0.075 * side, -0.045], [-0.18, 0.065, 0.065, 0.07 * side, -0.035]], 6, char, true, true, 0.0, horn)
		arm.spike(Vector3(0.1 * side, -0.24, -0.02), Vector3(0.6 * side, 0.4, 0.6), 0.15, 0.035, 5, horn, Vector3.ZERO, horn_light)
		for f in 3:
			var fx := (float(f) - 1.0) * 0.045
			arm.spike(Vector3(0.1 * side + fx, -0.33, -0.09), Vector3(0.2 * side + fx * 1.2, -0.6, -0.8), 0.16, 0.03, 5, char, Vector3(0.0, -0.03, -0.04), ember_hot)
		_commit(shoulder, arm, mat)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 1.1
	light.omni_range = 3.0
	light.position = Vector3(0.0, 1.05, 0.0)
	_visual.add_child(light)
	# The chargeable ember heart: a flame core and additive halo tracked by the bolt pose.
	var core := MeshInstance3D.new()
	core.mesh = RpgForms.flame_mesh(0.42, 0.28, 2, Vector3(0.0, 0.0, 0.08))
	core.material_override = _emit_mat(ember, 1.5)
	core.position = Vector3(0.0, 0.86, -0.17)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(core)
	_orb_meshes.append(core)
	var halo := MeshInstance3D.new()
	halo.mesh = RpgForms.flame_mesh(0.56, 0.4, 2, Vector3(0.0, 0.0, 0.1))
	halo.material_override = _emit_mat(Color(1.0, 0.42, 0.16), 0.5, 0.32, true)
	halo.position = Vector3(0.0, 0.8, -0.15)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(halo)
	_orb_meshes.append(halo)

func _build_barrow_wight() -> void:
	_height = 2.2
	_radius = 0.42
	var frost := variant == "frost_wraith"
	var shroud := Color(0.12, 0.22, 0.32) if frost else Color(0.11, 0.13, 0.18)
	var shroud_light := Color(0.26, 0.4, 0.52) if frost else Color(0.2, 0.24, 0.32)
	var bone := Color(0.84, 0.92, 0.96) if frost else Color(0.72, 0.76, 0.82)
	var bone_dark := Color(0.48, 0.6, 0.72) if frost else Color(0.4, 0.45, 0.54)
	var trim := Color(0.66, 0.88, 1.0) if frost else Color(0.46, 0.54, 0.66)
	var glow := Color(0.55, 0.92, 1.0) if frost else Color(0.65, 0.9, 1.0)
	var mat := _body_mat(0.26)
	var s := RpgForms.Sculpt.new()
	# Tapering grave shroud.
	s.loft([
		[0.04, 0.3, 0.25, 0.0, 0.05],
		[0.3, 0.27, 0.23, 0.0, 0.04],
		[0.65, 0.2, 0.18, 0.0, 0.02],
		[0.95, 0.16, 0.14, 0.0, 0.01],
		[1.2, 0.18, 0.15, 0.0, 0.0],
	], 9, shroud, true, true, 0.0, shroud_light)
	s.loft([
		[1.15, 0.18, 0.15, 0.0, 0.0],
		[1.4, 0.25, 0.19, 0.0, -0.01],
		[1.62, 0.34, 0.23, 0.0, -0.01],
		[1.8, 0.36, 0.22, 0.0, 0.0],
		[1.88, 0.17, 0.15, 0.0, 0.0],
	], 9, shroud, true, true, 0.0, shroud_light)
	# Long ragged strips drifting from the waist.
	_ragged_skirt(s, 1.22, 0.29, 0.24, 10, 1.08, 0.33, shroud, shroud_light, 0.0, 0.14, 1.6)
	# Shorter shoulder shreds.
	_ragged_skirt(s, 1.78, 0.37, 0.26, 9, 0.42, 0.28, shroud_light, trim.darkened(0.25), 0.55, 0.22, 2.4)
	# Bone rosary across the chest and a soul pendant.
	for i in 5:
		var bx := (float(i) - 2.0) * 0.085
		var by := 1.58 - 0.05 * absf(bx) / 0.17
		var bz := -0.245 + 0.085 * absf(bx) / 0.17
		_diamond_plate(s, Vector3(bx, by, bz), 0.032, 0.045, 0.022, bone)
	_diamond_plate(s, Vector3(0.0, 1.42, -0.215), 0.05, 0.075, 0.03, trim)
	# Shoulder guards: hooked bone/ice spurs.
	for side in [-1, 1]:
		if frost:
			s.spike(Vector3(0.3 * side, 1.8, 0.0), Vector3(0.45 * side, 1.0, 0.08), 0.3, 0.075, 5, bone, Vector3(0.03 * side, 0.04, 0.02), trim)
			s.spike(Vector3(0.38 * side, 1.7, 0.06), Vector3(0.75 * side, 0.55, 0.2), 0.2, 0.055, 5, bone_dark, Vector3.ZERO, trim)
			s.spike(Vector3(0.24 * side, 1.82, 0.1), Vector3(0.25 * side, 0.9, 0.5), 0.2, 0.055, 5, trim.darkened(0.2), Vector3.ZERO, bone)
		else:
			s.tube([
				Vector3(0.28 * side, 1.78, 0.02), Vector3(0.4 * side, 1.94, 0.04),
				Vector3(0.46 * side, 2.1, 0.02), Vector3(0.44 * side, 2.24, -0.06),
			], [0.075, 0.062, 0.045, 0.008], 5, bone_dark, true, true, bone)
			s.tube([
				Vector3(0.38 * side, 1.72, 0.04), Vector3(0.5 * side, 1.8, 0.08), Vector3(0.58 * side, 1.94, 0.08),
			], [0.05, 0.036, 0.008], 5, trim.darkened(0.2), true, true, trim)
	# Ragged shoulder cape panels at the back.
	_ragged_skirt(s, 1.84, 0.36, 0.25, 7, 1.15, 0.38, shroud.darkened(0.1), shroud_light.darkened(0.1), 1.85, 0.18, 3.1, 0.04)
	_commit(_visual, s, mat)

	# Head: skull in a deep cowl.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 1.92, 0.0)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	_skull(hs, 0.0, 0.95, bone, bone_dark)
	# Cowl shell drooping behind the skull.
	hs.loft([
		[-0.08, 0.26, 0.17, 0.0, 0.1],
		[0.1, 0.28, 0.18, 0.0, 0.1],
		[0.3, 0.22, 0.16, 0.0, 0.12],
		[0.46, 0.1, 0.09, 0.0, 0.16],
		[0.56, 0.015, 0.015, 0.0, 0.22],
	], 9, shroud, true, true, 0.0, shroud_light)
	_cowl_arch(hs, 0.29, 0.34, -0.1, 0.05, 0.07, shroud_light)
	for side in [-1, 1]:
		hs.push(RpgForms.xf(Vector3(0.23 * side, 0.06, 0.02), Vector3(0.08, -0.35 * float(side), 0.1 * float(side))))
		hs.tatter_slab(0.15, 0.34, shroud, 0.025, 0.2, 0.02, shroud.darkened(0.2))
		hs.pop()
		if frost:
			hs.spike(Vector3(0.13 * side, 0.33, 0.0), Vector3(0.45 * side, 1.0, 0.05), 0.28, 0.058, 5, bone, Vector3(0.02 * side, 0.03, 0.02), trim)
			hs.spike(Vector3(0.22 * side, 0.24, 0.04), Vector3(0.7 * side, 0.6, 0.1), 0.17, 0.045, 5, trim.darkened(0.15), Vector3.ZERO, bone)
		else:
			hs.spike(Vector3(0.13 * side, 0.31, 0.02), Vector3(0.35 * side, 0.9, 0.1), 0.16, 0.045, 5, trim.darkened(0.2), Vector3.ZERO, bone)
	if frost:
		hs.spike(Vector3(0.0, 0.38, 0.02), Vector3(0.0, 1.0, 0.05), 0.3, 0.06, 5, bone, Vector3.ZERO, trim)
	else:
		hs.spike(Vector3(0.0, 0.35, 0.02), Vector3(0.0, 1.0, 0.12), 0.2, 0.05, 5, trim, Vector3.ZERO, bone)
	_commit(_head, hs, mat)
	var glow_mat := _emit_mat(glow, 1.35)
	_eye_pair(_head, glow_mat, Vector3(0.0, 0.08, -0.2), 0.062, 0.055, 0.036, 0.22)
	# Drifting grave-lights.
	var lights := RpgForms.Sculpt.new()
	for i in 4:
		var ang := float(i) * 2.2 + 0.4
		var c := Vector3(cos(ang) * 0.56, 0.62 + 0.24 * float(i), sin(ang) * 0.48 + 0.04)
		lights.push(RpgForms.xf(c, Vector3(0.5, float(i) * 1.3, 0.4)))
		lights.gem(Vector3.ZERO, 0.045, 0.105, 0.045, Color.WHITE, 4, Color.WHITE, 0.04)
		lights.pop()
	_commit(_visual, lights, glow_mat, false)

	# Scythe arms.
	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.34 * side, 1.78, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.15)
		shoulder.set_meta("rest_z", 0.12 * float(side))
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		arm.tube([
			Vector3(0.0, 0.02, 0.0), Vector3(0.04 * side, -0.22, 0.0), Vector3(0.05 * side, -0.46, -0.03),
		], [Vector2(0.12, 0.12), Vector2(0.11, 0.105), Vector2(0.085, 0.08)], 7, shroud, true, true, shroud_light)
		# Ragged sleeve tail.
		arm.push(RpgForms.xf(Vector3(0.05 * side, -0.4, 0.02), Vector3(0.2, 0.0, 0.12 * side)))
		arm.tatter_slab(0.16, 0.34, shroud_light, 0.025, 0.25, 0.02, shroud.darkened(0.2))
		arm.pop()
		arm.tube([
			Vector3(0.05 * side, -0.44, -0.03), Vector3(0.06 * side, -0.66, -0.08), Vector3(0.06 * side, -0.78, -0.1),
		], [Vector2(0.058, 0.056), Vector2(0.046, 0.044), Vector2(0.052, 0.048)], 6, bone_dark, true, true, bone)
		arm.loft([
			[-0.88, 0.06, 0.045, 0.06 * side, -0.1],
			[-0.8, 0.07, 0.052, 0.06 * side, -0.1],
			[-0.72, 0.055, 0.045, 0.06 * side, -0.09],
		], 6, bone)
		_blade(arm, Vector3(0.07 * side, -0.78, -0.08), PackedVector2Array([
			Vector2(0.02, -0.04), Vector2(0.16, -0.05), Vector2(0.3, -0.16), Vector2(0.42, -0.34),
			Vector2(0.56, -0.42), Vector2(0.48, -0.16), Vector2(0.34, 0.04), Vector2(0.16, 0.12), Vector2(0.0, 0.08),
		]), 0.045, bone, 0.03, bone_dark)
		if frost:
			arm.spike(Vector3(0.1 * side, -0.56, -0.04), Vector3(0.5 * side, 0.85, 0.2), 0.18, 0.045, 5, bone, Vector3.ZERO, trim)
		_commit(shoulder, arm, mat)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.8, 1.0)
	light.light_energy = 0.55
	light.omni_range = 2.8
	light.position = Vector3(0.0, 1.6, 0.0)
	_visual.add_child(light)

func _build_barrow_king() -> void:
	_height = 3.1
	_radius = 0.85
	var ember_style := variant == "ash_revenant" or variant == "ember_tyrant"
	var tyrant := variant == "ember_tyrant"
	var cloak := Color(0.1, 0.075, 0.08) if ember_style else Color(0.08, 0.09, 0.13)
	var cloak_light := Color(0.22, 0.13, 0.1) if ember_style else Color(0.14, 0.16, 0.22)
	var armor := Color(0.14, 0.1, 0.11) if ember_style else Color(0.2, 0.23, 0.3)
	var armor_light := Color(0.38, 0.22, 0.15) if tyrant else (Color(0.42, 0.3, 0.21) if ember_style else Color(0.38, 0.44, 0.54))
	var trim := Color(1.0, 0.62, 0.24) if tyrant else (Color(0.8, 0.52, 0.24) if ember_style else Color(0.62, 0.7, 0.78))
	var bone := Color(0.7, 0.62, 0.55) if tyrant else (Color(0.58, 0.5, 0.44) if ember_style else Color(0.62, 0.68, 0.76))
	var glow := Color(1.0, 0.45, 0.16) if tyrant else (Color(1.0, 0.56, 0.25) if ember_style else Color(0.62, 0.95, 1.0))
	var banner := Color(0.32, 0.08, 0.07) if ember_style else Color(0.12, 0.16, 0.26)
	var mat := _body_mat(0.28, 0.82, 0.1)
	var s := RpgForms.Sculpt.new()
	# Swelling royal wraith robe.
	s.loft([
		[0.06, 0.78, 0.62, 0.0, 0.06],
		[0.4, 0.66, 0.54, 0.0, 0.05],
		[0.9, 0.55, 0.45, 0.0, 0.03],
		[1.35, 0.48, 0.4, 0.0, 0.02],
		[1.75, 0.44, 0.35, 0.0, 0.0],
		[2.05, 0.46, 0.35, 0.0, -0.01],
		[2.3, 0.52, 0.38, 0.0, -0.02],
	], 12, cloak, true, true, 0.0, cloak_light)
	# Armored cuirass.
	s.loft([
		[2.0, 0.48, 0.36, 0.0, -0.02],
		[2.25, 0.56, 0.4, 0.0, -0.03],
		[2.55, 0.66, 0.44, 0.0, -0.04],
		[2.78, 0.58, 0.4, 0.0, -0.03],
		[2.92, 0.38, 0.3, 0.0, -0.01],
		[3.0, 0.22, 0.2, 0.0, 0.0],
	], 11, armor, true, true, 0.0, armor_light)
	# Layered royal breastplate.
	_plate(s, Vector3(0.0, 2.45, -0.43), PackedVector2Array([
		Vector2(0.0, -0.4), Vector2(0.28, -0.2), Vector2(0.34, 0.12), Vector2(0.2, 0.34),
		Vector2(0.0, 0.42), Vector2(-0.2, 0.34), Vector2(-0.34, 0.12), Vector2(-0.28, -0.2),
	]), 0.1, armor_light, 0.06, armor)
	_plate(s, Vector3(0.0, 1.98, -0.38), PackedVector2Array([
		Vector2(-0.26, -0.16), Vector2(0.26, -0.16), Vector2(0.3, 0.1), Vector2(0.0, 0.18), Vector2(-0.3, 0.1),
	]), 0.08, armor, 0.04, armor.darkened(0.2))
	_diamond_plate(s, Vector3(0.0, 2.48, -0.52), 0.075, 0.28, 0.035, trim)
	# High spiked gorget collar.
	s.loft([
		[2.84, 0.3, 0.23, 0.0, 0.0],
		[2.92, 0.35, 0.26, 0.0, 0.0],
		[2.99, 0.3, 0.23, 0.0, 0.0],
	], 9, trim.darkened(0.1), true, true, 0.0, trim)
	for i in 4:
		var ang := (float(i) - 1.5) * 0.52
		s.spike(Vector3(sin(ang) * 0.26, 2.9, cos(ang) * 0.1 + 0.12), Vector3(sin(ang) * 0.5, 1.0, 0.3), 0.28 + 0.06 * float(2 - absi(i * 2 - 3) / 2), 0.06, 5, armor_light, Vector3(0.0, 0.03, 0.03), trim)
	# Long tattered royal skirt, leaving the front tabard clear.
	_ragged_skirt(s, 2.25, 0.62, 0.46, 12, 1.65, 0.48, cloak, cloak_light, 0.72, 0.12, 0.9, 0.02)
	# Long tabard with trimmed edges.
	s.push(RpgForms.xf(Vector3(0.0, 2.26, -0.48), Vector3(0.07, 0.0, 0.0)))
	s.tatter_slab(0.46, 1.62, banner, 0.035, 0.18, 0.04, banner.darkened(0.25))
	s.pop()
	for side in [-1, 1]:
		s.push(RpgForms.xf(Vector3(0.2 * side, 2.24, -0.5), Vector3(0.07, 0.0, 0.0)))
		s.tatter_slab(0.065, 1.5, trim, 0.03, 0.14, 0.025, trim.darkened(0.3))
		s.pop()
	# Long back banner.
	s.push(RpgForms.xf(Vector3(0.0, 2.86, 0.44), Vector3(-0.08, PI, 0.0)))
	s.tatter_slab(0.68, 2.2, banner, 0.04, 0.2, 0.045, banner.darkened(0.25))
	s.pop()
	# Towering spiked pauldrons.
	for side in [-1, 1]:
		s.push(RpgForms.xf(Vector3(0.68 * side, 2.68, 0.0)))
		s.loft([
			[-0.16, 0.28, 0.27, 0.06 * side, 0.0],
			[-0.02, 0.34, 0.3, 0.07 * side, 0.0],
			[0.14, 0.3, 0.26, 0.06 * side, 0.02],
			[0.26, 0.14, 0.12, 0.05 * side, 0.04],
		], 9, armor_light, true, true, 0.0, armor)
		_plate(s, Vector3(0.07 * side, 0.02, -0.26), PackedVector2Array([
			Vector2(-0.2, 0.08), Vector2(0.16, 0.16), Vector2(0.26, 0.0), Vector2(0.12, -0.16), Vector2(-0.16, -0.1),
		]), 0.075, trim.darkened(0.15), 0.04, armor)
		_plate(s, Vector3(0.07 * side, 0.02, -0.31), PackedVector2Array([
			Vector2(-0.11, 0.04), Vector2(0.09, 0.09), Vector2(0.13, 0.0), Vector2(0.06, -0.09), Vector2(-0.09, -0.055),
		]), 0.04, armor_light, 0.02, armor)
		s.spike(Vector3(0.06 * side, 0.2, 0.0), Vector3(0.35 * side, 1.0, 0.1), 0.36, 0.075, 5, armor_light, Vector3(0.03 * side, 0.03, 0.02), trim)
		s.spike(Vector3(0.2 * side, 0.12, -0.06), Vector3(0.8 * side, 0.75, -0.15), 0.3, 0.062, 5, armor, Vector3(0.02 * side, 0.03, 0.0), trim)
		s.spike(Vector3(0.04 * side, 0.22, 0.12), Vector3(0.1 * side, 0.9, 0.5), 0.26, 0.06, 5, armor, Vector3(0.0, 0.02, 0.04), trim)
		s.pop()
	# Hanging tassets layered over the hips.
	_ragged_skirt(s, 2.0, 0.55, 0.4, 10, 0.78, 0.32, armor, armor_light, 0.5, 0.16, 2.8, 0.0)
	_commit(_visual, s, mat)

	# Head: horned/crowned skull.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 2.86, -0.04)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	_skull(hs, 0.0, 1.28, bone, armor.darkened(0.2))
	# Fanged maw.
	for f in 5:
		var fx := (float(f) - 2.0) * 0.055
		hs.spike(Vector3(fx, -0.075, -0.14), Vector3(0.0, -1.0, -0.2), 0.07, 0.018, 4, bone.lightened(0.1))
	# Circlet and crown of tomb spires.
	hs.loft([
		[0.21, 0.2, 0.18, 0.0, -0.005],
		[0.27, 0.22, 0.2, 0.0, -0.005],
		[0.33, 0.2, 0.18, 0.0, -0.005],
	], 10, armor_light, true, true, 0.0, trim.darkened(0.1))
	for i in 7:
		var ang := (float(i) - 3.0) * 0.34
		var h := 0.3 + 0.16 * float(3 - absi(i - 3))
		var base := Vector3(sin(ang) * 0.2, 0.29, -cos(ang) * 0.15 + 0.02)
		hs.spike(base, Vector3(sin(ang) * 0.35, 1.0, -cos(ang) * 0.25), h, 0.062, 5, armor, Vector3(0.0, 0.03, 0.0), trim)
	if ember_style:
		for side in [-1, 1]:
			hs.tube([
				Vector3(0.17 * side, 0.18, 0.02), Vector3(0.32 * side, 0.31, 0.06),
				Vector3(0.43 * side, 0.48, 0.14), Vector3(0.41 * side, 0.64, 0.28),
			], [0.075, 0.062, 0.044, 0.008], 5, armor, true, true, trim)
			hs.tube([Vector3(0.34 * side, 0.34, 0.06), Vector3(0.52 * side, 0.38, 0.1), Vector3(0.6 * side, 0.5, 0.16)], [0.04, 0.028, 0.008], 5, armor_light, true, true, trim)
	# Cheek guards.
	for side in [-1, 1]:
		_diamond_plate(hs, Vector3(0.235 * side, 0.07, -0.06), 0.05, 0.13, 0.03, trim.darkened(0.15))
	_commit(_head, hs, mat)
	var glow_mat := _emit_mat(glow, 1.35)
	var head_glow := RpgForms.Sculpt.new()
	_eye_gem(head_glow, Vector3(-0.09, 0.105, -0.255), 0.07, 0.04, -0.25)
	_eye_gem(head_glow, Vector3(0.09, 0.105, -0.255), 0.07, 0.04, 0.25)
	_diamond_plate(head_glow, Vector3(0.0, 0.27, -0.245), 0.045, 0.075, 0.02, Color.WHITE)
	_commit(_head, head_glow, glow_mat, false)

	# Armored arms with clawed gauntlets.
	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.64 * side, 2.5, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.12)
		shoulder.set_meta("rest_z", 0.14 * float(side))
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		arm.tube([
			Vector3(0.02 * side, 0.02, 0.0),
			Vector3(0.08 * side, -0.3, 0.0),
			Vector3(0.11 * side, -0.58, -0.02),
		], [Vector2(0.16, 0.155), Vector2(0.14, 0.135), Vector2(0.13, 0.125)], 8, armor, true, true, armor_light)
		arm.loft([
			[-0.66, 0.15, 0.14, 0.115 * side, -0.025],
			[-0.61, 0.17, 0.16, 0.112 * side, -0.02],
			[-0.56, 0.14, 0.13, 0.108 * side, -0.015],
		], 7, trim.darkened(0.12))
		arm.spike(Vector3(0.18 * side, -0.62, 0.06), Vector3(0.6 * side, -0.2, 0.6), 0.27, 0.062, 5, armor_light, Vector3(0.0, 0.02, 0.03), trim)
		arm.tube([
			Vector3(0.11 * side, -0.58, -0.02),
			Vector3(0.14 * side, -0.86, -0.06),
			Vector3(0.16 * side, -1.12, -0.1),
		], [Vector2(0.135, 0.13), Vector2(0.165, 0.155), Vector2(0.15, 0.145)], 8, armor_light, true, true, armor)
		# Layered gauntlet plate.
		_plate(arm, Vector3(0.14 * side, -0.86, -0.2), PackedVector2Array([
			Vector2(-0.13, 0.18), Vector2(0.16, 0.14), Vector2(0.18, -0.04), Vector2(0.05, -0.22), Vector2(-0.12, -0.16),
		]), 0.06, armor, 0.035, armor_light)
		arm.loft([
			[-1.04, 0.17, 0.16, 0.15 * side, -0.075],
			[-1.0, 0.185, 0.175, 0.145 * side, -0.07],
			[-0.96, 0.16, 0.15, 0.14 * side, -0.065],
		], 7, trim.darkened(0.1))
		# Gauntlet fist.
		arm.loft([
			[-1.44, 0.15, 0.14, 0.18 * side, -0.12],
			[-1.3, 0.205, 0.185, 0.18 * side, -0.12],
			[-1.15, 0.18, 0.16, 0.17 * side, -0.11],
		], 8, armor, true, true, 0.0, armor_light)
		# Long clawed fingers and thumb.
		for f in 4:
			var fx := (float(f) - 1.5) * 0.06
			arm.spike(Vector3(0.18 * side + fx, -1.4, -0.2), Vector3(fx * 0.8 + 0.1 * side, -0.9, -0.45), 0.42, 0.058, 5, bone, Vector3(0.0, -0.06, -0.16), trim)
		arm.spike(Vector3(0.06 * side, -1.22, -0.1), Vector3(-0.35 * side, -0.55, -0.75), 0.34, 0.05, 5, armor_light, Vector3(0.0, -0.04, -0.1), trim)
		if ember_style:
			var cs := RpgForms.Sculpt.new()
			cs.tube([
				Vector3(0.13 * side, -0.62, -0.17), Vector3(0.15 * side, -0.82, -0.21),
				Vector3(0.17 * side, -0.98, -0.23),
			], [0.022, 0.028, 0.018], 4, Color.WHITE)
			cs.tube([Vector3(0.16 * side, -0.84, -0.21), Vector3(0.25 * side, -0.78, -0.14)], [0.02, 0.012], 4, Color.WHITE)
			_commit(shoulder, cs, glow_mat, false)
		_commit(shoulder, arm, mat)

	# Glow accents: furnace heart for the ember dead, sigil and grave-lights for the King.
	var accents := RpgForms.Sculpt.new()
	if ember_style:
		accents.tube([
			Vector3(0.0, 2.76, -0.52), Vector3(0.035, 2.56, -0.53), Vector3(-0.02, 2.36, -0.52),
		], [0.024, 0.034, 0.022], 4, Color.WHITE)
		accents.tube([Vector3(0.015, 2.52, -0.53), Vector3(0.15, 2.42, -0.48)], [0.024, 0.012], 4, Color.WHITE)
		accents.tube([Vector3(-0.01, 2.42, -0.52), Vector3(-0.16, 2.32, -0.47)], [0.022, 0.012], 4, Color.WHITE)
		accents.gem(Vector3(0.0, 2.52, -0.55), 0.06, 0.075, 0.035, Color.WHITE, 4)
		accents.gem(Vector3(0.0, 1.66, -0.55), 0.1, 0.06, 0.035, Color.WHITE, 6)
	else:
		_diamond_plate(accents, Vector3(0.0, 1.64, -0.55), 0.11, 0.19, 0.03, Color.WHITE)
		_diamond_plate(accents, Vector3(0.0, 1.64, -0.55), 0.045, 0.09, 0.03, Color.WHITE)
	for i in 5:
		var ang := float(i) * TAU / 5.0 + 0.35
		var c := Vector3(cos(ang) * 1.0, 0.9 + 0.24 * float(i % 3), sin(ang) * 0.9 + 0.04)
		accents.push(RpgForms.xf(c, Vector3(0.45, float(i) * 1.2, 0.35)))
		accents.gem(Vector3.ZERO, 0.05, 0.12, 0.05, Color.WHITE, 4, Color.WHITE, 0.045)
		accents.pop()
	_commit(_visual, accents, glow_mat, false)
	# Ghostly blue crown flames for the Barrow King.
	if not ember_style:
		var wisps := RpgForms.Sculpt.new()
		for i in 3:
			wisps.flame(Vector3((float(i) - 1.0) * 0.22, 0.86, 0.2 + 0.1 * float(i % 2)), 0.3, 0.16, Color.WHITE, Color.WHITE, 2)
		_commit(_visual, wisps, _emit_mat(Color(0.5, 0.88, 1.0), 1.1, 0.85, true), false)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.16) if ember_style else Color(0.55, 0.85, 1.0)
	light.light_energy = 0.8
	light.omni_range = 5.0
	light.position = Vector3(0.0, 2.4, -0.3)
	_visual.add_child(light)

func _build_obsidian_stalker() -> void:
	_height = 1.5
	_radius = 0.58
	var glass := Color(0.08, 0.075, 0.1)
	var glass_light := Color(0.17, 0.15, 0.22)
	var glass_edge := Color(0.32, 0.29, 0.42)
	var ember := Color(1.0, 0.4, 0.12)
	var ember_hot := Color(1.0, 0.68, 0.3)
	var mat := _body_mat(0.32, 0.58, 0.25)
	var s := RpgForms.Sculpt.new()
	# Low-slung faceted glass carapace.
	s.tube([
		Vector3(0.0, 0.84, 0.54),
		Vector3(0.0, 0.87, 0.26),
		Vector3(0.0, 0.9, -0.04),
		Vector3(0.0, 0.94, -0.32),
		Vector3(0.0, 0.98, -0.52),
	], [Vector2(0.16, 0.14), Vector2(0.24, 0.2), Vector2(0.3, 0.22), Vector2(0.32, 0.24), Vector2(0.27, 0.23)], 6, glass, true, true, glass_light)
	# Raised carapace plates across the back.
	_plate(s, Vector3(0.0, 1.06, -0.24), PackedVector2Array([
		Vector2(-0.2, -0.16), Vector2(0.0, -0.24), Vector2(0.2, -0.16), Vector2(0.16, 0.16), Vector2(0.0, 0.22), Vector2(-0.16, 0.16),
	]), 0.07, glass_light, 0.05, glass, Vector3(-0.25, 0.0, 0.0))
	_plate(s, Vector3(0.0, 0.98, 0.16), PackedVector2Array([
		Vector2(-0.16, -0.20), Vector2(0.0, -0.15), Vector2(0.16, -0.20), Vector2(0.18, 0.18), Vector2(0.0, 0.24), Vector2(-0.18, 0.18),
	]), 0.065, glass_light, 0.045, glass, Vector3(0.2, 0.0, 0.0))
	# Jagged glass shards erupting along the spine.
	for i in 7:
		var z := -0.42 + float(i) * 0.15
		var base_y := 1.06 - 0.045 * absf(float(i) - 2.0)
		var h := 0.26 + 0.15 * float((i * 2 + 1) % 3)
		var col := glass_light if i % 2 == 0 else glass
		s.spike(Vector3(0.02 * sin(float(i) * 2.4), base_y, z), Vector3(0.12 * sin(float(i) * 1.6), 0.85, 0.5), h, 0.075, 4, col, Vector3(0.0, 0.05, 0.09), glass_edge if i % 3 == 0 else ember.darkened(0.15))
	# Faceted flank spurs.
	for side in [-1, 1]:
		for k in 3:
			s.spike(Vector3(0.26 * side, 0.96 - 0.04 * float(k), -0.2 + 0.2 * float(k)), Vector3(0.85 * side, 0.25, 0.55), 0.24 + 0.05 * float(k % 2), 0.062, 4, glass_light if k % 2 == 0 else glass, Vector3(0.05 * side, 0.02, 0.06), glass_edge)
	_commit(_visual, s, mat)

	# Raptor head with a glass crest.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 1.12, -0.7)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	hs.tube([
		Vector3(0.0, 0.0, 0.08), Vector3(0.0, -0.015, -0.1), Vector3(0.0, -0.06, -0.3),
		Vector3(0.0, -0.1, -0.46), Vector3(0.0, -0.12, -0.56),
	], [Vector2(0.15, 0.14), Vector2(0.16, 0.15), Vector2(0.115, 0.105), Vector2(0.078, 0.07), Vector2(0.045, 0.042)], 6, glass, true, true, glass_light)
	# Armored brow ridge and nose horn.
	_plate(hs, Vector3(0.0, 0.04, -0.2), PackedVector2Array([
		Vector2(-0.16, 0.02), Vector2(-0.08, 0.09), Vector2(0.08, 0.09), Vector2(0.16, 0.02),
		Vector2(0.1, -0.045), Vector2(0.0, -0.07), Vector2(-0.1, -0.045),
	]), 0.07, glass_light, 0.035, glass)
	hs.spike(Vector3(0.0, -0.02, -0.44), Vector3(0.0, 0.45, -1.0), 0.2, 0.055, 4, glass_light, Vector3(0.0, 0.02, 0.0), glass_edge)
	for side in [-1, 1]:
		# Mantis-like mandibles.
		hs.tube([
			Vector3(0.1 * side, -0.1, -0.36), Vector3(0.12 * side, -0.17, -0.46),
			Vector3(0.08 * side, -0.19, -0.56), Vector3(0.02 * side, -0.17, -0.62),
		], [0.045, 0.036, 0.026, 0.008], 5, glass, true, true, glass_edge)
		# Swept-back horns.
		hs.tube([
			Vector3(0.13 * side, 0.08, -0.04), Vector3(0.26 * side, 0.19, 0.1),
			Vector3(0.33 * side, 0.36, 0.24), Vector3(0.3 * side, 0.5, 0.34),
		], [0.062, 0.05, 0.032, 0.008], 4, glass_light, true, true, glass_edge)
		# Tall glass crest shards.
		hs.spike(Vector3(0.07 * side, 0.12, -0.06), Vector3(0.25 * side, 0.85, 0.75), 0.42, 0.07, 4, glass_light, Vector3(0.0, 0.04, 0.1), glass_edge)
		_diamond_plate(hs, Vector3(0.09 * side, 0.008, -0.3), 0.052, 0.03, 0.02, glass_edge)
	hs.spike(Vector3(0.0, 0.14, -0.02), Vector3(0.0, 0.8, 1.0), 0.52, 0.08, 4, glass, Vector3(0.0, 0.06, 0.12), glass_edge)
	_commit(_head, hs, mat)
	var glow_mat := _emit_mat(ember, 1.35)
	_eye_pair(_head, glow_mat, Vector3(0.0, 0.0, -0.315), 0.085, 0.06, 0.035, 0.35)

	# Ember seams along the spine and flanks.
	var seams := RpgForms.Sculpt.new()
	seams.tube([
		Vector3(0.0, 1.12, -0.36), Vector3(0.0, 1.06, -0.1), Vector3(0.0, 1.04, 0.16), Vector3(0.0, 0.98, 0.42),
	], [0.024, 0.03, 0.026, 0.014], 4, Color.WHITE)
	for side in [-1, 1]:
		seams.tube([Vector3(0.05 * side, 0.99, -0.25), Vector3(0.2 * side, 0.86, -0.12), Vector3(0.27 * side, 0.8, 0.06)], [0.024, 0.02, 0.012], 4, Color.WHITE)
		seams.tube([Vector3(0.17 * side, 0.96, -0.3), Vector3(0.24 * side, 0.92, -0.22)], [0.02, 0.012], 4, Color.WHITE)
	_commit(_visual, seams, glow_mat, false)

	# Segmented obsidian blade tail.
	_tail = Node3D.new()
	_tail.position = Vector3(0.0, 0.96, 0.5)
	_visual.add_child(_tail)
	var ts := RpgForms.Sculpt.new()
	ts.tube([
		Vector3(0.0, 0.0, 0.0), Vector3(0.02, 0.02, 0.2), Vector3(0.06, 0.1, 0.4),
		Vector3(0.1, 0.22, 0.56), Vector3(0.1, 0.36, 0.66),
	], [Vector2(0.1, 0.09), Vector2(0.085, 0.075), Vector2(0.065, 0.055), Vector2(0.04, 0.036), Vector2(0.008, 0.008)], 5, glass, true, true, glass_light)
	ts.spike(Vector3(0.04, 0.06, 0.32), Vector3(0.25, 0.85, 0.45), 0.24, 0.05, 4, glass_light, Vector3.ZERO, glass_edge)
	ts.spike(Vector3(0.08, 0.16, 0.48), Vector3(0.2, 0.6, -0.4), 0.2, 0.04, 4, glass, Vector3.ZERO, glass_edge)
	ts.spike(Vector3(0.1, 0.34, 0.64), Vector3(0.15, 0.5, 1.0), 0.3, 0.05, 4, glass_light, Vector3(0.0, 0.04, 0.04), ember_hot)
	_commit(_tail, ts, mat)

	# Bladed forelimbs on shoulder pivots.
	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.33 * side, 0.98, -0.34)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.08)
		shoulder.set_meta("rest_z", 0.2 * float(side))
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		arm.tube([
			Vector3(0.0, 0.02, 0.0), Vector3(0.05 * side, -0.18, 0.0), Vector3(0.1 * side, -0.38, -0.05),
		], [Vector2(0.115, 0.11), Vector2(0.1, 0.09), Vector2(0.075, 0.07)], 5, glass, true, true, glass_light)
		arm.spike(Vector3(0.06 * side, -0.2, 0.04), Vector3(0.6 * side, 0.3, 0.7), 0.2, 0.05, 4, glass_light, Vector3.ZERO, glass_edge)
		arm.spike(Vector3(0.02 * side, 0.06, -0.04), Vector3(0.35 * side, 0.8, -0.5), 0.18, 0.05, 4, glass_light, Vector3.ZERO, glass_edge)
		_blade(arm, Vector3(0.1 * side, -0.34, -0.06), PackedVector2Array([
			Vector2(-0.06, -0.16), Vector2(0.12, -0.26), Vector2(0.3, -0.4), Vector2(0.46, -0.62),
			Vector2(0.42, -0.34), Vector2(0.28, -0.12), Vector2(0.1, 0.02), Vector2(-0.06, 0.12),
		]), 0.055, glass_light, 0.045, glass)
		# Ember-hot edge glint along the blade root.
		var edge := RpgForms.Sculpt.new()
		edge.tube([Vector3(0.12 * side, -0.48, -0.22), Vector3(0.2 * side, -0.62, -0.38)], [0.02, 0.01], 4, Color.WHITE)
		_commit(shoulder, edge, glow_mat, false)
		_commit(shoulder, arm, mat)

	# Four blade-taloned legs.
	for side in [-1, 1]:
		for front in [-1, 1]:
			var hip := Node3D.new()
			hip.position = Vector3(0.24 * float(side), 0.8, 0.34 * float(front))
			hip.set_meta("phase", 0.0 if float(front) * float(side) > 0.0 else PI)
			hip.set_meta("rest", 0.06 * float(front))
			_visual.add_child(hip)
			_legs.append(hip)
			var leg := RpgForms.Sculpt.new()
			var bend := -0.05 if front < 0 else 0.12
			leg.tube([
				Vector3(0.01 * side, 0.02, 0.0), Vector3(0.03 * side, -0.2, bend * 0.5),
				Vector3(-0.01 * side, -0.42, bend), Vector3(0.0, -0.58, bend * 0.4 - 0.02),
				Vector3(0.0, -0.68, -0.04),
			], [Vector2(0.105, 0.105), Vector2(0.095, 0.09), Vector2(0.07, 0.068), Vector2(0.058, 0.056), Vector2(0.06, 0.055)], 5, glass, true, true, glass_light)
			leg.spike(Vector3(0.02 * side, -0.34, bend + 0.05), Vector3(0.4 * side, 0.35, 0.75), 0.18, 0.045, 4, glass_light, Vector3.ZERO, glass_edge)
			leg.tube([Vector3(0.0, -0.66, -0.02), Vector3(0.0, -0.71, -0.1), Vector3(0.0, -0.72, -0.17)], [Vector2(0.062, 0.055), Vector2(0.07, 0.056), Vector2(0.045, 0.04)], 5, glass_light, true, true, glass_edge)
			for t in 3:
				var tx := (float(t) - 1.0) * 0.048
				leg.spike(Vector3(tx, -0.71, -0.15), Vector3(tx * 0.7, -0.45, -1.0), 0.12, 0.026, 4, glass_edge, Vector3(0.0, -0.02, 0.0), glass_light)
			_commit(hip, leg, mat)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.42, 0.14)
	light.light_energy = 0.55
	light.omni_range = 2.8
	light.position = Vector3(0.0, 1.05, -0.5)
	_visual.add_child(light)

func _build_hollow_acolyte() -> void:
	_height = 2.15
	_radius = 0.42
	var robe := Color(0.15, 0.12, 0.19)
	var robe_light := Color(0.25, 0.2, 0.32)
	var trim := Color(0.56, 0.42, 0.74)
	var bone := Color(0.76, 0.72, 0.64)
	var bone_dark := Color(0.52, 0.48, 0.46)
	var violet := Color(0.75, 0.54, 1.0)
	var ember := Color(1.0, 0.55, 0.2)
	var ember_hot := Color(1.0, 0.82, 0.42)
	var mat := _body_mat(0.26)
	var s := RpgForms.Sculpt.new()
	# Hovering robe with a flared skirt.
	s.loft([
		[0.24, 0.34, 0.29, 0.0, 0.02],
		[0.5, 0.34, 0.29, 0.0, 0.02],
		[0.85, 0.28, 0.24, 0.0, 0.01],
		[1.15, 0.22, 0.18, 0.0, 0.0],
		[1.4, 0.24, 0.19, 0.0, 0.0],
		[1.58, 0.3, 0.2, 0.0, 0.0],
	], 10, robe, true, true, 0.0, robe_light)
	# Drifting robe strips around the hem.
	_ragged_skirt(s, 1.12, 0.3, 0.24, 10, 0.82, 0.32, robe, robe_light, 0.0, 0.16, 1.9)
	# Two embroidered stole tails down the front.
	for side in [-1, 1]:
		s.push(RpgForms.xf(Vector3(0.12 * side, 1.34, -0.225), Vector3(0.08, 0.06 * side, 0.04 * side)))
		s.tatter_slab(0.13, 0.94, robe_light if side < 0 else trim.darkened(0.15), 0.026, 0.12, 0.025, robe)
		s.pop()
		_diamond_plate(s, Vector3(0.115 * side, 0.46, -0.3), 0.035, 0.065, 0.02, trim)
	# Layered cowl mantle over the shoulders.
	_ragged_skirt(s, 1.58, 0.35, 0.26, 10, 0.42, 0.28, robe_light, trim.darkened(0.32), 0.38, 0.24, 2.6)
	# Bone rosary beads and an amulet.
	for i in 5:
		var bx := (float(i) - 2.0) * 0.08
		var by := 1.42 - 0.055 * absf(bx) / 0.16
		var bz := -0.235 + 0.075 * absf(bx) / 0.16
		_diamond_plate(s, Vector3(bx, by, bz), 0.03, 0.042, 0.02, bone)
	_plate(s, Vector3(0.0, 1.28, -0.245), PackedVector2Array([
		Vector2(0.0, -0.09), Vector2(0.065, 0.0), Vector2(0.0, 0.09), Vector2(-0.065, 0.0),
	]), 0.03, trim, 0.02, robe)
	# Ornate cinder-star staff planted at the priest's side.
	s.tube([
		Vector3(0.47, 0.16, -0.02), Vector3(0.45, 0.8, 0.02), Vector3(0.47, 1.45, 0.03),
		Vector3(0.51, 1.95, 0.02), Vector3(0.54, 2.2, 0.02),
	], [0.04, 0.035, 0.032, 0.03, 0.036], 6, Color(0.2, 0.13, 0.1), true, true, trim.darkened(0.25))
	for band in [0.9, 1.5, 1.92]:
		var bx2 := 0.45 + 0.09 * (float(band) - 0.8) / 1.4
		s.loft([
			[band - 0.035, 0.055, 0.055, bx2, 0.025],
			[band, 0.07, 0.07, bx2, 0.025],
			[band + 0.035, 0.055, 0.055, bx2, 0.025],
		], 6, trim)
	# Prongs cradling the star.
	for side in [-1, 1]:
		s.tube([
			Vector3(0.54, 2.16, 0.02), Vector3(0.54 + 0.2 * side, 2.24, 0.02),
			Vector3(0.54 + 0.23 * side, 2.42, 0.02), Vector3(0.54 + 0.12 * side, 2.56, 0.02),
		], [0.045, 0.042, 0.032, 0.008], 5, trim, true, true, bone)
	s.tube([
		Vector3(0.54, 2.16, 0.02), Vector3(0.54, 2.28, 0.16), Vector3(0.54, 2.5, 0.12),
	], [0.04, 0.032, 0.008], 5, trim.darkened(0.15), true, true, bone)
	# Tattered ribbon tied below the head.
	s.push(RpgForms.xf(Vector3(0.52, 2.1, 0.03), Vector3(0.12, 0.4, 0.2)))
	s.tatter_slab(0.11, 0.55, robe_light, 0.022, 0.22, 0.02, robe)
	s.pop()
	s.push(RpgForms.xf(Vector3(0.5, 2.08, 0.05), Vector3(-0.1, -0.5, -0.2)))
	s.tatter_slab(0.1, 0.45, trim.darkened(0.18), 0.022, 0.22, 0.02, robe)
	s.pop()
	_commit(_visual, s, mat)

	# Hooded head with a bone mask.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 1.94, -0.02)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	# Dark void under the hood.
	hs.loft([
		[-0.04, 0.11, 0.1, 0.0, -0.02],
		[0.08, 0.14, 0.12, 0.0, -0.02],
		[0.2, 0.1, 0.09, 0.0, 0.0],
	], 7, Color(0.05, 0.04, 0.07))
	# Hood shell.
	hs.loft([
		[-0.08, 0.26, 0.17, 0.0, 0.1],
		[0.1, 0.29, 0.19, 0.0, 0.1],
		[0.3, 0.23, 0.17, 0.0, 0.12],
		[0.48, 0.11, 0.1, 0.0, 0.17],
		[0.58, 0.015, 0.015, 0.0, 0.24],
	], 9, robe, true, true, 0.0, robe_light)
	_cowl_arch(hs, 0.3, 0.36, -0.11, 0.06, 0.072, robe_light)
	for side in [-1, 1]:
		hs.push(RpgForms.xf(Vector3(0.24 * side, 0.06, 0.02), Vector3(0.08, -0.35 * float(side), 0.1 * float(side))))
		hs.tatter_slab(0.16, 0.38, robe, 0.025, 0.2, 0.02, robe.darkened(0.2))
		hs.pop()
		# Curved bone headdress prongs.
		hs.tube([
			Vector3(0.2 * side, 0.3, 0.04), Vector3(0.3 * side, 0.46, 0.04),
			Vector3(0.34 * side, 0.62, 0.0), Vector3(0.31 * side, 0.72, -0.08),
		], [0.045, 0.036, 0.024, 0.008], 5, bone, true, true, trim)
		hs.spike(Vector3(0.1 * side, 0.34, 0.02), Vector3(0.3 * side, 0.9, 0.15), 0.2, 0.035, 5, bone_dark, Vector3.ZERO, bone)
	# Long bone mask covering the face.
	_plate(hs, Vector3(0.0, 0.04, -0.165), PackedVector2Array([
		Vector2(0.0, -0.22), Vector2(0.09, -0.15), Vector2(0.14, -0.02), Vector2(0.16, 0.12),
		Vector2(0.09, 0.21), Vector2(0.0, 0.25), Vector2(-0.09, 0.21), Vector2(-0.16, 0.12),
		Vector2(-0.14, -0.02), Vector2(-0.09, -0.15),
	]), 0.07, bone, 0.035, bone_dark)
	_diamond_plate(hs, Vector3(0.0, 0.15, -0.215), 0.038, 0.07, 0.02, trim)
	for side in [-1, 1]:
		_diamond_plate(hs, Vector3(0.075 * side, 0.055, -0.212), 0.055, 0.038, 0.02, Color(0.09, 0.07, 0.12))
		_diamond_plate(hs, Vector3(0.09 * side, -0.06, -0.2), 0.018, 0.055, 0.015, bone_dark)
		_diamond_plate(hs, Vector3(0.045 * side, 0.2, -0.205), 0.016, 0.045, 0.015, bone_dark)
	_commit(_head, hs, mat)

	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.3 * side, 1.62, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.18)
		shoulder.set_meta("rest_z", 0.5 * float(side))
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		# Bell sleeve.
		arm.tube([
			Vector3(0.0, 0.03, 0.0), Vector3(0.05 * side, -0.2, 0.0), Vector3(0.09 * side, -0.42, -0.03),
		], [Vector2(0.1, 0.1), Vector2(0.14, 0.13), Vector2(0.19, 0.16)], 7, robe, true, true, robe_light)
		arm.loft([
			[-0.46, 0.18, 0.155, 0.09 * side, -0.035],
			[-0.42, 0.2, 0.17, 0.09 * side, -0.032],
			[-0.38, 0.175, 0.15, 0.088 * side, -0.03],
		], 8, trim.darkened(0.12))
		# Withdrawn bony hand.
		arm.tube([
			Vector3(0.1 * side, -0.42, -0.03), Vector3(0.12 * side, -0.52, -0.07),
		], [0.04, 0.032], 5, bone_dark, true, true, bone)
		for f in 3:
			var fx := (float(f) - 1.0) * 0.045
			arm.spike(Vector3(0.12 * side + fx, -0.52, -0.07), Vector3(0.1 * side + fx * 1.2, -0.3, -0.7), 0.11, 0.022, 4, bone, Vector3(0.0, -0.02, -0.02), bone_dark)
		_commit(shoulder, arm, mat)

	# Violet soul glow: mask eyes, pendant and drifting grave-motes.
	var violet_mat := _emit_mat(violet, 1.35)
	var vs := RpgForms.Sculpt.new()
	_eye_gem(vs, Vector3(0.0, 2.0, -0.245), 0.042, 0.028, 0.0)
	# Actual pair either side of the mask.
	var ve := RpgForms.Sculpt.new()
	_eye_gem(ve, Vector3(-0.072, 1.995, -0.245), 0.04, 0.026, -0.2)
	_eye_gem(ve, Vector3(0.072, 1.995, -0.245), 0.04, 0.026, 0.2)
	_commit(_head, ve, violet_mat, false)
	_diamond_plate(vs, Vector3(0.0, 1.28, -0.275), 0.045, 0.075, 0.02, Color.WHITE)
	for i in 4:
		var ang := float(i) * 2.2 + 0.5
		var c := Vector3(cos(ang) * 0.48, 0.95 + 0.22 * float(i), sin(ang) * 0.4 + 0.04)
		vs.push(RpgForms.xf(c, Vector3(0.5, float(i) * 1.4, 0.4)))
		vs.gem(Vector3.ZERO, 0.04, 0.095, 0.04, Color.WHITE, 4, Color.WHITE, 0.035)
		vs.pop()
	_commit(_visual, vs, violet_mat, false)

	# The cinder star at the staff's head.
	var star := MeshInstance3D.new()
	star.mesh = RpgForms.star_mesh(8, 0.22, 0.08, 0.09)
	star.material_override = _emit_mat(ember, 1.45)
	star.position = Vector3(0.54, 2.4, 0.02)
	star.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(star)
	_orb_meshes.append(star)
	var cinder := RpgForms.Sculpt.new()
	cinder.gem(Vector3(0.54, 2.4, 0.02), 0.075, 0.11, 0.04, Color.WHITE, 5)
	_commit(_visual, cinder, _emit_mat(ember_hot, 1.25), false)
	var light := OmniLight3D.new()
	light.light_color = Color(0.72, 0.5, 1.0)
	light.light_energy = 0.85
	light.omni_range = 3.2
	light.position = Vector3(0.3, 1.8, 0.0)
	_visual.add_child(light)

func _build_cinder_colossus() -> void:
	_height = 3.4
	_radius = 1.0
	var basalt := Color(0.15, 0.13, 0.14)
	var basalt_mid := Color(0.25, 0.22, 0.22)
	var basalt_light := Color(0.37, 0.33, 0.32)
	var ember := Color(1.0, 0.4, 0.12)
	var ember_hot := Color(1.0, 0.78, 0.34)
	var mat := _body_mat(0.24, 0.92)
	var s := RpgForms.Sculpt.new()
	# Colossal hunched torso of stacked basalt slabs.
	s.loft([
		[0.95, 0.62, 0.48, 0.0, 0.05],
		[1.25, 0.74, 0.56, 0.0, 0.04],
		[1.65, 0.82, 0.6, 0.0, 0.0],
		[2.1, 0.96, 0.62, 0.0, -0.06],
		[2.5, 1.02, 0.6, 0.0, -0.02],
		[2.78, 0.72, 0.48, 0.0, 0.06],
		[2.94, 0.4, 0.34, 0.0, 0.1],
	], 10, basalt, true, true, 0.0, basalt_mid)
	# Heavy overlapping chest plates.
	_plate(s, Vector3(0.0, 2.18, -0.56), PackedVector2Array([
		Vector2(-0.66, -0.3), Vector2(-0.78, 0.06), Vector2(-0.5, 0.4), Vector2(0.0, 0.34),
		Vector2(0.5, 0.4), Vector2(0.78, 0.06), Vector2(0.66, -0.3), Vector2(0.3, -0.46), Vector2(0.0, -0.28), Vector2(-0.3, -0.46),
	]), 0.14, basalt_mid, 0.08, basalt)
	_plate(s, Vector3(0.0, 1.56, -0.52), PackedVector2Array([
		Vector2(-0.62, -0.22), Vector2(0.62, -0.22), Vector2(0.7, 0.12), Vector2(0.0, 0.28), Vector2(-0.7, 0.12),
	]), 0.12, basalt_light, 0.06, basalt)
	_plate(s, Vector3(0.0, 1.12, -0.46), PackedVector2Array([
		Vector2(-0.56, -0.18), Vector2(0.56, -0.18), Vector2(0.6, 0.14), Vector2(0.0, 0.26), Vector2(-0.6, 0.14),
	]), 0.11, basalt_mid, 0.05, basalt)
	# Furnace heart: a caged ember core set into the chest.
	s.loft([
		[1.92, 0.26, 0.1, 0.0, -0.62],
		[2.1, 0.3, 0.12, 0.0, -0.66],
		[2.3, 0.24, 0.1, 0.0, -0.62],
	], 8, basalt_light)
	for i in 3:
		var by := 1.98 + 0.13 * float(i)
		s.tube([Vector3(-0.26, by, -0.68), Vector3(0.0, by - 0.03, -0.75), Vector3(0.26, by, -0.68)], [0.032, 0.038, 0.032], 5, basalt_light, true, true, basalt)
	for side in [-1, 1]:
		s.tube([Vector3(0.1 * side, 1.92, -0.68), Vector3(0.13 * side, 2.1, -0.76), Vector3(0.09 * side, 2.32, -0.68)], [0.03, 0.036, 0.03], 5, basalt, true, true, basalt_light)
	# Basalt shoulder boulders.
	for side in [-1, 1]:
		s.push(RpgForms.xf(Vector3(0.98 * side, 2.52, 0.0)))
		s.loft([
			[-0.3, 0.38, 0.36, 0.1 * side, 0.0],
			[-0.05, 0.5, 0.44, 0.12 * side, 0.0],
			[0.22, 0.44, 0.38, 0.1 * side, 0.02],
			[0.46, 0.24, 0.2, 0.08 * side, 0.06],
		], 7, basalt_mid, true, true, 0.0, basalt_light)
		_plate(s, Vector3(0.1 * side, 0.02, -0.4), PackedVector2Array([
			Vector2(-0.3, 0.12), Vector2(0.26, 0.24), Vector2(0.36, 0.0), Vector2(0.16, -0.24), Vector2(-0.24, -0.16),
		]), 0.1, basalt_light, 0.055, basalt)
		s.spike(Vector3(0.12 * side, 0.3, 0.06), Vector3(0.45 * side, 1.0, 0.3), 0.62, 0.13, 5, basalt_light, Vector3(0.06 * side, 0.08, 0.05), ember_hot.darkened(0.1))
		s.spike(Vector3(0.26 * side, 0.16, -0.08), Vector3(0.9 * side, 0.7, -0.2), 0.48, 0.1, 5, basalt_mid, Vector3(0.04 * side, 0.06, 0.02), basalt_light)
		s.spike(Vector3(0.06 * side, 0.34, 0.16), Vector3(0.15 * side, 0.9, 0.6), 0.44, 0.095, 5, basalt, Vector3(0.0, 0.05, 0.06), basalt_light)
		s.pop()
	# Jagged shards thrusting from the back.
	for i in 4:
		var ang := (float(i) - 1.5) * 0.45
		s.spike(Vector3(sin(ang) * 0.5, 2.5 + 0.08 * float(i % 2), 0.36), Vector3(sin(ang) * 0.7, 0.9, 0.8), 0.72 + 0.14 * float((i + 1) % 2), 0.16, 5, basalt_mid, Vector3(sin(ang) * 0.06, 0.08, 0.1), basalt_light)
	# Riveted waist slab and hanging shards.
	s.loft([
		[0.86, 0.68, 0.52, 0.0, 0.04],
		[0.98, 0.74, 0.56, 0.0, 0.04],
		[1.1, 0.68, 0.52, 0.0, 0.04],
	], 10, basalt_light, true, true, 0.0, basalt)
	_ragged_skirt(s, 0.96, 0.66, 0.5, 10, 0.72, 0.44, basalt, basalt_mid, 0.0, 0.1, 1.4)
	_commit(_visual, s, mat)

	# Molten furnace glow and seams.
	var glow_mat := _emit_mat(ember, 1.35)
	var gs := RpgForms.Sculpt.new()
	gs.gem(Vector3(0.0, 2.1, -0.66), 0.16, 0.23, 0.07, Color.WHITE, 6)
	# Cracks radiating down the torso.
	gs.tube([Vector3(0.0, 2.2, -0.7), Vector3(0.12, 2.36, -0.64), Vector3(0.26, 2.44, -0.56)], [0.03, 0.026, 0.012], 4, Color.WHITE)
	gs.tube([Vector3(-0.04, 2.02, -0.68), Vector3(-0.16, 1.86, -0.64), Vector3(-0.3, 1.78, -0.58)], [0.032, 0.026, 0.012], 4, Color.WHITE)
	gs.tube([Vector3(0.06, 2.0, -0.68), Vector3(0.2, 1.82, -0.6), Vector3(0.34, 1.66, -0.56)], [0.028, 0.022, 0.012], 4, Color.WHITE)
	gs.tube([Vector3(0.0, 1.96, -0.68), Vector3(0.02, 1.72, -0.58), Vector3(-0.02, 1.5, -0.56)], [0.03, 0.024, 0.012], 4, Color.WHITE)
	for side in [-1, 1]:
		gs.tube([Vector3(0.42 * side, 1.5, -0.54), Vector3(0.56 * side, 1.34, -0.48), Vector3(0.66 * side, 1.1, -0.4)], [0.034, 0.028, 0.014], 4, Color.WHITE)
		gs.tube([Vector3(0.5 * side, 2.3, -0.46), Vector3(0.66 * side, 2.14, -0.36), Vector3(0.74 * side, 1.9, -0.3)], [0.03, 0.024, 0.012], 4, Color.WHITE)
		gs.tube([Vector3(0.52 * side, 2.5, 0.18), Vector3(0.72 * side, 2.34, 0.3)], [0.03, 0.014], 4, Color.WHITE)
	_commit(_visual, gs, glow_mat, false)

	# Horned furnace head sunk between the shoulders.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 2.78, -0.24)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	hs.loft([
		[-0.12, 0.22, 0.2, 0.0, 0.0],
		[0.04, 0.3, 0.27, 0.0, -0.03],
		[0.24, 0.28, 0.24, 0.0, 0.0],
		[0.42, 0.18, 0.16, 0.0, 0.05],
		[0.52, 0.09, 0.09, 0.0, 0.08],
	], 9, basalt_mid, true, true, 0.0, basalt_light)
	# Heavy brow and slab jaw.
	_plate(hs, Vector3(0.0, 0.16, -0.255), PackedVector2Array([
		Vector2(-0.26, 0.06), Vector2(-0.16, -0.07), Vector2(0.0, -0.1), Vector2(0.16, -0.07), Vector2(0.26, 0.06),
		Vector2(0.2, 0.12), Vector2(0.0, 0.08), Vector2(-0.2, 0.12),
	]), 0.1, basalt_light, 0.05, basalt)
	_plate(hs, Vector3(0.0, -0.01, -0.23), PackedVector2Array([
		Vector2(-0.2, 0.1), Vector2(0.2, 0.1), Vector2(0.17, -0.02), Vector2(0.06, -0.12), Vector2(0.0, -0.15),
		Vector2(-0.06, -0.12), Vector2(-0.17, -0.02),
	]), 0.09, basalt, 0.035, basalt_mid)
	for f in 4:
		var fx := (float(f) - 1.5) * 0.07
		hs.spike(Vector3(fx, -0.1, -0.25), Vector3(0.0, -1.0, -0.15), 0.1, 0.025, 4, basalt_light)
	for side in [-1, 1]:
		# Massive curved basalt horns with ember-heated tips.
		hs.tube([
			Vector3(0.24 * side, 0.3, 0.02), Vector3(0.5 * side, 0.46, 0.06),
			Vector3(0.72 * side, 0.66, 0.12), Vector3(0.76 * side, 0.92, 0.1), Vector3(0.62 * side, 1.08, 0.0),
		], [0.13, 0.11, 0.085, 0.055, 0.012], 5, basalt_mid, true, true, ember_hot.darkened(0.05))
		hs.tube([
			Vector3(0.72 * side, 0.66, 0.12), Vector3(0.9 * side, 0.72, 0.18), Vector3(0.98 * side, 0.9, 0.18),
		], [0.055, 0.038, 0.01], 5, basalt_mid, true, true, basalt_light)
		hs.spike(Vector3(0.16 * side, 0.26, -0.14), Vector3(0.4 * side, -0.9, -0.35), 0.2, 0.05, 5, basalt, Vector3.ZERO, basalt_light)
		_diamond_plate(hs, Vector3(0.12 * side, 0.08, -0.3), 0.07, 0.04, 0.025, basalt.darkened(0.3))
	_commit(_head, hs, mat)
	var eye_mat := _emit_mat(ember_hot, 1.4)
	_eye_pair(_head, eye_mat, Vector3(0.0, 0.085, -0.315), 0.115, 0.075, 0.04, 0.3)
	# Belching furnace mouth glow.
	var mouth := RpgForms.Sculpt.new()
	mouth.gem(Vector3(0.0, -0.04, -0.3), 0.085, 0.03, 0.025, Color.WHITE, 4)
	mouth.tube([Vector3(0.0, 0.42, 0.1), Vector3(0.03, 0.6, 0.16), Vector3(-0.02, 0.78, 0.24)], [0.04, 0.026, 0.008], 4, Color.WHITE)
	_commit(_head, mouth, glow_mat, false)

	# Colossal arms with hammer fists.
	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(1.02 * side, 2.36, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.08)
		shoulder.set_meta("rest_z", 0.2 * float(side))
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		arm.tube([
			Vector3(0.04 * side, 0.02, 0.0), Vector3(0.14 * side, -0.42, 0.0),
			Vector3(0.2 * side, -0.86, -0.02), Vector3(0.24 * side, -1.24, -0.06),
		], [Vector2(0.3, 0.28), Vector2(0.25, 0.23), Vector2(0.22, 0.2), Vector2(0.24, 0.22)], 8, basalt_mid, true, true, basalt_light)
		# Elbow boulder and forearm slabs.
		arm.loft([
			[-1.0, 0.25, 0.24, 0.21 * side, -0.03],
			[-0.88, 0.3, 0.27, 0.2 * side, -0.02],
			[-0.76, 0.24, 0.22, 0.19 * side, -0.01],
		], 7, basalt, true, true, 0.0, basalt_mid)
		arm.spike(Vector3(0.26 * side, -0.78, 0.14), Vector3(0.6 * side, -0.4, 0.8), 0.34, 0.08, 5, basalt_light, Vector3(0.0, 0.04, 0.04), ember_hot.darkened(0.1))
		_plate(arm, Vector3(0.2 * side, -1.04, -0.2), PackedVector2Array([
			Vector2(-0.2, 0.22), Vector2(0.24, 0.16), Vector2(0.28, -0.08), Vector2(0.06, -0.28), Vector2(-0.2, -0.22),
		]), 0.09, basalt_light, 0.05, basalt)
		# Thick bracer ring.
		arm.loft([
			[-1.26, 0.27, 0.25, 0.24 * side, -0.06],
			[-1.18, 0.3, 0.275, 0.235 * side, -0.055],
			[-1.1, 0.27, 0.25, 0.23 * side, -0.05],
		], 8, basalt_light, true, true, 0.0, basalt)
		# Massive hammer fist.
		arm.loft([
			[-1.72, 0.3, 0.28, 0.3 * side, -0.12],
			[-1.58, 0.38, 0.34, 0.3 * side, -0.12],
			[-1.36, 0.34, 0.3, 0.28 * side, -0.1],
			[-1.22, 0.25, 0.23, 0.25 * side, -0.07],
		], 9, basalt_mid, true, true, 0.0, basalt_light)
		# Obsidian knuckle shards.
		for f in 4:
			var fx := (float(f) - 1.5) * 0.1
			arm.spike(Vector3(0.3 * side + fx, -1.68, -0.32), Vector3(0.15 * side + fx * 0.8, -1.0, -0.6), 0.44, 0.08, 5, basalt_light, Vector3(0.0, -0.05, -0.1), ember_hot.darkened(0.1))
		arm.spike(Vector3(0.12 * side, -1.42, -0.2), Vector3(-0.5 * side, -0.6, -0.8), 0.4, 0.075, 5, basalt, Vector3(0.0, -0.05, -0.1), basalt_light)
		# Ember seams in the forearm.
		var fseams := RpgForms.Sculpt.new()
		fseams.tube([Vector3(0.22 * side, -0.86, -0.2), Vector3(0.25 * side, -1.06, -0.26), Vector3(0.28 * side, -1.26, -0.24)], [0.028, 0.034, 0.02], 4, Color.WHITE)
		fseams.tube([Vector3(0.24 * side, -1.04, -0.26), Vector3(0.36 * side, -0.96, -0.18)], [0.024, 0.012], 4, Color.WHITE)
		_commit(shoulder, fseams, glow_mat, false)
		_commit(shoulder, arm, mat)

	# Pillar legs with stone boots.
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0.42 * side, 0.98, 0.0)
		hip.set_meta("phase", 0.0 if side < 0 else PI)
		hip.set_meta("rest", 0.0)
		_visual.add_child(hip)
		_legs.append(hip)
		var leg := RpgForms.Sculpt.new()
		leg.tube([
			Vector3(0.0, 0.04, 0.0), Vector3(0.03 * side, -0.24, 0.02),
			Vector3(0.0, -0.46, -0.02), Vector3(-0.02 * side, -0.64, 0.0),
		], [Vector2(0.32, 0.3), Vector2(0.28, 0.26), Vector2(0.24, 0.22), Vector2(0.26, 0.24)], 8, basalt, true, true, basalt_mid)
		leg.loft([
			[-0.46, 0.3, 0.28, 0.02 * side, 0.0],
			[-0.34, 0.34, 0.31, 0.03 * side, 0.01],
			[-0.22, 0.3, 0.28, 0.03 * side, 0.02],
		], 8, basalt_light, true, true, 0.0, basalt)
		# Heavy stone foot.
		leg.loft([
			[-0.96, 0.36, 0.48, -0.02 * side, -0.12],
			[-0.86, 0.38, 0.5, -0.02 * side, -0.12],
			[-0.68, 0.28, 0.32, -0.01 * side, -0.04],
		], 8, basalt_mid, true, true, 0.0, basalt_light)
		for t in 3:
			var tx := (float(t) - 1.0) * 0.16
			leg.spike(Vector3(tx - 0.02 * side, -0.86, -0.46), Vector3(0.2 * side + tx * 0.8, -0.2, -1.0), 0.34, 0.085, 5, basalt_light, Vector3(0.0, -0.03, -0.02), ember_hot.darkened(0.15))
		leg.spike(Vector3(0.26 * side, -0.4, 0.1), Vector3(0.7 * side, 0.4, 0.5), 0.3, 0.07, 5, basalt_light, Vector3.ZERO, basalt_mid)
		_commit(hip, leg, mat)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.16)
	light.light_energy = 1.2
	light.omni_range = 5.5
	light.position = Vector3(0.0, 2.0, -0.9)
	_visual.add_child(light)


func _build_realm_colossus(style: String) -> void:
	# Unique colossal silhouette per realm (not just 4 reused forms).
	_colossus_style = style
	_colossus_combo = 0
	var base := Color(0.35, 0.3, 0.28)
	var mid := Color(0.45, 0.4, 0.36)
	var light := Color(0.62, 0.58, 0.52)
	var glow := Color(0.9, 0.75, 0.4)
	var glow_hot := Color(1.0, 0.92, 0.7)
	match style:
		"inferno":
			base = Color(0.18, 0.12, 0.12)
			mid = Color(0.34, 0.2, 0.16)
			light = Color(0.62, 0.36, 0.24)
			glow = Color(1.0, 0.52, 0.16)
			glow_hot = Color(1.0, 0.82, 0.38)
		"briar":
			base = Color(0.16, 0.24, 0.13)
			mid = Color(0.28, 0.42, 0.2)
			light = Color(0.48, 0.66, 0.32)
			glow = Color(0.62, 1.0, 0.42)
			glow_hot = Color(0.86, 1.0, 0.62)
		"harvest":
			base = Color(0.34, 0.24, 0.1)
			mid = Color(0.6, 0.44, 0.18)
			light = Color(0.9, 0.74, 0.34)
			glow = Color(1.0, 0.84, 0.28)
			glow_hot = Color(1.0, 0.96, 0.7)
		"tide":
			base = Color(0.08, 0.22, 0.32)
			mid = Color(0.14, 0.4, 0.56)
			light = Color(0.42, 0.76, 0.9)
			glow = Color(0.45, 0.92, 1.0)
			glow_hot = Color(0.82, 0.98, 1.0)
		"root":
			base = Color(0.2, 0.18, 0.12)
			mid = Color(0.34, 0.3, 0.18)
			light = Color(0.58, 0.52, 0.3)
			glow = Color(0.55, 1.0, 0.55)
			glow_hot = Color(0.82, 1.0, 0.72)
		"watch":
			base = Color(0.24, 0.26, 0.3)
			mid = Color(0.42, 0.46, 0.54)
			light = Color(0.74, 0.8, 0.9)
			glow = Color(0.72, 0.88, 1.0)
			glow_hot = Color(0.92, 0.98, 1.0)
		"frost":
			base = Color(0.2, 0.32, 0.44)
			mid = Color(0.4, 0.62, 0.78)
			light = Color(0.8, 0.92, 1.0)
			glow = Color(0.62, 0.94, 1.0)
			glow_hot = Color(0.92, 0.99, 1.0)
		"barrow":
			base = Color(0.18, 0.2, 0.18)
			mid = Color(0.32, 0.36, 0.3)
			light = Color(0.62, 0.7, 0.6)
			glow = Color(0.56, 1.0, 0.78)
			glow_hot = Color(0.86, 1.0, 0.92)
		"storm":
			base = Color(0.18, 0.22, 0.34)
			mid = Color(0.32, 0.42, 0.64)
			light = Color(0.7, 0.8, 0.98)
			glow = Color(0.82, 0.92, 1.0)
			glow_hot = Color(1.0, 1.0, 0.82)
		"crown":
			base = Color(0.14, 0.1, 0.22)
			mid = Color(0.3, 0.18, 0.42)
			light = Color(0.68, 0.48, 0.82)
			glow = Color(0.9, 0.58, 1.0)
			glow_hot = Color(1.0, 0.8, 1.0)

	_height = 3.8
	_radius = 1.05
	var mat := _body_mat(0.28, 0.86, 0.12)
	var glow_mat := _emit_mat(glow, 1.35)
	var s := RpgForms.Sculpt.new()

	match style:
		"briar":
			# Thorned beetle colossus (bug).
			_height = 3.1
			s.loft([[0.45, 0.95, 0.75, 0.0, 0.0],[0.95, 1.35, 1.0, 0.0, 0.0],[1.45, 1.55, 1.15, 0.0, -0.02],[1.95, 1.35, 1.0, 0.0, -0.02],[2.3, 0.9, 0.72, 0.0, 0.04]], 10, base, true, true, 0.0, mid)
			for i in 4:
				var by := 0.9 + float(i) * 0.38
				var w := 0.95 - float(i) * 0.1
				_plate(s, Vector3(0.0, by, -0.78), PackedVector2Array([Vector2(-w, -0.16), Vector2(w, -0.16), Vector2(w * 0.7, 0.2), Vector2(0.0, 0.28), Vector2(-w * 0.7, 0.2)]), 0.12, light if i % 2 == 0 else mid, 0.05, base)
			for side in [-1, 1]:
				s.tube([Vector3(0.22 * side, 1.75, -1.05), Vector3(0.55 * side, 1.65, -1.55), Vector3(0.25 * side, 1.55, -1.95)], [0.16, 0.12, 0.06], 5, light, true, true, glow_hot.darkened(0.2))
				for i in 3:
					var z := -0.55 + float(i) * 0.55
					var y0 := 1.2 - float(i) * 0.15
					s.tube([Vector3(0.75 * side, y0, z), Vector3(1.35 * side, y0 - 0.45, z + 0.1), Vector3(1.45 * side, 0.05, z - 0.1)], [0.12, 0.08, 0.05], 5, mid, true, true, base)
			for i in 5:
				s.spike(Vector3(0.0, 1.1 + float(i) * 0.22, 0.55 - float(i) * 0.05), Vector3(0.0, 0.7, 1.0), 0.38, 0.08, 4, light, Vector3(0.0, 0.08, 0.12), glow)
			s.tube([Vector3(0.0, 1.35, 1.0), Vector3(0.0, 1.65, 1.6), Vector3(0.0, 1.9, 2.1)], [0.38, 0.24, 0.08], 6, mid, true, true, glow)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			gs.gem(Vector3(0.18, 1.95, -1.28), 0.07, 0.06, 0.05, Color.WHITE, 6)
			gs.gem(Vector3(-0.18, 1.95, -1.28), 0.07, 0.06, 0.05, Color.WHITE, 6)
			gs.gem(Vector3(0.0, 1.25, -0.95), 0.14, 0.18, 0.08, Color.WHITE, 6)
			_commit(_visual, gs, glow_mat, false)

		"harvest":
			# Scythe-mantis harvest colossus (bug).
			_height = 3.4
			s.loft([[0.5, 0.72, 0.58, 0.0, 0.05],[1.1, 0.98, 0.72, 0.0, 0.02],[1.8, 1.0, 0.74, 0.0, -0.02],[2.4, 0.72, 0.56, 0.0, 0.02]], 9, base, true, true, 0.0, mid)
			s.loft([[2.35, 0.34, 0.3, 0.0, -0.55],[2.75, 0.44, 0.36, 0.0, -0.95],[2.65, 0.28, 0.24, 0.0, -1.3]], 7, mid, true, true, 0.0, light)
			for side in [-1, 1]:
				s.tube([Vector3(0.28 * side, 2.2, -0.8), Vector3(0.95 * side, 2.55, -1.2), Vector3(1.35 * side, 2.1, -1.75), Vector3(0.9 * side, 1.75, -1.45)], [0.12, 0.1, 0.08, 0.05], 5, light, true, true, glow_hot)
				s.tube([Vector3(0.35 * side, 1.75, -0.55), Vector3(0.75 * side, 1.35, -0.95), Vector3(0.45 * side, 1.1, -1.35)], [0.1, 0.08, 0.05], 5, mid, true, true, light)
				for i in 3:
					var z := -0.35 + float(i) * 0.5
					s.tube([Vector3(0.55 * side, 1.15 - float(i) * 0.1, z), Vector3(1.15 * side, 0.55, z + 0.08), Vector3(1.25 * side, 0.05, z - 0.08)], [0.1, 0.07, 0.04], 5, mid, true, true, base)
			for i in 3:
				for side in [-1, 1]:
					s.spike(Vector3(0.35 * side, 2.1 - float(i) * 0.35, 0.35 + float(i) * 0.2), Vector3(0.9 * side, 0.8, 0.6), 0.55, 0.1, 4, light, Vector3(0.1 * side, 0.1, 0.1), glow)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			gs.gem(Vector3(0.12, 2.7, -1.18), 0.05, 0.05, 0.04, Color.WHITE, 5)
			gs.gem(Vector3(-0.12, 2.7, -1.18), 0.05, 0.05, 0.04, Color.WHITE, 5)
			_commit(_visual, gs, glow_mat, false)

		"tide":
			# Tide leviathan serpent.
			_height = 3.2
			s.tube([Vector3(0.0, 0.35, 1.8), Vector3(0.45, 0.55, 1.0), Vector3(-0.35, 0.9, 0.2), Vector3(0.35, 1.35, -0.55), Vector3(-0.15, 1.95, -1.15), Vector3(0.0, 2.55, -1.7)], [0.55, 0.52, 0.48, 0.42, 0.32, 0.2], 9, base, true, true, mid)
			for i in 8:
				var t := float(i) / 7.0
				var by := 0.45 + t * 2.0
				var bz := 1.5 - t * 3.1
				_plate(s, Vector3(0.0, by, bz - 0.42), PackedVector2Array([Vector2(-0.28, -0.1), Vector2(0.28, -0.1), Vector2(0.18, 0.12), Vector2(0.0, 0.16), Vector2(-0.18, 0.12)]), 0.08, light, 0.03, mid)
			for i in 7:
				var t := float(i) / 6.0
				var y := 0.8 + t * 1.8
				var z := 1.0 - t * 2.7
				s.spike(Vector3(0.0, y, z + 0.25), Vector3(0.0, 0.9, 0.6), 0.52 - t * 0.03, 0.1, 4, light, Vector3(0.0, 0.12, 0.1), glow_hot.darkened(0.1))
				for side in [-1, 1]:
					s.spike(Vector3(0.28 * side, y - 0.1, z), Vector3(1.0 * side, 0.1, 0.1), 0.45 - t * 0.03, 0.08, 4, mid, Vector3(0.12 * side, 0.0, 0.0), light)
			s.loft([[2.45, 0.42, 0.36, 0.0, -1.6],[2.65, 0.58, 0.48, 0.0, -2.0],[2.62, 0.44, 0.38, 0.0, -2.45],[2.55, 0.2, 0.2, 0.0, -2.85]], 8, base, true, true, 0.0, mid)
			for side in [-1, 1]:
				s.spike(Vector3(0.16 * side, 2.45, -2.45), Vector3(0.0, -1.0, -0.3), 0.26, 0.05, 4, Color(0.95, 0.96, 0.98), Vector3(0.0, -0.1, -0.05), glow_hot)
			s.spike(Vector3(0.0, 0.35, 1.8), Vector3(0.0, -0.1, 1.0), 0.8, 0.18, 5, light, Vector3(0.0, 0.0, 0.2), glow)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			gs.gem(Vector3(0.14, 2.7, -2.35), 0.06, 0.05, 0.05, Color.WHITE, 5)
			gs.gem(Vector3(-0.14, 2.7, -2.35), 0.06, 0.05, 0.05, Color.WHITE, 5)
			_commit(_visual, gs, glow_mat, false)

		"root":
			# Ancient root wyrm dragon.
			_height = 3.9
			s.loft([[0.9, 0.9, 0.72, 0.0, 0.1],[1.5, 1.15, 0.9, 0.0, 0.06],[2.1, 1.25, 0.95, 0.0, 0.0],[2.6, 1.0, 0.8, 0.0, -0.04],[3.0, 0.7, 0.56, 0.0, 0.02]], 10, base, true, true, 0.0, mid)
			for i in 6:
				s.spike(Vector3(0.0, 1.0 + float(i) * 0.3, 0.62 - float(i) * 0.02), Vector3(0.0, 0.6, 1.0), 0.5, 0.12, 5, light, Vector3(0.0, 0.08, 0.12), glow_hot.darkened(0.2))
			for side in [-1, 1]:
				s.tube([Vector3(0.3 * side, 2.7, -0.7), Vector3(0.8 * side, 3.3, -0.9), Vector3(1.15 * side, 3.7, -0.6), Vector3(0.95 * side, 3.95, -0.2)], [0.12, 0.09, 0.06, 0.04], 5, mid, true, true, light)
				s.tube([Vector3(0.25 * side, 2.75, -0.75), Vector3(0.55 * side, 3.15, -1.15), Vector3(0.35 * side, 3.5, -1.35)], [0.08, 0.06, 0.035], 4, light, true, true, glow)
				s.tube([Vector3(0.6 * side, 1.2, 0.1), Vector3(0.78 * side, 0.55, 0.2), Vector3(0.72 * side, 0.05, -0.05)], [0.3, 0.2, 0.14], 6, mid, true, true, base)
				s.tube([Vector3(0.62 * side, 1.15, 0.75), Vector3(0.82 * side, 0.55, 0.95), Vector3(0.76 * side, 0.05, 0.72)], [0.26, 0.18, 0.12], 6, mid, true, true, base)
			s.tube([Vector3(0.0, 1.2, 0.75), Vector3(0.35, 0.9, 1.4), Vector3(-0.25, 1.1, 2.1), Vector3(0.1, 1.55, 2.8)], [0.42, 0.3, 0.2, 0.1], 7, mid, true, true, light)
			s.tube([Vector3(0.0, 2.45, -0.25), Vector3(0.0, 2.9, -0.85), Vector3(0.0, 3.05, -1.5)], [0.42, 0.3, 0.2], 7, mid, true, true, light)
			s.loft([[2.95, 0.34, 0.3, 0.0, -1.35],[3.05, 0.42, 0.36, 0.0, -1.75],[3.0, 0.28, 0.24, 0.0, -2.15]], 7, base, true, true, 0.0, mid)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			gs.gem(Vector3(0.12, 3.05, -1.95), 0.05, 0.05, 0.04, Color.WHITE, 5)
			gs.gem(Vector3(-0.12, 3.05, -1.95), 0.05, 0.05, 0.04, Color.WHITE, 5)
			gs.gem(Vector3(0.0, 2.0, -0.78), 0.16, 0.2, 0.08, Color.WHITE, 6)
			_commit(_visual, gs, glow_mat, false)

		"watch":
			# Stone watch-drake (armored dragon).
			_height = 3.8
			s.loft([[1.0, 0.95, 0.8, 0.0, 0.08],[1.55, 1.25, 1.0, 0.0, 0.04],[2.1, 1.35, 1.05, 0.0, 0.0],[2.55, 1.1, 0.85, 0.0, -0.04],[2.9, 0.75, 0.6, 0.0, 0.0]], 10, base, true, true, 0.0, mid)
			for i in 5:
				var by := 1.2 + float(i) * 0.32
				_plate(s, Vector3(0.0, by, -0.9), PackedVector2Array([Vector2(-0.62, -0.16), Vector2(0.62, -0.16), Vector2(0.72, 0.1), Vector2(0.0, 0.24), Vector2(-0.72, 0.1)]), 0.14, light if i % 2 == 0 else mid, 0.05, base)
			for side in [-1, 1]:
				var wing := Node3D.new()
				wing.position = Vector3(0.85 * side, 2.45, 0.1)
				_visual.add_child(wing)
				var ws := RpgForms.Sculpt.new()
				ws.tube([Vector3(0.0, 0.0, 0.0), Vector3(0.8 * side, 0.35, 0.2), Vector3(1.5 * side, 0.45, 0.55)], [0.16, 0.11, 0.06], 5, mid, true, true, light)
				ws.tube([Vector3(0.6 * side, 0.2, 0.2), Vector3(0.95 * side, -0.35, 0.8), Vector3(1.2 * side, -0.7, 1.1)], [0.07, 0.05, 0.03], 4, light)
				_commit(wing, ws, mat)
				s.tube([Vector3(0.7 * side, 1.25, 0.1), Vector3(0.85 * side, 0.55, 0.2), Vector3(0.8 * side, 0.05, -0.05)], [0.32, 0.22, 0.15], 6, mid, true, true, base)
				s.tube([Vector3(0.72 * side, 1.2, 0.8), Vector3(0.9 * side, 0.55, 0.95), Vector3(0.84 * side, 0.05, 0.72)], [0.28, 0.2, 0.14], 6, mid, true, true, base)
			s.tube([Vector3(0.0, 2.55, -0.2), Vector3(0.0, 2.95, -0.8), Vector3(0.0, 3.0, -1.45)], [0.44, 0.32, 0.22], 7, mid, true, true, light)
			s.loft([[2.9, 0.38, 0.34, 0.0, -1.35],[3.0, 0.48, 0.4, 0.0, -1.8],[2.95, 0.28, 0.24, 0.0, -2.2]], 7, base, true, true, 0.0, mid)
			s.spike(Vector3(0.0, 3.18, -1.45), Vector3(0.0, 0.5, -0.2), 0.42, 0.1, 4, light, Vector3(0.0, 0.08, -0.05), glow_hot)
			s.tube([Vector3(0.0, 1.35, 0.75), Vector3(0.2, 1.2, 1.35), Vector3(-0.1, 1.45, 2.0), Vector3(0.0, 1.85, 2.55)], [0.4, 0.28, 0.18, 0.08], 7, mid, true, true, light)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			gs.gem(Vector3(0.14, 2.98, -1.95), 0.05, 0.05, 0.04, Color.WHITE, 5)
			gs.gem(Vector3(-0.14, 2.98, -1.95), 0.05, 0.05, 0.04, Color.WHITE, 5)
			_commit(_visual, gs, glow_mat, false)

		"frost":
			# Frost crystal hydra (2 heads).
			_height = 3.7
			s.loft([[0.85, 1.0, 0.82, 0.0, 0.15],[1.4, 1.25, 1.0, 0.0, 0.05],[2.0, 1.2, 0.95, 0.0, -0.02],[2.45, 0.9, 0.72, 0.0, 0.0]], 10, base, true, true, 0.0, mid)
			for i in 6:
				s.spike(Vector3(0.0, 1.0 + float(i) * 0.28, 0.55), Vector3(0.0, 0.9, 0.8), 0.42, 0.1, 5, light, Vector3(0.0, 0.12, 0.12), glow_hot.darkened(0.1))
			for side in [-1, 1]:
				s.tube([Vector3(0.7 * side, 1.15, 0.2), Vector3(0.95 * side, 0.55, 0.3), Vector3(0.85 * side, 0.05, 0.0)], [0.3, 0.2, 0.14], 6, mid, true, true, base)
				var xo := 0.45 * float(side)
				s.tube([Vector3(xo * 0.4, 2.35, -0.3), Vector3(xo * 0.9, 2.9, -0.85), Vector3(xo * 1.0, 3.2, -1.35)], [0.26, 0.18, 0.13], 6, mid, true, true, light)
				s.loft([[3.12, 0.2, 0.18, xo, -1.25],[3.28, 0.28, 0.24, xo * 1.05, -1.6],[3.18, 0.16, 0.15, xo * 1.1, -1.95]], 6, base, true, true, 0.0, mid)
				s.spike(Vector3(xo * 1.05, 3.35, -1.45), Vector3(xo * 0.2, 0.8, -0.2), 0.28, 0.06, 4, light, Vector3(0.0, 0.1, 0.0), glow_hot)
			s.tube([Vector3(0.0, 1.3, 0.8), Vector3(-0.25, 1.1, 1.5), Vector3(0.1, 1.4, 2.2)], [0.4, 0.26, 0.12], 7, mid, true, true, light)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			for side in [-1, 1]:
				var xo := 0.45 * float(side)
				gs.gem(Vector3(xo * 1.05 + 0.05, 3.25, -1.75), 0.04, 0.04, 0.03, Color.WHITE, 5)
				gs.gem(Vector3(xo * 1.05 - 0.05, 3.25, -1.75), 0.04, 0.04, 0.03, Color.WHITE, 5)
			gs.gem(Vector3(0.0, 1.85, -0.88), 0.16, 0.2, 0.08, Color.WHITE, 6)
			_commit(_visual, gs, glow_mat, false)

		"barrow":
			# Grave hydra (3 heads, undead).
			_height = 3.9
			s.loft([[0.8, 1.0, 0.85, 0.0, 0.2],[1.3, 1.35, 1.05, 0.0, 0.1],[1.9, 1.45, 1.1, 0.0, 0.0],[2.35, 1.15, 0.9, 0.0, -0.05],[2.7, 0.8, 0.65, 0.0, 0.0]], 10, base, true, true, 0.0, mid)
			for i in 4:
				var by := 1.1 + float(i) * 0.35
				_plate(s, Vector3(0.0, by, -0.9 + float(i) * 0.04), PackedVector2Array([Vector2(-0.5, -0.14), Vector2(0.5, -0.14), Vector2(0.35, 0.14), Vector2(0.0, 0.2), Vector2(-0.35, 0.14)]), 0.1, light, 0.04, mid)
			for side in [-1, 1]:
				s.tube([Vector3(0.72 * side, 1.2, 0.15), Vector3(0.95 * side, 0.55, 0.25), Vector3(0.86 * side, 0.05, -0.05)], [0.32, 0.22, 0.15], 6, mid, true, true, base)
				s.tube([Vector3(0.72 * side, 1.15, 0.85), Vector3(0.95 * side, 0.55, 1.0), Vector3(0.86 * side, 0.05, 0.72)], [0.28, 0.2, 0.14], 6, mid, true, true, base)
			s.tube([Vector3(0.0, 1.35, 0.9), Vector3(0.25, 1.15, 1.55), Vector3(-0.2, 1.35, 2.2), Vector3(0.0, 1.7, 2.8)], [0.42, 0.3, 0.18, 0.08], 7, mid, true, true, light)
			var head_offsets := [-0.55, 0.0, 0.55]
			var head_heights := [3.15, 3.55, 3.1]
			for i in head_offsets.size():
				var xo: float = head_offsets[i]
				var hy: float = head_heights[i]
				s.tube([Vector3(xo * 0.35, 2.45, -0.35), Vector3(xo * 0.7, 2.95, -0.85), Vector3(xo * 0.85, hy, -1.35)], [0.28, 0.2, 0.14], 6, mid, true, true, light)
				s.loft([[hy - 0.08, 0.2, 0.18, xo * 0.85, -1.25],[hy + 0.05, 0.28, 0.24, xo * 0.9, -1.6],[hy - 0.02, 0.18, 0.16, xo * 0.95, -1.95]], 6, base, true, true, 0.0, mid)
				s.spike(Vector3(xo * 0.95, hy - 0.02, -1.9), Vector3(xo * 0.1, -0.2, -1.0), 0.22, 0.05, 4, light, Vector3(0.0, -0.05, -0.08), glow_hot)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			for i in head_offsets.size():
				var xo: float = head_offsets[i]
				var hy: float = head_heights[i]
				gs.gem(Vector3(xo * 0.9 + 0.06, hy + 0.02, -1.75), 0.04, 0.04, 0.035, Color.WHITE, 5)
				gs.gem(Vector3(xo * 0.9 - 0.06, hy + 0.02, -1.75), 0.04, 0.04, 0.035, Color.WHITE, 5)
			gs.gem(Vector3(0.0, 1.9, -0.95), 0.16, 0.2, 0.08, Color.WHITE, 6)
			_commit(_visual, gs, glow_mat, false)

		"storm":
			# Storm drake-hydra (2 heads + lightning wings).
			_height = 4.0
			s.loft([[0.95, 0.9, 0.75, 0.0, 0.1],[1.5, 1.15, 0.92, 0.0, 0.05],[2.05, 1.25, 1.0, 0.0, 0.0],[2.55, 1.0, 0.8, 0.0, -0.04],[2.95, 0.72, 0.58, 0.0, 0.02]], 10, base, true, true, 0.0, mid)
			for side in [-1, 1]:
				var wing := Node3D.new()
				wing.position = Vector3(0.75 * side, 2.45, 0.15)
				_visual.add_child(wing)
				var ws := RpgForms.Sculpt.new()
				ws.tube([Vector3(0.0, 0.0, 0.0), Vector3(1.0 * side, 0.7, 0.2), Vector3(1.9 * side, 1.0, 0.45), Vector3(2.4 * side, 0.35, 0.85)], [0.16, 0.12, 0.09, 0.05], 5, mid, true, true, light)
				ws.tube([Vector3(1.1 * side, 0.6, 0.35), Vector3(1.6 * side, -0.1, 1.0), Vector3(2.0 * side, -0.45, 1.45)], [0.07, 0.05, 0.03], 4, light)
				_commit(wing, ws, mat)
				s.tube([Vector3(0.65 * side, 1.2, 0.15), Vector3(0.85 * side, 0.55, 0.25), Vector3(0.78 * side, 0.05, -0.02)], [0.3, 0.2, 0.14], 6, mid, true, true, base)
				var xo := 0.4 * float(side)
				s.tube([Vector3(xo * 0.4, 2.45, -0.3), Vector3(xo * 0.9, 2.95, -0.9), Vector3(xo * 1.0, 3.35, -1.45)], [0.26, 0.18, 0.13], 6, mid, true, true, light)
				s.loft([[3.25, 0.2, 0.18, xo, -1.35],[3.4, 0.28, 0.24, xo * 1.05, -1.7],[3.3, 0.16, 0.15, xo * 1.1, -2.05]], 6, base, true, true, 0.0, mid)
				s.spike(Vector3(xo * 1.05, 3.5, -1.5), Vector3(xo * 0.25, 0.9, -0.2), 0.35, 0.06, 4, glow_hot, Vector3(0.0, 0.12, 0.0), light)
			s.tube([Vector3(0.0, 1.3, 0.75), Vector3(0.15, 1.15, 1.4), Vector3(-0.1, 1.45, 2.1), Vector3(0.0, 1.9, 2.7)], [0.4, 0.28, 0.18, 0.08], 7, mid, true, true, light)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			for side in [-1, 1]:
				var xo := 0.4 * float(side)
				gs.gem(Vector3(xo * 1.05 + 0.05, 3.36, -1.85), 0.04, 0.04, 0.03, Color.WHITE, 5)
				gs.gem(Vector3(xo * 1.05 - 0.05, 3.36, -1.85), 0.04, 0.04, 0.03, Color.WHITE, 5)
			gs.gem(Vector3(0.0, 2.0, -0.8), 0.16, 0.2, 0.08, Color.WHITE, 6)
			_commit(_visual, gs, glow_mat, false)

		"crown":
			# Crowned abyss hydra (4 heads).
			_height = 4.1
			s.loft([[0.85, 1.05, 0.9, 0.0, 0.18],[1.35, 1.4, 1.1, 0.0, 0.08],[1.95, 1.5, 1.15, 0.0, 0.0],[2.4, 1.2, 0.92, 0.0, -0.05],[2.8, 0.82, 0.68, 0.0, 0.0]], 10, base, true, true, 0.0, mid)
			for i in 4:
				var by := 1.15 + float(i) * 0.34
				_plate(s, Vector3(0.0, by, -0.92), PackedVector2Array([Vector2(-0.52, -0.14), Vector2(0.52, -0.14), Vector2(0.36, 0.14), Vector2(0.0, 0.22), Vector2(-0.36, 0.14)]), 0.1, light, 0.04, mid)
			for side in [-1, 1]:
				s.tube([Vector3(0.75 * side, 1.2, 0.2), Vector3(1.0 * side, 0.55, 0.3), Vector3(0.9 * side, 0.05, 0.0)], [0.32, 0.22, 0.15], 6, mid, true, true, base)
			s.tube([Vector3(0.0, 1.35, 0.9), Vector3(0.25, 1.15, 1.6), Vector3(-0.2, 1.4, 2.3), Vector3(0.0, 1.8, 2.95)], [0.44, 0.32, 0.2, 0.09], 7, mid, true, true, light)
			var head_offsets4 := [-0.75, -0.25, 0.25, 0.75]
			var head_heights4 := [3.0, 3.55, 3.6, 3.05]
			for i in head_offsets4.size():
				var xo: float = head_offsets4[i]
				var hy: float = head_heights4[i]
				s.tube([Vector3(xo * 0.25, 2.5, -0.35), Vector3(xo * 0.65, 3.0, -0.9), Vector3(xo * 0.85, hy, -1.35)], [0.24, 0.17, 0.12], 6, mid, true, true, light)
				s.loft([[hy - 0.08, 0.18, 0.16, xo * 0.85, -1.25],[hy + 0.05, 0.26, 0.22, xo * 0.9, -1.58],[hy - 0.02, 0.16, 0.14, xo * 0.95, -1.9]], 6, base, true, true, 0.0, mid)
				s.spike(Vector3(xo * 0.9, hy + 0.08, -1.4), Vector3(0.0, 0.5, -0.1), 0.2, 0.05, 4, glow_hot, Vector3(0.0, 0.08, 0.0), light)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			for i in head_offsets4.size():
				var xo: float = head_offsets4[i]
				var hy: float = head_heights4[i]
				gs.gem(Vector3(xo * 0.9 + 0.05, hy + 0.0, -1.72), 0.035, 0.035, 0.03, Color.WHITE, 5)
				gs.gem(Vector3(xo * 0.9 - 0.05, hy + 0.0, -1.72), 0.035, 0.035, 0.03, Color.WHITE, 5)
			gs.gem(Vector3(0.0, 1.95, -0.95), 0.16, 0.2, 0.08, Color.WHITE, 6)
			_commit(_visual, gs, glow_mat, false)

		_:
			# Inferno/default dragon colossus.
			_height = 3.9
			s.loft([[0.9, 0.8, 0.68, 0.0, 0.1],[1.4, 1.05, 0.85, 0.0, 0.06],[2.0, 1.2, 0.95, 0.0, 0.0],[2.5, 1.05, 0.82, 0.0, -0.04],[2.9, 0.72, 0.58, 0.0, 0.02]], 10, base, true, true, 0.0, mid)
			for i in 5:
				var by := 1.1 + float(i) * 0.34
				_plate(s, Vector3(0.0, by, -0.78 + float(i) * 0.03), PackedVector2Array([Vector2(-0.46, -0.12), Vector2(0.46, -0.12), Vector2(0.34, 0.12), Vector2(0.0, 0.18), Vector2(-0.34, 0.12)]), 0.1, light, 0.04, mid)
			for i in 7:
				var sy := 1.0 + float(i) * 0.28
				s.spike(Vector3(0.0, sy, 0.62 - float(i) * 0.02), Vector3(0.0, 0.5, 1.0), 0.42 + float(i % 2) * 0.08, 0.12, 5, light, Vector3(0.0, 0.1, 0.12), glow_hot.darkened(0.2))
			s.tube([Vector3(0.0, 1.25, 0.7), Vector3(0.18, 1.15, 1.3), Vector3(-0.12, 1.35, 1.95), Vector3(0.08, 1.7, 2.55), Vector3(0.0, 2.05, 3.0)], [0.42, 0.32, 0.22, 0.14, 0.06], 7, mid, true, true, light)
			for side in [-1, 1]:
				var wing := Node3D.new()
				wing.position = Vector3(0.7 * side, 2.35, 0.15)
				_visual.add_child(wing)
				var ws := RpgForms.Sculpt.new()
				ws.tube([Vector3(0.0, 0.0, 0.0), Vector3(0.9 * side, 0.55, 0.2), Vector3(1.7 * side, 0.85, 0.45), Vector3(2.2 * side, 0.35, 0.8)], [0.16, 0.12, 0.09, 0.05], 5, mid, true, true, light)
				_commit(wing, ws, mat)
				s.tube([Vector3(0.55 * side, 1.2, 0.1), Vector3(0.72 * side, 0.55, 0.2), Vector3(0.68 * side, 0.05, -0.05)], [0.28, 0.2, 0.14], 6, mid, true, true, base)
				s.tube([Vector3(0.62 * side, 1.15, 0.75), Vector3(0.78 * side, 0.55, 0.95), Vector3(0.74 * side, 0.05, 0.72)], [0.24, 0.17, 0.12], 6, mid, true, true, base)
			s.tube([Vector3(0.0, 2.45, -0.25), Vector3(0.0, 2.9, -0.8), Vector3(0.0, 3.05, -1.45)], [0.42, 0.3, 0.2], 7, mid, true, true, light)
			s.loft([[2.95, 0.34, 0.3, 0.0, -1.35],[3.05, 0.42, 0.36, 0.0, -1.75],[3.0, 0.28, 0.24, 0.0, -2.15]], 7, base, true, true, 0.0, mid)
			s.spike(Vector3(0.18, 3.08, -1.7), Vector3(0.5, 0.2, -1.2), 0.35, 0.07, 4, light, Vector3(0.05, 0.0, -0.1), glow_hot)
			s.spike(Vector3(-0.18, 3.08, -1.7), Vector3(-0.5, 0.2, -1.2), 0.35, 0.07, 4, light, Vector3(-0.05, 0.0, -0.1), glow_hot)
			_commit(_visual, s, mat)
			var gs := RpgForms.Sculpt.new()
			gs.gem(Vector3(0.12, 3.05, -1.95), 0.05, 0.05, 0.04, Color.WHITE, 5)
			gs.gem(Vector3(-0.12, 3.05, -1.95), 0.05, 0.05, 0.04, Color.WHITE, 5)
			gs.gem(Vector3(0.0, 2.05, -0.72), 0.16, 0.2, 0.08, Color.WHITE, 6)
			_commit(_visual, gs, glow_mat, false)

	# Common aura light.
	var plight := OmniLight3D.new()
	plight.light_color = glow
	plight.light_energy = 1.4
	plight.omni_range = 6.0
	plight.position = Vector3(0.0, 2.2, -0.6)
	_visual.add_child(plight)

func _build_ashen_sovereign() -> void:
	_height = 3.9
	_radius = 1.0
	var plate := Color(0.13, 0.11, 0.14)
	var plate_mid := Color(0.22, 0.18, 0.21)
	var plate_light := Color(0.36, 0.3, 0.3)
	var gold := Color(0.72, 0.52, 0.22)
	var gold_light := Color(0.95, 0.74, 0.34)
	var crimson := Color(0.36, 0.07, 0.07)
	var crimson_light := Color(0.56, 0.12, 0.1)
	var bone := Color(0.72, 0.64, 0.56)
	var ember := Color(1.0, 0.42, 0.12)
	var ember_hot := Color(1.0, 0.76, 0.32)
	var mat := _body_mat(0.3, 0.78, 0.18)
	var s := RpgForms.Sculpt.new()
	# Sweeping royal wraith body.
	s.loft([
		[0.06, 0.9, 0.7, 0.0, 0.08],
		[0.46, 0.78, 0.62, 0.0, 0.06],
		[1.0, 0.62, 0.5, 0.0, 0.04],
		[1.5, 0.52, 0.42, 0.0, 0.02],
		[1.98, 0.48, 0.38, 0.0, 0.0],
		[2.34, 0.52, 0.4, 0.0, -0.02],
		[2.62, 0.64, 0.44, 0.0, -0.04],
	], 12, plate, true, true, 0.0, plate_mid)
	# Armored cuirass with segmented plates.
	s.loft([
		[2.22, 0.54, 0.4, 0.0, -0.02],
		[2.52, 0.64, 0.45, 0.0, -0.04],
		[2.86, 0.78, 0.5, 0.0, -0.06],
		[3.14, 0.7, 0.46, 0.0, -0.04],
		[3.32, 0.46, 0.36, 0.0, -0.01],
		[3.42, 0.26, 0.24, 0.0, 0.0],
	], 12, plate_mid, true, true, 0.0, plate_light)
	_plate(s, Vector3(0.0, 2.8, -0.5), PackedVector2Array([
		Vector2(0.0, -0.46), Vector2(0.32, -0.24), Vector2(0.4, 0.12), Vector2(0.24, 0.36),
		Vector2(0.0, 0.46), Vector2(-0.24, 0.36), Vector2(-0.4, 0.12), Vector2(-0.32, -0.24),
	]), 0.12, plate_light, 0.07, plate)
	# Gold filigree collar and chest sigil.
	_plate(s, Vector3(0.0, 2.56, -0.46), PackedVector2Array([
		Vector2(-0.3, -0.18), Vector2(0.3, -0.18), Vector2(0.36, 0.1), Vector2(0.0, 0.2), Vector2(-0.36, 0.1),
	]), 0.09, gold.darkened(0.2), 0.045, plate)
	_diamond_plate(s, Vector3(0.0, 2.86, -0.62), 0.1, 0.34, 0.04, gold)
	_diamond_plate(s, Vector3(0.0, 2.86, -0.65), 0.055, 0.2, 0.035, ember_hot)
	# High flared collar of black iron and gold.
	s.loft([
		[3.2, 0.34, 0.27, 0.0, 0.0],
		[3.3, 0.42, 0.32, 0.0, 0.0],
		[3.4, 0.38, 0.3, 0.0, 0.0],
	], 10, gold.darkened(0.15), true, true, 0.0, gold)
	for i in 5:
		var ang := (float(i) - 2.0) * 0.44
		s.spike(Vector3(sin(ang) * 0.32, 3.3, -cos(ang) * 0.14 + 0.14), Vector3(sin(ang) * 0.55, 1.0, 0.25), 0.36 + 0.12 * float(2 - absi(i - 2)), 0.07, 5, plate_light, Vector3(0.0, 0.03, 0.03), gold)
	# Long crimson tattered skirt.
	_ragged_skirt(s, 2.56, 0.74, 0.56, 13, 1.95, 0.56, crimson, crimson_light, 0.74, 0.13, 1.1, 0.03)
	# Gold-trimmed tabard.
	s.push(RpgForms.xf(Vector3(0.0, 2.58, -0.56), Vector3(0.07, 0.0, 0.0)))
	s.tatter_slab(0.54, 1.9, crimson.darkened(0.1), 0.04, 0.16, 0.045, crimson)
	s.pop()
	for side in [-1, 1]:
		s.push(RpgForms.xf(Vector3(0.24 * side, 2.56, -0.59), Vector3(0.07, 0.0, 0.0)))
		s.tatter_slab(0.075, 1.78, gold, 0.035, 0.12, 0.03, gold.darkened(0.3))
		s.pop()
	_diamond_plate(s, Vector3(0.0, 1.86, -0.62), 0.11, 0.17, 0.03, gold)
	# Great crimson back banner on a spiked pole.
	s.push(RpgForms.xf(Vector3(0.0, 3.3, 0.52), Vector3(-0.1, PI, 0.0)))
	s.tatter_slab(0.86, 2.6, crimson, 0.045, 0.22, 0.05, crimson.darkened(0.25))
	s.pop()
	s.tube([Vector3(0.0, 2.2, 0.5), Vector3(0.0, 3.3, 0.56), Vector3(0.0, 4.1, 0.6)], [0.055, 0.05, 0.035], 6, gold.darkened(0.2), true, true, gold)
	s.spike(Vector3(0.0, 4.06, 0.6), Vector3(0.0, 1.0, 0.1), 0.5, 0.075, 5, gold, Vector3.ZERO, gold_light)
	# Towering layered pauldrons with gold rims and horns.
	for side in [-1, 1]:
		s.push(RpgForms.xf(Vector3(0.82 * side, 3.06, 0.0)))
		s.loft([
			[-0.2, 0.32, 0.3, 0.08 * side, 0.0],
			[-0.02, 0.4, 0.35, 0.09 * side, 0.0],
			[0.18, 0.36, 0.31, 0.08 * side, 0.02],
			[0.32, 0.18, 0.15, 0.06 * side, 0.05],
		], 9, plate_light, true, true, 0.0, plate)
		_plate(s, Vector3(0.09 * side, 0.02, -0.32), PackedVector2Array([
			Vector2(-0.24, 0.1), Vector2(0.18, 0.2), Vector2(0.32, 0.0), Vector2(0.14, -0.2), Vector2(-0.2, -0.13),
		]), 0.085, gold, 0.045, plate)
		_plate(s, Vector3(0.09 * side, 0.02, -0.38), PackedVector2Array([
			Vector2(-0.13, 0.05), Vector2(0.1, 0.11), Vector2(0.17, 0.0), Vector2(0.07, -0.11), Vector2(-0.11, -0.07),
		]), 0.05, plate_mid, 0.025, plate)
		# Sweeping crown-horns off each shoulder.
		s.tube([
			Vector3(0.1 * side, 0.24, 0.02), Vector3(0.36 * side, 0.42, 0.06),
			Vector3(0.5 * side, 0.68, 0.12), Vector3(0.44 * side, 0.92, 0.06),
		], [0.1, 0.082, 0.055, 0.01], 5, plate_mid, true, true, gold)
		s.spike(Vector3(0.08 * side, 0.26, 0.02), Vector3(0.25 * side, 1.0, 0.1), 0.48, 0.09, 5, plate_light, Vector3(0.04 * side, 0.05, 0.02), gold)
		s.spike(Vector3(0.26 * side, 0.16, -0.08), Vector3(0.9 * side, 0.7, -0.2), 0.38, 0.075, 5, plate, Vector3(0.03 * side, 0.04, 0.0), gold)
		s.pop()
	# Ring of tassets.
	_ragged_skirt(s, 2.24, 0.64, 0.46, 11, 0.92, 0.36, plate_mid, plate_light, 0.5, 0.16, 3.0, 0.0)
	_commit(_visual, s, mat)

	# Furnace heart glow and seam cracks.
	var glow_mat := _emit_mat(ember, 1.4)
	var gs := RpgForms.Sculpt.new()
	gs.gem(Vector3(0.0, 2.86, -0.68), 0.06, 0.17, 0.04, Color.WHITE, 4)
	gs.gem(Vector3(0.0, 1.86, -0.645), 0.055, 0.08, 0.03, Color.WHITE, 4)
	gs.tube([Vector3(0.0, 2.68, -0.58), Vector3(0.14, 2.52, -0.56), Vector3(0.3, 2.46, -0.48)], [0.03, 0.026, 0.012], 4, Color.WHITE)
	gs.tube([Vector3(0.0, 2.62, -0.58), Vector3(-0.16, 2.46, -0.54), Vector3(-0.34, 2.38, -0.46)], [0.03, 0.026, 0.012], 4, Color.WHITE)
	gs.tube([Vector3(0.0, 4.02, 0.6), Vector3(0.0, 4.24, 0.62)], [0.045, 0.01], 5, Color.WHITE)
	# Molten crown eyes at the collar.
	for side in [-1, 1]:
		gs.gem(Vector3(0.24 * side, 3.46, -0.22), 0.05, 0.065, 0.03, Color.WHITE, 4)
	_commit(_visual, gs, glow_mat, false)

	# Horned skull crown head.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 3.42, -0.06)
	_visual.add_child(_head)
	var hs := RpgForms.Sculpt.new()
	# Deep hood crown behind the skull.
	hs.loft([
		[-0.14, 0.34, 0.24, 0.0, 0.14],
		[0.12, 0.37, 0.26, 0.0, 0.14],
		[0.42, 0.3, 0.23, 0.0, 0.17],
		[0.68, 0.14, 0.12, 0.0, 0.24],
		[0.82, 0.02, 0.02, 0.0, 0.32],
	], 10, crimson.darkened(0.12), true, true, 0.0, crimson_light)
	_skull(hs, 0.0, 1.5, bone, plate.darkened(0.1))
	for f in 6:
		var fx := (float(f) - 2.5) * 0.06
		hs.spike(Vector3(fx, -0.09, -0.17), Vector3(0.0, -1.0, -0.2), 0.085, 0.02, 4, bone.lightened(0.1))
	# Tall golden crown with jagged spires.
	hs.loft([
		[0.24, 0.23, 0.21, 0.0, -0.005],
		[0.31, 0.26, 0.23, 0.0, -0.005],
		[0.38, 0.24, 0.21, 0.0, -0.005],
	], 11, gold, true, true, 0.0, gold_light)
	for i in 9:
		var ang := (float(i) - 4.0) * 0.3
		var h := 0.34 + 0.24 * float(4 - absi(i - 4)) / 4.0
		var base := Vector3(sin(ang) * 0.24, 0.35, -cos(ang) * 0.19 + 0.02)
		hs.spike(base, Vector3(sin(ang) * 0.42, 1.0, -cos(ang) * 0.32), h, 0.07, 5, gold.darkened(0.1), Vector3(0.0, 0.04, 0.0), gold_light)
	# Great curved demon horns wrapping back from the temples.
	for side in [-1, 1]:
		hs.tube([
			Vector3(0.19 * side, 0.22, 0.0), Vector3(0.4 * side, 0.36, 0.06),
			Vector3(0.56 * side, 0.58, 0.16), Vector3(0.56 * side, 0.86, 0.34), Vector3(0.42 * side, 1.02, 0.52),
		], [0.095, 0.08, 0.06, 0.036, 0.008], 5, plate, true, true, gold.darkened(0.1))
		hs.tube([
			Vector3(0.42 * side, 0.4, 0.07), Vector3(0.62 * side, 0.42, 0.18), Vector3(0.72 * side, 0.56, 0.3),
		], [0.04, 0.028, 0.008], 5, plate_mid, true, true, gold)
		hs.spike(Vector3(0.12 * side, 0.4, -0.02), Vector3(0.25 * side, 0.9, 0.1), 0.28, 0.045, 5, gold.darkened(0.15), Vector3.ZERO, gold_light)
		# Cheek guards framing the skull.
		_diamond_plate(hs, Vector3(0.27 * side, 0.08, -0.06), 0.055, 0.16, 0.035, gold.darkened(0.15))
	_commit(_head, hs, mat)
	var head_glow := RpgForms.Sculpt.new()
	_eye_gem(head_glow, Vector3(-0.105, 0.115, -0.3), 0.085, 0.048, -0.28)
	_eye_gem(head_glow, Vector3(0.105, 0.115, -0.3), 0.085, 0.048, 0.28)
	_diamond_plate(head_glow, Vector3(0.0, 0.32, -0.285), 0.055, 0.09, 0.025, Color.WHITE)
	_commit(_head, head_glow, _emit_mat(ember_hot, 1.5), false)

	# Armored arms with clawed gauntlets and furnace cracks.
	for side in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.76 * side, 2.86, 0.0)
		shoulder.set_meta("side", side)
		shoulder.set_meta("rest_x", 0.12)
		shoulder.set_meta("rest_z", 0.16 * float(side))
		_visual.add_child(shoulder)
		_arm_pivots.append(shoulder)
		var arm := RpgForms.Sculpt.new()
		arm.tube([
			Vector3(0.02 * side, 0.02, 0.0), Vector3(0.09 * side, -0.34, 0.0),
			Vector3(0.13 * side, -0.66, -0.02),
		], [Vector2(0.19, 0.18), Vector2(0.165, 0.155), Vector2(0.15, 0.14)], 8, plate_mid, true, true, plate_light)
		arm.loft([
			[-0.74, 0.17, 0.16, 0.135 * side, -0.025],
			[-0.68, 0.2, 0.185, 0.13 * side, -0.02],
			[-0.62, 0.165, 0.15, 0.125 * side, -0.015],
		], 8, gold, true, true, 0.0, gold_light)
		arm.spike(Vector3(0.2 * side, -0.68, 0.06), Vector3(0.6 * side, -0.2, 0.6), 0.32, 0.07, 5, plate_light, Vector3(0.0, 0.02, 0.03), gold)
		arm.tube([
			Vector3(0.13 * side, -0.66, -0.02), Vector3(0.17 * side, -0.98, -0.06),
			Vector3(0.19 * side, -1.3, -0.1),
		], [Vector2(0.155, 0.15), Vector2(0.19, 0.18), Vector2(0.17, 0.165)], 8, plate_light, true, true, plate_mid)
		_plate(arm, Vector3(0.17 * side, -0.98, -0.23), PackedVector2Array([
			Vector2(-0.15, 0.22), Vector2(0.18, 0.17), Vector2(0.21, -0.05), Vector2(0.06, -0.26), Vector2(-0.14, -0.19),
		]), 0.07, gold, 0.04, plate)
		_plate(arm, Vector3(0.17 * side, -0.98, -0.28), PackedVector2Array([
			Vector2(-0.07, 0.11), Vector2(0.09, 0.085), Vector2(0.1, -0.025), Vector2(0.03, -0.13), Vector2(-0.07, -0.095),
		]), 0.045, plate_mid, 0.025, plate)
		arm.loft([
			[-1.2, 0.19, 0.18, 0.18 * side, -0.08],
			[-1.15, 0.21, 0.2, 0.175 * side, -0.075],
			[-1.1, 0.18, 0.17, 0.17 * side, -0.07],
		], 8, gold.darkened(0.1))
		# Gauntlet fist and long talons.
		arm.loft([
			[-1.68, 0.17, 0.16, 0.22 * side, -0.14],
			[-1.52, 0.24, 0.215, 0.22 * side, -0.14],
			[-1.34, 0.21, 0.19, 0.2 * side, -0.125],
		], 9, plate_mid, true, true, 0.0, plate_light)
		for f in 4:
			var fx := (float(f) - 1.5) * 0.07
			arm.spike(Vector3(0.22 * side + fx, -1.64, -0.24), Vector3(fx * 0.8 + 0.12 * side, -0.9, -0.45), 0.48, 0.065, 5, bone, Vector3(0.0, -0.06, -0.16), gold)
		arm.spike(Vector3(0.08 * side, -1.42, -0.12), Vector3(-0.4 * side, -0.55, -0.75), 0.38, 0.058, 5, plate_light, Vector3(0.0, -0.04, -0.1), gold)
		# Ember cracks along the forearm.
		var cs := RpgForms.Sculpt.new()
		cs.tube([Vector3(0.15 * side, -0.74, -0.2), Vector3(0.18 * side, -0.96, -0.25), Vector3(0.2 * side, -1.16, -0.27)], [0.026, 0.032, 0.018], 4, Color.WHITE)
		cs.tube([Vector3(0.17 * side, -0.94, -0.25), Vector3(0.29 * side, -0.84, -0.18)], [0.024, 0.012], 4, Color.WHITE)
		cs.tube([Vector3(0.19 * side, -1.1, -0.27), Vector3(0.3 * side, -1.02, -0.19)], [0.022, 0.012], 4, Color.WHITE)
		_commit(shoulder, cs, glow_mat, false)
		_commit(shoulder, arm, mat)
	# Embers drifting around the Sovereign.
	var motes := RpgForms.Sculpt.new()
	for i in 7:
		var ang := float(i) * TAU / 7.0 + 0.3
		var c := Vector3(cos(ang) * 1.2, 1.0 + 0.36 * float(i % 4), sin(ang) * 1.1 + 0.05)
		motes.push(RpgForms.xf(c, Vector3(0.45, float(i) * 1.1, 0.35)))
		motes.gem(Vector3.ZERO, 0.055, 0.14, 0.055, Color.WHITE, 4, Color.WHITE, 0.05)
		motes.pop()
	_commit(_visual, motes, _emit_mat(ember, 1.2), false)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.48, 0.18)
	light.light_energy = 1.3
	light.omni_range = 6.5
	light.position = Vector3(0.0, 2.7, -0.5)
	_visual.add_child(light)


## Shared ink pass for named elites, built once per monster instance.
func _outline_pass() -> ShaderMaterial:
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = OUTLINE_SHADER
		_outline_material.set_shader_parameter("outline_color", Color(0.05, 0.02, 0.03, 1.0))
		_outline_material.set_shader_parameter("outline_width", 0.005)
	return _outline_material

func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = _radius
	shape.height = maxf(_height, _radius * 2.0 + 0.1)
	if _collision != null:
		_collision.shape = shape
		_collision.position = Vector3(0.0, _height * 0.5, 0.0)

func _build_health_bar() -> void:
	_bar_root = Node3D.new()
	_bar_root.name = "HealthBar"
	_bar_root.position = Vector3(0.0, _height + 0.45, 0.0)
	add_child(_bar_root)

	# A single shader-drawn pill replaces the old pair of scaled quads: the
	# billboard keeps its true size while the fill moves through shader
	# uniforms, so the bar never stretches or snaps as the camera moves.
	_bar_material = ShaderMaterial.new()
	_bar_material.shader = HP_BAR_SHADER
	_bar_material.render_priority = 3
	_bar_material.set_shader_parameter("ratio", 1.0)
	_bar_material.set_shader_parameter("ghost", 1.0)
	if boss:
		# The named elite wears a hot ember rim instead of gold.
		_bar_material.set_shader_parameter("rim_color", Color(1.0, 0.62, 0.3, 0.95))

	var bar := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.55, 0.2) if boss else Vector2(1.3, 0.15)
	mesh.material = _bar_material
	bar.mesh = mesh
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_root.add_child(bar)

	# A small live tally riding the bar, e.g. "48 / 70".
	_hp_label = Label3D.new()
	_hp_label.font_size = 40 if boss else 32
	_hp_label.pixel_size = 0.0026
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.no_depth_test = true
	_hp_label.outline_size = 12
	_hp_label.outline_modulate = Color(0.04, 0.03, 0.02, 1.0)
	_hp_label.modulate = Color(1.0, 0.95, 0.85, 0.92)
	_hp_label.render_priority = 4
	_bar_root.add_child(_hp_label)

	_name_label = Label3D.new()
	_name_label.text = display_name.to_upper()
	_name_label.font_size = 56 if boss else 44
	_name_label.pixel_size = 0.0032
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.no_depth_test = true
	_name_label.outline_size = 16
	_name_label.outline_modulate = Color(0.05, 0.035, 0.02, 1.0)
	_name_label.modulate = Color(1.0, 0.72, 0.52, 1.0) if boss else Color(0.94, 0.86, 0.68, 1.0)
	_name_label.position = Vector3(0.0, 0.19, 0.0)
	_bar_root.add_child(_name_label)
	_update_health_bar()

func _update_health_bar() -> void:
	_bar_ratio = clampf(health / maxf(max_health, 0.001), 0.0, 1.0)
	if _bar_ghost < _bar_ratio:
		# Heals snap the ghost forward to the truth immediately.
		_bar_ghost = _bar_ratio
	if _bar_material != null:
		_bar_material.set_shader_parameter("ratio", _bar_ratio)
		_bar_material.set_shader_parameter("ghost", _bar_ghost)
	if _hp_label != null:
		var text := "%d/%d" % [roundi(health), roundi(max_health)]
		if text != _hp_label.text:
			_hp_label.text = text

## The pale wound trail lingers where the last hits landed, then bleeds down
## toward the true fill after half a second — the same trick the HUD bars use.
func _update_bar_ghost(delta: float) -> void:
	if _bar_ghost <= _bar_ratio or _time - _last_hit_time < 0.5:
		return
	_bar_ghost = maxf(_bar_ratio, _bar_ghost - delta * 0.85)
	if _bar_material != null:
		_bar_material.set_shader_parameter("ghost", _bar_ghost)

# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _dead:
		return
	_update_status(delta)
	if _dead:
		return
	_update_bar_ghost(delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_update_bar_visibility()

	if _distract_time > 0.0:
		_update_distracted(delta)
		return

	if dormant or _player == null:
		# Named elites other than the Warden stir when the hero trespasses
		# close enough — the Warden keeps its shrine-bound story.
		if dormant and boss and variant != "briar_warden" \
				and is_instance_valid(_player) \
				and global_position.distance_to(_player.global_position) < 9.0:
			awaken()
		_idle(delta)
		return

	var offset := _player.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var speed := move_speed * _slow_multiplier()

	# Aggro behaves like a proper RPG encounter: the monster notices the hero
	# up close, gives up when they slip beyond its attention span, and never
	# drags itself past the leash around its home turf. No more conga lines
	# trailing the player across the whole Reach.
	if not _chasing:
		if distance <= aggro_range:
			_chasing = true
	elif distance > deaggro_range \
			or global_position.distance_to(_spawn_position) > leash_range:
		_chasing = false

	# A wolf mid-pounce flies on its own clock: crouch, launch, land.
	if _attack_type == "pounce" and _swing > 0.0:
		_update_pounce_motion(delta)
		_update_swing(delta)
		_animate(delta, distance)
		return

	if _chasing and distance > 0.01:
		var to_player := offset / distance
		if distance > attack_range * 0.78:
			var desired := to_player * speed
			velocity.x = lerpf(velocity.x, desired.x, 1.0 - exp(-7.0 * delta))
			velocity.z = lerpf(velocity.z, desired.z, 1.0 - exp(-7.0 * delta))
		else:
			velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-10.0 * delta))
			velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-10.0 * delta))
		if distance <= _attack_trigger_range() and _attack_cooldown <= 0.0 and _swing <= 0.0:
			_begin_attack()
		var wanted_yaw := atan2(-to_player.x, -to_player.z)
		rotation.y = lerp_angle(rotation.y, wanted_yaw, 1.0 - exp(-6.0 * delta))
	else:
		# Off the chase, it drifts home — knitting any wounds back together on
		# the way, the way resting monsters do between fights.
		health = minf(max_health, health + max_health * 0.08 * delta)
		_update_health_bar()
		var home := _spawn_position - global_position
		home.y = 0.0
		if home.length() > 1.2:
			var desired := home.normalized() * speed * 0.45
			velocity.x = lerpf(velocity.x, desired.x, 1.0 - exp(-3.0 * delta))
			velocity.z = lerpf(velocity.z, desired.z, 1.0 - exp(-3.0 * delta))
		else:
			velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-4.0 * delta))
			velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-4.0 * delta))
		if home.length() > 2.0:
			rotation.y = lerp_angle(rotation.y, atan2(-home.x, -home.z), 1.0 - exp(-2.0 * delta))

	# Attacks root the beast in place — the pounce drives its own motion.
	if _swing > 0.0 and _attack_type != "pounce":
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-12.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-12.0 * delta))

	if not _wisp:
		velocity.y = -20.0
	else:
		velocity.y = 0.0
	move_and_slide()
	if _wisp:
		global_position.y = _spawn_position.y

	_update_swing(delta)
	_animate(delta, distance)

func _idle(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-4.0 * delta))
	velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-4.0 * delta))
	if not _wisp:
		velocity.y = -20.0
	else:
		velocity.y = 0.0
	move_and_slide()
	_update_swing(delta)
	_animate(delta, 999.0)

## An illusion clone pulls nearby enemies off the hero for a few seconds. The
## monster chases the decoy and swings at it, but cannot damage the real player
## while distracted.
func _update_distracted(delta: float) -> void:
	var offset := _distract_point - global_position
	offset.y = 0.0
	var distance := offset.length()
	var speed := move_speed * _slow_multiplier()
	if distance > 1.45:
		var desired := (offset / maxf(distance, 0.01)) * speed
		velocity.x = lerpf(velocity.x, desired.x, 1.0 - exp(-7.0 * delta))
		velocity.z = lerpf(velocity.z, desired.z, 1.0 - exp(-7.0 * delta))
		rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), 1.0 - exp(-6.0 * delta))
	else:
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-10.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-10.0 * delta))
		if _swing <= 0.0 and _attack_cooldown <= 0.0:
			_attack_type = "claw"
			_attack_total = float(ATTACK_TIMELINES["claw"])
			_attack_flags.clear()
			_swing = _attack_total
			_attack_cooldown = attack_interval
	if not _wisp:
		velocity.y = -20.0
	else:
		velocity.y = 0.0
	move_and_slide()
	if _wisp:
		global_position.y = _spawn_position.y
	_update_swing(delta)
	_animate(delta, distance)

func _update_status(delta: float) -> void:
	_special_cooldown = maxf(0.0, _special_cooldown - delta)
	if _slow_time > 0.0:
		_slow_time = maxf(0.0, _slow_time - delta)
		if _slow_time <= 0.0:
			_slow_factor = 1.0
	if _distract_time > 0.0:
		_distract_time = maxf(0.0, _distract_time - delta)
	if _poison_time > 0.0:
		_poison_time = maxf(0.0, _poison_time - delta)
		_poison_tick -= delta
		if _poison_tick <= 0.0:
			_poison_tick = 1.0
			take_damage(_poison_dps, _poison_source)

func _slow_multiplier() -> float:
	return _slow_factor if _slow_time > 0.0 else 1.0

func _begin_attack() -> void:
	var type := _choose_attack()
	_attack_type = type
	_attack_total = float(ATTACK_TIMELINES.get(type, 0.5))
	_attack_flags.clear()
	_swing = _attack_total
	_attack_cooldown = attack_interval
	if type == "pounce":
		_special_cooldown = 4.0
		var target_ok := _player != null and is_instance_valid(_player)
		_pounce_target = _player.global_position if target_ok else global_position
	elif type == "slam" or type == "volley":
		_special_cooldown = 4.5
	elif type == "nova":
		_special_cooldown = 5.0

## Pick the attack this swing will perform. Wisps and imps lob bolts; the bosses
## alternate their named specials on a cooldown and sweep otherwise; wolves and
## hounds pounce from a hop's distance and claw up close; wights scythe.
func _choose_attack() -> String:
	var distance := 999.0
	if _player != null and is_instance_valid(_player):
		distance = global_position.distance_to(_player.global_position)
	if _wisp:
		return "bolt"
	if boss:
		# Unique colossus patterns per realm/style.
		if not _colossus_style.is_empty():
			return _choose_colossus_attack(distance)
		if _special_cooldown <= 0.0:
			if variant == "barrow_king" or variant == "ember_tyrant" or variant == "ashen_sovereign":
				return "nova" if distance <= 5.5 else "volley"
			return "slam" if distance <= 4.2 else "volley"
		return "sweep"
	if variant == "barrow_wight" or variant == "frost_wraith" or variant == "grave_knight":
		return "sweep"
	if variant == "ash_revenant" or variant == "cinder_colossus":
		return "slam" if distance <= 4.2 else "volley"
	if _is_wolf() and _special_cooldown <= 0.0 and distance > attack_range * 1.05:
		return "pounce"
	return "claw"

func _choose_colossus_attack(distance: float) -> String:
	# Each realm colossus gets a distinct skill cycle/pattern.
	_colossus_combo += 1
	var c := _colossus_combo
	match _colossus_style:
		"briar":
			# Thorned beetle: burrow slam, thorn volley, savage sweep.
			if _special_cooldown <= 0.0:
				if distance > 5.0:
					return "volley" # Thorn Spit Barrage
				return "slam" if c % 2 == 0 else "nova" # Burrow Quake / Thorn Ring
			return "sweep" if c % 2 == 0 else "claw"
		"harvest":
			# Scythe mantis: blistering dashes and blade flurries.
			if _special_cooldown <= 0.0 and distance > 4.0:
				return "pounce" # Reaping Dash
			if _special_cooldown <= 0.0:
				return "volley" if c % 2 == 0 else "sweep" # Blade Fan / Scythe Arc
			return "sweep" if c % 3 == 0 else "claw"
		"tide":
			# Leviathan serpent: water jets, crashing body, tail sweep.
			if _special_cooldown <= 0.0:
				if distance > 6.0:
					return "bolt" # Tidal Jet
				return "slam" if c % 2 == 0 else "volley" # Tidal Crash / Brine Barrage
			return "sweep"
		"root":
			# Root wyrm dragon: quake, root eruption, spore barrage.
			if _special_cooldown <= 0.0:
				if distance > 6.5:
					return "volley" # Spore Barrage
				return "nova" if c % 2 == 0 else "slam" # Root Eruption / Vine Quake
			return "sweep" if c % 2 == 0 else "claw"
		"watch":
			# Stone watch-drake: crushing slam, shard barrage, wing sweep.
			if _special_cooldown <= 0.0:
				return "slam" if distance <= 4.8 else "volley" # Stone Crush / Shard Barrage
			return "sweep" if c % 2 == 0 else "claw"
		"frost":
			# Frost crystal hydra: ice ring, shard volley, frost breath bolt.
			if _special_cooldown <= 0.0:
				if distance > 6.0:
					return "bolt" # Frost Breath
				return "nova" if c % 2 == 0 else "volley" # Crystal Ring / Ice Shards
			return "sweep"
		"barrow":
			# Grave hydra: grave eruption, soul volley, gnash sweep.
			if _special_cooldown <= 0.0:
				return "nova" if distance <= 5.5 else "volley" # Grave Eruption / Soul Barrage
			return "sweep" if c % 2 == 0 else "claw"
		"storm":
			# Storm drake-hydra: lightning bolt, thunder slam, storm barrage.
			if _special_cooldown <= 0.0:
				if distance > 7.0:
					return "bolt" # Lightning Lance
				return "slam" if c % 2 == 0 else "volley" # Thunder Stomp / Storm Barrage
			return "sweep"
		"crown":
			# Crowned abyss hydra: most varied royal pattern.
			if _special_cooldown <= 0.0:
				var pick := c % 3
				if pick == 0:
					return "nova" # Abyss Crown Ring
				elif pick == 1:
					return "volley" # Void Barrage
				return "slam" # Royal Crush
			return "sweep" if c % 2 == 0 else "claw"
		"inferno":
			# Magma dragon: magma slam, fire barrage, eruption ring, flame bolt.
			if _special_cooldown <= 0.0:
				if distance > 7.0:
					return "bolt" # Fire Breath Bolt
				var pick := c % 3
				if pick == 0:
					return "slam" # Magma Slam
				elif pick == 1:
					return "volley" # Fire Barrage
				return "nova" # Magma Eruption Ring
			return "sweep" if c % 2 == 0 else "claw"
		_:
			if _special_cooldown <= 0.0:
				return "slam" if distance <= 4.2 else "volley"
			return "sweep"


func _is_wolf() -> bool:
	return variant == "briar_wolf" or variant == "ember_hound" or variant == "obsidian_stalker"

## How close the hero must be before this monster starts a swing. Specials
## reach further than the basic strike so the boss can open from range.
func _attack_trigger_range() -> float:
	if boss and _special_cooldown <= 0.0:
		return maxf(attack_range, 6.0)
	if _is_wolf() and _special_cooldown <= 0.0:
		return attack_range + 2.4
	return attack_range

func _update_swing(delta: float) -> void:
	if _swing <= 0.0:
		return
	_swing = maxf(0.0, _swing - delta)
	var p := 1.0 - _swing / maxf(_attack_total, 0.001)
	match _attack_type:
		"claw":
			if p >= 0.52 and _a_once("hit"):
				var forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
				_spawn_dust_puff(global_position + forward * 1.1, Color(0.62, 0.55, 0.4, 0.6))
				if _player_in_reach(attack_range + 0.6):
					_strike_player(damage)
		"sweep":
			if p >= 0.55 and _a_once("hit"):
				_spawn_arc_fx(_theme("arc", Color(1.0, 0.55, 0.25, 0.9)), 2.9, 0.32, 200.0, _height * 0.75)
				if _player_in_reach(attack_range + 1.0):
					_strike_player(damage)
		"slam":
			if p >= 0.2 and _a_once("telegraph"):
				# A faint ring marks the impact zone while the arms rise.
				var tcol := Color(1.0, 0.4, 0.18, 0.3)
				match _colossus_style:
					"briar": tcol = Color(0.55, 0.9, 0.35, 0.28)
					"tide": tcol = Color(0.35, 0.75, 1.0, 0.28)
					"root": tcol = Color(0.6, 0.85, 0.35, 0.28)
					"watch": tcol = Color(0.95, 0.82, 0.45, 0.28)
					"storm": tcol = Color(0.75, 0.9, 1.0, 0.28)
					"crown": tcol = Color(0.95, 0.65, 1.0, 0.28)
					"inferno": tcol = Color(1.0, 0.45, 0.15, 0.3)
				_shock_ring(_slam_spot(), 3.6, tcol)
			if p >= 0.58 and _a_once("hit"):
				_slam_impact()
		"volley":
			if p >= 0.45 and _a_once("cast"):
				_thorn_volley()
		"bolt":
			if p >= 0.55 and _a_once("cast"):
				_cast_bolt()
		"pounce":
			if p >= 0.62 and _a_once("pounce_land"):
				_pounce_impact()
		"nova":
			if p >= 0.15 and _a_once("telegraph"):
				# Faint rings mark each pillar spot while the boss rises.
				var tcol := _theme("ring", Color(0.5, 0.85, 1.0, 0.9))
				match _colossus_style:
					"briar": tcol = Color(0.6, 0.95, 0.35, 0.9)
					"root": tcol = Color(0.55, 0.85, 0.3, 0.9)
					"frost": tcol = Color(0.7, 0.92, 1.0, 0.9)
					"barrow": tcol = Color(0.45, 1.0, 0.72, 0.9)
					"crown": tcol = Color(0.9, 0.55, 1.0, 0.9)
					"inferno": tcol = Color(1.0, 0.5, 0.16, 0.9)
				for i in _nova_count():
					_shock_ring(_nova_spot(i), 1.3, tcol * Color(1.0, 1.0, 1.0, 0.35))
			if p >= 0.55 and _a_once("erupt"):
				_nova_erupt()
	if _swing <= 0.0 and not _dead:
		# The swing is over: fold every posed limb back to rest.
		_visual.scale = Vector3.ONE
		_visual.rotation.x = 0.0
		_visual.rotation.z = 0.0
		_visual.position.z = 0.0
		_visual.position.y = 0.0
		for arm in _arm_pivots:
			arm.rotation = Vector3(float(arm.get_meta("rest_x", 0.0)), 0.0, float(arm.get_meta("rest_z", 0.0)))
		for leg in _legs:
			leg.rotation.x = float(leg.get_meta("rest", 0.0))
		if _head != null:
			_head.rotation = Vector3.ZERO
		if _tail != null:
			_tail.rotation.y = 0.0
		for orb in _orb_meshes:
			orb.scale = Vector3.ONE

## One-shot gate for key frames inside an attack timeline.
func _a_once(key: String) -> bool:
	if _attack_flags.has(key):
		return false
	_attack_flags[key] = true
	return true

func _player_in_reach(reach: float) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var offset := _player.global_position - global_position
	offset.y = 0.0
	return offset.length() <= reach

## All player damage funnels through here so the illusion decoy keeps the real
## hero safe while it holds aggro.
func _strike_player(raw: float) -> void:
	if _distract_time > 0.0:
		return
	_hit_player(raw)

func _hit_player(raw: float) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("apply_incoming_damage"):
		hud.call("apply_incoming_damage", raw, global_position)

## The Warden slams the ground a pace in front of itself.
func _slam_spot() -> Vector3:
	var forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	return global_position + forward * 1.6

func _slam_impact() -> void:
	var spot := _slam_spot()
	var ring_color := _theme("ring", Color(1.0, 0.45, 0.2, 0.9))
	var radius := 3.6
	var hit_radius := 3.2
	var dmg_mult := 1.25
	match _colossus_style:
		"briar":
			radius = 4.2; hit_radius = 3.8; dmg_mult = 1.35
			ring_color = Color(0.55, 0.9, 0.35, 0.9) # Burrow Quake
		"tide":
			radius = 4.8; hit_radius = 4.0; dmg_mult = 1.2
			ring_color = Color(0.35, 0.75, 1.0, 0.9) # Tidal Crash
		"root":
			radius = 4.0; hit_radius = 3.6; dmg_mult = 1.3
			ring_color = Color(0.6, 0.85, 0.35, 0.9) # Vine Quake
		"watch":
			radius = 3.4; hit_radius = 3.0; dmg_mult = 1.45
			ring_color = Color(0.95, 0.82, 0.45, 0.9) # Stone Crush
		"storm":
			radius = 4.4; hit_radius = 3.8; dmg_mult = 1.3
			ring_color = Color(0.75, 0.9, 1.0, 0.95) # Thunder Stomp
		"crown":
			radius = 4.6; hit_radius = 4.0; dmg_mult = 1.4
			ring_color = Color(0.95, 0.65, 1.0, 0.95) # Royal Crush
		"inferno":
			radius = 4.2; hit_radius = 3.6; dmg_mult = 1.35
			ring_color = Color(1.0, 0.45, 0.15, 0.95) # Magma Slam
	_shock_ring(spot, radius, ring_color)
	_spawn_dust_burst(radius * 0.8)
	if _colossus_style == "storm" or _colossus_style == "crown":
		_shock_ring(spot, radius * 0.55, ring_color.lightened(0.2))
	if _colossus_style == "tide":
		# water splash rings
		_shock_ring(spot, radius * 0.35, Color(0.8, 0.95, 1.0, 0.7))
	if _colossus_style == "briar" or _colossus_style == "root":
		# thorn/root spikes as dust bursts around ring
		_spawn_dust_puff(spot + Vector3(1.2, 0.1, 0.0), ring_color)
		_spawn_dust_puff(spot + Vector3(-1.2, 0.1, 0.0), ring_color)
		_spawn_dust_puff(spot + Vector3(0.0, 0.1, 1.2), ring_color)
		_spawn_dust_puff(spot + Vector3(0.0, 0.1, -1.2), ring_color)
	if _player != null and is_instance_valid(_player):
		var off := _player.global_position - spot
		off.y = 0.0
		if off.length() <= hit_radius:
			_strike_player(damage * dmg_mult)

## The Barrow King's nova: grave-fire pillars erupt in a ring around him.
func _nova_spot(i: int) -> Vector3:
	var count := _nova_count()
	var radius := _nova_radius()
	var angle := float(i) * TAU / float(maxi(count, 1)) + 0.26
	return global_position + Vector3(cos(angle), 0.0, sin(angle)) * radius

func _nova_count() -> int:
	match _colossus_style:
		"briar": return 8
		"root": return 7
		"frost": return 6
		"barrow": return 6
		"crown": return 8
		"inferno": return 7
		_: return 6

func _nova_radius() -> float:
	match _colossus_style:
		"briar": return 2.8
		"root": return 3.4
		"frost": return 3.6
		"barrow": return 3.1
		"crown": return 3.8
		"inferno": return 3.3
		_: return 3.1

func _nova_erupt() -> void:
	var color := _theme("ring", Color(0.5, 0.85, 1.0, 0.9))
	match _colossus_style:
		"briar": color = Color(0.6, 0.95, 0.35, 0.95)
		"root": color = Color(0.55, 0.85, 0.3, 0.95)
		"frost": color = Color(0.7, 0.92, 1.0, 0.95)
		"barrow": color = Color(0.45, 1.0, 0.72, 0.95)
		"crown": color = Color(0.9, 0.55, 1.0, 0.95)
		"inferno": color = Color(1.0, 0.5, 0.16, 0.95)
	var count := _nova_count()
	for i in count:
		var spot := _nova_spot(i)
		_nova_pillar(spot, color)
		if _player != null and is_instance_valid(_player):
			var off := _player.global_position - spot
			off.y = 0.0
			if off.length() <= 1.45:
				_strike_player(damage * 0.85)
	# Style-specific center follow-up.
	if _colossus_style == "crown" or _colossus_style == "inferno":
		_shock_ring(global_position + Vector3(0,0.05,0), 2.2, color)

func _nova_pillar(spot: Vector3, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var pillar := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.55, 2.6, 0.55)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.8
	mesh.material = material
	pillar.mesh = mesh
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pillar)
	pillar.global_position = spot + Vector3(0.0, 1.3, 0.0)
	pillar.scale = Vector3(0.15, 0.05, 0.15)
	var tween := pillar.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pillar, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.75).set_delay(0.25)
	tween.chain().tween_callback(pillar.queue_free)
	_shock_ring(spot, 1.4, Color(color.r, color.g, color.b, 0.55))
	VFXKit.embers(parent, spot + Vector3(0.0, 0.25, 0.0), color, {
		"amount": 12,
		"lifetime": 0.9,
		"radius": 0.22,
		"scale": 0.8,
		"speed_min": 0.5,
		"speed_max": 2.2,
		"gravity": Vector3(0.0, 1.8, 0.0),
		"turbulence": 1.0,
	})
	VFXKit.sparks(parent, spot + Vector3(0.0, 0.35, 0.0), color, {
		"amount": 8,
		"scale": 0.55,
		"speed": 4.2,
		"lifetime": 0.42,
		"spread": 55.0,
		"quad": "glow",
		"align": false,
		"gravity": Vector3(0.0, -6.0, 0.0),
	})

func _pounce_impact() -> void:
	var spot := global_position
	_shock_ring(spot, 2.1, Color(0.82, 0.62, 0.36, 0.85))
	for i in 6:
		var angle := randf() * TAU
		var spot2 := spot + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.4, 1.1)
		spot2.y = 0.18
		_spawn_dust_puff(spot2, Color(0.7, 0.6, 0.44, 0.8))
	if _player_in_reach(1.9):
		_strike_player(damage * 1.2)

## A flat expanding ring on the ground — the reusable Shockwave prop.
func _shock_ring(spot: Vector3, radius: float, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var wave := Shockwave.new()
	wave.setup(color, radius, 0.55)
	parent.add_child(wave)
	wave.global_position = spot + Vector3(0.0, 0.12, 0.0)

## Five emissive segments sweeping across an arc, then collapsing away.
func _spawn_arc_fx(color: Color, radius: float, duration: float, energy: float, height: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.global_position = global_position + Vector3(0.0, height, 0.0)
	pivot.rotation.y = rotation.y - 1.1
	for i in 5:
		var angle := float(i) * 0.26
		var seg := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.62, 0.07, 0.1)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = color
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = energy * 0.01
		box.material = material
		seg.mesh = box
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.position = Vector3(sin(angle) * radius, 0.0, -cos(angle) * radius)
		seg.rotation.y = angle
		pivot.add_child(seg)
	var tween := pivot.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pivot, "rotation:y", pivot.rotation.y + 2.2, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(pivot, "scale", Vector3(0.9, 0.05, 0.9), duration)
	tween.chain().tween_callback(pivot.queue_free)
	VFXKit.sparks(parent, global_position + Vector3(0.0, height, 0.0), color, {
		"amount": 10,
		"scale": clampf(radius * 0.28, 0.5, 1.2),
		"speed": 4.0,
		"lifetime": minf(duration * 1.2, 0.55),
		"spread": 85.0,
		"quad": "glow",
		"align": false,
		"gravity": Vector3(0.0, -3.0, 0.0),
		"explosiveness": 0.9,
	})

func _spawn_dust_puff(spot: Vector3, color: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var puff := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.26
	mesh.height = 0.36
	mesh.radial_segments = 7
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	mesh.material = material
	puff.mesh = mesh
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(puff)
	puff.global_position = spot
	puff.scale = Vector3(0.6, 0.5, 0.6)
	var tween := puff.create_tween()
	tween.set_parallel(true)
	tween.tween_property(puff, "scale", Vector3(1.9, 1.3, 1.9), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(puff, "global_position", spot + Vector3(randf_range(-0.3, 0.3), 0.55, randf_range(-0.3, 0.3)), 0.5)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.5)
	tween.chain().tween_callback(puff.queue_free)
	VFXKit.dust(parent, spot, Color(0.58, 0.51, 0.4), {
		"amount": 5,
		"scale": 0.55,
		"lifetime": 0.7,
		"radius": 0.12,
		"speed_min": 0.3,
		"speed_max": 1.2,
		"alpha": 0.34,
	})

func _spawn_dust_burst(radius: float) -> void:
	for i in 10:
		var angle := randf() * TAU
		var spot := global_position + Vector3(cos(angle), 0.0, sin(angle)) * radius * randf_range(0.35, 1.0)
		spot.y = 0.18
		_spawn_dust_puff(spot, Color(0.7, 0.58, 0.4, 0.7))
	var parent := get_parent()
	if parent != null:
		VFXKit.dust(parent, Vector3(global_position.x, 0.1, global_position.z), Color(0.6, 0.53, 0.4), {
			"shape": "ring",
			"ring_radius": radius * 0.6,
			"ring_inner": radius * 0.32,
			"ring_height": 0.12,
			"flatness": 0.55,
			"amount": 18,
			"scale": 0.85,
			"lifetime": 0.9,
			"speed_min": 0.8,
			"speed_max": 2.8,
			"alpha": 0.4,
			"scale_curve": "grow",
		})

## The Warden hurls three thorn bolts in a loose fan — staggered, so a rolling
## hero can slip between them.
func _thorn_volley() -> void:
	match _colossus_style:
		"briar":
			# Thorn Spit Barrage: wide 5-shot fan.
			for i in 5:
				_spawn_thorn_bolt(i * 0.12, lerpf(-1.1, 1.1, float(i) / 4.0))
		"harvest":
			# Blade Fan: 3 fast, tight blades.
			_spawn_thorn_bolt(0.0, -0.35)
			_spawn_thorn_bolt(0.1, 0.0)
			_spawn_thorn_bolt(0.2, 0.35)
		"tide":
			# Brine Barrage: 4 heavy shots in sequence.
			for i in 4:
				_spawn_thorn_bolt(i * 0.18, lerpf(-0.8, 0.8, float(i) / 3.0))
		"root":
			# Spore Barrage: 5 arcing spores.
			for i in 5:
				_spawn_thorn_bolt(i * 0.14, lerpf(-1.3, 1.3, float(i) / 4.0))
		"watch":
			# Shard Barrage: 3 heavy stone shards.
			_spawn_thorn_bolt(0.0, -0.7)
			_spawn_thorn_bolt(0.2, 0.0)
			_spawn_thorn_bolt(0.4, 0.7)
		"frost":
			# Ice Shards: 4 piercing shards.
			for i in 4:
				_spawn_thorn_bolt(i * 0.13, lerpf(-0.9, 0.9, float(i) / 3.0))
		"barrow":
			# Soul Barrage: 5 ghostly bolts.
			for i in 5:
				_spawn_thorn_bolt(i * 0.11, lerpf(-1.0, 1.0, float(i) / 4.0))
		"storm":
			# Storm Barrage: 4 crackling bolts.
			for i in 4:
				_spawn_thorn_bolt(i * 0.1, lerpf(-0.9, 0.9, float(i) / 3.0))
		"crown":
			# Void Barrage: 6-shot royal fan.
			for i in 6:
				_spawn_thorn_bolt(i * 0.1, lerpf(-1.2, 1.2, float(i) / 5.0))
		"inferno":
			# Fire Barrage: 5 fireballs.
			for i in 5:
				_spawn_thorn_bolt(i * 0.12, lerpf(-1.0, 1.0, float(i) / 4.0))
		_:
			_spawn_thorn_bolt(0.0, -0.55)
			_spawn_thorn_bolt(0.22, 0.0)
			_spawn_thorn_bolt(0.44, 0.55)

## One green thorn, launched after a delay, drilling toward a locked aim point.
## Dodgeable: it only bites if the hero is still near that point on arrival.
func _spawn_thorn_bolt(delay: float, fan: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var parent := get_parent()
	if parent == null:
		return
	var right := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
	var goal := _player.global_position + right * (fan * 2.2) + Vector3(0.0, 0.9, 0.0)
	var start := global_position + Vector3(0.0, _height * 0.72, 0.0)
	var thorn := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.14, 0.42, 0.14)
	var bolt_color: Color = _theme("bolt", Color(0.55, 0.85, 0.3, 1.0))
	var bolt_glow: Color = _theme("bolt_glow", Color(0.45, 0.85, 0.28, 1.0))
	match _colossus_style:
		"briar":
			bolt_color = Color(0.45, 0.9, 0.28, 1.0); bolt_glow = Color(0.7, 1.0, 0.4, 1.0); mesh.size = Vector3(0.12, 0.5, 0.12)
		"harvest":
			bolt_color = Color(0.95, 0.85, 0.35, 1.0); bolt_glow = Color(1.0, 0.95, 0.6, 1.0); mesh.size = Vector3(0.18, 0.46, 0.08)
		"tide":
			bolt_color = Color(0.35, 0.75, 1.0, 1.0); bolt_glow = Color(0.7, 0.92, 1.0, 1.0); mesh.size = Vector3(0.16, 0.36, 0.16)
		"root":
			bolt_color = Color(0.55, 0.85, 0.35, 1.0); bolt_glow = Color(0.4, 0.7, 0.2, 1.0); mesh.size = Vector3(0.16, 0.44, 0.16)
		"watch":
			bolt_color = Color(0.85, 0.78, 0.55, 1.0); bolt_glow = Color(1.0, 0.9, 0.6, 1.0); mesh.size = Vector3(0.2, 0.34, 0.2)
		"frost":
			bolt_color = Color(0.7, 0.92, 1.0, 1.0); bolt_glow = Color(0.9, 0.98, 1.0, 1.0); mesh.size = Vector3(0.1, 0.52, 0.1)
		"barrow":
			bolt_color = Color(0.55, 0.95, 0.75, 1.0); bolt_glow = Color(0.4, 1.0, 0.7, 1.0); mesh.size = Vector3(0.14, 0.4, 0.14)
		"storm":
			bolt_color = Color(0.75, 0.88, 1.0, 1.0); bolt_glow = Color(0.9, 0.95, 1.0, 1.0); mesh.size = Vector3(0.1, 0.56, 0.1)
		"crown":
			bolt_color = Color(0.85, 0.45, 1.0, 1.0); bolt_glow = Color(1.0, 0.7, 1.0, 1.0); mesh.size = Vector3(0.15, 0.42, 0.15)
		"inferno":
			bolt_color = Color(1.0, 0.55, 0.18, 1.0); bolt_glow = Color(1.0, 0.82, 0.35, 1.0); mesh.size = Vector3(0.2, 0.34, 0.2)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = bolt_color
	material.emission_enabled = true
	material.emission = bolt_glow
	material.emission_energy_multiplier = 1.8
	mesh.material = material
	thorn.mesh = mesh
	thorn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(thorn)
	thorn.global_position = start
	thorn.look_at(goal, Vector3.UP)
	thorn.rotate_x(-PI * 0.5)
	thorn.visible = false
	var flight := clampf(start.distance_to(goal) / (16.0 if _colossus_style == "harvest" or _colossus_style == "storm" else 14.0), 0.32, 0.9)
	var tween := thorn.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		thorn.visible = true
		VFXKit.trail(thorn, bolt_color, {"amount": 12, "lifetime": 0.3, "scale": 0.16, "speed": 0.15, "gravity": Vector3(0.0, 0.4, 0.0), "turbulence": 0.7})
	)
	tween.tween_property(thorn, "global_position", goal, flight)
	tween.parallel().tween_property(thorn, "rotation:y", thorn.rotation.y + TAU * 2.0, flight)
	tween.tween_callback(func() -> void:
		if is_instance_valid(thorn):
			VFXKit.impact(parent, thorn.global_position, bolt_color, 1.15, {"big": true, "dust": true, "embers": true})
			_spawn_dust_puff(thorn.global_position, Color(0.55, 0.8, 0.35, 0.8))
			thorn.queue_free()
		if _player != null and is_instance_valid(_player):
			var chest := _player.global_position + Vector3(0.0, 0.95, 0.0)
			if chest.distance_to(goal) < 1.25:
				_strike_player(damage * 0.6)
	)

## The pounce owns the wolf's motion for its whole timeline: a crouch in place,
## a flat dash toward the locked target with dust kicking up behind, then a
## heavy landing handled by the swing timeline.
func _update_pounce_motion(delta: float) -> void:
	var p := 1.0 - _swing / maxf(_attack_total, 0.001)
	if not _wisp:
		velocity.y = -20.0
	else:
		velocity.y = 0.0
	if p < 0.3:
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-14.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-14.0 * delta))
	elif p < 0.62:
		var dir := _pounce_target - global_position
		dir.y = 0.0
		var step := 9.0 * delta
		if dir.length() > step:
			dir = dir.normalized() * step
		velocity.x = dir.x / delta
		velocity.z = dir.z / delta
		if _a_once("dust_%d" % roundi(p * 20.0)):
			_spawn_dust_puff(global_position + Vector3(0.0, 0.15, 0.0), Color(0.68, 0.58, 0.42, 0.65))
	else:
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-9.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-9.0 * delta))
	move_and_slide()
	if _wisp:
		global_position.y = _spawn_position.y

func _ease_out(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)

## The wisp's bolt is a travelling mote rather than a hitscan: it can be dodged,
## and it still cracks against the ground if the player slips away.
func _cast_bolt() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var mote := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.14
	mesh.height = 0.28
	mesh.radial_segments = 8
	mesh.rings = 5
	var bolt_col := _theme("bolt", Color(0.5, 1.0, 0.78, 1.0))
	var bolt_glow := _theme("bolt_glow", Color(0.4, 1.0, 0.7, 1.0))
	match _colossus_style:
		"tide": bolt_col = Color(0.35, 0.78, 1.0, 1.0); bolt_glow = Color(0.7, 0.92, 1.0, 1.0)
		"frost": bolt_col = Color(0.75, 0.94, 1.0, 1.0); bolt_glow = Color(0.9, 0.98, 1.0, 1.0)
		"storm": bolt_col = Color(0.8, 0.9, 1.0, 1.0); bolt_glow = Color(0.95, 0.98, 1.0, 1.0)
		"inferno": bolt_col = Color(1.0, 0.55, 0.18, 1.0); bolt_glow = Color(1.0, 0.85, 0.4, 1.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = bolt_col
	material.emission_enabled = true
	material.emission = bolt_glow
	material.emission_energy_multiplier = 2.8
	mesh.material = material
	mote.mesh = mesh
	mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = _theme("bolt_glow", Color(0.5, 1.0, 0.8))
	light.light_energy = 1.1
	light.omni_range = 2.6
	mote.add_child(light)
	var parent := get_parent()
	if parent == null:
		return
	parent.add_child(mote)
	var start := global_position + Vector3(0.0, _height * 0.9, 0.0)
	var goal := _player.global_position + Vector3(0.0, 0.95, 0.0)
	mote.global_position = start
	var bolt_color: Color = _theme("bolt_glow", Color(0.5, 1.0, 0.78, 1.0))
	VFXKit.trail(mote, bolt_color, {"amount": 16, "lifetime": 0.38, "scale": 0.18, "speed": 0.2, "gravity": Vector3(0.0, 0.45, 0.0), "turbulence": 0.9, "spin": 30.0})
	VFXKit.flash(parent, start, bolt_color, 1.0, 0.2)
	var tween := mote.create_tween()
	tween.tween_property(mote, "global_position", goal, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		if mote == null or not is_instance_valid(mote):
			return
		VFXKit.impact(parent, mote.global_position, bolt_color, 1.1, {"big": true, "embers": true})
		if _player != null and is_instance_valid(_player):
			var chest := _player.global_position + Vector3(0.0, 0.95, 0.0)
			if chest.distance_to(goal) < 1.25:
				_strike_player(damage)
		mote.queue_free()
	)

func _animate(delta: float, distance: float) -> void:
	if _visual == null:
		return
	var gait := clampf(Vector2(velocity.x, velocity.z).length() / maxf(move_speed, 0.01), 0.0, 1.0)
	if _swing > 0.0:
		# While attacking, the swing timeline poses the whole body.
		_apply_attack_pose(1.0 - _swing / maxf(_attack_total, 0.001))
	else:
		# The walk clock only turns while the beast actually moves.
		_walk_phase += delta * (6.0 + 3.0 * gait) * gait
		_pose_walk(gait)
		var breathe := sin(_time * 2.0) * 0.02
		_visual.position.y = breathe * (1.0 - gait) + (sin(_time * 8.0) * 0.015 * gait if not _wisp else 0.0)
		if _wisp:
			_visual.position.y = sin(_time * 1.7) * 0.12
			_visual.rotation.y += delta * 0.6
			_visual.rotation.z = sin(_time * 1.1) * 0.08
		else:
			_visual.rotation.z = sin(_time * 7.0) * 0.035 * gait
			_visual.rotation.x = breathe * 0.2
			_visual.position.z = 0.0
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.5)
		for material in _flash_materials:
			SurfaceKit.apply_flash(material, _flash_color, _flash if _flash > 0.01 else 0.0)
	# A short damped shove away from the last blow, layered over the pose so it
	# works during idle, walk and attack alike.
	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - delta * 5.2)
		var punch := _recoil * _recoil
		_visual.position += _recoil_local * 0.18 * punch
		_visual.rotation.x -= 0.16 * punch
	var near := distance < 20.0
	if _name_label != null:
		_name_label.visible = boss or near
	if _bar_root != null and not boss:
		_bar_root.visible = health < max_health or near

## Procedural gait: legs stride on their phase offsets, arms counter-swing,
## the tail wags and the head bobs — all scaled by how fast the beast moves.
func _pose_walk(gait: float) -> void:
	var amp := 0.55 * gait
	for leg in _legs:
		var phase := float(leg.get_meta("phase", 0.0))
		var rest := float(leg.get_meta("rest", 0.0))
		leg.rotation.x = rest + sin(_walk_phase + phase) * amp
	for arm in _arm_pivots:
		var arm_phase := float(arm.get_meta("phase", 0.0))
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + sin(_walk_phase + arm_phase) * amp * 0.7
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + sin(_walk_phase + arm_phase) * 0.08 * gait
	if _head != null:
		_head.rotation.x = sin(_walk_phase * 2.0) * 0.045 * gait
		_head.rotation.y = sin(_walk_phase) * 0.05 * gait
	if _tail != null:
		_tail.rotation.y = sin(_walk_phase * 1.3 + 0.4) * (0.2 + 0.3 * gait)

## Pose the body for the current attack. Damage and effects are handled by the
## swing timeline; this only moves limbs so the strike reads on screen.
func _apply_attack_pose(p: float) -> void:
	match _attack_type:
		"claw":
			_pose_claw(p)
		"sweep":
			_pose_sweep(p)
		"slam":
			_pose_slam(p)
		"volley":
			_pose_volley(p)
		"bolt":
			_pose_bolt(p)
		"pounce":
			_pose_pounce(p)
		"nova":
			_pose_nova(p)

## The King spreads his arms wide, grave-fire gathering, then hammers down.
func _pose_nova(p: float) -> void:
	var raise := _ease_out(clampf(p / 0.45, 0.0, 1.0))
	var burst := _ease_out(clampf((p - 0.45) / 0.15, 0.0, 1.0))
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + 1.5 * side * raise
		arm.rotation.x = -0.5 * raise + 0.8 * burst
		arm.rotation.y = 0.0
	_visual.position.y = 0.3 * raise - 0.22 * burst
	_visual.rotation.x = -0.15 * raise + 0.3 * burst

## Wind the arms up, then drive them down with a lunge. Wolves have no arms, so
## their claw reads as a head-snap lunge instead.
func _pose_claw(p: float) -> void:
	var windup := _ease_out(clampf(p / 0.52, 0.0, 1.0))
	var strike := _ease_out(clampf((p - 0.52) / 0.48, 0.0, 1.0))
	var angle := -1.3 * windup + 2.2 * strike
	for arm in _arm_pivots:
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + angle
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0))
	_visual.position.z = -0.2 * strike
	_visual.rotation.x = -0.12 * windup + 0.3 * strike
	if _head != null:
		_head.rotation.x = -0.3 * windup + 0.55 * strike
	if _tail != null:
		_tail.rotation.y = sin(p * PI) * 0.5

## The Warden's wide single-arm sweep, pulling back before carving across.
func _pose_sweep(p: float) -> void:
	var windup := _ease_out(clampf(p / 0.4, 0.0, 1.0))
	var strike := _ease_out(clampf((p - 0.4) / 0.6, 0.0, 1.0))
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0))
		if side > 0.0:
			arm.rotation.x = -0.7 * windup
			arm.rotation.y = lerpf(-1.4, 1.5, strike)
		else:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.1
			arm.rotation.y = 0.0
	_visual.rotation.x = 0.1 * windup - 0.12 * strike

## Both arms haul up overhead, hang a beat, then crash down with the body.
func _pose_slam(p: float) -> void:
	var raise := _ease_out(clampf(p / 0.5, 0.0, 1.0))
	var drop := _ease_out(clampf((p - 0.5) / 0.14, 0.0, 1.0))
	var angle := lerpf(0.0, -2.1, raise)
	angle = lerpf(angle, 0.8, drop)
	for arm in _arm_pivots:
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + angle
		arm.rotation.y = 0.0
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0))
	_visual.rotation.x = 0.22 * raise - 0.32 * drop
	_visual.position.z = -0.35 * drop
	_visual.position.y = -0.12 * drop

## One arm hurls the thorn bolts; the body leans into the throw.
func _pose_volley(p: float) -> void:
	var raise := _ease_out(clampf(p / 0.45, 0.0, 1.0))
	var release := _ease_out(clampf((p - 0.45) / 0.25, 0.0, 1.0))
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.y = 0.0
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0))
		if side > 0.0:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 2.3 * raise + 1.6 * release
		else:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0))
	_visual.rotation.x = 0.14 * raise - 0.2 * release

## The wisp swells and shivers as the bolt charges in its core.
func _pose_bolt(p: float) -> void:
	var charge := _ease_out(clampf(p / 0.55, 0.0, 1.0))
	if _orb_meshes.size() > 0:
		_orb_meshes[0].scale = Vector3.ONE * (1.0 + 0.18 * charge)
	if _orb_meshes.size() > 1:
		var pulse := 1.0 + 0.3 * charge + 0.1 * sin(_time * 22.0) * charge
		_orb_meshes[1].scale = Vector3.ONE * pulse
	_visual.scale = Vector3.ONE * (1.0 + 0.07 * charge)

## Crouch, stretch into the dash, then squash on the landing.
func _pose_pounce(p: float) -> void:
	if p < 0.3:
		var t := p / 0.3
		_visual.scale = Vector3(1.0 + 0.22 * t, 1.0 - 0.26 * t, 1.0 + 0.22 * t)
	elif p < 0.62:
		var t := (p - 0.3) / 0.32
		_visual.scale = Vector3(1.0 - 0.18 * t, 1.0 + 0.28 * t, 1.0 - 0.18 * t)
		for leg in _legs:
			var rest := float(leg.get_meta("rest", 0.0))
			leg.rotation.x = rest - 0.4 if rest < 0.0 else rest + 0.4
	else:
		var t := clampf((p - 0.62) / 0.38, 0.0, 1.0)
		var squash := sin(t * PI)
		_visual.scale = Vector3(1.0 + 0.16 * squash, 1.0 - 0.2 * squash, 1.0 + 0.16 * squash)

func _update_bar_visibility() -> void:
	if _bar_root == null:
		return
	if boss:
		_bar_root.visible = not _dead and not dormant
	elif _player != null and is_instance_valid(_player):
		var distance := global_position.distance_to(_player.global_position)
		_bar_root.visible = not _dead and (distance < 20.0 or health < max_health)
	if _name_label != null and boss:
		_name_label.visible = not dormant

func _play_idle_pop() -> void:
	_visual.scale = Vector3(0.85, 1.15, 0.85)
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK)

# ---------------------------------------------------------------------------
# Damage, death and loot
# ---------------------------------------------------------------------------

func take_damage(amount: float, hit_position := Vector3.ZERO) -> void:
	if _dead:
		return
	if dormant:
		awaken()
	# Pain pulls aggro, however the hit arrived — a well-placed arrow from
	# beyond arm's reach still earns the monster's full attention.
	_chasing = true
	_last_hit_time = _time
	health = maxf(0.0, health - amount)
	_flash = 1.0
	# Knock the body away from the blow. Even a chip hit reads as a flinch, so
	# the mob never looks like it is absorbing damage without reacting.
	var push := Vector3.ZERO
	if hit_position.length_squared() > 0.0001:
		push = global_position - hit_position
		push.y = 0.0
	if push.length_squared() > 0.0004:
		_recoil_local = global_transform.basis.inverse() * push.normalized()
	else:
		_recoil_local = Vector3(0.0, 0.0, 1.0)
	_recoil = 1.0
	_spawn_number(amount, hit_position)
	_update_health_bar()
	if health <= 0.0:
		_die()

## Ice Lance calls this. A stronger slow wins, and a fresh hit extends the
## duration without stacking the multiplier lower and lower.
func apply_slow(factor: float, duration: float) -> void:
	if _dead:
		return
	_slow_factor = minf(_slow_factor, clampf(factor, 0.05, 1.0))
	_slow_time = maxf(_slow_time, duration)

## Poison Blade calls this. Damage is dealt in one-second ticks so the target
## keeps losing health after the blade has already left.
func apply_poison(damage_per_second: float, duration: float, source := Vector3.ZERO) -> void:
	if _dead or damage_per_second <= 0.0 or duration <= 0.0:
		return
	_poison_dps = maxf(_poison_dps, damage_per_second)
	_poison_time = maxf(_poison_time, duration)
	_poison_source = source if source != Vector3.ZERO else global_position
	_poison_tick = minf(_poison_tick, 0.35)
	if _poison_tick <= 0.0:
		_poison_tick = 0.35

## Illusion Clone calls this to pull aggro onto the decoy.
func distract(point: Vector3, duration: float) -> void:
	if _dead:
		return
	_distract_time = maxf(_distract_time, duration)
	_distract_point = point
	_attack_cooldown = maxf(_attack_cooldown, 0.25)

func awaken() -> void:
	if not dormant:
		return
	dormant = false
	_chasing = true
	_play_idle_pop()
	# The Warden announces itself: a white-hot flash and a ground ring.
	_flash = 1.0
	_shock_ring(global_position, 4.2, Color(1.0, 0.5, 0.25, 0.8))
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "%s stirs. The briars pull taut." % display_name)

## Save system: a Warden already felled in the saved run loads resting. It
## goes straight to its death state without paying out loot a second time.
func mark_defeated() -> void:
	if _dead:
		return
	_dead = true
	dormant = false
	set_physics_process(false)
	velocity = Vector3.ZERO
	if _collision != null:
		_collision.set_deferred("disabled", true)
	if _bar_root != null:
		_bar_root.visible = false
	visible = false
	if boss and boss_respawns:
		_schedule_boss_respawn()

## A saved-felled boss still keeps its return clock: marking it down only
## quiets the arena for a while, then the named elite rises again.
func _schedule_boss_respawn() -> void:
	await get_tree().create_timer(boss_respawn_delay).timeout
	if not is_inside_tree() or not _dead:
		return
	_respawn()

## The Warden stays shrine-bound; every other named elite returns awake.
func _shrine_wakens() -> bool:
	if variant != "briar_warden":
		return true
	var shrine := get_tree().get_first_node_in_group("shrine")
	if shrine == null or not shrine.has_method("is_lit"):
		return false
	return bool(shrine.call("is_lit"))

func is_defeated() -> bool:
	return _dead

func _die() -> void:
	if _dead:
		return
	_dead = true
	set_physics_process(false)
	velocity = Vector3.ZERO
	if _collision != null:
		_collision.set_deferred("disabled", true)
	_bar_root.visible = false
	defeated.emit(self)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("on_monster_killed"):
		hud.call("on_monster_killed", self, variant, boss, xp_reward, gold_reward)
	_spawn_burst()
	# A final ring sells the kill: a broad gold bloom for a named elite, a small
	# green pop for a field beast.
	var death_ring := Color(1.0, 0.8, 0.38, 0.9) if boss else Color(0.78, 0.95, 0.6, 0.6)
	_shock_ring(global_position, 3.0 if boss else 1.4, death_ring)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_visual, "scale", Vector3(0.2, 0.05, 0.2), 0.7).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_visual, "rotation:x", 1.2, 0.7)
	tween.tween_property(_visual, "position:y", -0.4, 0.7)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	visible = false
	if boss and not boss_respawns:
		return
	var delay := boss_respawn_delay if boss else respawn_delay
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree():
		return
	_respawn()

func _respawn() -> void:
	global_position = _spawn_position
	rotation.y = _spawn_rotation
	health = max_health
	_dead = false
	# A returning elite keeps its authored sleeping habit except for the Warden,
	# which wakes for a lit shrine and otherwise waits to be disturbed again.
	dormant = _start_dormant and not _shrine_wakens()
	_chasing = false
	_swing = 0.0
	_attack_type = "claw"
	_attack_flags.clear()
	_special_cooldown = 0.0
	_slow_time = 0.0
	_slow_factor = 1.0
	_distract_time = 0.0
	_poison_time = 0.0
	_poison_dps = 0.0
	_bar_ghost = 1.0
	_last_hit_time = -10.0
	visible = true
	_visual.scale = Vector3.ONE
	_visual.rotation = Vector3.ZERO
	_visual.position = Vector3.ZERO
	if _collision != null:
		_collision.set_deferred("disabled", false)
	_bar_root.visible = true
	_update_health_bar()
	set_physics_process(true)
	_play_idle_pop()

func _spawn_number(amount: float, hit_position: Vector3) -> void:
	var label := Label3D.new()
	label.text = "%d" % roundi(amount)
	label.font_size = 64
	label.pixel_size = 0.0045
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_size = 22
	label.outline_modulate = Color(0.05, 0.035, 0.02, 1.0)
	label.modulate = Color(1.0, 0.82, 0.42, 1.0)
	label.render_priority = 2
	get_tree().current_scene.add_child(label)
	if hit_position.length_squared() < 0.001:
		hit_position = global_position + Vector3(0.0, _height * 0.8, 0.0)
	label.global_position = hit_position + Vector3(randf_range(-0.18, 0.18), 0.4, randf_range(-0.18, 0.18))
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.8, 0.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.2)
	tween.chain().tween_callback(label.queue_free)

func _spawn_burst() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var color := Color(0.72, 0.9, 0.46, 1.0) if variant == "mossling" else Color(0.94, 0.72, 0.32, 1.0)
	if variant == "wisp":
		color = Color(0.5, 1.0, 0.78, 1.0)
	elif variant == "briar_warden":
		color = Color(1.0, 0.5, 0.24, 1.0)
	elif variant == "ember_hound" or variant == "cinder_imp":
		color = Color(1.0, 0.55, 0.25, 1.0)
	elif variant == "barrow_wight" or variant == "barrow_king":
		color = Color(0.6, 0.85, 1.0, 1.0)
	elif variant == "obsidian_stalker" or variant == "cinder_colossus" or variant == "ashen_sovereign":
		color = Color(1.0, 0.44, 0.14, 1.0)
	elif variant == "hollow_acolyte":
		color = Color(0.78, 0.56, 1.0, 1.0)
	for i in 9:
		var mote := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.055
		mesh.height = 0.11
		mesh.radial_segments = 5
		mesh.rings = 3
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = color
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.6
		mesh.material = material
		mote.mesh = mesh
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mote)
		mote.global_position = global_position + Vector3(0.0, _height * 0.55, 0.0)
		var angle := randf() * TAU
		var spread := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.5, 1.5)
		var tween := mote.create_tween()
		tween.set_parallel(true)
		tween.tween_property(mote, "global_position", mote.global_position + spread + Vector3(0.0, randf_range(0.6, 1.4), 0.0), 0.55)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.55)
		tween.chain().tween_callback(mote.queue_free)
	var center := global_position + Vector3(0.0, _height * 0.5, 0.0)
	var burst_radius := clampf(_height * 0.55, 0.9, 2.4)
	VFXKit.explosion(parent, center, color, burst_radius, {"dust_color": Color(0.4, 0.36, 0.3)})
	VFXKit.embers(parent, center, color, {
		"amount": 22,
		"radius": burst_radius * 0.4,
		"lifetime": 1.4,
		"scale": 1.0,
		"speed_min": 0.6,
		"speed_max": 2.8,
		"gravity": Vector3(0.0, 1.4, 0.0),
		"turbulence": 1.2,
	})
