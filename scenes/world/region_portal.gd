extends StaticBody3D

## A physical waygate between two regions. Interacting asks RegionProgression
## to verify the route and unlock rules, then fades into the destination map.

@export var region_id := "hearthmere"
@export var sub_location := "city"
@export var destination := "furrows"
@export var accent := Color(1.0, 0.72, 0.34)

var _time := 0.0
var _core: MeshInstance3D
var _glow: OmniLight3D
var _label: Label3D
var _locked := false

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("region_portal")
	_build()
	_refresh_state()
	set_process(true)

func _locked_reason() -> String:
	var parsed := RegionAtlas.parse_destination(destination, region_id)
	var d_region := str(parsed.get("region", ""))
	if not RegionAtlas.is_active_realm(d_region) or not RegionProgression.is_unlocked(d_region):
		return RegionProgression.travel_requirement(d_region)
	if d_region == region_id:
		return RegionProgression.sub_requirement(d_region, str(parsed.get("sub", "city")))
	return ""

func _destination_title() -> String:
	return RegionAtlas.destination_label(destination, region_id)

func _refresh_state() -> void:
	_locked = not RegionProgression.can_travel(destination, region_id, sub_location)
	var title := _destination_title()
	var sub := ""
	if _locked:
		var reason := _locked_reason()
		sub = "\n" + (reason if not reason.is_empty() else "Locked")
	if _label != null:
		_label.text = ("WAYGATE  ·  %s" % title.to_upper()) + (("\n" + sub.strip_edges().to_upper()) if not sub.is_empty() else "\nOPEN ROAD")
		_label.modulate = (accent.lightened(0.25) if not _locked else Color(0.62, 0.6, 0.58))

func _process(delta: float) -> void:
	_time += delta
	if _core != null:
		_core.rotation.y = _time * 0.45
		_core.position.y = 2.15 + sin(_time * 1.4) * 0.12
	if _glow != null:
		_glow.light_energy = (1.15 if not _locked else 0.35) + sin(_time * 2.0) * 0.12
	if int(_time * 2.0) % 4 == 0:
		_refresh_state()

func can_interact() -> bool:
	return true

func get_interaction_range() -> float:
	return 3.6

func get_interaction_prompt() -> String:
	var title := _destination_title()
	if _locked:
		var reason := _locked_reason()
		return "[ E ]     Waygate to %s  ·  %s" % [title, reason if not reason.is_empty() else "Locked"]
	return "[ E ]     Travel through the waygate to %s" % title

func interact(_player: Node) -> void:
	if _locked:
		var reason := _locked_reason()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", reason if not reason.is_empty() else "This waygate is sealed.", 3.2)
		if hud != null and hud.has_method("play_world_sfx"):
			hud.call("play_world_sfx", "deny")
		return
	RegionProgression.try_travel(destination, region_id, sub_location)

func _build() -> void:
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.0
	shape.height = 4.4
	collision.shape = shape
	collision.position.y = 2.2
	add_child(collision)

	var stone := SurfaceKit.make(Color(0.24, 0.25, 0.26), 0.9, 0.05, SurfaceKit.KIND_MASONRY, {"detail": 1.1, "bump": 0.5, "patina": 0.3})
	var trim := SurfaceKit.make(accent.darkened(0.15), 0.4, 0.25, SurfaceKit.KIND_METAL, {"emission": accent, "emission_energy": 0.45})
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.36
		mesh.bottom_radius = 0.58
		mesh.height = 4.2
		mesh.radial_segments = 8
		pillar.mesh = mesh
		pillar.material_override = stone
		pillar.position = Vector3(side * 1.85, 2.1, 0)
		add_child(pillar)
		var cap := MeshInstance3D.new()
		var cap_mesh := SphereMesh.new()
		cap_mesh.radius = 0.42
		cap_mesh.height = 0.84
		cap.mesh = cap_mesh
		cap.material_override = trim
		cap.position = Vector3(side * 1.85, 4.25, 0)
		add_child(cap)
	var lintel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(4.9, 0.55, 0.7)
	lintel.mesh = box
	lintel.material_override = stone
	lintel.position = Vector3(0, 4.55, 0)
	add_child(lintel)

	_core = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.45
	disc.bottom_radius = 1.45
	disc.height = 0.12
	disc.radial_segments = 24
	_core.mesh = disc
	_core.rotation.x = PI * 0.5
	_core.position = Vector3(0, 2.15, 0)
	_core.material_override = SurfaceKit.make(accent.darkened(0.25), 0.15, 0.2, SurfaceKit.KIND_CRYSTAL, {"emission": accent, "emission_energy": 1.6, "rim": 0.7})
	add_child(_core)

	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 2.3
	base_mesh.bottom_radius = 2.6
	base_mesh.height = 0.3
	base_mesh.radial_segments = 20
	base.mesh = base_mesh
	base.position.y = 0.15
	base.material_override = SurfaceKit.make(Color(0.22, 0.23, 0.24), 0.88, 0.08, SurfaceKit.KIND_MASONRY, {"detail": 1.0, "bump": 0.45, "patina": 0.32})
	add_child(base)

	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 2.3, 0.4)
	_glow.light_color = accent
	_glow.light_energy = 1.1
	_glow.omni_range = 8.5
	add_child(_glow)

	_label = Label3D.new()
	_label.font_size = 30
	_label.pixel_size = 0.0075
	_label.position = Vector3(0, 5.45, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.outline_size = 8
	_label.outline_modulate = Color(0.02, 0.025, 0.02, 0.95)
	add_child(_label)
