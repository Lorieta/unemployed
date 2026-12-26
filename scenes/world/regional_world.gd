extends Node3D

## Builds one complete, standalone regional map from RegionAtlas: terrain with a
## distinct landform and palette, a regional town with services and NPCs, five
## landmarks, concealed caches, gathering nodes, monster territories, a regional
## elite, a dormant regional boss, two dungeon entrances, physical waygate
## portals to every connected region and a roaming world event.

const MONSTER_SCENE := preload("res://scenes/world/creature.tscn")
const LEGACY_MONSTER_SCENE := preload("res://scenes/world/monster.tscn")
const TOWNSFOLK_SCENE := preload("res://scenes/world/townsfolk.tscn")
const REALM_CITY := preload("res://scenes/world/realm_city.gd")
const SOUL_SCRIPT := preload("res://scenes/world/guardian_soul.gd")
const POINT_SCRIPT := preload("res://scenes/world/regional_point.gd")
const PORTAL_SCRIPT := preload("res://scenes/world/region_portal.gd")
const TERRAIN_SHADER := preload("res://scenes/world/regional_terrain.gdshader")
const ENVIRONMENT_SCRIPT := preload("res://scenes/world/region_environment.gd")
const SKY_SHADER := preload("res://scenes/world/regional_sky.gdshader")
const FOLIAGE_CARD_SHADER := preload("res://scenes/world/foliage_card.gdshader")
const WORLD_TEX := "res://assets/textures/world/"
const ROCK_TEX := preload("res://assets/textures/world/detail_rock.png")
const CLOUD_TEX := preload("res://assets/textures/world/cloud_puff.png")
const SKY_CLOUD_TEX := preload("res://assets/textures/world/sky_clouds.png")
const STARS_TEX := preload("res://assets/textures/world/stars.png")
const MOON_TEX := preload("res://assets/textures/world/moon.png")
const GRASS_TEX := preload("res://assets/textures/world/grass_blades.png")
const FLOWER_TEX := preload("res://assets/textures/world/wildflower.png")
const FERN_TEX := preload("res://assets/textures/world/fern_frond.png")

const PORTAL_RADIUS := 64.0
const TOWN_RADIUS := 19.0

var region_id := "hearthmere"
var sub_location := "city"
var profile: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _decor_rng := RandomNumberGenerator.new()
var _time := 0.0
var _trees: Array[Dictionary] = []
var _flora_colors: Array[Color] = []
var _environment: Environment
var _sun: DirectionalLight3D
var _sky_mat: ShaderMaterial
var _sky_cfg: Dictionary = {}
var _clouds: Array[Dictionary] = []
var _boss: CharacterBody3D
var _boss_check := 0.0
var _sigil_crystal: MeshInstance3D
var _sigil_light: OmniLight3D
var _sigil_label: Label3D
var _sigil_awake := false
var _sigil_base_y := 0.0
var _event_timer := 96.0
var _event_remaining := 0
var _event_active := false
var _event_id := ""
var _landmark_points: Array[Dictionary] = []
var _city_info: Dictionary = {}
var _maze_info: Dictionary = {}
var _soul: StaticBody3D

func _flora_palette() -> Array[Color]:
	match region_id:
		"furrows":
			return [Color(0.68, 0.57, 0.24), Color(0.77, 0.69, 0.34), Color(0.34, 0.46, 0.2), Color(0.55, 0.38, 0.18)]
		"greyspire":
			return [Color(0.32, 0.42, 0.40), Color(0.43, 0.49, 0.52), Color(0.26, 0.34, 0.35), Color(0.57, 0.61, 0.60)]
		"cinder", "sunscar":
			return [Color(0.48, 0.19, 0.11), Color(0.78, 0.36, 0.13), Color(0.68, 0.48, 0.21), Color(0.29, 0.25, 0.18)]
		"barrows":
			return [Color(0.37, 0.46, 0.51), Color(0.51, 0.57, 0.59), Color(0.27, 0.33, 0.36), Color(0.62, 0.69, 0.72)]
		"crown":
			return [Color(0.22, 0.16, 0.31), Color(0.39, 0.24, 0.47), Color(0.17, 0.26, 0.32), Color(0.53, 0.35, 0.59)]
		"tideglass":
			return [Color(0.18, 0.49, 0.42), Color(0.32, 0.63, 0.55), Color(0.74, 0.73, 0.52), Color(0.27, 0.43, 0.52)]
		"frostspine", "skyhold":
			return [Color(0.53, 0.72, 0.78), Color(0.74, 0.84, 0.86), Color(0.37, 0.57, 0.65), Color(0.85, 0.9, 0.89)]
		"whisperwood", "vault":
			return [Color(0.12, 0.34, 0.22), Color(0.28, 0.53, 0.31), Color(0.18, 0.42, 0.37), Color(0.47, 0.58, 0.29)]
	return [Color(0.26, 0.43, 0.24), Color(0.43, 0.48, 0.2), Color(0.19, 0.37, 0.28), Color(0.58, 0.52, 0.3)]

func _enter_tree() -> void:
	add_to_group("regional_world")
	var save := get_node_or_null("/root/SaveManager")
	if save != null and bool(save.call("active_exists")):
		var data: Dictionary = save.get("active_data")
		var realms: Dictionary = data.get("realms", {})
		region_id = str(realms.get("current", "hearthmere"))
		if not RegionAtlas.is_active_realm(region_id):
			region_id = "hearthmere"
		sub_location = str(realms.get("sub", "city"))
		if not RegionAtlas.is_sub_location(sub_location):
			sub_location = "city"
	profile = RegionAtlas.sub_profile(region_id, sub_location)
	_flora_colors = _flora_palette()
	var day := int(Time.get_date_dict_from_system().get("day", 1))
	_rng.seed = int(profile.get("seed", 1)) + day * 1013
	_decor_rng.seed = int(profile.get("seed", 1)) * 31 + day * 1013 + 7
	_build_environment()

func _ready() -> void:
	_build_land()
	_build_distant_scenery()
	if sub_location == "city":
		_build_settlement()
	_build_terrain_details()
	if sub_location == "field":
		_build_points_of_interest()
	if sub_location == "depths":
		_build_dungeons()
	_build_portals()
	_build_region_environment()
	_build_ecology()
	_build_cloud_layer()
	_build_ground_cover()
	_apply_weather_and_fx()
	_apply_spawn()
	set_process(true)

func _build_region_environment() -> void:
	var node := Node3D.new()
	node.name = "RegionEnvironment"
	node.set_script(ENVIRONMENT_SCRIPT)
	node.set("world", self)
	node.set("region_id", region_id)
	node.set("profile", profile)
	add_child(node)

func region_environment() -> Node3D:
	return get_node_or_null("RegionEnvironment") as Node3D

func _apply_weather_and_fx() -> void:
	var weather := get_tree().get_first_node_in_group("weather")
	if weather != null and weather.has_method("set_weather_override"):
		weather.call("set_weather_override", str(profile.get("weather", "clear")))
	var audio := get_tree().get_first_node_in_group("audio_director")
	if audio != null and audio.has_method("set_region"):
		audio.call("set_region", region_id)
	if region_id in ["whisperwood", "vault", "cinder", "barrows", "crown", "skyhold"]:
		var emitter := VFXKit.ambient_emitter(self, Vector3(0, 2, 0), profile.get("accent", Color.WHITE), {
			"amount": 80, "lifetime": 7.0, "radius": 60.0, "spread": 38.0,
			"direction": Vector3(0.1, 1.0, 0.0), "speed_min": 0.08, "speed_max": 0.42,
			"gravity": Vector3(0, 0.1, 0), "scale": 0.12, "turbulence": 1.6,
			"alpha": 0.62, "quad": "glow",
		})
		if emitter != null:
			emitter.visibility_aabb = AABB(Vector3(-90, -18, -90), Vector3(180, 42, 180))

func _sky_config() -> Dictionary:
	var c := {
		"top": Color(0.10, 0.34, 0.78), "horizon": Color(0.46, 0.69, 0.93),
		"ground": Color(0.22, 0.30, 0.24), "horizon_glow": Color(1.0, 0.86, 0.6),
		"sun": Color(1.0, 0.88, 0.68), "cloud": Color(0.99, 0.98, 0.96),
		"cloud_shadow": Color(0.46, 0.55, 0.72), "cover": 0.52,
		"cloud_scale": 0.15, "cloud_speed": 1.0,
		"stars": 0.0, "moon": 0.0, "moon_color": Color(0.82, 0.88, 1.0),
		"aurora": 0.0, "aurora_color": Color(0.3, 0.95, 0.7),
		"sun_size": 0.036, "sun_glow": 0.85, "sun_visual": Vector3(0.36, 0.075, -0.92),
		"moon_dir": Vector3(-0.34, 0.34, -0.88),
		"fog": Color(0.74, 0.83, 0.78), "fog_density": 0.0024, "fog_sky": 0.055,
		"sun_light": Color(1.0, 0.86, 0.66), "sun_energy": 1.45,
		"sun_rot": Vector3(-40.0, 154.0, 0.0),
		"ambient": Color(0.60, 0.72, 0.88), "ambient_energy": 0.66,
		"fill": Color(0.66, 0.80, 1.0), "fill_energy": 0.28,
		"exposure": 1.0, "saturation": 1.16, "contrast": 1.06, "glow": 0.55,
	}
	match region_id:
		"furrows":
			c.merge({
				"top": Color(0.14, 0.40, 0.80), "horizon": Color(0.94, 0.74, 0.44),
				"horizon_glow": Color(1.0, 0.78, 0.40), "sun": Color(1.0, 0.86, 0.58),
				"cloud": Color(1.0, 0.93, 0.78), "cloud_shadow": Color(0.62, 0.52, 0.48),
				"cover": 0.40, "fog": Color(0.88, 0.76, 0.54), "fog_density": 0.0026,
				"sun_light": Color(1.0, 0.82, 0.56), "sun_energy": 1.55,
				"ambient": Color(0.66, 0.66, 0.70), "ambient_energy": 0.64,
				"fill": Color(1.0, 0.84, 0.58), "fill_energy": 0.26,
				"sun_rot": Vector3(-40.0, 156.0, 0.0), "sun_visual": Vector3(0.38, 0.092, -0.91),
				"saturation": 1.20,
			}, true)
		"tideglass":
			c.merge({
				"top": Color(0.06, 0.30, 0.66), "horizon": Color(0.48, 0.82, 0.92),
				"horizon_glow": Color(1.0, 0.90, 0.72), "sun": Color(1.0, 0.93, 0.80),
				"cloud": Color(0.96, 0.99, 1.0), "cloud_shadow": Color(0.46, 0.62, 0.76),
				"cover": 0.52, "fog": Color(0.64, 0.84, 0.88), "fog_density": 0.0032,
				"sun_light": Color(1.0, 0.93, 0.80), "sun_energy": 1.50,
				"ambient": Color(0.56, 0.74, 0.86), "ambient_energy": 0.70,
				"stars": 0.08, "moon": 0.15, "moon_dir": Vector3(0.42, 0.262, -0.82),
				"sun_rot": Vector3(-38.0, 160.0, 0.0), "sun_visual": Vector3(0.34, 0.092, -0.92),
				"saturation": 1.15,
			}, true)
		"whisperwood":
			c.merge({
				"top": Color(0.03, 0.09, 0.13), "horizon": Color(0.12, 0.30, 0.26),
				"ground": Color(0.05, 0.12, 0.10), "horizon_glow": Color(0.40, 0.90, 0.65),
				"sun": Color(0.72, 0.95, 0.80), "sun_size": 0.030, "sun_glow": 0.50,
				"cloud": Color(0.46, 0.62, 0.56), "cloud_shadow": Color(0.06, 0.12, 0.14),
				"cover": 0.38, "cloud_scale": 0.15, "cloud_speed": 0.8,
				"stars": 0.72, "moon": 0.55, "moon_color": Color(0.78, 0.95, 0.90),
				"moon_dir": Vector3(0.30, 0.152, -0.90),
				"aurora": 0.38, "aurora_color": Color(0.30, 0.95, 0.68),
				"fog": Color(0.10, 0.23, 0.20), "fog_density": 0.0042, "fog_sky": 0.055,
				"sun_light": Color(0.76, 0.95, 0.82), "sun_energy": 0.95,
				"ambient": Color(0.32, 0.52, 0.47), "ambient_energy": 0.72,
				"fill": Color(0.30, 0.80, 0.65), "fill_energy": 0.30,
				"exposure": 1.12, "saturation": 1.14, "glow": 0.70,
				"sun_rot": Vector3(-46.0, 148.0, 0.0), "sun_visual": Vector3(0.30, 0.112, -0.93),
			}, true)
		"greyspire":
			c.merge({
				"top": Color(0.12, 0.18, 0.28), "horizon": Color(0.46, 0.54, 0.64),
				"ground": Color(0.18, 0.20, 0.24), "horizon_glow": Color(0.95, 0.78, 0.60),
				"sun": Color(0.95, 0.90, 0.82), "sun_glow": 0.55,
				"cloud": Color(0.72, 0.76, 0.82), "cloud_shadow": Color(0.24, 0.27, 0.34),
				"cover": 0.74, "cloud_scale": 0.10, "cloud_speed": 1.5,
				"fog": Color(0.56, 0.61, 0.68), "fog_density": 0.0036, "fog_sky": 0.055,
				"sun_light": Color(0.94, 0.90, 0.84), "sun_energy": 1.10,
				"ambient": Color(0.56, 0.62, 0.74), "ambient_energy": 0.72,
				"fill": Color(0.70, 0.78, 0.90), "fill_energy": 0.28,
				"contrast": 1.10, "saturation": 1.04,
				"sun_rot": Vector3(-44.0, 150.0, 0.0), "sun_visual": Vector3(0.34, 0.075, -0.92),
			}, true)
		"cinder":
			c.merge({
				"top": Color(0.075, 0.03, 0.045), "horizon": Color(0.72, 0.22, 0.07),
				"ground": Color(0.10, 0.05, 0.04), "horizon_glow": Color(1.0, 0.42, 0.12),
				"sun": Color(1.0, 0.45, 0.16), "sun_size": 0.050, "sun_glow": 1.25,
				"sun_visual": Vector3(0.28, 0.075, -0.95),
				"cloud": Color(0.50, 0.22, 0.14), "cloud_shadow": Color(0.10, 0.055, 0.055),
				"cover": 0.62, "cloud_scale": 0.14, "cloud_speed": 0.7,
				"stars": 0.32, "moon": 0.18, "moon_color": Color(1.0, 0.62, 0.42),
				"fog": Color(0.44, 0.16, 0.08), "fog_density": 0.0036, "fog_sky": 0.055,
				"sun_light": Color(1.0, 0.52, 0.26), "sun_energy": 1.25,
				"ambient": Color(0.56, 0.26, 0.20), "ambient_energy": 0.74,
				"fill": Color(1.0, 0.40, 0.16), "fill_energy": 0.35,
				"exposure": 1.08, "saturation": 1.20, "contrast": 1.10, "glow": 0.75,
				"sun_rot": Vector3(-38.0, 158.0, 0.0),
			}, true)
		"vault":
			c.merge({
				"top": Color(0.045, 0.15, 0.12), "horizon": Color(0.38, 0.44, 0.25),
				"ground": Color(0.08, 0.13, 0.10), "horizon_glow": Color(1.0, 0.90, 0.55),
				"sun": Color(1.0, 0.93, 0.62), "sun_size": 0.040,
				"cloud": Color(0.68, 0.72, 0.50), "cloud_shadow": Color(0.08, 0.14, 0.11),
				"cover": 0.42, "cloud_scale": 0.10,
				"stars": 0.45, "moon": 0.35, "moon_color": Color(0.95, 0.95, 0.75),
				"aurora": 0.28, "aurora_color": Color(0.95, 0.85, 0.35),
				"fog": Color(0.26, 0.36, 0.24), "fog_density": 0.0042, "fog_sky": 0.055,
				"sun_light": Color(1.0, 0.92, 0.64), "sun_energy": 0.95,
				"ambient": Color(0.42, 0.56, 0.40), "ambient_energy": 0.72,
				"fill": Color(0.85, 0.80, 0.40), "fill_energy": 0.30,
				"exposure": 1.08, "saturation": 1.12, "glow": 0.68,
				"sun_rot": Vector3(-44.0, 150.0, 0.0), "sun_visual": Vector3(0.32, 0.092, -0.92),
			}, true)
		"barrows":
			c.merge({
				"top": Color(0.07, 0.12, 0.20), "horizon": Color(0.42, 0.52, 0.60),
				"ground": Color(0.12, 0.16, 0.20), "horizon_glow": Color(0.86, 0.82, 0.72),
				"sun": Color(0.86, 0.90, 1.0), "sun_size": 0.032, "sun_glow": 0.50,
				"cloud": Color(0.60, 0.66, 0.74), "cloud_shadow": Color(0.16, 0.21, 0.29),
				"cover": 0.62, "cloud_scale": 0.12, "cloud_speed": 1.2,
				"stars": 0.42, "moon": 0.72, "moon_color": Color(0.82, 0.90, 1.0),
				"moon_dir": Vector3(0.26, 0.152, -0.90),
				"aurora": 0.30, "aurora_color": Color(0.55, 0.82, 1.0),
				"fog": Color(0.48, 0.58, 0.66), "fog_density": 0.0046, "fog_sky": 0.055,
				"sun_light": Color(0.78, 0.86, 1.0), "sun_energy": 0.95,
				"ambient": Color(0.48, 0.58, 0.72), "ambient_energy": 0.76,
				"fill": Color(0.60, 0.76, 1.0), "fill_energy": 0.32,
				"exposure": 1.06, "saturation": 1.08, "glow": 0.62,
				"sun_rot": Vector3(-42.0, 154.0, 0.0), "sun_visual": Vector3(0.30, 0.092, -0.94),
			}, true)
		"frostspine":
			c.merge({
				"top": Color(0.07, 0.28, 0.68), "horizon": Color(0.62, 0.84, 0.97),
				"ground": Color(0.34, 0.44, 0.54), "horizon_glow": Color(1.0, 0.92, 0.80),
				"sun": Color(0.96, 0.98, 1.0), "sun_size": 0.030,
				"cloud": Color(0.99, 0.995, 1.0), "cloud_shadow": Color(0.55, 0.66, 0.82),
				"cover": 0.36, "cloud_speed": 0.9,
				"stars": 0.06, "fog": Color(0.80, 0.89, 0.96), "fog_density": 0.0028,
				"sun_light": Color(0.95, 0.97, 1.0), "sun_energy": 1.55,
				"ambient": Color(0.66, 0.78, 0.94), "ambient_energy": 0.78,
				"fill": Color(0.70, 0.85, 1.0), "fill_energy": 0.30,
				"exposure": 1.02, "saturation": 1.08,
				"sun_rot": Vector3(-38.0, 156.0, 0.0), "sun_visual": Vector3(0.34, 0.092, -0.92),
			}, true)
		"sunscar":
			c.merge({
				"top": Color(0.24, 0.17, 0.50), "horizon": Color(0.99, 0.58, 0.24),
				"ground": Color(0.34, 0.20, 0.12), "horizon_glow": Color(1.0, 0.60, 0.25),
				"sun": Color(1.0, 0.72, 0.36), "sun_size": 0.058, "sun_glow": 1.35,
				"sun_visual": Vector3(0.26, 0.075, -0.96),
				"cloud": Color(1.0, 0.74, 0.50), "cloud_shadow": Color(0.40, 0.22, 0.34),
				"cover": 0.30, "cloud_scale": 0.10, "cloud_speed": 0.8,
				"stars": 0.20, "moon": 0.15,
				"fog": Color(0.90, 0.58, 0.34), "fog_density": 0.0026, "fog_sky": 0.055,
				"sun_light": Color(1.0, 0.74, 0.40), "sun_energy": 1.55,
				"ambient": Color(0.70, 0.50, 0.46), "ambient_energy": 0.66,
				"fill": Color(1.0, 0.60, 0.35), "fill_energy": 0.32,
				"exposure": 1.0, "saturation": 1.18, "contrast": 1.08, "glow": 0.70,
				"sun_rot": Vector3(-34.0, 160.0, 0.0),
			}, true)
		"skyhold":
			c.merge({
				"top": Color(0.06, 0.24, 0.62), "horizon": Color(0.72, 0.90, 1.0),
				"ground": Color(0.36, 0.48, 0.60), "horizon_glow": Color(1.0, 0.95, 0.85),
				"sun": Color(1.0, 0.98, 0.92), "cloud": Color(0.95, 0.98, 1.0),
				"cloud_shadow": Color(0.42, 0.56, 0.78), "cover": 0.58,
				"cloud_scale": 0.14, "cloud_speed": 1.3,
				"stars": 0.25, "moon": 0.30, "aurora": 0.22, "aurora_color": Color(0.50, 0.86, 1.0),
				"fog": Color(0.72, 0.86, 0.97), "fog_density": 0.0032,
				"sun_light": Color(1.0, 0.97, 0.90), "sun_energy": 1.55,
				"ambient": Color(0.60, 0.76, 0.95), "ambient_energy": 0.76,
				"fill": Color(0.68, 0.84, 1.0), "fill_energy": 0.34,
				"exposure": 1.02, "saturation": 1.14,
				"sun_rot": Vector3(-40.0, 152.0, 0.0), "sun_visual": Vector3(0.36, 0.092, -0.92),
			}, true)
		"crown":
			c.merge({
				"top": Color(0.022, 0.012, 0.05), "horizon": Color(0.30, 0.12, 0.46),
				"ground": Color(0.05, 0.03, 0.08), "horizon_glow": Color(0.72, 0.40, 1.0),
				"sun": Color(0.78, 0.55, 1.0), "sun_size": 0.045, "sun_glow": 0.90,
				"cloud": Color(0.42, 0.24, 0.62), "cloud_shadow": Color(0.055, 0.03, 0.10),
				"cover": 0.46, "cloud_scale": 0.10, "cloud_speed": 0.6,
				"stars": 0.95, "moon": 0.85, "moon_color": Color(0.90, 0.78, 1.0),
				"moon_dir": Vector3(0.24, 0.182, -0.91),
				"aurora": 0.60, "aurora_color": Color(0.72, 0.42, 1.0),
				"fog": Color(0.18, 0.10, 0.27), "fog_density": 0.0040, "fog_sky": 0.055,
				"sun_light": Color(0.76, 0.56, 1.0), "sun_energy": 0.95,
				"ambient": Color(0.46, 0.36, 0.72), "ambient_energy": 0.76,
				"fill": Color(0.70, 0.45, 1.0), "fill_energy": 0.36,
				"exposure": 1.12, "saturation": 1.18, "glow": 0.78,
				"sun_rot": Vector3(-42.0, 154.0, 0.0), "sun_visual": Vector3(0.34, 0.092, -0.93),
			}, true)
	return c

func _build_environment() -> void:
	_sky_cfg = _sky_config()
	var cfg := _sky_cfg
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter("sky_top", cfg["top"])
	_sky_mat.set_shader_parameter("sky_horizon", cfg["horizon"])
	_sky_mat.set_shader_parameter("ground_color", cfg["ground"])
	_sky_mat.set_shader_parameter("horizon_glow", cfg["horizon_glow"])
	_sky_mat.set_shader_parameter("sun_dir", (cfg["sun_visual"] as Vector3).normalized())
	_sky_mat.set_shader_parameter("sun_color", cfg["sun"])
	_sky_mat.set_shader_parameter("sun_size", float(cfg["sun_size"]))
	_sky_mat.set_shader_parameter("sun_glow", float(cfg["sun_glow"]))
	_sky_mat.set_shader_parameter("moon_dir", (cfg["moon_dir"] as Vector3).normalized())
	_sky_mat.set_shader_parameter("moon_color", cfg["moon_color"])
	_sky_mat.set_shader_parameter("moon_strength", float(cfg["moon"]))
	_sky_mat.set_shader_parameter("moon_tex", MOON_TEX)
	_sky_mat.set_shader_parameter("cloud_tex", SKY_CLOUD_TEX)
	_sky_mat.set_shader_parameter("cloud_color", cfg["cloud"])
	_sky_mat.set_shader_parameter("cloud_shadow", cfg["cloud_shadow"])
	_sky_mat.set_shader_parameter("cloud_cover", float(cfg["cover"]))
	_sky_mat.set_shader_parameter("cloud_scale", float(cfg["cloud_scale"]))
	_sky_mat.set_shader_parameter("cloud_speed", float(cfg["cloud_speed"]))
	_sky_mat.set_shader_parameter("stars_tex", STARS_TEX)
	_sky_mat.set_shader_parameter("star_strength", float(cfg["stars"]))
	_sky_mat.set_shader_parameter("aurora_color", cfg["aurora_color"])
	_sky_mat.set_shader_parameter("aurora_strength", float(cfg["aurora"]))
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = cfg["ambient"]
	env.ambient_light_energy = float(cfg["ambient_energy"])
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(cfg["exposure"])
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(cfg["contrast"])
	env.adjustment_saturation = float(cfg["saturation"])
	env.glow_enabled = true
	env.glow_intensity = float(cfg["glow"])
	env.glow_strength = 0.9
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = cfg["fog"]
	env.fog_light_energy = 1.0
	env.fog_density = float(cfg["fog_density"])
	env.fog_sky_affect = float(cfg["fog_sky"])
	env.fog_sun_scatter = 0.25
	env.fog_aerial_perspective = 0.35
	_environment = env
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.light_color = cfg["sun_light"]
	_sun.light_energy = float(cfg["sun_energy"])
	_sun.rotation_degrees = cfg["sun_rot"]
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 120.0
	_sun.directional_shadow_split_1 = 0.22
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.8
	_sun.shadow_blur = 1.5
	_sun.light_angular_distance = 0.8
	add_child(_sun)
	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.light_color = cfg["fill"]
	fill.light_energy = float(cfg["fill_energy"])
	fill.rotation_degrees = Vector3(-16.0, 142.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)
	if region_id in ["whisperwood", "vault", "crown", "barrows"]:
		var moon_light := OmniLight3D.new()
		moon_light.name = "MoonGlow"
		moon_light.light_color = cfg["moon_color"]
		moon_light.light_energy = 0.75
		moon_light.omni_range = 42.0
		moon_light.position = Vector3(-12, 26, -18)
		add_child(moon_light)

func _build_cloud_layer() -> void:
	var cfg := _sky_cfg
	var base_col: Color = cfg.get("cloud", Color(0.98, 0.97, 0.95))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = CLOUD_TEX
	mat.albedo_color = base_col.lerp(Color.WHITE, 0.25)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.disable_fog = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.render_priority = -2
	var count := 18
	for i in count:
		var quad := QuadMesh.new()
		var w := _decor_rng.randf_range(30.0, 62.0)
		quad.size = Vector2(w, w * _decor_rng.randf_range(0.36, 0.46))
		var node := MeshInstance3D.new()
		node.name = "Cloud%02d" % i
		node.mesh = quad
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := TAU * float(i) / float(count) + _decor_rng.randf_range(-0.22, 0.22)
		var radius := _decor_rng.randf_range(78.0, 150.0)
		var y := _decor_rng.randf_range(40.0, 74.0)
		node.position = Vector3(cos(ang) * radius, y, sin(ang) * radius)
		add_child(node)
		_clouds.append({
			"node": node, "angle": ang, "radius": radius, "y": y,
			"speed": _decor_rng.randf_range(0.006, 0.016) * (1.0 if i % 2 == 0 else -1.0),
			"phase": _decor_rng.randf() * TAU,
		})

func _update_clouds() -> void:
	for i in _clouds.size():
		var c: Dictionary = _clouds[i]
		var node := c["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var ang := float(c["angle"]) + _time * float(c["speed"])
		var radius := float(c["radius"])
		node.position = Vector3(
			cos(ang) * radius,
			float(c["y"]) + sin(_time * 0.08 + float(c["phase"])) * 1.6,
			sin(ang) * radius
		)

func _build_distant_scenery() -> void:
	var cfg := _sky_cfg
	var ground: Color = profile.get("ground", Color(0.3, 0.4, 0.3))
	var fog_col: Color = cfg.get("fog", Color(0.7, 0.78, 0.76))
	var stone_col: Color = ground.lerp(fog_col, 0.42).darkened(0.16)
	if region_id in ["frostspine", "skyhold"]:
		stone_col = Color(0.46, 0.58, 0.72)
	elif region_id == "cinder":
		stone_col = Color(0.24, 0.13, 0.12)
	elif region_id == "crown":
		stone_col = Color(0.15, 0.11, 0.26)
	elif region_id == "sunscar":
		stone_col = Color(0.52, 0.32, 0.24)
	elif region_id == "barrows":
		stone_col = Color(0.26, 0.33, 0.40)
	var rock_mat := _material(stone_col, SurfaceKit.KIND_ROCK, 0.0, {
		"pattern_scale": 0.105, "tex_scale": 1.0, "bump": 0.35, "detail": 0.9, "roughness": 0.95,
	})
	var snow_mat := _material(Color(0.80, 0.88, 0.96), SurfaceKit.KIND_ROCK, 0.0, {
		"pattern_scale": 0.14, "tex_scale": 0.9, "bump": 0.3, "detail": 0.8,
	})
	var ridge_mat := _material(stone_col.darkened(0.12).lerp(fog_col, 0.22), SurfaceKit.KIND_ROCK, 0.0, {
		"pattern_scale": 0.12, "tex_scale": 1.0, "bump": 0.3, "detail": 0.8,
	})
	var cold := region_id in ["frostspine", "skyhold"]
	# Outer mountain ring (40 stylised massifs, two peaks each) kept low on the
	# horizon so the living sky owns the upper half of every vista.
	var count := 40
	for i in count:
		var ang := TAU * float(i) / float(count) + _decor_rng.randf_range(-0.05, 0.05)
		var radius := _decor_rng.randf_range(148.0, 186.0)
		var height := _decor_rng.randf_range(20.0, 40.0)
		if i % 5 == 0:
			height *= 1.28
		var base := _decor_rng.randf_range(24.0, 38.0)
		var x := cos(ang) * radius
		var z := sin(ang) * radius
		var peak := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = base
		cone.height = height
		cone.radial_segments = 7
		cone.rings = 2
		peak.mesh = cone
		peak.material_override = rock_mat
		peak.position = Vector3(x, height * 0.5 - 9.0, z)
		peak.rotation.y = _decor_rng.randf_range(0.0, TAU)
		peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(peak)
		var shoulder := MeshInstance3D.new()
		var cone2 := CylinderMesh.new()
		var h2 := height * _decor_rng.randf_range(0.55, 0.78)
		cone2.top_radius = 0.0
		cone2.bottom_radius = base * _decor_rng.randf_range(0.62, 0.82)
		cone2.height = h2
		cone2.radial_segments = 6
		cone2.rings = 2
		shoulder.mesh = cone2
		shoulder.material_override = rock_mat
		var side := ang + (0.42 if i % 2 == 0 else -0.42)
		shoulder.position = Vector3(cos(side) * radius + _decor_rng.randf_range(-8, 8), h2 * 0.5 - 9.0, sin(side) * radius + _decor_rng.randf_range(-8, 8))
		shoulder.rotation.y = _decor_rng.randf_range(0.0, TAU)
		shoulder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shoulder)
		if cold and height > 32.0:
			var cap := MeshInstance3D.new()
			var cap_mesh := CylinderMesh.new()
			cap_mesh.top_radius = 0.0
			cap_mesh.bottom_radius = base * 0.4
			cap_mesh.height = height * 0.34
			cap_mesh.radial_segments = 7
			cap_mesh.rings = 1
			cap.mesh = cap_mesh
			cap.material_override = snow_mat
			cap.position = Vector3(x, height - 9.0 - height * 0.17, z)
			cap.rotation.y = peak.rotation.y
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(cap)
	# Low near ridge that hides the terrain rim behind a rolling skyline.
	for i in 44:
		var ang := TAU * float(i) / 44.0 + _decor_rng.randf_range(-0.04, 0.04)
		var radius := _decor_rng.randf_range(92.0, 104.0)
		var h := _decor_rng.randf_range(4.0, 10.0)
		var hill := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.0
		hm.bottom_radius = _decor_rng.randf_range(14.0, 22.0)
		hm.height = h
		hm.radial_segments = 6
		hm.rings = 1
		hill.mesh = hm
		hill.material_override = ridge_mat
		hill.position = Vector3(cos(ang) * radius, h * 0.5 - 1.5, sin(ang) * radius)
		hill.rotation.y = _decor_rng.randf_range(0.0, TAU)
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hill)
	# Distant tree line for forested realms.
	if region_id in ["hearthmere", "whisperwood", "vault", "furrows"]:
		var leaf_col := _flora_colors[0].darkened(0.50).lerp(fog_col, 0.30)
		var leaf_mat := _material(leaf_col, SurfaceKit.KIND_FOLIAGE, 0.0, {
			"pattern_scale": 0.09, "tex_scale": 1.1, "bump": 0.25, "detail": 1.0,
		})
		var tree_count := 96 if region_id != "furrows" else 50
		for i in tree_count:
			var ang := TAU * float(i) / float(tree_count) + _decor_rng.randf_range(-0.05, 0.05)
			var radius := _decor_rng.randf_range(88.0, 105.0)
			var th := _decor_rng.randf_range(6.0, 10.5)
			var tr := _decor_rng.randf_range(2.4, 4.0)
			var tree := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.0
			tc.bottom_radius = tr
			tc.height = th
			tc.radial_segments = 6
			tc.rings = 2
			tree.mesh = tc
			tree.material_override = leaf_mat
			tree.position = Vector3(cos(ang) * radius, th * 0.5 + _decor_rng.randf_range(0.0, 2.0), sin(ang) * radius)
			tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(tree)
			# Second lower tier to read as a fuller conifer silhouette.
			var tier := MeshInstance3D.new()
			var tc2 := CylinderMesh.new()
			tc2.top_radius = 0.0
			tc2.bottom_radius = tr * 1.25
			tc2.height = th * 0.62
			tc2.radial_segments = 6
			tc2.rings = 1
			tier.mesh = tc2
			tier.material_override = leaf_mat
			tier.position = Vector3(tree.position.x, th * 0.3 + 0.8, tree.position.z)
			tier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(tier)

func _terrain_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	var ground: Color = profile.get("ground", Color(0.3, 0.4, 0.25))
	var earth := ground.darkened(0.24)
	var stone := ground.lightened(0.22)
	match region_id:
		"furrows":
			earth = Color(0.38, 0.27, 0.12)
			stone = Color(0.72, 0.62, 0.36)
		"greyspire":
			earth = Color(0.20, 0.22, 0.24)
			stone = Color(0.52, 0.58, 0.64)
		"cinder":
			earth = Color(0.14, 0.075, 0.06)
			stone = Color(0.39, 0.17, 0.11)
		"barrows":
			earth = Color(0.18, 0.21, 0.23)
			stone = Color(0.46, 0.49, 0.52)
		"crown":
			earth = Color(0.07, 0.06, 0.11)
			stone = Color(0.30, 0.22, 0.40)
		"whisperwood":
			earth = Color(0.08, 0.22, 0.14)
			stone = Color(0.22, 0.42, 0.34)
		"tideglass":
			earth = Color(0.43, 0.36, 0.23)
			stone = Color(0.73, 0.69, 0.56)
		"frostspine":
			earth = Color(0.36, 0.46, 0.52)
			stone = Color(0.84, 0.91, 0.97)
		"sunscar":
			earth = Color(0.48, 0.25, 0.12)
			stone = Color(0.91, 0.64, 0.36)
		"skyhold":
			earth = Color(0.29, 0.39, 0.45)
			stone = Color(0.69, 0.80, 0.86)
	var ground_tex: Texture2D = null
	var tex_path := WORLD_TEX + "ground_%s.png" % region_id
	if ResourceLoader.exists(tex_path):
		ground_tex = load(tex_path) as Texture2D
	if ground_tex == null:
		ground_tex = load(WORLD_TEX + "ground_hearthmere.png") as Texture2D
	material.set_shader_parameter("ground_tex", ground_tex)
	material.set_shader_parameter("rock_tex", ROCK_TEX)
	# The authored ground texture carries the biome palette; grass_color is
	# only a gentle grade multiplier from here on.
	var grade := Color(1.0, 1.0, 1.0)
	if region_id == "cinder":
		grade = Color(1.05, 0.98, 0.95)
	elif region_id == "crown":
		grade = Color(1.04, 0.98, 1.06)
	elif region_id == "hearthmere":
		grade = Color(1.02, 1.04, 0.98)
	elif region_id == "furrows":
		grade = Color(1.04, 1.0, 0.94)
	material.set_shader_parameter("grass_color", grade)
	material.set_shader_parameter("earth_color", earth)
	material.set_shader_parameter("stone_color", stone)
	material.set_shader_parameter("detail_scale", 0.115 if region_id in ["furrows", "hearthmere"] else 0.10)
	material.set_shader_parameter("rock_amount", 0.74)
	material.set_shader_parameter("earth_amount", 0.12 if region_id in ["cinder", "sunscar", "tideglass"] else 0.20)
	material.set_shader_parameter("brightness", 1.05)
	material.set_shader_parameter("bump_strength", 0.24)
	material.set_shader_parameter("glow_boost", 0.75 if region_id == "cinder" else 0.0)
	return material

func _height(x: float, z: float) -> float:
	var seed_v := float(profile.get("seed", 1))
	var broad := sin(x * 0.040 + seed_v * 0.03) * 2.4 + cos(z * 0.036) * 1.9
	var ridges := sin((x + z * 0.46) * 0.070) * 1.5 + cos((z - x * 0.38) * 0.10) * 0.9
	var r := Vector2(x, z).length()
	var radial := r / 70.0
	match str(profile.get("landform", "valley")):
		"valley": broad -= radial * 2.4
		"terraces": broad += floor((z + 80.0) / 26.0) * 0.8
		"ridge": broad += absf(x * 0.06 + sin(z * 0.035)) * 9.0
		"forest_basin":
			broad -= radial * 2.6
			ridges *= 0.65
		"sunken_ruin": broad -= maxf(0.0, 1.0 - radial) * 4.0
		"caldera": broad += radial * 3.0 - maxf(0.0, 1.0 - radial) * 5.0
		"moor": broad += sin(z * 0.085) * 1.4 + cos(x * 0.10) * 1.1
		"rift_island": broad += radial * 4.5 + sin(x * 0.08) * 2.0
		"shore": broad += sin(z * 0.06) * 1.8
		"peaks": broad += absf(sin(x * 0.09) * cos(z * 0.06)) * 12.0 + radial * 2.0
		"dunes": broad += sin(x * 0.07 + z * 0.035) * 3.6 + sin(z * 0.09) * 2.2
	var town_smooth := smoothstep(15.0, 34.0, r)
	var center_shape := broad * 0.32 + ridges * 0.26
	var height := lerpf(0.0, center_shape, town_smooth)
	# Playable rim stays near the portals; real mountains rise only beyond them.
	var rim := smoothstep(73.0, 88.0, maxf(absf(x), absf(z)))
	height += rim * 5.0
	if str(profile.get("landform", "")) == "shore":
		height = lerpf(height, -1.4, smoothstep(67.0, 80.0, r))
	return height

func surface_height(x: float, z: float) -> float:
	return _height(x, z)

func _ground_y(x: float, z: float) -> float:
	# Town plaza / portal pads sit at a comfortable constant height.
	var r := Vector2(x, z).length()
	if r < 13.0:
		return 0.0
	return _height(x, z)

func _build_land() -> void:
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var uvs := PackedVector2Array()
	var cells := 84
	var extent := RegionAtlas.MAP_SIZE * 0.5
	var step := RegionAtlas.MAP_SIZE / float(cells)
	for z in range(cells + 1):
		for x in range(cells + 1):
			var px := -extent + float(x) * step
			var pz := -extent + float(z) * step
			vertices.append(Vector3(px, _height(px, pz), pz))
			var dx := _height(px + 0.2, pz) - _height(px - 0.2, pz)
			var dz := _height(px, pz + 0.2) - _height(px, pz - 0.2)
			normals.append(Vector3(-dx, 0.35, -dz).normalized())
			uvs.append(Vector2(float(x) / cells, float(z) / cells))
	for z in cells:
		for x in cells:
			var i := z * (cells + 1) + x
			# Godot front faces wind clockwise: keep the surface facing up so the
			# character controller and its trimesh collider both see the ground.
			indices.append_array(PackedInt32Array([i, i + 1, i + cells + 1, i + 1, i + cells + 2, i + cells + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _terrain_material())
	if region_id == "tideglass":
		var sea := MeshInstance3D.new()
		sea.name = "MoonTide"
		var sea_mesh := PlaneMesh.new()
		sea_mesh.size = Vector2(RegionAtlas.MAP_SIZE + 90.0, RegionAtlas.MAP_SIZE + 90.0)
		sea.mesh = sea_mesh
		sea.position = Vector3(0.0, -0.72, 0.0)
		sea.material_override = _material(Color(0.08, 0.38, 0.52), SurfaceKit.KIND_WATER, 0.12, {"detail": 1.2, "wetness": 0.55})
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sea)
	var land := MeshInstance3D.new()
	land.name = "RegionalHeightfield"
	land.mesh = mesh
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var terrain_shape := mesh.create_trimesh_shape()
	# Double-sided terrain collision: even an unexpectedly wound triangle or a
	# stray edge can never let the hero slip through the world floor.
	if terrain_shape is ConcavePolygonShape3D:
		terrain_shape.backface_collision = true
	collision.shape = terrain_shape
	body.add_child(collision)
	add_child(body)
	var bounds := StaticBody3D.new()
	bounds.name = "WorldRim"
	add_child(bounds)
	for side in 4:
		var wall := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(RegionAtlas.MAP_SIZE, 24.0, 2.5) if side < 2 else Vector3(2.5, 24.0, RegionAtlas.MAP_SIZE)
		wall.shape = shape
		match side:
			0: wall.position = Vector3(0, 9, -extent)
			1: wall.position = Vector3(0, 9, extent)
			2: wall.position = Vector3(-extent, 9, 0)
			_: wall.position = Vector3(extent, 9, 0)
		bounds.add_child(wall)
		# Walkable flat pad at each waygate so the rim never swallows a portal.
	# Town plateau collider is unnecessary: height is 0 within the plaza.

func _build_settlement() -> void:
	var hub := Node3D.new()
	hub.name = "Kingdom_%s" % str(profile.get("town", "Camp")).replace(" ", "")
	add_child(hub)
	_city_info = REALM_CITY.build(self, hub)
	var accent: Color = profile.get("accent", Color.WHITE)
	# Waystone at the north of the plaza.
	_add_point("waystone", "waystone", _city_anchor("waystone"), "Waystone of %s" % str(profile.get("name", region_id)), accent)
	# Guild board, forge, inn and market stall anchor the kingdom services.
	_add_point("guild_board", "guild", _city_anchor("guild_board"), "Adventurers' Guild", accent)
	_add_point("forge_service", "service", _city_anchor("forge"), "%s Regional Forge" % str(profile.get("town", "Town")), Color(1.0, 0.48, 0.24), "", 1, "", "forge")
	_add_point("inn_service", "service", _city_anchor("inn"), "%s Wayfarer's Inn" % str(profile.get("town", "Town")), Color(1.0, 0.69, 0.34), "", 1, "", "inn")
	_add_point("market_stall", "service", _city_anchor("market_stall"), "%s Market Stall" % str(profile.get("town", "Town")), accent, "", 1, "", "shop")
	_spawn_townsfolk(hub)

func _city_anchor(key: String) -> Vector3:
	var v: Vector2 = RealmCity.ANCHORS.get(key, Vector2.ZERO)
	return Vector3(v.x, _ground_y(v.x, v.y), v.y)

func kingdom_info() -> Dictionary:
	return _city_info

func _town_palette(style: String) -> Array:
	match style:
		"farm": return [Color(0.62, 0.48, 0.28), Color(0.54, 0.38, 0.22), Color(0.72, 0.60, 0.38), Color(0.46, 0.34, 0.2)]
		"moss": return [Color(0.20, 0.32, 0.24), Color(0.28, 0.4, 0.3), Color(0.3, 0.28, 0.22), Color(0.16, 0.26, 0.22)]
		"stone": return [Color(0.42, 0.45, 0.48), Color(0.36, 0.39, 0.44), Color(0.5, 0.48, 0.44), Color(0.3, 0.33, 0.38)]
		"basalt": return [Color(0.24, 0.18, 0.16), Color(0.32, 0.2, 0.16), Color(0.18, 0.15, 0.15), Color(0.4, 0.24, 0.16)]
		"ruin": return [Color(0.25, 0.34, 0.3), Color(0.32, 0.4, 0.35), Color(0.24, 0.28, 0.28), Color(0.4, 0.42, 0.36)]
		"coastal": return [Color(0.66, 0.62, 0.5), Color(0.5, 0.58, 0.6), Color(0.72, 0.68, 0.56), Color(0.42, 0.52, 0.56)]
		"barrow": return [Color(0.28, 0.31, 0.36), Color(0.34, 0.36, 0.4), Color(0.22, 0.25, 0.3), Color(0.42, 0.42, 0.44)]
		"snow": return [Color(0.62, 0.68, 0.74), Color(0.48, 0.46, 0.44), Color(0.74, 0.8, 0.86), Color(0.4, 0.42, 0.48)]
		"sandstone": return [Color(0.76, 0.58, 0.34), Color(0.62, 0.44, 0.26), Color(0.86, 0.72, 0.48), Color(0.52, 0.36, 0.22)]
		"aether": return [Color(0.62, 0.72, 0.84), Color(0.48, 0.58, 0.72), Color(0.78, 0.84, 0.92), Color(0.38, 0.46, 0.62)]
		"void": return [Color(0.2, 0.16, 0.28), Color(0.28, 0.2, 0.36), Color(0.16, 0.14, 0.24), Color(0.36, 0.26, 0.46)]
	return [Color(0.38, 0.26, 0.18), Color(0.50, 0.38, 0.25), Color(0.28, 0.31, 0.34), Color(0.46, 0.34, 0.22)]

func _build_house(parent: Node3D, position: Vector3, wall_color: Color, index: int, style: String) -> void:
	var root := Node3D.new()
	root.position = Vector3(position.x, _ground_y(position.x, position.z), position.z)
	root.rotation.y = float(index) * TAU / 8.0 + PI * 0.5
	parent.add_child(root)
	var building_body := StaticBody3D.new()
	building_body.position.y = 1.45
	var building_shape := CollisionShape3D.new()
	var building_box := BoxShape3D.new()
	building_box.size = Vector3(6.0, 2.8, 4.6)
	building_shape.shape = building_box
	building_body.add_child(building_shape)
	root.add_child(building_body)
	var wall_kind := SurfaceKit.KIND_PLANKS
	if style in ["stone", "barrow", "ruin", "void", "aether"]:
		wall_kind = SurfaceKit.KIND_MASONRY
	elif style == "sandstone" or style == "coastal" or style == "snow":
		wall_kind = SurfaceKit.KIND_ROCK
	var wall := _material(wall_color, SurfaceKit.KIND_MASONRY if wall_kind == SurfaceKit.KIND_MASONRY else wall_kind)
	var roof := _material(wall_color.darkened(0.42), SurfaceKit.KIND_ROCK)
	_add_box(root, Vector3(0, 1.45, 0), Vector3(6.2, 2.8, 4.8), wall)
	var prism := MeshInstance3D.new()
	var prism_mesh := PrismMesh.new()
	prism_mesh.size = Vector3(7.0, 2.3, 5.4)
	prism_mesh.left_to_right = 0.5
	prism.mesh = prism_mesh
	prism.material_override = roof
	prism.position = Vector3(0, 3.7, 0)
	root.add_child(prism)
	if style == "sandstone" or style == "void":
		var dome := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.6
		sphere.height = 1.8
		sphere.is_hemisphere = true
		dome.mesh = sphere
		dome.material_override = _material(profile.get("accent", Color.WHITE).darkened(0.25), SurfaceKit.KIND_CRYSTAL, 0.25)
		dome.position = Vector3(0, 4.6, 0)
		root.add_child(dome)
	var door := _material(Color(0.15, 0.10, 0.07), SurfaceKit.KIND_PLANKS)
	_add_box(root, Vector3(0, 0.92, -2.44), Vector3(0.9, 1.85, 0.12), door)
	for side in [-1.0, 1.0]:
		_add_box(root, Vector3(side * 1.65, 1.74, -2.48), Vector3(0.82, 0.72, 0.1), _material(profile.get("accent", Color(0.7, 0.8, 0.9)).darkened(0.22), SurfaceKit.KIND_CRYSTAL, 0.22))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.1, -3.1)
	lamp.light_color = profile.get("accent", Color(1.0, 0.7, 0.4))
	lamp.light_energy = 0.45
	lamp.omni_range = 5.0
	root.add_child(lamp)

func _build_sign(parent: Node3D, position: Vector3, title: String) -> void:
	var post := _material(Color(0.24, 0.16, 0.1), SurfaceKit.KIND_PLANKS)
	_add_box(parent, position + Vector3(0, 1.0, 0), Vector3(0.18, 2.0, 0.18), post)
	_add_box(parent, position + Vector3(0, 1.75, 0), Vector3(2.6, 0.68, 0.2), _material(Color(0.2, 0.14, 0.09), SurfaceKit.KIND_PLANKS))
	var label := Label3D.new()
	label.text = title.to_upper()
	label.font_size = 24
	label.pixel_size = 0.0075
	label.position = position + Vector3(0, 1.76, -0.13)
	label.modulate = profile.get("accent", Color.WHITE).lightened(0.3)
	label.outline_size = 5
	label.outline_modulate = Color(0.04, 0.03, 0.02)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)

func _spawn_townsfolk(parent: Node3D) -> void:
	var orders := ["guildmaster", "quartermaster", "merchant", "smith", "healer", "innkeeper", "guide"]
	var roles := ["guildmaster", "quartermaster", "merchant", "smith", "healer", "innkeeper", "guide"]
	for i in orders.size():
		var role := str(roles[i])
		var p := _city_anchor(role)
		var npc := TOWNSFOLK_SCENE.instantiate() as StaticBody3D
		npc.name = "Npc_%s" % role
		npc.set("npc_id", "%s:%s" % [role, region_id])
		npc.set("display_name", RealmLore.role_name(region_id, role))
		npc.set("role", role)
		npc.set("wander_radius", 1.0 if role == "guide" else 1.6)
		npc.set("wander_speed", 0.55)
		npc.set("robe_color", _flora_colors[i % _flora_colors.size()])
		npc.set("trim_color", _town_trim(role))
		npc.set("accent_color", profile.get("accent", Color(0.62, 0.48, 0.24)).darkened(0.12))
		npc.set("carries_lantern", role in ["guide", "innkeeper", "healer"])
		npc.set("has_beard", role in ["guildmaster", "smith", "innkeeper"])
		npc.set("hat_style", _town_hat(role, i))
		npc.position = p
		parent.add_child(npc)
	var villagers := RealmLore.villagers(region_id)
	for i in RealmCity.VILLAGER_SPOTS.size():
		var v2: Vector2 = RealmCity.VILLAGER_SPOTS[i]
		var vname := str(villagers[i % villagers.size()]) if not villagers.is_empty() else "Townsfolk"
		var npc_v := TOWNSFOLK_SCENE.instantiate() as StaticBody3D
		npc_v.name = "Villager_%d" % i
		npc_v.set("npc_id", "villager:%s:%s" % [region_id, vname])
		npc_v.set("display_name", vname)
		npc_v.set("role", "villager")
		npc_v.set("wander_radius", float(RealmCity.VILLAGER_WANDER[i]))
		npc_v.set("wander_speed", 0.48)
		npc_v.set("robe_color", _flora_colors[(i + 1) % _flora_colors.size()])
		npc_v.set("trim_color", Color(0.6, 0.48, 0.26))
		npc_v.set("hat_style", ["kerchief", "cap", "hood"][i % 3])
		npc_v.position = Vector3(v2.x, _ground_y(v2.x, v2.y), v2.y)
		parent.add_child(npc_v)

func _town_trim(role: String) -> Color:
	match role:
		"guildmaster": return Color(0.86, 0.68, 0.28)
		"quartermaster": return Color(0.64, 0.52, 0.3)
		"merchant": return Color(0.8, 0.44, 0.3)
		"smith": return Color(0.42, 0.42, 0.46)
		"healer": return Color(0.62, 0.82, 0.68)
		"innkeeper": return Color(0.78, 0.54, 0.28)
	return Color(0.58, 0.62, 0.72)

func _town_hat(role: String, index: int) -> String:
	match role:
		"guildmaster": return "hood"
		"quartermaster": return "cap"
		"merchant": return "kerchief"
		"smith": return "cap"
		"healer": return "hood"
		"innkeeper": return "bald"
	return "cap" if index % 2 == 0 else "hood"

func _ground_cover_style() -> Dictionary:
	match region_id:
		"furrows":
			return {"tint": Color(1.06, 0.98, 0.62), "density": 1.0, "ferns": 0.35, "flowers": 1.15, "wind": 0.115, "flower_tint": Color(1.0, 0.95, 0.78)}
		"tideglass":
			return {"tint": Color(0.80, 1.0, 0.86), "density": 0.82, "ferns": 0.55, "flowers": 0.85, "wind": 0.105, "flower_tint": Color(0.86, 1.0, 0.96)}
		"whisperwood":
			return {"tint": Color(0.62, 0.92, 0.72), "density": 1.3, "ferns": 1.55, "flowers": 0.55, "wind": 0.07, "flower_tint": Color(0.78, 0.96, 0.86)}
		"greyspire":
			return {"tint": Color(0.78, 0.88, 0.86), "density": 0.68, "ferns": 0.22, "flowers": 0.35, "wind": 0.10, "flower_tint": Color(0.84, 0.9, 1.0)}
		"cinder":
			return {"tint": Color(0.95, 0.55, 0.38), "density": 0.34, "ferns": 0.0, "flowers": 0.22, "wind": 0.06, "flower_tint": Color(1.0, 0.62, 0.35)}
		"vault":
			return {"tint": Color(0.70, 0.95, 0.72), "density": 1.02, "ferns": 1.25, "flowers": 0.72, "wind": 0.07, "flower_tint": Color(0.86, 1.0, 0.8)}
		"barrows":
			return {"tint": Color(0.72, 0.86, 0.92), "density": 0.72, "ferns": 0.32, "flowers": 0.45, "wind": 0.10, "flower_tint": Color(0.82, 0.92, 1.0)}
		"frostspine":
			return {"tint": Color(0.86, 0.96, 1.0), "density": 0.46, "ferns": 0.0, "flowers": 0.26, "wind": 0.09, "flower_tint": Color(0.86, 0.94, 1.0)}
		"sunscar":
			return {"tint": Color(1.05, 0.86, 0.55), "density": 0.34, "ferns": 0.0, "flowers": 0.30, "wind": 0.085, "flower_tint": Color(1.0, 0.84, 0.5)}
		"skyhold":
			return {"tint": Color(0.82, 0.96, 1.0), "density": 0.76, "ferns": 0.22, "flowers": 0.62, "wind": 0.13, "flower_tint": Color(0.88, 0.96, 1.0)}
		"crown":
			return {"tint": Color(0.72, 0.56, 0.95), "density": 0.36, "ferns": 0.0, "flowers": 0.42, "wind": 0.06, "flower_tint": Color(1.0, 0.78, 1.0)}
	return {"tint": Color(0.80, 0.93, 0.70), "density": 1.18, "ferns": 0.8, "flowers": 1.2, "wind": 0.09}

func _card_material(tex: Texture2D, tint: Color, wind: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_CARD_SHADER
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("wind_strength", wind)
	mat.set_shader_parameter("wind_speed", 1.35)
	mat.set_shader_parameter("alpha_cutoff", 0.42)
	mat.set_shader_parameter("brightness", 0.96)
	return mat

func _cross_card_mesh(width: float, height: float) -> ArrayMesh:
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

func _ground_card_y(x: float, z: float) -> float:
	var gy := _height(x, z)
	if region_id == "tideglass" and gy < -0.55:
		return NAN
	if region_id in ["skyhold", "crown"] and gy < -4.5:
		return NAN
	return gy

func _scatter_cards(node_name: String, mat: Material, mesh: ArrayMesh, count: int, r_min: float, r_max: float, s_min: float, s_max: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var placed := 0
	for i in count:
		if placed >= count:
			break
		var a := _decor_rng.randf_range(0.0, TAU)
		var r := sqrt(_decor_rng.randf_range(r_min * r_min, r_max * r_max))
		var x := cos(a) * r
		var z := sin(a) * r
		var gy := _ground_card_y(x, z)
		if is_nan(gy):
			continue
		var s := _decor_rng.randf_range(s_min, s_max)
		var sy := s * _decor_rng.randf_range(0.82, 1.22)
		var basis := Basis(Vector3.UP, _decor_rng.randf_range(0.0, TAU)).scaled(Vector3(s, sy, s))
		mm.set_instance_transform(placed, Transform3D(basis, Vector3(x, gy - 0.03, z)))
		placed += 1
	mm.visible_instance_count = placed
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return inst

func _scatter_clusters(node_name: String, mat: Material, mesh: ArrayMesh, clusters: int, per_cluster: int, r_min: float, r_max: float, s_min: float, s_max: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = clusters * per_cluster
	var placed := 0
	for c in clusters:
		var ca := _decor_rng.randf_range(0.0, TAU)
		var cr := sqrt(_decor_rng.randf_range(r_min * r_min, r_max * r_max))
		var cx := cos(ca) * cr
		var cz := sin(ca) * cr
		var spread := _decor_rng.randf_range(2.0, 4.2)
		for k in per_cluster:
			if placed >= mm.instance_count:
				break
			var oa := _decor_rng.randf_range(0.0, TAU)
			var orad := sqrt(_decor_rng.randf()) * spread
			var x := cx + cos(oa) * orad
			var z := cz + sin(oa) * orad
			var gy := _ground_card_y(x, z)
			if is_nan(gy):
				continue
			var s := _decor_rng.randf_range(s_min, s_max)
			var sy := s * _decor_rng.randf_range(0.85, 1.2)
			var basis := Basis(Vector3.UP, _decor_rng.randf_range(0.0, TAU)).scaled(Vector3(s, sy, s))
			mm.set_instance_transform(placed, Transform3D(basis, Vector3(x, gy - 0.03, z)))
			placed += 1
	mm.visible_instance_count = placed
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return inst

func _build_ground_cover() -> void:
	var st := _ground_cover_style()
	var tint: Color = st.get("tint", Color(0.92, 1.0, 0.82))
	var wind := float(st.get("wind", 0.09))
	var density := float(st.get("density", 1.0))
	var grass_mat := _card_material(GRASS_TEX, tint, wind)
	var grass_mesh := _cross_card_mesh(0.9, 0.74)
	var grass := _scatter_cards("GrassCover", grass_mat, grass_mesh, int(3600.0 * density), 8.5, 78.0, 0.52, 1.12)
	_feature_note("ground_cover_grass", grass)
	if float(st.get("ferns", 0.0)) > 0.01:
		var fern_tint := tint.lerp(Color(0.85, 1.0, 0.8), 0.35)
		var fern_mat := _card_material(FERN_TEX, fern_tint, wind * 0.9)
		var fern_mesh := _cross_card_mesh(1.2, 0.8)
		_scatter_cards("FernCover", fern_mat, fern_mesh, int(560.0 * float(st["ferns"])), 11.0, 72.0, 0.6, 1.2)
	if float(st.get("flowers", 0.0)) > 0.01:
		var flower_mat := _card_material(FLOWER_TEX, st.get("flower_tint", Color(1, 1, 1)), wind * 1.15)
		var flower_mesh := _cross_card_mesh(0.72, 0.72)
		_scatter_clusters("Wildflowers", flower_mat, flower_mesh, int(36.0 * float(st["flowers"])), 9, 10.0, 70.0, 0.65, 1.22)

func _feature_note(key: String, node: Node3D) -> void:
	if node != null:
		node.set_meta("cover_kind", key)

func _build_terrain_details() -> void:
	var forest := region_id in ["hearthmere", "whisperwood", "vault", "furrows"]
	var rocks := _material(profile.get("ground", Color(0.3, 0.4, 0.3)).darkened(0.23), SurfaceKit.KIND_ROCK)
	var scatter := 190
	for i in scatter:
		var angle := _rng.randf_range(0, TAU)
		var radius := _rng.randf_range(24, 70)
		var x := cos(angle) * radius
		var z := sin(angle) * radius
		if x * x + z * z < 24.0 * 24.0:
			continue
		var pos := Vector3(x, _height(x, z), z)
		if forest and i % 4 == 0 and x * x + z * z < 64.0 * 64.0:
			_build_tree(pos, i)
		elif i % 5 == 0 or region_id in ["cinder", "barrows", "crown", "greyspire", "vault", "frostspine", "sunscar"]:
			var rock := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = _rng.randf_range(0.5, 1.7)
			mesh.height = mesh.radius * _rng.randf_range(0.6, 1.3)
			mesh.radial_segments = 7
			mesh.rings = 4
			rock.mesh = mesh
			rock.material_override = rocks
			rock.position = pos + Vector3(0, mesh.radius * 0.35, 0)
			rock.rotation = Vector3(_rng.randf_range(-0.3, 0.3), angle, _rng.randf_range(-0.4, 0.4))
			add_child(rock)
		elif i % 2 == 0:
			_build_plant(pos, i)
	# Gather nodes spread across the wild sub-locations, one per material cycle.
	if sub_location in ["field", "depths"]:
		var resources: Array = profile.get("materials", ["hearth_herb"])
		for i in 27:
			var angle := TAU * float(i) / 27.0 + _rng.randf_range(-0.1, 0.1)
			var radius := _rng.randf_range(25.0, 61.0)
			var x := cos(angle) * radius
			var z := sin(angle) * radius
			var material_id := str(resources[i % resources.size()])
			var title := str(WorldLoot.MATERIALS.get(material_id, {}).get("name", material_id.replace("_", " ").capitalize()))
			_add_point("resource_%02d" % i, "gather", Vector3(x, _height(x, z), z), title, _material_color(material_id), material_id)

func _material_color(material_id: String) -> Color:
	match material_id:
		"hearth_herb", "whisper_spore", "fae_dew": return Color(0.5, 0.95, 0.72)
		"cinder_slag", "ember_bloom", "obsidian_shard", "sun_glass", "amber_resin": return Color(1.0, 0.48, 0.22)
		"frost_shard", "snow_lotus", "mammoth_ivory", "cloud_crystal": return Color(0.68, 0.88, 1.0)
		"sovereign_tear", "void_obsidian", "crown_ash": return Color(0.78, 0.55, 1.0)
		"tide_pearl", "salt_crystal", "kelp_silk", "drowned_amber": return Color(0.4, 0.86, 0.96)
		"sky_feather", "aether_dust": return Color(0.8, 0.9, 1.0)
	return Color(0.86, 0.78, 0.42)

func _build_tree(position: Vector3, index: int) -> void:
	var root := Node3D.new()
	root.position = position
	add_child(root)
	var trunk := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.22
	cylinder.bottom_radius = _rng.randf_range(0.38, 0.62)
	cylinder.height = _rng.randf_range(4.6, 7.4)
	cylinder.radial_segments = 6
	trunk.mesh = cylinder
	trunk.material_override = _material(Color(0.42, 0.31, 0.22), SurfaceKit.KIND_PLANKS, 0.0, {"texture": "bark", "pattern_scale": 0.60, "bump": 0.55, "detail": 1.15})
	trunk.position.y = cylinder.height * 0.5
	root.add_child(trunk)
	for layer in 3:
		var crown := MeshInstance3D.new()
		var cone := PrismMesh.new()
		cone.size = Vector3(4.4 - float(layer) * 0.75, 3.6, 4.4 - float(layer) * 0.75)
		cone.left_to_right = 0.22
		crown.mesh = cone
		crown.material_override = _material(_flora_colors[(index + layer) % _flora_colors.size()], SurfaceKit.KIND_FOLIAGE, 0.0, {"detail": 1.2, "bump": 0.25})
		crown.position = Vector3(0, cylinder.height - 0.2 + float(layer) * 1.55, 0)
		crown.rotation.y = float(index + layer) * 1.3
		root.add_child(crown)
	_trees.append({"node": root, "phase": _rng.randf() * TAU, "amp": _rng.randf_range(0.01, 0.03)})

func _build_plant(position: Vector3, index: int) -> void:
	var plant := Node3D.new()
	plant.position = position
	add_child(plant)
	for leaf in 3:
		var blade := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.14, _rng.randf_range(0.5, 1.2), 0.1)
		prism.left_to_right = 0.18
		blade.mesh = prism
		blade.material_override = _material(_flora_colors[index % _flora_colors.size()], SurfaceKit.KIND_FOLIAGE, 0.0, {"detail": 1.4})
		blade.position = Vector3(cos(float(leaf) * TAU / 3.0) * 0.12, prism.size.y * 0.45, sin(float(leaf) * TAU / 3.0) * 0.12)
		blade.rotation.z = cos(float(leaf + index) * 2.2) * 0.18
		plant.add_child(blade)

func _build_points_of_interest() -> void:
	var accent: Color = profile.get("accent", Color.WHITE)
	var index := 0
	for entry in profile.get("landmarks", []):
		var lid := str(entry[0])
		var ltitle := str(entry[1])
		var p := Vector3(float(entry[2]), 0.0, float(entry[3]))
		p.y = _height(p.x, p.z)
		_landmark_points.append({"id": lid, "title": ltitle, "position": p})
		_build_landmark_visual(p, ltitle, accent, index, lid)
		if not RegionProgression.has_discovery(region_id, lid):
			_add_point(lid, "landmark", p + Vector3(0, 0, 2.2), ltitle, accent)
		index += 1
	for cache in profile.get("caches", []):
		var cid := str(cache.get("id", "buried_cache"))
		if RegionProgression.has_discovery(region_id, cid):
			continue
		var cp := Vector3(float(cache.get("x", -50)), 0.0, float(cache.get("z", 50)))
		cp.y = _height(cp.x, cp.z)
		_build_cache_visual(cp, accent)
		_add_point(cid, "treasure", cp + Vector3(0, 0, 1.4), str(cache.get("title", "Hidden Cache")), Color(1.0, 0.75, 0.34), "", 1, "", str(cache.get("requires", "")))

func _build_cache_visual(position: Vector3, accent: Color) -> void:
	var chest := Node3D.new()
	chest.name = "RegionalCache"
	chest.position = position
	add_child(chest)
	var wood := _material(Color(0.25, 0.14, 0.075), SurfaceKit.KIND_PLANKS, 0.0, {"detail": 1.0, "bump": 0.45, "patina": 0.25})
	var brass := _material(Color(0.83, 0.55, 0.2), SurfaceKit.KIND_METAL, 0.12)
	_add_box(chest, Vector3(0, 0.42, 0), Vector3(1.55, 0.78, 1.0), wood)
	_add_box(chest, Vector3(0, 0.86, 0), Vector3(1.62, 0.2, 1.05), brass)
	for x in [-0.48, 0.48]:
		_add_box(chest, Vector3(x, 0.53, -0.52), Vector3(0.12, 0.92, 0.08), brass)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 1.2, -0.6)
	glow.light_color = accent
	glow.light_energy = 0.6
	glow.omni_range = 5.0
	chest.add_child(glow)

func _build_landmark_visual(position: Vector3, title: String, accent: Color, index: int, landmark_id: String) -> void:
	var root := Node3D.new()
	root.position = position
	add_child(root)
	var stone := _material(Color(0.35, 0.36, 0.34).lerp(profile.get("ground", Color(0.35, 0.36, 0.34)), 0.3), SurfaceKit.KIND_MASONRY, 0.03, {"detail": 1.2, "bump": 0.6, "patina": 0.42})
	for i in 3:
		var pillar := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(1.0 + float(i) * 0.26, 3.5 + float(i % 2) * 1.1, 0.75)
		pillar.mesh = prism
		pillar.material_override = stone
		pillar.position = Vector3(float(i - 1) * 1.7, prism.size.y * 0.5, 0)
		pillar.rotation.z = float(i - 1) * -0.08
		root.add_child(pillar)
	var rune := MeshInstance3D.new()
	var prism_rune := PrismMesh.new()
	prism_rune.size = Vector3(0.3, 1.35, 0.12)
	rune.mesh = prism_rune
	rune.position = Vector3(0, 1.8, -0.42)
	rune.material_override = _material(accent, SurfaceKit.KIND_CRYSTAL, 1.1)
	root.add_child(rune)
	if index % 2 == 2:
		_add_cylinder(root, Vector3(0, 0.1, 0), 2.1, 0.22, _material(accent.darkened(0.28), SurfaceKit.KIND_WATER, 0.1))
	var light := OmniLight3D.new()
	light.position.y = 2.4
	light.light_color = accent
	light.light_energy = 0.55
	light.omni_range = 7.5
	root.add_child(light)
	var label := Label3D.new()
	label.text = title.to_upper()
	label.font_size = 22
	label.pixel_size = 0.006
	label.position = Vector3(0, 5.2, 0)
	label.modulate = accent.lightened(0.3)
	label.outline_size = 6
	label.outline_modulate = Color(0.02, 0.025, 0.02, 0.92)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(label)

func _build_dungeons() -> void:
	var dungeons: Array = profile.get("dungeons", [])
	var accent: Color = profile.get("accent", Color.WHITE)
	for i in dungeons.size():
		var def: Dictionary = dungeons[i]
		var pos := Vector3(0.0, 0.0, -60.0) if i == 0 else Vector3(-58.0, 0.0, 18.0)
		pos.y = _height(pos.x, pos.z)
		var title := str(def.get("name", "Dungeon"))
		_add_point("dungeon_%s" % str(def.get("id", i)), "dungeon", pos + Vector3(0, 0, 1.4), title, accent, "", int(def.get("level", 1)), str(def.get("id", "")), str(def.get("key", "")))
		_build_dungeon_arch(pos, accent, i)

func _build_dungeon_arch(position: Vector3, accent: Color, index: int) -> void:
	var arch := Node3D.new()
	arch.position = position
	add_child(arch)
	var dark := _material(Color(0.07, 0.055, 0.05), SurfaceKit.KIND_ROCK)
	var rune := _material(accent, SurfaceKit.KIND_CRYSTAL, 1.0)
	for side in [-1.0, 1.0]:
		_add_box(arch, Vector3(side * 2.1, 2.2, 0), Vector3(0.7, 4.4, 0.9), dark)
		_add_box(arch, Vector3(side * 2.1, 4.45, 0), Vector3(1.05, 0.45, 1.05), rune)
	_add_box(arch, Vector3(0, 4.4, 0), Vector3(4.9, 0.7, 0.9), dark)
	_add_box(arch, Vector3(0, 4.75, -0.03), Vector3(3.9, 0.14, 0.1), rune)
	var darkness := MeshInstance3D.new()
	var portal_mesh := QuadMesh.new()
	portal_mesh.size = Vector2(3.4, 3.8)
	darkness.mesh = portal_mesh
	darkness.material_override = _material(profile.get("fog", Color(0.08, 0.06, 0.1)), SurfaceKit.KIND_CRYSTAL, 0.6)
	darkness.position = Vector3(0, 2.0, 0.05)
	arch.add_child(darkness)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.1, 1.2)
	light.light_color = accent
	light.light_energy = 1.05
	light.omni_range = 10.0
	arch.add_child(light)

func _build_portals() -> void:
	var accent: Color = profile.get("accent", Color.WHITE)
	# Local sub-location waygates exist in every sub-location.
	for target_sub in RegionAtlas.sub_routes(sub_location):
		var target_id := str(target_sub)
		var pos := RegionAtlas.sub_gate_position(sub_location, target_id)
		pos.y = _height(pos.x, pos.z)
		var portal := StaticBody3D.new()
		portal.set_script(PORTAL_SCRIPT)
		portal.set("region_id", region_id)
		portal.set("sub_location", sub_location)
		portal.set("destination", RegionAtlas.destination_key(region_id, target_id))
		var sub_tint: Color = accent
		var target_profile: Dictionary = RegionAtlas.sub_profile(region_id, target_id)
		portal.set("accent", (target_profile.get("accent", accent) as Color).lerp(sub_tint, 0.25))
		portal.position = pos
		portal.name = "SubGate_%s" % target_id
		add_child(portal)
	# Realm-to-realm waygates ring the Main City only.
	if sub_location == "city":
		for dest in RegionAtlas.routes(region_id):
			var dest_id := str(dest)
			var pos := RegionAtlas.gate_position(region_id, dest_id)
			pos.y = _height(pos.x, pos.z)
			var portal := StaticBody3D.new()
			portal.set_script(PORTAL_SCRIPT)
			portal.set("region_id", region_id)
			portal.set("sub_location", sub_location)
			portal.set("destination", dest_id)
			portal.set("accent", RegionAtlas.profile(dest_id).get("accent", accent).lerp(accent, 0.25))
			portal.position = pos
			portal.name = "Waygate_%s" % dest_id
			add_child(portal)

func _build_ecology() -> void:
	var monsters: Array = profile.get("monsters", ["mossling"])
	var level := int(profile.get("level", 1))
	if sub_location == "sanctuary":
		var bpos: Vector2 = profile.get("boss_pos", Vector2(0, -30))
		# Center the sanctuary arena on the map so the maze/forecourt/gates align.
		var bp := Vector3(float(bpos.x), 0.0, float(bpos.y))
		bp.y = _height(bp.x, bp.z)
		_build_sigil_monument(bp + Vector3(-21.0, 0.0, 0.0))
		_build_sanctuary_maze(bp, profile.get("accent", Color.WHITE))
		var cleared := RegionProgression.defeated_bosses().has(region_id)
		if not cleared:
			var boss_variant := str(profile.get("colossal", "briar_colossus"))
			_boss = _spawn_monster(boss_variant, bp, true, 0, str(profile.get("colossal_name", "The Colossal Guardian")))
			if _boss != null:
				_boss.set_meta("regional_boss", true)
				_boss.set_meta("sanctuary_guardian", true)
				var ridx := maxi(0, RegionAtlas.realm_index(region_id))
				_boss.set("scale_multiplier", 1.0 + 0.04 * float(ridx))
				_boss.set("max_health", float(_boss.get("max_health")) * (1.0 + 0.07 * float(ridx)))
				_boss.set("health", float(_boss.get("max_health")))
				_boss.set("damage", float(_boss.get("damage")) * (1.0 + 0.035 * float(ridx)))
			_build_boss_arena(bp)
		elif not RegionProgression.has_sigil(region_id):
			_spawn_guardian_soul(bp)
		return
	if sub_location in ["field", "depths"]:
		var mob_count := 24 if sub_location == "field" else 18
		for i in mob_count:
			var territory := mini(floori(float(i) / 8.0), monsters.size() - 1)
			var sector_center := TAU * float(territory) / float(monsters.size()) + 0.4
			var angle := sector_center + _rng.randf_range(-0.5, 0.5)
			var radius := _rng.randf_range(28, 56)
			var x := cos(angle) * radius
			var z := sin(angle) * radius
			var variant := str(monsters[territory])
			_spawn_monster(variant, Vector3(x, _height(x, z), z), false, i, _monster_name(variant, false, i, level))
	if sub_location == "depths" and not RegionProgression.defeated_elites().has(region_id):
		var elite_variant := str(profile.get("elite", "briar_warden"))
		var elite_pos := Vector3(-54, _height(-54, 42), 42)
		var elite := _spawn_monster(elite_variant, elite_pos, false, 91, str(profile.get("elite_name", "Regional Elite")))
		if elite != null:
			elite.set_meta("regional_elite", true)
			elite.set("max_health", float(elite.get("max_health")) * 2.4)
			elite.set("health", float(elite.get("max_health")))
			elite.set("damage", float(elite.get("damage")) * 1.35)
			elite.set("scale_multiplier", 1.35)

func _build_boss_arena(bp: Vector3) -> void:
	var arena := _material(profile.get("accent", Color.WHITE), SurfaceKit.KIND_CRYSTAL, 0.25, {"emission": profile.get("accent", Color.WHITE), "emission_energy": 0.3, "rim": 0.4})
	_add_cylinder(self, bp + Vector3(0, 0.06, 0), 13.0, 0.14, _material(profile.get("ground", Color(0.3, 0.35, 0.3)).darkened(0.22), SurfaceKit.KIND_MASONRY))
	for k in 8:
		var a := TAU * float(k) / 8.0
		_add_box(self, bp + Vector3(cos(a) * 12.0, 1.7, sin(a) * 12.0), Vector3(0.7, 3.4, 0.7), arena)
		if k % 2 == 0:
			_add_box(self, bp + Vector3(cos(a) * 12.0, 3.6, sin(a) * 12.0), Vector3(1.0, 0.5, 1.0), arena)

const MAZE_COLS := 7
const MAZE_ROWS := 5
const MAZE_CELL := 5.2
# Origin chosen so the maze exit (row 2 centre) lines up with the guardian arena
# on a central map axis (z ~= -30) instead of hugging the north map edge.
const MAZE_ORIGIN := Vector2(13.0, -43.0)
const MAZE_WALL_H := 5.2
const MAZE_WALL_T := 0.62

func _maze_link(links: Dictionary, a: Vector2i, b: Vector2i) -> void:
	if not links.has(a):
		links[a] = []
	if not links.has(b):
		links[b] = []
	var la: Array = links[a]
	var lb: Array = links[b]
	if not la.has(b):
		la.append(b)
	if not lb.has(a):
		lb.append(a)

func _maze_linked(links: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if not links.has(a):
		return false
	var la: Array = links[a]
	return la.has(b)

func _maze_route_cells(links: Dictionary, start: Vector2i, goal: Vector2i) -> Array:
	var prev := {start: start}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			break
		var raw_neighbors: Variant = links.get(cur, [])
		if raw_neighbors is Array:
			for raw in raw_neighbors:
				var nxt: Vector2i = raw
				if not prev.has(nxt):
					prev[nxt] = cur
					queue.append(nxt)
	if not prev.has(goal):
		return []
	var out: Array = []
	var node: Vector2i = goal
	while node != start:
		out.push_front(node)
		node = prev[node]
	out.push_front(start)
	return out

func _maze_cell_center(cell: Vector2i) -> Vector3:
	var x := MAZE_ORIGIN.x + (float(cell.x) + 0.5) * MAZE_CELL
	var z := MAZE_ORIGIN.y + (float(cell.y) + 0.5) * MAZE_CELL
	return Vector3(x, _height(x, z), z)

## A wall follows the local ground height so no gap opens under it, and carries
## its own box collider. `size` is already the full wall segment footprint.
func _maze_wall(collider: StaticBody3D, position: Vector3, size: Vector3, stone: Material, cap: Material, glow: Material, index: int) -> void:
	var gy := _height(position.x, position.z)
	var base_y := gy - 0.5
	var height := MAZE_WALL_H + 0.5
	var center_y := base_y + height * 0.5
	_add_box(self, Vector3(position.x, center_y, position.z), Vector3(size.x, height, size.z), stone)
	var cap_y := base_y + height + 0.1
	_add_box(self, Vector3(position.x, cap_y, position.z), Vector3(size.x + 0.14, 0.26, size.z + 0.14), cap)
	if index % 3 == 0:
		_add_sphere(self, Vector3(position.x, cap_y + 0.42, position.z), 0.16, glow)
	if index % 9 == 0:
		var light := OmniLight3D.new()
		light.position = Vector3(position.x, cap_y + 0.75, position.z)
		light.light_color = profile.get("accent", Color.WHITE)
		light.light_energy = 0.9
		light.omni_range = 8.5
		add_child(light)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, height, size.z)
	cs.shape = box
	cs.position = Vector3(position.x, center_y, position.z)
	collider.add_child(cs)

func _build_sanctuary_maze(bp: Vector3, accent: Color) -> void:
	var cols := MAZE_COLS
	var rows := MAZE_ROWS
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + maxi(0, RegionAtlas.realm_index(region_id)) * 977
	var links := {}
	var visited := {}
	var start := Vector2i(cols - 1, 2)
	var goal := Vector2i(0, 2)
	var stack: Array[Vector2i] = [start]
	visited[start] = true
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var options: Array[Vector2i] = []
		for d in dirs:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.x >= cols or nxt.y < 0 or nxt.y >= rows:
				continue
			if visited.has(nxt):
				continue
			options.append(nxt)
		if options.is_empty():
			stack.pop_back()
			continue
		var pick: Vector2i = options[rng.randi_range(0, options.size() - 1)]
		visited[pick] = true
		_maze_link(links, cur, pick)
		stack.append(pick)
	# A handful of extra openings turn the perfect maze into a looping labyrinth
	# while leaving dead ends and wrong turns in place.
	var extras: Array[Vector2i] = [Vector2i(1, 1), Vector2i(3, 2), Vector2i(5, 1), Vector2i(2, 3)]
	for cell in extras:
		if cell.x + 1 < cols and not _maze_linked(links, cell, cell + Vector2i(1, 0)):
			_maze_link(links, cell, cell + Vector2i(1, 0))
		if cell.y + 1 < rows and not _maze_linked(links, cell, cell + Vector2i(0, 1)):
			_maze_link(links, cell, cell + Vector2i(0, 1))

	var wall_col: Color = profile.get("ground", Color(0.3, 0.32, 0.34)).darkened(0.22)
	var stone := _material(wall_col.lerp(Color(0.22, 0.22, 0.26), 0.45), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.15, "bump": 0.5})
	var cap := _material(accent.darkened(0.42), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 0.9})
	var glow := _material(accent, SurfaceKit.KIND_CRYSTAL, 1.3)
	var floor_a := _material(wall_col.lightened(0.12), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.0, "bump": 0.35})
	var floor_b := _material(wall_col.darkened(0.1), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.0, "bump": 0.35})
	var maze_root := Node3D.new()
	maze_root.name = "SanctuaryMaze"
	add_child(maze_root)
	var collider := StaticBody3D.new()
	collider.name = "SanctuaryMazeColliders"
	add_child(collider)
	var wall_count := 0
	# Paving tile per maze cell, laid over the terrain.
	for r in rows:
		for c in cols:
			var center := _maze_cell_center(Vector2i(c, r))
			_add_box(maze_root, Vector3(center.x, center.y + 0.045, center.z), Vector3(MAZE_CELL - 0.22, 0.07, MAZE_CELL - 0.22), floor_a if (c + r) % 2 == 0 else floor_b)
	# Horizontal wall runs: north edge, each row boundary where two cells do
	# not connect, and the south edge.
	for r in rows + 1:
		var z := MAZE_ORIGIN.y + float(r) * MAZE_CELL
		for c in cols:
			if r > 0 and r < rows and _maze_linked(links, Vector2i(c, r - 1), Vector2i(c, r)):
				continue
			var x := MAZE_ORIGIN.x + (float(c) + 0.5) * MAZE_CELL
			_maze_wall(collider, Vector3(x, 0.0, z), Vector3(MAZE_CELL + MAZE_WALL_T, 0.0, MAZE_WALL_T), stone, cap, glow, wall_count)
			wall_count += 1
	# Vertical wall runs. The west side of cell (0,2) opens into the guardian's
	# arena; the east side of cell (cols-1,2) opens to the forecourt.
	for c in cols + 1:
		var x := MAZE_ORIGIN.x + float(c) * MAZE_CELL
		for r in rows:
			if c == 0 and r == 2:
				continue
			if c == cols and r == 2:
				continue
			if c > 0 and c < cols and _maze_linked(links, Vector2i(c - 1, r), Vector2i(c, r)):
				continue
			var z := MAZE_ORIGIN.y + (float(r) + 0.5) * MAZE_CELL
			_maze_wall(collider, Vector3(x, 0.0, z), Vector3(MAZE_WALL_T, 0.0, MAZE_CELL + MAZE_WALL_T), stone, cap, glow, wall_count)
			wall_count += 1

	# Forecourt paving between the maze mouth and the two sanctuary waygates.
	for ix in 6:
		for iz in 13:
			var fx := 50.4 + float(ix) * 2.1
			var fz := -34.5 + float(iz) * 2.1
			var fy := _height(fx, fz)
			_add_box(maze_root, Vector3(fx, fy + 0.035, fz), Vector3(2.06, 0.06, 2.06), floor_b if (ix + iz) % 2 == 0 else floor_a)

	# Monumental gatehouse framing the maze mouth.
	var arch_gy := _height(50.4, -30.0)
	for side in [-1.0, 1.0]:
		var pz: float = -30.0 + float(side) * 3.55
		var py := _height(50.4, pz)
		_add_box(maze_root, Vector3(50.4, py + 3.1, pz), Vector3(1.05, 6.6, 1.05), stone)
		_add_box(maze_root, Vector3(50.4, py + 6.6, pz), Vector3(1.35, 0.42, 1.35), cap)
		_add_sphere(maze_root, Vector3(50.4, py + 7.1, pz), 0.34, glow)
		# Real collider for each gatehouse pillar (the visual above sits on
		# maze_root, so the pillar blocks movement as well as sight).
		var pillar_col := CollisionShape3D.new()
		var pillar_box := BoxShape3D.new()
		pillar_box.size = Vector3(1.05, 6.6, 1.05)
		pillar_col.shape = pillar_box
		pillar_col.position = Vector3(50.4, py + 3.1, pz)
		collider.add_child(pillar_col)
	_add_box(maze_root, Vector3(50.4, arch_gy + 6.55, -30.0), Vector3(1.25, 0.95, 8.6), stone)
	_add_box(maze_root, Vector3(50.4, arch_gy + 7.08, -30.0), Vector3(1.45, 0.22, 8.8), cap)
	var portal_light := OmniLight3D.new()
	portal_light.position = Vector3(50.8, arch_gy + 5.0, -30.0)
	portal_light.light_color = accent
	portal_light.light_energy = 2.1
	portal_light.omni_range = 15.0
	add_child(portal_light)
	var label := Label3D.new()
	label.text = "SIGIL SANCTUARY"
	label.font_size = 66
	label.pixel_size = 0.0095
	label.position = Vector3(50.4, arch_gy + 8.35, -30.0)
	label.modulate = accent.lightened(0.38)
	label.outline_size = 12
	label.outline_modulate = Color(0.02, 0.02, 0.03, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

	# Corner obelisks and forecourt braziers. No colliders: they sit off the
	# walking lanes.
	for cx in [11.6, 50.9]:
		for cz in [-44.5, -15.5]:
			var cy := _height(cx, cz)
			var obelisk := _add_box(maze_root, Vector3(cx, cy + 2.1, cz), Vector3(0.95, 4.2, 0.95), stone)
			obelisk.rotation.y = PI * 0.25
			_add_sphere(maze_root, Vector3(cx, cy + 4.55, cz), 0.26, glow)
	for b in [Vector3(52.6, 0.0, -27.1), Vector3(52.6, 0.0, -32.9), Vector3(56.4, 0.0, -22.5), Vector3(56.4, 0.0, -13.4)]:
		var by := _height(b.x, b.z)
		_add_cylinder(maze_root, Vector3(b.x, by + 0.55, b.z), 0.34, 1.1, cap)
		_add_sphere(maze_root, Vector3(b.x, by + 1.45, b.z), 0.3, glow)
		var bl := OmniLight3D.new()
		bl.position = Vector3(b.x, by + 1.8, b.z)
		bl.light_color = accent
		bl.light_energy = 1.15
		bl.omni_range = 10.0
		add_child(bl)

	var route_cells := _maze_route_cells(links, start, goal)
	var route_points: Array = []
	for raw_cell in route_cells:
		var rc: Vector2i = raw_cell
		route_points.append(_maze_cell_center(rc))
	var entrance_x := MAZE_ORIGIN.x + float(cols) * MAZE_CELL
	var entrance_z := MAZE_ORIGIN.y + 2.5 * MAZE_CELL
	var exit_x := MAZE_ORIGIN.x
	_maze_info = {
		"cols": cols, "rows": rows, "cell": MAZE_CELL, "origin": MAZE_ORIGIN,
		"entrance_cell": start, "exit_cell": goal,
		"entrance": Vector3(entrance_x, _height(entrance_x, entrance_z), entrance_z),
		"exit": Vector3(exit_x, _height(exit_x, entrance_z), entrance_z),
		"arena": bp,
		"route_cells": route_cells,
		"route": route_points,
		"links": links,
		"walls": wall_count,
	}

func sanctuary_maze_info() -> Dictionary:
	return _maze_info

func _spawn_guardian_soul(center: Vector3) -> StaticBody3D:
	if _soul != null and is_instance_valid(_soul):
		return _soul
	var soul := StaticBody3D.new()
	soul.set_script(SOUL_SCRIPT)
	soul.name = "GuardianSoul"
	soul.set("region_id", region_id)
	soul.set("accent", profile.get("accent", Color.WHITE))
	soul.set("colossal_name", str(profile.get("colossal_name", "The Colossus")))
	soul.position = Vector3(center.x, _height(center.x, center.z), center.z)
	add_child(soul)
	_soul = soul
	return soul

## Called by the HUD when the sanctuary's colossal guardian falls. Wakes the
## Sigil monument and leaves the guardian's soul in the arena to be touched.
func on_guardian_fallen(source_region := "") -> void:
	if not source_region.is_empty() and source_region != region_id:
		return
	awaken_sigil(region_id)
	if sub_location == "sanctuary":
		_boss = null
		var bpos: Vector2 = profile.get("boss_pos", Vector2(0, -30))
		_spawn_guardian_soul(Vector3(float(bpos.x), 0.0, float(bpos.y)))

func _build_sigil_monument(center := Vector3(-21.0, 0.0, -30.0)) -> void:
	var accent: Color = profile.get("accent", Color.WHITE)
	center.y = _height(center.x, center.z)
	var stone := _material(Color(0.30, 0.31, 0.34), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.1, "bump": 0.5})
	var glow := _material(accent, SurfaceKit.KIND_CRYSTAL, 1.8)
	_add_cylinder(self, center + Vector3(0, 0.25, 0), 6.4, 0.5, stone)
	_add_cylinder(self, center + Vector3(0, 0.6, 0), 4.2, 0.25, _material(accent.darkened(0.28), SurfaceKit.KIND_CRYSTAL, 0.9))
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI * 0.25
		var p := center + Vector3(cos(a) * 5.0, 0.5, sin(a) * 5.0)
		_add_box(self, p + Vector3(0, 2.2, 0), Vector3(0.85, 4.4, 0.85), stone)
		_add_box(self, p + Vector3(0, 4.65, 0), Vector3(1.15, 0.45, 1.15), glow)
	var sigil := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.5, 5.2, 0.5)
	sigil.mesh = prism
	sigil.material_override = glow
	sigil.position = center + Vector3(0, 3.2, 0)
	add_child(sigil)
	var light := OmniLight3D.new()
	light.position = center + Vector3(0, 3.6, 0)
	light.light_color = accent
	light.light_energy = 2.4
	light.omni_range = 22.0
	add_child(light)
	var label := Label3D.new()
	label.text = "SIGIL OF %s" % str(profile.get("base_name", profile.get("name", region_id))).to_upper()
	label.font_size = 44
	label.pixel_size = 0.009
	label.position = center + Vector3(0, 7.4, 0)
	label.modulate = accent.lightened(0.35)
	label.outline_size = 10
	label.outline_modulate = Color(0.02, 0.02, 0.03, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	_sigil_crystal = sigil
	_sigil_light = light
	_sigil_label = label
	_sigil_base_y = sigil.position.y
	# A guardian already defeated in an earlier visit leaves its Sigil burning.
	_sigil_awake = RegionProgression.defeated_bosses().has(region_id)
	_apply_sigil_visuals()

func _apply_sigil_visuals() -> void:
	var accent: Color = profile.get("accent", Color.WHITE)
	var base := str(profile.get("base_name", profile.get("name", region_id))).to_upper()
	if _sigil_light != null:
		_sigil_light.light_energy = 6.0 if _sigil_awake else 2.0
		_sigil_light.omni_range = 34.0 if _sigil_awake else 22.0
		_sigil_light.light_color = accent.lightened(0.25) if _sigil_awake else accent
	if _sigil_crystal != null:
		_sigil_crystal.scale = Vector3.ONE * (1.25 if _sigil_awake else 1.0)
	if _sigil_label != null:
		_sigil_label.text = ("SIGIL OF %s  ·  AWAKENED" % base) if _sigil_awake else ("SIGIL OF %s" % base)
		_sigil_label.modulate = (accent.lightened(0.55) if _sigil_awake else accent.lightened(0.35))

## Wakes the realm's Sigil monument when its guardian falls: brighter light,
## a larger burning crystal and a ring of rising sparks over the arena. Safe
## to call more than once; the first call is the one that plays the burst.
func awaken_sigil(source_region := "") -> void:
	if not source_region.is_empty() and source_region != region_id:
		return
	var first_wake := not _sigil_awake
	_sigil_awake = true
	_apply_sigil_visuals()
	if not first_wake or _sigil_crystal == null:
		return
	var accent: Color = profile.get("accent", Color(1.0, 0.82, 0.42))
	var center := _sigil_crystal.position
	VFXKit.explosion(self, center, accent.lightened(0.2), 2.8, {"dust_color": Color(0.42, 0.36, 0.3)})
	VFXKit.embers(self, center, accent.lightened(0.25), {
		"amount": 36, "radius": 3.2, "lifetime": 2.2, "scale": 1.1,
		"speed_min": 1.0, "speed_max": 4.0, "gravity": Vector3(0.0, 1.6, 0.0), "turbulence": 1.4,
	})

func is_sigil_awake() -> bool:
	return _sigil_awake

func _xp_needed_for_level(level: int) -> float:
	var n := float(maxi(1, level))
	return 55.0 + n * 25.0 + n * n * 6.0

func _realm_xp_mult() -> float:
	# Match XP to the realm's own leveling curve so each realm gives
	# meaningful progression (not ~100+ kills per level at high realms).
	var region_level := maxi(1, int(profile.get("level", 1)))
	var target_per_kill := _xp_needed_for_level(region_level) / 12.0
	# Baseline normal-mob XP in bestiary is ~35-55; normalize against 45.
	return maxf(1.0, target_per_kill / 45.0)

func _realm_gold_mult() -> float:
	var band := RegionAtlas.realm_band(region_id)
	var tier := float(band.x) / 10.0
	# Gold scales too, but more gently than XP.
	return 1.0 + tier * 0.45 + tier * tier * 0.08

func _monster_name(variant: String, is_boss: bool, index: int, level: int) -> String:
	var spec: Dictionary = Bestiary.def(variant)
	var base := String(spec.get("name", variant.replace("_", " ").capitalize()))
	if is_boss:
		return str(profile.get("boss_name", base))
	var titles := ["", "Scavenger", "Blooded", "Feral", "Stalking", "Grey"]
	return "%s %s" % [titles[index % titles.size()], base] if index % titles.size() > 0 else base

func _spawn_monster(variant: String, position: Vector3, is_boss: bool, index: int, title: String) -> CharacterBody3D:
	var best: Dictionary = Bestiary.base_stats(variant)
	var monster: CharacterBody3D
	if not best.is_empty():
		monster = MONSTER_SCENE.instantiate() as CharacterBody3D
		monster.set("variant", variant)
		monster.set("display_name", title)
		monster.set("auto_stats", false)
		monster.set("boss", is_boss)
		monster.set("dormant", is_boss)
		var vary := 1.0 if is_boss else 1.0 + float(index % 4) * 0.10
		var xp_mult := _realm_xp_mult()
		var gold_mult := _realm_gold_mult()
		monster.set("max_health", float(best["health"]) * vary)
		monster.set("health", float(monster.get("max_health")))
		monster.set("damage", float(best["damage"]) * vary)
		monster.set("move_speed", float(best["speed"]))
		monster.set("attack_range", float(best["range"]))
		monster.set("attack_interval", float(best["interval"]))
		monster.set("aggro_range", float(best["aggro"]))
		monster.set("xp_reward", float(best["xp"]) * vary * xp_mult)
		monster.set("gold_reward", int(round(float(best["gold"]) * vary * gold_mult)))
		monster.set("boss_respawns", false)
		monster.position = position
		monster.rotation.y = _rng.randf_range(-PI, PI)
		add_child(monster)
		return monster
	# Legacy fallback for any variant that predates the bestiary.
	monster = LEGACY_MONSTER_SCENE.instantiate() as CharacterBody3D
	monster.set("variant", variant)
	monster.set("display_name", title)
	var level := int(profile.get("level", 1))
	var scale := 1.0 + float(level - 1) * 0.17
	monster.set("boss", is_boss)
	monster.set("dormant", is_boss)
	monster.set("max_health", (420.0 if is_boss else 62.0 + float(level) * 14.0) * (1.0 + float(index % 4) * 0.10) * scale)
	monster.set("health", float(monster.get("max_health")))
	monster.set("damage", (30.0 if is_boss else 9.0 + float(level) * 2.0) * scale)
	monster.set("move_speed", (2.3 + float(level) * 0.07) if not is_boss else 1.9)
	var xp_mult := _realm_xp_mult()
	var gold_mult := _realm_gold_mult()
	monster.set("xp_reward", (280.0 + float(level) * 75.0 if is_boss else 34.0 + float(level) * 13.0) * xp_mult)
	monster.set("gold_reward", int(round(float(120 + level * 14 if is_boss else 6 + level * 3) * gold_mult)))
	monster.set("boss_respawns", false)
	monster.position = position
	monster.rotation.y = _rng.randf_range(-PI, PI)
	add_child(monster)
	return monster

func _remove_radius_point(points: Array, pos: Vector3, radius := 5.0) -> bool:
	for p in points:
		if Vector2(p.x, p.z).distance_to(Vector2(pos.x, pos.z)) < radius:
			return true
	return false

func _apply_spawn() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return
	var from_key: String = str(RegionProgression.arrival_source_key())
	var spawn := Vector3(0.0, 0.0, 14.5)
	var arrived := false
	if not from_key.is_empty():
		var src := RegionAtlas.parse_destination(from_key, region_id)
		var s_region := str(src.get("region", ""))
		var s_sub := str(src.get("sub", "city"))
		var gate := Vector3.ZERO
		if s_region == region_id:
			gate = RegionAtlas.sub_gate_position(sub_location, s_sub)
		else:
			gate = RegionAtlas.gate_position(region_id, s_region)
		spawn = gate * 0.88
		spawn.y = _height(spawn.x, spawn.z) + 0.15
		arrived = true
	elif sub_location != "city":
		# No travel record (fresh load in the wild): arrive beside the gate
		# that leads back toward the town side of the realm.
		var first_sub := "field"
		if sub_location == "sanctuary":
			first_sub = "field"
		var gate2 := RegionAtlas.sub_gate_position(sub_location, first_sub) * 0.88
		spawn = Vector3(gate2.x, _height(gate2.x, gate2.z) + 0.15, gate2.z)
	else:
		spawn.y = 0.15
	player.global_position = spawn
	player.velocity = Vector3.ZERO
	var facing := atan2(-spawn.x, -spawn.z) if arrived else PI
	player.rotation.y = facing
	if "_spawn_position" in player:
		player.set("_spawn_position", spawn)
	if "_spawn_rotation" in player:
		player.set("_spawn_rotation", player.rotation)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		camera.global_position = player.global_position + Vector3(0, 3.0, 5.6)
		camera.look_at(player.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "%s  ·  %s" % [str(profile.get("subtitle", profile.get("name", region_id))), str(profile.get("name", region_id)) if sub_location == "city" else str(RegionAtlas.SUB_NAMES.get(sub_location, ""))], 4.2)

func _add_point(id: String, kind: String, position: Vector3, title: String, color: Color, mat_id := "", required_level := 1, dungeon_id := "", requires := "", service_id := "") -> void:
	if kind in ["treasure", "landmark"] and RegionProgression.has_discovery(region_id, id):
		return
	var point := StaticBody3D.new()
	point.set_script(POINT_SCRIPT)
	point.set("point_id", id)
	point.set("point_kind", kind)
	point.set("region_id", region_id)
	point.set("display_title", title)
	point.set("accent", color)
	point.set("material_id", mat_id if not mat_id.is_empty() else "hearth_herb")
	point.set("minimum_level", required_level)
	point.set("dungeon_id", dungeon_id)
	point.set("requires", requires)
	point.set("service_id", service_id)
	point.position = position
	add_child(point)

func _material(color: Color, kind: int, emission := 0.0, options := {}) -> ShaderMaterial:
	var opts: Dictionary = options.duplicate()
	if emission > 0.0:
		opts["emission"] = color
		opts["emission_energy"] = emission
	return SurfaceKit.make(color, 0.84, 0.02, kind, opts)

func _add_box(parent: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material
	node.position = position
	parent.add_child(node)
	return node

func _add_cylinder(parent: Node3D, position: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	node.mesh = mesh
	node.material_override = material
	node.position = position
	parent.add_child(node)
	return node

func _add_sphere(parent: Node3D, position: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	node.mesh = mesh
	node.material_override = material
	node.position = position
	parent.add_child(node)
	return node

## HUD zone banner reads what the hero is standing near.
func zone_info_at(position: Vector3) -> Dictionary:
	var sub_label := str(RegionAtlas.SUB_NAMES.get(sub_location, ""))
	if sub_location == "city" and Vector2(position.x, position.z).length() < 22.0:
		return {"title": str(profile.get("town", "Town")).to_upper(), "subtitle": "%s  ·  %s  ·  %s" % [str(RegionAtlas.profile(region_id).get("name", region_id)), sub_label, "Safe Haven"]}
	var env_node := get_node_or_null("RegionEnvironment")
	if env_node != null and env_node.has_method("zone_info_at"):
		var env_info: Dictionary = env_node.call("zone_info_at", position)
		if not env_info.is_empty():
			return env_info
	var best := 12.0
	var best_title := ""
	for lm in _landmark_points:
		var lp: Vector3 = lm.get("position", Vector3.ZERO)
		var d := Vector2(position.x - lp.x, position.z - lp.z).length()
		if d < best:
			best = d
			best_title = str(lm.get("title", ""))
	if not best_title.is_empty():
		return {"title": best_title.to_upper(), "subtitle": "%s  ·  %s" % [str(RegionAtlas.profile(region_id).get("name", region_id)), "Normal Field"]}
	var env: Dictionary = profile.get("environment", {})
	var env_mechanic := str(env.get("mechanic", ""))
	var r := Vector2(position.x, position.z).length()
	if r > 56.0:
		return {"title": "THE WAYGATE RING", "subtitle": "%s  ·  %s  ·  %s" % [str(profile.get("base_name", profile.get("name", region_id))), sub_label, env_mechanic] if not env_mechanic.is_empty() else str(RegionAtlas.profile(region_id).get("name", region_id))}
	var sub := "%s  ·  %s" % [str(RegionAtlas.profile(region_id).get("name", region_id)), sub_label]
	if not env_mechanic.is_empty():
		sub += "  ·  " + env_mechanic
	return {"title": str(profile.get("town", profile.get("base_name", profile.get("name", region_id)))).to_upper() if sub_location == "city" else str(RegionAtlas.profile(region_id).get("name", region_id)).to_upper(), "subtitle": sub}

func _process(delta: float) -> void:
	_time += delta
	if _sun != null:
		_sun.rotation_degrees.y += delta * 0.15
	_update_clouds()
	for entry in _trees:
		var node: Node3D = entry.get("node")
		if is_instance_valid(node):
			node.rotation.z = sin(_time * 0.62 + float(entry.get("phase", 0.0))) * float(entry.get("amp", 0.02))
	_boss_check -= delta
	if _sigil_crystal != null and is_instance_valid(_sigil_crystal):
		if _sigil_awake:
			_sigil_crystal.rotation.y += delta * 0.9
			_sigil_crystal.position.y = _sigil_base_y + sin(_time * 1.8) * 0.28
		else:
			_sigil_crystal.rotation.y += delta * 0.18
			_sigil_crystal.position.y = _sigil_base_y + sin(_time * 1.1) * 0.06
	if _boss_check <= 0.0:
		_boss_check = 1.0
		if _boss != null and is_instance_valid(_boss) and bool(_boss.get("dormant")) and not bool(_boss.call("is_defeated")):
			if RegionProgression.is_boss_ready(region_id):
				_boss.call("awaken")
				var hud := get_tree().get_first_node_in_group("hud")
				if hud != null and hud.has_method("show_toast"):
					var boss_title := str(profile.get("colossal_name", "The Colossal Guardian")) if sub_location == "sanctuary" else str(profile.get("boss_name", "The regional boss"))
					hud.call("show_toast", "%s awakens at the far arena!" % boss_title, 5.0)
	if not _event_active and sub_location in ["field", "depths"]:
		_event_timer -= delta
		if _event_timer <= 0.0:
			_begin_rift_surge()

func _begin_rift_surge() -> void:
	_event_active = true
	_event_remaining = 4
	_event_timer = 170.0
	_event_id = "RiftSurge_%d" % Time.get_ticks_msec()
	var angle := _rng.randf_range(0.0, TAU)
	var center := Vector3(cos(angle) * 40.0, 0.0, sin(angle) * 40.0)
	center.y = _height(center.x, center.z)
	var kinds: Array = profile.get("monsters", ["mossling"])
	var level := int(profile.get("level", 1))
	for i in _event_remaining:
		var offset := Vector3(_rng.randf_range(-6.0, 6.0), 0.0, _rng.randf_range(-6.0, 6.0))
		var spawn_position := center + offset
		spawn_position.y = _height(spawn_position.x, spawn_position.z) + 0.2
		var kind := str(kinds[i % kinds.size()])
		var best: Dictionary = Bestiary.base_stats(kind)
		var monster: CharacterBody3D
		if not best.is_empty():
			monster = MONSTER_SCENE.instantiate() as CharacterBody3D
			monster.set("variant", kind)
			monster.set("display_name", "Rift-touched %s" % String(Bestiary.def(kind).get("name", kind.replace("_", " ").capitalize())))
			monster.set("auto_stats", false)
			monster.set("max_health", float(best["health"]) * 1.35)
			monster.set("health", float(monster.get("max_health")))
			monster.set("damage", float(best["damage"]) * 1.3)
			monster.set("move_speed", float(best["speed"]) * 1.08)
			monster.set("attack_range", float(best["range"]))
			monster.set("attack_interval", float(best["interval"]))
			monster.set("aggro_range", maxf(float(best["aggro"]), 22.0))
			var xp_mult := _realm_xp_mult()
			var gold_mult := _realm_gold_mult()
			monster.set("xp_reward", float(best["xp"]) * 1.5 * xp_mult)
			monster.set("gold_reward", int(round(float(best["gold"]) * 1.5 * gold_mult)))
		else:
			monster = LEGACY_MONSTER_SCENE.instantiate() as CharacterBody3D
			monster.set("variant", kind)
			monster.set("display_name", "Rift-touched %s" % kind.replace("_", " ").capitalize())
			monster.set("max_health", (95.0 + float(level) * 18.0) * 1.35)
			monster.set("health", float(monster.get("max_health")))
			monster.set("damage", (11.0 + float(level) * 2.4) * 1.3)
			var xp_mult := _realm_xp_mult()
			var gold_mult := _realm_gold_mult()
			monster.set("xp_reward", (52.0 + float(level) * 20.0) * xp_mult)
			monster.set("gold_reward", int(round(float(12 + level * 4) * gold_mult)))
		monster.set("boss_respawns", false)
		monster.position = spawn_position
		add_child(monster)
		monster.defeated.connect(_on_rift_monster_defeated.bind(_event_id))
	if VFXKit.enabled():
		VFXKit.ring_burst(self, center + Vector3.UP * 0.12, profile.get("accent", Color.WHITE), 4.0, 1.0, {"amount": 64})
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "World event: a rift surge opens at %d, %d!" % [roundi(center.x), roundi(center.z)], 5.0)

func _on_rift_monster_defeated(_monster: Node, source_event: String) -> void:
	if not _event_active or source_event != _event_id:
		return
	_event_remaining -= 1
	if _event_remaining > 0:
		return
	_event_active = false
	RegionProgression.record_world_event(region_id, "rift_surge")
	var materials: Array = profile.get("materials", ["hearth_herb"])
	var material := str(materials[_rng.randi_range(0, materials.size() - 1)])
	RegionProgression.gather(region_id, material, 3)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null:
		if hud.has_method("grant_dungeon_loot"):
			hud.call("grant_dungeon_loot", [{"id": material, "amount": 3}], 0, "Rift surge")
		if hud.has_method("grant_realm_boon"):
			hud.call("grant_realm_boon", "Rift surge secured", 80 + int(profile.get("level", 1)) * 20, 0.0, 0.1, false)
	_event_timer = 170.0
