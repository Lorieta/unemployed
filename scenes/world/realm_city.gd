class_name RealmCity
extends RefCounted

## Per-realm kingdom blueprints and the procedural builder for each realm's
## Main City. Every realm gets its own royal seat architecture, plaza
## centerpiece, curtain wall with four named gates, four named districts,
## market stall, healer's tent, forge, inn and a ring of town houses. All
## geometry sits on the existing hub and follows the terrain height, so the
## hero always stands on solid ground at the spawn and at every gate.

const WALL_RADIUS := 25.5
const WALL_HEIGHT := 5.2
const WALL_THICK := 1.25
const GATE_SPAN := 3.45
## Wall panels sink below the local terrain so sloped ground never opens a gap
## underneath the curtain wall.
const WALL_EMBED := 1.1

const ANCHORS := {
	"spawn": Vector2(0.0, 14.5),
	"waystone": Vector2(0.0, -8.5),
	"seat": Vector2(0.0, -17.5),
	"forge": Vector2(-16.5, -5.0),
	"inn": Vector2(16.5, -5.0),
	"market_stall": Vector2(11.5, 7.5),
	"healer_tent": Vector2(-11.5, 7.5),
	"guild_board": Vector2(7.0, 15.5),
	"guildmaster": Vector2(-8.6, -13.6),
	"quartermaster": Vector2(4.8, 15.0),
	"merchant": Vector2(10.5, 5.0),
	"smith": Vector2(-14.0, -4.5),
	"healer": Vector2(-10.0, 5.0),
	"innkeeper": Vector2(14.0, -4.5),
	"guide": Vector2(-2.0, 16.5),
}

const VILLAGER_SPOTS := [Vector2(-7.5, 3.5), Vector2(7.0, 10.5), Vector2(-6.0, -10.5)]
const VILLAGER_NAMES := ["villager_a", "villager_b", "villager_c"]
const VILLAGER_WANDER := [1.5, 1.3, 1.8]
const DISTRICT_ANGLES := [60.0, 120.0, 240.0, 300.0]

## Ten kingdoms. Each blueprint names the royal seat, its architecture, the
## plaza centerpiece, the city gate, four districts and the kingdom palette.
const BLUEPRINTS := {
	"hearthmere": {
		"kingdom": "The Lantern Kingdom of Hearthmere", "seat_name": "The Lantern Hall", "seat_kind": "manor",
		"centerpiece": "fountain", "gate_name": "Lampgate",
		"districts": ["Lantern Row", "Guildward", "Hearthside", "Southmarket"],
		"wall": Color(0.46, 0.43, 0.38), "roof": Color(0.32, 0.22, 0.15), "house": Color(0.62, 0.5, 0.36), "trim": Color(0.72, 0.5, 0.24),
	},
	"furrows": {
		"kingdom": "The Harvest Kingdom of Millcross", "seat_name": "The Turning Mill Hall", "seat_kind": "windmill",
		"centerpiece": "mill", "gate_name": "Millgate",
		"districts": ["Wheatward", "Sheaf Row", "Miller's Green", "Harvest Gate"],
		"wall": Color(0.64, 0.52, 0.34), "roof": Color(0.5, 0.32, 0.16), "house": Color(0.74, 0.62, 0.4), "trim": Color(0.86, 0.66, 0.24),
	},
	"tideglass": {
		"kingdom": "The Moon-Tide Kingdom of Saltmere", "seat_name": "The Moon-Tide Palace", "seat_kind": "palace",
		"centerpiece": "bell", "gate_name": "Saltgate",
		"districts": ["Harbor Ward", "Bell Row", "Pearl Market", "Tidewatch"],
		"wall": Color(0.76, 0.78, 0.74), "roof": Color(0.2, 0.46, 0.52), "house": Color(0.84, 0.86, 0.82), "trim": Color(0.32, 0.68, 0.76),
	},
	"whisperwood": {
		"kingdom": "The Rootcourt of Mosslight", "seat_name": "The Rootcourt", "seat_kind": "root_hall",
		"centerpiece": "worldtree", "gate_name": "ThornGate",
		"districts": ["Canopy Ward", "Spore Row", "Moss Ring", "Faelight Green"],
		"wall": Color(0.26, 0.34, 0.24), "roof": Color(0.16, 0.34, 0.2), "house": Color(0.4, 0.42, 0.28), "trim": Color(0.44, 0.76, 0.42),
	},
	"greyspire": {
		"kingdom": "The Watch Kingdom of Northwatch", "seat_name": "The Watch Citadel", "seat_kind": "citadel",
		"centerpiece": "brazier", "gate_name": "Irongate",
		"districts": ["Muster Ward", "Causeway Row", "Ash Barracks", "Northwatch Green"],
		"wall": Color(0.36, 0.38, 0.42), "roof": Color(0.18, 0.2, 0.24), "house": Color(0.46, 0.48, 0.52), "trim": Color(0.62, 0.7, 0.78),
	},
	"frostspine": {
		"kingdom": "The Winter Kingdom of Coldharbor", "seat_name": "The Icecrown Keep", "seat_kind": "keep",
		"centerpiece": "icecrystal", "gate_name": "Frostgate",
		"districts": ["Hearth Ward", "Snowmarket", "Glacier Row", "Longnight Green"],
		"wall": Color(0.68, 0.78, 0.86), "roof": Color(0.36, 0.52, 0.64), "house": Color(0.74, 0.82, 0.88), "trim": Color(0.52, 0.8, 0.96),
	},
	"cinder": {
		"kingdom": "The Ember Kingdom of Ashen Rest", "seat_name": "The Ember Foundry", "seat_kind": "foundry",
		"centerpiece": "anvil", "gate_name": "Cindergate",
		"districts": ["Slag Row", "Forge Ward", "Ashmarket", "Ventwalk"],
		"wall": Color(0.22, 0.18, 0.17), "roof": Color(0.14, 0.1, 0.1), "house": Color(0.34, 0.24, 0.2), "trim": Color(1.0, 0.46, 0.16),
	},
	"barrows": {
		"kingdom": "The Ninefold Kingdom of Lantern's End", "seat_name": "The Nine Kings' Mausoleum", "seat_kind": "mausoleum",
		"centerpiece": "cairn", "gate_name": "Mourngate",
		"districts": ["Cairn Row", "Lampward", "Wisp Market", "Silent Green"],
		"wall": Color(0.36, 0.4, 0.42), "roof": Color(0.2, 0.24, 0.3), "house": Color(0.48, 0.5, 0.52), "trim": Color(0.6, 0.82, 0.92),
	},
	"skyhold": {
		"kingdom": "The Windward Kingdom of Cloudrest", "seat_name": "The Cloudrest Observatory", "seat_kind": "observatory",
		"centerpiece": "orrery", "gate_name": "Skygate",
		"districts": ["Windward", "Aerie Row", "Chime Market", "Terrace Green"],
		"wall": Color(0.8, 0.85, 0.9), "roof": Color(0.34, 0.5, 0.66), "house": Color(0.82, 0.87, 0.92), "trim": Color(0.56, 0.78, 0.98),
	},
	"crown": {
		"kingdom": "The Last Vigil of the Hollow Crown", "seat_name": "The Last Vigil Throne", "seat_kind": "throne",
		"centerpiece": "crown_spire", "gate_name": "Voidgate",
		"districts": ["Vigil Ward", "Onyx Row", "Gloam Market", "Thronewalk"],
		"wall": Color(0.2, 0.16, 0.26), "roof": Color(0.14, 0.1, 0.2), "house": Color(0.3, 0.24, 0.4), "trim": Color(0.7, 0.44, 1.0),
	},
}

static func blueprint(region_id: String) -> Dictionary:
	var source: Dictionary = BLUEPRINTS.get(region_id, BLUEPRINTS["hearthmere"])
	var out := source.duplicate(true)
	out["region"] = region_id
	out["accent"] = RegionAtlas.profile(region_id).get("accent", Color(1.0, 0.72, 0.34))
	out["town"] = str(RegionAtlas.profile(region_id).get("town", region_id))
	return out

static func anchor(key: String) -> Vector3:
	var v: Vector2 = ANCHORS.get(key, Vector2.ZERO)
	return Vector3(v.x, 0.0, v.y)

static func anchor_list() -> Array:
	var out: Array = []
	for key in ANCHORS.keys():
		var v: Vector2 = ANCHORS[key]
		out.append(Vector2(v.x, v.y))
	for v in VILLAGER_SPOTS:
		out.append(v)
	return out

static func _place(world, key: String) -> Vector3:
	var p := anchor(key)
	p.y = float(world._ground_y(p.x, p.z))
	return p

static func _facing_center(pos: Vector3) -> float:
	return atan2(-pos.x, -pos.z)

# ---------------------------------------------------------------------------
# Builders
# ---------------------------------------------------------------------------

static func build(world, hub: Node3D) -> Dictionary:
	var rid := str(world.get("region_id"))
	var bp := blueprint(rid)
	var accent: Color = bp.get("accent", Color(1.0, 0.72, 0.34))
	var stats := {"region": rid, "blueprint": bp, "house_count": 0, "wall_segments": 0, "gates": 4, "district_signs": 0}
	_build_roads(world, hub, bp)
	stats["wall_segments"] = _build_walls(world, hub, bp, accent)
	_build_plaza(world, hub, bp, accent)
	_build_centerpiece(world, hub, bp, accent)
	_build_seat(world, hub, bp, accent)
	_build_forge(world, hub, bp, accent)
	_build_inn(world, hub, bp, accent)
	_build_market_stall(world, hub, bp, accent)
	_build_healer_tent(world, hub, bp, accent)
	_build_district_signs(world, hub, bp, accent, stats)
	stats["house_count"] = _build_houses(world, hub, bp, accent)
	_build_east_road(world, hub, bp)
	return stats

static func _build_roads(world, hub: Node3D, bp: Dictionary) -> void:
	var road: Material = world._material(Color(0.42, 0.38, 0.3), SurfaceKit.KIND_EARTH, 0.0, {"detail": 0.9, "bump": 0.35})
	var z := -24.0
	while z <= 24.0:
		var gy := float(world._ground_y(0.0, z))
		world._add_box(hub, Vector3(0.0, gy + 0.04, z), Vector3(5.4, 0.08, 2.04), road)
		z += 2.0
	var x := -24.0
	while x <= 24.0:
		if absf(x) > 2.8:
			var gy2 := float(world._ground_y(x, 0.0))
			world._add_box(hub, Vector3(x, gy2 + 0.045, 0.0), Vector3(2.04, 0.08, 5.4), road)
		x += 2.0

static func _build_east_road(world, hub: Node3D, bp: Dictionary) -> void:
	var road: Material = world._material(Color(0.42, 0.38, 0.3), SurfaceKit.KIND_EARTH, 0.0, {"detail": 0.9, "bump": 0.35})
	var x := 26.5
	while x <= 63.0:
		var gy := float(world._ground_y(x, 0.0))
		world._add_box(hub, Vector3(x, gy + 0.05, 0.0), Vector3(2.06, 0.09, 5.4), road)
		x += 2.0

static func _build_walls(world, hub: Node3D, bp: Dictionary, accent: Color) -> int:
	var wall_col: Color = bp.get("wall", Color(0.46, 0.43, 0.38))
	var stone: Material = world._material(wall_col, SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.1, "bump": 0.45})
	var dark: Material = world._material(wall_col.darkened(0.28), SurfaceKit.KIND_MASONRY)
	var trim: Material = world._material((bp.get("trim", accent) as Color), SurfaceKit.KIND_CRYSTAL, 0.45)
	var colliders := StaticBody3D.new()
	colliders.name = "KingdomWallColliders"
	hub.add_child(colliders)
	var steps := 48
	var chord := 2.0 * WALL_RADIUS * sin(PI / float(steps)) + 0.45
	var kept := 0
	for i in steps:
		var mid := TAU * (float(i) + 0.5) / float(steps)
		var deg := rad_to_deg(mid)
		if deg > 180.0:
			deg -= 360.0
		var nearest := roundf(deg / 90.0) * 90.0
		if absf(deg - nearest) < 8.0:
			continue
		kept += 1
		var cx := cos(mid) * WALL_RADIUS
		var cz := sin(mid) * WALL_RADIUS
		var gy := float(world._ground_y(cx, cz))
		var height := WALL_HEIGHT + WALL_EMBED
		var top_y := gy + WALL_HEIGHT
		var center := Vector3(cx, top_y - height * 0.5, cz)
		# For a ring point (cos(mid), sin(mid)), the tangent-aligned Y rotation
		# is PI*0.5 - mid: the panel's long axis follows the wall and its thin
		# axis points radially outward (instead of sticking out like a spoke).
		var rot_y := PI * 0.5 - mid
		var box: MeshInstance3D = world._add_box(hub, center, Vector3(chord, height, WALL_THICK), stone)
		box.rotation.y = rot_y
		# Continuous coping cap ties neighbouring panels into one solid wall.
		var coping: MeshInstance3D = world._add_box(hub, Vector3(cx, top_y + 0.06, cz), Vector3(chord + 0.06, 0.22, WALL_THICK + 0.24), dark)
		coping.rotation.y = rot_y
		var merlon: MeshInstance3D = world._add_box(hub, Vector3(cx, top_y + 0.42, cz), Vector3(chord * 0.42, 0.52, WALL_THICK * 1.1), stone)
		merlon.rotation.y = rot_y
		_add_col(colliders, center, Vector3(chord, height, WALL_THICK), rot_y)
		# Accent band along the inner face.
		var band: MeshInstance3D = world._add_box(hub, Vector3(cx - cos(mid) * (WALL_THICK * 0.5 + 0.04), gy + 1.5, cz - sin(mid) * (WALL_THICK * 0.5 + 0.04)), Vector3(chord * 0.82, 0.16, 0.08), trim)
		band.rotation.y = rot_y
	# Four open cardinal gates: towers, lintel, banner, gate name.
	for k in 4:
		var a := float(k) * PI * 0.5
		var gx := cos(a) * WALL_RADIUS
		var gz := sin(a) * WALL_RADIUS
		var tangent := Vector3(-sin(a), 0.0, cos(a))
		var gy_gate := float(world._ground_y(gx, gz))
		for side: float in [-1.0, 1.0]:
			var tpos: Vector3 = Vector3(gx, 0.0, gz) + tangent * (side * GATE_SPAN)
			var gy_t := float(world._ground_y(tpos.x, tpos.z))
			world._add_cylinder(hub, Vector3(tpos.x, gy_t + 2.9, tpos.z), 1.35, 6.8, stone)
			world._add_cylinder(hub, Vector3(tpos.x, gy_t + 6.45, tpos.z), 1.55, 0.42, dark)
			world._add_cylinder(hub, Vector3(tpos.x, gy_t + 7.0, tpos.z), 0.42, 0.9, trim)
			_add_cylinder_col(colliders, Vector3(tpos.x, gy_t + 2.9, tpos.z), 1.35, 6.8)
		# At k=0 (east) the wall runs along Z; at k=1 (south) along X.
		var lintel_along_x := k % 2 == 1
		var lintel_size := Vector3(GATE_SPAN * 2.0 + 2.7, 0.95, 1.7) if lintel_along_x else Vector3(1.7, 0.95, GATE_SPAN * 2.0 + 2.7)
		world._add_box(hub, Vector3(gx, gy_gate + 5.45, gz), lintel_size, dark)
		world._add_box(hub, Vector3(gx, gy_gate + 6.1, gz), Vector3(1.6, 0.7, 1.6), trim)
		var label := Label3D.new()
		label.text = str(bp.get("gate_name", "Gate")).to_upper()
		label.font_size = 56
		label.pixel_size = 0.009
		label.position = Vector3(gx, gy_gate + 7.35, gz)
		label.modulate = accent.lightened(0.32)
		label.outline_size = 10
		label.outline_modulate = Color(0.03, 0.025, 0.03, 0.95)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hub.add_child(label)
		var gate_light := OmniLight3D.new()
		gate_light.position = Vector3(gx, gy_gate + 4.6, gz)
		gate_light.light_color = accent
		gate_light.light_energy = 0.85
		gate_light.omni_range = 9.0
		hub.add_child(gate_light)
	return kept

static func _build_plaza(world, hub: Node3D, bp: Dictionary, accent: Color) -> void:
	var plaza: Material = world._material(Color(0.44, 0.42, 0.37), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.0, "bump": 0.3})
	world._add_cylinder(hub, Vector3(0.0, 0.045, 0.0), 8.6, 0.1, plaza)
	var inlay: Material = world._material((bp.get("trim", accent) as Color).darkened(0.1), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 0.8})
	for k in 4:
		var a := float(k) * PI * 0.5 + PI * 0.25
		var p := Vector3(cos(a) * 5.4, 0.1, sin(a) * 5.4)
		var tile: MeshInstance3D = world._add_box(hub, p, Vector3(1.5, 0.05, 1.5), inlay)
		tile.rotation.y = a

# --- plaza centerpieces ----------------------------------------------------

static func _build_centerpiece(world, hub: Node3D, bp: Dictionary, accent: Color) -> void:
	var root := Node3D.new()
	root.name = "Centerpiece_%s" % str(bp.get("centerpiece", "fountain"))
	hub.add_child(root)
	var solid := StaticBody3D.new()
	root.add_child(solid)
	var stone: Material = world._material(Color(0.42, 0.42, 0.4), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.0, "bump": 0.4})
	var dark: Material = world._material(Color(0.2, 0.2, 0.22), SurfaceKit.KIND_MASONRY)
	var glow: Material = world._material(accent, SurfaceKit.KIND_CRYSTAL, 1.6)
	var wood: Material = world._material(Color(0.36, 0.25, 0.14), SurfaceKit.KIND_PLANKS)
	var metal: Material = world._material(Color(0.32, 0.33, 0.36), SurfaceKit.KIND_METAL, 0.0, {"metallic": 0.45})
	var light := OmniLight3D.new()
	light.light_color = accent
	light.light_energy = 1.25
	light.omni_range = 12.0
	light.position = Vector3(0, 2.6, 0)
	root.add_child(light)
	match str(bp.get("centerpiece", "fountain")):
		"fountain":
			world._add_cylinder(root, Vector3(0, 0.38, 0), 2.0, 0.76, stone)
			world._add_cylinder(root, Vector3(0, 0.72, 0), 1.66, 0.1, world._material(accent, SurfaceKit.KIND_CRYSTAL, 0.55))
			world._add_cylinder(root, Vector3(0, 1.2, 0), 0.42, 1.5, stone)
			world._add_cylinder(root, Vector3(0, 2.05, 0), 0.86, 0.16, stone)
			world._add_cylinder(root, Vector3(0, 2.7, 0), 0.3, 1.1, glow)
			_add_cylinder_col(solid, Vector3(0, 0.8, 0), 2.0, 1.6)
		"mill":
			world._add_cylinder(root, Vector3(0, 1.0, 0), 1.55, 2.0, stone)
			world._add_cylinder(root, Vector3(0, 2.25, 0), 1.35, 0.5, dark)
			world._add_box(root, Vector3(0, 3.9, 0), Vector3(0.3, 3.4, 0.3), wood)
			for k in 4:
				var arm: MeshInstance3D = world._add_box(root, Vector3(0, 3.9, 0), Vector3(0.3, 3.6, 0.12), wood)
				arm.rotation.z = float(k) * PI * 0.25 + PI * 0.25
				var sail: MeshInstance3D = world._add_box(root, Vector3(0, 3.9, 0.05), Vector3(0.9, 2.2, 0.06), world._material(accent, SurfaceKit.KIND_CLOTH, 0.3))
				sail.rotation.z = float(k) * PI * 0.25 + PI * 0.25
				sail.position.x = cos(float(k) * PI * 0.25 + PI * 0.25) * 0.5
				sail.position.y = 3.9 + sin(float(k) * PI * 0.25 + PI * 0.25) * 0.5
			world._add_box(root, Vector3(0, 3.9, 0.2), Vector3(0.5, 0.5, 0.5), glow)
			_add_cylinder_col(solid, Vector3(0, 1.2, 0), 1.65, 2.4)
		"bell":
			for side: float in [-1.0, 1.0]:
				world._add_box(root, Vector3(side * 1.7, 1.9, 0), Vector3(0.3, 3.8, 0.3), wood)
			world._add_box(root, Vector3(0, 3.75, 0), Vector3(4.1, 0.34, 0.42), wood)
			world._add_box(root, Vector3(0, 3.55, 0), Vector3(0.2, 0.4, 0.2), metal)
			var bell: MeshInstance3D = world._add_cylinder(root, Vector3(0, 2.55, 0), 0.86, 1.5, world._material(accent, SurfaceKit.KIND_METAL, 0.6, {"metallic": 0.5}))
			bell.scale = Vector3(1.0, 1.0, 1.0)
			world._add_cylinder(root, Vector3(0, 1.76, 0), 0.26, 0.24, metal)
			world._add_cylinder(root, Vector3(0, 0.28, 0), 2.0, 0.56, stone)
			_add_cylinder_col(solid, Vector3(0, 0.7, 0), 2.0, 1.4)
		"worldtree":
			world._add_cylinder(root, Vector3(0, 0.3, 0), 2.1, 0.6, stone)
			world._add_cylinder(root, Vector3(0, 2.1, 0), 0.72, 3.4, wood)
			for k in 5:
				var a := TAU * float(k) / 5.0
				var root_arm: MeshInstance3D = world._add_box(root, Vector3(cos(a) * 0.95, 0.95, sin(a) * 0.95), Vector3(0.42, 0.42, 1.7), wood)
				root_arm.rotation.y = -a + PI * 0.5
			var leaf_mat: Material = world._material(Color(0.24, 0.5, 0.28), SurfaceKit.KIND_FOLIAGE)
			for entry in [Vector3(0, 4.4, 0), Vector3(1.3, 4.0, 0.4), Vector3(-1.2, 4.1, -0.5), Vector3(0.2, 4.7, -1.2), Vector3(-0.4, 4.6, 1.15)]:
				world._add_sphere(root, entry, 1.55, leaf_mat)
			for k in 4:
				var a2 := TAU * float(k) / 4.0 + 0.6
				world._add_sphere(root, Vector3(cos(a2) * 1.5, 3.9 + 0.2 * float(k % 2), sin(a2) * 1.5), 0.28, glow)
			_add_cylinder_col(solid, Vector3(0, 1.2, 0), 1.0, 2.4)
		"brazier":
			world._add_cylinder(root, Vector3(0, 0.35, 0), 1.8, 0.7, stone)
			world._add_cylinder(root, Vector3(0, 1.15, 0), 0.85, 0.9, dark)
			world._add_cylinder(root, Vector3(0, 1.72, 0), 1.25, 0.34, metal)
			var fire: MeshInstance3D = world._add_sphere(root, Vector3(0, 2.35, 0), 0.72, glow)
			fire.scale = Vector3(1.0, 1.5, 1.0)
			world._add_sphere(root, Vector3(0.35, 2.85, 0.15), 0.34, glow)
			world._add_sphere(root, Vector3(-0.32, 2.65, -0.12), 0.3, glow)
			_add_cylinder_col(solid, Vector3(0, 1.0, 0), 1.8, 2.0)
		"icecrystal":
			world._add_cylinder(root, Vector3(0, 0.3, 0), 2.0, 0.6, stone)
			var ice: Material = world._material(accent, SurfaceKit.KIND_CRYSTAL, 1.1)
			var shards := [
				[Vector3(0, 2.3, 0), Vector3(1.0, 4.0, 1.0), 0.0, 0.0],
				[Vector3(1.1, 1.75, 0.3), Vector3(0.62, 2.6, 0.62), 0.35, 0.12],
				[Vector3(-1.0, 1.65, -0.35), Vector3(0.55, 2.4, 0.55), -0.32, -0.1],
				[Vector3(0.2, 1.5, -1.15), Vector3(0.48, 2.1, 0.48), 0.12, -0.4],
				[Vector3(-0.45, 1.45, 1.05), Vector3(0.46, 2.0, 0.46), -0.14, 0.38],
			]
			for s in shards:
				var shard: MeshInstance3D = world._add_box(root, s[0], s[1], ice)
				shard.rotation = Vector3(s[3], 0.0, s[2])
			_add_cylinder_col(solid, Vector3(0, 1.0, 0), 1.9, 2.0)
		"anvil":
			world._add_cylinder(root, Vector3(0, 0.3, 0), 2.0, 0.6, world._material(Color(0.2, 0.16, 0.14), SurfaceKit.KIND_ROCK))
			world._add_box(root, Vector3(0, 1.0, 0), Vector3(1.8, 0.8, 1.3), dark)
			world._add_box(root, Vector3(0, 1.55, 0), Vector3(2.6, 0.42, 0.95), metal)
			world._add_box(root, Vector3(1.62, 1.55, 0), Vector3(0.8, 0.3, 0.55), metal)
			world._add_box(root, Vector3(0, 1.8, 0), Vector3(0.16, 0.1, 1.1), glow)
			world._add_sphere(root, Vector3(0, 2.35, 0), 0.32, glow)
			_add_cylinder_col(solid, Vector3(0, 0.9, 0), 1.9, 1.8)
		"cairn":
			world._add_cylinder(root, Vector3(0, 0.18, 0), 2.7, 0.36, world._material(Color(0.26, 0.3, 0.3), SurfaceKit.KIND_ROCK))
			for k in 5:
				var a3 := TAU * float(k) / 5.0
				var stone_p: MeshInstance3D = world._add_box(root, Vector3(cos(a3) * 2.1, 1.35, sin(a3) * 2.1), Vector3(0.66, 2.5, 0.5), stone)
				stone_p.rotation.y = -a3
				stone_p.rotation.z = 0.05 * (float(k % 2) * 2.0 - 1.0)
				var cairn_rune: MeshInstance3D = world._add_box(root, Vector3(cos(a3) * 2.1, 2.66, sin(a3) * 2.1), Vector3(0.36, 0.2, 0.3), glow)
				cairn_rune.rotation.y = -a3
			world._add_box(root, Vector3(0, 1.15, 0), Vector3(0.9, 1.9, 0.7), world._material(accent, SurfaceKit.KIND_CRYSTAL, 0.9))
			_add_cylinder_col(solid, Vector3(0, 1.0, 0), 2.15, 2.0)
		"orrery":
			world._add_cylinder(root, Vector3(0, 0.3, 0), 2.0, 0.6, stone)
			world._add_cylinder(root, Vector3(0, 1.5, 0), 0.4, 2.2, metal)
			world._add_sphere(root, Vector3(0, 2.85, 0), 0.62, glow)
			var rings := [Vector3(2.2, 0.12, 2.2), Vector3(0.12, 0.12, 2.2), Vector3(1.6, 1.6, 0.12)]
			for ring_s in rings:
				var ring: MeshInstance3D = world._add_cylinder(root, Vector3(0, 2.85, 0), 0.5, 1.0, world._material(accent, SurfaceKit.KIND_METAL, 0.35, {"metallic": 0.5}))
				ring.scale = Vector3(ring_s.x * 1.9, 0.06, ring_s.z * 1.9)
				ring.rotation = Vector3(ring_s.x * 0.4, 0.0, ring_s.z * 0.4)
			world._add_sphere(root, Vector3(1.85, 3.3, 0.4), 0.28, world._material(Color(0.8, 0.92, 1.0), SurfaceKit.KIND_CRYSTAL, 0.7))
			world._add_sphere(root, Vector3(-1.3, 2.4, 1.45), 0.24, world._material(Color(1.0, 0.82, 0.5), SurfaceKit.KIND_CRYSTAL, 0.7))
			_add_cylinder_col(solid, Vector3(0, 1.0, 0), 2.0, 2.0)
		_:
			# crown_spire
			world._add_cylinder(root, Vector3(0, 0.3, 0), 2.3, 0.6, world._material(Color(0.12, 0.1, 0.18), SurfaceKit.KIND_MASONRY))
			world._add_cylinder(root, Vector3(0, 0.9, 0), 1.6, 0.7, world._material(Color(0.16, 0.12, 0.24), SurfaceKit.KIND_MASONRY))
			var spire: MeshInstance3D = world._add_box(root, Vector3(0, 2.6, 0), Vector3(0.72, 3.0, 0.72), world._material(accent, SurfaceKit.KIND_CRYSTAL, 1.0))
			spire.rotation.y = PI * 0.25
			for k in 4:
				var a4 := TAU * float(k) / 4.0 + PI * 0.25
				var prong: MeshInstance3D = world._add_box(root, Vector3(cos(a4) * 1.25, 2.1, sin(a4) * 1.25), Vector3(0.34, 2.0, 0.34), dark)
				prong.rotation.y = a4
				var spire_rune: MeshInstance3D = world._add_box(root, Vector3(cos(a4) * 1.25, 3.18, sin(a4) * 1.25), Vector3(0.4, 0.28, 0.4), glow)
				spire_rune.rotation.y = a4
			world._add_sphere(root, Vector3(0, 4.35, 0), 0.5, glow)
			_add_cylinder_col(solid, Vector3(0, 1.0, 0), 2.15, 2.0)

# --- royal seat ------------------------------------------------------------

static func _build_seat(world, hub: Node3D, bp: Dictionary, accent: Color) -> void:
	var pos := _place(world, "seat")
	var root := Node3D.new()
	root.name = "Seat_%s" % str(bp.get("seat_kind", "manor"))
	root.position = pos
	hub.add_child(root)
	var solid := StaticBody3D.new()
	root.add_child(solid)
	var wall_col: Color = bp.get("wall", Color(0.46, 0.43, 0.38))
	var roof_col: Color = bp.get("roof", Color(0.32, 0.22, 0.15))
	var body: Material = world._material(wall_col, SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.1, "bump": 0.45})
	var dark: Material = world._material(wall_col.darkened(0.34), SurfaceKit.KIND_MASONRY)
	var roof: Material = world._material(roof_col, SurfaceKit.KIND_ROCK)
	var wood: Material = world._material(Color(0.36, 0.25, 0.14), SurfaceKit.KIND_PLANKS)
	var glow: Material = world._material(accent, SurfaceKit.KIND_CRYSTAL, 1.4)
	var metal: Material = world._material(Color(0.3, 0.31, 0.34), SurfaceKit.KIND_METAL, 0.0, {"metallic": 0.5})
	# Foundation plinth shared by every seat.
	world._add_box(root, Vector3(0, 0.25, 0), Vector3(10.4, 0.5, 7.4), dark)
	_add_col(solid, Vector3(0, 0.25, 0), Vector3(10.4, 0.5, 7.4))
	# Front steps toward the plaza (+z).
	world._add_box(root, Vector3(0, 0.16, 4.1), Vector3(3.2, 0.32, 0.9), body)
	world._add_box(root, Vector3(0, 0.08, 4.8), Vector3(3.8, 0.16, 0.7), body)
	var kind := str(bp.get("seat_kind", "manor"))
	match kind:
		"manor":
			world._add_box(root, Vector3(0, 0.78, -0.4), Vector3(7.9, 0.7, 4.9), body)
			world._add_box(root, Vector3(0, 2.0, -0.4), Vector3(7.6, 1.6, 4.6), wood)
			_prism(world, root, Vector3(0, 5.15, -0.4), Vector3(8.8, 3.0, 5.7), roof)
			_prism(world, root, Vector3(0, 4.85, 1.9), Vector3(3.2, 2.0, 0.5), roof)
			world._add_box(root, Vector3(0, 1.85, 1.95), Vector3(1.7, 2.3, 0.24), dark)
			for side: float in [-1.0, 1.0]:
				world._add_box(root, Vector3(side * 2.4, 2.15, 1.92), Vector3(1.1, 1.2, 0.16), glow)
				world._add_cylinder(root, Vector3(side * 3.6, 1.9, 3.1), 0.16, 3.8, wood)
				world._add_sphere(root, Vector3(side * 3.6, 3.9, 3.1), 0.34, glow)
				world._add_box(root, Vector3(side * 4.3, 3.1, 2.1), Vector3(0.16, 3.8, 0.16), wood)
				world._add_box(root, Vector3(side * 4.3 + 0.42, 4.3, 2.1), Vector3(0.72, 1.3, 0.08), world._material(accent, SurfaceKit.KIND_CLOTH, 0.3))
			_add_col(solid, Vector3(0, 2.5, -0.4), Vector3(7.9, 4.6, 4.9))
		"windmill":
			world._add_cylinder(root, Vector3(0, 3.0, -0.6), 3.1, 5.4, body)
			world._add_cylinder(root, Vector3(0, 6.1, -0.6), 2.4, 1.5, wood)
			world._add_cylinder(root, Vector3(0, 7.9, -0.6), 2.5, 2.2, roof)
			for k in 4:
				var a := float(k) * PI * 0.5 + PI * 0.25
				var sail: MeshInstance3D = world._add_box(root, Vector3(cos(a) * 2.0, 6.6 + sin(a) * 2.0, 2.55), Vector3(1.25, 3.6, 0.14), world._material(accent, SurfaceKit.KIND_CLOTH, 0.25))
				sail.rotation.z = a - PI * 0.5
				var spar: MeshInstance3D = world._add_box(root, Vector3(cos(a) * 2.0, 6.6 + sin(a) * 2.0, 2.62), Vector3(0.16, 4.3, 0.18), wood)
				spar.rotation.z = a - PI * 0.5
			var axle: MeshInstance3D = world._add_cylinder(root, Vector3(0, 6.6, 2.72), 0.42, 0.34, glow)
			axle.rotation.x = PI * 0.5
			world._add_box(root, Vector3(0, 1.25, 2.46), Vector3(1.5, 2.2, 0.24), dark)
			for side: float in [-1.0, 1.0]:
				world._add_box(root, Vector3(side * 1.5, 2.4, 2.38), Vector3(0.75, 0.95, 0.16), glow)
				world._add_box(root, Vector3(side * 2.1, 1.0, 3.2), Vector3(0.55, 1.7, 0.55), world._material(Color(0.72, 0.58, 0.28), SurfaceKit.KIND_HAY))
			_add_cylinder_col(solid, Vector3(0, 3.0, -0.6), 3.1, 5.8)
		"palace":
			world._add_box(root, Vector3(0, 2.05, -0.7), Vector3(8.2, 3.2, 5.0), body)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					world._add_cylinder(root, Vector3(sx * 4.0, 3.0, -0.7 + sz * 2.1), 0.78, 5.6, body)
					var dome: MeshInstance3D = world._add_sphere(root, Vector3(sx * 4.0, 5.8, -0.7 + sz * 2.1), 0.86, world._material(accent, SurfaceKit.KIND_CRYSTAL, 0.4))
					dome.scale = Vector3(1.0, 1.2, 1.0)
					world._add_cylinder(root, Vector3(sx * 4.0, 6.8, -0.7 + sz * 2.1), 0.08, 0.9, glow)
			var big_dome: MeshInstance3D = world._add_sphere(root, Vector3(0, 3.65, -0.7), 2.7, world._material((bp.get("trim", accent) as Color).darkened(0.05), SurfaceKit.KIND_CRYSTAL, 0.35))
			big_dome.scale = Vector3(1.0, 0.85, 1.0)
			world._add_cylinder(root, Vector3(0, 6.55, -0.7), 0.1, 1.1, glow)
			world._add_sphere(root, Vector3(0, 7.2, -0.7), 0.3, glow)
			world._add_box(root, Vector3(0, 1.6, 1.85), Vector3(2.2, 2.5, 0.28), dark)
			world._add_box(root, Vector3(0, 2.95, 2.02), Vector3(2.8, 0.35, 0.2), glow)
			for side: float in [-1.0, 1.0]:
				world._add_box(root, Vector3(side * 2.5, 2.2, 1.82), Vector3(1.1, 1.5, 0.16), glow)
				world._add_cylinder(root, Vector3(side * 3.2, 2.6, 3.1), 0.22, 4.6, body)
				world._add_box(root, Vector3(side * 3.2, 5.1, 3.1), Vector3(0.7, 0.36, 0.7), world._material(accent, SurfaceKit.KIND_METAL, 0.6))
			_add_col(solid, Vector3(0, 2.6, -0.7), Vector3(8.2, 4.6, 5.0))
		"root_hall":
			world._add_cylinder(root, Vector3(0, 2.6, -0.8), 2.5, 4.6, world._material(Color(0.34, 0.25, 0.16), SurfaceKit.KIND_PLANKS))
			world._add_cylinder(root, Vector3(0, 1.0, -0.8), 2.9, 1.2, body)
			world._add_box(root, Vector3(0, 1.45, 1.42), Vector3(1.6, 2.5, 0.5), dark)
			world._add_box(root, Vector3(0, 2.95, 1.52), Vector3(2.1, 0.32, 0.24), glow)
			for k in 5:
				var a := TAU * float(k) / 5.0 + 0.3
				var root_rib: MeshInstance3D = world._add_box(root, Vector3(cos(a) * 3.2, 0.34, sin(a) * 2.7 - 0.6), Vector3(0.66, 0.68, 2.8), world._material(Color(0.32, 0.24, 0.15), SurfaceKit.KIND_PLANKS))
				root_rib.rotation.y = -a + PI * 0.5
			var leaf_mat: Material = world._material(Color(0.22, 0.46, 0.26), SurfaceKit.KIND_FOLIAGE)
			for entry in [Vector3(0, 5.8, -0.8), Vector3(2.2, 5.2, -0.4), Vector3(-2.2, 5.25, -1.0), Vector3(0.4, 5.3, 1.4), Vector3(-0.4, 5.4, -2.9), Vector3(1.2, 6.4, -1.8), Vector3(-1.3, 6.3, -0.2)]:
				world._add_sphere(root, entry, 1.85, leaf_mat)
			for k in 4:
				var a2 := TAU * float(k) / 4.0 + 0.4
				world._add_sphere(root, Vector3(cos(a2) * 2.6, 3.4 + 0.35 * float(k % 2), sin(a2) * 2.2 - 0.6), 0.34, glow)
			world._add_cylinder(root, Vector3(0, 3.55, -0.8), 3.5, 0.18, wood)
			_add_cylinder_col(solid, Vector3(0, 2.6, -0.8), 2.7, 5.2)
		"citadel":
			world._add_box(root, Vector3(0, 2.5, -0.6), Vector3(8.2, 4.2, 5.2), body)
			for k in 5:
				var bx := -3.4 + float(k) * 1.7
				world._add_box(root, Vector3(bx, 4.9, 1.96), Vector3(0.8, 0.75, 0.42), dark)
				world._add_box(root, Vector3(bx, 4.9, -3.16), Vector3(0.8, 0.75, 0.42), dark)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var tx: float = sx * 4.2
					var tz: float = -0.6 + sz * 2.4
					world._add_box(root, Vector3(tx, 3.4, tz), Vector3(1.5, 6.2, 1.5), dark)
					world._add_box(root, Vector3(tx, 6.6, tz), Vector3(0.85, 0.65, 0.85), glow)
					world._add_box(root, Vector3(tx, 5.2, tz + 0.78), Vector3(0.32, 1.5, 0.1), glow)
			world._add_box(root, Vector3(0, 1.6, 2.06), Vector3(2.1, 2.7, 0.28), dark)
			world._add_box(root, Vector3(0, 1.7, 2.22), Vector3(1.3, 2.2, 0.14), world._material(Color(0.3, 0.32, 0.34), SurfaceKit.KIND_METAL))
			world._add_box(root, Vector3(0, 3.55, 2.06), Vector3(2.9, 0.34, 0.36), glow)
			world._add_cylinder(root, Vector3(0, 6.2, -0.6), 0.12, 2.4, metal)
			world._add_box(root, Vector3(0.62, 7.0, -0.6), Vector3(1.1, 0.8, 0.08), world._material(accent, SurfaceKit.KIND_CLOTH, 0.3))
			_add_col(solid, Vector3(0, 2.6, -0.6), Vector3(8.2, 5.4, 5.2))
		"keep":
			world._add_box(root, Vector3(0, 2.4, -0.7), Vector3(7.6, 3.8, 5.0), body)
			for k in 5:
				var bx := -3.2 + float(k) * 1.6
				world._add_box(root, Vector3(bx, 4.55, 1.7), Vector3(0.72, 0.72, 0.42), dark)
				world._add_box(root, Vector3(bx, 4.55, -3.1), Vector3(0.72, 0.72, 0.42), dark)
			for side: float in [-1.0, 1.0]:
				world._add_cylinder(root, Vector3(side * 3.2, 3.3, 1.8), 1.15, 6.1, body)
				world._add_cylinder(root, Vector3(side * 3.2, 6.45, 1.8), 1.3, 0.34, dark)
				var shard: MeshInstance3D = world._add_box(root, Vector3(side * 3.2, 7.2, 1.8), Vector3(0.85, 1.5, 0.85), glow)
				shard.rotation.y = PI * 0.25
				world._add_box(root, Vector3(side * 2.2, 2.2, 2.08), Vector3(0.95, 1.35, 0.16), glow)
			world._add_box(root, Vector3(0, 1.55, 2.14), Vector3(1.7, 2.5, 0.26), dark)
			world._add_box(root, Vector3(0, 3.1, 2.16), Vector3(0.42, 0.5, 0.3), glow)
			_prism(world, root, Vector3(0, 5.1, -0.7), Vector3(6.6, 1.7, 5.4), world._material((bp.get("trim", accent) as Color).darkened(0.12), SurfaceKit.KIND_CRYSTAL, 0.25))
			_add_col(solid, Vector3(0, 2.7, -0.7), Vector3(7.6, 5.2, 5.0))
		"foundry":
			world._add_box(root, Vector3(0, 2.25, -0.7), Vector3(8.0, 3.9, 5.0), body)
			_prism(world, root, Vector3(0, 4.9, -0.7), Vector3(8.6, 1.5, 5.6), dark)
			for k in 3:
				var cx := -2.2 + float(k) * 2.2
				world._add_cylinder(root, Vector3(cx, 6.3, -1.7), 0.52, 3.0, world._material(Color(0.18, 0.15, 0.14), SurfaceKit.KIND_MASONRY))
				world._add_cylinder(root, Vector3(cx, 7.86, -1.7), 0.44, 0.24, glow)
			world._add_box(root, Vector3(0, 1.65, 1.9), Vector3(2.6, 2.5, 0.3), dark)
			world._add_box(root, Vector3(0, 1.4, 2.08), Vector3(1.9, 1.6, 0.18), glow)
			for side: float in [-1.0, 1.0]:
				world._add_box(root, Vector3(side * 2.9, 2.0, 1.92), Vector3(0.7, 1.0, 0.16), glow)
				world._add_box(root, Vector3(side * 4.2, 2.2, -1.2), Vector3(0.6, 3.6, 0.6), world._material(Color(0.2, 0.17, 0.16), SurfaceKit.KIND_MASONRY))
				world._add_box(root, Vector3(side * 4.2, 4.1, -1.2), Vector3(0.8, 0.24, 0.8), glow)
			world._add_box(root, Vector3(0, 0.85, 3.1), Vector3(1.1, 0.6, 0.7), metal)
			world._add_box(root, Vector3(0, 1.25, 3.1), Vector3(1.5, 0.24, 0.5), metal)
			_add_col(solid, Vector3(0, 2.4, -0.7), Vector3(8.0, 4.8, 5.0))
		"mausoleum":
			world._add_box(root, Vector3(0, 2.1, -0.9), Vector3(7.4, 3.3, 4.6), world._material(Color(0.56, 0.58, 0.58), SurfaceKit.KIND_MASONRY))
			for k in 6:
				var cx := -3.1 + float(k) * 1.24
				world._add_cylinder(root, Vector3(cx, 2.05, 2.0), 0.28, 3.4, body)
				world._add_box(root, Vector3(cx, 3.85, 2.0), Vector3(0.66, 0.22, 0.66), body)
			_prism(world, root, Vector3(0, 4.25, 2.0), Vector3(8.0, 1.5, 0.9), dark)
			_prism(world, root, Vector3(0, 4.55, -0.9), Vector3(8.0, 2.1, 5.4), roof)
			world._add_box(root, Vector3(0, 1.5, 2.36), Vector3(1.8, 2.5, 0.2), world._material(Color(0.12, 0.12, 0.16), SurfaceKit.KIND_ROCK))
			world._add_sphere(root, Vector3(0, 3.3, 2.5), 0.32, glow)
			for side: float in [-1.0, 1.0]:
				world._add_box(root, Vector3(side * 4.3, 2.6, 3.1), Vector3(0.62, 4.4, 0.62), dark)
				world._add_box(root, Vector3(side * 4.3, 4.95, 3.1), Vector3(0.36, 0.36, 0.36), glow)
			_add_col(solid, Vector3(0, 2.3, -0.5), Vector3(7.6, 4.6, 5.4))
		"observatory":
			world._add_cylinder(root, Vector3(0, 2.1, -0.7), 3.4, 3.6, body)
			world._add_cylinder(root, Vector3(0, 3.95, -0.7), 4.05, 0.28, dark)
			var dome: MeshInstance3D = world._add_sphere(root, Vector3(0, 4.05, -0.7), 3.55, world._material((bp.get("trim", accent) as Color).darkened(0.1), SurfaceKit.KIND_METAL, 0.25, {"metallic": 0.4}))
			dome.scale = Vector3(1.0, 0.9, 1.0)
			var scope: MeshInstance3D = world._add_cylinder(root, Vector3(1.4, 6.2, 0.9), 0.36, 3.8, metal)
			scope.rotation = Vector3(0.95, 0.0, -0.5)
			world._add_sphere(root, Vector3(2.7, 7.5, 2.4), 0.3, glow)
			world._add_box(root, Vector3(0, 1.5, 2.72), Vector3(1.8, 2.5, 0.3), dark)
			world._add_box(root, Vector3(0, 2.95, 2.74), Vector3(2.3, 0.34, 0.3), glow)
			for k in 4:
				var a := TAU * float(k) / 4.0 + PI * 0.25
				world._add_cylinder(root, Vector3(cos(a) * 3.4, 2.2, -0.7 + sin(a) * 3.4), 0.32, 4.0, body)
				world._add_sphere(root, Vector3(cos(a) * 3.4, 4.4, -0.7 + sin(a) * 3.4), 0.24, glow)
			_add_cylinder_col(solid, Vector3(0, 2.2, -0.7), 3.5, 4.6)
		_:
			# throne: blackglass ziggurat with the hollow crown
			world._add_box(root, Vector3(0, 0.85, -0.4), Vector3(9.0, 1.2, 6.2), dark)
			world._add_box(root, Vector3(0, 2.05, -0.4), Vector3(7.2, 1.2, 4.9), body)
			world._add_box(root, Vector3(0, 3.3, -0.4), Vector3(5.4, 1.4, 3.7), dark)
			var spire: MeshInstance3D = world._add_box(root, Vector3(0, 5.6, -0.6), Vector3(1.5, 3.6, 1.5), world._material(accent, SurfaceKit.KIND_CRYSTAL, 1.1))
			spire.rotation.y = PI * 0.25
			for k in 4:
				var a := TAU * float(k) / 4.0 + PI * 0.25
				var prong: MeshInstance3D = world._add_box(root, Vector3(cos(a) * 1.25, 7.7, -0.6 + sin(a) * 1.25), Vector3(0.42, 1.5, 0.42), world._material(accent, SurfaceKit.KIND_CRYSTAL, 1.3))
				prong.rotation.z = -cos(a) * 0.32
				prong.rotation.x = sin(a) * 0.32
			world._add_sphere(root, Vector3(0, 8.6, -0.6), 0.45, glow)
			for sx: float in [-1.0, 1.0]:
				world._add_box(root, Vector3(sx * 4.5, 2.8, 2.4), Vector3(0.72, 4.4, 0.72), dark)
				world._add_box(root, Vector3(sx * 4.5, 5.15, 2.4), Vector3(0.44, 0.5, 0.44), glow)
				world._add_box(root, Vector3(sx * 1.8, 1.6, 2.72), Vector3(1.0, 2.2, 0.2), glow)
			world._add_box(root, Vector3(0, 1.55, 2.72), Vector3(1.6, 2.4, 0.24), world._material(Color(0.08, 0.06, 0.12), SurfaceKit.KIND_ROCK))
			_add_col(solid, Vector3(0, 1.3, -0.4), Vector3(9.0, 2.4, 6.2))
			_add_col(solid, Vector3(0, 3.0, -0.4), Vector3(6.8, 2.4, 4.4))
	var seat_light := OmniLight3D.new()
	seat_light.position = pos + Vector3(0.0, 5.0, 3.4)
	seat_light.light_color = accent
	seat_light.light_energy = 1.15
	seat_light.omni_range = 14.0
	hub.add_child(seat_light)
	var plaque := Label3D.new()
	plaque.text = str(bp.get("seat_name", "Seat")).to_upper()
	plaque.font_size = 44
	plaque.pixel_size = 0.0085
	plaque.position = pos + Vector3(0.0, 9.6 if kind in ["windmill", "throne", "root_hall"] else 7.8, 3.6)
	plaque.modulate = accent.lightened(0.35)
	plaque.outline_size = 10
	plaque.outline_modulate = Color(0.02, 0.018, 0.02, 0.95)
	plaque.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hub.add_child(plaque)

# --- services --------------------------------------------------------------

static func _build_forge(world, hub: Node3D, bp: Dictionary, accent: Color) -> void:
	var pos := _place(world, "forge")
	var root := Node3D.new()
	root.name = "KingdomForge"
	root.position = pos
	root.rotation.y = _facing_center(pos)
	hub.add_child(root)
	var solid := StaticBody3D.new()
	root.add_child(solid)
	var wall_col: Color = (bp.get("wall", Color(0.46, 0.43, 0.38)) as Color).darkened(0.12)
	var stone: Material = world._material(wall_col, SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.1, "bump": 0.45})
	var dark: Material = world._material(wall_col.darkened(0.4), SurfaceKit.KIND_MASONRY)
	var wood: Material = world._material(Color(0.34, 0.23, 0.13), SurfaceKit.KIND_PLANKS)
	var metal: Material = world._material(Color(0.28, 0.28, 0.31), SurfaceKit.KIND_METAL, 0.0, {"metallic": 0.55})
	var ember: Material = world._material(Color(1.0, 0.5, 0.18), SurfaceKit.KIND_CRYSTAL, 1.7)
	world._add_box(root, Vector3(0, 1.65, 0), Vector3(4.2, 3.0, 3.0), stone)
	_prism(world, root, Vector3(0, 3.85, 0), Vector3(4.7, 1.5, 3.6), dark)
	world._add_cylinder(root, Vector3(1.25, 4.5, -0.45), 0.42, 1.9, dark)
	world._add_cylinder(root, Vector3(1.25, 5.5, -0.45), 0.36, 0.24, ember)
	world._add_box(root, Vector3(0, 1.35, 1.54), Vector3(1.7, 1.5, 0.16), dark)
	world._add_box(root, Vector3(0, 1.2, 1.64), Vector3(1.1, 0.9, 0.12), ember)
	world._add_box(root, Vector3(-1.6, 2.3, 1.54), Vector3(0.34, 0.5, 0.1), _glow(world, accent))
	world._add_box(root, Vector3(1.6, 2.3, 1.54), Vector3(0.34, 0.5, 0.1), _glow(world, accent))
	# Outside anvil and tool rack.
	world._add_box(root, Vector3(-1.75, 0.42, 2.45), Vector3(0.8, 0.84, 0.6), dark)
	world._add_box(root, Vector3(-1.75, 0.98, 2.45), Vector3(1.15, 0.3, 0.5), metal)
	world._add_box(root, Vector3(1.5, 1.0, 2.05), Vector3(0.14, 2.0, 0.14), wood)
	world._add_box(root, Vector3(1.5, 1.72, 2.12), Vector3(1.1, 0.55, 0.1), metal)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.0, 2.4)
	light.light_color = Color(1.0, 0.55, 0.22)
	light.light_energy = 1.5
	light.omni_range = 9.0
	root.add_child(light)
	_add_col(solid, Vector3(0, 1.65, 0), Vector3(4.2, 3.0, 3.0))

static func _build_inn(world, hub: Node3D, bp: Dictionary, accent: Color) -> void:
	var pos := _place(world, "inn")
	var root := Node3D.new()
	root.name = "KingdomInn"
	root.position = pos
	root.rotation.y = _facing_center(pos)
	hub.add_child(root)
	var solid := StaticBody3D.new()
	root.add_child(solid)
	var wall_col: Color = bp.get("house", Color(0.62, 0.5, 0.36))
	var stone: Material = world._material(wall_col.darkened(0.18), SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.0, "bump": 0.35})
	var wood: Material = world._material(Color(0.36, 0.25, 0.14), SurfaceKit.KIND_PLANKS)
	var dark: Material = world._material(Color(0.15, 0.11, 0.08), SurfaceKit.KIND_PLANKS)
	var roof: Material = world._material((bp.get("roof", Color(0.32, 0.22, 0.15)) as Color).darkened(0.1), SurfaceKit.KIND_ROCK)
	var warm: Material = _glow(world, Color(1.0, 0.72, 0.36))
	world._add_box(root, Vector3(0, 1.0, 0), Vector3(4.4, 1.7, 3.1), stone)
	world._add_box(root, Vector3(0, 2.35, 0), Vector3(4.4, 1.0, 3.1), wood)
	_prism(world, root, Vector3(0, 4.15, 0), Vector3(5.1, 2.0, 3.8), roof)
	world._add_box(root, Vector3(0, 1.15, 1.62), Vector3(1.15, 2.1, 0.16), dark)
	world._add_box(root, Vector3(0, 2.82, 1.7), Vector3(2.3, 0.34, 0.16), _glow(world, accent))
	for side: float in [-1.0, 1.0]:
		world._add_box(root, Vector3(side * 1.45, 1.75, 1.58), Vector3(0.72, 0.82, 0.12), warm)
		world._add_box(root, Vector3(side * 1.45, 2.9, 1.58), Vector3(0.72, 0.55, 0.12), warm)
		world._add_cylinder(root, Vector3(side * 1.9, 1.65, 2.2), 0.12, 2.3, wood)
		world._add_sphere(root, Vector3(side * 1.9, 2.86, 2.2), 0.24, warm)
		world._add_box(root, Vector3(side * 2.55, 1.7, 0.0), Vector3(0.7, 1.2, 2.0), dark)
	# Signboard.
	world._add_box(root, Vector3(2.3, 3.2, 2.25), Vector3(0.14, 2.0, 0.14), wood)
	world._add_box(root, Vector3(2.3, 3.55, 2.25), Vector3(0.9, 0.56, 0.12), wood)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.4, 2.7)
	light.light_color = Color(1.0, 0.72, 0.36)
	light.light_energy = 1.35
	light.omni_range = 9.0
	root.add_child(light)
	_add_col(solid, Vector3(0, 1.6, 0), Vector3(4.4, 3.0, 3.1))

static func _build_market_stall(world, hub: Node3D, bp: Dictionary, accent: Color) -> void:
	var pos := _place(world, "market_stall")
	var root := Node3D.new()
	root.name = "KingdomMarketStall"
	root.position = pos
	root.rotation.y = _facing_center(pos) + 0.25
	hub.add_child(root)
	var solid := StaticBody3D.new()
	root.add_child(solid)
	var wood: Material = world._material(Color(0.38, 0.27, 0.15), SurfaceKit.KIND_PLANKS)
	var dark: Material = world._material(Color(0.24, 0.17, 0.1), SurfaceKit.KIND_PLANKS)
	var cloth: Material = world._material(accent.darkened(0.15), SurfaceKit.KIND_CLOTH, 0.15)
	var cream: Material = world._material(Color(0.88, 0.82, 0.68), SurfaceKit.KIND_CLOTH)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			world._add_box(root, Vector3(sx * 1.45, 1.25, sz * 0.95), Vector3(0.13, 2.5, 0.13), wood)
	# Striped awning.
	var awning: MeshInstance3D = world._add_box(root, Vector3(0, 2.55, 0), Vector3(3.3, 0.14, 2.3), cloth)
	awning.rotation.x = 0.08
	var stripe_a: MeshInstance3D = world._add_box(root, Vector3(-0.8, 2.6, 0), Vector3(0.55, 0.15, 2.32), cream)
	stripe_a.rotation.x = 0.08
	var stripe_b: MeshInstance3D = world._add_box(root, Vector3(0.6, 2.6, 0), Vector3(0.55, 0.15, 2.32), cream)
	stripe_b.rotation.x = 0.08
	_prism(world, root, Vector3(0, 2.95, 0), Vector3(3.5, 0.7, 2.4), cloth)
	# Counter and wares.
	world._add_box(root, Vector3(0, 0.48, 0.25), Vector3(2.7, 0.86, 1.15), wood)
	world._add_box(root, Vector3(0, 0.94, 0.25), Vector3(2.9, 0.12, 1.3), dark)
	var goods := [Color(0.78, 0.24, 0.18), Color(0.86, 0.68, 0.28), Color(0.36, 0.62, 0.32), Color(0.6, 0.44, 0.78), Color(0.9, 0.5, 0.24)]
	for k in 5:
		var gx := -1.05 + float(k) * 0.52
		if k % 2 == 0:
			world._add_sphere(root, Vector3(gx, 1.13, 0.25), 0.17, world._material(goods[k], SurfaceKit.KIND_PLAIN))
		else:
			world._add_box(root, Vector3(gx, 1.14, 0.25), Vector3(0.3, 0.3, 0.3), world._material(goods[k], SurfaceKit.KIND_HAY))
	# Crates and jars flanking the stall.
	world._add_box(root, Vector3(-1.85, 0.35, 0.3), Vector3(0.65, 0.7, 0.65), wood)
	world._add_box(root, Vector3(-1.85, 0.92, 0.3), Vector3(0.5, 0.44, 0.5), dark)
	world._add_sphere(root, Vector3(1.8, 0.34, 0.35), 0.36, world._material(Color(0.48, 0.36, 0.26), SurfaceKit.KIND_MASONRY))
	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0.0, 2.15, 0.9)
	lantern.light_color = Color(1.0, 0.78, 0.46)
	lantern.light_energy = 1.05
	lantern.omni_range = 7.0
	root.add_child(lantern)
	_add_col(solid, Vector3(0, 0.55, 0.25), Vector3(2.7, 1.1, 1.15))

static func _build_healer_tent(world, hub: Node3D, bp: Dictionary, accent: Color) -> void:
	var pos := _place(world, "healer_tent")
	var root := Node3D.new()
	root.name = "KingdomHealerTent"
	root.position = pos
	root.rotation.y = _facing_center(pos) - 0.2
	hub.add_child(root)
	var solid := StaticBody3D.new()
	root.add_child(solid)
	var wood: Material = world._material(Color(0.38, 0.27, 0.15), SurfaceKit.KIND_PLANKS)
	var cloth: Material = world._material(Color(0.84, 0.8, 0.68), SurfaceKit.KIND_CLOTH)
	var stripe: Material = _glow(world, accent)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			world._add_box(root, Vector3(sx * 1.35, 1.05, sz * 1.05), Vector3(0.12, 2.1, 0.12), wood)
	world._add_box(root, Vector3(0, 2.15, 0), Vector3(3.0, 0.12, 2.4), cloth)
	_prism(world, root, Vector3(0, 2.95, 0), Vector3(3.5, 1.35, 2.7), cloth)
	world._add_box(root, Vector3(0, 3.0, 1.37), Vector3(0.5, 0.5, 0.12), stripe)
	world._add_box(root, Vector3(0, 3.0, 1.4), Vector3(0.16, 0.5, 0.12), stripe)
	world._add_sphere(root, Vector3(0, 3.85, 0), 0.26, stripe)
	# Cot with linens and a herb table.
	world._add_box(root, Vector3(-0.55, 0.42, -0.35), Vector3(1.15, 0.42, 2.0), wood)
	world._add_box(root, Vector3(-0.55, 0.7, -0.35), Vector3(1.05, 0.2, 1.9), cloth)
	world._add_box(root, Vector3(-0.55, 0.84, -1.0), Vector3(0.8, 0.16, 0.5), world._material(Color(0.92, 0.9, 0.84), SurfaceKit.KIND_CLOTH))
	world._add_box(root, Vector3(0.9, 0.45, 0.45), Vector3(0.8, 0.9, 0.9), wood)
	for k in 3:
		var jar: MeshInstance3D = world._add_sphere(root, Vector3(0.66 + float(k) * 0.24, 1.05, 0.45), 0.13, world._material([Color(0.4, 0.7, 0.5), Color(0.82, 0.72, 0.36), Color(0.66, 0.46, 0.74)][k], SurfaceKit.KIND_CRYSTAL, 0.4))
		jar.scale = Vector3(1.0, 1.3, 1.0)
	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0.0, 2.3, 1.3)
	lantern.light_color = Color(0.72, 0.95, 0.72)
	lantern.light_energy = 1.0
	lantern.omni_range = 7.0
	root.add_child(lantern)
	_add_col(solid, Vector3(0.0, 0.5, 0.4), Vector3(1.5, 1.0, 1.6))

static func _build_district_signs(world, hub: Node3D, bp: Dictionary, accent: Color, stats: Dictionary) -> void:
	var districts: Array = bp.get("districts", [])
	var wood: Material = world._material(Color(0.3, 0.21, 0.12), SurfaceKit.KIND_PLANKS)
	var board: Material = world._material((bp.get("trim", accent) as Color).darkened(0.45), SurfaceKit.KIND_PLANKS)
	for i in mini(4, districts.size()):
		var a := deg_to_rad(float(DISTRICT_ANGLES[i]))
		var r := 20.6
		var x := cos(a) * r
		var z := sin(a) * r
		var gy := float(world._ground_y(x, z))
		world._add_cylinder(hub, Vector3(x, gy + 1.4, z), 0.11, 2.8, wood)
		var sign_board: MeshInstance3D = world._add_box(hub, Vector3(x, gy + 2.55, z), Vector3(1.8, 0.68, 0.1), board)
		sign_board.rotation.y = -a + PI * 0.5
		var label := Label3D.new()
		label.text = str(districts[i]).to_upper()
		label.font_size = 32
		label.pixel_size = 0.008
		label.position = Vector3(x * 0.955, gy + 2.56, z * 0.955)
		label.modulate = accent.lightened(0.38)
		label.outline_size = 8
		label.outline_modulate = Color(0.03, 0.025, 0.03, 0.95)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hub.add_child(label)
		world._add_sphere(hub, Vector3(x, gy + 3.02, z), 0.18, _glow(world, accent))
		stats["district_signs"] = int(stats.get("district_signs", 0)) + 1

static func _build_houses(world, hub: Node3D, bp: Dictionary, accent: Color) -> int:
	var count := 0
	var anchors := anchor_list()
	var primary: Array = []
	for k in 12:
		primary.append({"angle": 15.0 + 30.0 * float(k), "radius": 15.9})
	var outer_angles := [30.0, 60.0, 120.0, 150.0, 210.0, 240.0, 300.0, 330.0]
	for deg in outer_angles:
		primary.append({"angle": float(deg), "radius": 21.2})
	var house_colors := [bp.get("house", Color(0.62, 0.5, 0.36)), (bp.get("wall", Color(0.46, 0.43, 0.38)) as Color).lightened(0.08), (bp.get("house", Color(0.62, 0.5, 0.36)) as Color).darkened(0.12)]
	for entry in primary:
		var a := deg_to_rad(float(entry["angle"]))
		var r := float(entry["radius"])
		var x := cos(a) * r
		var z := sin(a) * r
		var p2 := Vector2(x, z)
		var blocked := false
		for a2 in anchors:
			var d: Vector2 = a2
			if p2.distance_to(d) < 4.2:
				blocked = true
				break
		if blocked:
			continue
		# Keep clear of the forge, inn, seat and centerpiece footprints too.
		if p2.distance_to(Vector2(ANCHORS["forge"].x, ANCHORS["forge"].y)) < 4.6:
			continue
		if p2.distance_to(Vector2(ANCHORS["inn"].x, ANCHORS["inn"].y)) < 4.6:
			continue
		if p2.distance_to(Vector2(ANCHORS["seat"].x, ANCHORS["seat"].y)) < 6.4:
			continue
		if p2.distance_to(Vector2(ANCHORS["market_stall"].x, ANCHORS["market_stall"].y)) < 3.6:
			continue
		if p2.distance_to(Vector2(ANCHORS["healer_tent"].x, ANCHORS["healer_tent"].y)) < 3.6:
			continue
		var gy := float(world._ground_y(x, z))
		var root := Node3D.new()
		root.position = Vector3(x, gy, z)
		root.rotation.y = PI * 0.5 - a
		root.name = "House_%d" % count
		hub.add_child(root)
		var wall_col: Color = house_colors[count % house_colors.size()]
		_house(world, root, wall_col, bp.get("roof", Color(0.32, 0.22, 0.15)), accent, count)
		count += 1
	return count

static func _house(world, root: Node3D, wall_col: Color, roof_col: Color, accent: Color, index: int) -> void:
	var solid := StaticBody3D.new()
	root.add_child(solid)
	var wall: Material = world._material(wall_col, SurfaceKit.KIND_PLANKS if index % 3 != 2 else SurfaceKit.KIND_MASONRY, 0.0, {"detail": 1.0, "bump": 0.35})
	var roof: Material = world._material(roof_col.lightened(0.06 * float(index % 3)), SurfaceKit.KIND_ROCK)
	var dark: Material = world._material(Color(0.15, 0.11, 0.08), SurfaceKit.KIND_PLANKS)
	var trim: Material = world._material(wall_col.darkened(0.3), SurfaceKit.KIND_PLANKS)
	var warm: Material = _glow(world, Color(1.0, 0.76, 0.42))
	var wide := 4.8 + 0.35 * float(index % 2)
	var deep := 3.6
	world._add_box(root, Vector3(0, 1.45, 0), Vector3(wide, 2.9, deep), wall)
	world._add_box(root, Vector3(0, 0.35, 0), Vector3(wide + 0.24, 0.7, deep + 0.24), trim)
	_prism(world, root, Vector3(0, 3.75, 0), Vector3(wide + 0.75, 2.05, deep + 0.7), roof)
	world._add_box(root, Vector3(0, 0.95, deep * 0.5 + 0.08), Vector3(0.95, 1.9, 0.18), dark)
	world._add_box(root, Vector3(0, 2.25, deep * 0.5 + 0.09), Vector3(1.4, 0.2, 0.14), trim)
	for side: float in [-1.0, 1.0]:
		world._add_box(root, Vector3(side * (wide * 0.5 - 0.95), 1.55, deep * 0.5 + 0.06), Vector3(0.72, 0.78, 0.12), warm)
		world._add_sphere(root, Vector3(side * (wide * 0.5 - 0.95), 1.55, deep * 0.5 + 0.16), 0.2, _glow(world, accent))
	if index % 4 == 0:
		world._add_box(root, Vector3(wide * 0.22, 4.05, -deep * 0.12), Vector3(0.62, 1.7, 0.62), trim)
		world._add_box(root, Vector3(wide * 0.22, 4.95, -deep * 0.12), Vector3(0.74, 0.22, 0.74), roof)
	if index % 5 == 1:
		world._add_box(root, Vector3(0.0, 2.2, deep * 0.5 + 0.22), Vector3(1.75, 0.14, 0.42), trim)
		world._add_box(root, Vector3(-0.7, 2.7, deep * 0.5 + 0.22), Vector3(0.12, 0.7, 0.12), trim)
		world._add_box(root, Vector3(0.7, 2.7, deep * 0.5 + 0.22), Vector3(0.12, 0.7, 0.12), trim)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 2.0, deep * 0.5 + 0.8)
	lamp.light_color = Color(1.0, 0.78, 0.48)
	lamp.light_energy = 0.5
	lamp.omni_range = 5.0
	root.add_child(lamp)
	_add_col(solid, Vector3(0, 1.45, 0), Vector3(wide, 2.9, deep))

# --- small geometry helpers ------------------------------------------------

static func _glow(world, color: Color) -> Material:
	return world._material(color, SurfaceKit.KIND_CRYSTAL, 1.2)

static func _prism(world, parent: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = size
	prism.left_to_right = 0.5
	node.mesh = prism
	node.material_override = material
	node.position = position
	parent.add_child(node)
	return node

static func _add_col(solid: StaticBody3D, position: Vector3, size: Vector3, rot_y := 0.0) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = position
	shape.rotation.y = rot_y
	solid.add_child(shape)

static func _add_cylinder_col(solid: StaticBody3D, position: Vector3, radius: float, height: float) -> void:
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	shape.position = position
	solid.add_child(shape)
