extends "res://scenes/world/monster.gd"

## Bestiary creature runtime. Every mob, elite and boss of the twelve regions is
## driven by its entry in `bestiary.gd`: the parametric rig from
## `creature_rig.gd`, a pool of unique attack presets and an AI personality.
## This script owns combat mechanics for every attack kind, the procedural
## pose animation, phase transitions, summons, mirrors and death/respawn.

const CREATURE_SCENE_PATH := "res://scenes/world/creature.tscn"

@export var auto_stats := true
@export var mirror_decoy := false
@export var summoned := false
var scale_multiplier := 1.0

var _spec: Dictionary = {}
var _rig: Dictionary = {}
var _rig_root: Node3D
var _wings: Array[Node3D] = []
var _pal: Dictionary = {}
var _ai := "ground"
var _hover := 0.0
var _home_y := 0.0
var _spec_scale := 1.0
var _phase_index := 0
var _phase_dmg := 1.0
var _phase_spd := 1.0
var _cooldowns: Dictionary = {}
var _last_attack := ""
var _attack_key := ""
var _attack_kind := ""
var _attack_pose := "cast"
var _attack_dmg := 1.0
var _attack_range_val := 2.5
var _attack_min_range := 0.0
var _attack_pal: Dictionary = {}
var _attack_params: Dictionary = {}
var _events: Array = []
var _event_i := 0
var _shots: Array = []
var _lobs: Array = []
var _zones: Array = []
var _beams: Array = []
var _vortexes: Array = []
var _adds: Array = []
var _active_move := ""
var _move_t0 := 0.3
var _move_t1 := 0.65
var _move_speed_val := 12.0
var _move_radius := 1.8
var _move_hits_total := 1
var _move_hit_i := 0
var _move_started := false
var _move_done := false
var _move_from := Vector3.ZERO
var _move_target := Vector3.ZERO
var _burrowed := false
var _orbit_dir := 1.0
var _trail_acc := 0.0
var _skin_mat: ShaderMaterial
var _glow_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _life_time := 0.0
var _head_home := Vector3.ZERO
var _tail_home := Vector3.ZERO
var _ground_bob := 0.0

# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

func _ready() -> void:
	add_to_group("enemy")
	_spec = Bestiary.def(variant)
	if _spec.is_empty():
		push_warning("Creature: unknown bestiary id '%s' — using a fallback body." % variant)
		_spec = {
			"name": variant.capitalize(), "region": "", "tier": "mob", "archetype": "imp", "ai": "ground",
			"height": 1.4, "radius": 0.45, "hover": 0.0, "scale": 1.0, "health": 60.0, "damage": 10.0,
			"speed": 2.6, "range": 2.6, "interval": 1.9, "aggro": 13.0, "xp": 30.0, "gold": 5,
			"mat_kind": SurfaceKit.KIND_CLOTH, "rough": 0.9, "metallic": 0.0,
			"glow": Color(1.0, 0.7, 0.3), "eye": Color(1.0, 0.86, 0.5),
			"rig": {"body": Color(0.4, 0.3, 0.24), "body2": Color(0.6, 0.5, 0.4), "accent": Color(0.9, 0.6, 0.3), "dark": Color(0.12, 0.09, 0.08)},
			"attacks": [],
		}
	if String(_spec.get("tier", "mob")) == "boss" and not mirror_decoy:
		boss = true
	if boss:
		add_to_group("enemy_boss")
		deaggro_range = maxf(deaggro_range, 34.0)
		leash_range = maxf(leash_range, 40.0)
	if auto_stats:
		display_name = String(_spec.get("name", display_name))
		max_health = float(_spec.get("health", max_health))
		damage = float(_spec.get("damage", damage))
		move_speed = float(_spec.get("speed", move_speed))
		attack_range = float(_spec.get("range", attack_range))
		attack_interval = float(_spec.get("interval", attack_interval))
		aggro_range = float(_spec.get("aggro", aggro_range))
		xp_reward = float(_spec.get("xp", xp_reward))
		gold_reward = int(_spec.get("gold", gold_reward))
	elif display_name == "Mossling" or display_name == "":
		display_name = String(_spec.get("name", display_name))
	_height = float(_spec.get("height", 1.6))
	_radius = float(_spec.get("radius", 0.5))
	_hover = float(_spec.get("hover", 0.0))
	_spec_scale = float(_spec.get("scale", 1.0))
	_ai = String(_spec.get("ai", "ground"))
	_orbit_dir = 1.0 if randf() > 0.5 else -1.0
	_pal = {"c": _spec.get("glow", Color(1.0, 0.7, 0.3)), "g": _spec.get("glow", Color(1.0, 0.7, 0.3)), "shape": "glow"}
	_home_y = global_position.y
	_spawn_position = global_position
	_spawn_rotation = rotation.y
	_start_dormant = dormant
	health = max_health
	_wisp = _ai == "flyer" or _ai == "hover"
	_flash_color = (_spec.get("eye", Color(1.0, 0.86, 0.5)) as Color).lerp(Color.WHITE, 0.35)
	_collision = get_node_or_null("CollisionShape3D") as CollisionShape3D
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_build_visual()
	_build_body()
	_build_health_bar()
	_update_health_bar()
	if mirror_decoy:
		set_meta("mirror_decoy", true)
		if _bar_root != null:
			_bar_root.visible = false
		_rig_root.scale = _rig_root.scale * 0.94
	elif not summoned:
		_play_idle_pop()

func _build_visual() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "RigRoot"
	_visual.add_child(_rig_root)
	var outline := _outline_pass() if (boss and not mirror_decoy) else null
	var mat_kind := int(_spec.get("mat_kind", SurfaceKit.KIND_PLAIN))
	_skin_mat = RpgForms.sculpt_material(0.25, outline, float(_spec.get("rough", 0.9)), float(_spec.get("metallic", 0.0)), mat_kind, 0.86)
	_flash_materials.append(_skin_mat)
	_glow_mat = RpgForms.glow_material(_spec.get("glow", Color(1.0, 0.7, 0.3)), 2.1)
	_eye_mat = RpgForms.glow_material(_spec.get("eye", Color(1.0, 0.85, 0.5)), 2.7)
	_rig = CreatureRig.build(_rig_root, _spec, {"body": _skin_mat, "glow": _glow_mat, "eye": _eye_mat})
	for l in _rig.get("legs", []):
		if l is Node3D:
			_legs.append(l as Node3D)
	for a in _rig.get("arms", []):
		if a is Node3D:
			_arm_pivots.append(a as Node3D)
	for w in _rig.get("wings", []):
		if w is Node3D:
			_wings.append(w as Node3D)
	_head = _rig.get("head", null) as Node3D
	_tail = _rig.get("tail", null) as Node3D
	for o in _rig.get("orbs", []):
		if o is MeshInstance3D:
			_orb_meshes.append(o as MeshInstance3D)
	for l in _legs:
		l.set_meta("home", l.position)
	for a in _arm_pivots:
		a.set_meta("home", a.position)
	for w in _wings:
		w.set_meta("home", w.position)
		if not w.has_meta("fold"):
			w.set_meta("fold", -0.18)
	if _head != null:
		_head_home = _head.position
	if _tail != null:
		_tail_home = _tail.position
	_rig_root.position.y = _hover
	if (boss or String(_spec.get("tier", "")) == "elite") and not mirror_decoy:
		var light := OmniLight3D.new()
		light.light_color = _spec.get("glow", Color(1.0, 0.7, 0.3))
		light.light_energy = 1.5 if boss else 0.9
		light.omni_range = 7.5 if boss else 5.0
		light.position = Vector3(0.0, _height * 0.72, 0.0)
		_visual.add_child(light)

func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = _radius
	shape.height = maxf(_height, _radius * 2.0 + 0.1)
	if _collision != null:
		_collision.shape = shape
		_collision.position = Vector3(0.0, _height * 0.5, 0.0)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _fwd() -> Vector3:
	return Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))

func _to_player_dir() -> Vector3:
	if _player == null or not is_instance_valid(_player):
		return _fwd()
	var off := _player.global_position - global_position
	off.y = 0.0
	if off.length() < 0.05:
		return _fwd()
	return off.normalized()

func _flat_dist_to(pos: Vector3) -> float:
	var off := pos - global_position
	off.y = 0.0
	return off.length()

func _surface_y(x: float, z: float) -> float:
	var world := _world()
	if world != null and world.has_method("surface_height"):
		return float(world.call("surface_height", x, z))
	return _home_y

func _ground(pos: Vector3) -> Vector3:
	return Vector3(pos.x, _surface_y(pos.x, pos.z), pos.z)

# Keeps a creature on the terrain (or recovers it to its spawn if it somehow
# leaves the playable island) without touching health, phases or cooldowns, so
# an encounter is never reset by a grounding glitch.
func _ensure_grounded() -> void:
	if _dead or _burrowed:
		return
	var p := global_position
	if not is_finite(p.x) or not is_finite(p.y) or not is_finite(p.z):
		global_position = Vector3(_spawn_position.x, _surface_y(_spawn_position.x, _spawn_position.z), _spawn_position.z)
		velocity = Vector3.ZERO
		return
	var floor_y := _surface_y(p.x, p.z)
	if p.y < floor_y - 1.6:
		global_position.y = floor_y
		velocity.y = 0.0
	elif p.y > floor_y + 8.0:
		global_position.y = floor_y + _hover
		velocity.y = 0.0
	if Vector2(global_position.x, global_position.z).length() > 96.0:
		global_position = Vector3(_spawn_position.x, _surface_y(_spawn_position.x, _spawn_position.z), _spawn_position.z)
		velocity = Vector3.ZERO
		_chasing = false

func _eff_damage() -> float:
	return damage * _phase_dmg

func _attacks() -> Array:
	return _spec.get("attacks", [])

func _airborne() -> bool:
	return _wisp or _ai == "burrow"

func _keep_air_height(delta: float) -> void:
	if _burrowed or _active_move != "":
		return
	if _ai == "flyer" or _ai == "hover":
		global_position.y = lerpf(global_position.y, _surface_y(global_position.x, global_position.z) + _hover, 1.0 - exp(-3.5 * delta))
	elif _ai == "burrow":
		var bob := sin(_time * 6.0) * 0.07
		global_position.y = lerpf(global_position.y, _surface_y(global_position.x, global_position.z) + _hover + bob, 1.0 - exp(-5.0 * delta))

func _shrine_wakens() -> bool:
	if variant != "briar_warden":
		return true
	var shrine := get_tree().get_first_node_in_group("shrine")
	if shrine == null or not shrine.has_method("is_lit"):
		return false
	return bool(shrine.call("is_lit"))

# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	_life_time += delta
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_tick_effects(delta)
	if _dead:
		return
	if not _cooldowns.is_empty():
		for k in _cooldowns.keys():
			var v := float(_cooldowns[k]) - delta
			if v <= 0.0:
				_cooldowns.erase(k)
			else:
				_cooldowns[k] = v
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
		if dormant and boss and variant != "briar_warden" and is_instance_valid(_player) \
				and global_position.distance_to(_player.global_position) < 9.0:
			awaken()
		_idle(delta)
		return

	var offset := _player.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var speed := move_speed * _phase_spd * _slow_multiplier()

	if not _chasing:
		if distance <= aggro_range:
			_chasing = true
	elif distance > deaggro_range \
			or global_position.distance_to(_spawn_position) > leash_range:
		_chasing = false

	if _swing > 0.0:
		_update_swing(delta)
		velocity.y = -20.0 if not _airborne() else 0.0
		if _active_move == "":
			velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-12.0 * delta))
			velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-12.0 * delta))
		move_and_slide()
		_keep_air_height(delta)
		_ensure_grounded()
		_animate(delta, distance)
		return

	if _chasing and distance > 0.01:
		var to_player := offset / distance
		var desired := Vector3.ZERO
		match _ai:
			"kite":
				if distance < 4.4:
					desired = -to_player * speed * 0.85
				elif distance > maxf(attack_range * 0.8, 6.2):
					desired = to_player * speed
				else:
					desired = Vector3(-to_player.z, 0.0, to_player.x) * speed * 0.5 * _orbit_dir
			"flyer":
				if distance > attack_range * 0.72:
					var weave := Vector3(-to_player.z, 0.0, to_player.x) * sin(_time * 2.4 + float(get_instance_id() % 7)) * 0.35
					desired = (to_player + weave).normalized() * speed
			_:
				if distance > attack_range * 0.8:
					desired = to_player * speed
		velocity.x = lerpf(velocity.x, desired.x, 1.0 - exp(-7.0 * delta))
		velocity.z = lerpf(velocity.z, desired.z, 1.0 - exp(-7.0 * delta))
		var wanted_yaw := atan2(-to_player.x, -to_player.z)
		rotation.y = lerp_angle(rotation.y, wanted_yaw, 1.0 - exp(-7.5 * delta))
		if _attack_cooldown <= 0.0 and distance <= _pick_trigger_range(distance):
			var key := _pick_attack(distance)
			if key != "":
				_start_attack(key)
	else:
		health = minf(max_health, health + max_health * 0.08 * delta)
		_update_health_bar()
		var home := _spawn_position - global_position
		home.y = 0.0
		if home.length() > 1.2:
			var d2 := home.normalized() * speed * 0.45
			velocity.x = lerpf(velocity.x, d2.x, 1.0 - exp(-3.0 * delta))
			velocity.z = lerpf(velocity.z, d2.z, 1.0 - exp(-3.0 * delta))
			rotation.y = lerp_angle(rotation.y, atan2(-home.x, -home.z), 1.0 - exp(-2.5 * delta))
		else:
			velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-4.0 * delta))
			velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-4.0 * delta))

	velocity.y = -20.0 if not _airborne() else 0.0
	_cleanup_if_orphan_summon()
	move_and_slide()
	_keep_air_height(delta)
	_ensure_grounded()
	if _swing > 0.0 and not _dead:
		_update_swing(delta)
	_animate(delta, distance)

func _cleanup_if_orphan_summon() -> void:
	if not summoned or not has_meta("summon_owner"):
		return
	var owner_ref = get_meta("summon_owner")
	if not is_instance_valid(owner_ref) or owner_ref.is_queued_for_deletion():
		queue_free()

func _idle(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-4.0 * delta))
	velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-4.0 * delta))
	velocity.y = 0.0 if _airborne() else -20.0
	_cleanup_if_orphan_summon()
	move_and_slide()
	_keep_air_height(delta)
	_ensure_grounded()
	_animate(delta, 999.0)

func _update_distracted(delta: float) -> void:
	var offset := _distract_point - global_position
	offset.y = 0.0
	var distance := offset.length()
	var speed := move_speed * _phase_spd * _slow_multiplier()
	if distance > 2.0:
		var dir := offset / maxf(distance, 0.01)
		velocity.x = lerpf(velocity.x, dir.x * speed, 1.0 - exp(-7.0 * delta))
		velocity.z = lerpf(velocity.z, dir.z * speed, 1.0 - exp(-7.0 * delta))
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-6.0 * delta))
	else:
		velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-10.0 * delta))
		velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-10.0 * delta))
		rotation.y += delta * 1.4
	velocity.y = 0.0 if _airborne() else -20.0
	move_and_slide()
	_keep_air_height(delta)
	_ensure_grounded()
	_animate(delta, distance)

# ---------------------------------------------------------------------------
# Attack selection
# ---------------------------------------------------------------------------

func _attack_in_range(key: String, distance: float) -> bool:
	if _cooldowns.has(key):
		return false
	var preset: Array = Bestiary.attack(key)
	if preset.size() < 10:
		return false
	var params: Dictionary = preset[9]
	if int(params.get("phase_min", 1)) > _phase_index + 1:
		return false
	return distance <= float(preset[3]) + 0.35 and distance >= float(preset[4]) - 0.25

func _pick_trigger_range(distance: float) -> float:
	var reach := attack_range
	for key in _attacks():
		if _attack_in_range(String(key), distance):
			var preset: Array = Bestiary.attack(String(key))
			reach = maxf(reach, float(preset[3]) + 0.3)
	return reach

func _pick_attack(distance: float) -> String:
	var options: Array = []
	for key in _attacks():
		var k := String(key)
		if _attack_in_range(k, distance):
			options.append(k)
	if options.is_empty():
		return ""
	if _last_attack != "" and options.size() > 1 and options.has(_last_attack):
		options.erase(_last_attack)
	return String(options[randi() % options.size()])

func _start_attack(key: String) -> void:
	var preset: Array = Bestiary.attack(key)
	if preset.size() < 10:
		return
	_attack_key = key
	_attack_kind = String(preset[0])
	_attack_total = maxf(float(preset[2]), 0.25)
	_attack_range_val = float(preset[3])
	_attack_min_range = float(preset[4])
	_attack_dmg = float(preset[5])
	_attack_pose = String(preset[7])
	_attack_pal = Bestiary.fx(String(preset[8]))
	_attack_params = preset[9]
	_attack_type = _attack_kind
	_attack_flags.clear()
	_events.clear()
	_event_i = 0
	_active_move = ""
	_move_started = false
	_move_done = false
	_move_hit_i = 0
	_burrowed = false
	_swing = _attack_total
	_last_attack = key
	var cd := float(preset[6])
	_cooldowns[key] = (cd if cd > 0.0 else attack_interval * 0.95) * clampf(1.0 / _phase_spd, 0.55, 1.0) * 0.85
	_attack_cooldown = 0.3
	if _player != null and is_instance_valid(_player):
		var off := _player.global_position - global_position
		off.y = 0.0
		if off.length() > 0.05:
			rotation.y = atan2(-off.x, -off.z)
	_plan_attack()
	_events.sort_custom(func(a, b): return float(a.get("t", 0.0)) < float(b.get("t", 0.0)))
	# Opening flourish: a soft ring under the caster in the spell colour.
	var ring_c: Color = _attack_pal.get("g", Color(1.0, 0.7, 0.3))
	_shock_ring(global_position, clampf(_height * 0.55, 0.7, 1.8), Color(ring_c.r, ring_c.g, ring_c.b, 0.35))

func _set_move(mode: String, q: Dictionary) -> void:
	_active_move = mode
	_move_t0 = float(q.get("m0", 0.3))
	_move_t1 = float(q.get("m1", 0.65))
	_move_speed_val = float(q.get("dash_speed", 12.0))
	_move_radius = float(q.get("radius", 1.8))
	_move_hits_total = maxi(1, int(q.get("hits", 1)))
	_move_hit_i = 0
	_move_started = false
	_move_done = false

# ---------------------------------------------------------------------------
# Attack planning: turn the preset into timed events
# ---------------------------------------------------------------------------

func _ev(t: float, what: String, data: Dictionary = {}) -> void:
	var d := data.duplicate()
	d["t"] = clampf(t, 0.0, 0.995)
	d["what"] = what
	_events.append(d)

func _plan_line(q: Dictionary, style: String) -> void:
	var count := maxi(1, int(q.get("count", 6)))
	var spacing := float(q.get("spacing", 1.7))
	var radius := float(q.get("radius", 1.6))
	var gap := float(q.get("delay", 0.12))
	var dir := _to_player_dir()
	var start := global_position + dir * (spacing * 0.85)
	for i in count:
		var pos := start + dir * (spacing * float(i))
		var t := clampf(0.36 + float(i) * gap / _attack_total, 0.0, 0.9)
		_ev(t, "zone", {"pos": _ground(pos), "radius": radius, "delay": 0.45, "mult": _attack_dmg, "impact": style})

func _plan_wall(q: Dictionary) -> void:
	var dir := _to_player_dir()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var center := global_position + _fwd() * float(q.get("dist", 6.5))
	var count := maxi(1, int(q.get("count", 6)))
	var spacing := float(q.get("spacing", 1.3))
	var gap := float(q.get("delay", 0.13))
	for i in count:
		var off := (float(i) - float(count - 1) * 0.5) * spacing
		var t := clampf(0.38 + absf(off) * gap / (_attack_total * spacing), 0.0, 0.85)
		_ev(t, "zone", {"pos": _ground(center + side * off), "radius": float(q.get("radius", 1.1)), "delay": 0.5, "mult": _attack_dmg * 0.85, "impact": "ice"})

func _plan_attack() -> void:
	var k := _attack_kind
	var q := _attack_params
	var pal: Dictionary = _attack_pal
	match k:
		"melee_arc":
			_ev(0.46, "arc_fx", {"radius": float(q.get("reach", 2.8)) * 0.9, "height": _height * 0.62, "energy": 160.0})
			_ev(0.52, "cone", {"range": float(q.get("reach", 2.8)) + 0.4, "half_angle": float(q.get("arc", 120.0)) * 0.5, "mult": _attack_dmg})
		"flurry":
			var hits := maxi(1, int(q.get("hits", 2)))
			for i in hits:
				var t := lerpf(0.26, 0.8, (float(i) + 0.5) / float(hits))
				_ev(t - 0.03, "arc_fx", {"radius": float(q.get("reach", 2.5)) * 0.76, "height": _height * 0.6, "energy": 120.0, "alt": i % 2 == 1})
				_ev(t, "cone", {"range": float(q.get("reach", 2.5)) + 0.35, "half_angle": float(q.get("arc", 85.0)) * 0.5, "mult": _attack_dmg * (float(q.get("final", 1.0)) if i == hits - 1 else 1.35 / float(hits))})
		"double_snap":
			for t in [0.3, 0.66]:
				_ev(float(t) - 0.03, "arc_fx", {"radius": float(q.get("reach", 2.6)) * 0.82, "height": _height * 0.5, "energy": 130.0})
				_ev(float(t), "cone", {"range": float(q.get("reach", 2.6)) + 0.35, "half_angle": float(q.get("arc", 90.0)) * 0.5, "mult": _attack_dmg * 0.62})
		"spin_swipe", "tentacle_sweep":
			var hits2 := maxi(1, int(q.get("hits", 2)))
			for i in hits2:
				var t2 := lerpf(0.24, 0.78, (float(i) + 0.45) / float(hits2))
				_ev(t2 - 0.03, "arc_fx", {"radius": float(q.get("reach", 3.1)) * 0.92, "height": _height * 0.6, "energy": 170.0})
				_ev(t2, "cone", {"range": float(q.get("reach", 3.1)) + 0.4, "half_angle": 180.0, "mult": _attack_dmg * 1.18 / float(hits2)})
		"line_thrust":
			_set_move("dash", q)
			_ev(0.5, "line", {"length": float(q.get("reach", 5.0)) + 0.4, "width": float(q.get("width", 1.0)) + 0.5, "mult": _attack_dmg})
		"overhead_crush":
			var reach := float(q.get("reach", 3.0))
			var radius := float(q.get("radius", 3.0))
			var spot := _ground(global_position + _fwd() * reach * 0.62)
			_ev(0.2, "zone", {"pos": spot, "radius": radius, "delay": _attack_total * 0.4, "mult": _attack_dmg, "impact": "slam"})
		"burrow_ambush":
			_set_move("burrow", q)
			_ev(float(q.get("m1", 0.56)) - 0.005, "burrow_erupt", {"radius": float(q.get("radius", 2.2)), "mult": _attack_dmg})
		"blink_strike":
			_set_move("blink", q)
			_ev(float(q.get("m0", 0.42)), "blink", {"reach": float(q.get("reach", 2.2))})
			_ev(float(q.get("m0", 0.42)) + 0.12, "arc_fx", {"radius": 1.9, "height": _height * 0.6, "energy": 150.0})
			_ev(float(q.get("m0", 0.42)) + 0.15, "cone", {"range": float(q.get("reach", 2.2)) + 0.55, "half_angle": 78.0, "mult": _attack_dmg})
		"charge":
			_set_move(String(q.get("move", "dash")), q)
		"leap_slam":
			_set_move("leap", q)
			_ev(float(q.get("m0", 0.32)), "leap_start")
			_ev(float(q.get("m1", 0.64)), "leap_land", {"radius": float(q.get("radius", 2.2)), "mult": _attack_dmg})
		"fear_howl":
			_ev(0.42, "cone", {"range": float(q.get("range", 6.5)), "half_angle": float(q.get("half_angle", 48.0)), "mult": _attack_dmg, "fx": "noise", "count": int(q.get("count", 6))})
		"sonic_cone":
			_ev(0.4, "cone", {"range": float(q.get("range", 7.5)), "half_angle": float(q.get("half_angle", 42.0)), "mult": _attack_dmg, "fx": "noise", "count": 7, "ripple": true})
		"breath_cone":
			var ticks := maxi(1, int(q.get("ticks", 3)))
			for i in ticks:
				var tb := lerpf(0.34, 0.86, float(i) / float(maxi(ticks - 1, 1)))
				_ev(tb, "cone", {"range": float(q.get("range", 5.5)), "half_angle": float(q.get("half_angle", 35.0)), "mult": _attack_dmg * 1.15 / float(ticks), "fx": "breath"})
		"fan_volley":
			_ev(0.44, "shots_fan", {"count": int(q.get("count", 5)), "spread": float(q.get("spread", 50.0)), "shape": String(q.get("shape", pal.get("shape", "glow"))), "size": float(q.get("size", 1.0)), "mult": _attack_dmg, "speed": 10.5})
		"aimed_bolt":
			var n := maxi(1, int(q.get("count", 3)))
			for i in n:
				_ev(0.4 + float(i) * float(q.get("interval", 0.16)) / _attack_total, "shot", {"shape": String(q.get("shape", pal.get("shape", "orb"))), "size": float(q.get("size", 1.0)), "mult": _attack_dmg * (1.0 if n == 1 else 0.62), "speed": 13.5})
		"ring_volley":
			_ev(0.44, "ring_shots", {"count": int(q.get("count", 8)), "dist": float(q.get("dist", 7.5)), "shape": String(q.get("shape", pal.get("shape", "glow"))), "size": float(q.get("size", 1.0)), "mult": _attack_dmg * 0.8})
		"crescent_wave":
			_ev(0.44, "crescent", {"count": int(q.get("count", 3)), "spread": float(q.get("spread", 20.0)), "dist": float(q.get("dist", 10.0)), "flight": float(q.get("flight", 0.55)), "size": float(q.get("size", 1.2)), "mult": _attack_dmg})
		"mortar_lob":
			_ev(0.42, "lobs", {"count": int(q.get("count", 3)), "radius": float(q.get("radius", 1.9)), "delay": float(q.get("delay", 1.0)), "spread": float(q.get("spread", 2.6)), "mult": _attack_dmg, "impact": "bomb"})
		"mine_field":
			_ev(0.4, "mines", {"count": int(q.get("count", 4)), "radius": float(q.get("radius", 1.9)), "arm": float(q.get("arm", 0.9)), "spread": float(q.get("spread", 4.5)), "around_self": String(q.get("around", "")) == "self", "mult": _attack_dmg})
		"beam_line", "drain_beam":
			_ev(0.0, "beam", {"length": float(q.get("length", 12.0)), "width": float(q.get("width", 1.4)), "telegraph": float(q.get("telegraph", 0.55)), "fire": float(q.get("fire", 0.3)), "sweep": float(q.get("sweep", 0.0)), "mult": _attack_dmg, "heal": float(q.get("heal", 0.0))})
		"geyser_line":
			_plan_line(q, "geyser")
		"root_lance":
			_plan_line(q, "roots")
		"ice_wall":
			_plan_wall(q)
		"pull_vortex":
			_ev(0.35, "vortex", {"dist": float(q.get("dist", 6.0)), "radius": float(q.get("radius", 3.5)), "strength": float(q.get("strength", 8.0)), "pull_time": float(q.get("pull_time", 1.0))})
		"spore_cloud":
			_ev(0.42, "clouds", {"count": int(q.get("count", 2)), "radius": float(q.get("radius", 2.2)), "duration": float(q.get("duration", 4.0)), "interval": float(q.get("interval", 0.7)), "dist": float(q.get("dist", 0.0)), "radial": bool(q.get("radial", false)), "mult": _attack_dmg})
		"petal_storm":
			var waves := maxi(1, int(q.get("waves", 2)))
			for w in waves:
				var tw := clampf(0.42 + float(w) * 0.24, 0.0, 0.82)
				_ev(tw, "ring_shots", {"count": int(q.get("count", 8)), "dist": float(q.get("dist", 8.0)), "shape": String(q.get("shape", "leaf")), "size": 1.05, "mult": _attack_dmg * 0.7, "spiral": 0.35 * float(w), "center_off": Vector3(cos(_time * 3.0), 0.0, sin(_time * 3.0)) * 0.6})
		"meteor_rain":
			_ev(0.4, "lobs", {"count": int(q.get("count", 7)), "radius": float(q.get("radius", 2.0)), "delay": float(q.get("delay", 1.15)), "spread": float(q.get("spread", 5.0)), "mult": _attack_dmg * 0.85, "impact": "meteor"})
		"lightning_field":
			_ev(0.4, "lobs", {"count": int(q.get("count", 8)), "radius": float(q.get("radius", 1.9)), "delay": float(q.get("delay", 1.05)), "spread": float(q.get("spread", 5.5)), "mult": _attack_dmg * 0.85, "impact": "lightning"})
		"void_rift":
			_ev(0.4, "lobs", {"count": int(q.get("count", 3)), "radius": float(q.get("radius", 1.9)), "delay": float(q.get("delay", 1.15)), "spread": float(q.get("spread", 3.2)), "mult": _attack_dmg * 0.9, "impact": "rift", "pull": bool(q.get("pull", false))})
		"chain_lightning":
			_ev(0.45, "chain", {"jumps": int(q.get("jumps", 3)), "radius": float(q.get("radius", 1.7)), "mult": _attack_dmg})
		"ring_nova":
			var delay := float(q.get("delay", 0.9))
			_ev(0.08, "nova_mark", {"radius": float(q.get("radius", 4.5)), "pillars": bool(q.get("pillars", false)), "pillar_count": int(q.get("pillar_count", 6)), "delay": delay})
			var tt := clampf(0.08 + delay / _attack_total, 0.1, 0.95)
			_ev(tt, "nova", {"radius": float(q.get("radius", 4.5)), "pillars": bool(q.get("pillars", false)), "pillar_count": int(q.get("pillar_count", 6)), "mult": _attack_dmg})
		"quake_rings":
			var rings := maxi(1, int(q.get("rings", 3)))
			var base := 0.08 + float(q.get("delay", 1.0)) / _attack_total
			for i in rings:
				var tr := base + float(i) * 0.1
				var outer_r := float(q.get("radius", 5.6)) * float(i + 1) / float(rings)
				_ev(clampf(tr - 0.55, 0.03, 0.9), "quake_mark", {"radius": outer_r})
				_ev(clampf(tr, 0.05, 0.96), "quake", {"radius": outer_r, "inner": float(q.get("radius", 5.6)) * float(i) / float(rings), "mult": _attack_dmg * (0.95 if i == 0 else 0.75)})
		"summon_adds":
			_ev(0.5, "summon", {"count": int(q.get("count", 2)), "variant": String(q.get("variant", ""))})
		"mirror_images":
			_ev(0.5, "mirrors", {"count": int(q.get("count", 2))})
		"self_heal":
			_ev(0.55, "heal", {"heal": float(q.get("heal", 0.12))})
		_:
			_ev(0.5, "cone", {"range": _attack_range_val, "half_angle": 60.0, "mult": _attack_dmg})

# ---------------------------------------------------------------------------
# Attack timeline
# ---------------------------------------------------------------------------

func _update_swing(delta: float) -> void:
	if _swing <= 0.0:
		return
	_swing = maxf(0.0, _swing - delta)
	var p := 1.0 - _swing / maxf(_attack_total, 0.001)
	while _event_i < _events.size() and p >= float(_events[_event_i].get("t", 0.0)):
		_run_event(_events[_event_i])
		_event_i += 1
		if _dead:
			return
	if _active_move != "":
		_update_move(p, delta)
	if _swing <= 0.0 and not _dead:
		_attack_cooldown = maxf(_attack_cooldown, 0.16)
		_active_move = ""
		_attack_key = ""
		_burrowed = false
		velocity.x = 0.0
		velocity.z = 0.0

func _update_move(p: float, delta: float) -> void:
	var mode := _active_move
	velocity.x = 0.0
	velocity.z = 0.0
	match mode:
		"leap":
			if not _move_started and p >= _move_t0:
				_move_started = true
				_move_from = global_position
				if _player != null and is_instance_valid(_player):
					_move_target = _ground(_player.global_position)
					var off := _move_target - _move_from
					if off.length() > 0.05:
						rotation.y = atan2(-off.x, -off.z)
				else:
					_move_target = _ground(global_position + _fwd() * 5.0)
				VFXKit.dust(_world(), _move_from + Vector3(0.0, 0.2, 0.0), Color(0.7, 0.64, 0.54), {"amount": 8, "scale": 0.8, "lifetime": 0.5, "speed_max": 1.6, "radius": 0.6})
			if _move_started and p < _move_t1:
				var u := clampf((p - _move_t0) / maxf(_move_t1 - _move_t0, 0.001), 0.0, 1.0)
				var pos := _move_from.lerp(_move_target, u)
				pos.y = _move_from.y + sin(u * PI) * (2.4 + _move_radius * 0.45)
				global_position = pos
			elif _move_started and not _move_done:
				_move_done = true
				global_position = _move_target
		"burrow":
			if not _move_started and p >= _move_t0:
				_move_started = true
				_burrowed = true
				VFXKit.dust(_world(), global_position + Vector3(0.0, 0.2, 0.0), Color(0.66, 0.58, 0.46), {"amount": 10, "scale": 0.9, "lifetime": 0.6, "speed_max": 2.0, "radius": 0.7})
				_shock_ring(global_position, 1.4, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.45))
			if _move_started and not _move_done:
				var tgt := global_position
				if _player != null and is_instance_valid(_player):
					tgt = _ground(_player.global_position)
				var dir := tgt - global_position
				dir.y = 0.0
				var dist := dir.length()
				var remaining := maxf((_move_t1 - p) * _attack_total, 0.001)
				var step := dist / remaining * delta
				if dist > 0.05:
					step = minf(step, dist)
					var next := global_position + dir / dist * step
					global_position.x = next.x
					global_position.z = next.z
					rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))
				_trail_acc += delta
				if _trail_acc > 0.09:
					_trail_acc = 0.0
					_spawn_dust_puff(global_position + Vector3(randf_range(-0.3, 0.3), 0.15, randf_range(-0.3, 0.3)), Color(0.6, 0.52, 0.4, 0.7))
				if p >= _move_t1 - 0.03:
					_move_done = true
		"blink":
			pass
		_:
			# dash / roll / dive
			if not _move_started and p >= _move_t0:
				_move_started = true
				_move_from = global_position
				if _player != null and is_instance_valid(_player):
					var off := _player.global_position - global_position
					off.y = 0.0
					_move_target = global_position + off
					if off.length() > 0.05:
						rotation.y = atan2(-off.x, -off.z)
				else:
					_move_target = global_position + _fwd() * 6.0
				_shock_ring(global_position, 1.3, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.4))
			if _move_started and not _move_done:
				var remain := _move_target - global_position
				remain.y = 0.0
				var dist := remain.length()
				var window := maxf((_move_t1 - _move_t0) * _attack_total, 0.001)
				var step := minf(_move_speed_val * delta, dist / maxf(_move_t1 - p, 0.02) * 0.9)
				if dist <= 0.12 or p >= _move_t1:
					_move_done = true
				else:
					var mv := remain / dist * minf(step, dist)
					global_position.x += mv.x
					global_position.z += mv.z
					_trail_acc += delta
					if _trail_acc > 0.07:
						_trail_acc = 0.0
						_spawn_dust_puff(global_position + Vector3(randf_range(-0.25, 0.25), 0.18, randf_range(-0.25, 0.25)), Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.55))
				var frac := clampf((p - _move_t0) / maxf(_move_t1 - _move_t0, 0.001), 0.0, 1.0)
				while _move_hit_i < _move_hits_total and frac >= float(_move_hit_i + 1) / float(_move_hits_total) - 0.0001:
					_move_hit_i += 1
					var bonus := 1.25 if (_move_hit_i == _move_hits_total and _move_hits_total > 1) else 1.0
					if _player != null and is_instance_valid(_player) and _flat_dist_to(_player.global_position) <= _move_radius + 0.6:
						_strike_player(_eff_damage() * _attack_dmg * bonus)
						VFXKit.impact(_world(), _player.global_position + Vector3(0.0, 0.9, 0.0), _pal.get("g", Color.WHITE), 0.9, {"dust": true})
				if _move_done:
					_spawn_dust_burst(clampf(_move_radius, 1.2, 3.0))
					_shock_ring(global_position, _move_radius, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.55))

func _world() -> Node:
	return get_parent()

func _run_event(ev: Dictionary) -> void:
	var what := String(ev.get("what", ""))
	var q := _attack_params
	match what:
		"arc_fx":
			var radius := float(ev.get("radius", 2.6))
			var col: Color = _pal.get("c", Color(1.0, 0.8, 0.4))
			_spawn_arc_fx(Color(col.r, col.g, col.b, 0.9), radius, 0.3 if not bool(ev.get("alt", false)) else 0.34, float(ev.get("energy", 150.0)) * (0.82 if bool(ev.get("alt", false)) else 1.0), float(ev.get("height", _height * 0.6)))
		"cone":
			var rng := float(ev.get("range", 3.0))
			var half := float(ev.get("half_angle", 60.0))
			var mult := float(ev.get("mult", 1.0))
			var fx := String(ev.get("fx", ""))
			var hit := _cone_hit(rng, half, mult)
			var center := global_position + Vector3(0.0, _height * 0.55, 0.0)
			if fx == "noise":
				_spawn_cone_fx(rng, half, 1.4, int(ev.get("count", 6)), 11.0, 0.42)
				_shock_ring(global_position, rng * 0.75, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.4))
			elif fx == "breath":
				_spawn_cone_fx(rng, half, 1.9, 7, 15.0, 0.34)
				VFXKit.embers(_world(), center + _fwd() * 1.4, _pal.g, {"amount": 12, "lifetime": 0.7, "radius": 0.4, "scale": 0.9, "speed_min": 1.2, "speed_max": 4.2, "gravity": Vector3(0.0, 0.8, 0.0), "direction": _fwd(), "spread": half + 12.0})
			else:
				VFXKit.sparks(_world(), center + _fwd() * rng * 0.5, _pal.g, {"amount": 12, "scale": 0.72, "speed": 5.2, "lifetime": 0.38, "spread": half + 8.0, "direction": _fwd(), "gravity": Vector3(0.0, -3.0, 0.0)})
			if hit:
				VFXKit.impact(_world(), _player.global_position + Vector3(0.0, 0.9, 0.0), _pal.get("g", Color.WHITE), 0.85, {"dust": true})
		"shots_fan":
			var n := maxi(1, int(ev.get("count", 5)))
			var spread := float(ev.get("spread", 50.0))
			var shape := String(ev.get("shape", "glow"))
			var size := float(ev.get("size", 1.0))
			var mult := float(ev.get("mult", 1.0))
			var speed := float(ev.get("speed", 10.5))
			var base_dir := _to_player_dir()
			var from := global_position + Vector3(0.0, _height * 0.62, 0.0) + base_dir * 0.7
			for i in n:
				var a := deg_to_rad(lerpf(-spread, spread, float(i) / float(maxi(n - 1, 1)))) if n > 1 else 0.0
				var dir := base_dir.rotated(Vector3.UP, a)
				_spawn_shot(from, dir, speed * randf_range(0.94, 1.07), mult * (1.0 if n == 1 else 0.82), shape, size, {"radius": 0.55})
			VFXKit.flash(_world(), from, _pal.get("c", Color.WHITE), 1.1 * size, 0.16)
		"shot":
			var shape2 := String(ev.get("shape", "orb"))
			var from2 := global_position + Vector3(0.0, _height * 0.62, 0.0) + _fwd() * 0.7
			var dir2 := _to_player_dir()
			if _player != null and is_instance_valid(_player):
				var aim := _player.global_position + Vector3(0.0, 0.9, 0.0) - from2
				if aim.length() > 0.1:
					dir2 = aim.normalized()
			_spawn_shot(from2, dir2, float(ev.get("speed", 13.0)), float(ev.get("mult", 1.0)), shape2, float(ev.get("size", 1.0)), {"radius": 0.55, "aimed": true})
			VFXKit.flash(_world(), from2, _pal.get("c", Color.WHITE), 0.9, 0.12)
		"ring_shots":
			_ring_shots(ev)
		"crescent":
			var n2 := maxi(1, int(ev.get("count", 3)))
			var spread2 := float(ev.get("spread", 20.0))
			var dist := float(ev.get("dist", 10.0))
			var flight := maxf(float(ev.get("flight", 0.55)), 0.2)
			var size2 := float(ev.get("size", 1.2))
			var base_dir2 := _to_player_dir()
			var from3 := global_position + Vector3(0.0, _height * 0.55, 0.0) + base_dir2 * 0.8
			for i in n2:
				var a2 := deg_to_rad(lerpf(-spread2, spread2, float(i) / float(maxi(n2 - 1, 1)))) if n2 > 1 else 0.0
				var dir3 := base_dir2.rotated(Vector3.UP, a2)
				_spawn_shot(from3, dir3, dist / flight, float(ev.get("mult", 1.0)) * 0.9, "crescent", size2, {"radius": 0.75, "ttl": flight + 0.05, "spin": 7.0})
			VFXKit.flash(_world(), from3, _pal.get("g", Color.WHITE), 1.4, 0.18)
		"lobs":
			_lobs_event(ev)
		"mines":
			var n3 := maxi(1, int(ev.get("count", 4)))
			var around_self := bool(ev.get("around_self", false))
			var center := _ground(global_position) if around_self else _ground(_player.global_position if _player != null else global_position + _fwd() * 4.0)
			for i in n3:
				var ang := TAU * float(i) / float(n3) + randf_range(-0.3, 0.3)
				var rr := randf_range(0.8, float(ev.get("spread", 4.5))) if around_self else float(ev.get("spread", 4.5)) * sqrt(randf())
				var pos := center + Vector3(cos(ang), 0.0, sin(ang)) * rr
				_spawn_zone({"pos": _ground(pos), "radius": float(ev.get("radius", 1.9)), "delay": float(ev.get("arm", 0.9)) + float(ev.get("lifetime", 7.5)), "arm": float(ev.get("arm", 0.9)), "mult": float(ev.get("mult", 1.0)), "impact": "mine", "mine": true})
		"clouds":
			var n4 := maxi(1, int(ev.get("count", 2)))
			var radius := float(ev.get("radius", 2.2))
			var base_pos := _ground(global_position + _fwd() * float(ev.get("dist", 0.0)))
			for i in n4:
				var pos2 := base_pos
				if bool(ev.get("radial", false)):
					var ang2 := TAU * float(i) / float(n4) + randf_range(-0.2, 0.2)
					pos2 = _ground(global_position) + Vector3(cos(ang2), 0.0, sin(ang2)) * float(ev.get("dist", 5.0))
				elif i > 0 or float(ev.get("dist", 0.0)) == 0.0:
					var ang3 := randf() * TAU
					pos2 = base_pos + Vector3(cos(ang3), 0.0, sin(ang3)) * randf_range(0.5, 2.2)
				_spawn_cloud(_ground(pos2), radius, float(ev.get("duration", 4.0)), float(ev.get("interval", 0.7)), float(ev.get("mult", 1.0)))
		"beam":
			_start_beam(ev)
		"vortex":
			_start_vortex(ev)
		"chain":
			_chain_lightning(ev)
		"zone":
			_spawn_zone({"pos": ev.get("pos", global_position), "radius": float(ev.get("radius", 2.0)), "delay": float(ev.get("delay", 0.45)), "mult": float(ev.get("mult", 1.0)), "impact": String(ev.get("impact", "burst"))})
		"line":
			_line_hit(float(ev.get("length", 5.0)), float(ev.get("width", 1.2)), float(ev.get("mult", 1.0)))
		"blink":
			_do_blink(float(ev.get("reach", 2.2)))
		"leap_start":
			pass
		"leap_land":
			var lr := float(ev.get("radius", 2.2))
			_shock_ring(global_position, lr, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.85))
			_spawn_dust_burst(lr)
			VFXKit.explosion(_world(), global_position + Vector3(0.0, 0.15, 0.0), _pal.get("c", Color.WHITE), lr * 0.62, {"dust_color": Color(0.56, 0.5, 0.42)})
			_aoe_hit(global_position, lr, float(ev.get("mult", 1.0)))
		"burrow_erupt":
			_move_done = true
			_burrowed = false
			global_position.y = _surface_y(global_position.x, global_position.z) + _hover
			var br := float(ev.get("radius", 2.2))
			_shock_ring(global_position, br, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.85))
			_spawn_dust_burst(br)
			VFXKit.explosion(_world(), global_position + Vector3(0.0, 0.15, 0.0), _pal.get("c", Color.WHITE), br * 0.6, {"dust_color": Color(0.56, 0.46, 0.34)})
			_aoe_hit(global_position, br, float(ev.get("mult", 1.0)))
		"nova_mark":
			var nr := float(ev.get("radius", 4.5))
			var col2: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
			_shock_ring(global_position, nr, Color(col2.r, col2.g, col2.b, 0.35))
			_make_marker(_ground(global_position), nr, col2, float(ev.get("delay", 0.9)))
			if bool(ev.get("pillars", false)):
				for i in int(ev.get("pillar_count", 6)):
					var ang4 := TAU * float(i) / float(ev.get("pillar_count", 6)) + 0.3
					_shock_ring(global_position + Vector3(cos(ang4), 0.0, sin(ang4)) * nr * 0.68, 1.3, Color(col2.r, col2.g, col2.b, 0.4))
		"nova":
			var radius2 := float(ev.get("radius", 4.5))
			var col3: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
			_shock_ring(global_position, radius2, Color(col3.r, col3.g, col3.b, 0.9))
			_spawn_dust_burst(radius2 * 0.7)
			VFXKit.explosion(_world(), global_position + Vector3(0.0, 0.2, 0.0), _pal.get("c", Color.WHITE), radius2 * 0.7, {"dust_color": Color(0.5, 0.44, 0.38)})
			_aoe_hit(global_position, radius2, float(ev.get("mult", 1.0)))
			if bool(ev.get("pillars", false)):
				var pc := int(ev.get("pillar_count", 6))
				for i in pc:
					var ang5 := TAU * float(i) / float(pc) + 0.3
					var spot := global_position + Vector3(cos(ang5), 0.0, sin(ang5)) * radius2 * 0.68
					_nova_pillar(spot, col3)
					if _player != null and is_instance_valid(_player):
						var offp := _player.global_position - spot
						offp.y = 0.0
						if offp.length() <= 1.55:
							_strike_player(_eff_damage() * float(ev.get("mult", 1.0)) * 0.55)
		"quake_mark":
			var colq: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
			_shock_ring(global_position, float(ev.get("radius", 5.0)), Color(colq.r, colq.g, colq.b, 0.3))
		"quake":
			var rr2 := float(ev.get("radius", 5.0))
			var inner := float(ev.get("inner", 0.0))
			var col4: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
			_shock_ring(global_position, rr2, Color(col4.r, col4.g, col4.b, 0.85))
			_spawn_dust_burst(rr2 * 0.5)
			if boss:
				_world_sfx("boss_slam")
			VFXKit.sparks(_world(), global_position + Vector3(0.0, 0.25, 0.0), col4, {"amount": 14, "scale": 0.8, "speed": 7.5, "lifetime": 0.45, "spread": 88.0, "shape": "ring", "ring_radius": maxf(rr2 - 0.6, 0.4), "ring_inner": inner, "gravity": Vector3(0.0, -4.0, 0.0)})
			if _player != null and is_instance_valid(_player):
				var dq := _flat_dist_to(_player.global_position)
				if dq <= rr2 + 0.45 and (inner <= 0.05 or dq > inner * 0.72 + 0.2):
					_strike_player(_eff_damage() * float(ev.get("mult", 1.0)))
		"summon":
			if not summoned and not mirror_decoy:
				_summon_adds(int(ev.get("count", 2)), String(ev.get("variant", "")))
		"mirrors":
			if not summoned and not mirror_decoy:
				_spawn_mirrors(int(ev.get("count", 2)))
		"heal":
			var amount := max_health * float(ev.get("heal", 0.12))
			health = minf(max_health, health + amount)
			_update_health_bar()
			_spawn_number(amount, global_position + Vector3(0.0, _height + 0.2, 0.0))
			_shock_ring(global_position, 2.2, Color(0.6, 0.95, 0.5, 0.7))
			VFXKit.motes(_world(), global_position + Vector3(0.0, _height * 0.5, 0.0), Color(0.62, 0.95, 0.5), {"amount": 14, "scale": 0.9, "lifetime": 1.0, "radius": 1.0, "speed_max": 1.4, "gravity": Vector3(0.0, 1.2, 0.0)})

# ---------------------------------------------------------------------------
# Hit helpers and spell FX
# ---------------------------------------------------------------------------

func _flat_dist_to_player_pos(pos: Vector3) -> float:
	if _player == null or not is_instance_valid(_player):
		return 999.0
	var off := _player.global_position - pos
	off.y = 0.0
	return off.length()

func _flat_dist_to_player_global() -> float:
	if _player == null or not is_instance_valid(_player):
		return 999.0
	return _flat_dist_to(_player.global_position)

func _can_hit() -> bool:
	return not _dead and not _burrowed and _distract_time <= 0.0 and _player != null and is_instance_valid(_player)

func _cone_hit(range_val: float, half_angle_deg: float, mult: float) -> bool:
	if not _can_hit():
		return false
	var off := _player.global_position - global_position
	off.y = 0.0
	var dist := off.length()
	if dist > range_val + 0.45:
		return false
	if dist > 0.4:
		var ang := rad_to_deg(acos(clampf(_fwd().dot(off / dist), -1.0, 1.0)))
		if ang > half_angle_deg + 7.0:
			return false
	_strike_player(_eff_damage() * mult)
	return true

func _aoe_hit(center: Vector3, radius: float, mult: float) -> bool:
	if not _can_hit():
		return false
	var off := _player.global_position - center
	off.y = 0.0
	if off.length() > radius + 0.5:
		return false
	_strike_player(_eff_damage() * mult)
	return true

func _line_hit(length: float, width: float, mult: float) -> void:
	var origin := global_position
	var dir := _fwd()
	var col: Color = _pal.get("c", Color.WHITE)
	# streak of shards along the lunge lane
	var parent := _world()
	if parent != null:
		for i in 5:
			VFXKit.flash(parent, origin + dir * (length * float(i) / 5.0) + Vector3(0.0, _height * 0.55, 0.0), col, 0.8, 0.14)
		VFXKit.sparks(parent, origin + dir * length * 0.6 + Vector3(0.0, _height * 0.55, 0.0), col, {"amount": 12, "scale": 0.65, "speed": 7.0, "lifetime": 0.32, "spread": 18.0, "direction": dir, "gravity": Vector3.ZERO})
	if not _can_hit():
		return
	var rel := _player.global_position - origin
	rel.y = 0.0
	var along := rel.dot(dir)
	if along < -0.4 or along > length:
		return
	if (rel - dir * along).length() <= width * 0.5 + 0.45:
		_strike_player(_eff_damage() * mult)

func _point_in_beam(origin: Vector3, dir: Vector3, length: float, half_w: float) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var rel := _player.global_position - origin
	rel.y = 0.0
	var along := rel.dot(dir)
	if along < -0.3 or along > length:
		return false
	return (rel - dir * along).length() <= half_w

func _do_blink(reach: float) -> void:
	_burst_at(global_position + Vector3(0.0, _height * 0.4, 0.0), _pal.get("g", Color.WHITE), 1.1)
	if _player != null and is_instance_valid(_player):
		var away := global_position - _player.global_position
		away.y = 0.0
		if away.length() < 0.1:
			away = -_fwd()
		away = away.normalized()
		var side := Vector3(-away.z, 0.0, away.x) * (0.65 if randf() > 0.5 else -0.65)
		var spot := _ground(_player.global_position) + away * (reach * 0.85) + side
		global_position = _ground(Vector3(spot.x, 0.0, spot.z)) + Vector3(0.0, _hover, 0.0)
		rotation.y = atan2(away.x, away.z)
	_burst_at(global_position + Vector3(0.0, _height * 0.4, 0.0), _pal.get("c", Color.WHITE), 1.3)
	_move_started = true

func _burst_at(pos: Vector3, color: Color, size: float) -> void:
	var parent := _world()
	if parent == null:
		return
	VFXKit.flash(parent, pos, color, size * 1.3, 0.18)
	VFXKit.ring_burst(parent, pos, color, size * 0.9, 0.35, {"amount": 12})
	VFXKit.sparks(parent, pos, color, {"amount": 8, "scale": 0.6, "speed": 4.0, "lifetime": 0.3, "spread": 85.0, "gravity": Vector3(0.0, -4.0, 0.0)})

func _fx_mat(color: Color, energy := 2.6, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _build_shot_visual(shape: String, color: Color, size: float) -> Node3D:
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	var glow_col := color.lerp(Color.WHITE, 0.28)
	var mat := _fx_mat(glow_col, 3.0)
	var s := RpgForms.Sculpt.new()
	var face_rot := Vector3.ZERO
	match shape:
		"shard":
			s.gem(Vector3.ZERO, 0.14, 0.46, 0.14, Color.WHITE, 5, Color.WHITE, 0.16)
			s.gem(Vector3(0.0, 0.24, 0.0), 0.07, 0.17, 0.07, Color.WHITE, 4, Color.WHITE, 0.05)
			s.gem(Vector3(0.0, -0.24, 0.0), 0.07, 0.17, 0.07, Color.WHITE, 4, Color.WHITE, 0.05)
			face_rot = Vector3(-PI * 0.5, 0.0, 0.0)
		"feather":
			s.leaf(Vector3.ZERO, 0.72, 0.22, Color.WHITE, Vector3.ZERO, 0.04)
			s.gem(Vector3(0.0, -0.3, 0.0), 0.03, 0.2, 0.03, Color.WHITE, 4)
			face_rot = Vector3(-PI * 0.5, 0.0, 0.0)
		"leaf":
			s.leaf(Vector3.ZERO, 0.52, 0.32, Color.WHITE, Vector3.ZERO, 0.05)
			face_rot = Vector3(-PI * 0.5, 0.0, 0.0)
		"star":
			s.star(Vector3.ZERO, 5, 0.32, 0.13, 0.16, Color.WHITE, null, 0.65)
			face_rot = Vector3(PI * 0.5, 0.0, 0.0)
		"pearl":
			s.gem(Vector3.ZERO, 0.2, 0.2, 0.2, Color.WHITE, 10)
			s.gem(Vector3(0.0, 0.0, 0.0), 0.3, 0.05, 0.3, Color.WHITE, 8)
		"crescent":
			var pts: Array = []
			var rad: Array = []
			for i in 11:
				var t := lerpf(-1.0, 1.0, float(i) / 10.0)
				pts.append(Vector3(0.0, t * 0.46, -0.3 * (1.0 - t * t) + 0.08))
				rad.append(0.085 * (0.3 + 0.7 * (1.0 - t * t)))
			s.tube(pts, rad, 5, Color.WHITE, true, true, Color.WHITE)
		"orb":
			s.gem(Vector3.ZERO, 0.21, 0.21, 0.21, Color.WHITE, 9)
			s.gem(Vector3.ZERO, 0.32, 0.055, 0.32, Color.WHITE, 8)
		_:
			s.gem(Vector3.ZERO, 0.2, 0.2, 0.2, Color.WHITE, 8)
			s.gem(Vector3.ZERO, 0.29, 0.045, 0.29, Color.WHITE, 8)
	mesh.mesh = s.commit()
	mesh.material_override = mat
	mesh.rotation = face_rot
	mesh.scale = Vector3.ONE * size
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	return root

func _spawn_shot(from: Vector3, dir: Vector3, speed: float, mult: float, shape: String, size: float, opts: Dictionary = {}) -> void:
	var parent := _world()
	if parent == null:
		return
	var node := _build_shot_visual(shape, _pal.get("c", Color.WHITE), size)
	parent.add_child(node)
	node.global_position = from
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() > 0.01:
		node.rotation.y = atan2(-flat.x, -flat.z)
	_shots.append({
		"node": node, "vel": dir.normalized() * speed, "mult": mult, "t": 0.0,
		"ttl": float(opts.get("ttl", 4.0)), "radius": float(opts.get("radius", 0.55)),
		"pierce": bool(opts.get("pierce", false)), "spin": float(opts.get("spin", 0.0)),
		"gravity": float(opts.get("gravity", 0.0)), "hop": float(opts.get("hop", 0.0)),
	})

func _ring_shots(ev: Dictionary) -> void:
	var n := maxi(1, int(ev.get("count", 8)))
	var dist := float(ev.get("dist", 7.5))
	var shape := String(ev.get("shape", "glow"))
	var size := float(ev.get("size", 1.0))
	var mult := float(ev.get("mult", 0.8))
	var spiral := float(ev.get("spiral", 0.0))
	var speed := maxf(dist, 2.5) / 1.15
	var center := global_position + Vector3(0.0, _height * 0.55, 0.0)
	if ev.has("center_off"):
		center += ev["center_off"] as Vector3
	var base := spiral * 2.1 + _time * (1.3 if spiral > 0.0 else 0.0)
	var col: Color = _pal.get("c", Color.WHITE)
	for i in n:
		var ang := TAU * float(i) / float(n) + base
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_spawn_shot(center, dir, speed, mult, shape, size, {"radius": 0.62, "ttl": (dist + 0.9) / speed, "spin": 5.0})
	VFXKit.flash(_world(), center, col, 1.5 * size, 0.2)

func _lobs_event(ev: Dictionary) -> void:
	var n := maxi(1, int(ev.get("count", 3)))
	var radius := float(ev.get("radius", 2.0))
	var delay := float(ev.get("delay", 1.0))
	var spread := float(ev.get("spread", 3.0))
	var impact := String(ev.get("impact", "bomb"))
	var mult := float(ev.get("mult", 1.0))
	var pull := bool(ev.get("pull", false))
	var center := _ground(_player.global_position) if _player != null and is_instance_valid(_player) else _ground(global_position + _fwd() * 5.0)
	for i in n:
		var pos := center
		if i > 0:
			var ang := randf() * TAU
			var rr := sqrt(randf()) * spread
			pos = _ground(center + Vector3(cos(ang), 0.0, sin(ang)) * rr)
		var d := delay + float(i) * (0.09 if n <= 4 else 0.055)
		_spawn_lob(pos, radius, d, mult, impact, pull)

func _spawn_lob(target: Vector3, radius: float, dur: float, mult: float, impact: String, pull: bool) -> void:
	var color: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
	var spawn_delay := maxf(dur - 0.55, 0.08)
	_spawn_zone({"pos": target, "radius": radius, "delay": dur, "spawn_at": spawn_delay, "mult": mult, "impact": impact, "pull": pull, "marker_from_start": false})
	# The thrown / falling projectile is a small visual node tracked in _lobs.
	var parent := _world()
	if parent == null:
		return
	var shape := "glow"
	if impact == "meteor":
		shape = "orb"
	elif impact == "ice":
		shape = "shard"
	elif impact == "rift":
		shape = "crescent"
	elif impact == "lightning":
		shape = "star"
	var node := _build_shot_visual(shape, _pal.get("c", Color.WHITE), 1.6 if impact == "meteor" else 1.1)
	parent.add_child(node)
	var start := target + Vector3(randf_range(-1.2, 1.2), 9.0, randf_range(-1.2, 1.2))
	var arc := 0.8
	if impact == "bomb":
		start = global_position + Vector3(0.0, _height * 0.75, 0.0) + _fwd() * 0.7
		arc = 2.8
	_lobs.append({"node": node, "start": start, "target": target + Vector3(0.0, 0.35, 0.0), "t": 0.0, "dur": dur, "arc": arc, "delay": spawn_delay})

func _make_marker(pos: Vector3, radius: float, color: Color, dur: float, mine := false) -> Node3D:
	var parent := _world()
	if parent == null:
		return null
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos + Vector3(0.0, 0.09, 0.0)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.03
	cm.radial_segments = 30
	cm.rings = 1
	disc.mesh = cm
	disc.material_override = _fx_mat(color, 1.2, 0.2)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.93
	tm.outer_radius = radius
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = _fx_mat(color, 2.4, 0.85)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(1.0, 0.5, 1.0)
	root.add_child(ring)
	if mine:
		var core := MeshInstance3D.new()
		var sg := SphereMesh.new()
		sg.radius = minf(radius * 0.32, 0.42)
		sg.height = sg.radius * 1.8
		core.mesh = sg
		core.material_override = _fx_mat(color, 3.0, 0.95)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.position.y = sg.radius
		root.add_child(core)
		root.set_meta("core", core)
	root.scale = Vector3(0.3, 1.0, 0.3)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, maxf(dur, 0.08)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return root

func _spawn_zone(z: Dictionary) -> void:
	var base := {"age": 0.0, "mult": 1.0, "impact": "burst", "pull": false, "mine": false, "cloud": false, "arm": 0.0, "spawn_at": 0.0, "marker_from_start": true}
	for k in base:
		if not z.has(k):
			z[k] = base[k]
	var color: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
	z["color"] = color
	z["pos"] = _ground(z["pos"] as Vector3)
	z["tick"] = 0.0
	z["spawned"] = bool(z["marker_from_start"])
	if bool(z["marker_from_start"]):
		z["node"] = _make_marker(z["pos"] as Vector3, float(z["radius"]), color, maxf(float(z["delay"]) - float(z["age"]), 0.08), bool(z["mine"]))
	else:
		z["node"] = null
	_zones.append(z)

func _spawn_cloud(pos: Vector3, radius: float, duration: float, interval: float, mult: float) -> void:
	var color: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
	var parent := _world()
	var node: Node3D = null
	if parent != null:
		node = VFXKit.ambient_emitter(parent, pos + Vector3(0.0, 0.5, 0.0), color, {
			"amount": 18, "lifetime": 1.7, "shape": "sphere", "radius": radius * 0.72, "scale": 0.55,
			"speed_min": 0.1, "speed_max": 0.6, "gravity": Vector3(0.0, 0.25, 0.0), "turbulence": 0.9, "additive": true,
		})
		_make_marker(pos, radius, color, 0.3).set_meta("cloud_disc", true)
	_zones.append({"pos": _ground(pos), "radius": radius, "delay": duration, "age": 0.0, "age_off": 0.0, "mult": mult, "impact": "none", "cloud": true, "interval": interval, "tick": 0.0, "color": color, "node": node, "pull": false, "mine": false, "arm": 0.0, "spawn_at": 0.0, "spawned": true, "marker_from_start": true})

func _start_beam(ev: Dictionary) -> void:
	var color: Color = _pal.get("c", Color.WHITE)
	var parent := _world()
	if parent == null:
		return
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 1.0, 1.0)
	box.material = _fx_mat(color, 3.4, 0.4)
	node.mesh = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	_beams.append({
		"node": node, "origin": Vector3(global_position.x, _home_y, global_position.z), "yaw": rotation.y,
		"length": float(ev.get("length", 12.0)), "width": float(ev.get("width", 1.4)),
		"telegraph": float(ev.get("telegraph", 0.55)), "fire": float(ev.get("fire", 0.3)),
		"sweep": float(ev.get("sweep", 0.0)), "age": 0.0, "mult": float(ev.get("mult", 1.0)),
		"heal": float(ev.get("heal", 0.0)), "color": color, "hit_cd": 0.0,
	})

func _start_vortex(ev: Dictionary) -> void:
	var dist := float(ev.get("dist", 6.0))
	var radius := float(ev.get("radius", 3.5))
	var dir := _to_player_dir()
	var center := _ground(global_position + dir * dist)
	if _player != null and is_instance_valid(_player):
		var pp := _ground(_player.global_position)
		var d := _flat_dist_to(pp)
		if d < dist * 1.7:
			center = _ground(global_position.lerp(pp, clampf(dist / maxf(d, 0.1), 0.45, 1.0)))
	var color: Color = _pal.get("g", Color(1.0, 0.7, 0.3))
	var parent := _world()
	var node: Node3D = null
	if parent != null:
		node = Node3D.new()
		parent.add_child(node)
		node.global_position = center
		VFXKit.ambient_emitter(node, Vector3(0.0, 1.3, 0.0), color, {
			"amount": 30, "lifetime": 0.9, "shape": "ring", "ring_radius": radius * 0.55, "ring_inner": 0.25,
			"ring_height": 2.0, "radial": -3.0, "tangential": 4.5, "speed_min": 0.5, "speed_max": 1.6,
			"gravity": Vector3(0.0, 0.25, 0.0), "turbulence": 0.4, "scale": 0.26, "alpha": 0.85,
		})
		_shock_ring(center, radius, Color(color.r, color.g, color.b, 0.5))
		_shock_ring(center, radius * 0.55, Color(color.r, color.g, color.b, 0.6))
	_vortexes.append({"center": center, "radius": radius, "strength": float(ev.get("strength", 8.0)), "time": float(ev.get("pull_time", 1.0)), "age": 0.0, "color": color, "node": node})

func _chain_lightning(ev: Dictionary) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var color: Color = _pal.get("c", Color.WHITE)
	var from := global_position + Vector3(0.0, _height * 0.65, 0.0)
	var target := _player.global_position + Vector3(0.0, 0.95, 0.0)
	_bolt_fx(from, target, color, 0.34, 2.0)
	if not _dead and _distract_time <= 0.0 and _flat_dist_to_player_global() <= _attack_range_val + 3.5:
		_strike_player(_eff_damage() * float(ev.get("mult", 1.0)))
		VFXKit.impact(_world(), target, color, 0.95)
	var prev := target
	for i in maxi(0, int(ev.get("jumps", 3)) - 1):
		var dirp := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 0.5), randf_range(-1.0, 1.0))
		if dirp.length() < 0.1:
			dirp = Vector3.RIGHT
		var p := target + dirp.normalized() * float(ev.get("radius", 1.7)) * randf_range(0.8, 1.5)
		_bolt_fx(prev, p, color, 0.2, 1.1)
		VFXKit.sparks(_world(), p, color, {"amount": 6, "scale": 0.6, "speed": 3.5, "lifetime": 0.3, "spread": 80.0})
		prev = p

func _bolt_fx(a: Vector3, b: Vector3, color: Color, width: float, energy: float) -> void:
	var parent := _world()
	if parent == null:
		return
	var dist := a.distance_to(b)
	if dist < 0.1:
		return
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.08, dist)
	box.material = _fx_mat(Color(color.r, color.g, color.b, 0.95), 3.6 * maxf(0.6, energy))
	node.mesh = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.global_position = (a + b) * 0.5
	var d := (b - a).normalized()
	node.look_at(b, Vector3.UP if absf(d.y) < 0.95 else Vector3.FORWARD)
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector3(0.05, 0.05, 1.0), 0.28)
	tw.chain().tween_callback(node.queue_free)
	VFXKit.flash(parent, a, color, 0.8, 0.14)
	VFXKit.flash(parent, b, color, 1.1, 0.18)

func _spawn_cone_fx(rng: float, half: float, size: float, count: int, speed: float, ttl: float) -> void:
	var base := _to_player_dir()
	var from := global_position + Vector3(0.0, _height * 0.58, 0.0) + base * 0.6
	var half_rad := deg_to_rad(half) * 0.85
	for i in count:
		var a := lerpf(-half_rad, half_rad, float(i) / float(maxi(count - 1, 1))) + randf_range(-0.08, 0.08)
		var dir := base.rotated(Vector3.UP, a)
		_spawn_shot(from + dir * randf_range(0.0, 0.3), dir, speed * randf_range(0.85, 1.1), 0.0, "crescent" if i % 2 == 0 else "glow", size, {"ttl": ttl * randf_range(0.8, 1.1), "radius": 0.6, "pierce": true})

func _spawn_reinforcement(variant_id: String, pos: Vector3, is_summon: bool, is_mirror := false) -> Node3D:
	# Summons and mirror decoys never spawn their own reinforcements: this keeps
	# summon chains bounded no matter what attack kit a creature carries.
	if is_summon and (summoned or mirror_decoy):
		return null
	var world := _world()
	if world == null:
		return null
	var scene: PackedScene = load(CREATURE_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as CharacterBody3D
	if node == null:
		return null
	node.set("variant", variant_id)
	node.set("auto_stats", true)
	node.set("summoned", is_summon)
	node.set("mirror_decoy", is_mirror)
	node.set("boss", false)
	node.set("dormant", false)
	node.set("boss_respawns", false)
	node.set("respawn_delay", 0.0)
	world.add_child(node)
	node.global_position = pos
	node.rotation.y = rotation.y
	node.set("_chasing", true)
	node.set("_aggro_range_boost", true)
	node.set_meta("summon_owner", self)
	return node

func _world_sfx(cue: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("play_world_sfx"):
		hud.call("play_world_sfx", cue)

func _summon_adds(count: int, variant_id: String) -> void:
	if summoned or mirror_decoy:
		return
	if variant_id == "" or not Bestiary.is_bestiary(variant_id):
		return
	var alive := 0
	for a in _adds:
		if is_instance_valid(a) and not a.is_queued_for_deletion() and not bool(a.call("is_defeated")):
			alive += 1
	_adds = _adds.filter(func(a): return is_instance_valid(a) and not a.is_queued_for_deletion())
	count = mini(count, maxi(0, 5 - alive))
	if count <= 0:
		return
	if variant_id == variant:
		count = mini(count, 1)
	var spawned := 0
	for i in count:
		var ang := TAU * float(i) / float(maxi(count, 1)) + randf() * 0.6 + 0.4
		var pos := _ground(global_position + Vector3(cos(ang), 0.0, sin(ang)) * 2.3)
		var add := _spawn_reinforcement(variant_id, pos, true)
		if add != null:
			spawned += 1
			_adds.append(add)
			_burst_at(pos + Vector3(0.0, 0.8, 0.0), _pal.get("c", Color.WHITE), 1.5)
			_shock_ring(pos, 1.3, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.7))
	if spawned > 0:
		_world_sfx("summon")

func _spawn_mirrors(count: int) -> void:
	if summoned or mirror_decoy:
		return
	var alive := 0
	for a in _adds:
		if is_instance_valid(a) and not a.is_queued_for_deletion() and not bool(a.call("is_defeated")):
			alive += 1
	_adds = _adds.filter(func(a): return is_instance_valid(a) and not a.is_queued_for_deletion())
	count = mini(count, maxi(0, 5 - alive))
	if count <= 0:
		return
	var spawned := 0
	for i in count:
		var ang := TAU * float(i) / float(maxi(count, 1)) + randf_range(0.5, 1.3)
		var pos := _ground(global_position + Vector3(cos(ang), 0.0, sin(ang)) * 2.1)
		var clone := _spawn_reinforcement(variant, pos, true, true)
		if clone != null:
			spawned += 1
			_adds.append(clone)
			_burst_at(pos + Vector3(0.0, 0.8, 0.0), _pal.get("c", Color.WHITE), 1.6)
			_shock_ring(pos, 1.5, Color(_pal.g.r, _pal.g.g, _pal.g.b, 0.7))
	if spawned > 0:
		_world_sfx("summon")

func _fire_zone(z: Dictionary) -> void:
	var pos: Vector3 = z["pos"]
	var radius := float(z["radius"])
	var impact := String(z.get("impact", "burst"))
	var color: Color = z.get("color", Color(1.0, 0.7, 0.3))
	var parent := _world()
	if parent == null:
		return
	var center := pos + Vector3(0.0, 0.25, 0.0)
	match impact:
		"slam":
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.85))
			_spawn_dust_burst(radius)
			VFXKit.explosion(parent, center, color, radius * 0.55, {"dust_color": Color(0.5, 0.44, 0.36)})
		"roots":
			_nova_pillar(pos, color.darkened(0.2))
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.7))
			VFXKit.explosion(parent, center, color, radius * 0.42, {"dust_color": Color(0.42, 0.36, 0.26)})
		"geyser":
			_nova_pillar(pos, color)
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.8))
			VFXKit.embers(parent, center, color, {"amount": 12, "lifetime": 0.9, "radius": 0.3, "scale": 0.9, "speed_min": 1.0, "speed_max": 3.5, "gravity": Vector3(0.0, 1.6, 0.0)})
		"ice":
			_nova_pillar(pos, color)
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.7))
			VFXKit.sparks(parent, center, color, {"amount": 10, "scale": 0.7, "speed": 4.6, "lifetime": 0.45, "spread": 70.0, "gravity": Vector3(0.0, -6.0, 0.0)})
		"meteor", "bomb":
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.85))
			VFXKit.explosion(parent, center, color, radius * 0.62, {"dust_color": Color(0.42, 0.36, 0.32)})
		"lightning":
			_bolt_fx(Vector3(pos.x + randf_range(-1.5, 1.5), pos.y + 9.0, pos.z + randf_range(-1.5, 1.5)), center, color, 0.3, 2.0)
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.85))
			VFXKit.sparks(parent, center, color, {"amount": 14, "scale": 0.8, "speed": 6.0, "lifetime": 0.4, "spread": 86.0, "gravity": Vector3(0.0, -8.0, 0.0)})
			VFXKit.light_burst(parent, center, color, 3.2, radius * 2.2, 0.25)
		"rift":
			_nova_pillar(pos, color.darkened(0.15))
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.85))
			VFXKit.explosion(parent, center, color, radius * 0.55, {"dust_color": Color(0.24, 0.16, 0.32)})
		"mine":
			VFXKit.explosion(parent, center, color, radius * 0.62, {"dust_color": Color(0.4, 0.34, 0.3)})
		"none":
			VFXKit.sparks(parent, center, color, {"amount": 6, "scale": 0.6, "speed": 2.5, "lifetime": 0.6, "spread": 88.0, "gravity": Vector3(0.0, 0.4, 0.0)})
		_:
			_shock_ring(pos, radius, Color(color.r, color.g, color.b, 0.85))
			VFXKit.explosion(parent, center, color, radius * 0.55)
	if impact == "none":
		return
	if boss:
		_world_sfx("boss_slam")
	if not _dead and _distract_time <= 0.0 and _player != null and is_instance_valid(_player):
		if _flat_dist_to_player_pos(pos) <= radius + 0.5:
			_strike_player(_eff_damage() * float(z.get("mult", 1.0)))

func _free_fx_node(node: Variant) -> void:
	if node is Node and is_instance_valid(node):
		(node as Node).queue_free()

# ---------------------------------------------------------------------------
# Effect ticking
# ---------------------------------------------------------------------------

func _tick_effects(delta: float) -> void:
	_tick_shots(delta)
	_tick_lobs(delta)
	_tick_zones(delta)
	_tick_beams(delta)
	_tick_vortexes(delta)

func _tick_shots(delta: float) -> void:
	var i := _shots.size() - 1
	while i >= 0:
		var s: Dictionary = _shots[i]
		s["t"] = float(s["t"]) + delta
		var node: Node3D = s.get("node") as Node3D
		if not is_instance_valid(node) or float(s["t"]) >= float(s["ttl"]):
			_free_fx_node(node)
			_shots.remove_at(i)
			i -= 1
			continue
		var vel: Vector3 = s["vel"]
		node.global_position += vel * delta
		if float(s.get("gravity", 0.0)) != 0.0:
			vel.y -= float(s["gravity"]) * delta
			s["vel"] = vel
		if float(s.get("spin", 0.0)) != 0.0:
			node.rotate_object_local(Vector3.BACK, float(s["spin"]) * delta)
		if float(s.get("mult", 0.0)) > 0.0 and _can_hit():
			var off := _player.global_position + Vector3(0.0, 0.9, 0.0) - node.global_position
			var rad := float(s.get("radius", 0.55))
			if Vector2(off.x, off.z).length() <= rad + 0.35 and absf(off.y) <= 1.35:
				_strike_player(_eff_damage() * float(s["mult"]))
				VFXKit.impact(_world(), node.global_position, _pal.get("g", Color.WHITE), 0.7, {"dust": true})
				if not bool(s.get("pierce", false)):
					_free_fx_node(node)
					_shots.remove_at(i)
					i -= 1
					continue
		i -= 1

func _tick_lobs(delta: float) -> void:
	var j := _lobs.size() - 1
	while j >= 0:
		var l: Dictionary = _lobs[j]
		l["t"] = float(l["t"]) + delta
		var dur := float(l["dur"])
		var t := float(l["t"])
		var delay := float(l["delay"])
		var node: Node3D = l.get("node") as Node3D
		if t < delay:
			# hovering / hidden until the projectile is released
			if is_instance_valid(node):
				node.visible = false
			j -= 1
			continue
		if not is_instance_valid(node):
			_lobs.remove_at(j)
			j -= 1
			continue
		node.visible = true
		var u := clampf((t - delay) / maxf(dur - delay, 0.05), 0.0, 1.0)
		var start: Vector3 = l["start"]
		var target: Vector3 = l["target"]
		var pos := start.lerp(target, u)
		pos.y += sin(u * PI) * float(l.get("arc", 0.8))
		node.global_position = pos
		node.rotate_object_local(Vector3.BACK, delta * 6.0)
		if float(l.get("trail", 0.0)) <= 0.0 and u > 0.15:
			l["trail"] = 0.06
			VFXKit.sparks(_world(), pos, _pal.get("g", Color.WHITE), {"amount": 3, "scale": 0.45, "speed": 1.2, "lifetime": 0.28, "spread": 30.0, "gravity": Vector3(0.0, 0.5, 0.0), "direction": Vector3.UP})
		l["trail"] = float(l.get("trail", 0.0)) - delta
		if u >= 1.0:
			_free_fx_node(node)
			_lobs.remove_at(j)
			j -= 1
			continue
		j -= 1

func _tick_zones(delta: float) -> void:
	var zi := _zones.size() - 1
	while zi >= 0:
		var z: Dictionary = _zones[zi]
		z["age"] = float(z["age"]) + delta
		var age := float(z["age"])
		var delay := float(z["delay"])
		var node: Node3D = z.get("node") as Node3D
		var pos: Vector3 = z["pos"]
		var radius := float(z["radius"])
		if not bool(z.get("spawned", true)) and age >= float(z.get("spawn_at", 0.0)):
			z["spawned"] = true
			z["node"] = _make_marker(pos, radius, z.get("color", Color(1.0, 0.7, 0.3)) as Color, maxf(delay - age, 0.08), false)
			node = z["node"] as Node3D
		if bool(z.get("mine", false)) and is_instance_valid(node) and age >= float(z["arm"]):
			var core := node.get_meta("core", null) as Node3D
			if core != null:
				core.scale = Vector3.ONE * (1.0 + 0.25 * sin(age * 12.0))
		if bool(z.get("pull", false)) and delay - age < 0.7 and delay - age > 0.0 and _can_hit():
			var toward := pos - _player.global_position
			toward.y = 0.0
			var td := toward.length()
			if td > 0.3 and td < radius * 2.4:
				var pv: Variant = _player.get("velocity")
				if pv is Vector3:
					_player.set("velocity", (pv as Vector3) + toward / td * 11.0 * delta)
		if bool(z.get("cloud", false)):
			var iv := maxf(float(z.get("interval", 0.7)), 0.2)
			z["tick"] = float(z.get("tick", 0.0)) + delta
			if float(z["tick"]) >= iv:
				z["tick"] = float(z["tick"]) - iv
				if _can_hit() and _flat_dist_to_player_pos(pos) <= radius + 0.35:
					_strike_player(_eff_damage() * float(z.get("mult", 1.0)) * 0.42)
		var detonate := false
		if bool(z.get("mine", false)):
			if age >= float(z["arm"]) and _can_hit() and _flat_dist_to_player_pos(pos) <= radius + 0.25:
				detonate = true
			elif age >= delay:
				detonate = true
		elif age >= delay:
			detonate = true
		if detonate:
			_fire_zone(z)
			_free_fx_node(z.get("node"))
			_zones.remove_at(zi)
		zi -= 1

func _tick_beams(delta: float) -> void:
	var bi := _beams.size() - 1
	while bi >= 0:
		var b: Dictionary = _beams[bi]
		var node: MeshInstance3D = b.get("node") as MeshInstance3D
		if not is_instance_valid(node):
			_beams.remove_at(bi)
			bi -= 1
			continue
		b["age"] = float(b["age"]) + delta
		var age := float(b["age"])
		var tele := float(b["telegraph"])
		var fire_t := float(b["fire"])
		var origin: Vector3 = b["origin"]
		var length := float(b["length"])
		var width := float(b["width"])
		var sweep := deg_to_rad(float(b["sweep"]))
		var u := clampf((age - tele) / maxf(fire_t, 0.05), 0.0, 1.0)
		var yaw := float(b["yaw"]) + (sweep * (u - 0.5) if sweep != 0.0 else 0.0)
		var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var firing := age >= tele and age <= tele + fire_t
		var fading := age > tele + fire_t
		var w := 0.1
		var thick := 0.12
		var alpha := 0.35
		if firing:
			w = width
			thick = 1.0
			alpha = 0.92
		elif fading:
			var fade := clampf(1.0 - (age - tele - fire_t) / 0.22, 0.0, 1.0)
			w = width * 0.45
			thick = 0.6
			alpha = 0.92 * fade
		node.position = origin + dir * length * 0.5 + Vector3(0.0, 0.85, 0.0)
		node.rotation.y = yaw
		node.scale = Vector3(w, thick, length)
		if age > tele + fire_t + 0.22:
			_free_fx_node(node)
			_beams.remove_at(bi)
			bi -= 1
			continue
		if age >= tele and age <= tele + fire_t + 0.05:
			var col: Color = b["color"]
			var mat := (node.mesh as BoxMesh).material as StandardMaterial3D
			if mat != null:
				mat.albedo_color = Color(col.r, col.g, col.b, alpha)
		if firing and _can_hit():
			b["hit_cd"] = float(b["hit_cd"]) - delta
			if float(b["hit_cd"]) <= 0.0 and _point_in_beam(origin, dir, length, width * 0.5 + 0.55):
				var dmg := _eff_damage() * float(b["mult"]) * (0.5 if sweep != 0.0 else 1.0)
				_strike_player(dmg)
				b["hit_cd"] = 0.45 if sweep != 0.0 else 9.0
				VFXKit.impact(_world(), _player.global_position + Vector3(0.0, 0.95, 0.0), b["color"] as Color, 0.85)
				var heal := float(b["heal"])
				if heal > 0.0:
					health = minf(max_health, health + dmg * heal)
					_update_health_bar()
		bi -= 1

func _tick_vortexes(delta: float) -> void:
	var vi := _vortexes.size() - 1
	while vi >= 0:
		var v: Dictionary = _vortexes[vi]
		v["age"] = float(v["age"]) + delta
		var node: Node3D = v.get("node") as Node3D
		if is_instance_valid(node):
			node.rotate_y(delta * 7.0)
		if float(v["age"]) <= float(v["time"]):
			if _can_hit():
				var center: Vector3 = v["center"]
				var off := center - _player.global_position
				off.y = 0.0
				var d := off.length()
				if d > 0.4 and d < float(v["radius"]) * 2.4:
					var pv: Variant = _player.get("velocity")
					if pv is Vector3:
						var strength := float(v["strength"])
						var factor := 3.4 if d < float(v["radius"]) * 1.6 else 1.8
						_player.set("velocity", (pv as Vector3) + off / d * strength * factor * delta)
		if float(v["age"]) >= float(v["time"]) + 0.35:
			_free_fx_node(node)
			_vortexes.remove_at(vi)
		vi -= 1

func _clear_effects() -> void:
	for s in _shots:
		_free_fx_node(s.get("node"))
	_shots.clear()
	for l in _lobs:
		_free_fx_node(l.get("node"))
	_lobs.clear()
	for z in _zones:
		_free_fx_node(z.get("node"))
	_zones.clear()
	for b in _beams:
		_free_fx_node(b.get("node"))
	_beams.clear()
	for v in _vortexes:
		_free_fx_node(v.get("node"))
	_vortexes.clear()

func _clear_adds() -> void:
	for a in _adds:
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			a.queue_free()
	_adds.clear()

# ---------------------------------------------------------------------------
# Procedural animation
# ---------------------------------------------------------------------------

func _ease(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

func _scale_now() -> float:
	return _spec_scale * scale_multiplier * (1.0 + 0.012 * sin(_time * 2.3))

func _animate(delta: float, distance: float) -> void:
	if _visual == null or _rig_root == null:
		return
	var hv := Vector2(velocity.x, velocity.z).length()
	var gait := clampf(hv / maxf(move_speed * _phase_spd, 0.01), 0.0, 1.0)
	if _swing > 0.0:
		_walk_phase += delta * 5.5
		_apply_pose(1.0 - _swing / maxf(_attack_total, 0.001))
	else:
		_walk_phase += delta * (6.0 + 3.5 * gait) * gait
		_pose_idle_walk(gait)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.5)
		for material in _flash_materials:
			SurfaceKit.apply_flash(material, _flash_color, _flash if _flash > 0.01 else 0.0)
	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - delta * 5.2)
		var punch := _recoil * _recoil
		_visual.position += _recoil_local * 0.18 * punch
		_visual.rotation.x -= 0.16 * punch
	var near := distance < 20.0
	if _name_label != null:
		_name_label.visible = (boss or near) and not mirror_decoy
	if _bar_root != null and not boss and not mirror_decoy:
		_bar_root.visible = health < max_health or near

func _reset_rig() -> void:
	for leg in _legs:
		var home: Vector3 = leg.get_meta("home", leg.position)
		leg.position = home
		leg.rotation = Vector3(float(leg.get_meta("rest", 0.0)), 0.0, 0.0)
	for arm in _arm_pivots:
		var home_a: Vector3 = arm.get_meta("home", arm.position)
		arm.position = home_a
		arm.rotation = Vector3(float(arm.get_meta("rest_x", 0.0)), 0.0, float(arm.get_meta("rest_z", 0.0)))
	for wing in _wings:
		var home_w: Vector3 = wing.get_meta("home", wing.position)
		wing.position = home_w
		wing.rotation = Vector3(0.0, 0.0, float(wing.get_meta("side", 1.0)) * (0.12 + float(wing.get_meta("fold", 0.0))))
	if _head != null:
		_head.position = _head_home
		_head.rotation = Vector3.ZERO
	if _tail != null:
		_tail.position = _tail_home
		_tail.rotation = Vector3.ZERO
	_rig_root.position = Vector3(0.0, _hover + _ground_bob, 0.0)
	_rig_root.rotation = Vector3.ZERO
	_rig_root.scale = Vector3.ONE * _scale_now()
	for o in _orb_meshes:
		o.scale = Vector3.ONE

func _pose_idle_walk(gait: float) -> void:
	var airborne := _ai == "flyer" or _ai == "hover"
	if airborne:
		_ground_bob = 0.12 * sin(_time * 2.2) + 0.045 * sin(_walk_phase) * gait
	else:
		_ground_bob = 0.02 * sin(_time * 2.2) * (1.0 - gait) + 0.035 * absf(sin(_walk_phase)) * gait
	_reset_rig()
	var amp := 0.55 * gait
	for leg in _legs:
		var phase := float(leg.get_meta("phase", 0.0))
		var rest := float(leg.get_meta("rest", 0.0))
		if bool(leg.get_meta("tentacle", false)):
			leg.rotation.x = sin(_time * 1.7 + phase) * 0.26 + sin(_walk_phase + phase) * 0.2 * gait
			leg.rotation.z = cos(_time * 1.4 + phase * 1.3) * 0.24
			continue
		leg.rotation.x = rest + sin(_walk_phase + phase) * amp
		leg.rotation.z = sin(_time * 1.1 + phase) * 0.025
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		var ph := float(arm.get_meta("phase", side * 1.4))
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + sin(_walk_phase + ph) * amp * 0.65
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + sin(_time * 1.6 + side) * 0.045 + 0.04 * gait
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		var fold := float(wing.get_meta("fold", -0.18))
		if airborne:
			var flap := sin(_time * 7.5 + (0.0 if side_w > 0.0 else 0.35)) * (0.34 + 0.26 * gait) + 0.14
			wing.rotation.z = side_w * (0.12 + flap)
		else:
			var sway := sin(_time * 1.8 + side_w * 0.5) * 0.05 + gait * 0.09
			wing.rotation.z = side_w * (0.12 + fold + sway)
		wing.rotation.x = sin(_walk_phase + side_w) * 0.05 * gait
	if _head != null:
		_head.rotation.x = sin(_walk_phase * 2.0) * 0.045 * gait + sin(_time * 1.3) * 0.025
		_head.rotation.y = sin(_walk_phase) * 0.06 * gait + sin(_time * 0.6) * 0.16 * (1.0 - gait)
	if _tail != null:
		_tail.rotation.y = sin(_walk_phase * 1.3 + 0.4) * (0.2 + 0.3 * gait) + sin(_time * 1.2) * 0.18 * (1.0 - gait)
		_tail.rotation.x = sin(_time * 1.5) * 0.06
	for i in _orb_meshes.size():
		_orb_meshes[i].scale = Vector3.ONE * (1.0 + 0.14 * sin(_time * 3.1 + float(i) * 1.4))
	_rig_root.position.y = _hover + _ground_bob

func _apply_pose(p: float) -> void:
	if _burrowed:
		_reset_rig()
		_rig_root.scale = Vector3.ONE * _scale_now() * 0.01
		return
	_ground_bob = 0.0
	_reset_rig()
	var q := _attack_params
	var m0 := float(q.get("m0", 0.32))
	var m1 := float(q.get("m1", 0.64))
	match _attack_pose:
		"sweep":
			_pose_sweep(p)
		"claw":
			_pose_claw(p)
		"flurry":
			_pose_flurry(p, maxi(2, int(q.get("hits", 2))))
		"lunge":
			_pose_lunge(p)
		"overhead":
			_pose_overhead(p)
		"spin":
			_pose_spin(p, m0, m1)
		"cast":
			_pose_cast(p, false)
		"cast_wide":
			_pose_cast(p, true)
		"volley":
			_pose_volley(p)
		"summon":
			_pose_summon(p)
		"roar":
			_pose_roar(p)
		"hover":
			_pose_hover(p)
		"burrow":
			_pose_burrow(p, m0, m1)
		"leap":
			_pose_leap(p, m0, m1)
		"blink":
			_pose_blink(p, m0)
		"dash":
			_pose_dash(p)
		"beam":
			_pose_beam(p)
		"wing":
			_pose_wing(p)
		"kneel":
			_pose_kneel(p)
		"crown":
			_pose_crown(p)
		"sting":
			_pose_sting(p)
		_:
			_pose_cast(p, false)

func _pose_sweep(p: float) -> void:
	var wind := _ease(clampf(p / 0.24, 0.0, 1.0))
	var strike := _ease(clampf((p - 0.24) / 0.26, 0.0, 1.0))
	var back := _ease(clampf((p - 0.62) / 0.34, 0.0, 1.0))
	var twist := -0.85 * wind + 1.7 * strike - 0.85 * back
	_rig_root.rotation.y = twist
	_rig_root.rotation.x = 0.1 * wind - 0.22 * strike + 0.12 * back
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 0.7 * wind + 1.7 * strike - 1.0 * back
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * (0.9 * wind - 0.6 * strike)
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + 0.5 * strike - 0.2 * wind)
	if _head != null:
		_head.rotation.y = -twist * 0.5
		_head.rotation.x = -0.1 * strike

func _pose_claw(p: float) -> void:
	var raise := _ease(clampf(p / 0.22, 0.0, 1.0))
	var a := clampf((p - 0.2) / 0.2, 0.0, 1.0)
	var b := clampf((p - 0.55) / 0.2, 0.0, 1.0)
	var slash1 := _ease(a) - _ease(clampf((a - 0.55) / 0.45, 0.0, 1.0))
	var slash2 := _ease(b) - _ease(clampf((b - 0.55) / 0.45, 0.0, 1.0))
	_rig_root.rotation.x = 0.12 * raise + 0.1 * slash1 + 0.12 * slash2
	_rig_root.position.z = -0.15 * slash1 - 0.12 * slash2
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		if side > 0.0:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 1.3 * raise + 2.3 * slash1 + 1.8 * slash2
			arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) - 0.5 * slash1
		else:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 0.8 * raise + 1.9 * slash2 - 0.9 * slash1
	if _head != null:
		_head.rotation.x = 0.15 * (slash1 + slash2)

func _pose_flurry(p: float, hits: int) -> void:
	var s := sin(clampf((p - 0.15) / 0.75, 0.0, 1.0) * PI)
	var osc := sin(p * PI * float(maxi(hits, 2)) * 2.0)
	_rig_root.rotation.x = 0.16 * s
	_rig_root.position.z = -0.22 * s
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		var dir := osc * side
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.9 * s + 0.9 * dir * s
		arm.rotation.y = -0.4 * dir * s
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 0.2 * s
	if _head != null:
		_head.rotation.x = 0.2 * s + 0.08 * osc * s
	if _tail != null:
		_tail.rotation.y = osc * 0.5 * s

func _pose_lunge(p: float) -> void:
	var crouch := _ease(clampf(p / 0.3, 0.0, 1.0))
	var thrust := _ease(clampf((p - 0.3) / 0.14, 0.0, 1.0))
	var hold := _ease(clampf((p - 0.72) / 0.28, 0.0, 1.0))
	var ext := thrust * (1.0 - hold)
	_rig_root.position.z = 0.2 * crouch - 0.6 * ext
	_rig_root.position.y = _hover - 0.1 * crouch + 0.06 * ext
	_rig_root.rotation.x = -0.18 * crouch + 0.42 * ext
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 0.6 * crouch + 2.2 * ext
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) - side * 0.25 * ext
	for leg in _legs:
		leg.rotation.x = float(leg.get_meta("rest", 0.0)) + 0.35 * crouch - 0.55 * ext
	if _head != null:
		_head.rotation.x = 0.2 * crouch - 0.3 * ext

func _pose_overhead(p: float) -> void:
	var raise := _ease(clampf(p / 0.36, 0.0, 1.0))
	var drop := _ease(clampf((p - 0.4) / 0.16, 0.0, 1.0))
	var rec := _ease(clampf((p - 0.78) / 0.22, 0.0, 1.0))
	var up := 2.55 * raise * (1.0 - drop)
	var down := 0.75 * drop * (1.0 - rec)
	_rig_root.position.y = _hover + 0.08 * raise * (1.0 - drop) - 0.16 * drop * (1.0 - rec)
	_rig_root.rotation.x = -0.22 * raise * (1.0 - drop) + 0.4 * drop * (1.0 - rec)
	for arm in _arm_pivots:
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + up + down
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) * (1.0 - 0.4 * raise * (1.0 - drop))
	for leg in _legs:
		leg.rotation.x = float(leg.get_meta("rest", 0.0)) + 0.2 * raise * (1.0 - drop)
	if _head != null:
		_head.rotation.x = -0.3 * raise * (1.0 - drop) + 0.3 * drop * (1.0 - rec)
	if _tail != null:
		_tail.rotation.x = 0.4 * raise * (1.0 - drop)

func _pose_spin(p: float, m0: float, m1: float) -> void:
	var s := _ease(clampf(p / 0.18, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.82) / 0.18, 0.0, 1.0)))
	var t0 := maxf(m0 - 0.06, 0.05)
	var t1 := minf(m1 + 0.06, 0.95)
	_rig_root.rotation.y = clampf((p - t0) / maxf(t1 - t0, 0.05), 0.0, 1.0) * TAU * 1.25
	_rig_root.position.y = _hover + 0.12 * s
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 1.15 * s
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.25 * s
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + 0.6 * s)
	for leg in _legs:
		if not bool(leg.get_meta("tentacle", false)):
			leg.rotation.x = float(leg.get_meta("rest", 0.0)) + 0.25 * s
	_rig_root.scale = Vector3.ONE * _scale_now() * (1.0 + 0.06 * s)

func _pose_cast(p: float, wide: bool) -> void:
	var raise := _ease(clampf(p / 0.42, 0.0, 1.0))
	var release := _ease(clampf((p - 0.55) / 0.25, 0.0, 1.0))
	var hold := _ease(clampf((p - 0.82) / 0.18, 0.0, 1.0))
	var r := raise * (1.0 - 0.3 * hold)
	_rig_root.position.y = _hover + 0.07 * r
	_rig_root.rotation.x = -0.12 * r + 0.16 * release * (1.0 - hold)
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		if wide:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.5 * r
			arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * (1.15 * r - 0.35 * release)
		elif side > 0.0:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 2.0 * r - 1.2 * release
			arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) - side * 0.3 * r
		else:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.7 * r
			arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 0.3 * r
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + (0.45 if wide else 0.2) * r)
	if _head != null:
		_head.rotation.x = -0.18 * r
	for i in _orb_meshes.size():
		_orb_meshes[i].scale = Vector3.ONE * (1.0 + 0.38 * r + 0.08 * sin(_time * 24.0) * r)

func _pose_volley(p: float) -> void:
	var wind := _ease(clampf(p / 0.34, 0.0, 1.0))
	var thr := _ease(clampf((p - 0.36) / 0.2, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.8) / 0.2, 0.0, 1.0)))
	_rig_root.rotation.x = -0.14 * wind + 0.26 * thr
	_rig_root.rotation.y = -0.3 * wind + 0.5 * thr
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		if side > 0.0:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 1.6 * wind + 2.6 * thr
		else:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.8 * wind - 0.5 * thr
	if _head != null:
		_head.rotation.x = -0.1 * wind
	for i in _orb_meshes.size():
		_orb_meshes[i].scale = Vector3.ONE * (1.0 + 0.3 * wind * (1.0 - thr))

func _pose_summon(p: float) -> void:
	var raise := _ease(clampf(p / 0.35, 0.0, 1.0))
	var drop := _ease(clampf((p - 0.5) / 0.22, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.8) / 0.2, 0.0, 1.0)))
	_rig_root.position.y = _hover + 0.16 * raise
	_rig_root.rotation.x = -0.16 * raise + 0.2 * drop
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 2.1 * raise - 1.4 * drop
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 0.85 * raise
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + 0.6 * raise)
	if _head != null:
		_head.rotation.x = -0.35 * raise + 0.2 * drop
	for i in _orb_meshes.size():
		_orb_meshes[i].scale = Vector3.ONE * (1.0 + 0.35 * raise)

func _pose_roar(p: float) -> void:
	var s := _ease(clampf(p / 0.22, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.72) / 0.28, 0.0, 1.0)))
	var shake := sin(_time * 46.0) * 0.03 * s
	_rig_root.rotation.x = -0.24 * s + shake
	_rig_root.scale = Vector3.ONE * _scale_now() * (1.0 + 0.07 * s)
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 1.0 * s
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 0.4 * s
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + 0.7 * s)
	if _head != null:
		_head.rotation.x = -0.5 * s + sin(_time * 38.0) * 0.03 * s
	if _tail != null:
		_tail.rotation.x = 0.5 * s
	for i in _orb_meshes.size():
		_orb_meshes[i].scale = Vector3.ONE * (1.0 + 0.4 * s)

func _pose_hover(p: float) -> void:
	var s := _ease(clampf(p / 0.25, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.75) / 0.25, 0.0, 1.0)))
	var rise := clampf(p / 0.8, 0.0, 1.0)
	_rig_root.position.y = _hover + 0.45 * rise * s + 0.1 * rise
	_rig_root.rotation.x = 0.1 * s
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 1.1 * s
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + sin(_time * 16.0) * 0.4 * s + 0.3 * s)
	for o in _orb_meshes:
		o.scale = Vector3.ONE * (1.0 + 0.45 * s + 0.1 * sin(_time * 20.0) * s)
	if _head != null:
		_head.rotation.x = -0.25 * s

func _pose_burrow(p: float, m0: float, m1: float) -> void:
	var sink := _ease(clampf(p / maxf(m0, 0.05), 0.0, 1.0))
	var rise := _ease(clampf((p - (m1 - 0.12)) / 0.14, 0.0, 1.0))
	var depth := 1.0 - rise
	_rig_root.position.y = _hover - 2.2 * sink * depth
	_rig_root.rotation.x = p * TAU * 1.3 * depth
	_rig_root.scale = Vector3.ONE * _scale_now() * (1.0 - 0.55 * depth * sink)
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 - 0.3 * sink)
	for leg in _legs:
		leg.rotation.x = float(leg.get_meta("rest", 0.0)) + sin(_time * 30.0 + float(leg.get_meta("phase", 0.0))) * 0.5 * depth

func _pose_leap(p: float, m0: float, m1: float) -> void:
	if p < m0:
		var t := _ease(p / maxf(m0, 0.05))
		_rig_root.scale = Vector3.ONE * _scale_now() * Vector3(1.0 + 0.16 * t, 1.0 - 0.24 * t, 1.0 + 0.16 * t)
		_rig_root.rotation.x = -0.2 * t
		for leg in _legs:
			leg.rotation.x = float(leg.get_meta("rest", 0.0)) + 0.4 * t
	elif p < m1:
		var t2 := _ease((p - m0) / maxf(m1 - m0, 0.05))
		_rig_root.scale = Vector3.ONE * _scale_now() * Vector3(1.0 - 0.1 * t2, 1.0 + 0.18 * t2, 1.0 - 0.1 * t2)
		var u := (p - m0) / maxf(m1 - m0, 0.05)
		_rig_root.rotation.x = lerpf(-0.45, 0.3, u)
		for arm in _arm_pivots:
			arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 1.2 * t2
		for leg in _legs:
			leg.rotation.x = float(leg.get_meta("rest", 0.0)) - 0.5 * t2
		for wing in _wings:
			wing.rotation.z = float(wing.get_meta("side", 1.0)) * (0.12 + 0.5 * t2)
	else:
		var t3 := _ease(clampf((p - m1) / 0.26, 0.0, 1.0))
		var sq := sin((1.0 - t3) * PI)
		_rig_root.scale = Vector3.ONE * _scale_now() * Vector3(1.0 + 0.18 * sq, 1.0 - 0.22 * sq, 1.0 + 0.18 * sq)
		_rig_root.position.y = _hover - 0.08 * sq

func _pose_blink(p: float, m0: float) -> void:
	var out := _ease(clampf(p / maxf(m0 - 0.08, 0.05), 0.0, 1.0))
	var inn := _ease(clampf((p - m0 - 0.04) / 0.14, 0.0, 1.0))
	var s := (1.0 - out) + inn
	if p >= m0 and p < m0 + 0.04:
		s = 0.02
	_rig_root.scale = Vector3.ONE * _scale_now() * maxf(s, 0.02)
	_rig_root.position.y = _hover + 0.3 * out * (1.0 - inn)
	_rig_root.rotation.y = out * 2.0 * (1.0 - inn)

func _pose_dash(p: float) -> void:
	var crouch := _ease(clampf(p / 0.2, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.7) / 0.3, 0.0, 1.0)))
	_rig_root.rotation.x = 0.35 * crouch
	_rig_root.position.y = _hover - 0.12 * crouch
	for arm in _arm_pivots:
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 1.0 * crouch
	for leg in _legs:
		leg.rotation.x = float(leg.get_meta("rest", 0.0)) + (0.7 if float(leg.get_meta("phase", 0.0)) < PI else -0.6) * crouch
	if _head != null:
		_head.rotation.x = -0.25 * crouch

func _pose_beam(p: float) -> void:
	var charge := _ease(clampf(p / 0.3, 0.0, 1.0))
	var fire := _ease(clampf((p - 0.36) / 0.12, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.84) / 0.16, 0.0, 1.0)))
	var recoil := sin(_time * 40.0) * 0.012 * fire
	_rig_root.rotation.x = 0.16 * charge - 0.1 * fire + recoil
	_rig_root.position.z = 0.14 * charge - 0.1 * fire
	for arm in _arm_pivots:
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 1.55 * charge + 0.25 * fire
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) * (1.0 - 0.5 * charge)
	for i in _orb_meshes.size():
		_orb_meshes[i].scale = Vector3.ONE * (1.0 + 0.4 * charge + 0.12 * fire * sin(_time * 30.0 + float(i)))
	if _head != null:
		_head.rotation.x = 0.12 * charge - 0.08 * fire

func _pose_wing(p: float) -> void:
	var raise := _ease(clampf(p / 0.3, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.7) / 0.3, 0.0, 1.0)))
	_rig_root.position.y = _hover + 0.35 * raise + sin(_time * 3.0) * 0.05 * raise
	_rig_root.rotation.x = -0.22 * raise
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + 0.55 * raise + sin(_time * 15.0 + side_w) * 0.45 * raise)
		wing.rotation.x = sin(_time * 7.5) * 0.2 * raise
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 0.9 * raise
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 0.35 * raise
	if _head != null:
		_head.rotation.x = -0.3 * raise

func _pose_kneel(p: float) -> void:
	var down := _ease(clampf(p / 0.35, 0.0, 1.0))
	var up := _ease(clampf((p - 0.62) / 0.34, 0.0, 1.0))
	var k := down * (1.0 - up)
	_rig_root.position.y = _hover - 0.42 * k
	_rig_root.rotation.x = 0.22 * k
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.95 * k
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) - side * 0.35 * k
	for leg in _legs:
		if not bool(leg.get_meta("tentacle", false)):
			leg.rotation.x = float(leg.get_meta("rest", 0.0)) - 0.7 * k
	if _head != null:
		_head.rotation.x = 0.32 * k
	if _tail != null:
		_tail.rotation.x = -0.2 * k

func _pose_crown(p: float) -> void:
	var raise := _ease(clampf(p / 0.36, 0.0, 1.0))
	var burst := _ease(clampf((p - 0.42) / 0.14, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.8) / 0.2, 0.0, 1.0)))
	_rig_root.position.y = _hover + 0.28 * raise - 0.1 * burst
	_rig_root.rotation.x = -0.16 * raise + 0.2 * burst
	for arm in _arm_pivots:
		var side := float(arm.get_meta("side", 1.0))
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) + 0.5 * raise + 0.25 * burst
		arm.rotation.z = float(arm.get_meta("rest_z", 0.0)) + side * 1.9 * raise * (1.0 - 0.25 * burst)
	for wing in _wings:
		var side_w := float(wing.get_meta("side", 1.0))
		wing.rotation.z = side_w * (0.12 + 0.65 * raise)
	if _head != null:
		_head.rotation.x = -0.38 * raise + 0.2 * burst
	for i in _orb_meshes.size():
		_orb_meshes[i].scale = Vector3.ONE * (1.0 + 0.5 * raise)
	_rig_root.scale = Vector3.ONE * _scale_now() * (1.0 + 0.05 * raise)

func _pose_sting(p: float) -> void:
	var wind := _ease(clampf(p / 0.3, 0.0, 1.0))
	var stab := _ease(clampf((p - 0.32) / 0.14, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.74) / 0.26, 0.0, 1.0)))
	_rig_root.rotation.x = -0.2 * wind + 0.4 * stab
	_rig_root.position.z = 0.2 * wind - 0.55 * stab
	if _tail != null:
		_tail.rotation.x = 0.9 * wind - 1.5 * stab
		_tail.rotation.y = 0.2 * wind
	if _head != null:
		_head.rotation.x = -0.2 * wind + 0.35 * stab
	for leg in _legs:
		leg.rotation.x = float(leg.get_meta("rest", 0.0)) + 0.2 * wind - 0.3 * stab
	for arm in _arm_pivots:
		arm.rotation.x = float(arm.get_meta("rest_x", 0.0)) - 0.5 * wind + 1.0 * stab

# ---------------------------------------------------------------------------
# Phases, death and respawn
# ---------------------------------------------------------------------------

func _check_phase() -> void:
	if _dead or mirror_decoy:
		return
	var phases: Array = _spec.get("phases", [])
	while _phase_index < phases.size():
		var ph: Dictionary = phases[_phase_index]
		if health / maxf(max_health, 0.001) > float(ph.get("at", 0.5)):
			break
		_phase_index += 1
		_phase_dmg *= float(ph.get("damage", 1.0))
		_phase_spd *= float(ph.get("speed", 1.0))
		_cooldowns.clear()
		_flash = 1.0
		var g: Color = _spec.get("glow", Color(1.0, 0.7, 0.3))
		_shock_ring(global_position, clampf(_radius * 4.5, 2.5, 6.0), Color(g.r, g.g, g.b, 0.9))
		_burst_at(global_position + Vector3(0.0, _height * 0.5, 0.0), g, 1.8)
		VFXKit.light_burst(_world(), global_position + Vector3(0.0, _height * 0.6, 0.0), g, 4.0, 9.0, 0.4)
		var hud := get_tree().get_first_node_in_group("hud")
		var toast := String(ph.get("toast", ""))
		if hud != null and hud.has_method("show_toast") and toast != "":
			hud.call("show_toast", toast)
		if hud != null and hud.has_method("play_world_sfx"):
			hud.call("play_world_sfx", "boss_phase" if boss else "summon")

func take_damage(amount: float, hit_position := Vector3.ZERO) -> void:
	if _dead:
		return
	if mirror_decoy:
		_die()
		return
	super.take_damage(amount, hit_position)
	if not _dead and is_inside_tree():
		_check_phase()

func awaken() -> void:
	if not dormant:
		return
	if variant == "briar_warden":
		super.awaken()
		return
	dormant = false
	_chasing = true
	_play_idle_pop()
	_flash = 1.0
	var g: Color = _spec.get("glow", Color(1.0, 0.7, 0.3))
	_shock_ring(global_position, 4.2, Color(g.r, g.g, g.b, 0.8))
	_burst_at(global_position + Vector3(0.0, _height * 0.5, 0.0), g, 1.6)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "%s awakens!" % display_name)
	if hud != null and hud.has_method("play_world_sfx"):
		hud.call("play_world_sfx", "boss_roar" if boss else "summon")

func _die() -> void:
	if _dead:
		return
	_dead = true
	set_physics_process(false)
	velocity = Vector3.ZERO
	if _collision != null:
		_collision.set_deferred("disabled", true)
	if _bar_root != null:
		_bar_root.visible = false
	_clear_effects()
	_clear_adds()
	_burrowed = false
	_active_move = ""
	_swing = 0.0
	_attack_key = ""
	defeated.emit(self)
	if mirror_decoy:
		_burst_at(global_position + Vector3(0.0, _height * 0.45, 0.0), _pal.get("c", Color.WHITE) as Color, 1.2)
		var mt := create_tween()
		mt.set_parallel(true)
		mt.tween_property(_visual, "scale", Vector3(0.05, 0.05, 0.05), 0.28).set_trans(Tween.TRANS_BACK)
		mt.tween_property(_visual, "position:y", -0.3, 0.28)
		await get_tree().create_timer(0.32).timeout
		if is_inside_tree():
			queue_free()
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("on_monster_killed"):
		if summoned:
			hud.call("on_monster_killed", self, variant, false, 0.0, 0)
		else:
			hud.call("on_monster_killed", self, variant, boss, xp_reward, gold_reward)
	_spawn_burst()
	var g: Color = _spec.get("glow", Color(1.0, 0.8, 0.4))
	var death_ring := Color(1.0, 0.86, 0.45, 0.9) if boss else Color(g.r, g.g, g.b, 0.7)
	_shock_ring(global_position, 4.2 if boss else 1.5, death_ring)
	if boss and _world() != null:
		VFXKit.explosion(_world(), global_position + Vector3(0.0, _height * 0.45, 0.0), Color(1.0, 0.82, 0.42), 2.4, {"dust_color": Color(0.42, 0.36, 0.3)})
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_visual, "scale", Vector3(0.2, 0.05, 0.2), 0.7).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_visual, "rotation:x", 1.2, 0.7)
	tween.tween_property(_visual, "position:y", -0.4, 0.7)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	visible = false
	if summoned:
		queue_free()
		return
	if boss and not boss_respawns:
		return
	var delay := boss_respawn_delay if boss else respawn_delay
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree():
		return
	_respawn()

func _respawn() -> void:
	_phase_index = 0
	_phase_dmg = 1.0
	_phase_spd = 1.0
	_cooldowns.clear()
	_last_attack = ""
	_attack_key = ""
	_attack_kind = ""
	_events.clear()
	_event_i = 0
	_active_move = ""
	_move_started = false
	_move_done = false
	_burrowed = false
	_clear_effects()
	_clear_adds()
	if _rig_root != null:
		_rig_root.position = Vector3(0.0, _hover, 0.0)
		_rig_root.rotation = Vector3.ZERO
		_rig_root.scale = Vector3.ONE * _spec_scale * scale_multiplier
	if _visual != null:
		_visual.position = Vector3.ZERO
	super._respawn()
	_home_y = _spawn_position.y
	if mirror_decoy and _bar_root != null:
		_bar_root.visible = false

func mark_defeated() -> void:
	_clear_effects()
	_clear_adds()
	super.mark_defeated()

func _spawn_burst() -> void:
	var parent := _world()
	if parent == null:
		return
	var color: Color = _spec.get("glow", Color(0.94, 0.72, 0.32))
	var center := global_position + Vector3(0.0, _height * 0.5, 0.0)
	var burst_radius := clampf(_height * 0.55, 0.9, 2.6)
	VFXKit.explosion(parent, center, color, burst_radius, {"dust_color": Color(0.4, 0.36, 0.3)})
	VFXKit.embers(parent, center, color, {
		"amount": 22, "radius": burst_radius * 0.4, "lifetime": 1.4, "scale": 1.0,
		"speed_min": 0.6, "speed_max": 2.8, "gravity": Vector3(0.0, 1.4, 0.0), "turbulence": 1.2,
	})
