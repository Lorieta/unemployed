extends Node3D

## Builds Hearthmere and the Thorned Field out of simple primitives. The town
## sits in the +Z half of the map with the gate at z = -30, and the field runs
## away toward -Z. Everything here is generated at load so the scene file stays
## readable and the town can be re-dressed by changing a few numbers.

const TREE := preload("res://scenes/demo/low_poly_tree.tscn")
const ENTRANCE_SCRIPT := preload("res://scenes/world/dungeon_entrance.gd")
const FIREFLIES := preload("res://scenes/world/fireflies.gd")
const SMOKE_RISER := preload("res://scenes/world/smoke_riser.gd")
const BUTTERFLIES := preload("res://scenes/world/butterflies.gd")
const SWAY_PATCH := preload("res://scenes/world/sway_patch.gd")
const FALLING_LEAVES := preload("res://scenes/world/falling_leaves.gd")
const RELIC_CACHE := preload("res://scenes/world/relic_cache.gd")

const TOWN_CENTER := Vector3(0.0, 0.0, 4.0)
const GATE_Z := -30.0
const SHRINE_POSITION := Vector3(-6.0, 0.0, -74.0)
## A briar-sealed cave mouth in the western rocks, set back from the shrine and
## turned to face the path between the wayshrine and the field road.
## The cave sits well north of the briar hedge (z = -86) so its shouldered hill
## and apron stand clear of the wall line instead of cutting through it.
const DUNGEON_ENTRANCE_POSITION := Vector3(-20.0, 0.0, -76.0)
const DUNGEON_ENTRANCE_YAW := 0.72

## The third land: past the barrows' cold edge, under a dead red sky.
const HOLLOW_CROWN_THRESHOLD := -157.0
const HOLLOW_CROWN_FAR_EDGE := -215.0

var _materials := {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20261026
	_build_ground_details()
	_build_plaza()
	_build_buildings()
	_build_market()
	_build_smithy()
	_build_gate()
	_build_town_dressing()
	_build_town_expansion()
	_build_field()
	_build_environment_details()
	_build_life_details()
	_build_barrows()
	_build_hollow_crown()
	_build_zone_partitions()
	_build_zone_details()
	_build_whisperwood()
	_build_cinder_barrow()
	_build_horizon()
	_build_dungeon_entrance()
	_build_boundaries()

# ---------------------------------------------------------------------------
# Ground and roads
# ---------------------------------------------------------------------------

func _build_ground_details() -> void:
	var root := _group("Roads")
	var dirt := _mat(Color(0.34, 0.3, 0.22), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var dirt_light := _mat(Color(0.4, 0.35, 0.25), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var cobble := _mat(Color(0.38, 0.38, 0.35), 0.98, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var cobble_dark := _mat(Color(0.32, 0.32, 0.3), 1.0, 0.0, 0.0, SurfaceKit.KIND_MASONRY)

	# The road from the spawn point through the plaza and on to the gate.
	_mesh(root, "box", Vector3(0.0, 0.02, 5.0), Vector3(5.0, 0.05, 34.0), dirt)
	_mesh(root, "box", Vector3(0.0, 0.025, -21.0), Vector3(4.2, 0.05, 22.0), dirt_light)
	_mesh(root, "box", Vector3(-1.5, 0.03, -47.0), Vector3(3.6, 0.05, 30.0), dirt)
	_mesh(root, "box", Vector3(-4.6, 0.03, -66.0), Vector3(3.2, 0.05, 26.0), dirt_light)
	_mesh(root, "box", Vector3(-4.0, 0.03, -86.0), Vector3(3.4, 0.05, 18.0), dirt)

	# Plaza cobbles, layered so the edge reads as worn stone.
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.05, 0.0), Vector3(8.6, 9.4, 0.1), cobble_dark)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.08, 0.0), Vector3(7.9, 8.6, 0.1), cobble)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.11, 0.0), Vector3(6.9, 7.4, 0.1), cobble_dark)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.14, 0.0), Vector3(5.8, 6.3, 0.1), cobble)

	# Mossy field clearings.
	for spot in [
		Vector3(-6.0, 0.03, -74.0),
		Vector3(4.0, 0.03, -44.0),
		Vector3(-16.0, 0.03, -56.0),
		Vector3(14.0, 0.03, -64.0),
		Vector3(-2.0, 0.03, -96.0),
	]:
		var radius := _rng.randf_range(5.5, 8.0)
		_mesh(root, "cylinder", spot, Vector3(radius, radius + 0.8, 0.05), _mat(Color(0.22, 0.27, 0.19), 1.0))

	# Grass tufts around the verges.
	for i in 140:
		var x := _rng.randf_range(-28.0, 28.0)
		var z := _rng.randf_range(-108.0, 34.0)
		if absf(x) < 4.0 and z > -90.0:
			continue
		if Vector2(x - SHRINE_POSITION.x, z - SHRINE_POSITION.z).length() < 7.0:
			continue
		_tuft(root, Vector3(x, 0.0, z), _rng.randf_range(0.7, 1.5))

func _tuft(parent: Node3D, position: Vector3, size: float) -> void:
	var color := Color(0.27, 0.36, 0.2) if _rng.randf() > 0.4 else Color(0.34, 0.41, 0.23)
	var material := _mat(color, 1.0)
	for i in 3:
		var blade := _mesh(parent, "prism", position + Vector3(_rng.randf_range(-0.16, 0.16), 0.18 * size, _rng.randf_range(-0.16, 0.16)), Vector3(0.06, 0.36 * size, 0.05), material)
		blade.rotation.y = _rng.randf() * TAU
		blade.rotation.z = _rng.randf_range(-0.16, 0.16)

# ---------------------------------------------------------------------------
# Hearthmere
# ---------------------------------------------------------------------------

func _build_plaza() -> void:
	var root := _group("Plaza")
	# Well-side lanterns, benches, and a notice board.
	for offset in [
		Vector3(-7.4, 0.0, 8.4),
		Vector3(8.6, 0.0, 8.2),
		Vector3(-8.2, 0.0, -1.6),
		Vector3(9.0, 0.0, -2.4),
	]:
		_make_lamp(root, offset)
	_make_bench(root, Vector3(-4.2, 0.0, 1.2), 0.4)
	_make_bench(root, Vector3(4.4, 0.0, 6.6), -0.5)
	_make_notice_board(root, Vector3(-6.8, 0.0, 4.2), 0.3)
	_barrel(root, Vector3(-9.8, 0.0, 6.2), 0.5)
	_barrel(root, Vector3(-10.6, 0.0, 5.5), 0.35)
	_crate(root, Vector3(9.6, 0.0, 6.0), 0.9, 0.2)
	_crate(root, Vector3(9.0, 0.0, 6.7), 0.7, -0.4)
	_hay(root, Vector3(-11.2, 0.0, 1.0), 1.0)

	# A low fountain basin in the middle of the square.
	var stone := _mat(Color(0.36, 0.36, 0.33), 0.98)
	var stone_dark := _mat(Color(0.28, 0.29, 0.27), 1.0)
	var water := _mat(Color(0.24, 0.46, 0.44), 0.2, 0.1, 0.0, SurfaceKit.KIND_WATER)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.18, 0.0), Vector3(2.25, 2.4, 0.34), stone_dark)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.34, 0.0), Vector3(1.9, 2.05, 0.1), stone)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.39, 0.0), Vector3(1.55, 1.7, 0.06), water)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 0.78, 0.0), Vector3(0.24, 0.34, 1.0), stone)
	_mesh(root, "cylinder", TOWN_CENTER + Vector3(0.0, 1.28, 0.0), Vector3(0.7, 0.5, 0.16), stone_dark)
	_mesh(root, "sphere", TOWN_CENTER + Vector3(0.0, 1.5, 0.0), Vector3(0.22, 0.22, 0.22), water)

	# Bunting strung between the market and the hall.
	var cloth_colors := [Color(0.62, 0.2, 0.16), Color(0.78, 0.6, 0.22), Color(0.24, 0.42, 0.33)]
	for i in 9:
		var x := -8.0 + float(i) * 2.0
		var y := 4.1 + sin(float(i) * 0.6) * 0.18
		var flag := _mesh(root, "prism", Vector3(x, y, -26.2), Vector3(0.28, 0.5, 0.03), _mat(cloth_colors[i % cloth_colors.size()], 0.9))
		flag.rotation.z = PI
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_buildings() -> void:
	var root := _group("Buildings")
	# Elder's hall at the head of the square.
	_make_house(root, Vector3(0.0, 0.0, -18.0), Vector3(10.0, 4.2, 7.0), Color(0.42, 0.36, 0.26), Color(0.3, 0.17, 0.1), 0.0, "THE ELDER'S HALL", Color(0.7, 0.56, 0.28), true)
	# Cottages around the green.
	_make_house(root, Vector3(-17.0, 0.0, 10.0), Vector3(6.4, 3.2, 5.4), Color(0.46, 0.4, 0.3), Color(0.32, 0.2, 0.12), PI * 0.35, "", Color(0.55, 0.42, 0.22))
	_make_house(root, Vector3(16.5, 0.0, 15.0), Vector3(6.8, 3.4, 5.6), Color(0.4, 0.36, 0.28), Color(0.27, 0.18, 0.11), -PI * 0.32, "", Color(0.58, 0.44, 0.24))
	_make_house(root, Vector3(-18.0, 0.0, -6.0), Vector3(7.0, 3.8, 5.8), Color(0.44, 0.38, 0.29), Color(0.3, 0.19, 0.1), PI * 0.5, "", Color(0.62, 0.48, 0.26))
	_make_house(root, Vector3(17.0, 0.0, -6.0), Vector3(6.4, 3.4, 5.2), Color(0.4, 0.35, 0.27), Color(0.28, 0.18, 0.11), -PI * 0.5, "", Color(0.55, 0.44, 0.24))
	# Houses along the approach, making the road feel lived in.
	_make_house(root, Vector3(-14.0, 0.0, 24.0), Vector3(6.0, 3.0, 5.0), Color(0.45, 0.4, 0.31), Color(0.32, 0.2, 0.12), PI * 0.2, "", Color(0.6, 0.48, 0.26))
	_make_house(root, Vector3(14.5, 0.0, 27.0), Vector3(6.2, 3.2, 5.0), Color(0.41, 0.37, 0.29), Color(0.29, 0.18, 0.11), -PI * 0.25, "", Color(0.57, 0.44, 0.24))

func _build_market() -> void:
	var root := _group("Market")
	var stall := _make_stall(root, Vector3(10.4, 0.0, 1.6), -PI * 0.5, Color(0.44, 0.2, 0.16), "MIRA'S WARES")
	var produce := _mat(Color(0.62, 0.22, 0.13), 0.9)
	for i in 5:
		_mesh(stall, "sphere", Vector3(-1.2 + 0.25 * float(i), 1.0, 0.5 - 0.18 * float(i % 2)), Vector3(0.1, 0.1, 0.1), produce)
	_make_stall(root, Vector3(-10.4, 0.0, 4.2), PI * 0.5, Color(0.24, 0.38, 0.31), "TRAVEL GOODS")
	# Crates and sacks behind the stalls.
	for offset in [Vector3(11.8, 0.0, 3.2), Vector3(12.4, 0.0, 2.5), Vector3(-12.0, 0.0, 5.6)]:
		_crate(root, offset, _rng.randf_range(0.6, 0.95), _rng.randf_range(0.0, 0.4))
	_barrel(root, Vector3(12.4, 0.0, 0.2), 0.42)
	_barrel(root, Vector3(11.8, 0.0, -0.6), 0.34)

func _build_smithy() -> void:
	var root := _group("Smithy")
	var stone := _mat(Color(0.3, 0.29, 0.27), 0.98)
	var wood := _mat(Color(0.25, 0.16, 0.09), 0.95)
	var roof := _mat(Color(0.2, 0.22, 0.2), 0.9)
	var ember := _mat(Color(1.0, 0.48, 0.16), 0.4, 0.0, 2.2)
	# Open-sided forge shed.
	var origin := Vector3(-11.4, 0.0, -8.4)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_mesh(root, "cylinder", origin + Vector3(2.2 * float(sx), 1.5, 1.8 * float(sz)), Vector3(0.11, 0.14, 3.0), wood)
	_mesh(root, "box", origin + Vector3(0.0, 3.05, 0.0), Vector3(5.2, 0.16, 4.4), roof)
	_mesh(root, "prism", origin + Vector3(0.0, 3.55, 0.0), Vector3(5.6, 0.9, 4.8), _mat(Color(0.16, 0.18, 0.17), 0.9))
	_mesh(root, "box", origin + Vector3(0.0, 0.35, 0.0), Vector3(4.6, 0.7, 3.4), stone)
	# Forge, hood and chimney.
	var forge := Vector3(origin.x - 1.1, 0.0, origin.z - 0.9)
	_mesh(root, "box", forge + Vector3(0.0, 0.7, 0.0), Vector3(1.8, 1.2, 1.4), stone)
	_mesh(root, "box", forge + Vector3(0.0, 1.35, 0.0), Vector3(1.0, 0.16, 0.9), ember)
	_mesh(root, "box", forge + Vector3(0.0, 2.15, 0.0), Vector3(1.3, 1.3, 0.9), stone)
	_mesh(root, "cylinder", forge + Vector3(0.0, 3.1, 0.0), Vector3(0.36, 0.44, 1.5), stone)
	var forge_light := OmniLight3D.new()
	forge_light.light_color = Color(1.0, 0.52, 0.2)
	forge_light.light_energy = 1.3
	forge_light.omni_range = 5.0
	forge_light.position = forge + Vector3(0.0, 1.1, 0.0)
	root.add_child(forge_light)
	# Anvil and weapon rack.
	_mesh(root, "box", origin + Vector3(1.6, 0.58, 1.0), Vector3(0.9, 0.2, 0.4), _mat(Color(0.2, 0.21, 0.23), 0.4, 0.75))
	_mesh(root, "box", origin + Vector3(1.6, 0.3, 1.0), Vector3(0.36, 0.56, 0.3), wood)
	_mesh(root, "box", origin + Vector3(1.7, 0.18, 0.5), Vector3(0.7, 0.36, 0.24), wood)
	for i in 3:
		var blade := _mesh(root, "box", origin + Vector3(0.6 + 0.45 * float(i), 1.5, 1.9), Vector3(0.06, 1.0, 0.14), _mat(Color(0.68, 0.7, 0.74), 0.35, 0.7))
		blade.rotation.z = 0.18 - 0.12 * float(i)
	_sign(root, "BRAN'S FORGE", origin + Vector3(0.0, 2.7, 2.25), 0.0, 58)

func _build_gate() -> void:
	var root := _group("Gate")
	var stone := _mat(Color(0.42, 0.41, 0.37), 0.98)
	var stone_dark := _mat(Color(0.32, 0.32, 0.29), 1.0)
	var wood := _mat(Color(0.28, 0.18, 0.1), 0.95)
	var metal := _mat(Color(0.24, 0.24, 0.25), 0.45, 0.7)
	for side in [-1, 1]:
		var tower := Vector3(6.2 * float(side), 0.0, GATE_Z)
		# The gatehouse towers are solid: their footprint is part of the wall
		# line, not scenery the hero can walk through.
		_gate_jamb(root, tower, Vector3(3.2, 4.8, 3.2), stone, stone_dark)
		_mesh(root, "box", tower + Vector3(0.0, 0.3, 0.0), Vector3(3.6, 0.6, 3.6), stone_dark)
		for i in 3:
			_mesh(root, "box", tower + Vector3(-1.0 + 1.0 * float(i), 5.0, 1.25), Vector3(0.6, 0.5, 0.5), stone_dark)
			_mesh(root, "box", tower + Vector3(-1.0 + 1.0 * float(i), 5.0, -1.25), Vector3(0.6, 0.5, 0.5), stone_dark)
		var banner_color := Color(0.48, 0.16, 0.12) if side < 0 else Color(0.22, 0.36, 0.28)
		_mesh(root, "box", tower + Vector3(0.0, 2.5, 1.68), Vector3(0.7, 2.1, 0.08), _mat(banner_color, 0.9))
		_mesh(root, "box", tower + Vector3(0.0, 3.55, 1.7), Vector3(1.0, 0.12, 0.1), metal)
		_mesh(root, "cylinder", tower + Vector3(0.0, 4.4, 2.0), Vector3(0.08, 0.1, 1.4), wood)
		var flame := _mesh(root, "sphere", tower + Vector3(0.0, 5.2, 2.0), Vector3(0.16, 0.24, 0.16), _mat(Color(1.0, 0.62, 0.22), 0.3, 0.0, 2.0))
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.6, 0.24)
		light.light_energy = 1.0
		light.omni_range = 6.0
		light.position = tower + Vector3(0.0, 5.2, 2.0)
		root.add_child(light)
		# Stone wing walls out to the edge of the map, capped by a square post so
		# the run ends at the boundary instead of being sliced off.
		_make_wall(root, Vector3(19.0 * float(side), 1.3, GATE_Z), Vector3(25.0, 2.6, 0.9), stone_dark, true)
		_wall_post(root, Vector3(30.4 * float(side), 0.0, GATE_Z), 2.9, 1.2, stone_dark, stone, PI * 0.25)
	# Lintel and sign.
	_mesh(root, "box", Vector3(0.0, 5.0, GATE_Z), Vector3(9.6, 0.5, 0.7), stone_dark)
	_mesh(root, "box", Vector3(0.0, 5.45, GATE_Z), Vector3(5.2, 0.9, 0.24), wood)
	_sign(root, "HEARTHMERE", Vector3(0.0, 5.47, GATE_Z + 0.18), 0.0, 72)
	# Iron braziers flanking the opening.
	for side in [-1, 1]:
		var brazier := Vector3(4.6 * float(side), 0.0, GATE_Z + 1.6)
		_mesh(root, "cylinder", brazier + Vector3(0.0, 0.55, 0.0), Vector3(0.12, 0.16, 1.1), metal)
		_mesh(root, "cylinder", brazier + Vector3(0.0, 1.18, 0.0), Vector3(0.34, 0.22, 0.24), metal)
		var coal := _mesh(root, "sphere", brazier + Vector3(0.0, 1.3, 0.0), Vector3(0.18, 0.1, 0.18), _mat(Color(1.0, 0.5, 0.18), 0.4, 0.0, 2.2))
		coal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.58, 0.22)
		light.light_energy = 1.1
		light.omni_range = 5.5
		light.position = brazier + Vector3(0.0, 1.5, 0.0)
		root.add_child(light)

func _build_town_dressing() -> void:
	var root := _group("TownDressing")
	# Trees ringing the town.
	for spot in [
		Vector3(-24.0, 0.0, 18.0), Vector3(-16.0, 0.0, 35.0), Vector3(-17.0, 0.0, -14.0),
		Vector3(22.0, 0.0, 22.0), Vector3(25.0, 0.0, 8.0), Vector3(23.5, 0.0, -10.5),
		Vector3(-29.0, 0.0, -27.0), Vector3(20.5, 0.0, -26.5), Vector3(-9.0, 0.0, 31.0),
		Vector3(8.0, 0.0, 32.0), Vector3(-27.0, 0.0, 2.0), Vector3(27.0, 0.0, 3.0),
	]:
		_make_tree(root, spot, _rng.randf_range(0.85, 1.25))
	# Fences along the fields beside the road.
	for side in [-1, 1]:
		for i in 8:
			var z := 27.0 - float(i) * 5.2
			_make_fence(root, Vector3(7.4 * float(side), 0.0, z), PI * 0.5)
	# A cart by the market.
	var cart := Vector3(13.2, 0.0, 8.6)
	_mesh(root, "box", cart + Vector3(0.0, 0.72, 0.0), Vector3(2.4, 0.18, 1.4), _mat(Color(0.3, 0.2, 0.11), 0.95))
	for sx in [-1, 1]:
		var wheel := _mesh(root, "cylinder", cart + Vector3(0.85 * float(sx), 0.42, 0.8), Vector3(0.42, 0.42, 0.12), _mat(Color(0.22, 0.15, 0.08), 0.95))
		wheel.rotation.x = PI * 0.5
	_mesh(root, "box", cart + Vector3(-1.1, 0.95, 0.0), Vector3(0.16, 0.6, 1.2), _mat(Color(0.26, 0.17, 0.09), 0.95))

## The second building pass: a tavern, a chapel, a stable and a granary turn
## Hearthmere from a green with cottages into a town with places to go. Every
## new footprint is kept inside the walls and clear of the shrine road, gate
## road and practice field.
func _build_town_expansion() -> void:
	var root := _group("TownExpansion")
	# The Wayfarer's Rest, north-east of the green. Its door faces back south
	# toward the plaza and the gate road.
	_make_house(
		root, Vector3(24.0, 0.0, 36.0), Vector3(9.0, 4.2, 6.4),
		Color(0.44, 0.33, 0.23), Color(0.28, 0.16, 0.09), PI,
		"THE WAYFARER'S REST", Color(0.72, 0.54, 0.26), true
	)
	# The chapel answers the elder's hall across the green.
	_make_house(
		root, Vector3(-24.0, 0.0, 35.0), Vector3(6.6, 4.8, 7.0),
		Color(0.38, 0.4, 0.36), Color(0.22, 0.24, 0.24), PI,
		"CHAPEL OF THE REACH", Color(0.7, 0.68, 0.52), true
	)
	# A working stable west of the gate road, door facing the town.
	_make_house(
		root, Vector3(-24.5, 0.0, -18.5), Vector3(7.4, 3.2, 5.2),
		Color(0.42, 0.34, 0.24), Color(0.24, 0.2, 0.14), PI * 0.5,
		"THE OLD STABLE", Color(0.56, 0.44, 0.24), true
	)
	# A weaver's cottage east of the gate road, door facing the town.
	_make_house(
		root, Vector3(25.5, 0.0, -19.0), Vector3(6.0, 3.2, 5.0),
		Color(0.42, 0.38, 0.3), Color(0.29, 0.19, 0.11), -PI * 0.5,
		"", Color(0.6, 0.48, 0.26)
	)
	# The granary closes the north end of the road.
	_make_house(
		root, Vector3(0.0, 0.0, 36.5), Vector3(7.0, 3.4, 5.2),
		Color(0.46, 0.38, 0.26), Color(0.3, 0.2, 0.11), PI,
		"THE OLD GRANARY", Color(0.62, 0.48, 0.24), true
	)

	# Road lamps past the plaza, where the streets had none.
	for spot in [
		Vector3(3.4, 0.0, 16.5), Vector3(-3.4, 0.0, 24.5),
		Vector3(-3.4, 0.0, -25.5), Vector3(3.4, 0.0, -26.5),
	]:
		_make_lamp(root, spot)
	# Benches where people would actually sit.
	_make_bench(root, Vector3(5.8, 0.0, 12.5), -0.4)
	_make_bench(root, Vector3(-16.5, 0.0, 18.5), 1.2)
	_make_bench(root, Vector3(26.5, 0.0, 30.0), 0.3)

	# Market dressing: a woven rug, produce baskets and hanging bundles.
	_make_rug(root, Vector3(9.4, 0.0, 4.4), -0.2, Color(0.46, 0.25, 0.2))
	_make_rug(root, Vector3(-9.6, 0.0, 6.9), 0.14, Color(0.26, 0.36, 0.3))
	_make_basket(root, Vector3(11.9, 0.0, 4.4), 0.95, Color(0.62, 0.2, 0.12))
	_make_basket(root, Vector3(12.5, 0.0, 3.7), 0.7, Color(0.78, 0.62, 0.24))
	_make_basket(root, Vector3(-12.1, 0.0, 6.8), 0.9, Color(0.62, 0.34, 0.16))

	# Stable yard: a paddock behind the barn, a trough and hay.
	_make_fence(root, Vector3(-23.5, 0.0, -12.2), 0.0)
	_make_fence(root, Vector3(-27.3, 0.0, -9.0), PI * 0.5)
	_make_trough(root, Vector3(-19.0, 0.0, -15.2), 0.0)
	_hay(root, Vector3(-19.3, 0.0, -20.0), 1.0)
	_hay(root, Vector3(-18.2, 0.0, -20.9), 0.78)
	_make_woodpile(root, Vector3(-26.4, 0.0, -13.6))

	# Tavern yard: a handcart, a hitch rail and a water butt.
	_make_handcart(root, Vector3(10.5, 0.0, 35.5), 0.55)
	_make_hitch_rail(root, Vector3(26.6, 0.0, 30.4), PI * 0.5)
	_barrel(root, Vector3(27.4, 0.0, 28.6), 0.62)
	_barrel(root, Vector3(26.7, 0.0, 27.9), 0.46)

	# Chapel forecourt: a herb garden and two flower planters.
	_make_garden(root, Vector3(-26.5, 0.0, 24.5), 0.4)
	_make_planter(root, Vector3(-27.6, 0.0, 29.9), 0.0)
	_make_planter(root, Vector3(-20.4, 0.0, 29.9), 0.0)

	# Everyday life props: a washing line behind the west cottage.
	_make_clothes_line(root, Vector3(-19.4, 0.0, 15.4), Vector3(-14.2, 0.0, 15.4))

	# Directions to the new places.
	_signpost(root, "THE WAYFARER'S REST", Vector3(20.2, 0.0, 31.0), 0.6)
	_signpost(root, "CHAPEL OF THE REACH", Vector3(-17.6, 0.0, 31.0), -0.6)
	_signpost(root, "STABLE & PADDOCK", Vector3(-19.4, 0.0, -13.0), 0.45)

	# A few extra birds over the new roofs.
	var birds := BUTTERFLIES.new()
	birds.butterfly_count = 5
	root.add_child(birds)
	birds.position = Vector3(22.0, 0.0, 31.0)

	_build_hearthmere_life(root)

## A flat woven rug with a border and fringe, for market fronts and doorsteps.
func _make_rug(parent: Node3D, position: Vector3, yaw: float, color: Color) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var cloth := _mat(color, 0.98)
	var border := _mat(color.lightened(0.22), 0.95)
	_mesh(pivot, "box", Vector3(0.0, 0.02, 0.0), Vector3(2.4, 0.025, 1.7), cloth)
	_mesh(pivot, "box", Vector3(0.0, 0.035, 0.0), Vector3(2.1, 0.012, 1.4), border)
	_mesh(pivot, "box", Vector3(0.0, 0.04, 0.0), Vector3(1.85, 0.01, 1.15), cloth)
	for side in [-1, 1]:
		for i in 5:
			_mesh(pivot, "box", Vector3(-1.0 + 0.5 * float(i), 0.018, 0.9 * float(side)), Vector3(0.05, 0.012, 0.18), border)

## A shallow market basket heaped with produce.
func _make_basket(parent: Node3D, position: Vector3, scale: float, produce_color: Color) -> void:
	var wicker := _mat(Color(0.56, 0.42, 0.22), 0.98)
	var rim := _mat(Color(0.42, 0.3, 0.16), 0.98)
	var produce := _color_mat(produce_color)
	var basket := _mesh(parent, "cylinder", position + Vector3(0.0, 0.18 * scale, 0.0), Vector3(0.34 * scale, 0.26 * scale, 0.34 * scale), wicker)
	basket.scale = Vector3(1.0, 1.0, 0.8)
	_mesh(parent, "cylinder", position + Vector3(0.0, 0.36 * scale, 0.0), Vector3(0.36 * scale, 0.33 * scale, 0.05), rim)
	for i in 4:
		var angle := float(i) * TAU / 4.0 + 0.4
		var fruit := _mesh(parent, "sphere", position + Vector3(cos(angle) * 0.16 * scale, 0.42 * scale, sin(angle) * 0.13 * scale), Vector3(0.11 * scale, 0.13 * scale, 0.11 * scale), produce)
		fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A long water trough with dark water and a hay wisp at the lip.
func _make_trough(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.34, 0.23, 0.12), 0.98)
	var dark := _mat(Color(0.16, 0.14, 0.1), 1.0)
	var water := _mat(Color(0.22, 0.4, 0.38), 0.15, 0.1)
	_mesh(pivot, "box", Vector3(0.0, 0.36, 0.0), Vector3(2.3, 0.46, 0.72), wood)
	_mesh(pivot, "box", Vector3(0.0, 0.58, 0.0), Vector3(2.0, 0.06, 0.46), dark)
	_mesh(pivot, "box", Vector3(0.0, 0.61, 0.0), Vector3(1.9, 0.02, 0.38), water)
	for side in [-1, 1]:
		_mesh(pivot, "box", Vector3(0.92 * float(side), 0.22, 0.0), Vector3(0.18, 0.44, 0.8), wood)
	_mesh(pivot, "box", Vector3(-1.0, 0.66, 0.28), Vector3(0.5, 0.1, 0.18), _mat(Color(0.7, 0.58, 0.3), 1.0))

## A rail for tying horses, two posts and a worn bar.
func _make_hitch_rail(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.32, 0.22, 0.12), 0.98)
	for side in [-1, 1]:
		_mesh(pivot, "cylinder", Vector3(1.1 * float(side), 0.6, 0.0), Vector3(0.08, 0.1, 1.2), wood)
	_mesh(pivot, "box", Vector3(0.0, 1.12, 0.0), Vector3(2.5, 0.14, 0.12), wood)
	_mesh(pivot, "box", Vector3(0.0, 0.82, 0.0), Vector3(2.3, 0.08, 0.08), wood)

## A two-wheeled handcart, tilted on its stand.
func _make_handcart(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.36, 0.25, 0.13), 0.98)
	var iron := _mat(Color(0.22, 0.22, 0.23), 0.5, 0.65)
	var hay := _mat(Color(0.72, 0.6, 0.31), 1.0)
	_mesh(pivot, "box", Vector3(0.0, 0.68, 0.0), Vector3(1.9, 0.14, 1.1), wood)
	for side in [-1, 1]:
		_mesh(pivot, "box", Vector3(0.0, 0.86, 0.5 * float(side)), Vector3(1.9, 0.34, 0.08), wood)
		var wheel := _mesh(pivot, "cylinder", Vector3(0.0, 0.42, 0.62 * float(side)), Vector3(0.44, 0.44, 0.12), iron)
		wheel.rotation.x = PI * 0.5
	_mesh(pivot, "box", Vector3(-0.2, 0.84, 0.0), Vector3(1.2, 0.26, 0.8), hay)
	for side in [-1, 1]:
		var handle := _mesh(pivot, "cylinder", Vector3(1.2, 0.66, 0.28 * float(side)), Vector3(0.045, 0.045, 0.8), wood)
		handle.rotation.z = PI * 0.5

## A box planter of bright flowers for doorsteps and chapel walls.
func _make_planter(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.34, 0.23, 0.12), 0.98)
	_mesh(pivot, "box", Vector3(0.0, 0.28, 0.0), Vector3(1.5, 0.56, 0.55), wood)
	_mesh(pivot, "box", Vector3(0.0, 0.58, 0.0), Vector3(1.36, 0.08, 0.42), _mat(Color(0.22, 0.18, 0.12), 1.0))
	var petals := [
		Color(0.9, 0.48, 0.52), Color(0.94, 0.82, 0.36),
		Color(0.7, 0.62, 0.9), Color(0.92, 0.66, 0.36),
	]
	for i in 5:
		var flower := _mesh(pivot, "sphere", Vector3(-0.5 + 0.25 * float(i), 0.74, -0.1 + 0.1 * float(i % 2)), Vector3(0.11, 0.09, 0.11), _color_mat(petals[i % petals.size()]))
		flower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh(pivot, "cylinder", Vector3(-0.5 + 0.25 * float(i), 0.62, -0.1 + 0.1 * float(i % 2)), Vector3(0.015, 0.018, 0.2), _mat(Color(0.3, 0.46, 0.22), 0.95))

## A sagging washing line with four bright cloths, strung between two poles.
func _make_clothes_line(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var wood := _mat(Color(0.32, 0.22, 0.12), 0.98)
	var rope := _mat(Color(0.62, 0.57, 0.44), 1.0)
	for spot in [a, b]:
		_mesh(parent, "cylinder", spot + Vector3(0.0, 1.2, 0.0), Vector3(0.05, 0.07, 2.4), wood)
	var mid := (a + b) * 0.5
	var span := a.distance_to(b)
	var line := _mesh(parent, "box", mid + Vector3(0.0, 2.2, 0.0), Vector3(0.025, 0.025, span), rope)
	line.rotation.y = atan2(b.x - a.x, b.z - a.z)
	var cloth_colors := [
		Color(0.72, 0.3, 0.28), Color(0.42, 0.54, 0.66),
		Color(0.86, 0.78, 0.52), Color(0.5, 0.62, 0.4),
	]
	for i in 4:
		var t := 0.2 + 0.2 * float(i)
		var spot := a.lerp(b, t) + Vector3(0.0, 1.82, 0.0)
		var cloth := _mesh(parent, "box", spot, Vector3(0.62, 0.74, 0.035), _color_mat(cloth_colors[i]))
		cloth.rotation.y = line.rotation.y

## Third dressing pass for the town: the shared hearth-side props that make
## Hearthmere feel inhabited — a communal bread oven, the chapel bell, bee
## skeps and a bread cart by the morning market.
func _build_hearthmere_life(parent: Node3D) -> void:
	_make_bread_oven(parent, Vector3(12.4, 0.0, 20.6), PI + 0.3)
	_make_bell_frame(parent, Vector3(-19.2, 0.0, 33.4), 0.18)
	_make_beehives(parent, Vector3(-29.0, 0.0, 32.4))
	_make_bread_cart(parent, Vector3(10.8, 0.0, 11.7), 0.48)
	# The north road finally gets its own lamps and a word from the granary.
	_make_lamp(parent, Vector3(-4.6, 0.0, 31.8))
	_make_lamp(parent, Vector3(4.6, 0.0, 32.2))
	_signpost(parent, "THE OLD GRANARY", Vector3(5.9, 0.0, 29.6), -0.5)
	_make_bench(parent, Vector3(-16.2, 0.0, 29.2), 0.45)

## A domed communal oven of clay and fieldstone, its mouth still glowing. A
## peel leans beside it and a board of loaves waits under the awning.
func _make_bread_oven(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var stone := _mat(Color(0.42, 0.4, 0.35), 0.98)
	var stone_dark := _mat(Color(0.27, 0.26, 0.23), 1.0)
	var clay := _mat(Color(0.56, 0.37, 0.23), 0.95)
	var wood := _mat(Color(0.3, 0.2, 0.11), 0.95)
	var soot := _mat(Color(0.09, 0.08, 0.07), 1.0)
	var ember := _mat(Color(1.0, 0.52, 0.18), 0.35, 0.0, 1.9)
	var bread := _mat(Color(0.78, 0.56, 0.27), 1.0)

	_mesh(pivot, "box", Vector3(0.0, 0.3, 0.0), Vector3(2.6, 0.6, 2.1), stone)
	_mesh(pivot, "sphere", Vector3(0.0, 1.08, 0.0), Vector3(0.98, 0.48, 0.9), clay)
	_mesh(pivot, "box", Vector3(0.0, 0.78, 0.78), Vector3(0.74, 0.52, 0.24), stone_dark)
	_mesh(pivot, "box", Vector3(0.0, 0.8, 0.82), Vector3(0.48, 0.34, 0.12), soot)
	var coal := _mesh(pivot, "sphere", Vector3(0.0, 0.76, 0.86), Vector3(0.14, 0.08, 0.1), ember)
	coal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(pivot, "cylinder", Vector3(-0.3, 1.82, -0.35), Vector3(0.16, 0.2, 0.95), stone_dark)
	_mesh(pivot, "cylinder", Vector3(-0.3, 2.3, -0.35), Vector3(0.22, 0.26, 0.1), stone)

	# Awning over the baking board.
	for side in [-1, 1]:
		_mesh(pivot, "cylinder", Vector3(1.08 * float(side), 0.9, 1.05), Vector3(0.06, 0.08, 1.8), wood)
	_mesh(pivot, "box", Vector3(0.0, 1.86, 1.02), Vector3(2.5, 0.08, 1.1), _mat(Color(0.4, 0.28, 0.15), 0.95))
	var board := _mesh(pivot, "box", Vector3(0.0, 0.92, 0.98), Vector3(1.7, 0.08, 0.66), wood)
	board.rotation.x = 0.04
	for i in 3:
		var loaf := _mesh(pivot, "sphere", Vector3(-0.5 + 0.5 * float(i), 1.02, 0.98), Vector3(0.18, 0.12, 0.14), bread)
		loaf.scale = Vector3(1.5, 0.85, 1.0)
	# The peel, propped where the baker left it.
	var peel := _mesh(pivot, "box", Vector3(-1.42, 1.02, 0.38), Vector3(0.12, 1.7, 0.06), wood)
	peel.rotation.z = 0.24
	_mesh(pivot, "box", Vector3(-1.6, 1.82, 0.38), Vector3(0.5, 0.5, 0.05), wood)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.light_energy = 0.9
	light.omni_range = 4.2
	light.position = Vector3(0.0, 0.95, 1.0)
	pivot.add_child(light)

## A timber bell frame on the chapel green: two posts, a crossbeam and a
## bronze bell with its pull rope.
func _make_bell_frame(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.3, 0.2, 0.11), 0.95)
	var wood_light := _mat(Color(0.4, 0.29, 0.16), 0.95)
	var bronze := _mat(Color(0.62, 0.46, 0.2), 0.35, 0.7)
	var rope := _mat(Color(0.62, 0.56, 0.42), 1.0)
	for side in [-1, 1]:
		_mesh(pivot, "box", Vector3(0.95 * float(side), 1.15, 0.0), Vector3(0.2, 2.3, 0.2), wood)
		_mesh(pivot, "box", Vector3(0.95 * float(side), 0.12, 0.0), Vector3(0.5, 0.24, 0.5), _mat(Color(0.38, 0.37, 0.33), 1.0))
	_mesh(pivot, "box", Vector3(0.0, 2.28, 0.0), Vector3(2.5, 0.2, 0.24), wood_light)
	_mesh(pivot, "prism", Vector3(0.0, 2.55, 0.0), Vector3(2.9, 0.42, 0.7), _mat(Color(0.25, 0.22, 0.17), 0.95))
	_mesh(pivot, "cylinder", Vector3(0.0, 1.96, 0.0), Vector3(0.26, 0.34, 0.44), bronze)
	_mesh(pivot, "cylinder", Vector3(0.0, 1.7, 0.0), Vector3(0.34, 0.34, 0.1), bronze)
	_mesh(pivot, "sphere", Vector3(0.0, 1.52, 0.0), Vector3(0.09, 0.09, 0.09), _mat(Color(0.28, 0.24, 0.16), 0.5, 0.5))
	_mesh(pivot, "cylinder", Vector3(0.0, 1.05, 0.0), Vector3(0.025, 0.025, 1.1), rope)
	_mesh(pivot, "sphere", Vector3(0.0, 0.52, 0.0), Vector3(0.06, 0.09, 0.06), rope)

## Three woven bee skeps tucked beside the chapel wall, with a few sleepy
## golden motes drifting around them.
func _make_beehives(parent: Node3D, position: Vector3) -> void:
	var straw := _mat(Color(0.72, 0.58, 0.28), 1.0)
	var straw_dark := _mat(Color(0.55, 0.42, 0.2), 1.0)
	var dark := _mat(Color(0.12, 0.1, 0.07), 1.0)
	for i in 3:
		var spot := position + Vector3(_rng.randf_range(-0.08, 0.08), 0.0, 1.15 * float(i))
		var base := _mesh(parent, "box", spot + Vector3(0.0, 0.12, 0.0), Vector3(0.72, 0.24, 0.58), straw_dark)
		base.rotation.y = _rng.randf_range(-0.12, 0.12)
		_mesh(parent, "cylinder", spot + Vector3(0.0, 0.43, 0.0), Vector3(0.34, 0.4, 0.52), straw)
		_mesh(parent, "sphere", spot + Vector3(0.0, 0.78, 0.0), Vector3(0.4, 0.18, 0.36), straw)
		_mesh(parent, "box", spot + Vector3(0.0, 0.32, 0.3), Vector3(0.32, 0.05, 0.04), dark)
	# A little honey stall beside the skeps.
	_mesh(parent, "box", position + Vector3(-0.9, 0.32, 0.4), Vector3(0.8, 0.5, 0.6), straw_dark)
	for i in 2:
		_mesh(parent, "cylinder", position + Vector3(-1.05 + 0.3 * float(i), 0.68, 0.4), Vector3(0.13, 0.15, 0.18), _mat(Color(0.92, 0.72, 0.24), 0.5, 0.1))

## A two-wheeled bread cart with a cloth-draped board and warm loaves.
func _make_bread_cart(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.36, 0.25, 0.13), 0.98)
	var iron := _mat(Color(0.22, 0.22, 0.23), 0.5, 0.65)
	var cloth := _mat(Color(0.78, 0.72, 0.56), 0.98)
	var bread := _mat(Color(0.78, 0.56, 0.27), 1.0)
	var bread_dark := _mat(Color(0.62, 0.41, 0.18), 1.0)

	_mesh(pivot, "box", Vector3(0.0, 0.66, 0.0), Vector3(2.1, 0.16, 1.15), wood)
	for side in [-1, 1]:
		_mesh(pivot, "box", Vector3(0.0, 0.86, 0.53 * float(side)), Vector3(2.1, 0.3, 0.08), wood)
		var wheel := _mesh(pivot, "cylinder", Vector3(0.15, 0.42, 0.64 * float(side)), Vector3(0.44, 0.44, 0.12), iron)
		wheel.rotation.x = PI * 0.5
		var handle := _mesh(pivot, "cylinder", Vector3(1.26, 0.64, 0.3 * float(side)), Vector3(0.045, 0.045, 0.8), wood)
		handle.rotation.z = PI * 0.5
	_mesh(pivot, "box", Vector3(-0.15, 0.9, 0.0), Vector3(1.5, 0.08, 0.9), cloth)
	for row in 2:
		for i in 3:
			var loaf := _mesh(pivot, "sphere", Vector3(-0.6 + 0.45 * float(i), 1.02 + 0.05 * float(row), -0.22 + 0.4 * float(row)), Vector3(0.16, 0.11, 0.13), bread if (row + i) % 3 != 0 else bread_dark)
			loaf.scale = Vector3(1.55, 0.82, 1.0)
	# A hanging bunch of dried herbs and the baker's little sign.
	_mesh(pivot, "box", Vector3(-0.95, 1.16, 0.5), Vector3(0.06, 0.5, 0.06), _mat(Color(0.34, 0.3, 0.16), 1.0))
	_mesh(pivot, "sphere", Vector3(-0.95, 1.36, 0.5), Vector3(0.14, 0.18, 0.14), _mat(Color(0.4, 0.5, 0.26), 1.0))

# ---------------------------------------------------------------------------
# Thorned Field
# ---------------------------------------------------------------------------

func _build_field() -> void:
	var root := _group("ThornedField")
	var bark := _mat(Color(0.2, 0.15, 0.1), 1.0)
	var bark_light := _mat(Color(0.28, 0.21, 0.13), 1.0)
	var thorn := _mat(Color(0.28, 0.34, 0.18), 0.98)
	var stone := _mat(Color(0.3, 0.31, 0.29), 1.0)
	var moss := _mat(Color(0.23, 0.3, 0.18), 1.0)

	# Ruined arch marking the edge of the field.
	var arch := Vector3(0.0, 0.0, -35.0)
	for side in [-1, 1]:
		var pillar := _mesh(root, "box", arch + Vector3(4.0 * float(side), 1.8, 0.0), Vector3(0.9, 3.6, 0.9), stone)
		pillar.rotation.z = 0.07 * float(side)
		_mesh(root, "box", arch + Vector3(4.0 * float(side), 3.75, 0.0), Vector3(1.3, 0.3, 1.2), moss)
	_mesh(root, "box", arch + Vector3(0.0, 3.4, 0.0), Vector3(8.2, 0.7, 0.8), stone).rotation.z = 0.04
	_mesh(root, "prism", arch + Vector3(1.6, 3.9, 0.0), Vector3(1.0, 0.8, 0.6), stone).rotation.z = -0.2

	# Standing stones and dead trees.
	for spot in [
		Vector3(-18.0, 0.0, -40.0), Vector3(20.0, 0.0, -38.0), Vector3(-24.0, 0.0, -58.0),
		Vector3(23.0, 0.0, -55.0), Vector3(-25.0, 0.0, -68.0), Vector3(19.0, 0.0, -84.0),
		Vector3(-24.0, 0.0, -96.0), Vector3(24.0, 0.0, -100.0),
	]:
		_dead_tree(root, spot, _rng.randf_range(0.9, 1.4), bark, bark_light, thorn)
	for i in 26:
		var x := _rng.randf_range(-27.0, 27.0)
		var z := _rng.randf_range(-106.0, -34.0)
		if _near_field_path(x, z):
			continue
		_bramble(root, Vector3(x, 0.0, z), _rng.randf_range(0.7, 1.5), bark, thorn, moss)
	for i in 18:
		var x := _rng.randf_range(-27.0, 27.0)
		var z := _rng.randf_range(-106.0, -34.0)
		if _near_field_path(x, z):
			continue
		_rock(root, Vector3(x, 0.0, z), _rng.randf_range(0.5, 1.6), stone)
	for i in 10:
		var x := _rng.randf_range(-27.0, 27.0)
		var z := _rng.randf_range(-106.0, -36.0)
		if _near_field_path(x, z):
			continue
		_tuft(root, Vector3(x, 0.0, z), _rng.randf_range(0.8, 1.6))

	# The shrine clearing: a ring of leaning stones.
	for i in 7:
		var angle := float(i) * TAU / 7.0
		var spot := SHRINE_POSITION + Vector3(cos(angle) * 6.2, 0.0, sin(angle) * 6.2)
		var monolith := _mesh(root, "prism", spot + Vector3(0.0, 1.15, 0.0), Vector3(0.5, 2.3, 0.4), stone)
		monolith.rotation.y = -angle
		monolith.rotation.z = cos(angle) * 0.12
		_mesh(root, "sphere", spot + Vector3(0.0, 2.35, 0.0), Vector3(0.16, 0.16, 0.16), moss)

	# The Warden's clearing, ringed with huge thorns.
	var arena := Vector3(0.0, 0.0, -96.0)
	for i in 10:
		var angle := float(i) * TAU / 10.0
		var spot := arena + Vector3(cos(angle) * 9.5, 0.0, sin(angle) * 9.5)
		var spike := _mesh(root, "prism", spot + Vector3(0.0, 1.6, 0.0), Vector3(0.55, 3.2, 0.5), thorn)
		spike.rotation.y = -angle
		spike.rotation.z = cos(angle) * 0.25
		spike.rotation.x = sin(angle) * 0.25
	_mesh(root, "cylinder", arena + Vector3(0.0, 0.03, 0.0), Vector3(9.0, 10.0, 0.06), _mat(Color(0.2, 0.16, 0.12), 1.0))
	for i in 12:
		var angle := float(i) * TAU / 12.0 + 0.3
		_mesh(root, "sphere", arena + Vector3(cos(angle) * 8.2, 0.9, sin(angle) * 8.2), Vector3(0.3, 0.4, 0.3), _mat(Color(0.36, 0.42, 0.22), 0.95))

	# A broken wagon swallowed by briars, a little storytelling.
	var wreck := Vector3(-14.0, 0.0, -62.0)
	_mesh(root, "box", wreck + Vector3(0.0, 0.65, 0.0), Vector3(2.4, 0.16, 1.4), bark).rotation.z = 0.18
	_mesh(root, "cylinder", wreck + Vector3(0.7, 0.45, 0.7), Vector3(0.4, 0.4, 0.1), bark_light).rotation.x = PI * 0.5
	_bramble(root, wreck + Vector3(1.2, 0.0, -0.6), 1.2, bark, thorn, moss)

	_build_field_life(root)

# ---------------------------------------------------------------------------
# The Ashen Barrows: the scorched south, where the field's briars give way to
# grave-frost and old kings. Everything past the threshold hits harder — this
# is the land for heroes a few levels past the Thorned Field.
# ---------------------------------------------------------------------------

func _build_barrows() -> void:
	var root := _group("AshenBarrows")
	var ash := _mat(Color(0.19, 0.18, 0.17), 1.0)
	var ash_light := _mat(Color(0.25, 0.23, 0.21), 1.0)
	var charred := _mat(Color(0.1, 0.08, 0.07), 1.0)
	var charred_light := _mat(Color(0.16, 0.12, 0.1), 1.0)
	var ember := _mat(Color(0.95, 0.4, 0.12), 0.8, 0.0, 1.6)
	var ember_deep := _mat(Color(0.75, 0.25, 0.08), 0.9, 0.0, 0.9)
	var grave_fire := _mat(Color(0.55, 0.85, 1.0), 0.8, 0.0, 1.4)
	var bone := _mat(Color(0.72, 0.68, 0.6), 0.95)
	var stone := _mat(Color(0.24, 0.25, 0.26), 1.0)

	# The road south: the field's dirt track runs on under the threshold.
	_mesh(root, "box", Vector3(-4.0, 0.02, -124.0), Vector3(3.4, 0.05, 34.0), _mat(Color(0.3, 0.27, 0.23), 1.0))

	# The threshold: charred gateposts with burning braziers at z = -111.
	var gate := Vector3(-4.0, 0.0, -111.0)
	for side in [-1, 1]:
		var pillar := _mesh(root, "box", gate + Vector3(3.4 * float(side), 1.7, 0.0), Vector3(0.8, 3.4, 0.8), charred)
		pillar.rotation.z = -0.05 * float(side)
		_mesh(root, "box", gate + Vector3(3.4 * float(side), 3.55, 0.0), Vector3(1.1, 0.25, 1.1), ash_light)
		var brazier := _mesh(root, "cylinder", gate + Vector3(3.4 * float(side), 0.35, 1.4), Vector3(0.28, 0.22, 0.7), charred_light)
		brazier.rotation.x = PI * 0.5
		_mesh(root, "sphere", gate + Vector3(3.4 * float(side), 0.85, 1.4), Vector3(0.22, 0.16, 0.22), ember)
		var flame_light := OmniLight3D.new()
		flame_light.light_color = Color(1.0, 0.5, 0.2)
		flame_light.light_energy = 1.2
		flame_light.omni_range = 5.0
		flame_light.position = gate + Vector3(3.4 * float(side), 1.4, 1.4)
		root.add_child(flame_light)
	_mesh(root, "box", gate + Vector3(0.0, 3.75, 0.0), Vector3(7.6, 0.5, 0.7), charred).rotation.z = 0.03
	_signpost(root, "THE ASHEN BARROWS", Vector3(-1.6, 0.0, -109.0), 0.4)

	# Scorched clearings where the old fires burned.
	for spot in [
		Vector3(-14.0, 0.02, -124.0), Vector3(8.0, 0.02, -128.0), Vector3(-22.0, 0.02, -136.0),
		Vector3(16.0, 0.02, -140.0), Vector3(2.0, 0.02, -118.0), Vector3(-8.0, 0.02, -146.0),
	]:
		var radius := _rng.randf_range(5.0, 8.5)
		_mesh(root, "cylinder", spot, Vector3(radius, radius + 1.0, 0.05), ash)
		for i in 4:
			var angle := _rng.randf() * TAU
			var crack := _mesh(root, "box", spot + Vector3(cos(angle) * radius * 0.55, 0.05, sin(angle) * radius * 0.55), Vector3(0.3, 0.05, _rng.randf_range(1.0, 2.2)), ember_deep)
			crack.rotation.y = angle + _rng.randf_range(-0.5, 0.5)

	# Barrow mounds: half-buried kings under rings of leaning stones.
	for mound_spot in [
		Vector3(-18.0, 0.0, -120.0), Vector3(12.0, 0.0, -122.0), Vector3(-24.0, 0.0, -132.0),
		Vector3(20.0, 0.0, -134.0), Vector3(-12.0, 0.0, -150.0), Vector3(18.0, 0.0, -150.0),
	]:
		var mound_scale := _rng.randf_range(3.0, 4.6)
		var mound := _mesh(root, "sphere", mound_spot + Vector3(0.0, 0.0, 0.0), Vector3(mound_scale, mound_scale * 0.4, mound_scale), ash_light)
		mound.scale.y = 0.42
		for i in 5:
			var angle := float(i) * TAU / 5.0 + _rng.randf_range(-0.2, 0.2)
			var ring_r := mound_scale * 0.85
			var stone_spot: Vector3 = mound_spot + Vector3(cos(angle) * ring_r, 0.0, sin(angle) * ring_r)
			var menhir := _mesh(root, "prism", stone_spot + Vector3(0.0, _rng.randf_range(0.8, 1.6), 0.0), Vector3(0.4, _rng.randf_range(1.6, 3.2), 0.35), stone)
			menhir.rotation.y = -angle
			menhir.rotation.z = _rng.randf_range(-0.14, 0.14)
			if _rng.randf() < 0.5:
				_mesh(root, "box", stone_spot + Vector3(0.0, 1.1, 0.18), Vector3(0.12, 0.5, 0.03), ember)

	# Charred trees and ash rocks across the wastes.
	for spot in [
		Vector3(-10.0, 0.0, -116.0), Vector3(4.0, 0.0, -120.0), Vector3(-20.0, 0.0, -127.0),
		Vector3(10.0, 0.0, -136.0), Vector3(-16.0, 0.0, -142.0), Vector3(6.0, 0.0, -148.0),
		Vector3(24.0, 0.0, -124.0), Vector3(-26.0, 0.0, -144.0),
	]:
		_dead_tree(root, spot, _rng.randf_range(0.8, 1.3), charred, charred_light, ember_deep)
	for i in 14:
		var x := _rng.randf_range(-27.0, 27.0)
		var z := _rng.randf_range(-152.0, -114.0)
		if absf(x + 4.0) < 3.5:
			continue
		_rock(root, Vector3(x, 0.0, z), _rng.randf_range(0.5, 1.4), ash_light)

	# Ember vents breathing slow smoke.
	for vent_spot in [Vector3(-10.0, 0.0, -122.0), Vector3(12.0, 0.0, -130.0), Vector3(-18.0, 0.0, -138.0)]:
		var cone := _mesh(root, "prism", vent_spot + Vector3(0.0, 0.4, 0.0), Vector3(0.8, 0.8, 0.8), charred)
		cone.rotation.x = PI
		_mesh(root, "sphere", vent_spot + Vector3(0.0, 0.85, 0.0), Vector3(0.18, 0.12, 0.18), ember)
		_chimney_smoke(root, vent_spot + Vector3(0.0, 1.0, 0.0))
		var vent_light := OmniLight3D.new()
		vent_light.light_color = Color(1.0, 0.45, 0.15)
		vent_light.light_energy = 0.8
		vent_light.omni_range = 3.5
		vent_light.position = vent_spot + Vector3(0.0, 1.0, 0.0)
		root.add_child(vent_light)

	# The Barrow King's arena: a scorched disc ringed by rune obelisks,
	# grave-fire braziers and the bones of everyone who came before.
	var arena := Vector3(-4.0, 0.0, -138.0)
	_mesh(root, "cylinder", arena + Vector3(0.0, 0.03, 0.0), Vector3(10.5, 11.5, 0.06), ash)
	_mesh(root, "cylinder", arena + Vector3(0.0, 0.06, 0.0), Vector3(8.2, 8.8, 0.05), _mat(Color(0.15, 0.14, 0.13), 1.0))
	for i in 8:
		var angle := float(i) * TAU / 8.0
		var spot := arena + Vector3(cos(angle) * 9.4, 0.0, sin(angle) * 9.4)
		var obelisk := _mesh(root, "prism", spot + Vector3(0.0, 2.1, 0.0), Vector3(0.7, 4.2, 0.6), stone)
		obelisk.rotation.y = -angle
		_mesh(root, "box", spot + Vector3(0.0, 2.3, 0.3), Vector3(0.16, 1.4, 0.04), grave_fire)
	for i in 4:
		var angle := float(i) * TAU / 4.0 + 0.4
		var spot := arena + Vector3(cos(angle) * 6.6, 0.0, sin(angle) * 6.6)
		_mesh(root, "cylinder", spot + Vector3(0.0, 0.5, 0.0), Vector3(0.22, 0.18, 1.0), charred_light)
		_mesh(root, "sphere", spot + Vector3(0.0, 1.1, 0.0), Vector3(0.26, 0.18, 0.26), grave_fire)
		var cold_light := OmniLight3D.new()
		cold_light.light_color = Color(0.55, 0.85, 1.0)
		cold_light.light_energy = 1.0
		cold_light.omni_range = 4.5
		cold_light.position = spot + Vector3(0.0, 1.4, 0.0)
		root.add_child(cold_light)
	for i in 16:
		var angle := _rng.randf() * TAU
		var ring_r := _rng.randf_range(3.5, 8.0)
		var bone_spot := arena + Vector3(cos(angle) * ring_r, 0.08, sin(angle) * ring_r)
		if _rng.randf() < 0.5:
			_mesh(root, "sphere", bone_spot, Vector3(0.1, 0.07, 0.1), bone).scale.y = 0.6
		else:
			var bone_bar := _mesh(root, "box", bone_spot, Vector3(0.06, 0.06, _rng.randf_range(0.4, 0.9)), bone)
			bone_bar.rotation.y = _rng.randf() * TAU
	_firefly_swarm(root, arena + Vector3(0.0, 1.2, 0.0), 10, 6.0, Color(0.55, 0.85, 1.0))
	_firefly_swarm(root, Vector3(-10.0, 1.0, -122.0), 8, 5.0, Color(1.0, 0.5, 0.2))
	_firefly_swarm(root, Vector3(-4.0, 1.0, -130.0), 8, 6.5, Color(0.62, 0.9, 1.0))

	# --- Second detail pass -------------------------------------------------
	# A grave road: paired leaning markers and cold lanterns line the way from
	# the threshold down to the King's arena, so the barrows read as a place
	# with a processional route rather than a scatter of props.
	for i in 9:
		var z := -114.0 - float(i) * 4.6
		for side in [-1, 1]:
			if absf(z + 138.0) < 11.0:
				continue
			var x := -4.0 + 5.6 * float(side) + _rng.randf_range(-0.35, 0.35)
			var marker := _mesh(root, "prism", Vector3(x, 0.75, z), Vector3(0.34, _rng.randf_range(1.1, 1.9), 0.24), stone)
			marker.rotation.y = -0.5 * float(side) + _rng.randf_range(-0.2, 0.2)
			marker.rotation.z = 0.12 * float(side)
			_mesh(root, "box", Vector3(x, 1.05, z + 0.12), Vector3(0.1, 0.34, 0.03), ember)
			if i % 3 == 1:
				var cage := _mesh(root, "cylinder", Vector3(x + 1.1 * float(side), 0.55, z + 0.4), Vector3(0.045, 0.055, 1.1), charred)
				cage.rotation.z = 0.2 * float(side)
				_mesh(root, "sphere", Vector3(x + 1.1 * float(side), 1.15, z + 0.4), Vector3(0.13, 0.16, 0.13), grave_fire)
				var glow := OmniLight3D.new()
				glow.light_color = Color(0.55, 0.85, 1.0)
				glow.light_energy = 0.55
				glow.omni_range = 3.6
				glow.position = Vector3(x + 1.1 * float(side), 1.25, z + 0.4)
				root.add_child(glow)
	# Mourner statues flanking the arena approach.
	for side in [-1, 1]:
		var base := Vector3(-4.0 + 11.2 * float(side), 0.0, -127.0)
		_mesh(root, "cylinder", base + Vector3(0.0, 0.18, 0.0), Vector3(0.75, 0.9, 0.35), stone)
		var robe := _mesh(root, "cylinder", base + Vector3(0.0, 1.35, 0.0), Vector3(0.34, 0.62, 2.1), _mat(Color(0.27, 0.28, 0.3), 1.0))
		robe.scale = Vector3(1.0, 1.0, 0.8)
		var hood := _add_barrow_hood(root, base + Vector3(0.0, 2.45, -0.02))
		hood.rotation.y = PI * 0.5 * float(side) + PI
	# Ash pools: still, dark water ringed with pale mineral crust.
	for pool in [Vector3(-18.0, 0.02, -118.0), Vector3(15.0, 0.02, -141.0), Vector3(-23.0, 0.02, -152.0)]:
		var pool_spot: Vector3 = pool
		_mesh(root, "cylinder", pool_spot, Vector3(2.7, 2.3, 0.05), _mat(Color(0.16, 0.19, 0.2), 0.25, 0.1))
		for i in 7:
			var angle := float(i) * TAU / 7.0
			_mesh(root, "sphere", pool_spot + Vector3(cos(angle) * 2.45, 0.06, sin(angle) * 2.15), Vector3(0.34, 0.09, 0.28), ash_light)
	# A broken barrow gate at the grave road's midpoint.
	var old_gate := Vector3(-4.0, 0.0, -116.0)
	for side in [-1, 1]:
		_mesh(root, "box", old_gate + Vector3(4.4 * float(side), 1.5, 0.0), Vector3(0.55, 3.0, 0.55), stone)
	_mesh(root, "box", old_gate + Vector3(-1.0, 3.15, 0.0), Vector3(5.6, 0.4, 0.45), stone).rotation.z = -0.09
	_mesh(root, "box", old_gate + Vector3(2.8, 2.6, 0.0), Vector3(3.2, 0.35, 0.4), stone).rotation.z = 0.16

## A mourner's bowed hood and shoulder cape for the barrow statues.
func _add_barrow_hood(parent: Node3D, position: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = position
	parent.add_child(pivot)
	_mesh(pivot, "sphere", Vector3(0.0, 0.0, 0.0), Vector3(0.22, 0.24, 0.22), _mat(Color(0.3, 0.31, 0.33), 0.98))
	_mesh(pivot, "prism", Vector3(0.0, 0.24, 0.08), Vector3(0.52, 0.5, 0.3), _mat(Color(0.19, 0.2, 0.22), 1.0)).rotation.x = 0.35
	for side in [-1, 1]:
		_mesh(pivot, "sphere", Vector3(0.34 * float(side), -0.35, 0.0), Vector3(0.24, 0.12, 0.22), _mat(Color(0.25, 0.26, 0.28), 1.0))
	return pivot

# ---------------------------------------------------------------------------
# The Hollow Crown: the third land, past the barrows' cold edge. Obsidian
# spires, ash rivers and a throne of fused swords. Its dead are the oldest and
# strongest in the Reach, and their Sovereign keeps the throne at the far end.
# ---------------------------------------------------------------------------

func _build_hollow_crown() -> void:
	var root := _group("HollowCrown")
	var obsidian := _mat(Color(0.07, 0.065, 0.085), 0.8, 0.2)
	var obsidian_light := _mat(Color(0.14, 0.13, 0.17), 0.75, 0.15)
	var basalt := _mat(Color(0.19, 0.17, 0.16), 1.0)
	var basalt_light := _mat(Color(0.26, 0.23, 0.21), 1.0)
	var ash := _mat(Color(0.23, 0.21, 0.19), 1.0)
	var ember := _mat(Color(1.0, 0.42, 0.12), 0.55, 0.0, 2.1)
	var ember_deep := _mat(Color(0.8, 0.24, 0.07), 0.7, 0.0, 1.1)
	var crown_gold := _mat(Color(1.0, 0.7, 0.26), 0.4, 0.7, 1.2)
	var bone := _mat(Color(0.7, 0.67, 0.6), 0.95)
	var charred := _mat(Color(0.11, 0.09, 0.08), 1.0)

	# A broad ash pan replaces the green floor as soon as the crown gate is
	# crossed, so the third land reads as a different country at a glance.
	_mesh(root, "box", Vector3(0.0, 0.008, -186.0), Vector3(62.0, 0.05, 58.0), _mat(Color(0.16, 0.145, 0.14), 1.0))
	for i in 28:
		var smudge := _mesh(root, "cylinder", Vector3(_rng.randf_range(-29.0, 29.0), 0.035, _rng.randf_range(-213.0, -158.0)), Vector3(_rng.randf_range(1.2, 3.6), _rng.randf_range(1.4, 4.2), 0.02), _mat(Color(0.2, 0.18, 0.17), 1.0))
		smudge.rotation.y = _rng.randf() * TAU

	# The road runs on from the barrow gate, then breaks into cracked glass.
	_mesh(root, "box", Vector3(-4.0, 0.02, -186.0), Vector3(3.6, 0.05, 58.0), _mat(Color(0.27, 0.24, 0.22), 1.0))
	for i in 11:
		var z := -160.0 - float(i) * 4.8
		var slab := _mesh(root, "box", Vector3(-4.0 + _rng.randf_range(-1.4, 1.4), 0.04, z), Vector3(_rng.randf_range(1.4, 2.8), 0.04, 1.1), basalt_light if i % 2 == 0 else basalt)
		slab.rotation.y = _rng.randf_range(-0.25, 0.25)
		if i % 3 == 0:
			var split := _mesh(root, "box", Vector3(-4.0 + _rng.randf_range(-1.8, 1.8), 0.07, z + 0.2), Vector3(0.16, 0.02, _rng.randf_range(1.2, 2.6)), ember_deep)
			split.rotation.y = _rng.randf_range(-0.4, 0.4)

	# Obsidian shard fields and black glass outcrops.
	for i in 34:
		var x := _rng.randf_range(-28.0, 28.0)
		var z := _rng.randf_range(-211.0, -161.0)
		if Vector2(x + 4.0, z + 199.0).length() < 14.5:
			continue
		if absf(x + 4.0) < 3.4:
			continue
		var shard := _mesh(root, "prism", Vector3(x, _rng.randf_range(0.4, 1.5), z), Vector3(_rng.randf_range(0.35, 0.8), _rng.randf_range(1.0, 3.4), _rng.randf_range(0.3, 0.7)), obsidian if i % 3 != 0 else obsidian_light)
		shard.rotation.y = _rng.randf() * TAU
		shard.rotation.z = _rng.randf_range(-0.28, 0.28)
		if _rng.randf() < 0.28:
			_mesh(root, "box", Vector3(x, 0.5, z + 0.1), Vector3(0.05, 0.7, 0.03), ember)
	# Ash dunes and cracked basins between the shards.
	for i in 12:
		var x := _rng.randf_range(-26.0, 26.0)
		var z := _rng.randf_range(-208.0, -164.0)
		if Vector2(x + 4.0, z + 199.0).length() < 14.0 or absf(x + 4.0) < 3.2:
			continue
		var radius := _rng.randf_range(2.4, 4.8)
		_mesh(root, "cylinder", Vector3(x, 0.015, z), Vector3(radius, radius + 0.8, 0.035), ash)
		for j in 3:
			var angle := _rng.randf() * TAU
			var crack := _mesh(root, "box", Vector3(x + cos(angle) * radius * 0.5, 0.045, z + sin(angle) * radius * 0.5), Vector3(0.12, 0.02, _rng.randf_range(0.8, 2.0)), ember_deep)
			crack.rotation.y = angle

	# A toppled colossus: broken legs, a fallen torso and a crowned head.
	var fallen := Vector3(15.0, 0.0, -172.0)
	_mesh(root, "box", fallen + Vector3(-1.6, 0.35, 0.0), Vector3(1.1, 0.7, 1.4), obsidian)
	_mesh(root, "box", fallen + Vector3(1.9, 0.55, 0.4), Vector3(1.2, 0.9, 1.3), obsidian_light).rotation.y = 0.4
	var torso := _mesh(root, "cylinder", fallen + Vector3(0.2, 0.85, 0.1), Vector3(0.85, 1.15, 3.2), obsidian)
	torso.rotation.z = PI * 0.5 + 0.16
	torso.rotation.y = -0.5
	for i in 3:
		_mesh(root, "box", fallen + Vector3(-0.5 + 1.1 * float(i), 1.1, -0.55), Vector3(0.16, 0.16, 1.4), ember_deep).rotation.y = 0.35
	var head := _mesh(root, "sphere", fallen + Vector3(2.9, 0.85, 0.4), Vector3(0.7, 0.6, 0.65), obsidian_light)
	head.rotation.y = 0.8
	for i in 4:
		var angle := (float(i) - 1.5) * 0.4
		var spike := _mesh(root, "prism", fallen + Vector3(2.9 + sin(angle) * 0.35, 1.35, 0.4 - cos(angle) * 0.2), Vector3(0.12, 0.5, 0.12), crown_gold)
		spike.rotation.z = sin(angle) * 0.5
	_mesh(root, "sphere", fallen + Vector3(2.95, 0.95, 0.15), Vector3(0.08, 0.08, 0.05), ember)

	# Rib arches: the picked ribs of something older than the barrows.
	for arch_spot in [Vector3(-19.0, 0.0, -177.0), Vector3(9.0, 0.0, -188.0), Vector3(-21.0, 0.0, -203.0)]:
		var arch_base: Vector3 = arch_spot
		for side in [-1, 1]:
			for i in 4:
				var t := float(i) / 3.0
				var rib := _mesh(root, "cylinder", arch_base + Vector3(3.4 * float(side) * (1.0 - t * 0.55), 0.55 + t * 2.4, 0.0), Vector3(0.16 - t * 0.03, 0.3 - t * 0.04, 1.5 - t * 0.35), bone)
				rib.rotation.z = -1.05 * float(side) * (1.0 - t * 0.45)
			var leg := _mesh(root, "cylinder", arch_base + Vector3(3.5 * float(side), 1.1, 0.0), Vector3(0.3, 0.5, 2.2), bone)
			leg.rotation.z = 0.12 * float(side)
		_mesh(root, "sphere", arch_base + Vector3(0.0, 2.9, 0.0), Vector3(0.18, 0.16, 0.18), bone)

	# Ember vents and rivers of slow fire.
	for vent_spot in [Vector3(-12.0, 0.0, -167.0), Vector3(18.0, 0.0, -181.0), Vector3(-24.0, 0.0, -194.0), Vector3(11.0, 0.0, -207.0)]:
		var vent: Vector3 = vent_spot
		var cone := _mesh(root, "prism", vent + Vector3(0.0, 0.45, 0.0), Vector3(1.1, 1.0, 1.0), basalt)
		cone.rotation.x = PI
		_mesh(root, "sphere", vent + Vector3(0.0, 0.95, 0.0), Vector3(0.24, 0.16, 0.24), ember)
		_chimney_smoke(root, vent + Vector3(0.0, 1.2, 0.0))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.42, 0.14)
		light.light_energy = 1.0
		light.omni_range = 5.5
		light.position = vent + Vector3(0.0, 1.3, 0.0)
		root.add_child(light)

	# The Sovereign's arena: a ring of black spires around a cracked crown disc,
	# with a throne of fused swords at the far side.
	var arena := Vector3(-4.0, 0.0, -199.0)
	_mesh(root, "cylinder", arena + Vector3(0.0, 0.03, 0.0), Vector3(12.2, 13.2, 0.07), basalt)
	_mesh(root, "cylinder", arena + Vector3(0.0, 0.06, 0.0), Vector3(9.4, 10.2, 0.05), _mat(Color(0.12, 0.11, 0.12), 1.0))
	for i in 12:
		var angle := float(i) * TAU / 12.0
		var spot := arena + Vector3(cos(angle) * 10.8, 0.0, sin(angle) * 10.8)
		var spire := _mesh(root, "prism", spot + Vector3(0.0, 2.6, 0.0), Vector3(0.75, 5.2, 0.65), obsidian)
		spire.rotation.y = -angle
		spire.rotation.z = cos(angle) * 0.1
		_mesh(root, "box", spot + Vector3(0.0, 2.7, 0.34), Vector3(0.13, 1.8, 0.04), ember)
		_mesh(root, "prism", spot + Vector3(0.0, 5.4, 0.0), Vector3(0.3, 0.6, 0.3), crown_gold)
	for i in 4:
		var angle := float(i) * TAU / 4.0 + 0.35
		var brazier := arena + Vector3(cos(angle) * 7.4, 0.0, sin(angle) * 7.4)
		_mesh(root, "cylinder", brazier + Vector3(0.0, 0.55, 0.0), Vector3(0.2, 0.16, 1.1), charred)
		_mesh(root, "cylinder", brazier + Vector3(0.0, 1.2, 0.0), Vector3(0.36, 0.24, 0.26), basalt_light)
		_mesh(root, "sphere", brazier + Vector3(0.0, 1.36, 0.0), Vector3(0.26, 0.18, 0.26), ember)
		var flame_light := OmniLight3D.new()
		flame_light.light_color = Color(1.0, 0.45, 0.16)
		flame_light.light_energy = 1.15
		flame_light.omni_range = 5.0
		flame_light.position = brazier + Vector3(0.0, 1.7, 0.0)
		root.add_child(flame_light)
	# The throne: a fused fan of blades and a high obsidian back.
	var throne := arena + Vector3(0.0, 0.0, -6.6)
	_mesh(root, "box", throne + Vector3(0.0, 0.35, 0.0), Vector3(4.4, 0.7, 2.6), obsidian)
	_mesh(root, "box", throne + Vector3(0.0, 2.3, 1.0), Vector3(4.0, 4.2, 0.55), obsidian_light).rotation.x = -0.12
	for side in [-1, 1]:
		_mesh(root, "box", throne + Vector3(2.25 * float(side), 1.5, 0.0), Vector3(0.35, 2.6, 1.3), obsidian)
	for i in 9:
		var angle := (float(i) - 4.0) * 0.19
		var blade := _mesh(root, "box", throne + Vector3(sin(angle) * 1.7, 1.1 + cos(angle) * 0.9, -0.2), Vector3(0.09, 2.2, 0.22), crown_gold)
		blade.rotation.z = -angle * 0.6
		blade.rotation.x = -0.2
	_mesh(root, "sphere", throne + Vector3(0.0, 3.5, 0.7), Vector3(0.42, 0.36, 0.3), ember)
	for i in 18:
		var angle := _rng.randf() * TAU
		var ring_r := _rng.randf_range(4.0, 9.5)
		var bone_spot := arena + Vector3(cos(angle) * ring_r, 0.09, sin(angle) * ring_r)
		var bone_bar := _mesh(root, "box", bone_spot, Vector3(0.06, 0.06, _rng.randf_range(0.4, 1.0)), bone)
		bone_bar.rotation.y = _rng.randf() * TAU
	_firefly_swarm(root, arena + Vector3(0.0, 1.3, 0.0), 12, 7.0, Color(1.0, 0.48, 0.18))
	_firefly_swarm(root, Vector3(-17.0, 1.0, -182.0), 8, 6.0, Color(0.85, 0.42, 1.0))
	_firefly_swarm(root, Vector3(-4.0, 1.0, -180.0), 10, 7.0, Color(1.0, 0.55, 0.22))

	# Horizon-side spires so the far end of the land reads as a skyline, not a
	# wall of nothing.
	for side in [-1, 1]:
		for i in 7:
			var z := -164.0 - float(i) * 7.4
			var x := 29.0 * float(side) + _rng.randf_range(-1.5, 1.5)
			var spire := _mesh(root, "prism", Vector3(x, _rng.randf_range(2.0, 4.0), z), Vector3(_rng.randf_range(1.0, 2.0), _rng.randf_range(6.0, 12.0), _rng.randf_range(1.0, 1.8)), obsidian)
			spire.rotation.y = _rng.randf() * TAU
			spire.rotation.z = _rng.randf_range(-0.1, 0.1)

# ---------------------------------------------------------------------------
# Zone partitions: each land south of the town keeps its own border wall, so
# crossing from meadow to clearing to barrows always feels like stepping
# through a door. The town gate already seals Hearthmere; these two seal the
# rest: a living briar hedge before the Warden's clearing, and a charred stake
# palisade before the Ashen Barrows.
# ---------------------------------------------------------------------------

func _build_zone_partitions() -> void:
	var root := _group("ZonePartitions")
	_build_thorn_partition(root)
	_build_barrows_palissade(root)
	_build_crown_partition(root)

## A solid square pylon with its own collider, used to finish wall runs at map
## edges, gateways and corners so no wall simply stops in mid-air.
func _wall_post(parent: Node3D, position: Vector3, height: float, width: float, material: Material, cap_material: Material, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = position
	body.rotation.y = yaw
	parent.add_child(body)
	_mesh(body, "box", Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, width), material)
	_mesh(body, "box", Vector3(0.0, height + 0.09, 0.0), Vector3(width + 0.3, 0.18, width + 0.3), cap_material)
	_mesh(body, "box", Vector3(0.0, 0.16, 0.0), Vector3(width + 0.24, 0.32, width + 0.24), cap_material)
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, width)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(collision)

## A free-standing gate jamb that actually stops the hero, for thresholds where
## the road passes between two decorative posts.
func _gate_jamb(parent: Node3D, position: Vector3, size: Vector3, material: Material, cap_material: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = position
	parent.add_child(body)
	_mesh(body, "box", Vector3(0.0, size.y * 0.5, 0.0), size, material)
	_mesh(body, "box", Vector3(0.0, size.y + 0.12, 0.0), Vector3(size.x + 0.34, 0.24, size.z + 0.34), cap_material)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(collision)

## A solid charred timber wall with its own collider — like _make_wall but with
## a scorched cap instead of moss, since nothing green grows in the barrows.
func _charred_wall(parent: Node3D, center: Vector3, size: Vector3, material: Material, cap_material: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	_mesh(body, "box", center, size, material)
	_mesh(body, "box", center + Vector3(0.0, size.y * 0.5 + 0.06, 0.0), Vector3(size.x, 0.12, size.z + 0.2), cap_material)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = center
	body.add_child(collision)

## The briar hedge at z = -86: a thorn wall running the full width of the Reach
## with a single torch-lit stone arch where the road passes through.
func _build_thorn_partition(root: Node3D) -> void:
	var hedge := _mat(Color(0.15, 0.19, 0.11), 1.0)
	var hedge_light := _mat(Color(0.2, 0.25, 0.14), 1.0)
	var spike := _mat(Color(0.27, 0.33, 0.17), 0.98)
	var bark := _mat(Color(0.2, 0.15, 0.1), 1.0)
	var thorn := _mat(Color(0.26, 0.32, 0.16), 0.98)
	var moss := _mat(Color(0.22, 0.28, 0.16), 1.0)
	var wall_z := -86.0
	# Hedge runs x = -31..-7 and x = -1..31; the road passes at x = -4.
	_make_wall(root, Vector3(-19.0, 1.4, wall_z), Vector3(24.0, 2.8, 1.4), hedge, true)
	_make_wall(root, Vector3(15.0, 1.4, wall_z), Vector3(32.0, 2.8, 1.4), hedge, true)
	# Thorn spikes bristling along the top, with lighter hedge tufts.
	for i in 22:
		var x := -30.0 + float(i) * 2.8
		if absf(x + 4.0) < 5.0:
			continue
		var tuft := _mesh(root, "sphere", Vector3(x, 2.85 + _rng.randf_range(-0.1, 0.25), wall_z + _rng.randf_range(-0.3, 0.3)), Vector3(0.8, 0.5, 0.8), hedge_light)
		tuft.scale.y = 0.55
		for j in 3:
			var prong := _mesh(root, "prism", Vector3(x + _rng.randf_range(-0.9, 0.9), 3.1 + _rng.randf_range(0.0, 0.3), wall_z + _rng.randf_range(-0.5, 0.5)), Vector3(0.14, _rng.randf_range(0.5, 1.0), 0.14), spike)
			prong.rotation.z = _rng.randf_range(-0.35, 0.35)
			prong.rotation.x = _rng.randf_range(-0.35, 0.35)
		# The occasional dead tree entombed in the hedge line.
		if i % 5 == 2:
			_dead_tree(root, Vector3(x + 1.2, 0.0, wall_z + 1.6), _rng.randf_range(0.7, 1.0), bark, _mat(Color(0.19, 0.14, 0.1), 1.0), thorn)
	# The stone arch over the road gap.
	var stone := _mat(Color(0.36, 0.35, 0.31), 0.98)
	var stone_dark := _mat(Color(0.28, 0.27, 0.24), 1.0)
	var arch := Vector3(-4.0, 0.0, wall_z)
	for side in [-1, 1]:
		_gate_jamb(root, arch + Vector3(3.4 * float(side), 0.0, 0.0), Vector3(1.0, 4.0, 1.2), stone, stone_dark)
		var lantern := _mesh(root, "cylinder", arch + Vector3(3.4 * float(side), 3.2, 0.85), Vector3(0.05, 0.06, 0.9), _mat(Color(0.24, 0.18, 0.1), 0.95))
		lantern.rotation.x = 0.5
		var flame := _mesh(root, "sphere", arch + Vector3(3.4 * float(side), 3.35, 1.15), Vector3(0.14, 0.2, 0.14), _mat(Color(1.0, 0.66, 0.25), 0.3, 0.0, 2.0))
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.64, 0.28)
		light.light_energy = 1.0
		light.omni_range = 5.5
		light.position = arch + Vector3(3.4 * float(side), 3.5, 1.2)
		root.add_child(light)
	# Stone end-posts tie the hedge into the map edge instead of leaving a cut.
	for side in [-1, 1]:
		_wall_post(root, Vector3(30.4 * float(side), 0.0, wall_z), 3.6, 1.25, stone, stone_dark, PI * 0.25)
	# Briar buttresses break up the long hedge run and hide its seams.
	for x in [-27.0, -20.0, -12.0, 9.0, 17.0, 24.0]:
		_wall_post(root, Vector3(x, 0.0, wall_z), 3.05, 0.95, hedge, hedge_light, _rng.randf_range(-0.1, 0.1))
	var lintel := _mesh(root, "box", arch + Vector3(0.0, 4.35, 0.0), Vector3(8.0, 0.55, 1.3), stone_dark)
	lintel.rotation.z = 0.02
	_mesh(root, "box", arch + Vector3(0.0, 4.8, 0.0), Vector3(4.4, 0.8, 0.4), _mat(Color(0.44, 0.42, 0.36), 0.95))
	_signpost(root, "THE WARDEN'S CLEARING", Vector3(-1.2, 0.0, wall_z + 2.6), 0.3)

## The charred palisade at z = -111 completes the barrows threshold: stakes of
## burnt timber running out to both map edges, crowned with skull totems and
## ember cressets, leaving only the burning gateposts as a way through.
func _build_barrows_palissade(root: Node3D) -> void:
	var charred := _mat(Color(0.11, 0.085, 0.07), 1.0)
	var charred_light := _mat(Color(0.17, 0.13, 0.1), 1.0)
	var bone := _mat(Color(0.68, 0.64, 0.56), 0.95)
	var ember := _mat(Color(0.95, 0.42, 0.12), 0.3, 0.0, 2.0)
	var wall_z := -111.0
	# Stake wall segments run from the gateposts out to the side walls, so the
	# whole threshold reads as one continuous barrier.
	for segment in [[-30.4, -7.4], [-0.6, 30.4]]:
		var span: Array = segment
		var center_x := (float(span[0]) + float(span[1])) * 0.5
		var length := absf(float(span[1]) - float(span[0]))
		_charred_wall(root, Vector3(center_x, 1.5, wall_z), Vector3(length, 3.0, 0.9), charred, charred_light)
		# Crossbeam binding the stakes together.
		_mesh(root, "box", Vector3(center_x, 2.55, wall_z), Vector3(length + 0.4, 0.28, 1.1), charred_light)
		# Individual stake tips above the wall line.
		var count := int(length / 1.4)
		for i in count:
			var x := float(span[0]) + 0.7 + float(i) * 1.4
			var tip := _mesh(root, "prism", Vector3(x, 3.4, wall_z + _rng.randf_range(-0.08, 0.08)), Vector3(0.36, _rng.randf_range(0.5, 0.95), 0.36), charred)
			tip.rotation.y = _rng.randf_range(-0.1, 0.1)
		# Skull totems at the segment midpoints.
		var totem_x := center_x
		_mesh(root, "cylinder", Vector3(totem_x, 2.1, wall_z - 0.9), Vector3(0.09, 0.11, 4.2), charred)
		_mesh(root, "sphere", Vector3(totem_x, 4.4, wall_z - 0.9), Vector3(0.24, 0.2, 0.24), bone)
		_mesh(root, "box", Vector3(totem_x, 4.24, wall_z - 1.05), Vector3(0.2, 0.08, 0.1), bone)
		for eye_side in [-1, 1]:
			_mesh(root, "sphere", Vector3(totem_x + 0.09 * float(eye_side), 4.46, wall_z - 1.08), Vector3(0.045, 0.045, 0.03), ember)
		# Ember cressets flanking each totem.
		for side in [-1, 1]:
			var cresset_x := totem_x + 2.6 * float(side)
			if cresset_x < float(span[0]) + 1.0 or cresset_x > float(span[1]) - 1.0:
				continue
			_mesh(root, "cylinder", Vector3(cresset_x, 0.75, wall_z - 1.0), Vector3(0.07, 0.09, 1.5), charred_light)
			_mesh(root, "cylinder", Vector3(cresset_x, 1.6, wall_z - 1.0), Vector3(0.26, 0.2, 0.22), charred)
			_mesh(root, "sphere", Vector3(cresset_x, 1.78, wall_z - 1.0), Vector3(0.17, 0.12, 0.17), ember)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.5, 0.18)
			light.light_energy = 1.0
			light.omni_range = 5.0
			light.position = Vector3(cresset_x, 2.1, wall_z - 1.0)
			root.add_child(light)
	# Solid gate jambs under the burning gateposts, and capping posts at the
	# map edge so the stake wall has real corners.
	for side in [-1, 1]:
		_gate_jamb(root, Vector3(-4.0 + 3.4 * float(side), 0.0, wall_z), Vector3(0.85, 3.4, 0.85), charred, charred_light)
		_wall_post(root, Vector3(30.5 * float(side), 0.0, wall_z), 3.7, 1.1, charred, charred_light, PI * 0.25)
	# Bone charms strung beneath the gate lintel.
	for i in 5:
		_mesh(root, "box", Vector3(-4.0 + float(i - 2) * 0.55, 3.25 - float(i % 2) * 0.16, wall_z + 0.48), Vector3(0.06, 0.34, 0.04), bone)
	# A final row of grave stakes that leans out from the wall's foot.
	for i in 12:
		var x := -28.0 + float(i) * 5.0
		if absf(x + 4.0) < 4.6:
			continue
		var stake := _mesh(root, "prism", Vector3(x, 0.5, wall_z + 0.65), Vector3(0.2, _rng.randf_range(0.6, 1.1), 0.18), charred_light)
		stake.rotation.x = -0.22

## The threshold of the Hollow Crown at z = -157: a wall of black glass crowned
## with ember-lit spikes, broken only by the road gate. This replaces the old
## invisible far boundary, so the third land begins at a real doorway.
func _build_crown_partition(root: Node3D) -> void:
	var obsidian := _mat(Color(0.075, 0.07, 0.095), 0.78, 0.22)
	var obsidian_light := _mat(Color(0.15, 0.14, 0.18), 0.72, 0.18)
	var ember := _mat(Color(1.0, 0.44, 0.13), 0.55, 0.0, 2.2)
	var ember_deep := _mat(Color(0.8, 0.25, 0.07), 0.7, 0.0, 1.2)
	var crown_gold := _mat(Color(1.0, 0.7, 0.28), 0.4, 0.75, 1.0)
	var bone := _mat(Color(0.7, 0.66, 0.58), 0.95)
	var wall_z := HOLLOW_CROWN_THRESHOLD
	for span in [[-30.4, -7.6], [-0.4, 30.4]]:
		var pair: Array = span
		var center_x := (float(pair[0]) + float(pair[1])) * 0.5
		var length := absf(float(pair[1]) - float(pair[0]))
		_charred_wall(root, Vector3(center_x, 1.8, wall_z), Vector3(length, 3.6, 0.95), obsidian, obsidian_light)
		_mesh(root, "box", Vector3(center_x, 3.1, wall_z), Vector3(length + 0.4, 0.26, 1.15), obsidian_light)
		# A crown of black-glass spikes along the whole run.
		var count := int(length / 1.9)
		for i in count:
			var x := float(pair[0]) + 0.9 + float(i) * 1.9
			var height := 0.5 + 0.28 * float((i * 7) % 3)
			var spike := _mesh(root, "prism", Vector3(x, 3.75 + height * 0.5, wall_z), Vector3(0.42, height, 0.4), obsidian)
			spike.rotation.y = _rng.randf_range(-0.15, 0.15)
			if i % 2 == 0:
				_mesh(root, "box", Vector3(x, 3.8, wall_z + 0.2), Vector3(0.07, 0.5, 0.03), ember_deep)
		# Ember sconces every few paces.
		for i in 4:
			var x := float(pair[0]) + (float(length) / 4.0) * (float(i) + 0.5)
			_mesh(root, "cylinder", Vector3(x, 1.15, wall_z + 0.7), Vector3(0.06, 0.08, 0.8), obsidian_light)
			_mesh(root, "sphere", Vector3(x, 1.62, wall_z + 0.7), Vector3(0.16, 0.12, 0.16), ember)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.45, 0.16)
			light.light_energy = 0.9
			light.omni_range = 4.6
			light.position = Vector3(x, 1.8, wall_z + 0.7)
			root.add_child(light)
	# Gate: two tall black jambs, a crown lintel, and a real collider either side.
	var gate := Vector3(-4.0, 0.0, wall_z)
	for side in [-1, 1]:
		_gate_jamb(root, gate + Vector3(3.6 * float(side), 0.0, 0.0), Vector3(1.0, 5.6, 1.3), obsidian, obsidian_light)
		_mesh(root, "prism", gate + Vector3(3.6 * float(side), 6.05, 0.0), Vector3(0.5, 1.1, 0.5), crown_gold)
		var brazier := _mesh(root, "cylinder", gate + Vector3(3.6 * float(side), 1.5, 1.6), Vector3(0.3, 0.22, 0.7), obsidian_light)
		brazier.rotation.x = PI * 0.5
		_mesh(root, "sphere", gate + Vector3(3.6 * float(side), 1.95, 1.6), Vector3(0.24, 0.16, 0.24), ember)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.5, 0.18)
		light.light_energy = 1.25
		light.omni_range = 6.0
		light.position = gate + Vector3(3.6 * float(side), 2.2, 1.6)
		root.add_child(light)
	var lintel := _mesh(root, "box", gate + Vector3(0.0, 5.75, 0.0), Vector3(8.4, 0.6, 1.5), obsidian)
	lintel.rotation.z = 0.015
	_mesh(root, "box", gate + Vector3(0.0, 6.2, 0.0), Vector3(4.6, 0.8, 0.5), obsidian_light)
	for i in 5:
		var angle := (float(i) - 2.0) * 0.28
		var crest := _mesh(root, "prism", gate + Vector3(sin(angle) * 1.9, 6.75 + cos(angle) * 0.45, 0.0), Vector3(0.2, 0.7 + 0.22 * float(2 - absi(i - 2)), 0.2), crown_gold)
		crest.rotation.z = -angle * 0.5
	# Bone wind-chimes and the warning sign.
	for i in 7:
		_mesh(root, "box", gate + Vector3(-2.4 + float(i) * 0.8, 5.28 - float(i % 3) * 0.12, 0.5), Vector3(0.05, 0.4, 0.04), bone)
	_signpost(root, "THE HOLLOW CROWN", Vector3(-1.4, 0.0, wall_z + 3.2), 0.36)
	for side in [-1, 1]:
		_wall_post(root, Vector3(30.5 * float(side), 0.0, wall_z), 4.0, 1.2, obsidian, obsidian_light, PI * 0.25)

# ---------------------------------------------------------------------------
# Zone detail pass: a few props that belong to exactly one land — a scarecrow
# and hay in the field, foxfire stones in the Warden's clearing — so each
# environment keeps its own signature beyond its terrain color.
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# The horizon: the Reach is a single-path map, but empty space beyond the
# boundary walls reads as a broken world. These bands of scenery — woods,
# hills, a far lake, mountains on the skyline, a hamlet's hearth-smoke and a
# ruined watchtower — fill the unreachable surrounds so the world keeps going
# in the player's imagination. Nothing here is reachable; none of it collides.
# ---------------------------------------------------------------------------

func _build_horizon() -> void:
	var root := _group("Horizon")
	var grass := _mat(Color(0.19, 0.25, 0.15), 1.0)
	# The land continues past the walls: one wide ground sheet under everything,
	# stretched south to carry the eye beyond the Hollow Crown's far edge.
	_mesh(root, "box", Vector3(0.0, -0.08, -42.0), Vector3(220.0, 0.1, 390.0), grass)
	_build_horizon_woods(root)
	_build_horizon_hills(root)
	_build_horizon_mountains(root)
	_build_horizon_lake(root)
	_build_horizon_hamlet(root)
	_build_horizon_watchtower(root)
	_build_castle_keep(root)
	_build_farmlands(root)

func _horizon_band(rng: RandomNumberGenerator, count: int, x_min: float, x_max: float, z_min: float, z_max: float) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in count:
		spots.append(Vector3(rng.randf_range(x_min, x_max), 0.0, rng.randf_range(z_min, z_max)))
	return spots

## Landmarks that scenery must stand clear of, so the lake stays watery and
## the hamlet and watchtower keep their sightlines.
func _horizon_clear_of_landmark(spot: Vector3) -> bool:
	if Vector2(spot.x + 60.0, spot.z - 92.0).length() < 34.0:
		return true
	if Vector2(spot.x - 58.0, spot.z - 118.0).length() < 26.0:
		return true
	if Vector2(spot.x + 76.0, spot.z - 56.0).length() < 20.0:
		return true
	# The eastern castle ridge and its farmed valley keep their sightlines.
	if Vector2(spot.x - 72.0, spot.z + 18.0).length() < 34.0:
		return true
	if spot.x > 36.0 and spot.x < 63.0 and spot.z > -9.0 and spot.z < 30.0:
		return true
	# Playable pockets opened east (farmlands + castle causeway) and west
	# (the Whisperwood): backdrop woods and hills are pushed back beyond
	# their invisible boundary walls so they never grow inside the vault,
	# the fae ring or the tilled plots.
	if spot.x > 24.0 and spot.x < 110.0 and spot.z > -50.0 and spot.z < 47.0:
		return true
	if spot.x > -112.0 and spot.x < -24.0 and spot.z > -124.0 and spot.z < -38.0:
		return true
	return false

func _build_horizon_woods(root: Node3D) -> void:
	# Tree bands down both flanks and across the north, with a road corridor
	# kept clear north of the town gate so the way out reads as "the road goes
	# on" rather than "the trees begin here".
	var spots: Array[Vector3] = []
	spots.append_array(_horizon_band(_rng, 72, -126.0, -38.0, -215.0, 41.0))
	spots.append_array(_horizon_band(_rng, 72, 38.0, 126.0, -215.0, 41.0))
	spots.append_array(_horizon_band(_rng, 32, -104.0, 104.0, 46.0, 148.0))
	# A dark southern tree line closes the world beyond the crown gate.
	spots.append_array(_horizon_band(_rng, 20, -96.0, 96.0, -252.0, -220.0))
	for spot in spots:
		if spot.z > 40.0 and spot.z < 84.0 and absf(spot.x) < 4.5:
			continue
		if _horizon_clear_of_landmark(spot):
			continue
		_make_tree(root, spot, _rng.randf_range(0.9, 1.8))
	# A dirt road strip leading north into the trees from the town gate.
	var road := _mat(Color(0.34, 0.3, 0.22), 1.0)
	_mesh(root, "box", Vector3(0.0, 0.02, 44.0), Vector3(3.4, 0.05, 8.0), road)
	_mesh(root, "box", Vector3(0.6, 0.02, 52.0), Vector3(3.0, 0.05, 10.0), road).rotation.y = 0.06
	# A boundary signpost where the road leaves the playable Reach.
	_signpost(root, "THE NORTH ROAD", Vector3(2.6, 0.0, 39.0), -0.35)

func _build_horizon_hills(root: Node3D) -> void:
	var hill := _mat(Color(0.21, 0.27, 0.17), 1.0)
	var hill_dark := _mat(Color(0.17, 0.22, 0.14), 1.0)
	var spots: Array[Vector3] = []
	spots.append_array(_horizon_band(_rng, 16, -124.0, -52.0, -205.0, 30.0))
	spots.append_array(_horizon_band(_rng, 16, 52.0, 124.0, -205.0, 30.0))
	spots.append_array(_horizon_band(_rng, 5, -90.0, 90.0, 96.0, 142.0))
	spots.append_array(_horizon_band(_rng, 4, -76.0, 76.0, -248.0, -224.0))
	for spot in spots:
		if _horizon_clear_of_landmark(spot):
			continue
		var reach := _rng.randf_range(5.0, 9.5)
		var rise := _rng.randf_range(1.6, 3.4)
		# Sphere branch: radius = size.x, height = size.y * 2 — a flattened
		# dome with a darker turf crown on top.
		var dome := _mesh(root, "sphere", spot + Vector3(0.0, rise * 0.4, 0.0), Vector3(reach, rise, reach * 0.85), hill)
		var crown := _mesh(root, "sphere", spot + Vector3(0.0, rise * 1.05, 0.0), Vector3(reach * 0.72, rise * 0.6, reach * 0.6), hill_dark)
		if _rng.randf() < 0.7:
			_make_tree(root, spot + Vector3(_rng.randf_range(-1.5, 1.5), rise * 1.1, _rng.randf_range(-1.5, 1.5)), _rng.randf_range(0.8, 1.3))
	# Boulder scatter at the foot of the hills.
	var boulder := _mat(Color(0.4, 0.4, 0.37), 1.0)
	for i in 14:
		var spot := spots[_rng.randi_range(0, spots.size() - 1)] + Vector3(_rng.randf_range(-6.0, 6.0), 0.0, _rng.randf_range(-6.0, 6.0))
		if _horizon_clear_of_landmark(spot):
			continue
		var rock := _mesh(root, "sphere", spot + Vector3(0.0, 0.25, 0.0), Vector3.ONE * _rng.randf_range(0.7, 1.7), boulder)
		rock.scale.y = 0.7
		rock.rotation.y = _rng.randf() * TAU

func _build_horizon_mountains(root: Node3D) -> void:
	# A skyline ridge: big prisms on the far north edge and the far corners,
	# each wearing a snow cap, fog softening them into the dusk.
	var rock := _mat(Color(0.32, 0.32, 0.36), 1.0)
	var rock_far := _mat(Color(0.28, 0.29, 0.34), 1.0)
	var snow := _mat(Color(0.82, 0.85, 0.9), 1.0)
	var ridge: Array = []
	for i in 7:
		ridge.append({
			"pos": Vector3(-95.0 + 32.0 * float(i) + _rng.randf_range(-6.0, 6.0), 0.0, 146.0 + _rng.randf_range(-8.0, 8.0)),
			"w": _rng.randf_range(24.0, 38.0),
			"h": _rng.randf_range(18.0, 30.0),
		})
	ridge.append({"pos": Vector3(-96.0, 0.0, -150.0 + _rng.randf_range(-6.0, 6.0)), "w": 30.0, "h": 24.0})
	ridge.append({"pos": Vector3(96.0, 0.0, -150.0 + _rng.randf_range(-6.0, 6.0)), "w": 30.0, "h": 24.0})
	for entry in ridge:
		var peak: Dictionary = entry
		var position: Vector3 = peak["pos"]
		var width: float = peak["w"]
		var height: float = peak["h"]
		var material := rock_far if position.z > 100.0 else rock
		_mesh(root, "prism", position + Vector3(0.0, height * 0.35, 0.0), Vector3(width, height, width * 0.8), material)
		# Snow cap: a smaller white prism riding the summit.
		var cap := _mesh(root, "prism", position + Vector3(0.0, height * 0.78, 0.0), Vector3(width * 0.45, height * 0.34, width * 0.36), snow)
		cap.rotation.y = _rng.randf_range(-0.2, 0.2)
		# Foothill spurs so the ridge doesn't read as a picket fence.
		_mesh(root, "prism", position + Vector3(width * 0.55, height * 0.16, 2.0), Vector3(width * 0.6, height * 0.42, width * 0.5), material)

func _build_horizon_lake(root: Node3D) -> void:
	var water := _mat(Color(0.1, 0.22, 0.32), 0.22, 0.15, 0.0, SurfaceKit.KIND_WATER)
	var shore := _mat(Color(0.42, 0.38, 0.3), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var center := Vector3(-60.0, 0.0, 92.0)
	# _mesh cylinders take (top_radius, bottom_radius, height) — flat discs.
	var disc := _mesh(root, "cylinder", center + Vector3(0.0, 0.03, 0.0), Vector3(13.0, 13.0, 0.06), water)
	var bank := _mesh(root, "cylinder", center + Vector3(0.0, 0.015, 0.0), Vector3(14.5, 14.5, 0.05), shore)
	# Reeds around the waterline.
	var reed := _mat(Color(0.3, 0.4, 0.2), 1.0)
	for i in 16:
		var angle := _rng.randf() * TAU
		var reach := _rng.randf_range(13.6, 15.2)
		var spot := center + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		for j in 3:
			var blade := _mesh(root, "cylinder", spot + Vector3(_rng.randf_range(-0.3, 0.3), 0.35, _rng.randf_range(-0.3, 0.3)), Vector3(0.035, 0.05, 0.7), reed)
			blade.rotation.z = _rng.randf_range(-0.2, 0.2)
	# Foxfire wisps hover over the water at dusk.
	_firefly_swarm(root, center + Vector3(0.0, 1.1, 0.0), 8, 7.0, Color(0.5, 0.9, 0.85))

func _build_horizon_hamlet(root: Node3D) -> void:
	# A far hamlet in the northern woods: small houses around a well, windows
	# already lit against the dark, one shared lamp glow.
	var center := Vector3(58.0, 0.0, 118.0)
	var wall_colors := [Color(0.52, 0.46, 0.36), Color(0.46, 0.4, 0.32), Color(0.56, 0.5, 0.4)]
	var roof_colors := [Color(0.36, 0.2, 0.14), Color(0.3, 0.24, 0.2), Color(0.4, 0.28, 0.16)]
	var glow := _mat(Color(1.0, 0.74, 0.36), 0.4, 0.0, 1.5)
	var stone := _mat(Color(0.35, 0.34, 0.31), 0.98)
	for i in 5:
		var angle := float(i) * TAU / 5.0 + 0.4
		var spot := center + Vector3(cos(angle) * 7.0, 0.0, sin(angle) * 6.0)
		var yaw := -angle + 1.5708
		var size := Vector3(_rng.randf_range(2.6, 3.4), _rng.randf_range(1.8, 2.2), _rng.randf_range(2.2, 2.8))
		var wall_mat := _mat(wall_colors[i % 3], 0.96)
		var roof_mat := _mat(roof_colors[i % 3], 0.92)
		var house := Node3D.new()
		house.position = spot
		house.rotation.y = yaw
		root.add_child(house)
		_mesh(house, "box", Vector3(0.0, size.y * 0.5, 0.0), size, wall_mat)
		_mesh(house, "prism", Vector3(0.0, size.y + size.x * 0.22, 0.0), Vector3(size.z, size.x * 0.44, size.x), roof_mat).rotation.y = 1.5708
		# Two lit windows on the facing side.
		for side in [-1, 1]:
			_mesh(house, "box", Vector3(size.x * 0.32 * float(side), size.y * 0.55, size.z * 0.51), Vector3(0.4, 0.44, 0.05), glow)
		# Chimney with smoke wisps.
		_mesh(house, "box", Vector3(size.x * 0.3, size.y + 0.45, -size.z * 0.2), Vector3(0.3, 0.9, 0.3), stone)
	# A well at the hamlet's heart.
	_mesh(root, "cylinder", center + Vector3(0.0, 0.4, 0.0), Vector3(0.55, 0.6, 0.8), stone)
	_mesh(root, "prism", center + Vector3(0.0, 1.5, 0.0), Vector3(1.4, 0.7, 1.4), _mat(Color(0.3, 0.2, 0.12), 0.95))
	# One warm lamp light over the whole hamlet, like a hearth seen from far.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 1.4
	light.omni_range = 16.0
	light.position = center + Vector3(0.0, 3.2, 0.0)
	root.add_child(light)
	# Fenced paddocks beside the hamlet.
	var fence := _mat(Color(0.28, 0.19, 0.11), 0.95)
	for i in 6:
		_mesh(root, "box", center + Vector3(-6.0 + 2.2 * float(i), 0.4, -9.0), Vector3(0.12, 0.8, 0.12), fence)
	_mesh(root, "box", center + Vector3(-3.3, 0.62, -9.0), Vector3(11.0, 0.09, 0.09), fence)

func _build_horizon_watchtower(root: Node3D) -> void:
	# A ruined watchtower on the western rise: broken cylinder shell, a rubble
	# skirt, and the toppled upper ring lying beside it.
	var stone := _mat(Color(0.34, 0.33, 0.3), 0.98)
	var stone_dark := _mat(Color(0.26, 0.25, 0.23), 1.0)
	var moss := _mat(Color(0.24, 0.3, 0.19), 1.0)
	var center := Vector3(-76.0, 0.0, 56.0)
	var shell := _mesh(root, "cylinder", center + Vector3(0.0, 3.4, 0.0), Vector3(2.1, 2.4, 6.8), stone)
	shell.rotation.z = 0.05
	# The broken crown: uneven stumps of wall left standing.
	for i in 8:
		var angle := float(i) * TAU / 8.0
		if i % 3 == 0:
			continue
		var spot := center + Vector3(cos(angle) * 2.0, 6.8, sin(angle) * 2.0)
		var stump := _mesh(root, "box", spot, Vector3(0.5, _rng.randf_range(0.4, 1.1), 0.5), stone_dark)
		stump.rotation.y = -angle
	# The fallen ring, half-buried beside the tower.
	var fallen := _mesh(root, "cylinder", center + Vector3(4.6, 0.35, 1.8), Vector3(2.1, 2.1, 0.7), stone_dark)
	fallen.rotation.z = 1.45
	fallen.rotation.y = 0.5
	# Rubble skirt and a moss patch where the masonry failed.
	for i in 9:
		var angle := _rng.randf() * TAU
		var reach := _rng.randf_range(2.6, 4.4)
		var rock := _mesh(root, "sphere", center + Vector3(cos(angle) * reach, 0.2, sin(angle) * reach), Vector3.ONE * _rng.randf_range(0.3, 0.8), stone_dark)
		rock.scale.y = 0.6
		rock.rotation.y = _rng.randf() * TAU
	_mesh(root, "cylinder", center + Vector3(1.6, 0.04, -1.4), Vector3(1.3, 1.3, 0.08), moss)
	# A few pines crowding the ruin.
	for i in 3:
		_make_tree(root, center + Vector3(_rng.randf_range(-5.0, 5.0), 0.0, _rng.randf_range(-5.0, 5.0)), _rng.randf_range(1.1, 1.5))
	# A raven's roost light — cold and faint, marking the ruin at dusk.
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 0.7, 0.9)
	light.light_energy = 0.5
	light.omni_range = 7.0
	light.position = center + Vector3(0.0, 7.4, 0.0)
	root.add_child(light)

## A royal keep crowning the eastern ridge, facing Hearthmere across the
## farmed valley. Built entirely from primitives so it stays in the same
## storybook register as the town, but tall enough to anchor the whole skyline.
func _build_castle_keep(root: Node3D) -> void:
	var center := Vector3(72.0, 0.0, -18.0)
	var hill := _mat(Color(0.2, 0.27, 0.16), 1.0, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var hill_dark := _mat(Color(0.15, 0.21, 0.13), 1.0, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var stone := _mat(Color(0.58, 0.56, 0.52), 0.95, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var stone_warm := _mat(Color(0.66, 0.62, 0.54), 0.93, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var stone_dark := _mat(Color(0.42, 0.42, 0.4), 1.0, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var roof := _mat(Color(0.36, 0.16, 0.16), 0.86, 0.0, 0.0, SurfaceKit.KIND_SHINGLES)
	var roof_dark := _mat(Color(0.22, 0.15, 0.2), 0.88, 0.0, 0.0, SurfaceKit.KIND_SHINGLES)
	var gold := _mat(Color(0.9, 0.7, 0.28), 0.45, 0.55, 0.0, SurfaceKit.KIND_METAL)
	var banner := _mat(Color(0.68, 0.14, 0.13), 0.92, 0.0, 0.0, SurfaceKit.KIND_CLOTH)
	var window := _mat(Color(1.0, 0.76, 0.4), 0.45, 0.0, 1.25)
	var timber := _mat(Color(0.3, 0.2, 0.12), 0.95, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var iron := _mat(Color(0.18, 0.18, 0.2), 0.45, 0.65, 0.0, SurfaceKit.KIND_METAL)
	# The motte: a broad flat-topped hill with a darker turf crown.
	_mesh(root, "cylinder", center + Vector3(0.0, 2.2, 0.0), Vector3(17.5, 21.0, 4.4), hill)
	_mesh(root, "cylinder", center + Vector3(0.0, 4.45, 0.0), Vector3(13.5, 14.5, 0.5), hill_dark)
	for i in 10:
		var angle := float(i) * TAU / 10.0 + 0.3
		var reach := _rng.randf_range(16.0, 19.5)
		var spot := center + Vector3(cos(angle) * reach, 0.4, sin(angle) * reach)
		var rock := _mesh(root, "sphere", spot, Vector3.ONE * _rng.randf_range(0.8, 1.8), stone_dark)
		rock.scale.y = 0.65
		rock.rotation.y = _rng.randf() * TAU
	for spot in [
		center + Vector3(-16.0, 0.0, 12.0), center + Vector3(4.0, 0.0, 18.0),
		center + Vector3(16.0, 0.0, 8.0), center + Vector3(15.0, 0.0, -15.0),
	]:
		_make_tree(root, spot, _rng.randf_range(1.1, 1.6))

	var castle := Node3D.new()
	castle.name = "CastleKeep"
	castle.position = center + Vector3(0.0, 4.7, 0.0)
	root.add_child(castle)

	# Curtain wall and crenellations.
	var wall_h := 5.6
	var half := 11.0
	for side in [-1.0, 1.0]:
		_mesh(castle, "box", Vector3(0.0, wall_h * 0.5, half * side), Vector3(half * 2.0 + 2.2, wall_h, 1.25), stone)
		_mesh(castle, "box", Vector3(0.0, wall_h + 0.1, half * side), Vector3(half * 2.0 + 2.6, 0.45, 1.65), stone_warm)
		_mesh(castle, "box", Vector3(half * side, wall_h * 0.5, 0.0), Vector3(1.25, wall_h, half * 2.0 + 2.2), stone)
		_mesh(castle, "box", Vector3(half * side, wall_h + 0.1, 0.0), Vector3(1.65, 0.45, half * 2.0 + 2.6), stone_warm)
	for i in 15:
		var along := -half + 0.6 + float(i) * ((half * 2.0 - 1.2) / 14.0)
		for side in [-1.0, 1.0]:
			_mesh(castle, "box", Vector3(along, wall_h + 0.62, half * side), Vector3(0.75, 0.75, 0.42), stone)
			_mesh(castle, "box", Vector3(half * side, wall_h + 0.62, along), Vector3(0.42, 0.75, 0.75), stone)

	# Corner towers with tall conical roofs, pennants and archer windows.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tower_pos := Vector3(half * sx, 0.0, half * sz)
			_mesh(castle, "cylinder", tower_pos + Vector3(0.0, 5.2, 0.0), Vector3(2.3, 2.7, 10.4), stone)
			_mesh(castle, "cylinder", tower_pos + Vector3(0.0, 10.55, 0.0), Vector3(2.65, 2.65, 0.5), stone_warm)
			var cone := _mesh(castle, "cylinder", tower_pos + Vector3(0.0, 13.1, 0.0), Vector3(0.04, 2.85, 5.2), roof)
			cone.rotation.y = 0.4
			_mesh(castle, "cylinder", tower_pos + Vector3(0.0, 15.9, 0.0), Vector3(0.035, 0.045, 1.6), iron)
			var flag := _mesh(castle, "box", tower_pos + Vector3(0.5, 16.35, 0.0), Vector3(0.95, 0.55, 0.045), banner)
			flag.rotation.y = 0.2
			for k in 3:
				_mesh(castle, "box", tower_pos + Vector3(-1.9, 7.2 + 1.6 * float(k), 0.0), Vector3(0.3, 0.72, 0.18), window)

	# Gatehouse on the west face, turned toward the town.
	for side in [-1.0, 1.0]:
		var gate_tower := Vector3(-half - 0.4, 0.0, 3.4 * side)
		_mesh(castle, "cylinder", gate_tower + Vector3(0.0, 4.9, 0.0), Vector3(2.1, 2.4, 9.8), stone)
		_mesh(castle, "cylinder", gate_tower + Vector3(0.0, 9.95, 0.0), Vector3(2.4, 2.4, 0.45), stone_warm)
		_mesh(castle, "cylinder", gate_tower + Vector3(0.0, 12.2, 0.0), Vector3(0.04, 2.55, 4.5), roof_dark)
		_mesh(castle, "cylinder", gate_tower + Vector3(0.0, 14.6, 0.0), Vector3(0.03, 0.04, 1.2), iron)
		# Hanging banners either side of the gate.
		_mesh(castle, "box", gate_tower + Vector3(-2.15, 4.7, 0.0), Vector3(0.08, 2.2, 0.9), banner)
		_mesh(castle, "box", gate_tower + Vector3(-2.15, 3.5, 0.0), Vector3(0.1, 0.16, 1.0), gold)
		_mesh(castle, "box", gate_tower + Vector3(-2.17, 4.9, 0.0), Vector3(0.05, 0.6, 0.5), gold)
	# Open gate arch: two solid piers, a lintel and a raised portcullis so the
	# hero can march from the causeway straight into the castle courtyard.
	for side in [-1.0, 1.0]:
		_mesh(castle, "box", Vector3(-half - 0.3, 3.2, 1.85 * side), Vector3(3.6, 6.4, 1.3), stone)
		_mesh(castle, "box", Vector3(-half - 0.3, 0.34, 1.85 * side), Vector3(3.9, 0.68, 1.62), stone_dark)
	_mesh(castle, "box", Vector3(-half - 0.3, 4.7, 0.0), Vector3(3.6, 3.4, 2.4), stone)
	_mesh(castle, "box", Vector3(-half - 0.3, 6.42, 1.85), Vector3(3.8, 0.36, 1.5), stone_warm)
	_mesh(castle, "box", Vector3(-half - 0.3, 6.42, -1.85), Vector3(3.8, 0.36, 1.5), stone_warm)
	# Dark arch soffit and raised iron portcullis teeth.
	_mesh(castle, "box", Vector3(-half - 0.3, 3.02, 0.0), Vector3(2.2, 0.08, 2.4), _mat(Color(0.08, 0.07, 0.08), 1.0, 0.0, 0.0, SurfaceKit.KIND_ROCK))
	for side in [-1.0, 1.0]:
		_mesh(castle, "box", Vector3(-half - 0.3, 3.05, 1.26 * side), Vector3(3.6, 6.3, 0.12), stone_dark)
	for i in 5:
		_mesh(castle, "box", Vector3(-half - 0.62, 3.3, -0.8 + 0.4 * float(i)), Vector3(0.1, 0.5, 0.1), iron)
	_mesh(castle, "box", Vector3(-half - 0.62, 3.5, 0.0), Vector3(0.12, 0.1, 2.3), iron)
	# Raised timber gate leaves folded back against the piers.
	for side in [-1.0, 1.0]:
		_mesh(castle, "box", Vector3(-half - 1.95, 2.1, 1.15 * side), Vector3(0.16, 2.8, 0.55), timber)
	_mesh(castle, "box", Vector3(-half - 0.3, 6.55, 0.0), Vector3(3.9, 0.4, 5.4), stone_warm)
	for i in 5:
		_mesh(castle, "box", Vector3(-half - 0.3, 6.95, -2.0 + 1.0 * float(i)), Vector3(0.62, 0.62, 0.55), stone)
	# Gate lanterns outside the arch and a warm braizer pair inside the court.
	for side in [-1.0, 1.0]:
		var lamp_pos := Vector3(-half - 2.25, 4.6, 2.3 * side)
		_mesh(castle, "box", lamp_pos, Vector3(0.34, 0.5, 0.34), window)
		_mesh(castle, "box", lamp_pos + Vector3(0.0, 0.32, 0.0), Vector3(0.5, 0.12, 0.5), iron)
		var court_brazier := Vector3(-half + 2.2, 0.0, 2.6 * side)
		_mesh(castle, "cylinder", court_brazier + Vector3(0.0, 0.75, 0.0), Vector3(0.12, 0.2, 1.5), iron)
		_mesh(castle, "cylinder", court_brazier + Vector3(0.0, 1.56, 0.0), Vector3(0.42, 0.26, 0.26), iron)
		var court_flame := _mesh(castle, "sphere", court_brazier + Vector3(0.0, 1.78, 0.0), Vector3(0.24, 0.28, 0.24), window)
		court_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var court_light := OmniLight3D.new()
		court_light.light_color = Color(1.0, 0.66, 0.34)
		court_light.light_energy = 1.6
		court_light.omni_range = 9.0
		court_light.position = center + court_brazier + Vector3(0.0, 2.1, 0.0)
		root.add_child(court_light)
	# Banners hanging on the courtyard-facing keep wall.
	for side in [-1.0, 1.0]:
		_mesh(castle, "box", Vector3(-2.56, 8.2, 2.2 * side + 0.0), Vector3(0.08, 3.2, 1.1), banner)
		_mesh(castle, "box", Vector3(-2.6, 9.9, 2.2 * side + 0.0), Vector3(0.12, 0.22, 1.3), gold)
		_mesh(castle, "box", Vector3(-2.62, 7.6, 2.2 * side + 0.0), Vector3(0.05, 1.0, 0.32), gold)
	# Courtyard paving and a stone well-head.
	var court_stone := _mat(Color(0.44, 0.42, 0.38), 0.96, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	_mesh(castle, "box", Vector3(-1.6, -0.055, 0.0), Vector3(18.6, 0.18, 20.0), court_stone)
	_mesh(castle, "cylinder", Vector3(-5.2, 0.52, -4.8), Vector3(0.92, 1.02, 0.9), court_stone)
	_mesh(castle, "cylinder", Vector3(-5.2, 0.98, -4.8), Vector3(0.74, 0.74, 0.06), _mat(Color(0.16, 0.3, 0.36), 0.15, 0.1, 0.0, SurfaceKit.KIND_WATER))
	_mesh(castle, "cylinder", Vector3(-5.2, 1.38, -4.8), Vector3(0.07, 0.09, 1.8), timber)
	_mesh(castle, "box", Vector3(-5.2, 2.2, -4.8), Vector3(1.9, 0.12, 0.12), timber)

	# Solid colliders for the causeway, motte top, curtain walls, towers and keep.
	# The ramp matches the visual slab exactly so the climb feels like a road.
	_solid_box(root, Vector3(47.3, 2.14, -18.0), Vector3(11.5, 0.55, 4.8), 0.391)
	_solid_box(root, Vector3(56.0, 4.38, -18.0), Vector3(7.6, 0.52, 4.8))
	# Motte top plateau (top surface at y = 4.70, flush with the courtyard).
	_solid_cylinder(root, Vector3(center.x, 4.45, center.z), 20.7, 0.5)
	# Curtain walls and battlements.
	var cy := center.y + 4.7
	_solid_box(root, Vector3(center.x, cy + wall_h * 0.5, center.z + half), Vector3(half * 2.0 + 2.2, wall_h, 1.25))
	_solid_box(root, Vector3(center.x, cy + wall_h * 0.5, center.z - half), Vector3(half * 2.0 + 2.2, wall_h, 1.25))
	_solid_box(root, Vector3(center.x + half, cy + wall_h * 0.5, center.z), Vector3(1.25, wall_h, half * 2.0 + 2.2))
	_solid_box(root, Vector3(center.x - half, cy + wall_h * 0.5, center.z), Vector3(1.25, wall_h, half * 2.0 + 2.2))
	# Corner towers.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_solid_cylinder(root, Vector3(center.x + half * sx, cy + 5.2, center.z + half * sz), 2.6, 10.4)
	# Gatehouse towers, piers and lintel (leaving a 2.4 m archway).
	for side in [-1.0, 1.0]:
		_solid_cylinder(root, Vector3(center.x - half - 0.4, cy + 4.9, center.z + 3.4 * side), 2.25, 9.8)
		_solid_box(root, Vector3(center.x - half - 0.3, cy + 3.2, center.z + 1.85 * side), Vector3(3.6, 6.4, 1.3))
	_solid_box(root, Vector3(center.x - half - 0.3, cy + 4.7, center.z), Vector3(3.6, 3.4, 2.4))
	# Central keep block.
	_solid_box(root, Vector3(center.x + 1.8, cy + 6.7, center.z), Vector3(8.6, 13.4, 8.6))
	_solid_box(root, Vector3(center.x + 1.8, cy + 0.7, center.z), Vector3(9.3, 1.4, 9.3))

	# Central keep: massive square block, upper hall, corner turrets and spire.
	var kp := Vector3(1.8, 0.0, 0.0)
	_mesh(castle, "box", kp + Vector3(0.0, 6.7, 0.0), Vector3(8.6, 13.4, 8.6), stone)
	_mesh(castle, "box", kp + Vector3(0.0, 0.7, 0.0), Vector3(9.3, 1.4, 9.3), stone_dark)
	_mesh(castle, "box", kp + Vector3(0.0, 13.55, 0.0), Vector3(9.2, 0.5, 9.2), stone_warm)
	_mesh(castle, "box", kp + Vector3(0.0, 15.6, 0.0), Vector3(6.6, 4.4, 6.6), stone_warm)
	_mesh(castle, "box", kp + Vector3(0.0, 17.95, 0.0), Vector3(7.1, 0.5, 7.1), stone)
	for i in 6:
		var off := -2.7 + 1.08 * float(i)
		for side in [-1.0, 1.0]:
			_mesh(castle, "box", kp + Vector3(off, 18.5, 3.15 * side), Vector3(0.55, 0.75, 0.36), stone)
			_mesh(castle, "box", kp + Vector3(3.15 * side, 18.5, off), Vector3(0.36, 0.75, 0.55), stone)
	# Four corner turrets hugging the keep.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tpos := kp + Vector3(3.75 * sx, 0.0, 3.75 * sz)
			_mesh(castle, "cylinder", tpos + Vector3(0.0, 7.8, 0.0), Vector3(1.25, 1.5, 15.6), stone)
			_mesh(castle, "cylinder", tpos + Vector3(0.0, 15.8, 0.0), Vector3(1.55, 1.55, 0.4), stone_warm)
			_mesh(castle, "cylinder", tpos + Vector3(0.0, 18.1, 0.0), Vector3(0.04, 1.6, 4.2), roof)
			_mesh(castle, "box", tpos + Vector3(0.0, 11.4, -1.55 if sz < 0.0 else 1.55), Vector3(0.34, 1.2, 0.16), window)
	# The great spire over the keep.
	_mesh(castle, "cylinder", kp + Vector3(0.0, 22.0, 0.0), Vector3(0.05, 2.8, 8.6), roof_dark)
	_mesh(castle, "sphere", kp + Vector3(0.0, 26.45, 0.0), Vector3(0.34, 0.38, 0.34), gold)
	_mesh(castle, "cylinder", kp + Vector3(0.0, 27.3, 0.0), Vector3(0.04, 0.05, 1.6), iron)
	_mesh(castle, "box", kp + Vector3(0.62, 27.75, 0.0), Vector3(1.25, 0.7, 0.05), banner)
	_mesh(castle, "box", kp + Vector3(0.62, 27.48, 0.0), Vector3(1.3, 0.12, 0.07), gold)
	# Tall lit windows on the keep's west and south faces.
	for row in 2:
		for col in 3:
			var wy := 5.4 + 4.6 * float(row)
			var wz := -2.2 + 2.2 * float(col)
			_mesh(castle, "box", kp + Vector3(-4.36, wy, wz), Vector3(0.16, 2.0, 0.8), window)
			_mesh(castle, "box", kp + Vector3(-4.42, wy, wz), Vector3(0.1, 2.2, 1.0), stone_dark)
			_mesh(castle, "box", kp + Vector3(-2.2 + 2.2 * float(col), wy, 4.36), Vector3(0.8, 2.0, 0.16), window)

	# A stone causeway climbs from the farm lane to a flat bridge across the
	# motte crown, ending right at the gatehouse threshold. The ramp itself
	# sits clear of the hill so its full run is visible from the town.
	var ramp_angle := 0.391
	var ramp := _mesh(root, "box", Vector3(47.3, 2.14, -18.0), Vector3(11.5, 0.55, 4.8), stone_warm)
	ramp.rotation.z = ramp_angle
	# Viaduct piers carry the ramp up the slope.
	for k in 3:
		var pil_x := 44.0 + float(k) * 3.0
		var pil_top := 0.05 + (pil_x - 42.0) * (4.37 / 10.6)
		for side in [-1.0, 1.0]:
			_mesh(root, "box", Vector3(pil_x, pil_top * 0.5, -18.0 + 2.05 * side), Vector3(0.85, pil_top, 0.6), stone_dark)
	# Low parapets flank the ramp and the bridge deck.
	for side in [-1.0, 1.0]:
		var rail := _mesh(root, "box", Vector3(47.2, 2.49, -18.0 + 2.28 * side), Vector3(11.5, 0.72, 0.28), stone)
		rail.rotation.z = ramp_angle
		_mesh(root, "box", Vector3(56.0, 4.95, -18.0 + 2.3 * side), Vector3(7.6, 0.65, 0.28), stone)
	# Flat bridge deck spanning the motte crown to the gatehouse.
	_mesh(root, "box", Vector3(56.0, 4.38, -18.0), Vector3(7.6, 0.52, 4.8), stone_warm)
	# Lanterns climb the ramp and line the bridge deck.
	for side in [-1.0, 1.0]:
		for px in [43.6, 47.0, 50.4]:
			var base_y: float = 0.05 + (px - 42.0) * (4.37 / 10.6)
			var post := _mesh(root, "box", Vector3(px, base_y + 0.75, -18.0 + 2.28 * side), Vector3(0.24, 1.1, 0.24), stone_dark)
			post.rotation.z = ramp_angle
			_mesh(root, "sphere", Vector3(px, base_y + 1.42, -18.0 + 2.28 * side), Vector3(0.17, 0.17, 0.17), _mat(Color(1.0, 0.62, 0.24), 0.4, 0.0, 1.5))
		for px in [54.2, 57.6]:
			_mesh(root, "box", Vector3(px, 5.25, -18.0 + 2.3 * side), Vector3(0.24, 0.9, 0.24), stone_dark)
			_mesh(root, "sphere", Vector3(px, 5.82, -18.0 + 2.3 * side), Vector3(0.17, 0.17, 0.17), _mat(Color(1.0, 0.62, 0.24), 0.4, 0.0, 1.5))

	# Warm gate glow and a cool sheen on the great spire.
	var gate_light := OmniLight3D.new()
	gate_light.light_color = Color(1.0, 0.68, 0.36)
	gate_light.light_energy = 2.0
	gate_light.omni_range = 18.0
	gate_light.position = center + Vector3(-15.0, 8.2, 0.0)
	root.add_child(gate_light)
	var spire_light := OmniLight3D.new()
	spire_light.light_color = Color(0.72, 0.82, 1.0)
	spire_light.light_energy = 0.9
	spire_light.omni_range = 20.0
	spire_light.position = center + Vector3(1.8, 20.0, 0.0)
	root.add_child(spire_light)

## Farmed valley east of the town wall: tilled grain strips, fenced paddocks
## with sheep, a red barn with a silo and haystacks, a spinning windmill, and
## a farm lane tying it all to Hearthmere's east verge.
func _build_farmlands(root: Node3D) -> void:
	var soil_dark := _mat(Color(0.23, 0.16, 0.1), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var wheat := _mat(Color(0.72, 0.58, 0.24), 0.96, 0.0, 0.0, SurfaceKit.KIND_HAY)
	var wheat_light := _mat(Color(0.84, 0.7, 0.32), 0.94, 0.0, 0.0, SurfaceKit.KIND_HAY)
	var barley := _mat(Color(0.5, 0.55, 0.24), 0.96, 0.0, 0.0, SurfaceKit.KIND_HAY)
	var cabbage := _mat(Color(0.28, 0.45, 0.2), 0.98, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var wood := _mat(Color(0.33, 0.23, 0.13), 0.96, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var wood_dark := _mat(Color(0.24, 0.16, 0.09), 0.98, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var barn_red := _mat(Color(0.46, 0.2, 0.15), 0.93, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var barn_roof := _mat(Color(0.25, 0.22, 0.21), 0.9, 0.0, 0.0, SurfaceKit.KIND_SHINGLES)
	var stone := _mat(Color(0.5, 0.48, 0.43), 0.97, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var stone_dark := _mat(Color(0.36, 0.35, 0.32), 1.0, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var wool := _mat(Color(0.86, 0.82, 0.7), 0.95, 0.0, 0.0, SurfaceKit.KIND_FUR)
	var hay := _mat(Color(0.74, 0.6, 0.28), 1.0, 0.0, 0.0, SurfaceKit.KIND_HAY)
	var hay_dark := _mat(Color(0.6, 0.46, 0.2), 1.0, 0.0, 0.0, SurfaceKit.KIND_HAY)
	var road := _mat(Color(0.38, 0.33, 0.24), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var glow := _mat(Color(1.0, 0.74, 0.36), 0.4, 0.0, 1.35)

	# Farm lane linking the town verge with the fields and farmstead.
	_mesh(root, "box", Vector3(42.0, 0.02, 9.0), Vector3(15.0, 0.05, 2.2), road)
	_mesh(root, "box", Vector3(50.0, 0.02, 13.0), Vector3(2.0, 0.05, 12.0), road)
	_mesh(root, "box", Vector3(54.0, 0.02, 21.5), Vector3(10.0, 0.05, 2.0), road)

	# Raised grain strips with pale seed heads.
	var plots := [
		{"center": Vector3(43.0, 0.0, 0.5), "size": Vector2(9.5, 6.0), "crop": wheat, "tip": wheat_light},
		{"center": Vector3(43.0, 0.0, 15.25), "size": Vector2(9.5, 7.5), "crop": barley, "tip": wheat_light},
		{"center": Vector3(43.0, 0.0, 24.5), "size": Vector2(9.5, 5.0), "crop": wheat, "tip": wheat_light},
	]
	for index in plots.size():
		var plot: Dictionary = plots[index]
		var pc: Vector3 = plot["center"]
		var psize: Vector2 = plot["size"]
		_mesh(root, "box", pc + Vector3(0.0, 0.06, 0.0), Vector3(psize.x, 0.14, psize.y), soil_dark)
		var rows := maxi(2, int(psize.y / 0.9))
		for r in rows:
			var rz := pc.z - psize.y * 0.5 + 0.55 + float(r) * ((psize.y - 1.1) / maxf(float(rows - 1), 1.0))
			var row := _mesh(root, "box", Vector3(pc.x, 0.3, rz), Vector3(psize.x - 1.0, 0.34, 0.34), plot["crop"])
			row.rotation.y = sin(float(r) * 1.7 + float(index)) * 0.012
			for k in 3:
				var hx := pc.x - (psize.x - 2.0) * 0.5 + float(k) * ((psize.x - 2.0) / 2.0)
				_mesh(root, "prism", Vector3(hx, 0.54, rz), Vector3(0.5, 0.26, 0.3), plot["tip"])
	# A small cabbage patch beside the lane.
	for row in 4:
		for col in 5:
			var pos := Vector3(47.2 + 0.2 * float(col), 0.2, 13.2 + 0.72 * float(row))
			_mesh(root, "sphere", pos, Vector3(0.2, 0.16, 0.2), cabbage)
	# Fences along the west and south edges of the grain strips.
	for fz in [0.0, 6.0, 15.25, 21.0]:
		_make_fence(root, Vector3(37.5, 0.0, fz), PI * 0.5)
	for fx in [41.5, 47.5]:
		_make_fence(root, Vector3(fx, 0.0, -3.0), 0.0)

	# Fenced paddock with a handful of sheep (x 52..60, z 10.5..18.5).
	_make_fence(root, Vector3(52.0, 0.0, 14.5), PI * 0.5)
	_make_fence(root, Vector3(60.0, 0.0, 14.5), PI * 0.5)
	_make_fence(root, Vector3(56.0, 0.0, 10.5), 0.0)
	_make_fence(root, Vector3(56.0, 0.0, 18.5), 0.0)
	for spot in [
		Vector3(54.0, 0.0, 13.2), Vector3(56.6, 0.0, 15.6),
		Vector3(55.2, 0.0, 17.0), Vector3(58.2, 0.0, 12.8),
	]:
		var sheep := Node3D.new()
		sheep.position = spot
		sheep.rotation.y = _rng.randf() * TAU
		root.add_child(sheep)
		_mesh(sheep, "sphere", Vector3(0.0, 0.56, 0.0), Vector3(0.48, 0.4, 0.62), wool)
		_mesh(sheep, "sphere", Vector3(0.0, 0.64, -0.62), Vector3(0.22, 0.2, 0.24), wood_dark)
		for lx in [-0.24, 0.24]:
			for lz in [-0.3, 0.3]:
				_mesh(sheep, "box", Vector3(lx, 0.2, lz), Vector3(0.1, 0.4, 0.1), wood_dark)

	# The red barn with a gabled roof, big doors, hayloft and a silo.
	var barn := Node3D.new()
	barn.name = "Barn"
	barn.position = Vector3(56.0, 0.0, 24.4)
	barn.rotation.y = -0.06
	root.add_child(barn)
	_mesh(barn, "box", Vector3(0.0, 2.1, 0.0), Vector3(7.0, 4.2, 5.2), barn_red)
	_mesh(barn, "box", Vector3(0.0, 0.45, 0.0), Vector3(7.25, 0.9, 5.45), stone_dark)
	_mesh(barn, "prism", Vector3(0.0, 5.5, 0.0), Vector3(5.8, 2.6, 7.6), barn_roof).rotation.y = PI * 0.5
	_mesh(barn, "box", Vector3(0.0, 4.22, 0.0), Vector3(7.1, 0.16, 5.3), wood_dark)
	_mesh(barn, "box", Vector3(-3.53, 1.45, 0.0), Vector3(0.12, 2.9, 2.5), wood_dark)
	# White cross-braces on the barn doors.
	var trim := _mat(Color(0.82, 0.78, 0.68), 0.95)
	_mesh(barn, "box", Vector3(-3.61, 1.45, 0.0), Vector3(0.08, 0.16, 2.5), trim)
	_mesh(barn, "box", Vector3(-3.61, 2.55, 0.0), Vector3(0.08, 0.5, 0.12), trim)
	_mesh(barn, "box", Vector3(-3.61, 1.45, -0.64), Vector3(0.08, 2.65, 0.12), trim).rotation.x = 0.5
	_mesh(barn, "box", Vector3(-3.61, 1.45, 0.64), Vector3(0.08, 2.65, 0.12), trim).rotation.x = -0.5
	# Hayloft door and loose hay at the gable.
	_mesh(barn, "box", Vector3(-3.5, 4.4, 0.0), Vector3(0.12, 1.1, 1.1), wood_dark)
	_mesh(barn, "box", Vector3(-3.62, 4.02, 0.0), Vector3(0.14, 0.26, 0.86), hay)
	for side in [-1.0, 1.0]:
		_mesh(barn, "box", Vector3(-3.53, 2.6, 1.75 * side), Vector3(0.12, 0.7, 0.6), glow)
	# Silo standing beside the barn.
	_mesh(barn, "cylinder", Vector3(4.55, 2.9, -0.9), Vector3(1.05, 1.15, 5.8), stone)
	_mesh(barn, "cylinder", Vector3(4.55, 5.8, -0.9), Vector3(1.18, 1.18, 0.3), wood_dark)
	_mesh(barn, "sphere", Vector3(4.55, 6.3, -0.9), Vector3(1.12, 0.8, 1.12), barn_roof)

	# Haystacks around the barnyard.
	for spot in [Vector3(50.7, 0.0, 26.4), Vector3(50.2, 0.0, 22.6), Vector3(60.4, 0.0, 22.2)]:
		_mesh(root, "cylinder", spot + Vector3(0.0, 0.65, 0.0), Vector3(1.15, 1.35, 1.3), hay)
		_mesh(root, "cylinder", spot + Vector3(0.0, 1.75, 0.0), Vector3(0.06, 1.2, 1.3), hay_dark)
	# Scarecrow keeping watch over the barley.
	var scare := Vector3(42.6, 0.0, 15.2)
	_mesh(root, "cylinder", scare + Vector3(0.0, 1.05, 0.0), Vector3(0.06, 0.08, 2.1), wood)
	var crossarm := _mesh(root, "cylinder", scare + Vector3(0.0, 1.55, 0.0), Vector3(0.05, 0.06, 1.5), wood)
	crossarm.rotation.z = PI * 0.5
	_mesh(root, "box", scare + Vector3(0.0, 1.4, 0.0), Vector3(0.55, 0.8, 0.3), barn_red)
	_mesh(root, "sphere", scare + Vector3(0.0, 2.0, 0.0), Vector3(0.16, 0.16, 0.16), hay)
	_mesh(root, "cylinder", scare + Vector3(0.0, 2.26, 0.0), Vector3(0.3, 0.34, 0.06), wood_dark)
	_mesh(root, "cylinder", scare + Vector3(0.0, 2.12, 0.0), Vector3(0.5, 0.55, 0.03), wood_dark)
	for side in [-1.0, 1.0]:
		_mesh(root, "sphere", scare + Vector3(0.72 * side, 1.55, 0.0), Vector3(0.1, 0.08, 0.1), hay)

	# The windmill: tapered stone tower with a turning four-sail hub.
	var mill := Node3D.new()
	mill.name = "Windmill"
	mill.position = Vector3(57.5, 0.0, -1.5)
	root.add_child(mill)
	_mesh(mill, "cylinder", Vector3(0.0, 1.2, 0.0), Vector3(2.1, 2.6, 2.4), stone_dark)
	_mesh(mill, "cylinder", Vector3(0.0, 5.2, 0.0), Vector3(1.15, 1.85, 6.4), stone)
	_mesh(mill, "cylinder", Vector3(0.0, 8.55, 0.0), Vector3(1.5, 1.5, 0.5), wood_dark)
	_mesh(mill, "cylinder", Vector3(0.0, 9.9, 0.0), Vector3(0.05, 1.55, 2.4), barn_roof)
	_mesh(mill, "box", Vector3(-2.2, 1.15, 0.0), Vector3(0.14, 1.9, 1.0), wood_dark)
	_mesh(mill, "box", Vector3(-1.62, 5.4, 0.0), Vector3(0.14, 0.85, 0.65), glow)
	var hub := Node3D.new()
	hub.position = Vector3(-2.15, 7.4, 0.0)
	hub.rotation.x = 0.4
	mill.add_child(hub)
	var axle := _mesh(hub, "cylinder", Vector3.ZERO, Vector3(0.3, 0.36, 0.55), wood_dark)
	axle.rotation.z = PI * 0.5
	var cloth := _mat(Color(0.86, 0.82, 0.7), 0.95)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.x = float(i) * PI * 0.5
		hub.add_child(arm)
		_mesh(arm, "box", Vector3(0.0, 2.25, 0.0), Vector3(0.15, 4.5, 0.22), wood)
		_mesh(arm, "box", Vector3(0.0, 2.35, 0.56), Vector3(0.06, 3.1, 0.85), cloth)
		_mesh(arm, "box", Vector3(0.04, 3.6, 0.56), Vector3(0.08, 0.1, 0.98), wood_dark)
		_mesh(arm, "box", Vector3(0.04, 1.1, 0.56), Vector3(0.08, 0.1, 0.98), wood_dark)
		_mesh(arm, "box", Vector3(0.04, 2.35, 1.0), Vector3(0.08, 3.2, 0.08), wood_dark)
	var spin := hub.create_tween().set_loops()
	spin.tween_property(hub, "rotation:x", hub.rotation.x + TAU, 20.0).set_trans(Tween.TRANS_LINEAR)

	var farm_light := OmniLight3D.new()
	farm_light.light_color = Color(1.0, 0.76, 0.44)
	farm_light.light_energy = 1.3
	farm_light.omni_range = 14.0
	farm_light.position = Vector3(55.8, 5.2, 22.8)
	root.add_child(farm_light)

func _build_zone_details() -> void:
	var root := _group("ZoneSignatures")
	_build_field_signature(root)
	_build_warden_signature(root)

func _build_field_signature(root: Node3D) -> void:
	var hay := _mat(Color(0.72, 0.58, 0.28), 1.0)
	var hay_dark := _mat(Color(0.6, 0.47, 0.22), 1.0)
	var wood := _mat(Color(0.3, 0.2, 0.11), 0.95)
	var coat := _mat(Color(0.4, 0.24, 0.16), 1.0)
	var straw := _mat(Color(0.78, 0.63, 0.3), 1.0)
	# Hay bales slumped by the field's edge.
	for spot in [Vector3(8.5, 0.0, -38.0), Vector3(11.0, 0.0, -40.5), Vector3(-21.0, 0.0, -49.0)]:
		var bale := _mesh(root, "cylinder", spot + Vector3(0.0, 0.55, 0.0), Vector3(0.55, 0.6, 1.3), hay)
		bale.rotation.z = 1.5708
		bale.rotation.y = _rng.randf_range(-0.3, 0.3)
		var bale_bind := _mesh(root, "cylinder", spot + Vector3(0.0, 0.55, 0.0), Vector3(0.2, 0.24, 1.35), hay_dark)
		bale_bind.rotation.z = 1.5708
	# A scarecrow keeping watch over the strip fields.
	var scare := Vector3(-13.0, 0.0, -55.0)
	_mesh(root, "cylinder", scare + Vector3(0.0, 1.0, 0.0), Vector3(0.06, 0.08, 2.0), wood)
	var crossarm := _mesh(root, "cylinder", scare + Vector3(0.0, 1.5, 0.0), Vector3(0.05, 0.06, 1.5), wood)
	crossarm.rotation.z = 1.5708
	_mesh(root, "box", scare + Vector3(0.0, 1.35, 0.0), Vector3(0.55, 0.8, 0.3), coat)
	_mesh(root, "sphere", scare + Vector3(0.0, 1.95, 0.0), Vector3(0.16, 0.16, 0.16), straw)
	_mesh(root, "cylinder", scare + Vector3(0.0, 2.18, 0.0), Vector3(0.3, 0.34, 0.06), _mat(Color(0.34, 0.24, 0.14), 1.0))
	_mesh(root, "cylinder", scare + Vector3(0.0, 2.05, 0.0), Vector3(0.5, 0.55, 0.03), _mat(Color(0.34, 0.24, 0.14), 1.0))
	# Strands of straw poking from the sleeves.
	for side in [-1, 1]:
		_mesh(root, "sphere", scare + Vector3(0.72 * float(side), 1.5, 0.0), Vector3(0.1, 0.08, 0.1), straw)
		var strand := _mesh(root, "box", scare + Vector3(0.78 * float(side), 1.42, 0.0), Vector3(0.16, 0.16, 0.02), straw)
		strand.rotation.z = 0.6 * float(side)

func _build_warden_signature(root: Node3D) -> void:
	var stone := _mat(Color(0.26, 0.27, 0.25), 1.0)
	var moss := _mat(Color(0.24, 0.3, 0.19), 1.0)
	var foxfire := _mat(Color(0.5, 1.0, 0.78), 0.3, 0.0, 1.6)
	# A ring of leaning standing stones in the eastern clearing, foxfire
	# cupped in their crowns — the old thorn-folk's waystones.
	var circle := Vector3(13.0, 0.0, -98.0)
	for i in 7:
		var angle := float(i) * TAU / 7.0
		var spot := circle + Vector3(cos(angle) * 4.2, 0.0, sin(angle) * 4.2)
		var menhir := _mesh(root, "prism", spot + Vector3(0.0, 1.3, 0.0), Vector3(0.55, 2.6, 0.4), stone)
		menhir.rotation.y = -angle
		menhir.rotation.z = _rng.randf_range(-0.12, 0.12)
		_mesh(root, "box", spot + Vector3(0.0, 0.06, 0.0), Vector3(0.9, 0.12, 0.8), moss)
		_mesh(root, "sphere", spot + Vector3(0.0, 2.75, 0.0), Vector3(0.13, 0.17, 0.13), foxfire)
		var light := OmniLight3D.new()
		light.light_color = Color(0.5, 1.0, 0.75)
		light.light_energy = 0.55
		light.omni_range = 3.2
		light.position = spot + Vector3(0.0, 2.9, 0.0)
		root.add_child(light)
	_mesh(root, "cylinder", circle + Vector3(0.0, 0.05, 0.0), Vector3(2.4, 2.8, 0.07), moss)
	_mesh(root, "prism", circle + Vector3(0.0, 0.5, 0.0), Vector3(0.5, 1.0, 0.5), stone)

## Fourth dressing pass for the field: the human traces left among the briars —
## a poacher's camp, a memorial at the old arch, a dying orchard, prayer posts
## and a row of graves. All are set well clear of the road, shrine, dungeon
## ring, Warden arena and fixed monster ground.
func _build_field_life(parent: Node3D) -> void:
	_make_hunter_camp(parent, Vector3(-21.5, 0.0, -63.0), 0.55)
	_make_field_memorial(parent, Vector3(6.6, 0.0, -34.2), -0.12)
	_make_old_orchard(parent, Vector3(23.5, 0.0, -89.0))
	_make_prayer_post(parent, Vector3(-12.2, 0.0, -67.8), 0.7)
	_make_prayer_post(parent, Vector3(0.2, 0.0, -67.8), -0.7)
	_make_grave_row(parent, Vector3(-23.5, 0.0, -84.5), 0.15)
	_signpost(parent, "THE OLD ORCHARD", Vector3(14.2, 0.0, -84.2), -1.0)
	_firefly_swarm(parent, Vector3(-21.5, 0.0, -63.0), 7, 4.0, Color(1.0, 0.78, 0.4))
	_firefly_swarm(parent, Vector3(23.5, 0.0, -89.0), 8, 5.0, Color(0.72, 1.0, 0.6))

## A hunter's lean-to of hide and poles, with a fire ring, bedroll, drying rack
## and the small totems a poacher would leave at the edge of the briars.
func _make_hunter_camp(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.28, 0.19, 0.11), 0.95)
	var wood_light := _mat(Color(0.4, 0.28, 0.15), 0.95)
	var hide := _mat(Color(0.46, 0.36, 0.24), 0.98)
	var canvas := _mat(Color(0.55, 0.48, 0.36), 0.98)
	var stone := _mat(Color(0.33, 0.32, 0.29), 1.0)
	var ember := _mat(Color(1.0, 0.46, 0.14), 0.35, 0.0, 2.0)
	var pelt := _mat(Color(0.36, 0.24, 0.16), 1.0)
	var bone := _mat(Color(0.74, 0.7, 0.6), 0.95)

	# Lean-to: taller front posts, short back posts, a sloping hide roof.
	for side in [-1, 1]:
		_mesh(pivot, "cylinder", Vector3(1.05 * float(side), 0.78, 0.62), Vector3(0.06, 0.08, 1.56), wood)
		_mesh(pivot, "cylinder", Vector3(1.05 * float(side), 0.44, -0.92), Vector3(0.055, 0.075, 0.88), wood)
	var roof := _mesh(pivot, "box", Vector3(0.0, 1.3, -0.16), Vector3(2.5, 0.07, 2.0), hide)
	roof.rotation.x = -0.34
	_mesh(pivot, "box", Vector3(0.0, 0.12, -0.32), Vector3(1.15, 0.12, 1.65), canvas)
	_mesh(pivot, "box", Vector3(0.0, 0.2, 0.42), Vector3(0.95, 0.1, 0.42), _mat(Color(0.62, 0.55, 0.42), 1.0))

	# Fire ring and its embers.
	var fire := Vector3(0.95, 0.0, 1.05)
	for i in 7:
		var angle := float(i) * TAU / 7.0 + 0.2
		_mesh(pivot, "sphere", fire + Vector3(cos(angle) * 0.42, 0.08, sin(angle) * 0.42), Vector3(0.11, 0.09, 0.11), stone)
	for i in 3:
		var log := _mesh(pivot, "cylinder", fire + Vector3(0.0, 0.12, 0.0), Vector3(0.06, 0.07, 0.62), wood)
		log.rotation.y = float(i) * TAU / 3.0
		log.rotation.z = PI * 0.5
	var coal := _mesh(pivot, "sphere", fire + Vector3(0.0, 0.1, 0.0), Vector3(0.19, 0.1, 0.17), ember)
	coal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.light_energy = 1.0
	light.omni_range = 5.2
	light.position = fire + Vector3(0.0, 0.55, 0.0)
	pivot.add_child(light)
	_chimney_smoke(pivot, fire + Vector3(0.0, 0.3, 0.0))

	# A log to sit on and a stack of cut wood.
	var seat := _mesh(pivot, "cylinder", Vector3(-1.35, 0.3, 0.95), Vector3(0.22, 0.24, 1.3), wood_light)
	seat.rotation.z = PI * 0.5
	seat.rotation.y = 0.4
	for i in 3:
		var stick := _mesh(pivot, "cylinder", Vector3(1.65, 0.16 + 0.13 * float(i), -1.1), Vector3(0.07, 0.08, 0.9), wood)
		stick.rotation.z = PI * 0.5
		stick.rotation.y = 0.2 * float(i)

	# Drying rack with two hides and a warning skull on a spear.
	for side in [-1, 1]:
		_mesh(pivot, "cylinder", Vector3(1.8, 0.72, -0.2 + 1.2 * float(side)), Vector3(0.05, 0.07, 1.44), wood)
	_mesh(pivot, "box", Vector3(1.8, 1.4, -0.2), Vector3(0.06, 0.06, 1.3), wood_light)
	_mesh(pivot, "box", Vector3(1.78, 0.98, -0.45), Vector3(0.03, 0.72, 0.46), pelt)
	_mesh(pivot, "box", Vector3(1.78, 1.02, 0.18), Vector3(0.03, 0.6, 0.38), pelt)
	var spear := _mesh(pivot, "cylinder", Vector3(-1.7, 1.05, -0.85), Vector3(0.035, 0.045, 2.1), wood)
	spear.rotation.z = -0.1
	_mesh(pivot, "sphere", Vector3(-1.7, 2.08, -0.85), Vector3(0.18, 0.19, 0.16), bone)
	_mesh(pivot, "box", Vector3(-1.7, 2.02, -0.85), Vector3(0.24, 0.08, 0.08), bone)

	# Snares and a few set stakes at the camp's edge.
	for i in 4:
		var angle := -0.5 + 0.42 * float(i)
		var spot := Vector3(cos(angle) * 2.5, 0.0, sin(angle) * 2.3 - 0.2)
		_mesh(pivot, "cylinder", spot + Vector3(0.0, 0.32, 0.0), Vector3(0.03, 0.045, 0.64), wood)
		_mesh(pivot, "sphere", spot + Vector3(0.0, 0.66, 0.0), Vector3(0.05, 0.06, 0.05), _mat(Color(0.76, 0.72, 0.6), 1.0))

## A low memorial below the ruined arch: a carved stone, candles, flowers and
## the names of those the field took.
func _make_field_memorial(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var stone := _mat(Color(0.36, 0.36, 0.33), 1.0)
	var stone_light := _mat(Color(0.46, 0.45, 0.41), 1.0)
	var gold := _mat(Color(0.7, 0.55, 0.26), 0.5, 0.5)
	var moss := _mat(Color(0.25, 0.34, 0.2), 1.0)
	var wax := _mat(Color(0.86, 0.82, 0.7), 0.9)
	var flame := _mat(Color(1.0, 0.72, 0.34), 0.3, 0.0, 1.8)

	_mesh(pivot, "box", Vector3(0.0, 0.12, 0.0), Vector3(2.4, 0.24, 1.1), stone)
	_mesh(pivot, "box", Vector3(0.0, 0.45, -0.22), Vector3(1.5, 0.42, 0.34), stone_light)
	_mesh(pivot, "box", Vector3(0.0, 0.9, -0.2), Vector3(0.9, 0.62, 0.22), stone)
	_mesh(pivot, "prism", Vector3(0.0, 1.28, -0.2), Vector3(0.95, 0.22, 0.28), stone_light)
	for i in 3:
		_mesh(pivot, "box", Vector3(-0.24 + 0.24 * float(i), 0.92, -0.08), Vector3(0.03, 0.32, 0.02), gold)
	_mesh(pivot, "box", Vector3(0.0, 0.38, -0.05), Vector3(1.3, 0.03, 0.03), gold)
	# Candles and offerings at the foot.
	for side in [-1, 1]:
		_mesh(pivot, "cylinder", Vector3(0.62 * float(side), 0.42, 0.16), Vector3(0.07, 0.08, 0.36), wax)
		var tip := _mesh(pivot, "sphere", Vector3(0.62 * float(side), 0.64, 0.16), Vector3(0.05, 0.07, 0.05), flame)
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh(pivot, "sphere", Vector3(0.35 * float(side), 0.28, 0.36), Vector3(0.1, 0.07, 0.1), _color_mat(Color(0.78, 0.32, 0.34) if side < 0 else Color(0.74, 0.7, 0.42)))
	_mesh(pivot, "sphere", Vector3(0.0, 0.28, 0.4), Vector3(0.18, 0.1, 0.18), moss)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = 0.55
	light.omni_range = 3.0
	light.position = Vector3(0.0, 0.7, 0.3)
	pivot.add_child(light)

## An old orchard gone wild: gnarled fruit trees, a low wall, windfalls and a
## leaning ladder. Nothing here is tended any more, but it still bears fruit.
func _make_old_orchard(parent: Node3D, position: Vector3) -> void:
	var bark := _mat(Color(0.24, 0.18, 0.11), 1.0)
	var bark_light := _mat(Color(0.33, 0.24, 0.14), 1.0)
	var leaf := _mat(Color(0.24, 0.34, 0.18), 1.0)
	var leaf_light := _mat(Color(0.32, 0.42, 0.22), 1.0)
	var fruit := _mat(Color(0.7, 0.2, 0.16), 1.0)
	var stone := _mat(Color(0.34, 0.34, 0.31), 1.0)
	var wood := _mat(Color(0.35, 0.24, 0.13), 0.95)

	# The orchard's low boundary wall, broken at the road side.
	for i in 4:
		var z := -3.2 + 2.1 * float(i)
		for side in [-1, 1]:
			_mesh(parent, "box", position + Vector3(3.6 * float(side), 0.26, z), Vector3(0.5, 0.52, 1.5), stone)
	for side in [-1, 1]:
		_mesh(parent, "box", position + Vector3(1.8 * float(side), 0.26, -3.7), Vector3(2.2, 0.52, 0.5), stone)
		_mesh(parent, "box", position + Vector3(1.8 * float(side), 0.26, 3.7), Vector3(2.2, 0.52, 0.5), stone)

	# Two rows of gnarled apple trees, each with a little fruit left on it.
	for row in 2:
		for col in 3:
			var spot := position + Vector3(-2.3 + 2.3 * float(col), 0.0, -1.9 + 3.8 * float(row))
			var tree_scale := 0.9 + _rng.randf_range(0.0, 0.25)
			var trunk := _mesh(parent, "cylinder", spot + Vector3(0.0, 1.15 * tree_scale, 0.0), Vector3(0.13 * tree_scale, 0.22 * tree_scale, 2.3 * tree_scale), bark)
			trunk.rotation.z = _rng.randf_range(-0.08, 0.08)
			for i in 3:
				var angle := float(i) * TAU / 3.0 + 0.5
				var branch := _mesh(parent, "cylinder", spot + Vector3(cos(angle) * 0.42, 1.9 * tree_scale, sin(angle) * 0.42), Vector3(0.07 * tree_scale, 0.1 * tree_scale, 1.1 * tree_scale), bark_light)
				branch.rotation.z = cos(angle) * 0.62
				branch.rotation.x = sin(angle) * 0.62
			for i in 4:
				var angle := float(i) * TAU / 4.0 + 0.3
				var crown := _mesh(parent, "sphere", spot + Vector3(cos(angle) * 0.55, 2.5 * tree_scale + 0.15 * float(i % 2), sin(angle) * 0.55), Vector3(0.62 * tree_scale, 0.36 * tree_scale, 0.6 * tree_scale), leaf if i % 2 == 0 else leaf_light)
				crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in 4:
				var angle := float(i) * TAU / 4.0 + 1.1
				var apple := _mesh(parent, "sphere", spot + Vector3(cos(angle) * 0.5, 2.2 * tree_scale + 0.1 * float(i % 2), sin(angle) * 0.5), Vector3(0.07, 0.07, 0.07), fruit)
				apple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in 3:
				var fall := _mesh(parent, "sphere", spot + Vector3(_rng.randf_range(-0.7, 0.7), 0.08, _rng.randf_range(-0.7, 0.7)), Vector3(0.07, 0.06, 0.07), fruit)
				fall.scale = Vector3(1.0, 0.7, 1.0)
	# A ladder leaning into the middle tree, and a pair of baskets.
	var ladder := _mesh(parent, "box", position + Vector3(0.0, 1.3, 0.7), Vector3(0.5, 2.6, 0.06), wood)
	ladder.rotation.x = 0.16
	for i in 5:
		_mesh(parent, "box", position + Vector3(0.0, 0.2 + 0.48 * float(i), 0.62), Vector3(0.54, 0.05, 0.05), wood)
	_make_basket(parent, position + Vector3(1.7, 0.0, 1.1), 0.85, Color(0.64, 0.2, 0.15))
	_make_basket(parent, position + Vector3(-1.8, 0.0, 1.4), 0.7, Color(0.6, 0.18, 0.13))

## A prayer post at the shrine's edge: a weathered upright, a crossbar and
## strips of cloth left as offerings.
func _make_prayer_post(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.29, 0.21, 0.12), 0.95)
	var wood_light := _mat(Color(0.4, 0.3, 0.17), 0.95)
	var stone := _mat(Color(0.36, 0.36, 0.33), 1.0)
	var cloth_colors := [
		Color(0.72, 0.28, 0.24), Color(0.8, 0.68, 0.32), Color(0.44, 0.56, 0.62),
	]
	for i in 3:
		_mesh(pivot, "sphere", Vector3(_rng.randf_range(-0.3, 0.3), 0.06, _rng.randf_range(-0.3, 0.3)), Vector3(0.12, 0.08, 0.12), stone)
	var post := _mesh(pivot, "cylinder", Vector3(0.0, 0.85, 0.0), Vector3(0.05, 0.075, 1.7), wood)
	post.rotation.z = _rng.randf_range(-0.05, 0.05)
	var bar := _mesh(pivot, "box", Vector3(0.0, 1.45, 0.0), Vector3(1.0, 0.07, 0.07), wood_light)
	bar.rotation.z = 0.03
	for i in 3:
		var strip := _mesh(pivot, "box", Vector3(-0.32 + 0.32 * float(i), 1.16, 0.02), Vector3(0.08, 0.52, 0.02), _color_mat(cloth_colors[i]))
		strip.rotation.z = _rng.randf_range(-0.12, 0.12)
	_mesh(pivot, "cylinder", Vector3(0.0, 1.05, 0.16), Vector3(0.05, 0.06, 0.18), _mat(Color(0.62, 0.58, 0.46), 1.0))

## A small row of graves at the field's western edge: weathered headstones,
## wilted flowers and a leaning iron rail.
func _make_grave_row(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var stone := _mat(Color(0.34, 0.34, 0.31), 1.0)
	var stone_light := _mat(Color(0.43, 0.43, 0.39), 1.0)
	var moss := _mat(Color(0.26, 0.34, 0.2), 1.0)
	var iron := _mat(Color(0.2, 0.2, 0.2), 0.5, 0.6, 0.0, SurfaceKit.KIND_METAL)
	var flower := _mat(Color(0.66, 0.6, 0.38), 1.0)

	for i in 5:
		var spot := Vector3(-3.0 + 1.5 * float(i), 0.0, _rng.randf_range(-0.18, 0.18))
		var height := _rng.randf_range(0.62, 0.92)
		var head := _mesh(pivot, "box", spot + Vector3(0.0, height * 0.5, 0.0), Vector3(0.55, height, 0.14), stone)
		head.rotation.z = _rng.randf_range(-0.08, 0.08)
		head.rotation.y = _rng.randf_range(-0.12, 0.12)
		_mesh(pivot, "box", spot + Vector3(0.0, 0.05, 0.12), Vector3(0.7, 0.1, 0.4), stone_light)
		_mesh(pivot, "box", spot + Vector3(0.0, height - 0.1, 0.08), Vector3(0.3, 0.04, 0.02), moss)
		_mesh(pivot, "sphere", spot + Vector3(0.18, 0.16, 0.28), Vector3(0.08, 0.07, 0.08), flower)
		_mesh(pivot, "sphere", spot + Vector3(-0.14, 0.13, 0.3), Vector3(0.06, 0.06, 0.06), _color_mat(Color(0.44, 0.3, 0.42)))
	# A low iron rail along the front.
	_mesh(pivot, "box", Vector3(0.0, 0.42, 0.72), Vector3(5.8, 0.05, 0.05), iron)
	for i in 4:
		_mesh(pivot, "box", Vector3(-2.6 + 1.73 * float(i), 0.22, 0.72), Vector3(0.05, 0.44, 0.05), iron)

# ---------------------------------------------------------------------------
# Living detail: flowers, mushrooms, stones, signs, lanterns, fireflies
# ---------------------------------------------------------------------------

## The second dressing pass: the small, soft things that stop the Reach from
## reading as a level blockout — wildflowers, mushrooms, clover, pebbles, road
## signs, stepping stones, roadside lanterns, horizon trees, drifting motes.
func _build_environment_details() -> void:
	var root := _group("EnvironmentDetails")
	var petal_colors := [
		_color_mat(Color(0.88, 0.76, 0.32)),
		_color_mat(Color(0.84, 0.42, 0.46)),
		_color_mat(Color(0.76, 0.8, 0.96)),
		_color_mat(Color(0.92, 0.9, 0.82)),
	]
	var stem := _mat(Color(0.28, 0.4, 0.2), 1.0)
	var mushroom_cap := _mat(Color(0.72, 0.3, 0.2), 1.0)
	var mushroom_cap_amber := _mat(Color(0.78, 0.55, 0.2), 1.0)
	var mushroom_stem := _mat(Color(0.86, 0.82, 0.7), 1.0)
	var pebble := _mat(Color(0.44, 0.42, 0.38), 1.0)
	var clover := _mat(Color(0.3, 0.45, 0.22), 1.0)

	# Wildflowers scattered across the verges and the town green.
	for i in 64:
		var x := _rng.randf_range(-27.0, 27.0)
		var z := _rng.randf_range(-102.0, 33.0)
		if not _detail_spot_ok(x, z):
			continue
		var material: Material = petal_colors[_rng.randi_range(0, petal_colors.size() - 1)]
		var scale := _rng.randf_range(0.8, 1.35)
		_mesh(root, "cylinder", Vector3(x, 0.09 * scale, z), Vector3(0.012 * scale, 0.015 * scale, 0.18 * scale), stem)
		_mesh(root, "sphere", Vector3(x, 0.2 * scale, z), Vector3(0.07 * scale, 0.05 * scale, 0.07 * scale), material)

	# Mushrooms favour the shade of the field and the shrine clearing.
	for i in 30:
		var x := _rng.randf_range(-26.0, 26.0)
		var z := _rng.randf_range(-104.0, -36.0)
		if not _detail_spot_ok(x, z):
			continue
		var cap: Material = mushroom_cap if _rng.randf() > 0.45 else mushroom_cap_amber
		var scale := _rng.randf_range(0.8, 1.5)
		_mesh(root, "cylinder", Vector3(x, 0.09 * scale, z), Vector3(0.03 * scale, 0.04 * scale, 0.18 * scale), mushroom_stem)
		var cap_mesh := _mesh(root, "sphere", Vector3(x, 0.2 * scale, z), Vector3(0.11 * scale, 0.07 * scale, 0.11 * scale), cap)
		cap_mesh.scale = Vector3(1.0, 0.7, 1.0)

	# Clover patches: soft darker-green islands in the grass.
	for i in 14:
		var cx := _rng.randf_range(-24.0, 24.0)
		var cz := _rng.randf_range(-100.0, 30.0)
		if not _detail_spot_ok(cx, cz):
			continue
		for j in 6:
			var leaf := _mesh(root, "sphere", Vector3(
				cx + _rng.randf_range(-0.7, 0.7),
				0.04,
				cz + _rng.randf_range(-0.7, 0.7)
			), Vector3(0.14, 0.05, 0.14), clover)
			leaf.scale = Vector3(1.0, 0.55, 1.0)

	# Pebbles along the roadsides.
	for i in 44:
		var x := _rng.randf_range(-28.0, 28.0)
		var z := _rng.randf_range(-104.0, 34.0)
		if not _detail_spot_ok(x, z):
			continue
		var stone := _mesh(root, "sphere", Vector3(x, 0.05, z), Vector3(0.08, 0.05, 0.07), pebble)
		stone.rotation.y = _rng.randf() * TAU
		stone.scale = Vector3(1.0, 0.6, 0.85)

	# Signposts: where the field begins, where the shrine waits, where the old
	# depths open.
	_signpost(root, "THE THORNED FIELD", Vector3(3.1, 0.0, -32.2), -0.35)
	_signpost(root, "WAYSHRINE", Vector3(-7.4, 0.0, -55.6), 0.5)
	_signpost(root, "OLD DEPTHS", Vector3(-10.4, 0.0, -76.0), -0.8)

	# Stepping stones across the wet ground toward the shrine.
	for i in 7:
		var t := float(i) / 6.0
		var spot := Vector3(-4.6, 0.0, -66.0).lerp(Vector3(SHRINE_POSITION.x, 0.0, SHRINE_POSITION.z + 2.6), t)
		spot.x += _rng.randf_range(-0.5, 0.5)
		spot.z += _rng.randf_range(-0.4, 0.4)
		var stone := _mesh(root, "cylinder", spot + Vector3(0.0, 0.05, 0.0), Vector3(0.42, 0.5, 0.1), _mat(Color(0.4, 0.39, 0.35), 1.0))
		stone.rotation.y = _rng.randf() * TAU

	# Roadside lanterns where the field road turns toward the shrine.
	for spot in [
		Vector3(-2.1, 0.0, -50.0),
		Vector3(-7.0, 0.0, -60.5),
		Vector3(-2.6, 0.0, -70.0),
		Vector3(-6.6, 0.0, -88.0),
	]:
		_make_roadside_lantern(root, spot)

	# Horizon trees beyond the walls: depth past the playable edge.
	for spot in [
		Vector3(-36.0, 0.0, -12.0), Vector3(-38.5, 0.0, 6.0), Vector3(-35.0, 0.0, 22.0),
		Vector3(-34.0, 0.0, -66.0), Vector3(-37.0, 0.0, -88.0),
		Vector3(34.5, 0.0, -60.0), Vector3(37.5, 0.0, -92.0),
		Vector3(-14.0, 0.0, 46.0), Vector3(10.0, 0.0, 47.0),
		Vector3(-8.0, 0.0, -116.0), Vector3(12.0, 0.0, -118.0),
	]:
		_make_tree(root, spot, _rng.randf_range(1.05, 1.5))

	# Drifting motes: fireflies over the wilds, pollen over the town.
	_firefly_swarm(root, SHRINE_POSITION + Vector3(0.0, 0.0, 0.0), 13, 6.5, Color(0.6, 1.0, 0.62))
	_firefly_swarm(root, Vector3(0.0, 0.0, -96.0), 16, 8.0, Color(0.62, 1.0, 0.6))
	_firefly_swarm(root, Vector3(-14.0, 0.0, -62.0), 10, 5.5, Color(0.85, 0.95, 0.5))
	_firefly_swarm(root, Vector3(0.0, 0.0, 14.0), 9, 6.0, Color(0.95, 0.9, 0.55))
	# A second wave of air: warm pollen over the market, cold spores at the
	# barrow threshold and violet ash-motes where the Hollow Crown begins.
	_firefly_swarm(root, Vector3(-9.5, 0.0, 4.5), 10, 6.5, Color(1.0, 0.86, 0.48))
	_firefly_swarm(root, Vector3(10.0, 0.0, 6.0), 8, 5.5, Color(1.0, 0.9, 0.62))
	_firefly_swarm(root, Vector3(-4.0, 0.0, -111.0), 9, 6.0, Color(1.0, 0.5, 0.2))
	_firefly_swarm(root, Vector3(-4.0, 0.0, -160.0), 11, 7.5, Color(0.82, 0.45, 1.0))

func _firefly_swarm(parent: Node3D, position: Vector3, count: int, area: float, color: Color) -> void:
	var swarm := FIREFLIES.new()
	swarm.motes = count
	swarm.radius = area
	swarm.height = 1.9
	swarm.color = color
	parent.add_child(swarm)
	swarm.position = position

func _chimney_smoke(parent: Node3D, position: Vector3) -> void:
	var smoke := SMOKE_RISER.new()
	smoke.puff_count = 4
	smoke.rise_height = 2.3
	smoke.start_delay = _rng.randf_range(0.0, 3.2)
	parent.add_child(smoke)
	smoke.position = position

## The living layer: things that move or ripen rather than stand still. Reeds
## along the wet hollows, butterflies over the green, leaves letting go by the
## trees, and the small working props — a garden, ivy, cairns, a woodpile —
## that make Hearthmere read as a place someone keeps.
func _build_life_details() -> void:
	var root := _group("LifeDetails")

	# Reeds sway along the wet ground between the road and the shrine.
	for spot in [
		Vector3(-9.0, 0.0, -64.0), Vector3(2.5, 0.0, -69.5), Vector3(9.0, 0.0, -57.0),
		Vector3(-2.0, 0.0, -91.0), Vector3(6.0, 0.0, -93.0), Vector3(-13.0, 0.0, -70.5),
	]:
		var reeds := SWAY_PATCH.new()
		reeds.blade_count = 12
		reeds.spread = 1.6
		reeds.height = 0.95
		root.add_child(reeds)
		reeds.position = spot
	# Shorter grass patch over on the town side, no seed heads.
	var grass := SWAY_PATCH.new()
	grass.blade_count = 10
	grass.spread = 1.2
	grass.height = 0.55
	grass.seed_heads = false
	grass.sway = 0.12
	root.add_child(grass)
	grass.position = Vector3(-20.0, 0.0, 16.0)

	# Wildflower meadows fringing the castle farmlands and the southern fields.
	# Spots keep clear of the tilled plots, the farm lane and the road.
	for meadow_spot in [
		Vector3(36.0, 0.0, 14.0), Vector3(36.5, 0.0, 26.0), Vector3(49.5, 0.0, 4.0),
		Vector3(57.0, 0.0, 4.0), Vector3(63.0, 0.0, -4.0), Vector3(6.0, 0.0, -48.0),
		Vector3(-10.0, 0.0, -98.0),
	]:
		var meadow := SWAY_PATCH.new()
		meadow.blade_count = 11
		meadow.spread = 1.5
		meadow.height = 0.62
		meadow.seed_heads = false
		meadow.sway = 0.14
		root.add_child(meadow)
		meadow.position = meadow_spot

	# Firefly swarms over the farmlands, the castle meadow, the north field and
	# the roadside hedgerows so the wilds are alive at every hour.
	_firefly_swarm(root, Vector3(44.0, 0.0, 9.0), 12, 7.0, Color(0.78, 1.0, 0.56))
	_firefly_swarm(root, Vector3(57.0, 0.0, 22.0), 10, 6.0, Color(0.95, 0.95, 0.52))
	_firefly_swarm(root, Vector3(63.0, 0.0, -2.0), 11, 6.5, Color(0.9, 0.86, 0.48))
	_firefly_swarm(root, Vector3(30.0, 0.0, 16.0), 9, 5.5, Color(0.7, 1.0, 0.6))
	_firefly_swarm(root, Vector3(18.0, 0.0, -108.0), 10, 6.5, Color(0.74, 0.95, 0.56))

	# Butterfly swarms over the green, the garden and the market wares, plus the
	# farm meadow and the far field.
	for swarm_spot in [
		Vector3(0.0, 0.0, 15.0), Vector3(-12.0, 0.0, 14.0),
		Vector3(10.0, 0.0, -1.5), Vector3(-4.0, 0.0, -42.0),
		Vector3(-7.0, 0.0, -58.0), Vector3(20.5, 0.0, -82.0),
		Vector3(46.0, 0.0, 6.0), Vector3(52.0, 0.0, 18.0),
		Vector3(60.0, 0.0, 8.0), Vector3(38.0, 0.0, -4.0),
		Vector3(0.0, 0.0, -104.0), Vector3(-30.0, 0.0, 10.0),
	]:
		var butterflies := BUTTERFLIES.new()
		butterflies.butterfly_count = 6
		root.add_child(butterflies)
		butterflies.position = swarm_spot

	# Leaves let go near the biggest town trees and the horizon woods.
	for tree_spot in [
		Vector3(-21.0, 0.0, 18.0), Vector3(23.0, 0.0, 20.0), Vector3(25.0, 0.0, 7.0),
		Vector3(-16.0, 0.0, -13.5), Vector3(8.0, 0.0, 31.0),
		Vector3(23.5, 0.0, -89.0), Vector3(-18.0, 0.0, -40.0),
		Vector3(-34.0, 0.0, -66.0), Vector3(34.5, 0.0, -60.0),
		Vector3(-14.0, 0.0, 46.0), Vector3(37.5, 0.0, -92.0),
	]:
		var leaves := FALLING_LEAVES.new()
		leaves.leaf_count = 8
		root.add_child(leaves)
		leaves.position = tree_spot

	# A kitchen garden beside the western cottage: mounded rows of carrots,
	# cabbages and pumpkins behind a low rail fence.
	_make_garden(root, Vector3(-11.7, 0.0, 12.7), 0.72)

	# Ivy climbing the front of the elder's hall.
	_make_ivy(root, Vector3(0.0, 0.0, -18.0), Vector3(10.0, 4.2, 7.0))

	# Stone cairns marking the field road where it bends toward the shrine.
	for cairn_spot in [
		Vector3(0.7, 0.0, -40.0), Vector3(-3.8, 0.0, -53.0),
		Vector3(0.8, 0.0, -66.0), Vector3(-3.6, 0.0, -86.0),
	]:
		_make_cairn(root, cairn_spot)

	# Firewood stacked behind the smithy, ready for the next forge day.
	_make_woodpile(root, Vector3(-14.6, 0.0, -10.6))

## Three mounded rows of vegetables behind a rail fence, yawed to face the road.
func _make_garden(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var soil := _mat(Color(0.3, 0.23, 0.15), 1.0)
	var carrot := _mat(Color(0.78, 0.4, 0.16), 1.0)
	var cabbage := _mat(Color(0.66, 0.74, 0.44), 1.0)
	var pumpkin := _mat(Color(0.8, 0.46, 0.14), 1.0)
	var green := _mat(Color(0.34, 0.5, 0.24), 1.0)
	var wood := _mat(Color(0.35, 0.24, 0.13), 0.95)

	# Turned soil beds.
	for row in 3:
		_mesh(pivot, "box", Vector3(-1.5 + 1.5 * float(row), 0.06, 0.0), Vector3(1.1, 0.12, 3.4), soil)
		for j in 4:
			var crop := MeshInstance3D.new()
			crop.mesh = SphereMesh.new()
			var row_kind := (row + j) % 3
			if row_kind == 0:
				# Carrots: a squat orange root with a tuft of green.
				(crop.mesh as SphereMesh).radius = 0.075
				(crop.mesh as SphereMesh).height = 0.15
				crop.material_override = carrot
				crop.scale = Vector3(1.0, 0.8, 1.0)
			elif row_kind == 1:
				# Cabbages: pale wrapped heads.
				(crop.mesh as SphereMesh).radius = 0.11
				(crop.mesh as SphereMesh).height = 0.2
				crop.material_override = cabbage
				crop.scale = Vector3(1.0, 0.72, 1.0)
			else:
				# Pumpkins: wide, flattened, ribbed by nothing but light.
				(crop.mesh as SphereMesh).radius = 0.14
				(crop.mesh as SphereMesh).height = 0.22
				crop.material_override = pumpkin
				crop.scale = Vector3(1.0, 0.6, 1.0)
			(crop.mesh as SphereMesh).radial_segments = 7
			(crop.mesh as SphereMesh).rings = 4
			crop.position = Vector3(-1.5 + 1.5 * float(row), 0.16, -1.3 + 0.85 * float(j))
			crop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(crop)
			if row_kind == 0:
				_mesh(pivot, "prism", crop.position + Vector3(0.0, 0.12, 0.0), Vector3(0.05, 0.16, 0.05), green)

	# Rail fence along the back and one side.
	for post in [-1, 1]:
		_mesh(pivot, "cylinder", Vector3(1.9 * float(post), 0.32, 1.75), Vector3(0.07, 0.09, 0.64), wood)
		_mesh(pivot, "cylinder", Vector3(1.9 * float(post), 0.32, -1.75), Vector3(0.07, 0.09, 0.64), wood)
	for rail in 2:
		_mesh(pivot, "box", Vector3(0.0, 0.28 + 0.22 * float(rail), 1.78), Vector3(3.9, 0.07, 0.07), wood)
		_mesh(pivot, "box", Vector3(1.93, 0.28 + 0.22 * float(rail), 0.0), Vector3(0.07, 0.07, 3.6), wood)

## Ivy: overlapping dark-green fronds and a few climbing vines on the hall's
## street-facing wall.
func _make_ivy(parent: Node3D, house_position: Vector3, size: Vector3) -> void:
	var leaf := _mat(Color(0.22, 0.34, 0.17), 1.0)
	var leaf_light := _mat(Color(0.3, 0.44, 0.2), 1.0)
	var vine := _mat(Color(0.26, 0.33, 0.16), 1.0)
	var front := house_position + Vector3(0.0, 0.0, size.z * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77031
	for i in 11:
		var spot := front + Vector3(rng.randf_range(-4.6, 4.6), rng.randf_range(0.5, 3.5), 0.03)
		# A climbing vine reaching up from this cluster.
		var reach := rng.randf_range(0.5, 1.4)
		var stem := _mesh(parent, "box", spot + Vector3(rng.randf_range(-0.1, 0.1), reach * 0.5, 0.0), Vector3(0.05, reach, 0.04), vine)
		stem.rotation.z = rng.randf_range(-0.2, 0.2)
		# Two to four fronds of leaves splayed around the vine.
		for j in rng.randi_range(2, 4):
			var angle := TAU * rng.randf()
			var offset := Vector3(cos(angle) * 0.16, sin(angle) * 0.12, 0.05)
			var frond := _mesh(parent, "sphere", spot + offset, Vector3(0.22, 0.1, 0.12), leaf if rng.randf() > 0.4 else leaf_light)
			frond.rotation.z = angle

## Stacked stones like a wayfarer's cairn: a base, a waist, a capstone.
func _make_cairn(parent: Node3D, position: Vector3) -> void:
	var stone := _mat(Color(0.46, 0.45, 0.41), 0.98)
	var stone_dark := _mat(Color(0.38, 0.37, 0.34), 1.0)
	var base := _mesh(parent, "sphere", position + Vector3(0.0, 0.09, 0.0), Vector3(0.62, 0.18, 0.5), stone)
	base.rotation.y = _rng.randf() * TAU
	var waist := _mesh(parent, "sphere", position + Vector3(0.02, 0.28, 0.02), Vector3(0.42, 0.22, 0.36), stone_dark)
	waist.rotation.y = _rng.randf() * TAU
	_mesh(parent, "sphere", position + Vector3(-0.01, 0.46, -0.02), Vector3(0.3, 0.2, 0.26), stone)
	_mesh(parent, "sphere", position + Vector3(0.03, 0.62, 0.03), Vector3(0.18, 0.16, 0.16), stone_dark)

## A pyramid of split logs with two leaning stakes, tucked behind the forge.
func _make_woodpile(parent: Node3D, position: Vector3) -> void:
	var bark := _mat(Color(0.36, 0.26, 0.15), 1.0)
	var cut_face := _mat(Color(0.6, 0.47, 0.3), 1.0)
	var stake := _mat(Color(0.3, 0.2, 0.11), 0.95)
	# Rows listed bottom to top; each entry is (x offset along the row, z jitter).
	var rows := [
		[Vector2(-0.66, 0.0), Vector2(-0.22, 0.02), Vector2(0.22, -0.02), Vector2(0.66, 0.0)],
		[Vector2(-0.44, 0.01), Vector2(0.0, -0.01), Vector2(0.44, 0.01)],
		[Vector2(-0.22, 0.0), Vector2(0.22, 0.0)],
		[Vector2(0.0, 0.0)],
	]
	for row_index in rows.size():
		var y := 0.14 + 0.26 * float(row_index)
		for entry in rows[row_index]:
			var offset: Vector2 = entry
			# Body of the log lying along X, cut face ringing the near end.
			var log := _mesh(parent, "cylinder", position + Vector3(offset.x, y, offset.y), Vector3(0.26, 0.26, 1.5), bark)
			log.rotation.z = PI * 0.5
			log.rotation.y = _rng.randf_range(-0.06, 0.06)
			var face := _mesh(parent, "cylinder", position + Vector3(offset.x + 0.78, y, offset.y), Vector3(0.24, 0.24, 0.06), cut_face)
			face.rotation.z = PI * 0.5
	for side in [-1, 1]:
		var lean := _mesh(parent, "cylinder", position + Vector3(0.9 * float(side), 0.55, -0.35), Vector3(0.09, 0.09, 1.2), stake)
		lean.rotation.x = 0.06 * float(side)

func _make_roadside_lantern(parent: Node3D, position: Vector3) -> void:
	var wood := _mat(Color(0.24, 0.17, 0.1), 0.95)
	var iron := _mat(Color(0.2, 0.2, 0.2), 0.5, 0.6, 0.0, SurfaceKit.KIND_METAL)
	var glow := _mat(Color(1.0, 0.72, 0.36), 0.35, 0.0, 1.6)
	_mesh(parent, "cylinder", position + Vector3(0.0, 0.05, 0.0), Vector3(0.22, 0.26, 0.12), iron)
	_mesh(parent, "cylinder", position + Vector3(0.0, 1.15, 0.0), Vector3(0.05, 0.06, 2.1), wood)
	_mesh(parent, "box", position + Vector3(0.0, 2.26, 0.0), Vector3(0.26, 0.32, 0.26), glow)
	_mesh(parent, "prism", position + Vector3(0.0, 2.5, 0.0), Vector3(0.34, 0.18, 0.34), iron)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.36)
	light.light_energy = 0.7
	light.omni_range = 5.0
	light.position = position + Vector3(0.0, 2.2, 0.0)
	parent.add_child(light)

func _signpost(parent: Node3D, text: String, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.3, 0.2, 0.11), 0.95)
	var plank := _mat(Color(0.42, 0.3, 0.17), 0.95)
	_mesh(pivot, "cylinder", Vector3(0.0, 0.9, 0.0), Vector3(0.05, 0.06, 1.8), wood)
	_mesh(pivot, "box", Vector3(0.0, 1.66, 0.0), Vector3(1.5, 0.34, 0.07), plank)
	_mesh(pivot, "prism", Vector3(0.72, 1.66, 0.0), Vector3(0.22, 0.34, 0.07), plank)
	_sign(pivot, text, Vector3(0.0, 1.7, 0.045), 0.0, 34)

## A scattering point is fine unless it stands on the road, the plaza, the
## shrine ring or the Warden's arena.
func _detail_spot_ok(x: float, z: float) -> bool:
	if z > -90.0 and absf(x) < 4.0:
		return false
	if z > -88.0 and absf(x - (z + 30.0) * 0.136) < 2.6:
		return false
	if Vector2(x - TOWN_CENTER.x, z - TOWN_CENTER.z).length() < 10.5:
		return false
	if Vector2(x - SHRINE_POSITION.x, z - SHRINE_POSITION.z).length() < 8.5:
		return false
	if Vector2(x - DUNGEON_ENTRANCE_POSITION.x, z - DUNGEON_ENTRANCE_POSITION.z).length() < 9.5:
		return false
	if Vector2(x, z + 96.0).length() < 11.5:
		return false
	# Keep the new field landmarks from being swallowed by scatter.
	if Vector2(x + 21.5, z + 63.0).length() < 4.0:
		return false
	if Vector2(x - 6.6, z + 34.2).length() < 3.0:
		return false
	if Vector2(x - 23.5, z + 89.0).length() < 5.5:
		return false
	if Vector2(x + 23.5, z + 84.5).length() < 4.0:
		return false
	return true

## Materials for tiny props are created fresh (never pooled) so each petal can
## keep its own subtle tint without bloating the shared dictionary.
func _color_mat(color: Color) -> Material:
	return SurfaceKit.shared(color, 1.0, 0.0, SurfaceKit.infer_kind(color, 0.85, 0.0), {
		"detail": 0.55, "bump": 0.12, "pattern_scale": 3.0,
	})

func _build_dungeon_entrance() -> void:
	var entrance := StaticBody3D.new()
	entrance.name = "DungeonEntrance"
	entrance.set_script(ENTRANCE_SCRIPT)
	add_child(entrance)
	entrance.position = DUNGEON_ENTRANCE_POSITION
	entrance.rotation.y = DUNGEON_ENTRANCE_YAW

func _near_field_path(x: float, z: float) -> bool:
	if z > -88.0 and absf(x - (z + 30.0) * 0.136) < 4.8:
		return true
	if Vector2(x - SHRINE_POSITION.x, z - SHRINE_POSITION.z).length() < 9.5:
		return true
	if Vector2(x - DUNGEON_ENTRANCE_POSITION.x, z - DUNGEON_ENTRANCE_POSITION.z).length() < 9.5:
		return true
	if Vector2(x, z + 96.0).length() < 11.0:
		return true
	# Keep the poacher's camp, memorial, orchard and grave row readable.
	if Vector2(x + 21.5, z + 63.0).length() < 4.4:
		return true
	if Vector2(x - 6.6, z + 34.2).length() < 3.4:
		return true
	if Vector2(x - 23.5, z + 89.0).length() < 6.0:
		return true
	if Vector2(x + 23.5, z + 84.5).length() < 4.4:
		return true
	return false

func _dead_tree(parent: Node3D, position: Vector3, scale: float, bark: Material, bark_light: Material, thorn: Material) -> void:
	var trunk := _mesh(parent, "cylinder", position + Vector3(0.0, 1.3 * scale, 0.0), Vector3(0.12 * scale, 0.26 * scale, 2.6 * scale), bark)
	trunk.rotation.z = _rng.randf_range(-0.1, 0.1)
	for i in 4:
		var angle := float(i) * TAU / 4.0 + _rng.randf_range(-0.4, 0.4)
		var height := (1.2 + 0.35 * float(i)) * scale
		var branch := _mesh(parent, "cylinder", position + Vector3(cos(angle) * 0.55 * scale, height, sin(angle) * 0.55 * scale), Vector3(0.04 * scale, 0.08 * scale, 1.4 * scale), bark_light)
		branch.rotation.z = 0.9 * cos(angle)
		branch.rotation.x = -0.9 * sin(angle)
		var twig := _mesh(parent, "prism", position + Vector3(cos(angle) * 1.1 * scale, height + 0.35 * scale, sin(angle) * 1.1 * scale), Vector3(0.16 * scale, 0.5 * scale, 0.12 * scale), thorn)
		twig.rotation.z = 0.7 * cos(angle)

func _bramble(parent: Node3D, position: Vector3, scale: float, bark: Material, thorn: Material, moss: Material) -> void:
	for i in 4:
		var angle := float(i) * TAU / 4.0 + _rng.randf_range(-0.5, 0.5)
		var stem := _mesh(parent, "cylinder", position + Vector3(cos(angle) * 0.3 * scale, 0.35 * scale, sin(angle) * 0.3 * scale), Vector3(0.05 * scale, 0.08 * scale, 0.9 * scale), bark)
		stem.rotation.z = cos(angle) * 0.55
		stem.rotation.x = sin(angle) * 0.55
		var spike := _mesh(parent, "prism", position + Vector3(cos(angle) * 0.65 * scale, 0.7 * scale, sin(angle) * 0.65 * scale), Vector3(0.16 * scale, 0.4 * scale, 0.12 * scale), thorn)
		spike.rotation.z = cos(angle) * 0.6
		spike.rotation.x = 0.3 * sin(angle)
	var clump := _mesh(parent, "sphere", position + Vector3(0.0, 0.32 * scale, 0.0), Vector3(0.4 * scale, 0.3 * scale, 0.4 * scale), moss)
	clump.scale = Vector3(1.2, 0.7, 1.1)

func _rock(parent: Node3D, position: Vector3, scale: float, material: Material) -> void:
	var rock := _mesh(parent, "sphere", position + Vector3(0.0, 0.35 * scale, 0.0), Vector3(0.65 * scale, 0.45 * scale, 0.55 * scale), material)
	rock.rotation.y = _rng.randf() * TAU
	rock.scale = Vector3(1.0, 0.7, 0.9)

# ---------------------------------------------------------------------------
# The Whisperwood: an elder forest west of the Thorned Field
# ---------------------------------------------------------------------------

func _place_between(node: Node3D, start: Vector3, end: Vector3) -> void:
	var dir := end - start
	var length := dir.length()
	if length < 0.0001:
		return
	var y_axis := dir / length
	var ref := Vector3.RIGHT if absf(y_axis.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var x_axis := ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	node.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (start + end) * 0.5)

func _limb(parent: Node3D, start: Vector3, end: Vector3, top_radius: float, bottom_radius: float, material: Material) -> MeshInstance3D:
	var length := (end - start).length()
	if length < 0.01:
		return null
	var node := _mesh(parent, "cylinder", Vector3.ZERO, Vector3(maxf(top_radius, 0.01), maxf(bottom_radius, 0.01), length), material)
	_place_between(node, start, end)
	return node

func _ancient_tree(parent: Node3D, position: Vector3, scale: float, bark: Material, bark_light: Material, leaf: Material, leaf_dark: Material, with_collider := true) -> void:
	var yaw := _rng.randf() * TAU
	# Twisted trunk built from two leaning limb segments.
	var knee := position + Vector3(cos(yaw) * 0.35 * scale, 2.6 * scale, sin(yaw) * 0.35 * scale)
	_limb(parent, position + Vector3(0.0, -0.15, 0.0), knee, 0.62 * scale, 0.95 * scale, bark)
	_limb(parent, knee, knee + Vector3(-cos(yaw) * 0.3 * scale, 3.0 * scale, -sin(yaw) * 0.3 * scale), 0.42 * scale, 0.62 * scale, bark)
	# Buttress roots gripping the forest floor.
	for i in 5:
		var angle := yaw + TAU * float(i) / 5.0 + 0.2
		var tip := position + Vector3(cos(angle) * 2.0 * scale, 0.08, sin(angle) * 2.0 * scale)
		_limb(parent, position + Vector3(cos(angle) * 0.25 * scale, 1.05 * scale, sin(angle) * 0.25 * scale), tip, 0.08 * scale, 0.42 * scale, bark_light)
	# Heavy boughs reaching out under the canopy.
	for i in 4:
		var angle := yaw + TAU * float(i) / 4.0 + 0.5
		var from := knee + Vector3(0.0, (0.7 + 0.35 * float(i)) * scale, 0.0)
		var to := from + Vector3(cos(angle) * 2.3 * scale, (0.9 + 0.35 * float(i % 2)) * scale, sin(angle) * 2.3 * scale)
		var mid := (from + to) * 0.5 + Vector3(0.0, 0.45 * scale, 0.0)
		_limb(parent, from, mid, 0.26 * scale, 0.4 * scale, bark)
		_limb(parent, mid, to, 0.09 * scale, 0.24 * scale, bark_light)
	# Layered canopy clumps with darker undersides.
	var crown := knee + Vector3(0.0, 3.4 * scale, 0.0)
	for i in 7:
		var angle := yaw + float(i) * TAU / 7.0
		var reach := (0.9 + 0.85 * float(i % 3)) * scale
		var blob := _mesh(parent, "sphere", crown + Vector3(cos(angle) * reach, sin(float(i) * 1.7) * 0.55 * scale, sin(angle) * reach), Vector3(1.65, 1.15, 1.65) * scale, leaf if i % 2 == 0 else leaf_dark)
		blob.rotation.y = angle
		if i % 3 == 0:
			var top_blob := _mesh(parent, "sphere", crown + Vector3(cos(angle) * reach * 0.55, 1.0 * scale, sin(angle) * reach * 0.55), Vector3(1.25, 0.85, 1.25) * scale, leaf_dark)
			top_blob.rotation.y = -angle
	var cap := _mesh(parent, "sphere", crown + Vector3(0.0, 1.25 * scale, 0.0), Vector3(1.85, 1.05, 1.85) * scale, leaf)
	cap.rotation.y = yaw
	if with_collider:
		_solid_cylinder(parent, position + Vector3(0.0, 2.6 * scale, 0.0), 0.68 * scale, 5.2 * scale)

func _whisper_mushroom(parent: Node3D, position: Vector3, scale: float, stem: Material, cap: Material, with_light := false) -> void:
	_mesh(parent, "cylinder", position + Vector3(0.0, 0.3 * scale, 0.0), Vector3(0.045 * scale, 0.075 * scale, 0.6 * scale), stem)
	var cap_mesh := _mesh(parent, "sphere", position + Vector3(0.0, 0.62 * scale, 0.0), Vector3(0.26 * scale, 0.16 * scale, 0.26 * scale), cap)
	cap_mesh.scale = Vector3(1.0, 0.62, 1.0)
	cap_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_light:
		var light := OmniLight3D.new()
		light.light_color = Color(0.42, 0.88, 0.78)
		light.light_energy = 0.7
		light.omni_range = 5.0
		light.position = position + Vector3(0.0, 0.85 * scale, 0.0)
		parent.add_child(light)

func _build_whisperwood() -> void:
	var root := _group("Whisperwood")
	var earth := _mat(Color(0.2, 0.16, 0.11), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var moss := _mat(Color(0.14, 0.24, 0.13), 1.0, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var moss_light := _mat(Color(0.24, 0.36, 0.2), 1.0, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var bark := _mat(Color(0.19, 0.16, 0.13), 1.0, 0.0, 0.0, SurfaceKit.KIND_ROCK)
	var bark_light := _mat(Color(0.32, 0.27, 0.2), 0.97, 0.0, 0.0, SurfaceKit.KIND_ROCK)
	var leaf := _mat(Color(0.13, 0.27, 0.18), 0.96, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var leaf_dark := _mat(Color(0.08, 0.17, 0.12), 0.98, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var stone := _mat(Color(0.35, 0.37, 0.34), 0.96, 0.0, 0.0, SurfaceKit.KIND_RUNE_STONE)
	var stone_dark := _mat(Color(0.21, 0.23, 0.21), 1.0, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var stone_moss := _mat(Color(0.22, 0.31, 0.21), 1.0, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var rune_glow := _mat(Color(0.46, 0.96, 0.78), 0.35, 0.0, 1.7)
	var stem := _mat(Color(0.76, 0.74, 0.64), 0.95, 0.0, 0.0, SurfaceKit.KIND_FUR)
	var cap_teal := _mat(Color(0.24, 0.74, 0.68), 0.4, 0.0, 1.3)
	var cap_amber := _mat(Color(0.92, 0.6, 0.22), 0.4, 0.0, 1.3)
	var cap_violet := _mat(Color(0.6, 0.42, 0.88), 0.4, 0.0, 1.3)
	var water := _mat(Color(0.12, 0.28, 0.3), 0.12, 0.1, 0.0, SurfaceKit.KIND_WATER)
	var iron := _mat(Color(0.18, 0.18, 0.2), 0.48, 0.65, 0.0, SurfaceKit.KIND_METAL)
	var gold_glow := _mat(Color(1.0, 0.76, 0.36), 0.4, 0.0, 1.35)

	# Forest floor glades and the winding trail that enters from the field.
	_mesh(root, "cylinder", Vector3(-37.0, 0.025, -70.5), Vector3(6.6, 7.6, 0.05), moss)
	_mesh(root, "cylinder", Vector3(-49.0, 0.025, -72.0), Vector3(7.6, 8.4, 0.05), moss)
	_mesh(root, "cylinder", Vector3(-56.0, 0.025, -72.5), Vector3(6.4, 7.0, 0.05), moss_light)
	_mesh(root, "cylinder", Vector3(-66.0, 0.025, -86.0), Vector3(7.4, 8.2, 0.05), moss)
	_mesh(root, "cylinder", Vector3(-79.0, 0.025, -96.0), Vector3(11.0, 12.0, 0.05), moss)
	_mesh(root, "box", Vector3(-40.0, 0.045, -69.6), Vector3(18.0, 0.05, 2.1), earth)
	var trail_b := _mesh(root, "box", Vector3(-49.5, 0.045, -71.2), Vector3(11.0, 0.05, 2.0), earth)
	trail_b.rotation.y = 0.35
	var trail_c := _mesh(root, "box", Vector3(-61.0, 0.045, -79.5), Vector3(12.5, 0.05, 1.9), earth)
	trail_c.rotation.y = -0.65
	var trail_d := _mesh(root, "box", Vector3(-69.5, 0.045, -91.0), Vector3(13.0, 0.05, 1.9), earth)
	trail_d.rotation.y = -0.65

	# Ancient trees: dense perimeter plus a handful of giants inside the wood.
	var perimeter := [
		[-34.0, -50.0, 1.45], [-35.5, -59.0, 1.2], [-34.8, -83.0, 1.55], [-35.2, -96.0, 1.35],
		[-37.5, -107.0, 1.5], [-46.0, -108.5, 1.65], [-56.0, -109.0, 1.4], [-67.0, -108.5, 1.7],
		[-79.0, -108.0, 1.5], [-90.0, -108.0, 1.6], [-93.5, -99.0, 1.35], [-93.8, -79.0, 1.6],
		[-93.0, -63.0, 1.45], [-87.0, -50.0, 1.55], [-75.0, -47.5, 1.4], [-62.0, -47.0, 1.65],
		[-50.0, -48.5, 1.35], [-41.0, -47.0, 1.5], [-40.5, -57.0, 1.25],
	]
	for entry in perimeter:
		var pos := Vector3(entry[0], 0.0, entry[1])
		_ancient_tree(root, pos, entry[2], bark, bark_light, leaf, leaf_dark)
	var interior := [
		[-46.0, -60.5, 1.5], [-52.5, -63.5, 1.75], [-59.0, -58.0, 1.35], [-71.5, -61.0, 1.8],
		[-81.5, -58.5, 1.5], [-86.5, -72.0, 1.9], [-49.0, -88.5, 1.65], [-57.5, -95.0, 1.45],
		[-66.0, -93.0, 1.5], [-47.0, -99.5, 1.6], [-74.0, -70.0, 1.55], [-86.0, -84.0, 1.25],
		[-54.0, -80.0, 1.35], [-71.5, -78.0, 1.3],
	]
	for entry in interior:
		var pos := Vector3(entry[0], 0.0, entry[1])
		_ancient_tree(root, pos, entry[2], bark, bark_light, leaf, leaf_dark)

	# Glowing mushrooms sprinkled through the undergrowth and around the glades.
	var cap_mats := [cap_teal, cap_amber, cap_violet]
	var shroom_spots := [
		[-39.5, -66.0], [-44.0, -73.5], [-50.5, -67.5], [-53.0, -76.0], [-45.5, -77.0],
		[-60.5, -67.0], [-63.5, -74.5], [-68.0, -80.5], [-63.0, -89.5], [-71.0, -92.5],
		[-75.5, -88.5], [-72.5, -100.0], [-85.0, -88.5], [-47.5, -94.0], [-55.0, -102.0],
		[-67.0, -103.5], [-83.5, -66.5], [-89.5, -66.0], [-41.5, -90.5], [-58.5, -62.0],
	]
	for i in shroom_spots.size():
		var spot: Array = shroom_spots[i]
		var base := Vector3(float(spot[0]), 0.0, float(spot[1]))
		var cluster := 2 + i % 3
		for j in cluster:
			var off := Vector3(cos(float(j) * 2.3 + float(i)) * 0.42, 0.0, sin(float(j) * 2.3 + float(i)) * 0.42)
			_whisper_mushroom(root, base + off, _rng.randf_range(0.75, 1.45), stem, cap_mats[(i + j) % cap_mats.size()], (i % 6 == 0 and j == 0))

	# The fae ring: a moonlit pool ringed by luminous mushrooms and a soft light.
	var ring_center := Vector3(-56.0, 0.0, -72.5)
	_mesh(root, "cylinder", ring_center + Vector3(0.0, 0.05, 0.0), Vector3(1.55, 1.72, 0.07), water)
	for i in 8:
		var angle := TAU * float(i) / 8.0 + 0.2
		var rim := _mesh(root, "box", ring_center + Vector3(cos(angle) * 1.68, 0.12, sin(angle) * 1.68), Vector3(0.55, 0.24, 0.42), stone_moss)
		rim.rotation.y = -angle
	for i in 14:
		var angle := TAU * float(i) / 14.0
		var reach := 4.15 + 0.25 * sin(float(i) * 2.1)
		var mpos := ring_center + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		_whisper_mushroom(root, mpos, 1.05 + 0.25 * float(i % 3), stem, cap_mats[i % 3], i % 5 == 0)
	var ring_light := OmniLight3D.new()
	ring_light.light_color = Color(0.42, 0.86, 0.94)
	ring_light.light_energy = 1.6
	ring_light.omni_range = 11.0
	ring_light.position = ring_center + Vector3(0.0, 1.8, 0.0)
	root.add_child(ring_light)
	_firefly_swarm(root, ring_center + Vector3(0.0, 1.4, 0.0), 14, 6.5, Color(0.54, 0.95, 0.86))

	# Mossy standing stones: a tilted ring of rune-carved monoliths.
	var stone_center := Vector3(-66.0, 0.0, -86.0)
	for i in 8:
		var angle := TAU * float(i) / 8.0 + 0.35
		var reach := 5.4
		var pos := stone_center + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		var height := 2.7 + 0.55 * float((i * 3) % 4)
		var stone_node := _mesh(root, "prism", pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.95, height, 0.58), stone)
		stone_node.rotation.y = -angle + PI * 0.5
		stone_node.rotation.z = cos(angle) * 0.12 + sin(float(i) * 1.9) * 0.06
		stone_node.rotation.x = sin(angle) * 0.12
		# Glowing rune inlay on the inward face.
		var inward := (stone_center - pos).normalized()
		var inlay := _mesh(root, "box", pos + Vector3(0.0, height * 0.62, 0.0) + inward * 0.33, Vector3(0.16, height * 0.38, 0.05), rune_glow)
		inlay.rotation.y = -angle + PI * 0.5
		inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap_stone := _mesh(root, "sphere", pos + Vector3(0.0, height + 0.1, 0.0), Vector3(0.52, 0.3, 0.42), stone_moss)
		cap_stone.scale = Vector3(1.1, 0.6, 1.0)
		_solid_box(root, pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.8, height, 0.55))
		# Small offering stones between the monoliths.
		if i % 2 == 0:
			var offer_angle := angle + TAU / 16.0
			_rock(root, stone_center + Vector3(cos(offer_angle) * (reach - 0.6), 0.0, sin(offer_angle) * (reach - 0.6)), 0.55, stone_dark)
	var stone_light := OmniLight3D.new()
	stone_light.light_color = Color(0.5, 0.92, 0.8)
	stone_light.light_energy = 1.35
	stone_light.omni_range = 12.0
	stone_light.position = stone_center + Vector3(0.0, 2.4, 0.0)
	root.add_child(stone_light)

	# The Moss-Crowned Vault: a ruined hall above the roots with a hidden
	# sanctum behind a hanging root-curtain in its western wall.
	var v_min_x := -92.0
	var v_max_x := -74.0
	var v_min_z := -101.0
	var v_max_z := -91.0
	var v_mid_x := (v_min_x + v_max_x) * 0.5
	var v_mid_z := (v_min_z + v_max_z) * 0.5
	# Flagstone floor.
	_mesh(root, "box", Vector3(v_mid_x, 0.07, v_mid_z), Vector3(18.4, 0.14, 10.4), stone_dark)
	# North and south walls, stepped down into broken silhouettes.
	for side in [-1.0, 1.0]:
		var wall_z: float = v_min_z - 0.45 if side < 0.0 else v_max_z + 0.45
		_solid_box(root, Vector3(v_mid_x, 2.1, wall_z), Vector3(19.0, 4.2, 0.9))
		for seg in 5:
			var seg_x := v_min_x + 1.9 + 3.8 * float(seg)
			var seg_h := 4.0 - 0.5 * float((seg + (0 if side < 0 else 1)) % 3)
			_mesh(root, "box", Vector3(seg_x, seg_h * 0.5, wall_z), Vector3(3.84, seg_h, 0.9), stone if seg % 2 == 0 else stone_dark)
			# Moss growth atop each section.
			_mesh(root, "box", Vector3(seg_x, seg_h + 0.06, wall_z), Vector3(3.86, 0.16, 1.05), stone_moss)
			if seg % 2 == 1:
				_mesh(root, "prism", Vector3(seg_x + 1.2, seg_h + 0.4, wall_z), Vector3(0.8, 0.6, 0.95), stone_dark)
	# West wall (solid) with a carved frieze.
	_solid_box(root, Vector3(v_min_x - 0.45, 2.1, v_mid_z), Vector3(0.9, 4.2, 12.0))
	_mesh(root, "box", Vector3(v_min_x - 0.45, 2.1, v_mid_z), Vector3(0.9, 4.2, 12.0), stone)
	_mesh(root, "box", Vector3(v_min_x + 0.05, 3.4, v_mid_z), Vector3(0.16, 0.28, 9.4), rune_glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# East wall split around an open doorway (z -97.2..-94.8).
	var door_c := -96.0
	for side in [-1.0, 1.0]:
		var seg_center_z: float = door_c + 3.1 * float(side)
		_solid_box(root, Vector3(v_max_x + 0.45, 2.1, seg_center_z), Vector3(0.9, 4.2, 3.8))
		_mesh(root, "box", Vector3(v_max_x + 0.45, 1.75, seg_center_z), Vector3(0.9, 3.5, 3.8), stone)
		_mesh(root, "box", Vector3(v_max_x + 0.45, 3.56, seg_center_z), Vector3(1.06, 0.18, 3.9), stone_moss)
		# Door jamb pillars.
		_mesh(root, "box", Vector3(v_max_x + 0.45, 1.6, door_c + 1.35 * side), Vector3(1.3, 3.2, 0.5), stone_dark)
		_mesh(root, "box", Vector3(v_max_x + 0.45, 3.34, door_c + 1.35 * side), Vector3(1.5, 0.28, 0.66), stone_moss)
		_mesh(root, "box", Vector3(v_max_x + 0.12, 2.5, door_c + 1.1 * side), Vector3(0.1, 1.2, 0.16), rune_glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lintel above the doorway.
	_solid_box(root, Vector3(v_max_x + 0.45, 3.5, door_c), Vector3(0.9, 1.4, 2.4))
	_mesh(root, "box", Vector3(v_max_x + 0.45, 3.2, door_c), Vector3(0.9, 0.8, 2.4), stone_dark)
	_mesh(root, "box", Vector3(v_max_x + 0.45, 3.68, door_c), Vector3(1.06, 0.2, 2.6), stone_moss)
	# Dividing wall with a hidden root-curtained passage (z -96.8..-95.2).
	var div_x := -86.5
	for side in [-1.0, 1.0]:
		var seg_z: float = door_c + 2.95 * float(side)
		_solid_box(root, Vector3(div_x, 2.1, seg_z), Vector3(0.9, 4.2, 4.2))
		_mesh(root, "box", Vector3(div_x, 1.9, seg_z), Vector3(0.9, 3.8, 4.2), stone)
		_mesh(root, "box", Vector3(div_x, 3.84, seg_z), Vector3(1.06, 0.16, 4.2), stone_moss)
	_solid_box(root, Vector3(div_x, 3.4, door_c), Vector3(0.9, 1.6, 1.6))
	_mesh(root, "box", Vector3(div_x, 3.25, door_c), Vector3(0.9, 1.3, 1.6), stone_dark)
	_mesh(root, "box", Vector3(div_x, 3.92, door_c), Vector3(1.06, 0.16, 1.7), stone_moss)
	# A carved false-wall slab stands ajar beside the gap and roots hang across it.
	var slab := _mesh(root, "box", Vector3(div_x - 0.12, 1.35, door_c - 1.15), Vector3(0.28, 2.5, 1.25), stone)
	slab.rotation.y = 0.62
	slab.rotation.z = 0.05
	for i in 7:
		var rz := door_c - 0.72 + 0.24 * float(i)
		var root_curtain := _mesh(root, "prism", Vector3(div_x + 0.25, 1.95 - 0.18 * float(i % 2), rz), Vector3(0.16, 2.5 + 0.35 * float(i % 3), 0.24), moss if i % 2 == 0 else leaf_dark)
		root_curtain.rotation.z = 0.05 * sin(float(i) * 1.7)
		root_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		_mesh(root, "box", Vector3(div_x + 0.3, 2.9 - 0.35 * float(i), door_c + 0.3 * float(i - 1)), Vector3(0.1, 0.5, 0.1), rune_glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Columns in the main hall, two intact and two broken.
	for col in [[-84.0, -99.4, 3.6], [-84.0, -92.6, 2.1], [-77.2, -99.4, 3.4], [-77.2, -92.6, 3.6]]:
		var cpos := Vector3(col[0], 0.0, col[1])
		var ch: float = col[2]
		_mesh(root, "cylinder", cpos + Vector3(0.0, ch * 0.5, 0.0), Vector3(0.4, 0.48, ch), stone)
		if ch > 3.0:
			_mesh(root, "box", cpos + Vector3(0.0, 0.16, 0.0), Vector3(1.2, 0.32, 1.2), stone_dark)
			_mesh(root, "box", cpos + Vector3(0.0, ch + 0.12, 0.0), Vector3(1.25, 0.28, 1.25), stone_moss)
		_solid_cylinder(root, cpos + Vector3(0.0, ch * 0.5, 0.0), 0.5, ch)
	# Collapsed roof beams across the main hall, leaving shafts of sky.
	for beam in [[-83.0, 4.25, -98.2, 0.22, 5.2], [-80.0, 4.1, -94.8, 0.5, 4.4], [-76.2, 4.3, -99.0, -0.15, 4.0], [-78.5, 4.45, -92.9, 0.1, 5.6]]:
		var beam_node := _mesh(root, "box", Vector3(beam[0], beam[1], beam[2]), Vector3(6.0, 0.28, 0.34), bark)
		beam_node.rotation.y = PI * 0.5 + float(beam[3])
		_mesh(root, "box", Vector3(beam[0] - 2.2, float(beam[1]) - 0.12, beam[2] + 0.35), Vector3(1.1, 0.2, 1.6), stone_dark)
	# Altar dais and the main reliquary in the hall.
	_mesh(root, "box", Vector3(-84.4, 0.24, door_c), Vector3(2.4, 0.34, 3.0), stone_moss)
	_mesh(root, "box", Vector3(-84.4, 0.44, door_c), Vector3(1.9, 0.14, 2.4), stone)
	_mesh(root, "box", Vector3(-86.2, 2.4, door_c), Vector3(0.12, 1.9, 1.3), _mat(Color(0.36, 0.1, 0.1), 0.92, 0.0, 0.0, SurfaceKit.KIND_CLOTH))
	_mesh(root, "box", Vector3(-86.2, 3.42, door_c), Vector3(0.16, 0.2, 1.5), _mat(Color(0.86, 0.68, 0.3), 0.4, 0.6, 0.0, SurfaceKit.KIND_METAL))
	var hall_cache := StaticBody3D.new()
	hall_cache.set_script(RELIC_CACHE)
	hall_cache.name = "VaultReliquary"
	hall_cache.position = Vector3(-84.4, 0.51, door_c)
	hall_cache.set("cache_name", "The Moss-Crowned Reliquary")
	hall_cache.set("gold", 320)
	hall_cache.set("loot", ["health_greater", "mana_greater", "soulstone", "elixir"])
	hall_cache.set("energy_tint", Color(0.46, 0.92, 0.74))
	root.add_child(hall_cache)
	var hall_light := OmniLight3D.new()
	hall_light.light_color = Color(0.45, 0.9, 0.78)
	hall_light.light_energy = 1.5
	hall_light.omni_range = 10.0
	hall_light.position = Vector3(-82.5, 2.4, door_c)
	root.add_child(hall_light)
	# The hidden sanctum behind the roots: a second, richer reliquary.
	_mesh(root, "cylinder", Vector3(-89.6, 0.1, door_c), Vector3(1.9, 2.2, 0.1), stone_moss)
	var hidden_cache := StaticBody3D.new()
	hidden_cache.set_script(RELIC_CACHE)
	hidden_cache.name = "RootboundReliquary"
	hidden_cache.position = Vector3(-89.6, 0.12, door_c)
	hidden_cache.set("cache_name", "The Rootbound Reliquary")
	hidden_cache.set("gold", 520)
	hidden_cache.set("loot", ["gear_weapon", "gear_relic", "elixir", "elixir"])
	hidden_cache.set("energy_tint", Color(1.0, 0.8, 0.42))
	hidden_cache.set("pedestal_height", 0.42)
	root.add_child(hidden_cache)
	var sanctum_light := OmniLight3D.new()
	sanctum_light.light_color = Color(1.0, 0.76, 0.42)
	sanctum_light.light_energy = 1.4
	sanctum_light.omni_range = 6.5
	sanctum_light.position = Vector3(-89.4, 2.1, door_c)
	root.add_child(sanctum_light)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		_mesh(root, "box", Vector3(-89.6 + cos(a) * 2.0, 0.38, door_c + sin(a) * 1.55), Vector3(0.38, 0.55, 0.38), stone)
		_mesh(root, "sphere", Vector3(-89.6 + cos(a) * 2.0, 0.72, door_c + sin(a) * 1.55), Vector3(0.12, 0.14, 0.12), cap_amber)
	# Vines and roots spilling over the vault's outer walls.
	for i in 9:
		var vx := v_min_x + 1.0 + 2.0 * float(i % 5)
		var vz := v_min_z - 0.45 if i % 2 == 0 else v_max_z + 0.45
		_mesh(root, "prism", Vector3(vx, 2.1 + 0.4 * float(i % 3), vz), Vector3(0.22, 2.6, 0.18), leaf_dark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A weathered signpost by the glade crossing.
	_sign(root, "THE WHISPERWOOD", Vector3(-36.5, 0.0, -67.2), 0.0, 54)
	_mesh(root, "cylinder", Vector3(-36.5, 1.25, -67.2), Vector3(0.09, 0.12, 2.5), bark_light)
	# Warm waylamp at the vault threshold so the doorway reads from the trail.
	for side in [-1.0, 1.0]:
		_mesh(root, "cylinder", Vector3(v_max_x + 1.2, 1.1, door_c + 1.65 * side), Vector3(0.06, 0.1, 2.2), iron)
		_mesh(root, "box", Vector3(v_max_x + 1.2, 2.32, door_c + 1.65 * side), Vector3(0.32, 0.38, 0.32), gold_glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var door_light := OmniLight3D.new()
	door_light.light_color = Color(1.0, 0.74, 0.4)
	door_light.light_energy = 1.5
	door_light.omni_range = 9.0
	door_light.position = Vector3(v_max_x + 1.4, 2.5, door_c)
	root.add_child(door_light)

# ---------------------------------------------------------------------------
# The Cinder Barrow: a scorched stone ring east of the farmlands
# ---------------------------------------------------------------------------

func _build_cinder_barrow() -> void:
	var root := _group("CinderBarrow")
	var center := Vector3(78.0, 0.0, 20.0)
	var ash := _mat(Color(0.32, 0.28, 0.25), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var char_earth := _mat(Color(0.16, 0.12, 0.1), 1.0, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var ember_soil := _mat(Color(0.24, 0.13, 0.09), 0.98, 0.0, 0.0, SurfaceKit.KIND_EARTH)
	var basalt := _mat(Color(0.1, 0.09, 0.1), 0.92, 0.0, 0.0, SurfaceKit.KIND_ROCK)
	var basalt_light := _mat(Color(0.2, 0.17, 0.16), 0.95, 0.0, 0.0, SurfaceKit.KIND_ROCK)
	var ember := _mat(Color(1.0, 0.46, 0.16), 0.4, 0.0, 1.5)
	var ember_gold := _mat(Color(1.0, 0.7, 0.28), 0.4, 0.0, 1.25)
	# Scorched ground: an ash skirt fading into a charred heart.
	_mesh(root, "cylinder", center + Vector3(0.0, 0.03, 0.0), Vector3(7.6, 8.2, 0.06), ash)
	_mesh(root, "cylinder", center + Vector3(0.0, 0.045, 0.0), Vector3(5.4, 6.0, 0.07), ember_soil)
	_mesh(root, "cylinder", center + Vector3(0.0, 0.06, 0.0), Vector3(2.6, 3.0, 0.08), char_earth)
	# Low scorched dais where the Tyrant keeps its watch.
	_mesh(root, "cylinder", center + Vector3(0.0, 0.2, 0.0), Vector3(1.45, 1.7, 0.4), basalt)
	_mesh(root, "cylinder", center + Vector3(0.0, 0.38, 0.0), Vector3(1.2, 1.35, 0.1), char_earth)
	_solid_cylinder(root, center + Vector3(0.0, 0.2, 0.0), 1.55, 0.4)
	for i in 7:
		var angle := TAU * float(i) / 7.0 + 0.3
		_mesh(root, "sphere", center + Vector3(cos(angle) * 1.95, 0.14, sin(angle) * 1.95), Vector3(0.17, 0.1, 0.17), ember if i % 2 == 0 else ember_gold).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Leaning ring of fire-scarred monoliths with glowing seams on the inner face.
	for i in 8:
		var angle := TAU * float(i) / 8.0 + 0.28
		var reach := 5.6 + 0.35 * sin(float(i) * 2.1)
		var pos := center + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		var height := 2.5 + 0.6 * float((i * 3) % 4)
		var mono := _mesh(root, "prism", pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.95, height, 0.62), basalt if i % 2 == 0 else basalt_light)
		mono.rotation.y = -angle + PI * 0.5
		mono.rotation.z = cos(angle) * 0.16 + sin(float(i) * 1.7) * 0.07
		var inward := (center - pos).normalized()
		var seam := _mesh(root, "box", pos + Vector3(0.0, height * 0.58, 0.0) + inward * 0.34, Vector3(0.16, height * 0.34, 0.05), ember if i % 2 == 0 else ember_gold)
		seam.rotation.y = -angle + PI * 0.5
		seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_solid_box(root, pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.85, height, 0.6))
	# Charred stumps and fallen branches marking the old fire line.
	for sp in [center + Vector3(-6.9, 0.0, -2.4), center + Vector3(6.4, 0.0, 3.8), center + Vector3(-4.2, 0.0, 6.9)]:
		var sph: Vector3 = sp
		var trunk := _mesh(root, "cylinder", sph + Vector3(0.0, 0.9, 0.0), Vector3(0.14, 0.3, 1.8), basalt)
		trunk.rotation.z = 0.1
		var bough := _mesh(root, "cylinder", sph + Vector3(0.35, 1.55, 0.1), Vector3(0.05, 0.1, 1.3), basalt)
		bough.rotation.z = -0.9
		_solid_cylinder(root, sph + Vector3(0.0, 0.9, 0.0), 0.34, 1.8)
	# Ember light and drifting cinders over the whole ring.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.46, 0.2)
	light.light_energy = 1.5
	light.omni_range = 11.0
	light.position = center + Vector3(0.0, 1.9, 0.0)
	root.add_child(light)
	_firefly_swarm(root, center + Vector3(0.0, 1.3, 0.0), 12, 5.5, Color(1.0, 0.5, 0.2))
	# A warning signpost beside the farm lane heading east towards the ring.
	_sign(root, "THE CINDER BARROW", Vector3(66.5, 1.85, 21.5), -0.35, 42)
	_mesh(root, "cylinder", Vector3(66.5, 1.0, 21.5), Vector3(0.07, 0.1, 2.0), basalt)

# ---------------------------------------------------------------------------
# Boundaries
# ---------------------------------------------------------------------------

func _build_boundaries() -> void:
	var root := _group("Boundaries")
	var hidden := _mat(Color(0.2, 0.2, 0.2), 1.0)
	# The playable Reach runs from the north road (z = 41) all the way past
	# the barrows to the Hollow Crown's far edge (z = -215). Its old east and
	# west walls now have real gates: the east wall opens onto the farmlands
	# and castle causeway (z -26..31), the west wall opens into the Whisperwood
	# (z -112..-44). Everything else stays sealed to the map's edges.
	var reach_length := 41.0 - HOLLOW_CROWN_FAR_EDGE
	var reach_center := (41.0 + HOLLOW_CROWN_FAR_EDGE) * 0.5
	# West wall: south of Whisperwood, and north of Whisperwood.
	_make_wall(root, Vector3(-31.0, 2.5, -163.5), Vector3(1.0, 5.0, 103.0), hidden, false)
	_make_wall(root, Vector3(-31.0, 2.5, -1.5), Vector3(1.0, 5.0, 85.0), hidden, false)
	# East wall: south of the farm gate, and north of it.
	_make_wall(root, Vector3(31.0, 2.5, -120.5), Vector3(1.0, 5.0, 189.0), hidden, false)
	_make_wall(root, Vector3(31.0, 2.5, 36.0), Vector3(1.0, 5.0, 10.0), hidden, false)
	_make_wall(root, Vector3(0.0, 2.5, 41.0), Vector3(62.0, 5.0, 1.0), hidden, false)
	# Farmlands pocket: north edge, east edge, south edge (x 31..100, z -42..41).
	_make_wall(root, Vector3(65.5, 2.5, 41.0), Vector3(69.0, 5.0, 1.0), hidden, false)
	_make_wall(root, Vector3(100.0, 2.5, -0.5), Vector3(1.0, 5.0, 83.0), hidden, false)
	_make_wall(root, Vector3(65.5, 2.5, -42.0), Vector3(69.0, 5.0, 1.0), hidden, false)
	_make_wall(root, Vector3(0.0, 2.5, HOLLOW_CROWN_FAR_EDGE), Vector3(62.0, 5.0, 1.0), hidden, false)
	# Whisperwood pocket: west edge, north edge, south edge (x -96..-31, z -112..-44).
	_make_wall(root, Vector3(-96.0, 2.5, -78.0), Vector3(1.0, 5.0, 68.0), hidden, false)
	_make_wall(root, Vector3(-63.5, 2.5, -44.0), Vector3(65.0, 5.0, 1.0), hidden, false)
	_make_wall(root, Vector3(-63.5, 2.5, -112.0), Vector3(65.0, 5.0, 1.0), hidden, false)
	# Keep the far southern corners watertight.
	_make_wall(root, Vector3(-96.0, 2.5, -163.5), Vector3(1.0, 5.0, 103.0), hidden, false)
	_make_wall(root, Vector3(-63.5, 2.5, HOLLOW_CROWN_FAR_EDGE), Vector3(65.0, 5.0, 1.0), hidden, false)

# ---------------------------------------------------------------------------
# Shared props
# ---------------------------------------------------------------------------

func _make_house(parent: Node3D, position: Vector3, size: Vector3, wall_color: Color, roof_color: Color, yaw: float, label_text: String, trim_color: Color, door_light := false) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)

	var stone := _mat(Color(0.35, 0.34, 0.31), 0.98, 0.0, 0.0, SurfaceKit.KIND_MASONRY)
	var wood := _mat(Color(0.24, 0.16, 0.09), 0.95, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var wall_mat := _mat(wall_color, 0.96, 0.0, 0.0, SurfaceKit.KIND_MASONRY if wall_color.v > 0.42 else SurfaceKit.KIND_PLANKS)
	var roof_mat := _mat(roof_color, 0.92, 0.0, 0.0, SurfaceKit.KIND_SHINGLES)
	var trim := _mat(trim_color, 0.7, 0.1, 0.0, SurfaceKit.KIND_PLANKS if trim_color.v < 0.5 else SurfaceKit.KIND_METAL)
	var glow := _mat(Color(1.0, 0.74, 0.36), 0.4, 0.0, 1.5)

	_mesh(pivot, "box", Vector3(0.0, 0.15, 0.0), Vector3(size.x + 0.6, 0.3, size.z + 0.6), stone)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	pivot.add_child(body)
	_mesh(body, "box", Vector3(0.0, size.y * 0.5 + 0.1, 0.0), size, wall_mat)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, size.y * 0.5 + 0.1, 0.0)
	body.add_child(collision)

	var roof_height := maxf(1.1, size.x * 0.26)
	_mesh(pivot, "prism", Vector3(0.0, size.y + 0.1 + roof_height * 0.5, 0.0), Vector3(size.x + 1.2, roof_height, size.z + 1.2), roof_mat)
	_mesh(pivot, "box", Vector3(0.0, size.y + 0.12 + roof_height, 0.0), Vector3(size.x + 0.5, 0.12, 0.22), roof_mat)
	# Door, frame and steps face local +Z.
	_mesh(pivot, "box", Vector3(0.0, 1.05, size.z * 0.5 + 0.05), Vector3(1.15, 2.1, 0.16), wood)
	_mesh(pivot, "box", Vector3(0.0, 2.18, size.z * 0.5 + 0.04), Vector3(1.55, 0.18, 0.22), trim)
	_mesh(pivot, "box", Vector3(0.0, 0.15, size.z * 0.5 + 0.6), Vector3(1.8, 0.3, 0.9), stone)
	for sx in [-1, 1]:
		_mesh(pivot, "box", Vector3(0.62 * float(sx), 1.05, size.z * 0.5 + 0.06), Vector3(0.12, 2.1, 0.12), trim)
	# Windows to either side of the door.
	for sx in [-1, 1]:
		_mesh(pivot, "box", Vector3(size.x * 0.28 * float(sx), size.y * 0.62, size.z * 0.5 + 0.06), Vector3(0.95, 0.9, 0.1), glow)
		_mesh(pivot, "box", Vector3(size.x * 0.28 * float(sx), size.y * 0.62, size.z * 0.5 + 0.12), Vector3(1.05, 0.08, 0.08), wood)
		_mesh(pivot, "box", Vector3(size.x * 0.28 * float(sx), size.y * 0.62, size.z * 0.5 + 0.12), Vector3(0.08, 1.0, 0.08), wood)
	# Corner timbers.
	for sx in [-1, 1]:
		_mesh(pivot, "box", Vector3(size.x * 0.47 * float(sx), size.y * 0.5 + 0.1, size.z * 0.5 + 0.03), Vector3(0.16, size.y, 0.12), trim)
	_mesh(pivot, "box", Vector3(0.0, size.y * 0.94, size.z * 0.5 + 0.03), Vector3(size.x, 0.16, 0.12), trim)
	# Chimney and its smoke-stained cap.
	var chimney_x := size.x * 0.28
	_mesh(pivot, "box", Vector3(chimney_x, size.y + roof_height * 0.95, -0.4), Vector3(0.62, 1.4, 0.62), stone)
	_mesh(pivot, "box", Vector3(chimney_x, size.y + roof_height * 1.65, -0.4), Vector3(0.74, 0.16, 0.74), wood)
	# Hearth smoke curls from the pot, each house on its own beat.
	_chimney_smoke(pivot, Vector3(chimney_x, size.y + roof_height * 1.8, -0.4))
	# Door lanterns, window flower boxes and a split-log pile: the small signs
	# that a house is lived in rather than merely built.
	var front := size.z * 0.5
	var iron := _mat(Color(0.2, 0.2, 0.2), 0.5, 0.6, 0.0, SurfaceKit.KIND_METAL)
	var petal_options := [
		Color(0.86, 0.46, 0.5), Color(0.9, 0.78, 0.32),
		Color(0.66, 0.8, 0.92), Color(0.74, 0.5, 0.8),
	]
	for sx in [-1, 1]:
		var arm_x := 0.92 * float(sx)
		_mesh(pivot, "box", Vector3(arm_x, 2.62, front + 0.2), Vector3(0.06, 0.06, 0.46), iron)
		_mesh(pivot, "cylinder", Vector3(arm_x, 2.4, front + 0.39), Vector3(0.018, 0.018, 0.3), iron)
		var lantern := _mesh(pivot, "box", Vector3(arm_x, 2.14, front + 0.39), Vector3(0.22, 0.3, 0.22), glow)
		lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh(pivot, "prism", Vector3(arm_x, 2.34, front + 0.39), Vector3(0.28, 0.16, 0.28), iron)
		if door_light and sx > 0:
			var lantern_light := OmniLight3D.new()
			lantern_light.light_color = Color(1.0, 0.7, 0.38)
			lantern_light.light_energy = 0.6
			lantern_light.omni_range = 4.6
			lantern_light.position = Vector3(arm_x, 2.1, front + 0.5)
			pivot.add_child(lantern_light)
		# Window flower box, bright enough to catch the eye from the road.
		var box_x := size.x * 0.28 * float(sx)
		var box_y := size.y * 0.62 - 0.62
		_mesh(pivot, "box", Vector3(box_x, box_y, front + 0.16), Vector3(0.98, 0.18, 0.26), wood)
		for i in 3:
			var petal_color: Color = petal_options[(i + (1 if sx > 0 else 0)) % petal_options.size()]
			var petal := _mesh(pivot, "sphere", Vector3(box_x - 0.3 + 0.3 * float(i), box_y + 0.15, front + 0.2), Vector3(0.08, 0.1, 0.08), _color_mat(petal_color))
			petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A leaning woodpile against one gable, varied per house.
	var house_seed := int(absf(position.x) * 31.0 + absf(position.z) * 17.0)
	if house_seed % 3 != 0:
		var bark := _mat(Color(0.36, 0.26, 0.15), 1.0)
		var cut_face := _mat(Color(0.62, 0.5, 0.32), 1.0)
		var side_x := -size.x * 0.5 - 0.55
		for row in 3:
			for i in (3 - row):
				var log_z := -0.55 + 0.55 * float(i) + 0.28 * float(row)
				var y := 0.16 + 0.26 * float(row)
				var log := _mesh(pivot, "cylinder", Vector3(side_x, y, log_z), Vector3(0.22, 0.22, 1.0), bark)
				log.rotation.z = PI * 0.5
				_mesh(pivot, "cylinder", Vector3(side_x + 0.5, y, log_z), Vector3(0.2, 0.2, 0.05), cut_face).rotation.z = PI * 0.5
	if not label_text.is_empty():
		_sign(pivot, label_text, Vector3(0.0, minf(size.y + 0.4, 3.0), size.z * 0.5 + 0.22), 0.0, 58)
	return pivot

func _make_stall(parent: Node3D, position: Vector3, yaw: float, cloth_color: Color, label_text: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.33, 0.22, 0.12), 0.95, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var cloth := _mat(cloth_color, 0.92, 0.0, 0.0, SurfaceKit.KIND_CLOTH)
	var cloth_light := _mat(cloth_color.lightened(0.16), 0.92, 0.0, 0.0, SurfaceKit.KIND_CLOTH)
	var trim := _mat(Color(0.66, 0.52, 0.27), 0.7, 0.0, 0.0, SurfaceKit.KIND_CLOTH)

	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_mesh(pivot, "cylinder", Vector3(1.55 * float(sx), 1.3, 0.9 * float(sz)), Vector3(0.07, 0.09, 2.6), wood)
	# Counter with a collision body so the stall feels solid.
	var counter := StaticBody3D.new()
	counter.collision_layer = 1
	counter.collision_mask = 1
	pivot.add_child(counter)
	_mesh(counter, "box", Vector3(0.0, 0.62, 0.55), Vector3(3.2, 1.05, 1.5), wood)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 1.05, 1.5)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 0.62, 0.55)
	counter.add_child(collision)
	_mesh(pivot, "box", Vector3(0.0, 1.18, 0.55), Vector3(3.4, 0.1, 1.7), cloth_light)
	# Striped awning.
	_mesh(pivot, "box", Vector3(0.0, 2.48, 0.0), Vector3(3.9, 0.09, 2.5), cloth)
	var trim_strip := _mesh(pivot, "box", Vector3(0.0, 2.4, -1.2), Vector3(3.9, 0.3, 0.08), trim)
	trim_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		_mesh(pivot, "box", Vector3(-1.45 + 0.97 * float(i), 2.4, 1.24), Vector3(0.12, 0.3, 0.06), cloth_light)
	for i in 3:
		_mesh(pivot, "box", Vector3(-0.7 + 0.7 * float(i), 2.1, 1.18), Vector3(0.5, 0.5, 0.05), cloth_light)
	# Hanging herb bundles and a shallow basket of wares on the counter.
	var herb := _mat(Color(0.3, 0.46, 0.22), 0.95, 0.0, 0.0, SurfaceKit.KIND_FOLIAGE)
	var wicker := _mat(Color(0.54, 0.4, 0.21), 0.98, 0.0, 0.0, SurfaceKit.KIND_HAY)
	for i in 3:
		_mesh(pivot, "cylinder", Vector3(-0.85 + 0.85 * float(i), 1.94, 1.02), Vector3(0.06, 0.05, 0.36), herb)
		_mesh(pivot, "box", Vector3(-0.85 + 0.85 * float(i), 2.13, 1.02), Vector3(0.16, 0.03, 0.03), trim)
	var basket := _mesh(pivot, "cylinder", Vector3(-0.55, 1.3, 0.55), Vector3(0.34, 0.27, 0.18), wicker)
	basket.scale = Vector3(1.0, 1.0, 0.82)
	for i in 3:
		_mesh(pivot, "sphere", Vector3(-0.72 + 0.17 * float(i), 1.42, 0.55), Vector3(0.09, 0.1, 0.09), _color_mat(Color(0.7, 0.34, 0.16) if i % 2 == 0 else Color(0.82, 0.68, 0.26)))
	_sign(pivot, label_text, Vector3(0.0, 2.95, 0.05), 0.0, 50)
	return pivot

func _make_lamp(parent: Node3D, position: Vector3) -> void:
	var wood := _mat(Color(0.24, 0.17, 0.1), 0.95, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var iron := _mat(Color(0.2, 0.2, 0.2), 0.5, 0.6, 0.0, SurfaceKit.KIND_METAL)
	var glow := _mat(Color(1.0, 0.72, 0.36), 0.35, 0.0, 1.8)
	_mesh(parent, "cylinder", position + Vector3(0.0, 1.55, 0.0), Vector3(0.07, 0.1, 3.1), wood)
	_mesh(parent, "box", position + Vector3(0.0, 3.08, 0.0), Vector3(0.9, 0.1, 0.1), iron)
	var lantern := _mesh(parent, "box", position + Vector3(0.38, 2.86, 0.0), Vector3(0.28, 0.38, 0.28), glow)
	lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(parent, "prism", position + Vector3(0.38, 3.12, 0.0), Vector3(0.36, 0.22, 0.36), iron)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.36)
	light.light_energy = 0.85
	light.omni_range = 6.0
	light.position = position + Vector3(0.38, 2.8, 0.0)
	parent.add_child(light)
	_mesh(parent, "cylinder", position + Vector3(0.0, 0.08, 0.0), Vector3(0.3, 0.36, 0.16), iron)

func _make_bench(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.34, 0.22, 0.12), 0.95)
	for sx in [-1, 1]:
		_mesh(pivot, "box", Vector3(0.65 * float(sx), 0.25, 0.0), Vector3(0.16, 0.5, 0.5), wood)
	_mesh(pivot, "box", Vector3(0.0, 0.55, 0.0), Vector3(1.7, 0.12, 0.55), wood)
	_mesh(pivot, "box", Vector3(0.0, 0.92, 0.22), Vector3(1.7, 0.5, 0.1), wood)

func _make_notice_board(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.28, 0.18, 0.1), 0.95, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var paper := _mat(Color(0.85, 0.8, 0.66), 0.95, 0.0, 0.0, SurfaceKit.KIND_CLOTH)
	for sx in [-1, 1]:
		_mesh(pivot, "cylinder", Vector3(0.75 * float(sx), 1.25, 0.0), Vector3(0.07, 0.09, 2.5), wood)
	_mesh(pivot, "box", Vector3(0.0, 1.6, 0.0), Vector3(1.9, 1.2, 0.12), wood)
	for i in 3:
		_mesh(pivot, "box", Vector3(-0.5 + 0.5 * float(i), 1.72, 0.08), Vector3(0.36, 0.5, 0.02), paper)

func _make_fence(parent: Node3D, position: Vector3, yaw: float) -> void:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	var wood := _mat(Color(0.33, 0.23, 0.12), 0.98, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	_mesh(pivot, "box", Vector3(-3.0, 0.55, 0.0), Vector3(0.14, 1.1, 0.14), wood)
	_mesh(pivot, "box", Vector3(3.0, 0.55, 0.0), Vector3(0.14, 1.1, 0.14), wood)
	_mesh(pivot, "box", Vector3(0.0, 0.85, 0.0), Vector3(6.0, 0.1, 0.08), wood)
	_mesh(pivot, "box", Vector3(0.0, 0.5, 0.0), Vector3(6.0, 0.1, 0.08), wood)

func _solid_box(parent: Node3D, center: Vector3, size: Vector3, rot_z := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = center
	body.rotation.z = rot_z
	parent.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body

func _solid_cylinder(parent: Node3D, center: Vector3, radius: float, height: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = center
	parent.add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body

func _make_wall(parent: Node3D, center: Vector3, size: Vector3, material: Material, visible_mesh: bool) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	if visible_mesh:
		_mesh(body, "box", center, size, material)
		# A mossy cap makes the town wall read as old stone.
		_mesh(body, "box", center + Vector3(0.0, size.y * 0.5 + 0.08, 0.0), Vector3(size.x, 0.16, size.z + 0.2), _mat(Color(0.27, 0.33, 0.2), 1.0))
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = center
	body.add_child(collision)

func _make_tree(parent: Node3D, position: Vector3, scale: float) -> void:
	var tree := TREE.instantiate() as Node3D
	tree.position = position
	tree.rotation.y = _rng.randf() * TAU
	tree.scale = Vector3(scale, scale * _rng.randf_range(0.92, 1.12), scale)
	parent.add_child(tree)

func _barrel(parent: Node3D, position: Vector3, scale: float) -> void:
	var wood := _mat(Color(0.35, 0.23, 0.12), 0.95, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var hoop := _mat(Color(0.3, 0.31, 0.32), 0.5, 0.5, 0.0, SurfaceKit.KIND_METAL)
	var barrel := _mesh(parent, "cylinder", position + Vector3(0.0, 0.5 * scale, 0.0), Vector3(0.32 * scale, 0.28 * scale, 1.0 * scale), wood)
	barrel.scale = Vector3(1.0, 1.0, 0.92)
	for y in [0.2, 0.5, 0.8]:
		var ring := _mesh(parent, "cylinder", position + Vector3(0.0, y * scale, 0.0), Vector3(0.325 * scale, 0.325 * scale, 0.06), hoop)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _crate(parent: Node3D, position: Vector3, scale: float, yaw: float) -> void:
	var wood := _mat(Color(0.42, 0.3, 0.16), 0.95, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var trim := _mat(Color(0.28, 0.19, 0.1), 0.98, 0.0, 0.0, SurfaceKit.KIND_PLANKS)
	var crate := _mesh(parent, "box", position + Vector3(0.0, 0.32 * scale, 0.0), Vector3(0.64 * scale, 0.64 * scale, 0.64 * scale), wood)
	crate.rotation.y = yaw
	_mesh(parent, "box", position + Vector3(0.0, 0.65 * scale, 0.0), Vector3(0.68 * scale, 0.05, 0.68 * scale), trim).rotation.y = yaw

func _hay(parent: Node3D, position: Vector3, scale: float) -> void:
	var straw := _mat(Color(0.7, 0.58, 0.3), 1.0, 0.0, 0.0, SurfaceKit.KIND_HAY)
	var bale := _mesh(parent, "cylinder", position + Vector3(0.0, 0.3 * scale, 0.0), Vector3(0.55 * scale, 0.55 * scale, 0.8 * scale), straw)
	bale.rotation.z = PI * 0.5
	bale.rotation.y = _rng.randf() * TAU
	_mesh(parent, "box", position + Vector3(0.0, 0.62 * scale, 0.0), Vector3(0.4, 0.04, 1.4 * scale), straw).rotation.y = bale.rotation.y

func _sign(parent: Node3D, text: String, position: Vector3, yaw: float, font_size := 58) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.0042
	label.outline_size = 18
	label.outline_modulate = Color(0.06, 0.04, 0.02, 1.0)
	label.modulate = Color(0.92, 0.82, 0.58, 1.0)
	label.position = position
	label.rotation.y = yaw
	label.no_depth_test = false
	parent.add_child(label)
	return label

func _group(group_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = group_name
	add_child(node)
	return node

func _mesh(parent: Node3D, shape: String, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh: PrimitiveMesh
	match shape:
		"box":
			var box := BoxMesh.new()
			box.size = size
			mesh = box
		"cylinder":
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = size.x
			cylinder.bottom_radius = size.y
			cylinder.height = size.z
			cylinder.radial_segments = 10
			cylinder.rings = 2
			mesh = cylinder
		"prism":
			var prism := PrismMesh.new()
			prism.size = size
			mesh = prism
		_:
			var sphere := SphereMesh.new()
			sphere.radius = size.x
			sphere.height = size.y * 2.0
			sphere.radial_segments = 10
			sphere.rings = 5
			mesh = sphere
	mesh.material = material
	node.mesh = mesh
	node.position = position
	parent.add_child(node)
	return node

func _mat(color: Color, roughness: float, metallic := 0.0, emission := 0.0, kind := -1) -> Material:
	var resolved_kind := kind
	if resolved_kind < 0:
		resolved_kind = SurfaceKit.infer_kind(color, roughness, metallic)
	var key := "%s|%.2f|%.2f|%.2f|%d" % [color.to_html(), roughness, metallic, emission, resolved_kind]
	if _materials.has(key):
		return _materials[key]
	var material: Material
	var opts := {"noise_offset": float(resolved_kind) * 1.37}
	if emission > 0.0:
		# Emissive world props (mushroom caps, rune seams, coals, lamps) keep their
		# procedural grain and glow through the shared shader instead of flattening
		# into unshaded solid discs.
		opts["emission"] = color
		opts["emission_energy"] = emission * 0.82
		material = SurfaceKit.make(color * 0.5, roughness, metallic, resolved_kind, opts)
	else:
		material = SurfaceKit.make(color, roughness, metallic, resolved_kind, opts)
	_materials[key] = material
	return material
