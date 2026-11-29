class_name SettingsStore
extends RefCounted

## Tiny persistent preference file shared by the settings page and the HUD.
## Kept separate from the run save so display and audio choices survive a new
## game. Godot's ConfigFile is plain-text and safe to rewrite on every toggle.

const CONFIG_PATH := "user://settings.cfg"
const SECTION := "wayfarer"

const DEFAULTS := {
	"fullscreen": false,
	"volume": 100.0,
	"hints": true,
	"vignette": true,
	"camera_sensitivity": 1.0,
}

static func load_all() -> Dictionary:
	var values := DEFAULTS.duplicate(true)
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return values
	for key in values.keys():
		values[key] = config.get_value(SECTION, key, values[key])
	return values

static func save_all(values: Dictionary) -> void:
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	for key in DEFAULTS.keys():
		if values.has(key):
			config.set_value(SECTION, key, values[key])
	config.save(CONFIG_PATH)

## Applies the display/audio half of the preferences and returns the full set
## so callers can restore hints and vignette on the HUD.
static func apply_saved() -> Dictionary:
	var values := load_all()
	apply_volume(float(values.get("volume", 100.0)))
	apply_fullscreen(bool(values.get("fullscreen", false)))
	return values

static func apply_volume(percent: float) -> void:
	var linear := clampf(percent / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(0, linear <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(linear, 0.001)))

static func apply_fullscreen(enabled: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)
