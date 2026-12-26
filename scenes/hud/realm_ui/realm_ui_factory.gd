class_name RealmUIFactory
extends RefCounted

## Instantiates the dedicated merchant / forge overlay for any of the ten
## realms. Every realm owns its own script under `scenes/hud/realm_ui/`.

const SHOPS := {
	"hearthmere": preload("res://scenes/hud/realm_ui/shop_hearthmere.gd"),
	"furrows": preload("res://scenes/hud/realm_ui/shop_furrows.gd"),
	"tideglass": preload("res://scenes/hud/realm_ui/shop_tideglass.gd"),
	"whisperwood": preload("res://scenes/hud/realm_ui/shop_whisperwood.gd"),
	"greyspire": preload("res://scenes/hud/realm_ui/shop_greyspire.gd"),
	"frostspine": preload("res://scenes/hud/realm_ui/shop_frostspine.gd"),
	"cinder": preload("res://scenes/hud/realm_ui/shop_cinder.gd"),
	"barrows": preload("res://scenes/hud/realm_ui/shop_barrows.gd"),
	"skyhold": preload("res://scenes/hud/realm_ui/shop_skyhold.gd"),
	"crown": preload("res://scenes/hud/realm_ui/shop_crown.gd"),
}

const FORGES := {
	"hearthmere": preload("res://scenes/hud/realm_ui/forge_hearthmere.gd"),
	"furrows": preload("res://scenes/hud/realm_ui/forge_furrows.gd"),
	"tideglass": preload("res://scenes/hud/realm_ui/forge_tideglass.gd"),
	"whisperwood": preload("res://scenes/hud/realm_ui/forge_whisperwood.gd"),
	"greyspire": preload("res://scenes/hud/realm_ui/forge_greyspire.gd"),
	"frostspine": preload("res://scenes/hud/realm_ui/forge_frostspine.gd"),
	"cinder": preload("res://scenes/hud/realm_ui/forge_cinder.gd"),
	"barrows": preload("res://scenes/hud/realm_ui/forge_barrows.gd"),
	"skyhold": preload("res://scenes/hud/realm_ui/forge_skyhold.gd"),
	"crown": preload("res://scenes/hud/realm_ui/forge_crown.gd"),
}

static func create_shop(region_id: String) -> RealmShopUI:
	var script: GDScript = SHOPS.get(region_id, SHOPS["hearthmere"])
	return script.new() as RealmShopUI

static func create_forge(region_id: String) -> RealmForgeUI:
	var script: GDScript = FORGES.get(region_id, FORGES["hearthmere"])
	return script.new() as RealmForgeUI

static func shop_script_id(region_id: String) -> String:
	var script: GDScript = SHOPS.get(region_id, SHOPS["hearthmere"])
	return str(script.resource_path)

static func forge_script_id(region_id: String) -> String:
	var script: GDScript = FORGES.get(region_id, FORGES["hearthmere"])
	return str(script.resource_path)
