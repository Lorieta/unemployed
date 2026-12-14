extends Node3D

## A living illusion of the hero.
##
## The old decoy was a single stretched capsule, which read as a floating pill
## rather than a copy of the caster. This node duplicates the hero's dressed
## `Visual` rig at the moment the spell lands and then mirrors every joint each
## frame, so the clone keeps the class outfit, the weapon, the cape, the tail
## and even the current walk / attack pose while it stands in the road.

## Tint used by the foxfire reflection. Kept semi-transparent and unshaded so
## the silhouette stays readable without pretending to be a second solid hero.
const GHOST_COLOR := Color(0.62, 1.0, 0.9, 1.0)

var _source: Node3D
var _links: Array = []
var _ghost_material: StandardMaterial3D
var _rune_material: StandardMaterial3D
var _rune_root: Node3D
var _duration := 5.0
var _elapsed := 0.0
var _base_y := 0.0

func setup(source: Node3D, duration: float) -> void:
	_source = source
	_duration = maxf(duration, 0.2)
	_base_y = position.y

	var visual := source.get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	var copy := visual.duplicate() as Node3D
	copy.name = "IllusionVisual"
	add_child(copy)

	_ghost_material = StandardMaterial3D.new()
	_ghost_material.albedo_color = Color(GHOST_COLOR.r, GHOST_COLOR.g, GHOST_COLOR.b, 0.48)
	_ghost_material.emission_enabled = true
	_ghost_material.emission = Color(GHOST_COLOR.r, GHOST_COLOR.g, GHOST_COLOR.b)
	_ghost_material.emission_energy_multiplier = 1.15
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint_ghost(copy)
	_link(visual, copy)
	_build_rune()

func _paint_ghost(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		mesh.material_override = _ghost_material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif node is OmniLight3D:
		(node as OmniLight3D).visible = false
	for child in node.get_children():
		_paint_ghost(child)

func _link(source: Node3D, copy: Node3D) -> void:
	var count := mini(source.get_child_count(), copy.get_child_count())
	for i in count:
		var from := source.get_child(i)
		var to := copy.get_child(i)
		if from is Node3D and to is Node3D:
			_links.append([from, to])
			_link(from as Node3D, to as Node3D)

func _build_rune() -> void:
	_rune_root = Node3D.new()
	_rune_root.position = Vector3(0.0, 0.045, 0.0)
	add_child(_rune_root)
	_rune_material = StandardMaterial3D.new()
	_rune_material.albedo_color = Color(GHOST_COLOR.r, GHOST_COLOR.g, GHOST_COLOR.b, 0.55)
	_rune_material.emission_enabled = true
	_rune_material.emission = Color(GHOST_COLOR.r, GHOST_COLOR.g, GHOST_COLOR.b)
	_rune_material.emission_energy_multiplier = 1.4
	_rune_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rune_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rune_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	torus.rings = 28
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = _rune_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rune_root.add_child(ring)

	for i in 8:
		var angle := TAU * float(i) / 8.0
		var glyph := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.045, 0.012, 0.16)
		glyph.mesh = box
		glyph.material_override = _rune_material
		glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glyph.position = Vector3(sin(angle), 0.0, cos(angle)) * 0.79
		glyph.rotation.y = angle
		_rune_root.add_child(glyph)

func _process(delta: float) -> void:
	_elapsed += delta
	if not is_instance_valid(_source):
		queue_free()
		return

	for entry in _links:
		var from = entry[0]
		var to = entry[1]
		if is_instance_valid(from) and is_instance_valid(to):
			to.transform = from.transform
			to.visible = from.visible

	var fade_in := smoothstep(0.0, 0.28, _elapsed)
	var fade_out := 1.0 - smoothstep(_duration - 0.55, _duration, _elapsed)
	var presence := clampf(fade_in * fade_out, 0.0, 1.0)
	if _ghost_material != null:
		_ghost_material.albedo_color.a = 0.48 * presence
		_ghost_material.emission_energy_multiplier = 1.15 * presence
	if _rune_material != null:
		_rune_material.albedo_color.a = 0.55 * presence
		_rune_material.emission_energy_multiplier = 1.4 * presence
	if _rune_root != null:
		_rune_root.rotation.y += delta * 0.85
		_rune_root.scale = Vector3.ONE * (0.92 + 0.08 * sin(_elapsed * 2.2))
	position.y = _base_y + sin(_elapsed * 2.1) * 0.012
