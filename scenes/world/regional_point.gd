extends StaticBody3D

## Reusable exploration, gathering, guild, dungeon, waystone and service landmark.

const REGIONAL_LOOT := preload("res://scenes/world/world_loot.gd")

@export var point_id := ""
@export var point_kind := "landmark"
@export var region_id := "hearthmere"
@export var material_id := "hearth_herb"
@export var display_title := "Forgotten Landmark"
@export var minimum_level := 1
@export var reward_gold := 20
@export var accent := Color(0.7, 0.9, 0.75)
@export var dungeon_id := ""
@export var requires := ""
@export var service_id := ""

var _time := 0.0
var _glow: OmniLight3D
var _core: MeshInstance3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("regional_point")
	_build()
	set_process(VFXKit.enabled())

func can_interact() -> bool:
	return true

func get_interaction_range() -> float:
	return 3.0

func get_interaction_prompt() -> String:
	match point_kind:
		"guild": return "[ E ]     Read the Adventurers' Guild board"
		"dungeon":
			if not RegionProgression.can_enter_dungeon(region_id, dungeon_id):
				return "[ E ]     %s  ·  %s" % [display_title, RegionProgression.dungeon_requirement_text(region_id, dungeon_id)]
			return "[ E ]     Enter %s" % display_title
		"gather": return "[ E ]     Gather %s" % display_title
		"treasure":
			if not requires.is_empty() and not RegionProgression.requirement_met(region_id, requires):
				return "[ E ]     %s  ·  %s" % [display_title, RegionProgression.requirement_text(requires)]
			return "[ E ]     Search %s" % display_title
		"waystone":
			if RegionProgression.waystone_lit(region_id):
				return "[ E ]     Rest at the waystone of %s" % str(RegionAtlas.profile(region_id).get("name", region_id))
			return "[ E ]     Light the waystone of %s" % str(RegionAtlas.profile(region_id).get("name", region_id))
		"service": return "[ E ]     Use %s" % display_title
	return "[ E ]     Explore %s" % display_title

func interact(_player: Node) -> void:
	match point_kind:
		"guild":
			RegionProgression.open_contract_board(region_id)
		"dungeon":
			if not RegionProgression.can_enter_dungeon(region_id, dungeon_id):
				_toast("%s  ·  %s" % [display_title, RegionProgression.dungeon_requirement_text(region_id, dungeon_id)])
				return
			var manager := get_tree().get_first_node_in_group("dungeon_manager")
			if manager != null and manager.has_method("enter_dungeon"):
				manager.call("enter_dungeon", region_id, dungeon_id)
		"gather":
			RegionProgression.gather(region_id, material_id)
			var mat_name := str(REGIONAL_LOOT.MATERIALS.get(material_id, {}).get("name", display_title))
			_toast("Gathered %s. It is stored in your regional satchel." % mat_name)
			queue_free()
		"treasure":
			if not requires.is_empty() and not RegionProgression.requirement_met(region_id, requires):
				_toast(RegionProgression.requirement_text(requires) + ".")
				return
			if RegionProgression.has_discovery(region_id, point_id):
				_toast("The cache has already been picked clean.")
				return
			RegionProgression.record_exploration(region_id, point_id)
			RegionProgression.record_treasure(region_id, point_id)
			var materials: Array = RegionAtlas.profile(region_id).get("materials", ["hearth_herb"])
			var material := str(materials[randi_range(0, materials.size() - 1)])
			RegionProgression.gather(region_id, material, 2)
			var hud := get_tree().get_first_node_in_group("hud")
			if hud != null and hud.has_method("grant_realm_boon"):
				hud.call("grant_realm_boon", display_title, 60 + int(RegionAtlas.profile(region_id).get("level", 1)) * 18, 0.0, 0.08, false)
			_toast("You uncover %s and its regional cache of %s." % [display_title, str(REGIONAL_LOOT.MATERIALS.get(material, {}).get("name", material))])
			queue_free()
		"waystone":
			var first := not RegionProgression.waystone_lit(region_id)
			RegionProgression.record_exploration(region_id, point_id)
			var hud := get_tree().get_first_node_in_group("hud")
			if hud != null and hud.has_method("grant_realm_boon"):
				hud.call("grant_realm_boon", "Waystone of %s" % str(RegionAtlas.profile(region_id).get("name", region_id)), 25 if first else 0, 0.0, 0.30, false)
			if first:
				_toast("The waystone wakes. The regional boss can now be roused once the elite and dungeon are dealt with.")
		"service":
			var hud := get_tree().get_first_node_in_group("hud")
			match service_id:
				"forge", "smith":
					RegionProgression.open_forge(region_id)
				"guild":
					RegionProgression.open_contract_board(region_id)
				"inn":
					if hud != null and hud.has_method("_realm_rest"):
						hud.call("_realm_rest", region_id)
				"shop":
					if hud != null and hud.has_method("open_realm_shop"):
						hud.call("open_realm_shop", region_id)
				_:
					if "forge" in display_title.to_lower():
						RegionProgression.open_forge(region_id)
					elif "guild" in display_title.to_lower():
						RegionProgression.open_contract_board(region_id)
					elif hud != null and hud.has_method("grant_realm_boon"):
						hud.call("grant_realm_boon", display_title, 0, 0.0, 0.18, false)
		_:
			if not RegionProgression.has_discovery(region_id, point_id):
				RegionProgression.record_exploration(region_id, point_id)
				var hud := get_tree().get_first_node_in_group("hud")
				if hud != null and hud.has_method("grant_realm_boon"):
					hud.call("grant_realm_boon", display_title, reward_gold, 0.0, 0.03, false)
				_toast("Discovered %s." % display_title)
			queue_free()

func _toast(message: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", message, 2.8)

func _build() -> void:
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.72 if point_kind in ["dungeon", "waystone"] else 0.52
	collision.shape = shape
	collision.position.y = 0.65
	add_child(collision)
	var tall := point_kind in ["dungeon", "waystone"]
	var base := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.62 if tall else 0.36
	cylinder.bottom_radius = cylinder.top_radius * 1.12
	cylinder.height = 0.3 if tall else 0.28
	cylinder.radial_segments = 10
	base.mesh = cylinder
	base.position.y = 0.15 if tall else 0.14
	base.material_override = SurfaceKit.make(Color(0.25, 0.27, 0.24), 0.94, 0.05, SurfaceKit.KIND_MASONRY, {"detail": 0.8, "bump": 0.4})
	add_child(base)
	if tall:
		for side in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var post_mesh := CylinderMesh.new()
			post_mesh.top_radius = 0.16
			post_mesh.bottom_radius = 0.24
			post_mesh.height = 1.7 if point_kind == "waystone" else 2.6
			post_mesh.radial_segments = 6
			post.mesh = post_mesh
			post.position = Vector3(side * 0.72, post_mesh.height * 0.5, 0)
			post.material_override = SurfaceKit.make(Color(0.28, 0.3, 0.3), 0.9, 0.05, SurfaceKit.KIND_ROCK, {"detail": 1.0})
			add_child(post)
	_core = MeshInstance3D.new()
	var orb := SphereMesh.new()
	orb.radius = 0.2 if not tall else 0.5
	orb.height = orb.radius * 1.8
	orb.radial_segments = 10
	orb.rings = 6
	_core.mesh = orb
	_core.position.y = 0.65 if not tall else (1.45 if point_kind == "waystone" else 0.62)
	_core.material_override = SurfaceKit.make(accent, 0.2, 0.22, SurfaceKit.KIND_CRYSTAL, {"emission": accent, "emission_energy": 1.4, "rim": 0.55})
	add_child(_core)
	_glow = OmniLight3D.new()
	_glow.light_color = accent
	_glow.light_energy = 0.8
	_glow.omni_range = 4.8
	_glow.position.y = 0.9
	add_child(_glow)
	var label := Label3D.new()
	label.text = display_title.to_upper()
	label.font_size = 24
	label.pixel_size = 0.006
	label.position.y = 2.0 if not tall else 2.5
	label.modulate = accent.lightened(0.3)
	label.outline_size = 6
	label.outline_modulate = Color(0.025, 0.03, 0.025, 0.92)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func _process(delta: float) -> void:
	_time += delta
	var base_y := 0.65 if point_kind not in ["dungeon", "waystone"] else (1.45 if point_kind == "waystone" else 0.62)
	if _core != null:
		_core.position.y = base_y + sin(_time * 1.7) * 0.09
		_core.rotation.y = _time * 0.38
	if _glow != null:
		_glow.light_energy = 0.72 + sin(_time * 2.2) * 0.15
