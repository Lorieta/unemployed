extends Node3D

## The dynamic weather layer for the Verdant Reach. A slow, deterministic
## cycle rolls from sunlit breeze through gathering clouds, a passing sun
## shower, and out into golden clear sky again. Every effect is cheap,
## procedural and camera-wrapped, so it follows the hero across the whole map
## without loading a single texture:
##   - slanted rain streaks (one MultiMesh) that respawn around the camera;
##   - expanding ground splashes while rain is strong enough to hit soil;
##   - wind-blown petals that thin out under heavy rain;
##   - soft billboard mist banks that swell with cloud cover.
##
## Weather also publishes `cloud_cover`, `rain_strength` and `wind_level`, which
## the AmbientDirector reads to dim and cool the sun, thicken the fog and wash
## the sky toward overcast. The director yields whenever the environment it
## captured is swapped out (the dungeon's darkness pass), and hides its visuals
## so it never rains underground.

@export_group("Cycle")
@export var weather_cycle := 84.0
## Seconds into the cycle at load, so the first clouds gather early in a demo.
@export var start_offset := 20.0
## Leave empty to run the living cycle, or pin a mood for tests/screenshots:
## "clear", "cloudy", "sun_shower", "rain" or "storm".
@export var weather_override := ""

@export_group("Rain")
@export var rain_streak_count := 420
@export var rain_radius := 13.0
@export var rain_height := 11.0
@export var splash_count := 36

@export_group("Air")
@export var petal_count := 44
@export var mist_count := 12

const SOFT_QUAD_SHADER := preload("res://scenes/world/weather_soft_quad.gdshader")

var cloud_cover := 0.12
var rain_strength := 0.0
var wind_level := 0.34
var current_weather := "clear"

const FALLBACK_CAMERA := Vector3(0.0, 2.4, 20.0)
const RAIN_WIND := Vector2(0.42, 0.22)

var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _world_env: WorldEnvironment
var _env: Environment

var _rain_mm: MultiMesh
var _rain_node: MultiMeshInstance3D
var _rain_pos: Array[Vector3] = []
var _rain_speed: Array[float] = []
var _splash_mm: MultiMesh
var _splash_node: MultiMeshInstance3D
var _splash_pos: Array[Vector3] = []
var _splash_phase: Array[float] = []

var _petal_mm: MultiMesh
var _petal_node: MultiMeshInstance3D
var _petal_pos: Array[Vector3] = []
var _petal_phase: Array[float] = []
var _petal_scale: Array[float] = []
var _splash_mat: ShaderMaterial
var _mist_mat: ShaderMaterial
var _mist_nodes: Array[MeshInstance3D] = []
var _mist_pos: Array[Vector3] = []
var _mist_phase: Array[float] = []

func _ready() -> void:
	add_to_group("weather")
	_rng.seed = 90210
	_resolve_environment()
	_build_rain()
	_build_splashes()
	_build_petals()
	_build_mist()
	_update_state(0.0, true)

func set_weather_override(name: String) -> void:
	weather_override = name
	_update_state(0.0, true)

func _resolve_environment() -> void:
	var parent := get_parent()
	if parent == null:
		return
	_world_env = parent.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if _world_env == null:
		for child in parent.get_children():
			if child is WorldEnvironment:
				_world_env = child as WorldEnvironment
				break
	if _world_env != null:
		_env = _world_env.environment

func _owns_environment() -> bool:
	if _world_env == null:
		return true
	if _env == null:
		return false
	return _world_env.environment == _env

func _camera_position() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		return camera.global_position
	return FALLBACK_CAMERA

# ---------------------------------------------------------------------------
# MultiMesh construction
# ---------------------------------------------------------------------------

func _make_multimesh_node(node_name: String, mesh: Mesh, material: Material, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = maxi(1, count)
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _build_rain() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.015, 0.58, 0.015)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.78, 0.86, 1.0, 0.36)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	_rain_node = _make_multimesh_node("WeatherRain", mesh, material, rain_streak_count)
	_rain_mm = _rain_node.multimesh
	_rain_node.visible = false
	for i in rain_streak_count:
		var spot := Vector3(
			_rng.randf_range(-rain_radius, rain_radius),
			_rng.randf_range(0.4, rain_height),
			_rng.randf_range(-rain_radius, rain_radius)
		)
		_rain_pos.append(spot)
		_rain_speed.append(_rng.randf_range(9.5, 13.5))

func _build_splashes() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.26, 0.26)
	mesh.orientation = PlaneMesh.FACE_Y
	_splash_mat = ShaderMaterial.new()
	_splash_mat.shader = SOFT_QUAD_SHADER
	_splash_mat.set_shader_parameter("tint", Color(0.82, 0.90, 1.0, 0.42))
	_splash_mat.set_shader_parameter("ring_mode", 1.0)
	_splash_node = _make_multimesh_node("WeatherSplashes", mesh, _splash_mat, splash_count)
	_splash_mm = _splash_node.multimesh
	_splash_node.visible = false
	for i in splash_count:
		var angle := _rng.randf() * TAU
		var reach := sqrt(_rng.randf()) * 8.0
		_splash_pos.append(Vector3(cos(angle) * reach, 0.04, sin(angle) * reach))
		_splash_phase.append(_rng.randf())

func _build_petals() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.05, 0.006, 0.03)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.64, 0.58, 1.0)
	material.roughness = 0.85
	material.emission_enabled = true
	material.emission = Color(0.95, 0.58, 0.52, 1.0)
	material.emission_energy_multiplier = 0.06
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_petal_node = _make_multimesh_node("WeatherPetals", mesh, material, petal_count)
	_petal_mm = _petal_node.multimesh
	for i in petal_count:
		var angle := _rng.randf() * TAU
		var reach := sqrt(_rng.randf()) * 11.0
		_petal_pos.append(Vector3(cos(angle) * reach, _rng.randf_range(0.6, 5.0), sin(angle) * reach))
		_petal_phase.append(_rng.randf() * TAU)
		_petal_scale.append(_rng.randf_range(0.65, 1.3))

func _build_mist() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(5.2, 2.2)
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = SOFT_QUAD_SHADER
	_mist_mat.set_shader_parameter("tint", Color(0.78, 0.83, 0.90, 0.0))
	_mist_mat.set_shader_parameter("ring_mode", 0.0)
	for i in maxi(1, mist_count):
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = _mist_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		_mist_nodes.append(node)
		var angle := _rng.randf() * TAU
		var reach := _rng.randf_range(7.0, 18.0)
		_mist_pos.append(Vector3(cos(angle) * reach, _rng.randf_range(0.7, 1.5), sin(angle) * reach))
		_mist_phase.append(_rng.randf() * TAU)

# ---------------------------------------------------------------------------
# Weather cycle
# ---------------------------------------------------------------------------

func _sample_weather(phase: float) -> Dictionary:
	# [phase, cloud cover, rain strength, wind level]
	var keys := [
		[0.00, 0.10, 0.00, 0.30],
		[0.30, 0.12, 0.00, 0.32],
		[0.42, 0.72, 0.08, 0.50],
		[0.52, 0.90, 0.74, 0.64],
		[0.64, 0.86, 0.56, 0.58],
		[0.76, 0.55, 0.06, 0.46],
		[0.88, 0.16, 0.00, 0.34],
		[1.00, 0.10, 0.00, 0.30],
	]
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if phase <= float(b[0]):
			var t := clampf((phase - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			return {
				"cloud": lerpf(float(a[1]), float(b[1]), t),
				"rain": lerpf(float(a[2]), float(b[2]), t),
				"wind": lerpf(float(a[3]), float(b[3]), t),
			}
	return {"cloud": 0.10, "rain": 0.0, "wind": 0.30}

func _override_sample(name: String) -> Dictionary:
	match name:
		"cloudy":
			return {"cloud": 0.72, "rain": 0.0, "wind": 0.48}
		"sun_shower":
			return {"cloud": 0.80, "rain": 0.32, "wind": 0.55}
		"rain":
			return {"cloud": 0.90, "rain": 0.78, "wind": 0.66}
		"storm":
			return {"cloud": 1.0, "rain": 1.0, "wind": 0.86}
		_:
			return {"cloud": 0.10, "rain": 0.0, "wind": 0.30}

func _update_state(delta: float, instant := false) -> void:
	var target: Dictionary
	if weather_override != "":
		target = _override_sample(weather_override)
	else:
		var phase := fposmod((_time + start_offset) / maxf(weather_cycle, 1.0), 1.0)
		target = _sample_weather(phase)
	var target_cloud := float(target["cloud"])
	var target_rain := float(target["rain"])
	var target_wind := float(target["wind"]) * (1.0 + 0.12 * sin(_time * 0.37))
	target_cloud = clampf(target_cloud + 0.03 * sin(_time * 0.19), 0.0, 1.0)
	target_rain = clampf(target_rain * (0.90 + 0.10 * sin(_time * 0.55 + 1.0)), 0.0, 1.0)
	var blend := 1.0 if instant else 1.0 - exp(-1.5 * delta)
	cloud_cover = lerpf(cloud_cover, target_cloud, blend)
	rain_strength = lerpf(rain_strength, target_rain, blend)
	wind_level = lerpf(wind_level, target_wind, blend)
	if rain_strength < 0.055 and cloud_cover < 0.38:
		current_weather = "clear"
	elif rain_strength < 0.09:
		current_weather = "cloudy"
	elif rain_strength < 0.45:
		current_weather = "sun_shower"
	elif rain_strength < 0.80:
		current_weather = "rain"
	else:
		current_weather = "storm"

func _process(delta: float) -> void:
	_time += delta
	_update_state(delta)
	var active := _owns_environment()
	var raining := active and rain_strength > 0.02
	_rain_node.visible = raining
	_splash_node.visible = raining
	_petal_node.visible = active
	if not active:
		for node in _mist_nodes:
			node.visible = false
		return
	var center := _camera_position()
	if raining:
		_update_rain(delta, center)
		_update_splashes(delta, center)
	_update_petals(delta, center)
	_update_mist(delta, center)

# ---------------------------------------------------------------------------
# Effect updates
# ---------------------------------------------------------------------------

func _update_rain(delta: float, center: Vector3) -> void:
	var visible_count := clampi(int(ceil(rain_strength * float(rain_streak_count))), 0, rain_streak_count)
	_rain_mm.visible_instance_count = visible_count
	if visible_count <= 0:
		return
	var wind := 1.0 + wind_level * 2.2
	var drift := Vector3(RAIN_WIND.x * wind, 0.0, RAIN_WIND.y * wind)
	var span := rain_radius * 2.0
	for i in visible_count:
		var p := _rain_pos[i]
		var speed := _rain_speed[i]
		p.x += drift.x * delta
		p.z += drift.z * delta
		p.y -= speed * delta
		# Wrap horizontally around the active camera, then respawn drops that
		# pass below the hero's feet high above the camera.
		if p.x - center.x > rain_radius:
			p.x -= span
		elif p.x - center.x < -rain_radius:
			p.x += span
		if p.z - center.z > rain_radius:
			p.z -= span
		elif p.z - center.z < -rain_radius:
			p.z += span
		var floor_y := minf(center.y - 3.5, 0.0) - 1.5
		if p.y < floor_y:
			p.x = center.x + _rng.randf_range(-rain_radius, rain_radius)
			p.z = center.z + _rng.randf_range(-rain_radius, rain_radius)
			p.y = center.y + rain_height * _rng.randf_range(0.55, 1.0)
		_rain_pos[i] = p
		# Keep the streak aligned with its fall direction (slightly slanted by
		# wind) and stretch long drops a hair for variety.
		var vel := Vector3(drift.x, -speed, drift.z)
		var up := (-vel).normalized()
		var side := up.cross(Vector3.FORWARD)
		if side.length() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized()
		var fwd := side.cross(up)
		var stretch := 0.85 + (speed - 9.5) * 0.06
		var basis := Basis(side, up * stretch, fwd)
		_rain_mm.set_instance_transform(i, Transform3D(basis, p))

func _update_splashes(delta: float, center: Vector3) -> void:
	var visible_count := clampi(int(ceil(rain_strength * float(splash_count))), 0, splash_count)
	_splash_mm.visible_instance_count = visible_count
	if visible_count <= 0:
		return
	for i in visible_count:
		var phase := _splash_phase[i] + delta * (2.5 + fmod(float(i) * 0.317, 1.2))
		if phase >= 1.0:
			phase = phase - floorf(phase)
			var angle := _rng.randf() * TAU
			var reach := sqrt(_rng.randf()) * 8.5
			_splash_pos[i] = Vector3(center.x + cos(angle) * reach, 0.04, center.z + sin(angle) * reach)
		_splash_phase[i] = phase
		var scale := 0.0
		if phase < 0.72:
			var life := phase / 0.72
			scale = 0.22 + sin(life * PI) * 1.15
		var p := _splash_pos[i]
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * maxf(scale, 0.001))
		_splash_mm.set_instance_transform(i, Transform3D(basis, p))

func _update_petals(delta: float, center: Vector3) -> void:
	var presence := clampf(1.0 - rain_strength * 0.55, 0.3, 1.0)
	var visible_count := clampi(int(ceil(float(petal_count) * presence)), 1, petal_count)
	_petal_mm.visible_instance_count = visible_count
	var wind_vec := Vector3(0.55, 0.0, 0.32) * (0.55 + wind_level * 1.7)
	for i in visible_count:
		var phase := _petal_phase[i]
		var p := _petal_pos[i]
		p += wind_vec * delta
		p.x += sin(_time * 1.25 + phase) * 0.32 * delta
		p.z += cos(_time * 1.05 + phase * 1.7) * 0.30 * delta
		p.y += (sin(_time * 1.6 + phase * 2.1) * 0.26 - 0.12) * delta
		var angle := Vector3(cos(_time * 1.9 + phase), _time * 0.85 + phase, sin(_time * 1.45 + phase))
		# Keep each petal local to the camera; respawn drifted ones upwind.
		if p.x - center.x > 11.0:
			p.x -= 22.0
		elif p.x - center.x < -11.0:
			p.x += 22.0
		if p.z - center.z > 11.0:
			p.z -= 22.0
		elif p.z - center.z < -11.0:
			p.z += 22.0
		if p.y < 0.15 or p.y > 7.5 or p.distance_to(center) > 17.0:
			var a := _rng.randf() * TAU
			var reach := sqrt(_rng.randf()) * 9.0
			p = Vector3(center.x + cos(a) * reach, _rng.randf_range(1.0, 4.8), center.z + sin(a) * reach)
		_petal_pos[i] = p
		var s := _petal_scale[i]
		var basis := Basis.from_euler(angle).scaled(Vector3.ONE * s)
		_petal_mm.set_instance_transform(i, Transform3D(basis, p))

func _update_mist(delta: float, center: Vector3) -> void:
	var alpha := clampf(0.06 + cloud_cover * 0.16 + rain_strength * 0.10, 0.0, 0.26)
	_mist_mat.set_shader_parameter("tint", Color(0.78, 0.83, 0.90, alpha))
	var show := alpha > 0.02
	var wind_vec := Vector3(0.45, 0.0, 0.26) * (0.4 + wind_level * 1.5)
	for i in _mist_nodes.size():
		var node := _mist_nodes[i]
		node.visible = show
		if not show:
			continue
		var p := _mist_pos[i]
		p += wind_vec * delta
		var phase := _mist_phase[i]
		p.y = 1.05 + sin(_time * 0.21 + phase) * 0.22 + cloud_cover * 0.25
		if p.x - center.x > 19.0:
			p.x -= 38.0
		elif p.x - center.x < -19.0:
			p.x += 38.0
		if p.z - center.z > 19.0:
			p.z -= 38.0
		elif p.z - center.z < -19.0:
			p.z += 38.0
		_mist_pos[i] = p
		node.global_position = Vector3(p.x, p.y, p.z)
		# Face the camera so the soft haze billboard never shows a thin edge.
		var to_camera := center - node.global_position
		to_camera.y = 0.0
		if to_camera.length_squared() > 0.01:
			node.look_at(node.global_position - to_camera, Vector3.UP)
		var scale := 0.85 + 0.35 * sin(_time * 0.17 + phase) + rain_strength * 0.35
		node.scale = Vector3(scale, 0.75 + rain_strength * 0.3, scale)
