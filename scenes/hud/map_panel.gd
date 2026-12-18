class_name MapPanel
extends OverlayPanel

## A large, live chart of the Verdant Reach. It shares the main world with the
## minimap, so it shows the actual town, gate road, Thorned Field, wayshrine and
## the Warden's far clearing rather than a painted approximation.

const MINIMAP_OVERLAY := preload("res://scenes/hud/minimap_overlay.gd")

const HOLLOW_ENTRANCE := Vector3(-20.0, 0.0, -76.0)
const SHRINE_POSITION := Vector3(-6.0, 0.0, -74.0)
const HOLLOW_CROWN_Z := -157.0
const BARROWS_Z := -111.0
const WARDEN_Z := -86.0
const FIELD_Z := -31.0
const CINDER_BARROW := Vector3(78.0, 0.0, 20.0)

var _camera: Camera3D
var _player: Node3D
var _coord_label: Label
var _zone_label: Label
var _viewport: SubViewport

func _ready() -> void:
	title = "THE EIGHT REALMS OF ELDER SIGIL"
	subtitle = "CHARTED LANDS  ·  DAY 3, DUSK  ·  THE WAYGATE NETWORK"
	panel_size = Vector2(900.0, 650.0)
	super._ready()

func _build_content() -> void:
	add_paragraph("A living chart of the Reach, drawn by lamplight. Eight realms circle one another through the waygate network: every realm raises a rune arch whose sigil opens the travel chart, so a hero can walk from Hearthmere's lanterns to the far barrows in a single step. Each realm also keeps its own ritual boon — a brazier, wreath, banner, fae ring, font, ember chain, grave lantern or echo obelisk — that grants gold, experience and healing once called, then rests before it answers again.", MUTED, 12)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0.0, 360.0)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_child(holder)

	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(container)

	_viewport = SubViewport.new()
	_viewport.handle_input_locally = false
	_viewport.size = Vector2i(820, 360)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.transparent_bg = false
	container.add_child(_viewport)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 74.0
	_camera.near = 0.1
	_camera.far = 180.0
	_camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_camera.current = true
	_viewport.add_child(_camera)

	var overlay := Control.new()
	overlay.set_script(MINIMAP_OVERLAY)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(overlay)

	add_rule()
	add_heading("FIELD NOTES")
	add_paragraph("Hearthmere's plaza holds the fountain, Mira's market stall and Bran's forge; Elder Rowan keeps the hall at its head. The bread oven and chapel bell mark the north green, and the bee skeps hum beside the chapel wall. South of the gate, briar wolves and mosslings work the field, and the wayshrine stands among leaning stones southwest of the road. A briar-sealed cave mouth waits in the western rocks between the shrine and the field road, opening only once the shrine burns. A poacher's camp waits in the western briars, a memorial stands below the ruined arch, and an old orchard and grave row keep the field's quiet corners. The Briar Warden sleeps in the far clearing until the shrine is lit, then returns after a time once felled. Past the field's southern edge, burning gateposts mark the Ashen Barrows — ember hounds, cinder imps and grave-frost wights keep the mounds, and their King sleeps angry at the arena's heart. Beyond the barrows, a wall of black glass opens onto the Hollow Crown: obsidian stalkers, hollow acolytes and cinder colossi guard the Sovereign's throne. The crown-gate yields only to a hero who has broken the barrow king. Two newer paths open the Reach's quiet corners: east past the farm gate lie the Golden Furrows, the windmill and the causeway up to Greyspire Keep, whose courtyard wakes the Grave Knight, while a scorched stone ring northeast of the fields holds the Ember Tyrant. West of the field, a gap in the wall enters the Whisperwood — an elder forest of luminous mushrooms, a fae ring, rune-carved standing stones and a Cinder Revenant, with the ruined Moss-Crowned Vault hidden among the trees; the Rimebound Wraith guards its hall, and a root-curtained gap in the western wall hides a second, richer reliquary. Only a hero a few levels hard should cross the thresholds.", PARCHMENT, 12)
	var row := add_row("POSITION", "", GOLD)
	_coord_label = row.get_child(1) as Label
	var zone_row := add_row("ZONE", "HEARTHMERE", GOLD)
	_zone_label = zone_row.get_child(1) as Label
	add_row("WAYGATE NETWORK", "EIGHT REALMS  ·  ONE ARCH IN EACH  ·  INTERACT TO TRAVEL", GOLD_BRIGHT)
	add_row("HEARTHMERE", "WAYGATE BESIDE THE SOUTH APPROACH  ·  RITUAL: OATH BRAZIER", GOLD_BRIGHT)
	add_row("THE SOUTH GATE", "TOMAS KEEPS THE WATCH  ·  ROAD THROUGH THE THORNED FIELD", GOLD_BRIGHT)
	add_row("THE THORNED FIELD", "MOSSLINGS  ·  BRIAR WOLVES  ·  WISPS  ·  POACHER'S CAMP", GOLD_BRIGHT)
	add_row("THE WAYSHRINE", "SOUTHWEST OF THE ROAD  ·  BLESSING WHEN LIT", GOLD_BRIGHT)
	add_row("THE OLD ORCHARD", "EAST OF THE FIELD ROAD  ·  GRAVES BESIDE IT", GOLD_BRIGHT)
	add_row("THE WARDEN'S CLEARING", "FAR SOUTH  ·  SEALED UNTIL THE SHRINE WAKES", GOLD_BRIGHT)
	add_row("THE BRIAR HOLLOW", "WESTERN ROCKS  ·  CAVE SEALED UNTIL THE SHRINE BURNS", GOLD_BRIGHT)
	add_row("THE UNDER-REACH", "BELOW THE HOLLOW  ·  OPEN AFTER ROWAN'S QUEST", GOLD_BRIGHT)
	add_row("THE GOLDEN FURROWS", "EAST FARM GATE  ·  WHEAT  ·  PADDOCK  ·  TURNING MILL  ·  RITUAL: HARVEST WREATH", GOLD_BRIGHT)
	add_row("GREYSPIRE KEEP", "EASTERN MOTTE  ·  CAUSEWAY  ·  THE GRAVE KNIGHT  ·  RITUAL: KEEP BANNER", GOLD_BRIGHT)
	add_row("THE CINDER BARROW", "NORTHEAST FIELDS  ·  FIRE-SCARRED RING  ·  THE EMBER TYRANT  ·  RITUAL: EMBER CHAIN BRAZIER", GOLD_BRIGHT)
	add_row("THE WHISPERWOOD", "WEST GATE  ·  FAE RING  ·  THE CINDER REVENANT  ·  RITUAL: FAE RING", GOLD_BRIGHT)
	add_row("THE MOSS-CROWNED VAULT", "WEST WOOD  ·  RELIQUARIES  ·  THE RIMEBOUND WRAITH  ·  RITUAL: MOSSBOUND FONT", GOLD_BRIGHT)
	add_row("THE ASHEN BARROWS", "THE SCORCHED SOUTH  ·  THE BARROW KING  ·  RITUAL: GRAVE LANTERN", GOLD_BRIGHT)
	add_row("THE HOLLOW CROWN", "BEYOND THE CROWN-GATE  ·  THE SOVEREIGN  ·  RITUAL: ECHO OBELISK", GOLD_BRIGHT)

	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _viewport != null and get_viewport() != null:
		_viewport.world_3d = get_viewport().world_3d
	_update_camera()

func _process(delta: float) -> void:
	if _camera == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_update_camera(delta)

func _update_camera(delta := 0.0) -> void:
	if _camera == null:
		return
	if _player != null:
		var target := Vector3(_player.global_position.x, 40.0, _player.global_position.z)
		if delta <= 0.0 or _camera.global_position.distance_squared_to(target) > 6400.0:
			_camera.global_position = target
		else:
			_camera.global_position = _camera.global_position.lerp(target, 1.0 - exp(-7.0 * delta))
		if _coord_label != null:
			_coord_label.text = "%d, %d" % [roundi(_player.global_position.x), roundi(_player.global_position.z)]
		if _zone_label != null:
			_zone_label.text = _zone_name(_player.global_position)
	else:
		_camera.global_position = Vector3(0.0, 40.0, 0.0)

func _zone_name(position: Vector3) -> String:
	# Newer pockets are resolved by x first: the vault sits inside the wood,
	# the Cinder Barrow northeast of the farm, and the keep above the motte.
	if position.x > -93.0 and position.x < -66.5 and position.z > -103.0 and position.z < -85.5:
		return "THE MOSS-CROWNED VAULT"
	if position.x < -31.0:
		return "THE WHISPERWOOD"
	if position.distance_to(CINDER_BARROW) < 15.5:
		return "THE CINDER BARROW"
	if position.x >= 50.5 and position.z < 6.0:
		return "GREYSPIRE KEEP"
	if position.x > 31.0:
		return "THE GOLDEN FURROWS"
	if position.z < HOLLOW_CROWN_Z:
		return "THE HOLLOW CROWN"
	if position.z < BARROWS_Z:
		return "THE ASHEN BARROWS"
	if position.z < WARDEN_Z:
		return "THE WARDEN'S CLEARING"
	if position.distance_to(HOLLOW_ENTRANCE) < 11.0:
		return "THE BRIAR HOLLOW"
	if position.distance_to(SHRINE_POSITION) < 14.0:
		return "THE WAYSHRINE"
	if position.z < FIELD_Z:
		return "THE THORNED FIELD"
	return "HEARTHMERE"

func open() -> void:
	super.open()
	_update_camera()
