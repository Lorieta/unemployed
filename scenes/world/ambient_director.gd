extends Node3D

## The modern-RPG atmosphere layer. It does three cheap, high-impact things:
##   1. drifts the sun through a slow warm/cool cycle and breathes the ambient
##      light so the world never looks frozen, leaning the sun, fog, ambient
##      and sky toward cool overcast whenever the WeatherDirector rolls in;
##   2. flickers every lantern and brazier with its own phase;
##   3. keeps two fields of dust motes and soft glow glints wrapped around the
##      active camera, which adds depth to every shot without loading a single
##      external asset.
##
## Everything is deterministic and purely visual, so world generation, combat and
## save data are untouched. The director re-scans for lights so torches that a
## dungeon spawns after load still get their own flicker, and it yields control
## of the sun and ambient light whenever another system swaps the environment
## (for example the dungeon's darkness pass).

@export var mote_count := 64
@export var mote_radius := 18.0
@export var mote_height := 9.0
@export var mote_size := 0.022
@export var mote_color := Color(1.0, 0.86, 0.62, 1.0)
@export var mote_energy := 1.8
@export var mote_alpha := 0.62
## A second, larger and slower field of soft warm glints. They read as
## out-of-focus pollen and lantern haze, adding depth in front of the hero.
@export var glint_count := 16
@export var glint_color := Color(1.0, 0.9, 0.68, 1.0)
@export var glint_size := 0.05
@export var glint_energy := 0.9
@export var wind := Vector3(0.24, 0.0, 0.13)
@export var sun_drift_degrees := 2.6
@export var day_length := 210.0
@export var flicker_strength := 0.075
@export var light_rescan_interval := 2.5
@export var drive_sun := true
@export var drive_ambient := true
@export var indoor := false

const FALLBACK_CAMERA := Vector3(0.0, 2.4, 20.0)

var _sun: DirectionalLight3D
var _sun_base_rotation := Vector3.ZERO
var _sun_base_energy := 1.0
var _sun_warm := Color(1.0, 0.79, 0.52)
var _sun_cool := Color(0.74, 0.85, 1.0)

var _world_env: WorldEnvironment
var _env: Environment
var _ambient_base := 0.85
var _ambient_base_color := Color(0.72, 0.70, 0.66, 1.0)
var _fog_base_density := 0.0035
var _fog_base_color := Color(0.9, 0.72, 0.55, 1.0)
var _sky_mat: ProceduralSkyMaterial
var _sky_top_base := Color(0.18, 0.34, 0.66, 1.0)
var _sky_horizon_base := Color(0.99, 0.74, 0.47, 1.0)
var _sky_ground_horizon_base := Color(0.84, 0.62, 0.4, 1.0)
var _sky_shader: ShaderMaterial
var _sky_sh_top := Color(0.14, 0.38, 0.76, 1.0)
var _sky_sh_horizon := Color(0.80, 0.88, 0.86, 1.0)
var _sky_sh_cloud := Color(0.99, 0.98, 0.96, 1.0)
var _sky_sh_cloud_shadow := Color(0.56, 0.63, 0.76, 1.0)
var _sky_sh_cover := 0.46
var _sky_sh_stars := 0.0
var _sky_sh_aurora := 0.0
var _sky_sh_glow := 0.85

var _motes: MultiMesh
var _mote_positions: Array[Vector3] = []
var _mote_phases: Array[float] = []
var _mote_scales: Array[float] = []
var _glints: MultiMesh
var _glint_positions: Array[Vector3] = []
var _glint_phases: Array[float] = []
var _glint_scales: Array[float] = []

var _weather: Node
var _weather_cover := 0.0
var _weather_rain := 0.0
var _weather_wind := 0.34

var _lights := {}
var _rescan := 0.0

var _time := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 424242
	_resolve_sun()
	_resolve_environment()
	_build_motes()
	_collect_lights(true)
	_seed_motes(_camera_position())

func _resolve_sun() -> void:
	var parent := get_parent()
	if parent == null:
		return
	_sun = parent.get_node_or_null("Sun") as DirectionalLight3D
	if _sun == null:
		for child in parent.get_children():
			if child is DirectionalLight3D:
				_sun = child as DirectionalLight3D
				break
	if _sun != null:
		_sun_base_rotation = _sun.rotation
		_sun_base_energy = _sun.light_energy
		_sun_warm = _sun.light_color.lerp(Color(1.0, 0.72, 0.42), 0.35)
		_sun_cool = _sun.light_color.lerp(Color(0.68, 0.8, 1.0), 0.45)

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
	if _world_env != null and _world_env.environment != null:
		_env = _world_env.environment
		_ambient_base = _env.ambient_light_energy
		_ambient_base_color = _env.ambient_light_color
		_fog_base_density = _env.fog_density
		_fog_base_color = _env.fog_light_color
		if _env.sky != null and _env.sky.sky_material is ProceduralSkyMaterial:
			_sky_mat = _env.sky.sky_material as ProceduralSkyMaterial
			_sky_top_base = _sky_mat.sky_top_color
			_sky_horizon_base = _sky_mat.sky_horizon_color
			_sky_ground_horizon_base = _sky_mat.ground_horizon_color
		elif _env.sky != null and _env.sky.sky_material is ShaderMaterial:
			var sm := _env.sky.sky_material as ShaderMaterial
			if sm.shader != null and str(sm.shader.resource_path).ends_with("regional_sky.gdshader"):
				_sky_shader = sm
				_sky_sh_top = _color_param(sm, "sky_top", _sky_sh_top)
				_sky_sh_horizon = _color_param(sm, "sky_horizon", _sky_sh_horizon)
				_sky_sh_cloud = _color_param(sm, "cloud_color", _sky_sh_cloud)
				_sky_sh_cloud_shadow = _color_param(sm, "cloud_shadow", _sky_sh_cloud_shadow)
				_sky_sh_cover = float(sm.get_shader_parameter("cloud_cover")) if sm.get_shader_parameter("cloud_cover") != null else _sky_sh_cover
				_sky_sh_stars = float(sm.get_shader_parameter("star_strength")) if sm.get_shader_parameter("star_strength") != null else 0.0
				_sky_sh_aurora = float(sm.get_shader_parameter("aurora_strength")) if sm.get_shader_parameter("aurora_strength") != null else 0.0
				_sky_sh_glow = float(sm.get_shader_parameter("sun_glow")) if sm.get_shader_parameter("sun_glow") != null else 0.85

func _color_param(material: ShaderMaterial, key: String, fallback: Color) -> Color:
	var v: Variant = material.get_shader_parameter(key)
	if v is Color:
		return v as Color
	return fallback

## True while the environment we captured is the one actually rendering. When
## the dungeon swaps in its own darkness, the director goes quiet so it never
## undims the crypt.
func _owns_environment() -> bool:
	if _world_env == null:
		return true
	if _env == null:
		return false
	return _world_env.environment == _env

func _build_motes() -> void:
	if mote_count <= 0:
		return
	var mesh := SphereMesh.new()
	mesh.radius = mote_size
	mesh.height = mote_size * 2.0
	mesh.radial_segments = 5
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = mote_color
	material.emission_enabled = true
	material.emission = mote_color
	material.emission_energy_multiplier = mote_energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = mote_alpha * (0.8 if indoor else 1.0)

	_motes = MultiMesh.new()
	_motes.transform_format = MultiMesh.TRANSFORM_3D
	_motes.mesh = mesh
	_motes.instance_count = mote_count
	var instance := MultiMeshInstance3D.new()
	instance.name = "AmbientMotes"
	instance.multimesh = _motes
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	_build_glints()

func _build_glints() -> void:
	if glint_count <= 0:
		return
	var mesh := SphereMesh.new()
	mesh.radius = glint_size
	mesh.height = glint_size * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(glint_color.r, glint_color.g, glint_color.b, (0.24 if indoor else 0.34))
	material.emission_enabled = true
	material.emission = glint_color
	material.emission_energy_multiplier = glint_energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glints = MultiMesh.new()
	_glints.transform_format = MultiMesh.TRANSFORM_3D
	_glints.mesh = mesh
	_glints.instance_count = glint_count
	var instance := MultiMeshInstance3D.new()
	instance.name = "AmbientGlints"
	instance.multimesh = _glints
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

## Re-scan the parent for omni lights. New lights (dungeon torches, braziers
## built after load) get their own phase; existing ones keep theirs so the
## flicker never stutters.
func _collect_lights(force := false) -> void:
	if force:
		_lights.clear()
	var parent := get_parent()
	if parent == null:
		return
	var live := {}
	for node in parent.find_children("*", "OmniLight3D", true, false):
		var light := node as OmniLight3D
		if light == null or not is_instance_valid(light):
			continue
		# Gameplay lights (chest flares, rune pulses, trap warnings) animate
		# themselves, so the director must never fight them for the value.
		if light.is_in_group("scripted_light"):
			continue
		if light.light_energy <= 0.0 and not _lights.has(light.get_instance_id()):
			continue
		var id := light.get_instance_id()
		live[id] = true
		if _lights.has(id):
			var known: Dictionary = _lights[id]
			known["node"] = light
			continue
		_lights[id] = {
			"node": light,
			"energy": light.light_energy,
			"range": light.omni_range,
			"phase": _rng.randf_range(0.0, TAU),
		}
	# Forget lights that have been freed or removed.
	for id in _lights.keys():
		if not live.has(id):
			_lights.erase(id)

func _seed_motes(center: Vector3) -> void:
	if _motes == null:
		return
	_mote_positions.clear()
	_mote_phases.clear()
	_mote_scales.clear()
	for i in mote_count:
		var offset := Vector3(
			_rng.randf_range(-mote_radius, mote_radius),
			_rng.randf_range(0.2, mote_height),
			_rng.randf_range(-mote_radius, mote_radius)
		)
		_mote_positions.append(center + offset)
		_mote_phases.append(_rng.randf_range(0.0, TAU))
		_mote_scales.append(_rng.randf_range(0.55, 1.35))
	if _glints != null:
		_glint_positions.clear()
		_glint_phases.clear()
		_glint_scales.clear()
		for i in glint_count:
			var offset := Vector3(
				_rng.randf_range(-mote_radius * 0.85, mote_radius * 0.85),
				_rng.randf_range(0.8, mote_height * 0.9),
				_rng.randf_range(-mote_radius * 0.85, mote_radius * 0.85)
			)
			_glint_positions.append(center + offset)
			_glint_phases.append(_rng.randf_range(0.0, TAU))
			_glint_scales.append(_rng.randf_range(0.55, 1.25))
	_apply_mote_transforms()

func _read_weather() -> void:
	if _weather == null or not is_instance_valid(_weather):
		_weather = get_tree().get_first_node_in_group("weather")
	if _weather == null:
		_weather_cover = 0.0
		_weather_rain = 0.0
		_weather_wind = 0.34
		return
	_weather_cover = clampf(float(_weather.get("cloud_cover")), 0.0, 1.0)
	_weather_rain = clampf(float(_weather.get("rain_strength")), 0.0, 1.0)
	_weather_wind = clampf(float(_weather.get("wind_level")), 0.0, 1.5)

func _process(delta: float) -> void:
	_time += delta
	_read_weather()
	_drift_sun()
	_breathe_environment()
	_rescan -= delta
	if _rescan <= 0.0:
		_rescan = maxf(0.5, light_rescan_interval)
		_collect_lights()
	_flicker_lights()
	_drift_motes(delta)

func _drift_sun() -> void:
	if _sun == null or not drive_sun or not _owns_environment():
		return
	var phase := _time / maxf(1.0, day_length) * TAU
	var swing := deg_to_rad(sun_drift_degrees)
	_sun.rotation.y = _sun_base_rotation.y + sin(phase) * swing
	_sun.rotation.x = _sun_base_rotation.x + sin(phase * 0.47 + 1.2) * swing * 0.22
	var warmth := 0.5 + 0.5 * sin(phase * 0.61 - 0.4)
	var sun_color := _sun_cool.lerp(_sun_warm, warmth)
	# Overcast skies dim and desaturate the key light instead of snapping it
	# off; a passing shower keeps a soft cool glow.
	sun_color = sun_color.lerp(Color(0.74, 0.80, 0.90), _weather_cover * 0.62)
	_sun.light_color = sun_color
	var dim := 1.0 - 0.52 * _weather_cover - 0.16 * _weather_rain
	_sun.light_energy = _sun_base_energy * (0.94 + 0.06 * sin(phase * 1.37 + 0.8)) * clampf(dim, 0.26, 1.0)

func _breathe_environment() -> void:
	if _env == null or not drive_ambient or not _owns_environment():
		return
	var breath := 0.5 + 0.5 * sin(_time * 0.11)
	_env.ambient_light_energy = _ambient_base * (0.96 + 0.08 * breath) * (1.0 - 0.10 * _weather_cover)
	# Weather drifts the whole atmosphere toward cool overcast: richer fog,
	# cooler ambient, and a washed slate sky with a pale horizon.
	_env.ambient_light_color = _ambient_base_color.lerp(Color(0.62, 0.69, 0.80), _weather_cover * 0.55)
	_env.fog_density = _fog_base_density * (1.0 + 1.9 * _weather_cover + 1.4 * _weather_rain)
	_env.fog_light_color = _fog_base_color.lerp(Color(0.62, 0.68, 0.78), clampf(_weather_cover * 0.72 + _weather_rain * 0.1, 0.0, 0.85))
	if _sky_mat != null:
		_sky_mat.sky_top_color = _sky_top_base.lerp(Color(0.33, 0.40, 0.52), _weather_cover * 0.78)
		_sky_mat.sky_horizon_color = _sky_horizon_base.lerp(Color(0.68, 0.70, 0.74), _weather_cover * 0.78)
		_sky_mat.ground_horizon_color = _sky_ground_horizon_base.lerp(Color(0.56, 0.57, 0.58), _weather_cover * 0.7)
	if _sky_shader != null:
		var cov := clampf(_weather_cover, 0.0, 1.0)
		_sky_shader.set_shader_parameter("sky_top", _sky_sh_top.lerp(Color(0.20, 0.23, 0.30), cov * 0.8))
		_sky_shader.set_shader_parameter("sky_horizon", _sky_sh_horizon.lerp(Color(0.55, 0.58, 0.63), cov * 0.8))
		_sky_shader.set_shader_parameter("cloud_cover", clampf(_sky_sh_cover + (1.0 - _sky_sh_cover) * cov * 0.9 + _weather_rain * 0.15, 0.0, 0.98))
		_sky_shader.set_shader_parameter("cloud_color", _sky_sh_cloud.lerp(Color(0.56, 0.60, 0.66), cov * 0.75))
		_sky_shader.set_shader_parameter("cloud_shadow", _sky_sh_cloud_shadow.lerp(Color(0.22, 0.25, 0.31), cov * 0.7))
		_sky_shader.set_shader_parameter("star_strength", _sky_sh_stars * maxf(0.0, 1.0 - cov * 1.3 - _weather_rain))
		_sky_shader.set_shader_parameter("aurora_strength", _sky_sh_aurora * maxf(0.0, 1.0 - cov * 1.4))
		_sky_shader.set_shader_parameter("sun_glow", _sky_sh_glow * (1.0 - 0.55 * cov))

func _flicker_lights() -> void:
	for id in _lights.keys():
		var entry: Dictionary = _lights[id]
		var node: Variant = entry["node"]
		if not is_instance_valid(node):
			_lights.erase(id)
			continue
		var light := node as OmniLight3D
		if light == null:
			_lights.erase(id)
			continue
		var phase := float(entry["phase"])
		var flicker := sin(_time * 7.3 + phase) * 0.55 \
			+ sin(_time * 13.7 + phase * 1.9) * 0.3 \
			+ sin(_time * 2.1 + phase * 0.7) * 0.15
		light.light_energy = float(entry["energy"]) * (1.0 + flicker * flicker_strength)
		light.omni_range = float(entry["range"]) * (1.0 + flicker * 0.02)

func _drift_motes(delta: float) -> void:
	if _motes == null:
		return
	var center := _camera_position()
	# Gusts breathe through the air field; weather wind makes the drift visibly
	# lean while it rains.
	var gust := 1.0 + 0.35 * sin(_time * 0.31) + (_weather_wind - 0.34) * 1.5
	for i in _mote_positions.size():
		var position := _mote_positions[i]
		var phase := _mote_phases[i]
		position += wind * delta * gust
		position.x += sin(_time * 0.7 + phase * 1.3) * 0.12 * delta
		position.z += cos(_time * 0.6 + phase * 0.8) * 0.10 * delta
		position.y += sin(_time * 0.9 + phase) * 0.11 * delta
		# Wrap the field around the camera so the air always surrounds the shot.
		if position.x - center.x > mote_radius:
			position.x -= mote_radius * 2.0
		elif position.x - center.x < -mote_radius:
			position.x += mote_radius * 2.0
		if position.z - center.z > mote_radius:
			position.z -= mote_radius * 2.0
		elif position.z - center.z < -mote_radius:
			position.z += mote_radius * 2.0
		var low := center.y - 1.4
		var high := center.y + mote_height
		if position.y < low:
			position.y += mote_height + 1.4
		elif position.y > high:
			position.y -= mote_height + 1.4
		_mote_positions[i] = position
	if _glints != null:
		var radius := mote_radius * 0.85
		for i in _glint_positions.size():
			var position := _glint_positions[i]
			var phase := _glint_phases[i]
			position += wind * delta * (0.55 * gust)
			position.x += sin(_time * 0.45 + phase) * 0.18 * delta
			position.z += cos(_time * 0.38 + phase * 1.4) * 0.15 * delta
			position.y += sin(_time * 0.62 + phase * 0.9) * 0.16 * delta
			if position.x - center.x > radius:
				position.x -= radius * 2.0
			elif position.x - center.x < -radius:
				position.x += radius * 2.0
			if position.z - center.z > radius:
				position.z -= radius * 2.0
			elif position.z - center.z < -radius:
				position.z += radius * 2.0
			var low := center.y - 0.6
			var high := center.y + mote_height * 1.05
			if position.y < low:
				position.y += mote_height * 1.05 + 0.6
			elif position.y > high:
				position.y -= mote_height * 1.05 + 0.6
			_glint_positions[i] = position
	_apply_mote_transforms()

func _apply_mote_transforms() -> void:
	if _motes == null:
		return
	# Motes thin out and shrink under heavy rain so the air reads damp, not dusty.
	var activity := clampf(1.0 - 0.55 * _weather_rain, 0.3, 1.0)
	for i in _mote_positions.size():
		var pulse := 0.82 + 0.18 * sin(_time * 1.8 + _mote_phases[i] * 1.7)
		var scale := _mote_scales[i] * pulse * activity
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * scale)
		_motes.set_instance_transform(i, Transform3D(basis, _mote_positions[i]))
	if _glints != null:
		var glint_activity := clampf(1.0 - 0.35 * _weather_cover, 0.55, 1.0)
		for i in _glint_positions.size():
			var pulse := 0.78 + 0.22 * sin(_time * 0.85 + _glint_phases[i] * 1.4)
			var scale := _glint_scales[i] * pulse * glint_activity
			var basis := Basis.IDENTITY.scaled(Vector3.ONE * scale)
			_glints.set_instance_transform(i, Transform3D(basis, _glint_positions[i]))

func _camera_position() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		return camera.global_position
	return FALLBACK_CAMERA
