class_name SurfaceKit
extends RefCounted

## Front door to the shared surface shader. Every wall, plank, fur pelt, blade
## and tree gets its grain from surface_detail.gdshader, layered with authored
## triplanar detail textures. Helpers here pick a pattern kind, resolve an
## optional texture override, supply sensible defaults and keep a cache for the
## static world.

const SHADER: Shader = preload("res://scenes/world/surface_detail.gdshader")
const WORLD_TEX := "res://assets/textures/world/"

## Authored tileable detail textures per surface kind. Loaded lazily once and
## kept for the lifetime of the process so every material samples real grain.
const DETAIL_FILES := [
	"detail_plain.png", "detail_masonry.png", "detail_planks.png", "detail_shingles.png",
	"detail_cloth.png", "detail_fur.png", "detail_metal.png", "detail_rock.png",
	"detail_earth.png", "detail_foliage.png", "detail_leather.png", "detail_skin.png",
	"detail_crystal.png", "detail_scales.png", "detail_brick.png", "detail_hay.png",
	"detail_water.png", "detail_runestone.png",
]
const EXTRA_TEXTURES := {
	"bark": "detail_bark.png",
	"plain": "detail_plain.png",
	"grass": "detail_foliage.png",
	"wood": "detail_planks.png",
	"stone": "detail_rock.png",
}
static var _texture_cache: Dictionary = {}

static func detail_texture(kind: int) -> Texture2D:
	var idx := clampi(kind, 0, DETAIL_FILES.size() - 1)
	return _texture_file(DETAIL_FILES[idx])

static func _texture_file(file: String) -> Texture2D:
	if _texture_cache.has(file):
		return _texture_cache[file]
	var tex: Texture2D = null
	if ResourceLoader.exists(WORLD_TEX + file):
		tex = load(WORLD_TEX + file) as Texture2D
	_texture_cache[file] = tex
	return tex

static func _resolve_texture(value: Variant, kind: int) -> Texture2D:
	if value is Texture2D:
		return value as Texture2D
	if value is String:
		var key := str(value)
		if EXTRA_TEXTURES.has(key):
			var extra := _texture_file(str(EXTRA_TEXTURES[key]))
			if extra != null:
				return extra
		if key.begins_with("detail_") and ResourceLoader.exists(WORLD_TEX + key + ".png"):
			return _texture_file(key + ".png")
	return detail_texture(kind)

const KIND_PLAIN := 0
const KIND_MASONRY := 1
const KIND_PLANKS := 2
const KIND_SHINGLES := 3
const KIND_CLOTH := 4
const KIND_FUR := 5
const KIND_METAL := 6
const KIND_ROCK := 7
const KIND_EARTH := 8
const KIND_FOLIAGE := 9
const KIND_LEATHER := 10
const KIND_SKIN := 11
const KIND_CRYSTAL := 12
const KIND_SCALES := 13
const KIND_BRICK := 14
const KIND_HAY := 15
const KIND_WATER := 16
const KIND_RUNE_STONE := 17

const KIND_NAMES := [
	"plain", "masonry", "planks", "shingles", "cloth", "fur", "metal", "rock",
	"earth", "foliage", "leather", "skin", "crystal", "scales", "brick", "hay",
	"water", "rune_stone",
]

static var _shared: Dictionary = {}

## Default mortar / seam / patina colours per surface kind.
static func _secondary_default(kind: int) -> Color:
	match kind:
		KIND_MASONRY, KIND_BRICK:
			return Color(0.42, 0.4, 0.38)
		KIND_PLANKS, KIND_SHINGLES:
			return Color(0.3, 0.22, 0.15)
		KIND_METAL:
			return Color(0.5, 0.36, 0.22)
		KIND_EARTH:
			return Color(0.56, 0.52, 0.44)
		KIND_CRYSTAL:
			return Color(0.32, 0.52, 0.78)
		KIND_HAY:
			return Color(0.48, 0.36, 0.18)
		KIND_WATER:
			return Color(0.6, 0.78, 0.92)
	return Color(0.44, 0.41, 0.38)

## Default pattern scale per kind (world-space metres -> pattern cells).
static func default_scale(kind: int) -> float:
	match kind:
		KIND_MASONRY, KIND_BRICK:
			return 0.55
		KIND_PLANKS:
			return 0.72
		KIND_SHINGLES:
			return 0.66
		KIND_CLOTH:
			return 1.6
		KIND_FUR:
			return 2.2
		KIND_METAL:
			return 1.3
		KIND_ROCK:
			return 0.38
		KIND_EARTH:
			return 0.45
		KIND_FOLIAGE:
			return 1.1
		KIND_LEATHER:
			return 2.4
		KIND_SKIN:
			return 2.8
		KIND_CRYSTAL:
			return 0.7
		KIND_SCALES:
			return 2.0
		KIND_HAY:
			return 1.2
		KIND_WATER:
			return 0.45
		KIND_RUNE_STONE:
			return 0.8
	return 1.0

## Guess a surface kind from the colour / roughness / metallic triple that old
## StandardMaterial call sites used to pass. Explicit kinds always win; this
## only makes legacy wood, stone, leaf and metal props pick up sensible detail.
static func infer_kind(color: Color, roughness: float, metallic: float) -> int:
	if metallic >= 0.35:
		return KIND_METAL
	var h := color.h
	var s := color.s
	var v := color.v
	# Very dark near-black surfaces are shadowed stone / void props.
	if v < 0.12 and s < 0.3:
		return KIND_PLAIN
	# Greens and yellow-greens read as foliage / crops.
	if h >= 0.17 and h <= 0.45 and s >= 0.18:
		if roughness >= 0.9 and v > 0.55:
			return KIND_HAY
		return KIND_FOLIAGE
	# Warm browns and tans read as timber.
	if h >= 0.02 and h <= 0.16 and s >= 0.16:
		if roughness >= 0.82:
			return KIND_PLANKS if v >= 0.2 else KIND_ROCK
		return KIND_LEATHER if v < 0.5 else KIND_CLOTH
	# Low saturation: stone when matte, plain metal when glossier.
	if s < 0.16:
		if roughness >= 0.88:
			return KIND_MASONRY if v >= 0.3 else KIND_ROCK
		if roughness <= 0.5:
			return KIND_METAL
		return KIND_ROCK
	# Reds, purples, blues: cloth when matte, shingle slate when dark.
	if roughness >= 0.86:
		if v < 0.4:
			return KIND_SHINGLES
		return KIND_CLOTH
	return KIND_PLAIN

## Build a fresh ShaderMaterial for one object (characters, monsters, props that
## mutate their material). `opts` accepts:
## secondary, emission, emission_energy, rim, rim_color, rim_tint,
## pattern_scale, detail, bump, wetness, patina, specular, vertex_color,
## local_space, noise_offset, flash, flash_color.
static func make(color: Color, roughness := 0.88, metallic := 0.0, kind := KIND_PLAIN, opts: Dictionary = {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("albedo_color", color)
	material.set_shader_parameter("roughness", clampf(roughness, 0.02, 1.0))
	material.set_shader_parameter("metallic", clampf(metallic, 0.0, 1.0))
	material.set_shader_parameter("surface_kind", kind)
	var secondary: Color = opts.get("secondary", _secondary_default(kind))
	material.set_shader_parameter("secondary_color", secondary)
	material.set_shader_parameter("pattern_scale", float(opts.get("pattern_scale", default_scale(kind))))
	material.set_shader_parameter("detail_strength", float(opts.get("detail", 1.0)))
	material.set_shader_parameter("bump_strength", float(opts.get("bump", 0.35 if kind > 0 else 0.0)))
	material.set_shader_parameter("rim_amount", float(opts.get("rim", 0.0)))
	material.set_shader_parameter("rim_tint", float(opts.get("rim_tint", 0.6)))
	material.set_shader_parameter("rim_color", opts.get("rim_color", Color(1.0, 0.94, 0.84)))
	material.set_shader_parameter("specular", float(opts.get("specular", 0.5)))
	material.set_shader_parameter("wetness", float(opts.get("wetness", 0.0)))
	material.set_shader_parameter("patina", float(opts.get("patina", 0.5)))
	material.set_shader_parameter("noise_offset", float(opts.get("noise_offset", 0.0)))
	material.set_shader_parameter("use_vertex_color", bool(opts.get("vertex_color", false)))
	material.set_shader_parameter("local_space", bool(opts.get("local_space", false)))
	var detail_tex := _resolve_texture(opts.get("texture", null), kind)
	if detail_tex != null:
		material.set_shader_parameter("detail_tex", detail_tex)
	material.set_shader_parameter("tex_strength", float(opts.get("tex_strength", 1.0)))
	material.set_shader_parameter("tex_scale", float(opts.get("tex_scale", 1.0)))
	var emission: Color = opts.get("emission", Color(0, 0, 0, 0))
	material.set_shader_parameter("emission_color", emission)
	material.set_shader_parameter("emission_energy", float(opts.get("emission_energy", 0.0)))
	material.set_shader_parameter("flash_color", opts.get("flash_color", Color(1.0, 1.0, 1.0)))
	material.set_shader_parameter("flash_amount", float(opts.get("flash", 0.0)))
	return material

## Cached variant for static world geometry: identical parameters share one
## material so thousands of primitives stay cheap to draw and update.
static func shared(color: Color, roughness := 0.88, metallic := 0.0, kind := KIND_PLAIN, opts: Dictionary = {}) -> ShaderMaterial:
	var key := "%s|%.2f|%.2f|%d|%s" % [color.to_html(), roughness, metallic, kind, str(opts)]
	if _shared.has(key):
		return _shared[key]
	var material := make(color, roughness, metallic, kind, opts)
	_shared[key] = material
	return material

## Convenience: automatic kind selection when none was supplied.
static func auto(color: Color, roughness := 0.88, metallic := 0.0, opts: Dictionary = {}) -> ShaderMaterial:
	return shared(color, roughness, metallic, infer_kind(color, roughness, metallic), opts)

## Hit flash that works for both shader-driven sculpts and legacy standard glow
## materials (monster eyes, weapon glows and spell meshes).
static func apply_flash(material: Material, color: Color, amount: float) -> void:
	if material == null:
		return
	if material is ShaderMaterial:
		var sm := material as ShaderMaterial
		sm.set_shader_parameter("flash_color", color)
		sm.set_shader_parameter("flash_amount", maxf(amount, 0.0) * 1.4)
	elif material is StandardMaterial3D:
		var std := material as StandardMaterial3D
		if not std.has_meta("flash_base_ready"):
			std.set_meta("flash_base_ready", true)
			std.set_meta("flash_base_enabled", std.emission_enabled)
			std.set_meta("flash_base_color", std.emission)
			std.set_meta("flash_base_energy", std.emission_energy_multiplier)
		if amount > 0.01:
			std.emission_enabled = true
			std.emission = color
			std.emission_energy_multiplier = amount * 1.4
		else:
			var base_enabled: bool = std.get_meta("flash_base_enabled", false)
			std.emission_enabled = base_enabled
			if base_enabled:
				std.emission = std.get_meta("flash_base_color", Color(0, 0, 0, 0))
				std.emission_energy_multiplier = float(std.get_meta("flash_base_energy", 0.0))

## Helper to retune an already-built shader material (hero polish, runtime
## palette swaps, wet weather, etc.).
static func retune(material: ShaderMaterial, opts: Dictionary) -> void:
	if material == null:
		return
	for key in opts:
		match key:
			"kind":
				material.set_shader_parameter("surface_kind", int(opts[key]))
			"texture":
				var swapped := _resolve_texture(opts[key], int(material.get_shader_parameter("surface_kind")))
				if swapped != null:
					material.set_shader_parameter("detail_tex", swapped)
			"detail":
				material.set_shader_parameter("detail_strength", float(opts[key]))
			"pattern_scale":
				material.set_shader_parameter("pattern_scale", float(opts[key]))
			"secondary":
				material.set_shader_parameter("secondary_color", opts[key])
			"emission":
				material.set_shader_parameter("emission_color", opts[key])
			"emission_energy":
				material.set_shader_parameter("emission_energy", float(opts[key]))
			"rim":
				material.set_shader_parameter("rim_amount", float(opts[key]))
			"rim_tint":
				material.set_shader_parameter("rim_tint", float(opts[key]))
			"bump":
				material.set_shader_parameter("bump_strength", float(opts[key]))
			"wetness":
				material.set_shader_parameter("wetness", float(opts[key]))
			"patina":
				material.set_shader_parameter("patina", float(opts[key]))
			"roughness":
				material.set_shader_parameter("roughness", float(opts[key]))
			"metallic":
				material.set_shader_parameter("metallic", float(opts[key]))
			_:
				material.set_shader_parameter(key, opts[key])
