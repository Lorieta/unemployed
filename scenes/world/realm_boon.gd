class_name RealmBoon
extends Node3D

## A once-per-cooldown blessing that gives each realm its own small ritual:
## a brazier to kindle, a wreath to touch, a banner to raise, a fae ring to
## wake, a font to drink from, a chained ember brazier, a grave lantern or an
## echoing obelisk. Claiming one restores health/mana and grants gold + XP
## through the HUD, then the shrine dims until its cooldown runs out.

var boon_id := ""
var title := "Boon"
var verb := "Touch"
var kind := "brazier"
var realm_id := ""
var accent := Color(1.0, 0.78, 0.4)
var heal_fraction := 0.3
var gold_reward := 30
var xp_reward := 150.0
var cooldown_total := 75.0

var _manager: Node
var _cooldown := 0.0
var _uses := 0
var _time := 0.0
var _index := 0
var _glow_mat: StandardMaterial3D
var _glow_bright := Color(1.0, 0.9, 0.7)
var _light: OmniLight3D
var _light_height := 1.6
var _base_energy := 1.1
var _spinners: Array[Node3D] = []
var _bobbing: Array[Dictionary] = []
var _emitters: Array[GPUParticles3D] = []
var _built := false

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("realm_boon")
	if not _built:
		set_process(VFXKit.enabled())

func setup(spec: Dictionary, manager: Node, realm: String, index: int) -> void:
	boon_id = str(spec.get("id", ""))
	title = str(spec.get("name", "Boon"))
	verb = str(spec.get("verb", "Touch"))
	kind = str(spec.get("kind", "brazier"))
	realm_id = realm
	_manager = manager
	_index = index
	var c: Color = spec.get("accent", Color(1.0, 0.78, 0.4))
	accent = c
	heal_fraction = float(spec.get("heal", 0.3))
	gold_reward = int(spec.get("gold", 30))
	xp_reward = float(spec.get("xp", 150.0))
	cooldown_total = float(spec.get("cooldown", 75.0))
	name = "Boon_%s" % boon_id
	_build()
	set_process(VFXKit.enabled())

func can_interact() -> bool:
	return true

func get_interaction_range() -> float:
	return 3.0

func get_interaction_prompt() -> String:
	if _cooldown > 0.0:
		return "%s  -  resting  (%ds)" % [title, ceili(_cooldown)]
	return "[ E ]     %s  -  %s" % [verb, title]

func is_ready() -> bool:
	return _cooldown <= 0.0

func get_cooldown() -> float:
	return _cooldown

func get_uses() -> int:
	return _uses

func set_cooldown_remaining(seconds: float) -> void:
	_cooldown = maxf(0.0, seconds)
	_apply_lit_state()

func interact(_player: Node) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if _cooldown > 0.0:
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", "%s is resting.  Its gift returns in %d seconds." % [title, ceili(_cooldown)], 2.4)
		return
	var claimed := true
	if _manager != null and is_instance_valid(_manager) and _manager.has_method("claim_boon"):
		claimed = bool(_manager.call("claim_boon", self))
	if not claimed:
		return
	_cooldown = cooldown_total
	_uses += 1
	_apply_lit_state()
	_play_claim_effect()
	if _manager != null and is_instance_valid(_manager) and _manager.has_method("on_boon_claimed"):
		_manager.call("on_boon_claimed", self)

func _process(delta: float) -> void:
	_time += delta
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		if _cooldown <= 0.0:
			_cooldown = 0.0
			_apply_lit_state()
			if VFXKit.enabled():
				VFXKit.motes(self, global_position + Vector3(0.0, 1.1, 0.0), accent, {
					"amount": 12, "scale": 0.7, "lifetime": 1.1, "speed_max": 1.3,
				})
	var lit_scale := 1.0 if _cooldown <= 0.0 else 0.18
	if _light != null:
		var flicker := 0.12 * sin(_time * 5.7 + float(_index) * 1.9) + 0.07 * sin(_time * 10.9 + float(_index))
		_light.light_energy = _base_energy * lit_scale + flicker * lit_scale
	for spinner in _spinners:
		if is_instance_valid(spinner):
			spinner.rotation.y = _time * 0.45 + float(_index)
	for entry in _bobbing:
		var data: Dictionary = entry
		var node: Node3D = data.get("node") as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var base: Vector3 = data.get("base", Vector3.ZERO)
		var amp: float = float(data.get("amp", 0.05))
		var speed: float = float(data.get("speed", 1.8))
		node.position = base + Vector3(0.0, sin(_time * speed + float(_index)) * amp, 0.0)

# ---------------------------------------------------------------------------
# State / effects
# ---------------------------------------------------------------------------

func _apply_lit_state() -> void:
	var lit := _cooldown <= 0.0
	if _glow_mat != null:
		_glow_mat.albedo_color = _glow_bright if lit else Color(_glow_bright.r * 0.26, _glow_bright.g * 0.26, _glow_bright.b * 0.26, 1.0)
	if _light != null:
		_light.light_energy = _base_energy if lit else _base_energy * 0.16
	for emitter in _emitters:
		if emitter != null and is_instance_valid(emitter):
			emitter.emitting = lit

func _play_claim_effect() -> void:
	if not VFXKit.enabled():
		return
	VFXKit.flash(self, global_position + Vector3(0.0, 1.35, 0.0), accent, 2.2, 0.24)
	VFXKit.ring_burst(self, global_position + Vector3(0.0, 0.12, 0.0), accent, 1.9, 0.5, {"amount": 28})
	VFXKit.motes(self, global_position + Vector3(0.0, 1.3, 0.0), accent.lightened(0.22), {
		"amount": 24,
		"scale": 0.8,
		"speed_min": 0.45,
		"speed_max": 2.2,
		"lifetime": 1.4,
	})
	VFXKit.light_burst(self, global_position + Vector3(0.0, 1.5, 0.0), accent, 3.2, 5.5, 0.42)

# ---------------------------------------------------------------------------
# Geometry
# ---------------------------------------------------------------------------

func _build() -> void:
	_built = true
	_glow_bright = Color(
		lerpf(accent.r, 1.0, 0.32),
		lerpf(accent.g, 1.0, 0.32),
		lerpf(accent.b, 1.0, 0.32),
		1.0
	)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.albedo_color = _glow_bright
	_glow_mat.disable_fog = true
	var stone := SurfaceKit.make(Color(0.38, 0.37, 0.34), 0.95, 0.0, SurfaceKit.KIND_RUNE_STONE, {
		"detail": 0.92, "bump": 0.4, "noise_offset": 1.9 + float(_index) * 0.53,
	})
	var stone_dark := SurfaceKit.make(Color(0.25, 0.24, 0.23), 0.98, 0.0, SurfaceKit.KIND_MASONRY, {
		"detail": 0.88, "bump": 0.35, "noise_offset": 3.1 + float(_index) * 0.31,
	})
	var wood := SurfaceKit.make(Color(0.34, 0.24, 0.14), 0.94, 0.0, SurfaceKit.KIND_PLANKS, {"detail": 0.9})
	var iron := SurfaceKit.make(Color(0.16, 0.16, 0.18), 0.46, 0.72, SurfaceKit.KIND_METAL, {"detail": 0.8, "patina": 0.6})
	var cloth := SurfaceKit.make(accent.darkened(0.55).lerp(Color(0.2, 0.18, 0.2), 0.45), 0.93, 0.0, SurfaceKit.KIND_CLOTH, {"detail": 0.8})
	var straw := SurfaceKit.make(Color(0.78, 0.64, 0.3), 0.95, 0.0, SurfaceKit.KIND_HAY, {"detail": 0.85})
	var obsidian := SurfaceKit.make(Color(0.1, 0.095, 0.12), 0.72, 0.22, SurfaceKit.KIND_ROCK, {"detail": 0.85, "bump": 0.42})
	match kind:
		"wreath":
			_build_wreath(stone, wood, straw)
		"banner":
			_build_banner(stone, stone_dark, iron, cloth)
		"fae_ring":
			_build_fae_ring(stone_dark, stone)
		"font":
			_build_font(stone, stone_dark)
		"chain_brazier":
			_build_chain_brazier(stone_dark, iron, obsidian)
		"lantern":
			_build_lantern(stone, stone_dark, iron)
		"obelisk":
			_build_obelisk(stone_dark, obsidian)
		_:
			_build_brazier(stone, stone_dark, iron)
	_light = OmniLight3D.new()
	_light.light_color = accent
	_light.light_energy = _base_energy
	_light.omni_range = 6.5
	_light.omni_attenuation = 1.6
	_light.light_specular = 0.35
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, _light_height, 0.35)
	add_child(_light)
	_apply_lit_state()

func _ember_emitter(pos: Vector3, amount: int, lifetime: float, scale: float) -> void:
	var emitter := VFXKit.ambient_emitter(self, pos, accent, {
		"amount": amount,
		"lifetime": lifetime,
		"scale": scale,
		"radius": 0.22,
		"speed_min": 0.2,
		"speed_max": 0.8,
		"gravity": Vector3(0.0, 0.7, 0.0),
		"spread": 35.0,
		"shape": "sphere",
	})
	if emitter != null:
		_emitters.append(emitter)

func _build_brazier(stone: Material, stone_dark: Material, iron: Material) -> void:
	_add_mesh("cylinder", Vector3(0.0, 0.06, 0.0), Vector3(0.82, 0.94, 0.12), stone_dark)
	_add_mesh("cylinder", Vector3(0.0, 0.16, 0.0), Vector3(0.66, 0.74, 0.08), stone)
	_add_mesh("cylinder", Vector3(0.0, 0.66, 0.0), Vector3(0.1, 0.2, 1.0), iron)
	_add_mesh("cylinder", Vector3(0.0, 1.1, 0.0), Vector3(0.46, 0.26, 0.3), iron)
	_add_mesh("sphere", Vector3(0.0, 1.27, 0.0), Vector3(0.24, 0.13, 0.24), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var angle := TAU * float(i) / 3.0 + 0.4
		var flame := _add_mesh("prism", Vector3(cos(angle) * 0.13, 1.5 + 0.06 * float(i), sin(angle) * 0.13), Vector3(0.2, 0.42 + 0.12 * float(i % 2), 0.2), _glow_mat)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light_height = 1.85
	_base_energy = 1.2
	_ember_emitter(Vector3(0.0, 1.42, 0.0), 14, 1.25, 0.12)

func _build_wreath(stone: Material, wood: Material, straw: Material) -> void:
	for side in [-1.0, 1.0]:
		var x := 0.98 * float(side)
		_add_mesh("box", Vector3(x, 0.12, 0.0), Vector3(0.56, 0.24, 0.56), stone)
		_add_mesh("box", Vector3(x, 1.25, 0.0), Vector3(0.18, 2.26, 0.18), wood)
		_add_mesh("box", Vector3(x, 2.4, 0.0), Vector3(0.3, 0.12, 0.3), stone)
	_add_mesh("box", Vector3(0.0, 2.28, 0.0), Vector3(2.28, 0.16, 0.2), wood)
	var wreath := _add_mesh("torus", Vector3(0.0, 1.86, 0.14), Vector3(0.66, 0.47, 0.0), straw)
	wreath.rotation.x = PI * 0.5
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var berry := _add_mesh("sphere", Vector3(cos(angle) * 0.565, 1.86 + sin(angle) * 0.565, 0.2), Vector3(0.085, 0.085, 0.085), _glow_mat)
		berry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:
		var ribbon := _add_mesh("box", Vector3(0.14 * float(side), 1.12, 0.12), Vector3(0.14, 0.62, 0.04), _glow_mat)
		ribbon.rotation.z = 0.16 * float(side)
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh("prism", Vector3(0.0, 2.62, 0.0), Vector3(0.36, 0.46, 0.36), straw)
	_light_height = 2.0
	_base_energy = 1.1
	_ember_emitter(Vector3(0.0, 1.9, 0.25), 10, 1.8, 0.11)

func _build_banner(stone: Material, stone_dark: Material, iron: Material, cloth: Material) -> void:
	_add_mesh("cylinder", Vector3(0.0, 0.07, 0.0), Vector3(0.7, 0.82, 0.14), stone_dark)
	_add_mesh("cylinder", Vector3(0.0, 0.2, 0.0), Vector3(0.5, 0.58, 0.12), stone)
	_add_mesh("cylinder", Vector3(0.0, 1.78, 0.0), Vector3(0.055, 0.09, 3.36), iron)
	_add_mesh("prism", Vector3(0.0, 3.62, 0.0), Vector3(0.3, 0.52, 0.3), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh("box", Vector3(0.3, 3.16, 0.0), Vector3(1.3, 0.08, 0.08), iron)
	var banner := _add_mesh("box", Vector3(0.42, 2.22, 0.04), Vector3(0.92, 1.86, 0.05), cloth)
	banner.rotation.z = -0.02
	var emblem := _add_mesh("box", Vector3(0.42, 2.45, 0.085), Vector3(0.34, 0.34, 0.03), _glow_mat)
	emblem.rotation.z = PI * 0.25
	emblem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh("box", Vector3(0.42, 1.32, 0.075), Vector3(0.94, 0.12, 0.045), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:
		_add_mesh("box", Vector3(0.42 + 0.34 * float(side), 1.16, 0.075), Vector3(0.1, 0.3, 0.04), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light_height = 2.4
	_base_energy = 1.15
	_ember_emitter(Vector3(0.42, 2.3, 0.2), 10, 1.9, 0.1)

func _build_fae_ring(stone_dark: Material, stone: Material) -> void:
	_add_mesh("cylinder", Vector3(0.0, 0.03, 0.0), Vector3(0.58, 0.66, 0.06), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 6:
		var angle := TAU * float(i) / 6.0 + 0.3
		var radius := 1.08
		var sx := cos(angle) * radius
		var sz := sin(angle) * radius
		_add_mesh("cylinder", Vector3(sx, 0.12, sz), Vector3(0.14, 0.2, 0.24), stone_dark if i % 2 == 0 else stone)
		var stem_h := 0.34 + 0.08 * float(i % 3)
		_add_mesh("cylinder", Vector3(sx, 0.12 + stem_h * 0.5, sz), Vector3(0.05, 0.08, stem_h), stone)
		var cap := _add_mesh("sphere", Vector3(sx, 0.16 + stem_h, sz), Vector3(0.2, 0.13, 0.2), _glow_mat)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow_ring := _add_mesh("torus", Vector3(0.0, 0.07, 0.0), Vector3(0.78, 0.69, 0.0), _glow_mat)
	glow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spinner := Node3D.new()
	spinner.position = Vector3(0.0, 1.25, 0.0)
	add_child(spinner)
	for i in 3:
		var angle := TAU * float(i) / 3.0
		var wisp := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.085
		sphere.height = 0.17
		sphere.radial_segments = 8
		sphere.rings = 4
		sphere.material = _glow_mat
		wisp.mesh = sphere
		wisp.position = Vector3(cos(angle) * 0.36, 0.06 * float(i), sin(angle) * 0.36)
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spinner.add_child(wisp)
	_spinners.append(spinner)
	_bobbing.append({"node": spinner, "base": spinner.position, "amp": 0.07, "speed": 1.4})
	_light_height = 1.55
	_base_energy = 1.15
	_ember_emitter(Vector3(0.0, 1.1, 0.0), 14, 2.0, 0.11)

func _build_font(stone: Material, stone_dark: Material) -> void:
	_add_mesh("cylinder", Vector3(0.0, 0.07, 0.0), Vector3(0.98, 1.08, 0.14), stone_dark)
	_add_mesh("cylinder", Vector3(0.0, 0.18, 0.0), Vector3(0.82, 0.9, 0.12), stone)
	_add_mesh("cylinder", Vector3(0.0, 0.52, 0.0), Vector3(0.72, 0.5, 0.56), stone)
	_add_mesh("torus", Vector3(0.0, 0.81, 0.0), Vector3(0.81, 0.69, 0.0), stone_dark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh("cylinder", Vector3(0.0, 0.82, 0.0), Vector3(0.65, 0.65, 0.04), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh("cylinder", Vector3(0.0, 1.0, 0.0), Vector3(0.1, 0.16, 0.4), stone_dark)
	var droplet := _add_mesh("sphere", Vector3(0.0, 1.36, 0.0), Vector3(0.15, 0.2, 0.15), _glow_mat)
	droplet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bobbing.append({"node": droplet, "base": droplet.position, "amp": 0.06, "speed": 1.5})
	for i in 4:
		var angle := TAU * float(i) / 4.0 + 0.5
		var sx := cos(angle) * 1.02
		var sz := sin(angle) * 1.02
		_add_mesh("box", Vector3(sx, 0.3, sz), Vector3(0.2, 0.6, 0.2), stone_dark)
		var cap := _add_mesh("box", Vector3(sx, 0.65, sz), Vector3(0.13, 0.13, 0.13), _glow_mat)
		cap.rotation.y = PI * 0.25
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light_height = 1.65
	_base_energy = 1.2
	_ember_emitter(Vector3(0.0, 1.3, 0.0), 16, 1.8, 0.12)

func _build_chain_brazier(stone_dark: Material, iron: Material, obsidian: Material) -> void:
	_add_mesh("cylinder", Vector3(0.0, 0.05, 0.0), Vector3(1.28, 1.42, 0.1), obsidian)
	_add_mesh("cylinder", Vector3(0.0, 0.11, 0.0), Vector3(1.04, 1.14, 0.07), stone_dark)
	for i in 4:
		var angle := TAU * float(i) / 4.0 + PI * 0.25
		var sx := cos(angle) * 1.16
		var sz := sin(angle) * 1.16
		_add_mesh("box", Vector3(sx, 0.72, sz), Vector3(0.17, 1.24, 0.17), obsidian)
		_add_mesh("box", Vector3(sx, 1.4, sz), Vector3(0.26, 0.14, 0.26), iron)
		var tip := _add_mesh("prism", Vector3(sx, 1.62, sz), Vector3(0.16, 0.34, 0.16), _glow_mat)
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		var bar := _add_mesh("box", Vector3(0.0, 1.28, 0.0), Vector3(2.38, 0.06, 0.08), iron)
		bar.rotation.y = PI * 0.5 * float(i)
	_add_mesh("cylinder", Vector3(0.0, 1.18, 0.0), Vector3(0.06, 0.06, 0.36), iron)
	_add_mesh("cylinder", Vector3(0.0, 1.42, 0.0), Vector3(0.48, 0.28, 0.34), iron)
	_add_mesh("sphere", Vector3(0.0, 1.6, 0.0), Vector3(0.26, 0.14, 0.26), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var angle := TAU * float(i) / 4.0 + 0.15
		var flame := _add_mesh("prism", Vector3(cos(angle) * 0.15, 1.82 + 0.05 * float(i % 2), sin(angle) * 0.15), Vector3(0.2, 0.44, 0.2), _glow_mat)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light_height = 1.95
	_base_energy = 1.3
	_ember_emitter(Vector3(0.0, 1.72, 0.0), 16, 1.3, 0.12)

func _build_lantern(stone: Material, stone_dark: Material, iron: Material) -> void:
	_add_mesh("cylinder", Vector3(0.0, 0.08, 0.0), Vector3(0.56, 0.68, 0.16), stone_dark)
	_add_mesh("cylinder", Vector3(0.0, 0.2, 0.0), Vector3(0.42, 0.5, 0.1), stone)
	_add_mesh("cylinder", Vector3(0.0, 1.36, 0.0), Vector3(0.055, 0.085, 2.34), iron)
	var arm := _add_mesh("box", Vector3(0.34, 2.48, 0.0), Vector3(0.82, 0.07, 0.07), iron)
	arm.rotation.z = 0.1
	_add_mesh("cylinder", Vector3(0.68, 2.34, 0.0), Vector3(0.02, 0.02, 0.22), iron)
	var lantern := Node3D.new()
	lantern.position = Vector3(0.68, 1.98, 0.0)
	add_child(lantern)
	_add_mesh("box", Vector3(0.0, 0.0, 0.0), Vector3(0.28, 0.44, 0.28), _glow_mat, lantern).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh("box", Vector3(0.0, 0.24, 0.0), Vector3(0.38, 0.07, 0.38), iron, lantern)
	_add_mesh("prism", Vector3(0.0, 0.39, 0.0), Vector3(0.4, 0.24, 0.4), iron, lantern)
	_add_mesh("box", Vector3(0.0, -0.24, 0.0), Vector3(0.36, 0.07, 0.36), iron, lantern)
	for i in 4:
		var sx := 0.15 if i % 2 == 0 else -0.15
		var sz := 0.15 if i < 2 else -0.15
		_add_mesh("box", Vector3(sx, 0.0, sz), Vector3(0.03, 0.46, 0.03), iron, lantern)
	_bobbing.append({"node": lantern, "base": lantern.position, "amp": 0.035, "speed": 1.1})
	_light_height = 2.0
	_base_energy = 1.15
	_ember_emitter(Vector3(0.68, 1.98, 0.0), 12, 2.1, 0.1)

func _build_obelisk(stone_dark: Material, obsidian: Material) -> void:
	_add_mesh("cylinder", Vector3(0.0, 0.06, 0.0), Vector3(1.04, 1.2, 0.12), stone_dark)
	_add_mesh("cylinder", Vector3(0.0, 0.17, 0.0), Vector3(0.82, 0.94, 0.12), obsidian)
	_add_mesh("box", Vector3(0.0, 1.72, 0.0), Vector3(0.66, 3.0, 0.58), obsidian)
	_add_mesh("prism", Vector3(0.0, 3.42, 0.0), Vector3(0.66, 0.46, 0.58), obsidian)
	_add_mesh("box", Vector3(0.0, 1.82, 0.305), Vector3(0.14, 2.1, 0.04), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:
		_add_mesh("box", Vector3(0.335 * float(side), 1.85, 0.0), Vector3(0.04, 1.6, 0.14), _glow_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crystal := _add_mesh("prism", Vector3(0.0, 3.94, 0.0), Vector3(0.3, 0.6, 0.3), _glow_mat)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bobbing.append({"node": crystal, "base": crystal.position, "amp": 0.07, "speed": 1.7})
	var spinner := Node3D.new()
	spinner.position = Vector3(0.0, 2.25, 0.0)
	add_child(spinner)
	for i in 3:
		var angle := TAU * float(i) / 3.0
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 0.42, 0.06)
		box.material = _glow_mat
		shard.mesh = box
		shard.position = Vector3(cos(angle) * 1.02, 0.1 * float(i % 2), sin(angle) * 1.02)
		shard.rotation.z = 0.35
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spinner.add_child(shard)
	_spinners.append(spinner)
	_light_height = 2.5
	_base_energy = 1.25
	_ember_emitter(Vector3(0.0, 2.6, 0.25), 12, 2.2, 0.11)

func _add_mesh(shape: String, pos: Vector3, size: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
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
			torus.rings = 28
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
	if parent != null:
		parent.add_child(node)
	else:
		add_child(node)
	return node
