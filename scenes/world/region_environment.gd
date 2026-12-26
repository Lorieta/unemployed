extends Node3D

## Per-realm living environment: unique natural set-pieces and a playable
## environmental mechanic for every one of the twelve regions. Attached under
## the regional world node ("RegionEnvironment") and driven by the world's
## player and HUD, never blocking movement or terrain collision.

const MAX_TRIGGER_HEIGHT := 4.0
const FOLIAGE_CARD_SHADER := preload("res://scenes/world/foliage_card.gdshader")
const WHEAT_TEX := preload("res://assets/textures/world/wheat_stalks.png")

var world: Node3D
var region_id := "hearthmere"
var profile: Dictionary = {}

var _player: CharacterBody3D
var _hud: Node
var _time := 0.0
var _sites: Array[Dictionary] = []
var _animated: Array[Dictionary] = []
var _feature_names: Array[String] = []
var _env_buffs: Dictionary = {}
var _trigger_count := 0
var _last_event := ""
var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()

# Region-specific scratch state.
var _tide_sea: Node3D
var _gust: Node3D
var _gust_cd := 0.0
var _muster_cd := 0.0
var _bolt_cd := 8.0
var _bolt_light: OmniLight3D

func _ready() -> void:
	_rng.seed = int(profile.get("seed", 1)) * 7 + 31
	match region_id:
		"hearthmere": _build_hearthmere()
		"furrows": _build_furrows()
		"tideglass": _build_tideglass()
		"whisperwood": _build_whisperwood()
		"greyspire": _build_greyspire()
		"cinder": _build_cinder()
		"vault": _build_vault()
		"barrows": _build_barrows()
		"frostspine": _build_frostspine()
		"sunscar": _build_sunscar()
		"skyhold": _build_skyhold()
		"crown": _build_crown()
	set_process(true)

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

func env_summary() -> Dictionary:
	var env: Dictionary = profile.get("environment", {})
	return {
		"id": region_id,
		"name": str(env.get("name", "")),
		"mechanic": str(env.get("mechanic", "")),
		"sites": _sites.size(),
		"features": _feature_names.duplicate(),
		"triggers": _trigger_count,
		"last": _last_event,
	}

func primary_site_position() -> Vector3:
	if _sites.is_empty():
		return Vector3.ZERO
	var p: Vector3 = _sites[0].get("pos", Vector3.ZERO)
	return p

func zone_info_at(position: Vector3) -> Dictionary:
	var env: Dictionary = profile.get("environment", {})
	for site in _sites:
		var p: Vector3 = site.get("pos", Vector3.ZERO)
		var reach := float(site.get("radius", 2.5)) + 3.0
		if Vector2(position.x - p.x, position.z - p.z).length() <= reach and absf(position.y - p.y) <= 5.0:
			return {
				"title": str(site.get("name", "Living Landmark")).to_upper(),
				"subtitle": "%s  ·  %s" % [str(env.get("name", "")), str(env.get("mechanic", ""))],
			}
	return {}

# ---------------------------------------------------------------------------
# Process loop
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _hud == null or not is_instance_valid(_hud):
		_hud = get_tree().get_first_node_in_group("hud")
	for kind in _env_buffs.keys():
		var left := float(_env_buffs[kind]) - delta
		if left <= 0.0:
			_env_buffs.erase(kind)
		else:
			_env_buffs[kind] = left
	if _player != null:
		for i in _sites.size():
			var site: Dictionary = _sites[i]
			var timer := float(site.get("timer", 0.0))
			if timer > 0.0:
				site["timer"] = maxf(0.0, timer - delta)
				continue
			if _near(site):
				_trigger(site, i)
	_update_animated(delta)
	match region_id:
		"furrows": _update_furrows(delta)
		"tideglass": _update_tideglass(delta)
		"greyspire": _update_greyspire(delta)
		"cinder": _update_cinder(delta)
		"barrows": _update_barrows(delta)
		"frostspine": _update_frostspine(delta)
		"sunscar": _update_sunscar(delta)
		"skyhold": _update_skyhold(delta)
		"crown": _update_crown(delta)

func _near(site: Dictionary) -> bool:
	if _player == null:
		return false
	var p: Vector3 = site.get("pos", Vector3.ZERO)
	var gp := _player.global_position
	var radius := float(site.get("radius", 2.5))
	var dx := gp.x - p.x
	var dz := gp.z - p.z
	if dx * dx + dz * dz > radius * radius:
		return false
	return absf(gp.y - p.y) <= MAX_TRIGGER_HEIGHT

func _trigger(site: Dictionary, index: int) -> void:
	match region_id:
		"hearthmere": _trigger_hearthmere(site, index)
		"furrows": _trigger_furrows(site, index)
		"tideglass": _trigger_tideglass(site, index)
		"whisperwood": _trigger_whisperwood(site, index)
		"greyspire": _trigger_greyspire(site, index)
		"cinder": _trigger_cinder(site, index)
		"vault": _trigger_vault(site, index)
		"barrows": _trigger_barrows(site, index)
		"frostspine": _trigger_frostspine(site, index)
		"sunscar": _trigger_sunscar(site, index)
		"skyhold": _trigger_skyhold(site, index)
		"crown": _trigger_crown(site, index)
	_fire(site)

func _fire(site: Dictionary) -> void:
	site["timer"] = float(site.get("cooldown", 30.0))
	_trigger_count += 1
	_last_event = str(site.get("name", region_id))
	var p: Vector3 = site.get("pos", Vector3.ZERO)
	var col: Color = site.get("color", Color(0.8, 0.9, 1.0))
	if VFXKit.enabled():
		VFXKit.ring_burst(self, p + Vector3.UP * 0.15, col, maxf(float(site.get("radius", 2.5)), 1.8), 0.5, {"amount": 30, "scale": 0.9})

func _buff(kind: String, amount: float, duration: float, label: String) -> void:
	if _player == null:
		return
	if float(_env_buffs.get(kind, 0.0)) > 0.0:
		return
	_env_buffs[kind] = duration
	if _player.has_method("apply_buff"):
		_player.call("apply_buff", kind, amount, duration, label, true)

func _boon(boon_name: String, gold: int, xp: float, heal_fraction: float) -> void:
	# Environment boons mend and pay coin; they never grant experience.
	if _hud != null and _hud.has_method("grant_realm_boon"):
		_hud.call("grant_realm_boon", boon_name, gold, 0.0, heal_fraction, false)

func _grant(material_id: String, amount := 1) -> void:
	if RegionProgression.has_method("gather"):
		RegionProgression.gather(region_id, material_id, amount)

func _toast(text: String, duration := 4.0) -> void:
	if _hud != null and _hud.has_method("show_toast"):
		_hud.call("show_toast", text, duration)

func _feature(feature_name: String) -> void:
	_feature_names.append(feature_name)

# ---------------------------------------------------------------------------
# Geometry / visual helpers
# ---------------------------------------------------------------------------

func _ground(x: float, z: float) -> float:
	if world != null and world.has_method("surface_height"):
		return float(world.call("surface_height", x, z))
	return 0.0

func _mat(color: Color, kind := SurfaceKit.KIND_PLAIN, rough := 0.86, metal := 0.0, emission := 0.0, opts := {}) -> ShaderMaterial:
	var key := "%s|%d|%.2f|%.2f|%.2f|%s" % [color.to_html(true), kind, rough, metal, emission, str(opts)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var made_opts: Dictionary = opts.duplicate()
	if emission > 0.0:
		made_opts["emission"] = color
		made_opts["emission_energy"] = emission
	var made := SurfaceKit.make(color, rough, metal, kind, made_opts)
	_mat_cache[key] = made
	return made

func _foliage_cross_mesh(width: float, height: float) -> ArrayMesh:
	var hw := width * 0.5
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var quads := [
		[Vector3(-hw, 0, 0), Vector3(hw, 0, 0), Vector3(hw, height, 0), Vector3(-hw, height, 0)],
		[Vector3(0, 0, -hw), Vector3(0, 0, hw), Vector3(0, height, hw), Vector3(0, height, -hw)],
	]
	for q in quads:
		var base := verts.size()
		for k in 4:
			verts.append(q[k])
			normals.append(Vector3.UP)
		uvs.append(Vector2(0, 1))
		uvs.append(Vector2(1, 1))
		uvs.append(Vector2(1, 0))
		uvs.append(Vector2(0, 0))
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _glow(color: Color, energy := 1.8) -> StandardMaterial3D:
	var key := "glow|%s|%.2f" % [color.to_html(true), energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.emission_enabled = true
	made.emission = color
	made.emission_energy_multiplier = energy
	made.roughness = 0.4
	_mat_cache[key] = made
	return made

func _translucent(color: Color, alpha := 0.35) -> StandardMaterial3D:
	var key := "see|%s|%.2f" % [color.to_html(true), alpha]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var made := StandardMaterial3D.new()
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.albedo_color = Color(color.r, color.g, color.b, alpha)
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.disable_receive_shadows = true
	_mat_cache[key] = made
	return made

func _box_mesh() -> BoxMesh:
	if not _mesh_cache.has("box"):
		var m := BoxMesh.new()
		m.size = Vector3.ONE
		_mesh_cache["box"] = m
	return _mesh_cache["box"]

func _sphere_mesh() -> SphereMesh:
	if not _mesh_cache.has("sphere"):
		var m := SphereMesh.new()
		m.radius = 0.5
		m.height = 1.0
		m.radial_segments = 12
		m.rings = 6
		_mesh_cache["sphere"] = m
	return _mesh_cache["sphere"]

func _cylinder_mesh(top_ratio := 1.0, segments := 12) -> CylinderMesh:
	var key := "cyl|%.3f|%d" % [top_ratio, segments]
	if not _mesh_cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = 0.5 * top_ratio
		m.bottom_radius = 0.5
		m.height = 1.0
		m.radial_segments = segments
		m.rings = 2
		_mesh_cache[key] = m
	return _mesh_cache[key]

func _torus_mesh(inner_ratio := 0.74) -> TorusMesh:
	var key := "torus|%.2f" % inner_ratio
	if not _mesh_cache.has(key):
		var m := TorusMesh.new()
		m.inner_radius = inner_ratio
		m.outer_radius = 1.0
		m.rings = 24
		m.ring_segments = 8
		_mesh_cache[key] = m
	return _mesh_cache[key]

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _box_mesh()
	n.material_override = material
	n.position = pos
	n.scale = size
	n.rotation = rot
	parent.add_child(n)
	return n

func _sphere(parent: Node3D, pos: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _sphere_mesh()
	n.material_override = material
	n.position = pos
	n.scale = Vector3.ONE * radius * 2.0
	parent.add_child(n)
	return n

func _cyl(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, rot := Vector3.ZERO, top_ratio := 1.0, segments := 12) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _cylinder_mesh(top_ratio, segments)
	n.material_override = material
	n.position = pos
	n.scale = Vector3(radius * 2.0, height, radius * 2.0)
	n.rotation = rot
	parent.add_child(n)
	return n

func _cone(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, rot := Vector3.ZERO, segments := 12) -> MeshInstance3D:
	return _cyl(parent, pos, radius, height, material, rot, 0.03, segments)

func _torus(parent: Node3D, pos: Vector3, radius: float, material: Material, rot := Vector3.ZERO, inner_ratio := 0.74) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _torus_mesh(inner_ratio)
	n.material_override = material
	n.position = pos
	n.scale = Vector3.ONE * radius
	n.rotation = rot
	parent.add_child(n)
	return n

func _light(parent: Node3D, pos: Vector3, color: Color, energy := 1.5, light_range := 9.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	return l

func _label(text: String, pos: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.pixel_size = 0.008
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.05, 0.07, 0.85)
	l.modulate = color.lightened(0.3)
	l.visibility_range_end = 28.0
	add_child(l)
	return l

func _site(display_name: String, x: float, z: float, radius: float, cooldown: float, color: Color, label_height := 2.5) -> Dictionary:
	var pos := Vector3(x, _ground(x, z), z)
	var site := {
		"name": display_name, "pos": pos, "radius": radius,
		"cooldown": cooldown, "timer": 0.0, "color": color,
	}
	site["label"] = _label(display_name, pos + Vector3(0.0, label_height, 0.0), color)
	_sites.append(site)
	return site

func _anim(kind: String, node: Node3D, extra := {}) -> void:
	var entry := {
		"kind": kind, "node": node, "base_pos": node.position,
		"base_rot": node.rotation, "base_scale": node.scale,
		"phase": float(extra.get("phase", _time * 1.7)),
	}
	for k in extra:
		entry[k] = extra[k]
	_animated.append(entry)

func _update_animated(delta: float) -> void:
	for entry in _animated:
		var n: Node3D = entry.get("node")
		if n == null or not is_instance_valid(n):
			continue
		var kind := str(entry.get("kind", ""))
		var speed := float(entry.get("speed", 1.0))
		var amp := float(entry.get("amp", 0.1))
		var rate := float(entry.get("rate", 1.0))
		var ph := float(entry.get("phase", 0.0))
		match kind:
			"spin", "yaw":
				n.rotation.y += speed * delta
			"spin_z":
				n.rotation.z += speed * delta
			"bob":
				var bp: Vector3 = entry.get("base_pos", n.position)
				n.position.y = bp.y + sin(_time * rate + ph) * amp
			"drift":
				var bp2: Vector3 = entry.get("base_pos", n.position)
				n.position.x = bp2.x + sin(_time * rate + ph) * amp
				n.position.z = bp2.z + cos(_time * rate * 0.8 + ph) * amp * 0.6
				n.position.y = bp2.y + sin(_time * rate * 1.7 + ph) * amp * 0.3
			"sway":
				var br: Vector3 = entry.get("base_rot", n.rotation)
				n.rotation.z = br.z + sin(_time * rate + ph) * amp
				n.rotation.x = br.x + sin(_time * rate * 0.7 + ph) * amp * 0.4
			"fog":
				n.rotation.y += speed * delta
				var bp3: Vector3 = entry.get("base_pos", n.position)
				n.position.x = bp3.x + sin(_time * rate + ph) * amp
				n.position.z = bp3.z + cos(_time * rate + ph) * amp
			"flicker":
				if n is OmniLight3D:
					var l := n as OmniLight3D
					l.light_energy = float(entry.get("energy", 1.4)) * (0.82 + 0.18 * sin(_time * rate + ph) + 0.08 * sin(_time * rate * 2.3 + ph))
			"pulse":
				var bs: Vector3 = entry.get("base_scale", Vector3.ONE)
				var s := 1.0 + sin(_time * rate + ph) * amp
				n.scale = bs * s

func _h(i: int, salt: int = 0) -> float:
	var v := sin(float(i) * 12.9898 + float(salt) * 78.233 + float(int(profile.get("seed", 1)) % 97)) * 43758.5453
	return v - floor(v)

func _ambient(color: Color, opts: Dictionary) -> void:
	if not VFXKit.enabled():
		return
	var emitter := VFXKit.ambient_emitter(self, Vector3(0.0, float(opts.get("height", 4.0)), 0.0), color, opts)
	if emitter != null:
		emitter.visibility_aabb = AABB(Vector3(-90, -18, -90), Vector3(180, 46, 180))

func _tree(parent: Node3D, pos: Vector3, height: float, trunk_r: float, leaf: Color, leaf_bright := 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var bark := _mat(Color(0.42, 0.32, 0.23), SurfaceKit.KIND_PLANKS, 0.9, 0.0, 0.0, {"texture": "bark", "pattern_scale": 0.62, "bump": 0.55, "detail": 1.1})
	_cyl(root, Vector3(0, height * 0.5, 0), trunk_r, height, bark, Vector3.ZERO, 0.62, 8)
	var leaf_mat := _mat(leaf, SurfaceKit.KIND_FOLIAGE, 0.9, 0.0, leaf_bright)
	_sphere(root, Vector3(0, height + 0.5, 0), trunk_r * 3.0, leaf_mat)
	_sphere(root, Vector3(trunk_r * 1.7, height * 0.9, 0.4), trunk_r * 2.2, leaf_mat)
	_sphere(root, Vector3(-trunk_r * 1.5, height * 0.95, -0.6), trunk_r * 2.1, leaf_mat)
	return root

func _pine(parent: Node3D, pos: Vector3, height: float, snow: bool) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var bark := _mat(Color(0.39, 0.30, 0.22), SurfaceKit.KIND_PLANKS, 0.9, 0.0, 0.0, {"texture": "bark", "pattern_scale": 0.8, "bump": 0.5, "detail": 1.1})
	_cyl(root, Vector3(0, height * 0.25, 0), 0.18, height * 0.5, bark, Vector3.ZERO, 0.7, 7)
	var needle := _mat(Color(0.15, 0.30, 0.24), SurfaceKit.KIND_FOLIAGE) if not snow else _mat(Color(0.62, 0.73, 0.78), SurfaceKit.KIND_FOLIAGE, 0.8, 0.0, 0.06)
	for i in 3:
		var r := 1.5 - float(i) * 0.38
		var y := height * (0.42 + float(i) * 0.22)
		_cone(root, Vector3(0, y, 0), r * (height / 5.0), height * 0.34, needle)
		if snow:
			_cone(root, Vector3(0, y + height * 0.085, 0), r * 0.62 * (height / 5.0), height * 0.16, _mat(Color(0.9, 0.94, 0.97), SurfaceKit.KIND_PLAIN, 0.8, 0.0, 0.04))
	return root

# ---------------------------------------------------------------------------
# Hearthmere — Lantern Roads / Hearth-Lantern Warmth
# ---------------------------------------------------------------------------

func _build_hearthmere() -> void:
	var amber := Color(1.0, 0.72, 0.34)
	var wood := _mat(Color(0.26, 0.19, 0.13), SurfaceKit.KIND_PLANKS)
	var iron := _mat(Color(0.16, 0.15, 0.16), SurfaceKit.KIND_METAL, 0.5, 0.5)
	var glow := _glow(Color(1.0, 0.78, 0.38), 2.4)
	_feature("lantern_roads")
	var destinations: Array = RegionAtlas.routes(region_id)
	var radii := [26.0, 41.0, 56.0]
	var numerals := ["I", "II", "III"]
	for di in destinations.size():
		var dest := str(destinations[di])
		var gate := RegionAtlas.gate_position(region_id, dest)
		var dir := Vector2(gate.x, gate.z).normalized()
		var side := Vector2(-dir.y, dir.x)
		for step in radii.size():
			var r: float = radii[step]
			var x := dir.x * r + side.x * 1.9
			var z := dir.y * r + side.y * 1.9
			var root := Node3D.new()
			root.position = Vector3(x, _ground(x, z), z)
			add_child(root)
			_box(root, Vector3(0, 1.1, 0), Vector3(0.16, 2.2, 0.16), wood)
			_box(root, Vector3(0.34, 2.14, 0), Vector3(0.72, 0.09, 0.09), wood)
			_box(root, Vector3(0.62, 2.2, 0), Vector3(0.36, 0.08, 0.36), iron)
			var orb := _sphere(root, Vector3(0.62, 1.92, 0), 0.2, glow)
			var cap := _cone(root, Vector3(0.62, 2.32, 0), 0.26, 0.2, iron)
			_anim("pulse", orb, {"amp": 0.06, "rate": 2.2, "phase": float(di * 3 + step)})
			var light: OmniLight3D = null
			if step == 0:
				light = _light(root, Vector3(0.62, 1.9, 0), amber, 1.35, 8.5)
				_anim("flicker", light, {"rate": 5.0, "phase": float(di) * 1.9, "energy": 1.35})
			var site := _site("%s Road Lantern %s" % [str(RegionAtlas.profile(dest).get("name", dest)), numerals[step]], x, z, 2.6, 42.0, amber, 2.7)
			site["orb"] = orb
			site["cap"] = cap
			site["light"] = light
	for i in 7:
		var a := float(i) * 0.9 + 0.3
		var r2 := 29.0 + float(i % 3) * 8.0
		var px := cos(a) * r2
		var pz := sin(a) * r2
		if Vector2(px, pz).length() < 23.0:
			continue
		var flowers := Node3D.new()
		flowers.position = Vector3(px, _ground(px, pz), pz)
		add_child(flowers)
		var petal := _mat([Color(0.95, 0.84, 0.42), Color(0.86, 0.62, 0.86), Color(0.95, 0.93, 0.86)][i % 3], SurfaceKit.KIND_PLAIN, 0.9)
		for k in 5:
			var fa := float(k) / 5.0 * TAU
			_sphere(flowers, Vector3(cos(fa) * 0.32, 0.22, sin(fa) * 0.32), 0.14, petal)
		_cyl(flowers, Vector3(0, 0.18, 0), 0.05, 0.36, _mat(Color(0.25, 0.42, 0.22), SurfaceKit.KIND_FOLIAGE))
	_ambient(Color(1.0, 0.86, 0.45), {
		"amount": 26, "lifetime": 5.0, "radius": 34.0, "spread": 40.0,
		"direction": Vector3(0.1, 1.0, 0.0), "speed_min": 0.05, "speed_max": 0.3,
		"gravity": Vector3(0.0, 0.05, 0.0), "scale": 0.1, "turbulence": 1.8,
		"alpha": 0.8, "quad": "glow",
	})

func _trigger_hearthmere(_site: Dictionary, _index: int) -> void:
	_boon("Hearth-Lantern Warmth", 0, 12.0, 0.12)
	_buff("ward", 0.22, 20.0, "Hearth-Lantern Warmth")
	_toast("Lantern light warms you: wounds ease and a ward settles over you.", 3.2)

# ---------------------------------------------------------------------------
# Furrows — Golden Wheatfields / Harvest Tailwind
# ---------------------------------------------------------------------------

func _build_furrows() -> void:
	var gold := Color(0.98, 0.80, 0.34)
	var hay := _mat(Color(0.82, 0.67, 0.30), SurfaceKit.KIND_HAY)
	var wood := _mat(Color(0.33, 0.24, 0.15), SurfaceKit.KIND_PLANKS)
	var stone := _mat(Color(0.52, 0.48, 0.42), SurfaceKit.KIND_ROCK)
	var cloth := _mat(Color(0.90, 0.86, 0.74), SurfaceKit.KIND_CLOTH)
	var glow := _glow(Color(1.0, 0.86, 0.42), 2.0)
	# Wheatfield multimesh: crossed alpha cards of ripe wheat stalks.
	var count := 900
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _foliage_cross_mesh(1.0, 1.15)
	mm.instance_count = count
	var placed := 0
	for i in count:
		var a := _h(i, 1) * TAU
		var r := 22.5 + _h(i, 2) * 38.0
		var x := cos(a) * r
		var z := sin(a) * r
		# Keep a loose lane around the settlement and ring road.
		if r < 25.0 and _h(i, 5) < 0.6:
			continue
		var y := _ground(x, z)
		var h := 0.78 + _h(i, 3) * 0.46
		var w := 0.88 + _h(i, 6) * 0.42
		var basis := Basis(Vector3.UP, _h(i, 4) * TAU).scaled(Vector3(w, h, w))
		mm.set_instance_transform(placed, Transform3D(basis, Vector3(x, y - 0.04, z)))
		placed += 1
	mm.visible_instance_count = placed
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var wheat_mat := ShaderMaterial.new()
	wheat_mat.shader = FOLIAGE_CARD_SHADER
	wheat_mat.set_shader_parameter("albedo_tex", WHEAT_TEX)
	wheat_mat.set_shader_parameter("tint", Color(1.0, 0.96, 0.82))
	wheat_mat.set_shader_parameter("wind_strength", 0.115)
	wheat_mat.set_shader_parameter("wind_speed", 1.35)
	wheat_mat.set_shader_parameter("alpha_cutoff", 0.35)
	wheat_mat.set_shader_parameter("brightness", 1.08)
	mmi.material_override = wheat_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_feature("wheatfield_multimesh")
	# Two turning windmills.
	var mill_spots := [Vector2(-34.0, -22.0), Vector2(38.0, 20.0)]
	for mi in mill_spots.size():
		var mp: Vector2 = mill_spots[mi]
		_windmill(mp.x, mp.y, 6.6 + float(mi) * 0.8, wood, stone, cloth)
	# Hay bales and scarecrows.
	for i in 9:
		var a := float(i) / 9.0 * TAU + 0.4
		var r := 27.0 + _h(i, 9) * 24.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		if i % 2 == 0:
			_cyl(root, Vector3(0, 0.55, 0), 0.72, 1.05, hay, Vector3(0, 0, PI * 0.5))
			_cyl(root, Vector3(0.7, 0.45, 0.3), 0.55, 0.8, hay, Vector3(0.4, 0.5, PI * 0.5))
		else:
			_scarecrow(root, wood, cloth, hay)
	_feature("windmills_scarecrows")
	for i in 4:
		var a := float(i) / 4.0 * TAU + 0.85
		var r := 33.0 + float(i % 2) * 13.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		_torus(root, Vector3(0, 0.16, 0), 2.3, _mat(Color(1.0, 0.82, 0.36), SurfaceKit.KIND_HAY, 0.7, 0.0, 0.6))
		for k in 3:
			var ka := float(k) / 3.0 * TAU
			_cyl(root, Vector3(cos(ka) * 1.5, 0.4, sin(ka) * 1.5), 0.36, 0.7, hay, Vector3(0, ka, PI * 0.5))
		var orb := _sphere(root, Vector3(0, 1.25, 0), 0.22, glow)
		_anim("bob", orb, {"amp": 0.16, "rate": 2.0, "phase": float(i)})
		_anim("pulse", orb, {"amp": 0.08, "rate": 2.6, "phase": float(i)})
		var light := _light(root, Vector3(0, 1.6, 0), gold, 1.25, 8.0)
		_anim("flicker", light, {"rate": 3.0, "phase": float(i) * 1.3, "energy": 1.25})
		var site := _site("Golden Windrow %s" % ["I", "II", "III", "IV"][i], x, z, 2.8, 32.0, gold, 2.9)
		site["orb"] = orb
	# A roaming golden gust ribbon.
	_gust = Node3D.new()
	add_child(_gust)
	_box(_gust, Vector3.ZERO, Vector3(1.5, 0.35, 7.0), _translucent(Color(1.0, 0.86, 0.4), 0.32))
	_box(_gust, Vector3(0.5, 0.2, 1.2), Vector3(0.9, 0.22, 3.8), _translucent(Color(1.0, 0.92, 0.58), 0.24))
	_gust_cd = 0.0
	_feature("harvest_gust_ribbon")
	_ambient(Color(1.0, 0.86, 0.48), {
		"amount": 36, "lifetime": 5.0, "radius": 32.0, "spread": 55.0,
		"direction": Vector3(1.0, 0.12, 0.3), "speed_min": 0.7, "speed_max": 1.8,
		"gravity": Vector3(0.0, 0.02, 0.0), "scale": 0.13, "turbulence": 1.2,
		"alpha": 0.6, "quad": "glow",
	})

func _windmill(x: float, z: float, height: float, wood: Material, stone: Material, cloth: Material) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, _ground(x, z), z)
	add_child(root)
	_cyl(root, Vector3(0, 0.5, 0), 1.55, 1.0, stone, Vector3.ZERO, 0.9)
	_cyl(root, Vector3(0, 0.9 + height * 0.5, 0), 1.35, height, wood, Vector3.ZERO, 0.62)
	_cone(root, Vector3(0, height + 1.25, 0), 1.5, 1.4, _mat(Color(0.42, 0.22, 0.16), SurfaceKit.KIND_SHINGLES))
	var hub := Node3D.new()
	hub.position = Vector3(0, height + 0.55, 1.35)
	root.add_child(hub)
	_sphere(hub, Vector3.ZERO, 0.32, _mat(Color(0.2, 0.18, 0.16), SurfaceKit.KIND_METAL, 0.5, 0.4))
	for i in 4:
		var blade := Node3D.new()
		blade.rotation.z = float(i) * PI * 0.5
		hub.add_child(blade)
		_box(blade, Vector3(0, 1.65, 0), Vector3(0.15, 3.2, 0.1), wood)
		_box(blade, Vector3(0.32, 1.9, 0.02), Vector3(0.5, 2.1, 0.05), cloth)
	_anim("spin_z", hub, {"speed": 0.75})

func _scarecrow(root: Node3D, wood: Material, cloth: Material, hay: Material) -> void:
	_cyl(root, Vector3(0, 1.25, 0), 0.07, 2.5, wood)
	_box(root, Vector3(0, 1.85, 0), Vector3(1.8, 0.09, 0.09), wood)
	_box(root, Vector3(0, 1.42, 0), Vector3(0.78, 0.95, 0.32), cloth)
	_sphere(root, Vector3(0, 2.18, 0), 0.27, hay)
	_cone(root, Vector3(0, 2.55, 0), 0.42, 0.38, _mat(Color(0.28, 0.20, 0.14), SurfaceKit.KIND_CLOTH))
	_box(root, Vector3(0, 1.75, 0.02), Vector3(0.5, 0.12, 0.02), _mat(Color(0.6, 0.25, 0.2), SurfaceKit.KIND_CLOTH))

func _trigger_furrows(site: Dictionary, _index: int) -> void:
	_buff("haste", 0.2, 16.0, "Harvest Tailwind")
	_grant("plains_grain", 1)
	var p: Vector3 = site.get("pos", Vector3.ZERO)
	_boon("Harvest Tailwind", 0, 12.0, 0.08)
	_toast("A warm wind spills from the windrow: Harvest Tailwind! (+1 grain)", 3.2)
	if VFXKit.enabled():
		VFXKit.dust(self, p + Vector3.UP * 0.4, Color(1.0, 0.86, 0.5), {"scale": 1.3, "amount": 20})

func _update_furrows(delta: float) -> void:
	if _gust != null and is_instance_valid(_gust):
		var a := _time * 0.16
		var gx := cos(a) * 36.0
		var gz := sin(a) * 36.0
		_gust.position = Vector3(gx, _ground(gx, gz) + 1.25, gz)
		_gust.rotation.y = -a + PI * 0.5
	if _gust_cd > 0.0:
		_gust_cd = maxf(0.0, _gust_cd - delta)
	if _gust_cd <= 0.0 and _player != null and _gust != null:
		var gp := _player.global_position
		var d := Vector2(gp.x - _gust.position.x, gp.z - _gust.position.z).length()
		if d <= 4.6 and absf(gp.y - _gust.position.y) <= 4.0:
			_gust_cd = 24.0
			_trigger_count += 1
			_last_event = "Harvest Gust Ribbon"
			_buff("haste", 0.22, 12.0, "Harvest Tailwind")
			_grant("plains_grain", 1)
			_boon("Harvest Tailwind", 0, 10.0, 0.06)
			_toast("A golden gust sweeps you across the furrows! (+1 grain)", 3.2)
			if VFXKit.enabled():
				VFXKit.dust(self, gp + Vector3.UP * 0.3, Color(1.0, 0.88, 0.5), {"scale": 1.4, "amount": 22})

# ---------------------------------------------------------------------------
# Tideglass — Moon-Tide Shore / Moon-Tide Pearls
# ---------------------------------------------------------------------------

func _build_tideglass() -> void:
	var aqua := Color(0.42, 0.87, 0.96)
	var stone := _mat(Color(0.42, 0.45, 0.44), SurfaceKit.KIND_ROCK)
	var dark_stone := _mat(Color(0.27, 0.30, 0.33), SurfaceKit.KIND_ROCK)
	var water := _mat(Color(0.12, 0.52, 0.62), SurfaceKit.KIND_WATER, 0.12, 0.0, 0.2)
	var pearl := _glow(Color(0.78, 0.96, 1.0), 2.8)
	_tide_sea = world.get_node_or_null("MoonTide") as Node3D
	_feature("moon_tide_sea")
	# Lighthouse and sweeping beam.
	var lx := 58.0
	var lz := -8.0
	var lh := Node3D.new()
	lh.position = Vector3(lx, _ground(lx, lz), lz)
	add_child(lh)
	var white := _mat(Color(0.82, 0.85, 0.84), SurfaceKit.KIND_MASONRY)
	_cyl(lh, Vector3(0, 0.5, 0), 2.1, 1.0, dark_stone, Vector3.ZERO, 0.86)
	_cyl(lh, Vector3(0, 4.0, 0), 1.5, 6.2, white, Vector3.ZERO, 0.66)
	_box(lh, Vector3(0, 4.1, 0), Vector3(3.1, 0.55, 3.1), _mat(Color(0.5, 0.22, 0.2), SurfaceKit.KIND_PLANKS))
	_cyl(lh, Vector3(0, 7.5, 0), 1.05, 0.55, dark_stone, Vector3.ZERO, 0.94)
	_sphere(lh, Vector3(0, 7.65, 0), 0.78, _glow(Color(1.0, 0.88, 0.6), 2.4))
	_cone(lh, Vector3(0, 8.55, 0), 1.12, 1.1, _mat(Color(0.36, 0.20, 0.18), SurfaceKit.KIND_SHINGLES))
	var beam := Node3D.new()
	beam.position = Vector3(0, 7.65, 0)
	lh.add_child(beam)
	_box(beam, Vector3(6.5, 0, 0), Vector3(12.0, 0.35, 1.1), _translucent(Color(1.0, 0.9, 0.64), 0.2))
	_box(beam, Vector3(-6.5, 0, 0), Vector3(12.0, 0.35, 1.1), _translucent(Color(1.0, 0.9, 0.64), 0.2))
	_anim("yaw", beam, {"speed": 0.55})
	_light(lh, Vector3(0, 7.6, 0), Color(1.0, 0.88, 0.62), 1.4, 13.0)
	_feature("lighthouse_beam")
	# Kelp, coral, driftwood and glass spires.
	var coral := _mat(Color(0.86, 0.42, 0.46), SurfaceKit.KIND_PLAIN, 0.8, 0.0, 0.18)
	var kelp := _mat(Color(0.18, 0.42, 0.32), SurfaceKit.KIND_FOLIAGE)
	var drift := _mat(Color(0.52, 0.44, 0.34), SurfaceKit.KIND_PLANKS)
	var glass := _mat(Color(0.42, 0.82, 0.9), SurfaceKit.KIND_CRYSTAL, 0.15, 0.1, 0.55)
	for i in 9:
		var a := float(i) / 9.0 * TAU + 0.25
		var r := 30.0 + _h(i, 3) * 24.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		match i % 3:
			0:
				for k in 4:
					var ka := float(k) / 4.0 * TAU
					var stalk := _cyl(root, Vector3(cos(ka) * 0.5, 0.9 + float(k % 2) * 0.3, sin(ka) * 0.5), 0.07, 1.8, kelp, Vector3(0.12 * sin(ka), 0, 0.12 * cos(ka)))
					_anim("sway", stalk, {"amp": 0.14, "rate": 1.2, "phase": float(i + k)})
			1:
				for k in 5:
					var ka := float(k) / 5.0 * TAU
					_cone(root, Vector3(cos(ka) * 0.4, 0.5, sin(ka) * 0.4), 0.16, 1.0 + float(k % 2) * 0.4, coral, Vector3(0.25 * sin(ka), 0, 0.25 * cos(ka)))
			2:
				_box(root, Vector3(0, 0.22, 0), Vector3(1.7, 0.24, 0.32), drift, Vector3(0, float(i), 0.12))
				_cone(root, Vector3(0.6, 0.95, 0.1), 0.34, 2.0, glass, Vector3(0.12, 0.4, -0.18), 5)
				_cone(root, Vector3(-0.4, 0.7, 0.2), 0.26, 1.4, glass, Vector3(-0.1, 1.2, 0.22), 5)
	# Five tide pools with floating pearls.
	var pool_spots := [Vector2(34.0, 28.0), Vector2(-32.0, 32.0), Vector2(44.0, -22.0), Vector2(-42.0, -22.0), Vector2(14.0, -42.0)]
	var pool_names := ["Moonpool of the East", "Drowned Garden Pool", "Wrecker's Tidepool", "Saltglass Pool", "Moon-Tide Mirror"]
	for i in pool_spots.size():
		var sp: Vector2 = pool_spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cyl(root, Vector3(0, 0.04, 0), 2.5, 0.08, water)
		for k in 9:
			var ka := float(k) / 9.0 * TAU
			var rock := _sphere(root, Vector3(cos(ka) * 2.45, 0.2, sin(ka) * 2.45), 0.38 + _h(i * 11 + k, 4) * 0.22, stone if k % 2 == 0 else dark_stone)
			rock.scale.y *= 0.72
		_cyl(root, Vector3(0, 0.3, 0), 0.45, 0.6, dark_stone, Vector3.ZERO, 0.7)
		var orb := _sphere(root, Vector3(0, 1.15, 0), 0.28, pearl)
		_anim("bob", orb, {"amp": 0.14, "rate": 1.5, "phase": float(i) * 1.2})
		_anim("pulse", orb, {"amp": 0.07, "rate": 2.4, "phase": float(i)})
		_torus(root, Vector3(0, 0.92, 0), 0.62, _translucent(Color(0.68, 0.95, 1.0), 0.3), Vector3(PI * 0.5, 0, 0))
		var light := _light(root, Vector3(0, 1.5, 0), aqua, 1.4, 8.0)
		_anim("flicker", light, {"rate": 2.2, "phase": float(i) * 0.8, "energy": 1.4})
		var site := _site(pool_names[i], sp.x, sp.y, 3.1, 36.0, aqua, 3.0)
		site["orb"] = orb
	_feature("tide_pools_pearls")
	_feature("kelp_coral_glass")
	_ambient(Color(0.6, 0.92, 1.0), {
		"amount": 30, "lifetime": 6.0, "radius": 34.0, "spread": 46.0,
		"direction": Vector3(0.3, 1.0, 0.0), "speed_min": 0.08, "speed_max": 0.36,
		"gravity": Vector3(0.0, 0.06, 0.0), "scale": 0.11, "turbulence": 1.4,
		"alpha": 0.72, "quad": "glow",
	})

func _trigger_tideglass(site: Dictionary, _index: int) -> void:
	_buff("haste", 0.2, 15.0, "Moon-Tide Grace")
	_buff("ward", 0.16, 15.0, "Moon-Tide Grace")
	_grant("tide_pearl", 1)
	_boon("Moon-Tide Pearl", 0, 16.0, 0.12)
	var orb: Node3D = site.get("orb")
	if orb != null and is_instance_valid(orb) and VFXKit.enabled():
		VFXKit.light_burst(self, orb.global_position, Color(0.7, 0.95, 1.0), 2.0, 7.0, 0.35)
	_toast("A moon-tide pearl dissolves into grace: Moon-Tide Grace! (+1 tide pearl)", 3.4)

func _update_tideglass(_delta: float) -> void:
	if _tide_sea != null and is_instance_valid(_tide_sea):
		_tide_sea.position.y = -0.72 + sin(_time * 0.35) * 0.32

# ---------------------------------------------------------------------------
# Whisperwood — Lantern Glades / Spore Blooms
# ---------------------------------------------------------------------------

func _build_whisperwood() -> void:
	var teal := Color(0.42, 0.97, 0.78)
	var bark := _mat(Color(0.16, 0.13, 0.10), SurfaceKit.KIND_ROCK)
	var leaf := _mat(Color(0.11, 0.31, 0.20), SurfaceKit.KIND_FOLIAGE, 0.9, 0.0, 0.08)
	var leaf2 := _mat(Color(0.17, 0.38, 0.28), SurfaceKit.KIND_FOLIAGE, 0.9, 0.0, 0.1)
	# Twelve towering ancient trees.
	for i in 12:
		var a := float(i) / 12.0 * TAU + _h(i, 1) * 0.35
		var r := 27.0 + _h(i, 2) * 27.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		var h := 8.5 + _h(i, 3) * 4.0
		var tr := 0.65 + _h(i, 4) * 0.55
		_cyl(root, Vector3(0, h * 0.5, 0), tr, h, bark, Vector3.ZERO, 0.56, 9)
		for k in 5:
			var ka := float(k) / 5.0 * TAU
			_cone(root, Vector3(cos(ka) * tr * 1.15, 0.55, sin(ka) * tr * 1.15), tr * 0.42, 1.3, bark, Vector3(0.25 * sin(ka), 0, -0.25 * cos(ka)), 6)
		for k in 4:
			var ka := float(k) / 4.0 * TAU + float(i)
			_sphere(root, Vector3(cos(ka) * tr * 1.9, h + 0.4 + float(k % 2) * 1.2, sin(ka) * tr * 1.9), tr * 2.5, leaf if k % 2 == 0 else leaf2)
		_sphere(root, Vector3(0, h + 2.0, 0), tr * 3.0, leaf2)
		_anim("sway", root, {"amp": 0.018, "rate": 0.55, "phase": float(i)})
	_feature("ancient_trees")
	# Four glowing mushroom groves.
	var groves := [Vector2(-28.0, -30.0), Vector2(34.0, 26.0), Vector2(-42.0, 16.0), Vector2(22.0, -44.0)]
	var grove_names := ["Mooncap Grove", "Sporelight Dell", "Elder Glade", "Whisper Bloom"]
	var stem := _mat(Color(0.82, 0.8, 0.68), SurfaceKit.KIND_PLAIN, 0.85)
	var cap_a := _glow(Color(0.3, 0.86, 0.78), 1.3)
	var cap_b := _glow(Color(0.56, 0.54, 0.98), 1.2)
	for i in groves.size():
		var gp: Vector2 = groves[i]
		var root := Node3D.new()
		root.position = Vector3(gp.x, _ground(gp.x, gp.y), gp.y)
		add_child(root)
		for k in 6:
			var ka := float(k) / 6.0 * TAU + float(i) * 0.6
			var gr := 1.1 + float(k % 2) * 0.75
			var mh := 0.75 + _h(i * 13 + k, 6) * 0.85
			var hx := cos(ka) * gr
			var hz := sin(ka) * gr
			_cyl(root, Vector3(hx, mh * 0.5, hz), 0.13, mh, stem, Vector3.ZERO, 0.7)
			var cap := _sphere(root, Vector3(hx, mh, hz), 0.42, cap_a if k % 2 == 0 else cap_b)
			cap.scale.y *= 0.55
		for k in 8:
			var fa := float(k) / 8.0 * TAU
			_cone(root, Vector3(cos(fa) * 2.5, 0.3, sin(fa) * 2.5), 0.22, 0.6, _mat(Color(0.2, 0.5, 0.3), SurfaceKit.KIND_FOLIAGE), Vector3(0.2 * cos(fa), 0, 0.2 * sin(fa)), 5)
		var bloom := _sphere(root, Vector3(0, 1.45, 0), 0.3, _glow(Color(0.72, 1.0, 0.86), 2.6))
		_anim("bob", bloom, {"amp": 0.16, "rate": 1.8, "phase": float(i) * 1.4})
		_anim("pulse", bloom, {"amp": 0.09, "rate": 2.4, "phase": float(i)})
		_cylinder_particles(root, Vector3(0, 0.4, 0), teal)
		var light := _light(root, Vector3(0, 1.7, 0), teal, 1.5, 8.5)
		_anim("flicker", light, {"rate": 1.9, "phase": float(i) * 1.1, "energy": 1.5})
		var site := _site(grove_names[i], gp.x, gp.y, 3.0, 38.0, teal, 3.0)
		site["bloom"] = bloom
	_feature("mushroom_groves")
	# Floating lantern orbs between the boughs.
	var lantern := _glow(Color(1.0, 0.83, 0.45), 2.2)
	for i in 8:
		var a := float(i) / 8.0 * TAU + 0.4
		var r := 25.0 + _h(i, 14) * 22.0
		var x := cos(a) * r
		var z := sin(a) * r
		var orb := _sphere(self, Vector3(x, _ground(x, z) + 3.2 + _h(i, 15) * 2.4, z), 0.2, lantern)
		_anim("bob", orb, {"amp": 0.45, "rate": 0.75, "phase": float(i) * 1.1})
		_anim("drift", orb, {"amp": 1.1, "rate": 0.4, "phase": float(i)})
	_feature("lantern_orbs")
	_ambient(Color(0.5, 1.0, 0.82), {
		"amount": 46, "lifetime": 7.0, "radius": 36.0, "spread": 42.0,
		"direction": Vector3(0.2, 1.0, 0.1), "speed_min": 0.08, "speed_max": 0.42,
		"gravity": Vector3(0.0, 0.08, 0.0), "scale": 0.12, "turbulence": 2.0,
		"alpha": 0.78, "quad": "glow",
	})

func _cylinder_particles(parent: Node3D, pos: Vector3, color: Color) -> void:
	if not VFXKit.enabled():
		return
	var p := VFXKit.ambient_emitter(parent, pos, color, {
		"amount": 14, "lifetime": 3.4, "radius": 1.7, "spread": 24.0,
		"direction": Vector3(0.0, 1.0, 0.0), "speed_min": 0.15, "speed_max": 0.55,
		"gravity": Vector3(0.0, 0.08, 0.0), "scale": 0.09, "turbulence": 1.4,
		"alpha": 0.8, "quad": "glow",
	})
	if p != null:
		p.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 8, 8))

func _trigger_whisperwood(site: Dictionary, index: int) -> void:
	_buff("ward", 0.2, 16.0, "Spore Veil")
	if index % 2 == 1:
		_buff("haste", 0.18, 14.0, "Fae Step")
	_grant("whisper_spore" if index % 2 == 0 else "fae_dew", 1)
	_boon("Spore Bloom", 0, 15.0, 0.11)
	var bloom: Node3D = site.get("bloom")
	if bloom != null and is_instance_valid(bloom) and VFXKit.enabled():
		VFXKit.light_burst(self, bloom.global_position, Color(0.6, 1.0, 0.86), 2.2, 7.5, 0.35)
	_toast("Spores burst in a glowing veil: Spore Veil%s! (+1 rare reagent)" % (" and Fae Step" if index % 2 == 1 else ""), 3.4)

# ---------------------------------------------------------------------------
# Greyspire — The Old Causeway / Signal Braziers
# ---------------------------------------------------------------------------

func _build_greyspire() -> void:
	var accent := Color(0.66, 0.80, 1.0)
	var stone := _mat(Color(0.36, 0.38, 0.42), SurfaceKit.KIND_MASONRY, 0.9)
	var dark := _mat(Color(0.22, 0.24, 0.28), SurfaceKit.KIND_MASONRY, 0.9)
	var iron := _mat(Color(0.17, 0.17, 0.20), SurfaceKit.KIND_METAL, 0.5, 0.5)
	var cloth := _mat(Color(0.22, 0.32, 0.56), SurfaceKit.KIND_CLOTH, 0.9)
	# Broken curtain walls around the causeway ring.
	for i in 9:
		var a := float(i) / 9.0 * TAU + 0.15
		var r := 43.0 + _h(i, 1) * 5.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		root.rotation.y = -a + PI * 0.5
		add_child(root)
		var w := 4.5 + _h(i, 2) * 2.5
		var h := 1.4 + _h(i, 3) * 2.4
		_box(root, Vector3(0, h * 0.5, 0), Vector3(w, h, 0.8), stone)
		_box(root, Vector3(w * 0.28, h + 0.45, 0), Vector3(w * 0.38, 0.9, 0.82), dark if i % 2 == 0 else stone)
		_box(root, Vector3(-w * 0.36, 0.35, 0.5), Vector3(0.9, 0.7, 0.7), dark, Vector3(0.2, 0.3, 0.1))
	_feature("ruined_curtain_walls")
	# Two ruined watchtowers.
	for ti in 2:
		var tx := 46.0 if ti == 0 else -44.0
		var tz := -18.0 if ti == 0 else -22.0
		var tower := Node3D.new()
		tower.position = Vector3(tx, _ground(tx, tz), tz)
		add_child(tower)
		_box(tower, Vector3(0, 2.7, 0), Vector3(3.4, 5.4, 3.4), stone)
		_box(tower, Vector3(0, 5.65, 0), Vector3(4.0, 0.5, 4.0), dark)
		for k in 4:
			var ang := float(k) * PI * 0.5
			_box(tower, Vector3(cos(ang) * 1.55, 6.3, sin(ang) * 1.55), Vector3(1.0, 0.9, 1.0), stone)
		_box(tower, Vector3(2.2, 1.2, 0.6), Vector3(1.6, 2.4, 1.8), dark, Vector3(0, 0.3, 0.12))
		_box(tower, Vector3(0.6, 3.0, 1.75), Vector3(0.8, 1.4, 0.15), _mat(Color(0.05, 0.06, 0.08), SurfaceKit.KIND_PLAIN))
	for bi in 6:
		var a := float(bi) / 6.0 * TAU + 0.55
		var r := 24.0 + float(bi % 2) * 8.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		_cyl(root, Vector3(0, 2.4, 0), 0.08, 4.8, iron)
		var banner := Node3D.new()
		banner.position = Vector3(0.52, 3.6, 0)
		root.add_child(banner)
		_box(banner, Vector3.ZERO, Vector3(1.0, 2.0, 0.06), cloth)
		_box(banner, Vector3(0, 0.1, 0.04), Vector3(0.3, 0.5, 0.03), _glow(accent, 1.1))
		_anim("sway", banner, {"amp": 0.2, "rate": 1.8, "phase": float(bi) * 0.9})
	_feature("banners_watchtowers")
	# Statues along the causeway.
	for si in 4:
		var a := float(si) / 4.0 * TAU + 0.55
		var r := 25.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		_box(root, Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 1.5), dark)
		_box(root, Vector3(0, 2.0, 0), Vector3(0.85, 2.3, 0.6), stone)
		_sphere(root, Vector3(0, 3.35, 0), 0.3, stone)
		_box(root, Vector3(0.72, 1.7, 0.1), Vector3(0.12, 3.4, 0.12), iron, Vector3(0, 0, 0.1))
	_feature("fallen_statues")
	# Four signal braziers.
	var spots := [Vector2(-30.0, -26.0), Vector2(32.0, -24.0), Vector2(-32.0, 30.0), Vector2(28.0, 32.0)]
	var names := ["West Signal Brazier", "Gate Signal Brazier", "Causeway Signal Brazier", "Keep Signal Brazier"]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cyl(root, Vector3(0, 0.5, 0), 0.95, 1.0, stone, Vector3.ZERO, 0.8, 8)
		_cyl(root, Vector3(0, 1.2, 0), 0.98, 0.42, iron, Vector3.ZERO, 1.25, 10)
		_sphere(root, Vector3(0, 1.36, 0), 0.52, _mat(Color(0.2, 0.13, 0.1), SurfaceKit.KIND_ROCK))
		var flame := _cone(root, Vector3(0, 1.9, 0), 0.55, 1.25, _glow(Color(1.0, 0.64, 0.28), 2.6), Vector3.ZERO, 8)
		flame.visible = false
		var light := _light(root, Vector3(0, 2.2, 0), Color(1.0, 0.64, 0.3), 0.0, 10.0)
		_torus(root, Vector3(0, 0.12, 0), 2.3, _mat(accent, SurfaceKit.KIND_RUNE_STONE, 0.6, 0.0, 0.5))
		var site := _site(names[i], sp.x, sp.y, 2.9, 45.0, Color(1.0, 0.68, 0.32), 3.1)
		site["flame"] = flame
		site["light"] = light
	_muster_cd = 0.0
	_ambient(Color(0.72, 0.82, 1.0), {
		"amount": 22, "lifetime": 6.0, "radius": 34.0, "spread": 42.0,
		"direction": Vector3(0.4, 0.6, 0.2), "speed_min": 0.2, "speed_max": 0.7,
		"gravity": Vector3(0.0, -0.02, 0.0), "scale": 0.1, "turbulence": 1.2,
		"alpha": 0.6, "quad": "glow",
	})

func _trigger_greyspire(_site: Dictionary, _index: int) -> void:
	_buff("power", 3.0, 22.0, "Standard's Resolve")
	_boon("Signal Brazier", 0, 16.0, 0.06)
	_toast("The signal brazier roars to life: Standard's Resolve! (+3 power)", 3.2)

func _update_greyspire(_delta: float) -> void:
	if _muster_cd > 0.0:
		_muster_cd = maxf(0.0, _muster_cd - _delta)
	var lit := 0
	for site in _sites:
		var flame: Node3D = site.get("flame")
		var light: OmniLight3D = site.get("light")
		var on := float(site.get("timer", 0.0)) > 0.0
		if flame != null and is_instance_valid(flame):
			flame.visible = on
			if on:
				flame.scale = Vector3(1.1 + 0.12 * sin(_time * 9.0), 1.25 + 0.22 * sin(_time * 11.0 + 1.0), 1.1 + 0.12 * cos(_time * 8.0))
		if light != null and is_instance_valid(light):
			light.light_energy = (1.75 + 0.3 * sin(_time * 8.0)) if on else 0.0
		if on:
			lit += 1
	if lit >= 3 and _muster_cd <= 0.0 and _player != null:
		_muster_cd = 72.0
		_trigger_count += 1
		_last_event = "Northwatch Muster"
		_buff("ward", 0.25, 24.0, "Northwatch Muster")
		_boon("Northwatch Muster", 40, 70.0, 0.22)
		_toast("Three signal fires blaze — the Northwatch answers the muster! (+40 gold)", 5.0)
		if VFXKit.enabled():
			VFXKit.ring_burst(self, _player.global_position + Vector3.UP * 0.2, Color(0.7, 0.84, 1.0), 5.0, 0.8, {"amount": 54})
			VFXKit.light_burst(self, _player.global_position + Vector3.UP, Color(0.7, 0.84, 1.0), 2.4, 10.0, 0.5)

# ---------------------------------------------------------------------------
# Cinder — Ember Caldera / Ember Vents
# ---------------------------------------------------------------------------

func _build_cinder() -> void:
	var orange := Color(1.0, 0.44, 0.19)
	var lava := _mat(Color(1.0, 0.38, 0.12), SurfaceKit.KIND_PLAIN, 0.4, 0.0, 2.2)
	var basalt := _mat(Color(0.13, 0.11, 0.12), SurfaceKit.KIND_ROCK, 0.9)
	var basalt2 := _mat(Color(0.19, 0.15, 0.14), SurfaceKit.KIND_ROCK, 0.9)
	var obsidian := _mat(Color(0.09, 0.07, 0.15), SurfaceKit.KIND_CRYSTAL, 0.15, 0.15, 0.25)
	var charred := _mat(Color(0.15, 0.11, 0.1), SurfaceKit.KIND_ROCK)
	# Glowing lava fissures.
	for i in 8:
		var a := float(i) / 8.0 * TAU + 0.3
		var r := 31.0 + _h(i, 1) * 22.0
		var x := cos(a) * r
		var z := sin(a) * r
		var strip := _box(self, Vector3(x, _ground(x, z) + 0.08, z), Vector3(0.7 + _h(i, 2) * 0.5, 0.12, 7.0 + _h(i, 3) * 5.0), lava, Vector3(0, a + 0.7, 0))
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_feature("lava_fissures")
	# Lava pools.
	for i in 3:
		var a := float(i) / 3.0 * TAU + 1.1
		var r := 36.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		var pool := _cyl(root, Vector3(0, 0.05, 0), 3.2 + float(i) * 0.5, 0.1, lava)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 9:
			var ka := float(k) / 9.0 * TAU
			_sphere(root, Vector3(cos(ka) * 3.4, 0.25, sin(ka) * 3.4), 0.5 + _h(i * 7 + k, 5) * 0.35, basalt).scale.y *= 0.75
	_feature("lava_pools")
	# Basalt columns, obsidian shards, charred trees.
	for i in 6:
		var a := float(i) / 6.0 * TAU + 0.75
		var r := 35.0 + float(i % 2) * 14.0
		var root := Node3D.new()
		var x := cos(a) * r
		var z := sin(a) * r
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		if i % 3 == 0:
			for k in 7:
				var ka := float(k) / 7.0 * TAU
				var cr := 0.9 + _h(i * 11 + k, 6) * 0.9
				var ch := 1.6 + _h(i * 13 + k, 7) * 2.8
				_cyl(root, Vector3(cos(ka) * 0.9, ch * 0.5, sin(ka) * 0.9), 0.5, ch, basalt if k % 2 == 0 else basalt2, Vector3.ZERO, 0.86, 6)
			_cyl(root, Vector3(0, 2.2, 0), 0.62, 4.4, basalt, Vector3.ZERO, 0.9, 6)
		elif i % 3 == 1:
			for k in 5:
				var ka := float(k) / 5.0 * TAU + 0.4
				_cone(root, Vector3(cos(ka) * 0.6, 0.9 + _h(i + k, 8) * 0.7, sin(ka) * 0.6), 0.34, 2.2 + _h(i + k, 9) * 1.4, obsidian, Vector3(0.25 * cos(ka), ka, 0.25 * sin(ka)), 5)
		else:
			_cyl(root, Vector3(0, 1.6, 0), 0.2, 3.2, charred, Vector3(0.12, 0, 0.1))
			_box(root, Vector3(0.55, 2.7, 0.1), Vector3(0.14, 1.9, 0.14), charred, Vector3(0, 0, -0.6))
			_box(root, Vector3(-0.5, 2.3, -0.15), Vector3(0.13, 1.6, 0.13), charred, Vector3(0.2, 0, 0.7))
			_box(root, Vector3(0.1, 2.5, -0.55), Vector3(0.12, 1.5, 0.12), charred, Vector3(-0.65, 0.4, 0.1))
	_feature("basalt_obsidian_charred_trees")
	# Four ember vents.
	var spots := [Vector2(-30.0, -28.0), Vector2(32.0, -30.0), Vector2(-36.0, 24.0), Vector2(28.0, 34.0)]
	var names := ["Ashfall Vent", "Glassfall Vent", "Warmstone Vent", "Furnace Vent"]
	var mats := ["cinder_slag", "ember_bloom", "cinder_slag", "obsidian_shard"]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cone(root, Vector3(0, 0.35, 0), 2.2, 0.7, basalt, Vector3.ZERO, 8)
		_torus(root, Vector3(0, 0.72, 0), 1.15, basalt2, Vector3.ZERO, 0.62)
		var bowl := _cyl(root, Vector3(0, 0.56, 0), 0.8, 0.12, lava)
		bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pillar := Node3D.new()
		pillar.position = Vector3(0, 0.6, 0)
		root.add_child(pillar)
		_cone(pillar, Vector3(0, 1.5, 0), 0.62, 3.0, _glow(Color(1.0, 0.5, 0.18), 3.0), Vector3.ZERO, 8)
		_sphere(pillar, Vector3(0, 0.3, 0), 0.72, _glow(Color(1.0, 0.72, 0.3), 2.4))
		pillar.scale = Vector3(1, 0.01, 1)
		pillar.visible = false
		var light := _light(root, Vector3(0, 1.8, 0), Color(1.0, 0.48, 0.2), 0.0, 11.0)
		var site := _site(names[i], sp.x, sp.y, 2.8, 40.0, orange, 3.1)
		site["pillar"] = pillar
		site["light"] = light
		site["erupt"] = 0.0
		site["mat"] = mats[i]
	_ambient(Color(1.0, 0.5, 0.2), {
		"amount": 46, "lifetime": 5.0, "radius": 36.0, "spread": 36.0,
		"direction": Vector3(0.1, 1.0, 0.1), "speed_min": 0.25, "speed_max": 0.95,
		"gravity": Vector3(0.05, 0.22, 0.0), "scale": 0.12, "turbulence": 1.8,
		"alpha": 0.8, "quad": "glow",
	})

func _trigger_cinder(site: Dictionary, _index: int) -> void:
	site["erupt"] = 2.0
	_buff("power", 4.0, 18.0, "Ember Surge")
	var mat := str(site.get("mat", "cinder_slag"))
	_grant(mat, 1)
	_boon("Ember Surge", 0, 18.0, 0.06)
	_toast("The vent erupts in a column of flame: Ember Surge! (+1 %s)" % mat.replace("_", " "), 3.4)

func _update_cinder(_delta: float) -> void:
	for site in _sites:
		var left := float(site.get("erupt", 0.0))
		if left <= 0.0:
			continue
		left = maxf(0.0, left - _delta)
		site["erupt"] = left
		var prog := 1.0 - left / 2.0
		var env := sin(prog * PI)
		var pillar: Node3D = site.get("pillar")
		if pillar != null and is_instance_valid(pillar):
			pillar.visible = left > 0.0
			pillar.scale = Vector3(1.0 + env * 0.25, maxf(0.01, env * 1.15), 1.0 + env * 0.25)
		var light: OmniLight3D = site.get("light")
		if light != null and is_instance_valid(light):
			light.light_energy = env * 3.2
		if left == 0.0:
			if pillar != null and is_instance_valid(pillar):
				pillar.visible = false
			if light != null and is_instance_valid(light):
				light.light_energy = 0.0

# ---------------------------------------------------------------------------
# Vault — Rootbound Ruins / Reliquary Glyphs
# ---------------------------------------------------------------------------

func _build_vault() -> void:
	var teal := Color(0.56, 0.92, 0.74)
	var stone := _mat(Color(0.36, 0.40, 0.38), SurfaceKit.KIND_MASONRY, 0.9)
	var mossy := _mat(Color(0.26, 0.35, 0.30), SurfaceKit.KIND_MASONRY, 0.9)
	var root := _mat(Color(0.30, 0.21, 0.14), SurfaceKit.KIND_ROCK)
	var water := _mat(Color(0.10, 0.34, 0.34), SurfaceKit.KIND_WATER, 0.1, 0.0, 0.25)
	var rune := _glow(Color(0.5, 0.98, 0.8), 2.2)
	# Colonnades of broken pillars.
	for row in 2:
		for i in 6:
			var x := -34.0 + float(i) * 7.0
			var z := -24.0 - float(row) * 5.0
			var root_node := Node3D.new()
			root_node.position = Vector3(x, _ground(x, z), z)
			add_child(root_node)
			var h := 2.2 + _h(row * 9 + i, 1) * 2.8
			_cyl(root_node, Vector3(0, 0.25, 0), 0.75, 0.5, stone, Vector3.ZERO, 0.9)
			_cyl(root_node, Vector3(0, 0.5 + h * 0.5, 0), 0.48, h, stone if i % 2 == 0 else mossy, Vector3.ZERO, 0.86)
			if i % 2 == 0:
				_box(root_node, Vector3(0, h + 0.65, 0), Vector3(1.3, 0.32, 1.3), stone)
				_cyl(root_node, Vector3(0.4, 0.7, 0.9), 0.24, 1.4, root, Vector3(0.6, 0.4, 0.3))
	_feature("colonnades_ruined_arches")
	# Ruined arches.
	var arch_spots := [Vector2(-12.0, 32.0), Vector2(36.0, -8.0), Vector2(-44.0, -2.0)]
	for i in arch_spots.size():
		var ap: Vector2 = arch_spots[i]
		var root_node := Node3D.new()
		root_node.position = Vector3(ap.x, _ground(ap.x, ap.y), ap.y)
		root_node.rotation.y = float(i) * 0.9
		add_child(root_node)
		_box(root_node, Vector3(-1.8, 2.0, 0), Vector3(0.9, 4.0, 0.9), mossy)
		_box(root_node, Vector3(1.8, 2.0, 0), Vector3(0.9, 4.0, 0.9), stone)
		_box(root_node, Vector3(0, 4.3, 0), Vector3(4.6, 0.6, 1.0), stone)
		_box(root_node, Vector3(0.9, 4.9, 0), Vector3(2.4, 0.5, 0.9), mossy, Vector3(0, 0, 0.08))
		_cyl(root_node, Vector3(2.2, 1.2, 0.5), 0.26, 2.4, root, Vector3(0.4, 0, 0.5))
		_cyl(root_node, Vector3(-1.0, 0.9, -0.3), 0.16, 1.8, root, Vector3(0.3, 0.4, -0.6))
	# Reflecting pools and monoliths.
	for i in 2:
		var a := float(i) * PI + 0.5
		var x := cos(a) * 34.0
		var z := sin(a) * 34.0
		var root_node := Node3D.new()
		root_node.position = Vector3(x, _ground(x, z), z)
		add_child(root_node)
		_cyl(root_node, Vector3(0, 0.04, 0), 3.0, 0.08, water)
		_torus(root_node, Vector3(0, 0.12, 0), 3.05, stone)
	for i in 5:
		var a := float(i) / 5.0 * TAU + 0.9
		var x := cos(a) * 40.0
		var z := sin(a) * 40.0
		var mono := _box(self, Vector3(x, _ground(x, z) + 2.2, z), Vector3(1.0, 4.4, 0.7), _mat(Color(0.24, 0.28, 0.29), SurfaceKit.KIND_RUNE_STONE, 0.8), Vector3(0.06 * sin(float(i)), a, 0.08 * cos(float(i))))
		_box(mono, Vector3(0, 0.15, 0.51), Vector3(0.5, 1.5, 0.04), rune)
	# Four rune daises.
	var spots := [Vector2(-30.0, -26.0), Vector2(32.0, -22.0), Vector2(-34.0, 30.0), Vector2(28.0, 32.0)]
	var names := ["Glyph of the Root", "Glyph of the Drowned", "Glyph of the Reliquary", "Glyph of the Acolyte"]
	var mats := ["reliquary_shard", "drowned_amber", "root_copper", "reliquary_shard"]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var root_node := Node3D.new()
		root_node.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root_node)
		_cyl(root_node, Vector3(0, 0.12, 0), 2.3, 0.24, _mat(Color(0.42, 0.46, 0.44), SurfaceKit.KIND_RUNE_STONE, 0.8))
		_cyl(root_node, Vector3(0, 0.28, 0), 1.6, 0.12, mossy, Vector3.ZERO, 0.94)
		for k in 6:
			var ka := float(k) / 6.0 * TAU
			_box(root_node, Vector3(cos(ka) * 1.85, 0.27, sin(ka) * 1.85), Vector3(0.34, 0.06, 0.14), rune, Vector3(0, -ka, 0))
		var ring_pivot := Node3D.new()
		ring_pivot.position = Vector3(0, 1.15, 0)
		root_node.add_child(ring_pivot)
		var ring := _torus(ring_pivot, Vector3.ZERO, 1.45, _mat(Color(0.5, 0.95, 0.78), SurfaceKit.KIND_RUNE_STONE, 0.5, 0.0, 1.4))
		_anim("spin", ring_pivot, {"speed": 0.7})
		var orb := _sphere(root_node, Vector3(0, 1.75, 0), 0.32, rune)
		_anim("bob", orb, {"amp": 0.18, "rate": 1.7, "phase": float(i) * 1.3})
		_anim("pulse", orb, {"amp": 0.08, "rate": 2.6, "phase": float(i)})
		var light := _light(root_node, Vector3(0, 1.8, 0), teal, 1.5, 9.0)
		_anim("flicker", light, {"rate": 2.0, "phase": float(i), "energy": 1.5})
		var site := _site(names[i], sp.x, sp.y, 2.9, 40.0, teal, 3.2)
		site["orb"] = orb
		site["mat"] = mats[i]
		_box(root_node, Vector3(0.2, 0.6, 1.2), Vector3(0.42, 0.08, 0.2), rune, Vector3(0, 0.4, 0))
	_feature("rune_daises")
	_feature("reflecting_pools_monoliths")
	_ambient(Color(0.58, 0.96, 0.76), {
		"amount": 34, "lifetime": 6.0, "radius": 34.0, "spread": 42.0,
		"direction": Vector3(0.1, 1.0, 0.1), "speed_min": 0.08, "speed_max": 0.4,
		"gravity": Vector3(0.0, 0.06, 0.0), "scale": 0.12, "turbulence": 1.6,
		"alpha": 0.74, "quad": "glow",
	})

func _trigger_vault(site: Dictionary, _index: int) -> void:
	_buff("ward", 0.22, 18.0, "Reliquary Ward")
	_buff("power", 2.5, 18.0, "Reliquary Edge")
	var mat := str(site.get("mat", "reliquary_shard"))
	_grant(mat, 1)
	_boon("Reliquary Glyph", 0, 17.0, 0.1)
	var orb: Node3D = site.get("orb")
	if orb != null and is_instance_valid(orb) and VFXKit.enabled():
		VFXKit.light_burst(self, orb.global_position, Color(0.56, 0.95, 0.78), 2.0, 7.5, 0.35)
	_toast("The glyph wakes beneath your feet: Reliquary Ward and Reliquary Edge! (+1 %s)" % mat.replace("_", " "), 3.4)

# ---------------------------------------------------------------------------
# Barrows — Cairn Fields / Barrow Wisps
# ---------------------------------------------------------------------------

func _build_barrows() -> void:
	var pale := Color(0.63, 0.87, 1.0)
	var earth := _mat(Color(0.24, 0.27, 0.24), SurfaceKit.KIND_EARTH, 0.95)
	var stone := _mat(Color(0.36, 0.39, 0.42), SurfaceKit.KIND_ROCK, 0.92)
	var dark := _mat(Color(0.18, 0.19, 0.22), SurfaceKit.KIND_ROCK, 0.92)
	var dead := _mat(Color(0.18, 0.15, 0.14), SurfaceKit.KIND_ROCK)
	var fog_mat := _translucent(Color(0.64, 0.74, 0.84), 0.13)
	var wisp := _glow(Color(0.72, 0.92, 1.0), 2.8)
	# Burial mounds.
	for i in 9:
		var a := float(i) / 9.0 * TAU + 0.22
		var r := 34.0 + _h(i, 2) * 20.0
		var x := cos(a) * r
		var z := sin(a) * r
		var mound := _sphere(self, Vector3(x, _ground(x, z) - 0.4, z), 3.1 + _h(i, 3) * 1.6, earth)
		mound.scale = Vector3(mound.scale.x, mound.scale.y * 0.42, mound.scale.z)
		if i % 2 == 0:
			_box(self, Vector3(x + 1.3, _ground(x + 1.3, z + 0.6) + 0.55, z + 0.6), Vector3(0.16, 1.5, 1.1), stone, Vector3(0.12, float(i), 0.09))
	_feature("burial_mounds_gravestones")
	# Cairns, dead trees and fog banks.
	for i in 8:
		var a := float(i) / 8.0 * TAU + 0.55
		var r := 29.0 + _h(i, 4) * 23.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		if i % 2 == 0:
			var stack_h := 1.6 + _h(i, 5) * 1.2
			for k in 4:
				var rr := 0.62 - float(k) * 0.11
				_sphere(root, Vector3(0.06 * float(k % 2), rr * 0.7 + float(k) * stack_h * 0.32, 0), rr, stone if k % 2 == 0 else dark)
		else:
			_cyl(root, Vector3(0, 1.5, 0), 0.22, 3.0, dead, Vector3(0.08, 0, 0.1))
			_box(root, Vector3(0.65, 2.6, 0.1), Vector3(0.13, 1.8, 0.13), dead, Vector3(0, 0, -0.7))
			_box(root, Vector3(-0.55, 2.3, -0.2), Vector3(0.12, 1.5, 0.12), dead, Vector3(0.2, 0, 0.8))
			_cyl(root, Vector3(0.1, 1.4, 0), 0.1, 0.9, dead, Vector3(0, 0.5, 0.9))
	for i in 7:
		var a := float(i) / 7.0 * TAU + 0.1
		var r := 27.0 + _h(i, 6) * 24.0
		var x := cos(a) * r
		var z := sin(a) * r
		var bank := _sphere(self, Vector3(x, _ground(x, z) + 1.4, z), 1.0, fog_mat)
		bank.scale = Vector3(13.0 + _h(i, 7) * 6.0, 1.8, 8.0 + _h(i, 8) * 4.0)
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_anim("fog", bank, {"speed": 0.035, "amp": 2.6, "rate": 0.16, "phase": float(i) * 1.4})
	_feature("fog_banks_cairns")
	# Five wisp shrines.
	var spots := [Vector2(-30.0, -24.0), Vector2(30.0, -28.0), Vector2(-34.0, 26.0), Vector2(26.0, 32.0), Vector2(2.0, -40.0)]
	var names := ["Wisp Shrine of the West Road", "Wisp Shrine of the Watch", "Wisp Shrine of the Mound", "Wisp Shrine of the Mourner", "Wisp Shrine of the King"]
	var mats := ["frost_moss", "grave_silver", "cairn_bone", "frost_moss", "grave_silver"]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cyl(root, Vector3(0, 0.2, 0), 1.9, 0.4, dark, Vector3.ZERO, 0.85)
		_box(root, Vector3(0, 0.95, -0.55), Vector3(0.95, 1.5, 0.3), stone, Vector3(-0.1, 0, 0))
		_torus(root, Vector3(0, 0.44, 0), 1.6, _mat(Color(0.5, 0.72, 0.9), SurfaceKit.KIND_RUNE_STONE, 0.6, 0.0, 0.85), Vector3.ZERO, 0.8)
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 1.85, 0)
		root.add_child(pivot)
		var orb := _sphere(pivot, Vector3(1.05, 0, 0), 0.26, wisp)
		_sphere(pivot, Vector3(1.32, 0.05, 0), 0.14, _translucent(Color(0.7, 0.9, 1.0), 0.4))
		_anim("spin", pivot, {"speed": 0.9 if i % 2 == 0 else -0.8, "phase": float(i)})
		_anim("bob", orb, {"amp": 0.1, "rate": 2.0, "phase": float(i)})
		_anim("pulse", orb, {"amp": 0.1, "rate": 3.0, "phase": float(i)})
		var light := _light(root, Vector3(0, 1.9, 0), pale, 1.45, 8.5)
		var site := _site(names[i], sp.x, sp.y, 2.9, 38.0, pale, 3.1)
		site["orb"] = orb
		site["light"] = light
		site["mat"] = mats[i]
	_ambient(Color(0.7, 0.86, 1.0), {
		"amount": 26, "lifetime": 6.5, "radius": 34.0, "spread": 46.0,
		"direction": Vector3(0.2, 1.0, 0.1), "speed_min": 0.06, "speed_max": 0.32,
		"gravity": Vector3(0.0, 0.05, 0.0), "scale": 0.1, "turbulence": 2.2,
		"alpha": 0.68, "quad": "glow",
	})

func _trigger_barrows(site: Dictionary, _index: int) -> void:
	_buff("haste", 0.18, 16.0, "Wisp's Favor")
	_buff("ward", 0.18, 16.0, "Wisp's Favor")
	var mat := str(site.get("mat", "frost_moss"))
	_grant(mat, 1)
	_boon("Barrow Wisp", 0, 17.0, 0.1)
	_toast("A barrow wisp circles you: Wisp's Favor! (+1 %s)" % mat.replace("_", " "), 3.4)

func _update_barrows(_delta: float) -> void:
	for site in _sites:
		var on := float(site.get("timer", 0.0)) <= 0.0
		var orb: Node3D = site.get("orb")
		if orb != null and is_instance_valid(orb):
			orb.visible = on
		var light: OmniLight3D = site.get("light")
		if light != null and is_instance_valid(light):
			light.light_energy = (1.45 + 0.25 * sin(_time * 2.2)) if on else 0.0

# ---------------------------------------------------------------------------
# Frostspine — Glacier Pass / Thermal Springs & Glacier Ice
# ---------------------------------------------------------------------------

func _build_frostspine() -> void:
	var cyan := Color(0.64, 0.9, 1.0)
	var snow := _mat(Color(0.9, 0.94, 0.97), SurfaceKit.KIND_PLAIN, 0.85, 0.0, 0.03)
	var snow_rock := _mat(Color(0.55, 0.63, 0.7), SurfaceKit.KIND_ROCK, 0.9)
	var spring_water := _mat(Color(0.18, 0.68, 0.66), SurfaceKit.KIND_WATER, 0.12, 0.0, 0.45)
	var ice := _mat(Color(0.6, 0.88, 0.98), SurfaceKit.KIND_CRYSTAL, 0.12, 0.1, 0.75)
	var ice_bright := _glow(Color(0.7, 0.94, 1.0), 1.8)
	var steam := _translucent(Color(0.92, 0.97, 1.0), 0.24)
	# Snowdrifts, frozen pines and ice spires.
	for i in 10:
		var a := float(i) / 10.0 * TAU + 0.18
		var r := 30.0 + _h(i, 1) * 24.0
		var x := cos(a) * r
		var z := sin(a) * r
		var drift := _sphere(self, Vector3(x, _ground(x, z) + 0.1, z), 2.4 + _h(i, 2) * 1.6, snow)
		drift.scale = Vector3(drift.scale.x, drift.scale.y * 0.32, drift.scale.z)
	_feature("snowdrifts_ice_spires")
	for i in 10:
		var a := float(i) / 10.0 * TAU + 0.46
		var r := 26.0 + _h(i, 3) * 26.0
		var x := cos(a) * r
		var z := sin(a) * r
		_pine(self, Vector3(x, _ground(x, z), z), 4.2 + _h(i, 4) * 2.4, true)
	for i in 4:
		var a := float(i) / 4.0 * TAU + 0.85
		var r := 36.0 + float(i % 2) * 12.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		for k in 5:
			var ka := float(k) / 5.0 * TAU
			_cone(root, Vector3(cos(ka) * 0.55, 1.3 + _h(i + k, 5) * 1.2, sin(ka) * 0.55), 0.42, 2.6 + _h(i * 3 + k, 6) * 1.8, ice, Vector3(0.22 * cos(ka), ka, 0.22 * sin(ka)), 5)
		_cone(root, Vector3(0, 2.1, 0), 0.55, 4.2, ice, Vector3.ZERO, 5)
	# Warm thermal springs (primary sites).
	var spring_spots := [Vector2(-30.0, -26.0), Vector2(32.0, 26.0), Vector2(-6.0, 38.0)]
	var spring_names := ["Blueglass Hot Spring", "High Refuge Spring", "Snow Lotus Pool"]
	for i in spring_spots.size():
		var sp: Vector2 = spring_spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cyl(root, Vector3(0, 0.03, 0), 2.9, 0.07, spring_water)
		for k in 11:
			var ka := float(k) / 11.0 * TAU
			var rim := _sphere(root, Vector3(cos(ka) * 2.85, 0.2, sin(ka) * 2.85), 0.46 + _h(i * 17 + k, 7) * 0.22, snow_rock if k % 2 == 0 else snow)
			rim.scale.y *= 0.7
		for k in 4:
			var ka := float(k) / 4.0 * TAU + float(i) * 0.5
			var puff := _sphere(root, Vector3(cos(ka) * 0.9, 1.3 + float(k % 2) * 0.6, sin(ka) * 0.9), 0.85, steam)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_anim("drift", puff, {"amp": 0.55, "rate": 0.45, "phase": float(i * 3 + k) * 1.1})
		var glow_orb := _sphere(root, Vector3(0, 0.65, 0), 0.3, _glow(Color(0.6, 0.98, 0.9), 1.6))
		_anim("bob", glow_orb, {"amp": 0.12, "rate": 1.4, "phase": float(i)})
		var light := _light(root, Vector3(0, 1.6, 0), Color(0.95, 0.88, 0.74), 1.5, 9.0)
		_anim("flicker", light, {"rate": 1.6, "phase": float(i) * 1.2, "energy": 1.5})
		var site := _site(spring_names[i], sp.x, sp.y, 3.3, 46.0, Color(0.66, 0.96, 0.9), 3.2)
		site["kind"] = "spring"
		site["light"] = light
	_feature("thermal_springs")
	# Glacier ice patches (short cooldown glide boosts).
	var ice_spots := [Vector2(34.0, -26.0), Vector2(-34.0, 24.0), Vector2(10.0, -38.0), Vector2(42.0, 4.0)]
	var ice_names := ["Glacier Run I", "Glacier Run II", "Glacier Run III", "Glacier Run IV"]
	for i in ice_spots.size():
		var sp: Vector2 = ice_spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		var sheen := _cyl(root, Vector3(0, 0.05, 0), 2.6, 0.1, _mat(Color(0.62, 0.9, 1.0), SurfaceKit.KIND_CRYSTAL, 0.1, 0.15, 0.5))
		sheen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 4:
			var ka := float(k) / 4.0 * TAU + float(i)
			_cone(root, Vector3(cos(ka) * 2.25, 0.4, sin(ka) * 2.25), 0.28, 0.9, ice, Vector3(0.35 * sin(ka), ka, -0.35 * cos(ka)), 5)
		var shard := _cone(root, Vector3(0, 0.95, 0), 0.24, 1.6, ice_bright, Vector3(0, float(i), 0.12), 5)
		_anim("bob", shard, {"amp": 0.12, "rate": 1.8, "phase": float(i)})
		var light := _light(root, Vector3(0, 1.2, 0), cyan, 1.0, 7.5)
		_anim("flicker", light, {"rate": 2.6, "phase": float(i) * 0.9, "energy": 1.0})
		var site := _site(ice_names[i], sp.x, sp.y, 2.7, 18.0, cyan, 2.8)
		site["kind"] = "ice"
		site["light"] = light
	_feature("glacier_ice_patches")
	_ambient(Color(0.95, 0.97, 1.0), {
		"amount": 60, "lifetime": 7.0, "radius": 38.0, "spread": 60.0,
		"direction": Vector3(0.15, -1.0, 0.1), "speed_min": 0.35, "speed_max": 1.0,
		"gravity": Vector3(0.0, -0.6, 0.0), "scale": 0.12, "turbulence": 1.2,
		"alpha": 0.8, "quad": "soft",
	})

func _trigger_frostspine(site: Dictionary, _index: int) -> void:
	if str(site.get("kind", "spring")) == "ice":
		_buff("haste", 0.28, 12.0, "Glacier Glide")
		_boon("Glacier Glide", 0, 10.0, 0.03)
		_toast("You catch the glassy sheen: Glacier Glide! (+28% speed for 12s)", 3.0)
	else:
		_buff("ward", 0.25, 24.0, "Warmth of the Deep")
		_boon("Warmth of the Deep", 0, 22.0, 0.24)
		_toast("Steam curls around you: Warmth of the Deep restores and wards you.", 3.4)

func _update_frostspine(_delta: float) -> void:
	pass

# ---------------------------------------------------------------------------
# Sunscar — Glass Dunes / Oasis & Sunstrider
# ---------------------------------------------------------------------------

func _build_sunscar() -> void:
	var amber := Color(1.0, 0.69, 0.34)
	var sand := _mat(Color(0.72, 0.5, 0.3), SurfaceKit.KIND_ROCK, 0.92)
	var sandstone := _mat(Color(0.74, 0.56, 0.34), SurfaceKit.KIND_MASONRY, 0.9)
	var cactus := _mat(Color(0.26, 0.45, 0.28), SurfaceKit.KIND_FOLIAGE, 0.85)
	var palm_leaf := _mat(Color(0.22, 0.5, 0.26), SurfaceKit.KIND_FOLIAGE, 0.85, 0.0, 0.04)
	var trunk := _mat(Color(0.42, 0.31, 0.19), SurfaceKit.KIND_PLANKS, 0.9)
	var water := _mat(Color(0.14, 0.58, 0.68), SurfaceKit.KIND_WATER, 0.1, 0.0, 0.35)
	var bone := _mat(Color(0.88, 0.85, 0.76), SurfaceKit.KIND_PLAIN, 0.8)
	var gold := _glow(Color(1.0, 0.72, 0.32), 2.3)
	var glass_a := _mat(Color(0.95, 0.72, 0.32), SurfaceKit.KIND_CRYSTAL, 0.14, 0.1, 0.6)
	var glass_b := _mat(Color(0.4, 0.82, 0.86), SurfaceKit.KIND_CRYSTAL, 0.14, 0.1, 0.55)
	# Sandstone pillars and the Sun Gate pylons.
	for i in 9:
		var a := float(i) / 9.0 * TAU + 0.32
		var r := 31.0 + _h(i, 1) * 22.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		var h := 1.6 + _h(i, 2) * 3.4
		_cyl(root, Vector3(0, h * 0.5, 0), 0.55 + _h(i, 3) * 0.35, h, sandstone, Vector3(0.04 * sin(float(i)), a, 0.04 * cos(float(i))), 0.72, 8)
		_cone(root, Vector3(0, h + 0.3, 0), 0.62, 0.7, sand, Vector3.ZERO, 8)
		if i % 3 == 0:
			_box(root, Vector3(0.9, 0.35, 0.2), Vector3(1.4, 0.5, 0.9), sand, Vector3(0, float(i), 0.15))
	var gate := Node3D.new()
	gate.position = Vector3(62.0, _ground(62.0, 14.0), 14.0)
	add_child(gate)
	for gi in 2:
		var gx := -1.7 + float(gi) * 3.4
		_box(gate, Vector3(gx, 2.8, 0), Vector3(1.1, 5.6, 1.1), sandstone)
		_box(gate, Vector3(gx, 5.75, 0), Vector3(1.5, 0.5, 1.5), sand)
		_cone(gate, Vector3(gx, 6.7, 0), 0.42, 1.5, gold, Vector3.ZERO, 6)
		_box(gate, Vector3(gx * 0.45, 4.9, 0), Vector3(1.0, 0.35, 0.9), gold)
	_feature("sandstone_pillars_sun_gate")
	# Cacti, glass shards and caravan bones.
	for i in 8:
		var a := float(i) / 8.0 * TAU + 0.9
		var r := 26.0 + _h(i, 5) * 24.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		match i % 3:
			0:
				_cyl(root, Vector3(0, 1.2, 0), 0.24, 2.4, cactus, Vector3.ZERO, 0.82, 8)
				_cyl(root, Vector3(0.55, 1.45, 0), 0.15, 1.1, cactus)
				_cyl(root, Vector3(0.8, 1.95, 0), 0.15, 0.9, cactus)
				_cyl(root, Vector3(-0.5, 1.1, 0), 0.14, 0.9, cactus)
				_cyl(root, Vector3(-0.72, 1.45, 0), 0.14, 0.7, cactus)
			1:
				for k in 4:
					var ka := float(k) / 4.0 * TAU

					_cone(root, Vector3(cos(ka) * 0.4, 0.9, sin(ka) * 0.4), 0.3, 1.8 + _h(i + k, 6) * 0.9, glass_a if k % 2 == 0 else glass_b, Vector3(0.25 * cos(ka), ka, 0.25 * sin(ka)), 5)
			2:
				_box(root, Vector3(0, 0.22, 0), Vector3(1.5, 0.18, 0.22), bone, Vector3(0, float(i), 0.08))
				_sphere(root, Vector3(0.8, 0.28, 0.1), 0.2, bone)
				_box(root, Vector3(-0.3, 0.16, 0.5), Vector3(0.9, 0.14, 0.16), bone, Vector3(0, float(i) + 0.7, 0.05))
	_feature("cacti_glass_shards_bones")
	# Two oases (primary sites).
	var oasis_spots := [Vector2(37.0, 46.0), Vector2(-35.0, -24.0)]
	var oasis_names := ["The Red Oasis", "The Hidden Oasis"]
	for i in oasis_spots.size():
		var sp: Vector2 = oasis_spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cyl(root, Vector3(0, 0.05, 0), 3.3, 0.1, water)
		for k in 10:
			var ka := float(k) / 10.0 * TAU
			var rock := _sphere(root, Vector3(cos(ka) * 3.4, 0.22, sin(ka) * 3.4), 0.42 + _h(i * 19 + k, 7) * 0.26, sand if k % 2 == 0 else sandstone)
			rock.scale.y *= 0.72
		for k in 3:
			var ka := float(k) / 3.0 * TAU + float(i) * 0.8 + 0.4
			var px := cos(ka) * 2.7
			var pz := sin(ka) * 2.7
			var palm := Node3D.new()
			palm.position = Vector3(px, 0, pz)
			root.add_child(palm)
			_cyl(palm, Vector3(cos(ka) * 0.35, 1.8, sin(ka) * 0.35), 0.17, 3.6, trunk, Vector3(sin(ka) * 0.18, 0, -cos(ka) * 0.18), 0.7, 7)
			var crown := Node3D.new()
			crown.position = Vector3(cos(ka) * 0.7, 3.65, sin(ka) * 0.7)
			palm.add_child(crown)
			for li in 6:
				var la := float(li) / 6.0 * TAU
				var leaf := _box(crown, Vector3(cos(la) * 0.95, -0.1, sin(la) * 0.95), Vector3(1.6, 0.06, 0.44), palm_leaf, Vector3(0, -la, -0.35))
				_anim("sway", leaf, {"amp": 0.08, "rate": 1.4, "phase": float(i + li)})
			_sphere(crown, Vector3(0, -0.02, 0), 0.22, _mat(Color(0.5, 0.34, 0.16), SurfaceKit.KIND_PLAIN))
		var orb := _sphere(root, Vector3(0, 1.1, 0), 0.26, _glow(Color(0.6, 0.95, 1.0), 2.2))
		_anim("bob", orb, {"amp": 0.14, "rate": 1.5, "phase": float(i)})
		_anim("pulse", orb, {"amp": 0.08, "rate": 2.4, "phase": float(i)})
		var light := _light(root, Vector3(0, 1.8, 0), Color(0.55, 0.9, 1.0), 1.45, 9.0)
		_anim("flicker", light, {"rate": 1.8, "phase": float(i), "energy": 1.45})
		var site := _site(oasis_names[i], sp.x, sp.y, 3.7, 45.0, Color(0.55, 0.92, 1.0), 3.4)
		site["kind"] = "oasis"
		site["orb"] = orb
	_feature("oases_palms")
	# Four sun dune crests (Sunstrider).
	var crest_spots := [Vector2(30.0, -32.0), Vector2(-34.0, 24.0), Vector2(12.0, -42.0), Vector2(-10.0, 44.0)]
	var crest_names := ["Sun Dune Crest I", "Sun Dune Crest II", "Sun Dune Crest III", "Sun Dune Crest IV"]
	for i in crest_spots.size():
		var sp: Vector2 = crest_spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_torus(root, Vector3(0, 0.14, 0), 2.3, _mat(Color(1.0, 0.74, 0.36), SurfaceKit.KIND_ROCK, 0.6, 0.0, 0.85))
		for k in 4:
			var ka := float(k) / 4.0 * TAU + 0.78
			_cyl(root, Vector3(cos(ka) * 2.6, 0.85, sin(ka) * 2.6), 0.24, 1.7, sandstone, Vector3(0, ka, 0.12), 0.6, 6)
		var sun := _sphere(root, Vector3(0, 2.1, 0), 0.42, gold)
		_anim("bob", sun, {"amp": 0.22, "rate": 1.4, "phase": float(i)})
		_anim("pulse", sun, {"amp": 0.07, "rate": 2.2, "phase": float(i)})
		var halo := _torus(root, Vector3(0, 2.1, 0), 0.8, _mat(Color(1.0, 0.78, 0.4), SurfaceKit.KIND_RUNE_STONE, 0.5, 0.0, 1.1), Vector3(PI * 0.5, 0, 0), 0.86)
		_anim("spin", halo, {"speed": 0.8})
		var light := _light(root, Vector3(0, 2.2, 0), amber, 1.45, 9.0)
		_anim("flicker", light, {"rate": 2.0, "phase": float(i) * 1.3, "energy": 1.45})
		var site := _site(crest_names[i], sp.x, sp.y, 2.9, 30.0, amber, 3.2)
		site["kind"] = "crest"
		site["orb"] = sun
	_feature("sun_dune_crests")
	_ambient(Color(1.0, 0.78, 0.46), {
		"amount": 40, "lifetime": 5.5, "radius": 34.0, "spread": 50.0,
		"direction": Vector3(0.8, 0.35, 0.2), "speed_min": 0.3, "speed_max": 1.1,
		"gravity": Vector3(0.02, -0.02, 0.0), "scale": 0.12, "turbulence": 1.2,
		"alpha": 0.62, "quad": "glow",
	})

func _trigger_sunscar(site: Dictionary, _index: int) -> void:
	if str(site.get("kind", "oasis")) == "oasis":
		_buff("haste", 0.18, 16.0, "Oasis Breeze")
		_boon("Oasis Breeze", 0, 16.0, 0.2)
		_toast("Cool palm shade and water restore you: Oasis Breeze!", 3.2)
	else:
		_buff("haste", 0.22, 14.0, "Sunstrider")
		_buff("power", 2.0, 14.0, "Sunstrider")
		_boon("Sunstrider", 0, 13.0, 0.03)
		_toast("Sunlight races along your limbs: Sunstrider! (+speed, +2 power)", 3.2)

func _update_sunscar(_delta: float) -> void:
	pass

# ---------------------------------------------------------------------------
# Skyhold — Floating Isles / Wind Currents
# ---------------------------------------------------------------------------

func _build_skyhold() -> void:
	var sky := Color(0.66, 0.87, 1.0)
	var rock := _mat(Color(0.4, 0.47, 0.5), SurfaceKit.KIND_ROCK, 0.9)
	var grass := _mat(Color(0.32, 0.52, 0.44), SurfaceKit.KIND_FOLIAGE, 0.9)
	var crystal := _mat(Color(0.66, 0.9, 1.0), SurfaceKit.KIND_CRYSTAL, 0.15, 0.1, 0.7)
	var stone := _mat(Color(0.5, 0.55, 0.6), SurfaceKit.KIND_MASONRY, 0.88)
	var cloud := _translucent(Color(0.92, 0.96, 1.0), 0.24)
	var wind := _translucent(Color(0.74, 0.92, 1.0), 0.18)
	var bright := _glow(Color(0.76, 0.95, 1.0), 2.5)
	# Twelve floating isles.
	for i in 12:
		var a := float(i) / 12.0 * TAU + _h(i, 1) * 0.3
		var r := 26.0 + _h(i, 2) * 32.0
		var x := cos(a) * r
		var z := sin(a) * r
		var y := _ground(x, z) + 4.5 + _h(i, 3) * 6.5
		var isle := Node3D.new()
		isle.position = Vector3(x, y, z)
		add_child(isle)
		var sz := 1.8 + _h(i, 4) * 1.8
		_cyl(isle, Vector3(0, 0.0, 0), sz, 0.7, grass if i % 2 == 0 else rock, Vector3.ZERO, 0.92, 9)
		_cone(isle, Vector3(0, -1.55, 0), sz * 0.9, 2.8, rock, Vector3(PI, 0, 0), 9)
		if i % 3 == 0:
			_cone(isle, Vector3(0.2, 1.4, 0.1), 0.34, 2.2, crystal, Vector3(0.1, float(i), -0.12), 5)
		elif i % 3 == 1:
			_tree(isle, Vector3(0, 0.3, 0), 1.5, 0.14, Color(0.22, 0.46, 0.36), 0.04)
		else:
			_cyl(isle, Vector3(0.2, 0.9, 0), 0.3, 1.8, stone, Vector3(0.1, 0, 0.06), 0.6, 6)
		_anim("bob", isle, {"amp": 0.35 + _h(i, 5) * 0.25, "rate": 0.5 + _h(i, 6) * 0.4, "phase": float(i) * 1.1})
	_feature("floating_isles")
	# Drifting cloud banks.
	for i in 7:
		var a := float(i) / 7.0 * TAU + 0.4
		var r := 28.0 + _h(i, 7) * 24.0
		var x := cos(a) * r
		var z := sin(a) * r
		var base_y := _ground(x, z) + 8.5 + _h(i, 8) * 5.0
		var bank := Node3D.new()
		bank.position = Vector3(x, base_y, z)
		add_child(bank)
		for k in 3:
			var puff := _sphere(bank, Vector3(float(k - 1) * 2.4, 0.3 * float(k % 2), 0.4 * float((k + 1) % 2)), 1.0, cloud)
			puff.scale = Vector3(5.0 + _h(i + k, 9) * 2.4, 1.5, 3.4)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_anim("drift", bank, {"amp": 3.4, "rate": 0.07, "phase": float(i) * 1.6})
	_feature("cloud_banks")
	# Four wind-current rings.
	var spots := [Vector2(-28.0, -28.0), Vector2(32.0, -24.0), Vector2(-32.0, 28.0), Vector2(26.0, 32.0)]
	var names := ["West Wind Current", "Storm Wind Current", "High Wind Current", "Aether Wind Current"]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cyl(root, Vector3(0, 0.14, 0), 2.3, 0.28, stone, Vector3.ZERO, 0.94, 12)
		for k in 6:
			var ka := float(k) / 6.0 * TAU
			_box(root, Vector3(cos(ka) * 1.9, 0.31, sin(ka) * 1.9), Vector3(0.34, 0.06, 0.16), _mat(sky, SurfaceKit.KIND_RUNE_STONE, 0.5, 0.0, 1.2), Vector3(0, -ka, 0))
		var rings := Node3D.new()
		rings.position = Vector3(0, 1.75, 0)
		root.add_child(rings)
		var r1 := _torus(rings, Vector3.ZERO, 1.65, _mat(Color(0.62, 0.9, 1.0), SurfaceKit.KIND_RUNE_STONE, 0.4, 0.0, 1.5), Vector3(PI * 0.5, 0, 0))
		_anim("spin", r1, {"speed": 0.9})
		var r2 := _torus(rings, Vector3.ZERO, 1.25, _mat(Color(0.78, 0.96, 1.0), SurfaceKit.KIND_RUNE_STONE, 0.4, 0.0, 1.4), Vector3(0, 0, PI * 0.5))
		var r2_pivot := Node3D.new()
		r2_pivot.position = Vector3(0, 1.75, 0)
		r2.reparent(r2_pivot)
		root.add_child(r2_pivot)
		_anim("spin", r2_pivot, {"speed": -1.25})
		var r3 := _torus(rings, Vector3.ZERO, 0.95, _translucent(Color(0.7, 0.92, 1.0), 0.4), Vector3.ZERO)
		_anim("spin", r3, {"speed": 1.8})
		var column := _cyl(root, Vector3(0, 2.8, 0), 0.95, 5.2, wind)
		column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_anim("pulse", column, {"amp": 0.06, "rate": 1.6, "phase": float(i)})
		var core := _sphere(root, Vector3(0, 1.75, 0), 0.3, bright)
		_anim("pulse", core, {"amp": 0.16, "rate": 3.0, "phase": float(i)})
		var light := _light(root, Vector3(0, 2.0, 0), sky, 1.5, 9.5)
		_anim("flicker", light, {"rate": 2.4, "phase": float(i), "energy": 1.5})
		var site := _site(names[i], sp.x, sp.y, 2.9, 7.0, sky, 3.3)
		site["core"] = core
	_feature("wind_current_rings")
	_bolt_cd = 7.0
	_ambient(Color(0.86, 0.96, 1.0), {
		"amount": 48, "lifetime": 5.5, "radius": 38.0, "spread": 60.0,
		"direction": Vector3(1.0, 0.1, 0.25), "speed_min": 1.2, "speed_max": 3.0,
		"gravity": Vector3(0.0, 0.0, 0.0), "scale": 0.12, "turbulence": 1.6,
		"alpha": 0.66, "quad": "glow",
	})

func _trigger_skyhold(site: Dictionary, _index: int) -> void:
	_buff("haste", 0.22, 12.0, "Skybound")
	if _player != null:
		_player.velocity.y = maxf(_player.velocity.y, 12.5)
	_boon("Skybound", 0, 14.0, 0.03)
	var core: Node3D = site.get("core")
	if core != null and is_instance_valid(core) and VFXKit.enabled():
		VFXKit.light_burst(self, core.global_position, Color(0.72, 0.92, 1.0), 2.4, 9.0, 0.4)
		VFXKit.ring_burst(self, core.global_position, Color(0.74, 0.94, 1.0), 3.0, 0.5, {"amount": 36, "scale": 1.1})
	_toast("The wind current catches you: Skybound! You leap on the gale.", 3.2)

func _update_skyhold(delta: float) -> void:
	_bolt_cd -= delta
	if _bolt_cd <= 0.0:
		_bolt_cd = 6.5 + fmod(_time * 3.7, 5.5)
		var a := _time * 1.9
		var r := 16.0 + fmod(_time * 7.3, 38.0)
		var bx := cos(a) * r
		var bz := sin(a) * r
		var pos := Vector3(bx, _ground(bx, bz) + 12.0, bz)
		if VFXKit.enabled():
			VFXKit.flash(self, pos, Color(0.82, 0.93, 1.0), 7.0, 0.24)
			VFXKit.light_burst(self, pos, Color(0.8, 0.92, 1.0), 3.2, 18.0, 0.28)

# ---------------------------------------------------------------------------
# Crown — Blackglass Reach / Void Rifts
# ---------------------------------------------------------------------------

func _build_crown() -> void:
	var violet := Color(0.77, 0.53, 1.0)
	var obsidian := _mat(Color(0.1, 0.08, 0.17), SurfaceKit.KIND_CRYSTAL, 0.18, 0.25, 0.22)
	var obsidian2 := _mat(Color(0.15, 0.12, 0.24), SurfaceKit.KIND_ROCK, 0.3, 0.15, 0.12)
	var void_crystal := _mat(Color(0.46, 0.28, 0.72), SurfaceKit.KIND_CRYSTAL, 0.14, 0.15, 0.75)
	var crack := _mat(Color(0.72, 0.46, 1.0), SurfaceKit.KIND_PLAIN, 0.4, 0.0, 2.4)
	var core_mat := _glow(Color(0.84, 0.64, 1.0), 2.8)
	var halo_mat := _translucent(Color(0.66, 0.46, 1.0), 0.2)
	# Twelve floating tilted obsidian monoliths.
	for i in 12:
		var a := float(i) / 12.0 * TAU + _h(i, 1) * 0.26
		var r := 26.0 + _h(i, 2) * 32.0
		var x := cos(a) * r
		var z := sin(a) * r
		var y := _ground(x, z) + 3.6 + _h(i, 3) * 4.5
		var mono := Node3D.new()
		mono.position = Vector3(x, y, z)
		mono.rotation = Vector3(0.1 + _h(i, 4) * 0.25, a + _h(i, 5), -0.1 - _h(i, 6) * 0.22)
		add_child(mono)
		var h := 4.2 + _h(i, 7) * 3.2
		var shard := _box(mono, Vector3.ZERO, Vector3(1.05, h, 0.7), obsidian)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box(mono, Vector3(0, 0.1, 0.37), Vector3(0.28, h * 0.62, 0.04), crack)
		_anim("bob", mono, {"amp": 0.4 + _h(i, 8) * 0.25, "rate": 0.55 + _h(i, 9) * 0.45, "phase": float(i) * 1.2})
	_feature("floating_monoliths")
	# Void crystal clusters, floating debris and ground cracks.
	for i in 5:
		var a := float(i) / 5.0 * TAU + 0.74
		var r := 34.0 + float(i % 2) * 12.0
		var x := cos(a) * r
		var z := sin(a) * r
		var root := Node3D.new()
		root.position = Vector3(x, _ground(x, z), z)
		add_child(root)
		for k in 5:
			var ka := float(k) / 5.0 * TAU
			_cone(root, Vector3(cos(ka) * 0.55, 1.0, sin(ka) * 0.55), 0.34, 2.0 + _h(i * 7 + k, 10) * 1.3, void_crystal, Vector3(0.24 * cos(ka), ka, 0.24 * sin(ka)), 5)
		_cone(root, Vector3(0, 1.7, 0), 0.42, 3.4, void_crystal, Vector3.ZERO, 5)
	for i in 9:
		var a := float(i) / 9.0 * TAU + 0.25
		var r := 30.0 + _h(i, 11) * 22.0
		var x := cos(a) * r
		var z := sin(a) * r
		var strip := _box(self, Vector3(x, _ground(x, z) + 0.07, z), Vector3(0.45, 0.08, 5.5 + _h(i, 12) * 4.0), crack, Vector3(0, a + 0.5, 0))
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 10:
		var a := float(i) / 10.0 * TAU + 0.6
		var r := 25.0 + _h(i, 13) * 30.0
		var x := cos(a) * r
		var z := sin(a) * r
		var debris := _box(self, Vector3(x, _ground(x, z) + 2.4 + _h(i, 14) * 4.0, z), Vector3(0.5 + _h(i, 15) * 0.6, 0.35 + _h(i, 16) * 0.5, 0.45), obsidian2, Vector3(_h(i, 17) * 2.0, _h(i, 18) * 3.0, _h(i, 19) * 2.0))
		_anim("drift", debris, {"amp": 1.4, "rate": 0.22 + _h(i, 20) * 0.2, "phase": float(i)})
		_anim("spin", debris, {"speed": 0.25 + _h(i, 21) * 0.4})
	_feature("void_crystals_cracks_debris")
	# Four vertical void rifts.
	var spots := [Vector2(-30.0, -26.0), Vector2(32.0, -26.0), Vector2(-32.0, 28.0), Vector2(28.0, 32.0)]
	var names := ["Rift of the Crown", "Rift of the Null", "Rift of the Sovereign", "Rift of the Hollow"]
	var mats := ["void_obsidian", "crown_ash", "sovereign_tear", "void_obsidian"]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var root := Node3D.new()
		root.position = Vector3(sp.x, _ground(sp.x, sp.y), sp.y)
		add_child(root)
		_cyl(root, Vector3(0, 0.1, 0), 2.2, 0.2, obsidian2, Vector3.ZERO, 0.9, 8)
		var gate := Node3D.new()
		gate.position = Vector3(0, 2.3, 0)
		root.add_child(gate)
		var outer := _torus(gate, Vector3.ZERO, 2.25, _mat(Color(0.5, 0.3, 0.82), SurfaceKit.KIND_RUNE_STONE, 0.35, 0.1, 1.6), Vector3(PI * 0.5, 0, 0), 0.82)
		_anim("pulse", outer, {"amp": 0.05, "rate": 1.7, "phase": float(i)})
		var inner := _torus(gate, Vector3.ZERO, 1.72, _translucent(Color(0.7, 0.5, 1.0), 0.55), Vector3(PI * 0.5, 0, 0), 0.88)
		_anim("spin", inner, {"speed": 0.7 if i % 2 == 0 else -0.7})
		var core := _sphere(gate, Vector3.ZERO, 0.85, halo_mat)
		_anim("pulse", core, {"amp": 0.14, "rate": 1.3, "phase": float(i) * 1.2})
		var spark := _sphere(gate, Vector3.ZERO, 0.32, core_mat)
		_anim("pulse", spark, {"amp": 0.2, "rate": 2.8, "phase": float(i)})
		for k in 5:
			var ka := float(k) / 5.0 * TAU
			_box(gate, Vector3(cos(ka) * 2.55, sin(ka) * 2.55 * 0.7, 0.1), Vector3(0.34, 0.34, 0.34), obsidian, Vector3(ka, ka, 0.4))
		var light := _light(root, Vector3(0, 2.3, 0), violet, 1.6, 10.0)
		_anim("flicker", light, {"rate": 1.8, "phase": float(i) * 1.1, "energy": 1.6})
		var site := _site(names[i], sp.x, sp.y, 3.0, 44.0, violet, 3.5)
		site["orb"] = spark
		site["mat"] = mats[i]
	_feature("void_rifts")
	_ambient(Color(0.74, 0.5, 1.0), {
		"amount": 42, "lifetime": 6.5, "radius": 36.0, "spread": 44.0,
		"direction": Vector3(0.0, 1.0, 0.0), "speed_min": 0.08, "speed_max": 0.46,
		"gravity": Vector3(0.0, 0.08, 0.0), "scale": 0.12, "turbulence": 2.4,
		"alpha": 0.78, "quad": "glow",
	})

func _trigger_crown(site: Dictionary, _index: int) -> void:
	_buff("power", 4.0, 20.0, "Void-Touched")
	_buff("ward", 0.18, 20.0, "Void-Touched")
	var mat := str(site.get("mat", "void_obsidian"))
	_grant(mat, 1)
	_boon("Void Rift", 0, 22.0, 0.08)
	_toast("The rift drinks your shadow and gives back power: Void-Touched! (+1 %s)" % mat.replace("_", " "), 3.4)

func _update_crown(_delta: float) -> void:
	pass
