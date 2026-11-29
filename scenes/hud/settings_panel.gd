class_name SettingsPanel
extends OverlayPanel

## A small, working settings page: fullscreen, master volume, the vignette, the
## control-hint card and camera sensitivity. Every switch takes effect
## immediately and is written to `user://settings.cfg` so it survives a new
## journey, a restart and a scene reload.

signal hints_toggled(enabled: bool)
signal vignette_toggled(enabled: bool)
signal camera_sensitivity_changed(scale: float)
signal restart_requested

var _hints_check: CheckButton
var _vignette_check: CheckButton
var _volume_slider: HSlider
var _volume_value: Label
var _camera_slider: HSlider
var _camera_value: Label
var _values: Dictionary = {}

func _ready() -> void:
	title = "SETTINGS"
	subtitle = "THE WAYFARER'S PREFERENCES"
	panel_size = Vector2(760.0, 610.0)
	# Load and apply display/audio before the content rows are built so every
	# switch opens showing the state the player actually chose last time.
	_values = SettingsStore.apply_saved()
	super._ready()

func _build_content() -> void:
	add_heading("DISPLAY")
	_make_check_row(
		"Fullscreen",
		bool(_values.get("fullscreen", false)),
		_on_fullscreen_toggled
	)
	_vignette_check = _make_check_row(
		"Cinematic vignette",
		bool(_values.get("vignette", true)),
		_on_vignette_toggled
	)
	add_rule()

	add_heading("AUDIO")
	_volume_slider = _make_slider_row(
		"Master volume",
		0.0,
		100.0,
		1.0,
		float(_values.get("volume", 100.0)),
		"%d%%",
		_on_volume_changed
	)
	_volume_value = _volume_slider.get_meta("value_label") as Label
	add_rule()

	add_heading("CAMERA")
	_camera_slider = _make_slider_row(
		"Look sensitivity",
		25.0,
		200.0,
		5.0,
		float(_values.get("camera_sensitivity", 1.0)) * 100.0,
		"%d%%",
		_on_camera_changed
	)
	_camera_value = _camera_slider.get_meta("value_label") as Label
	add_paragraph(
		"Mouse look and the scroll-wheel zoom are smoothed. The camera also pulls itself in when a wall, gate or hill would come between you and the hero.",
		MUTED, 11
	)
	add_rule()

	add_heading("INTERFACE")
	_hints_check = _make_check_row(
		"Show control hints",
		bool(_values.get("hints", true)),
		_on_hints_toggled
	)
	add_paragraph("The hint card sits above the coin purse and lists every control in the demo.", MUTED, 11)
	add_rule()

	add_heading("THE DEMO")
	add_paragraph("This is a small hand-built adventure slice. All five weapons are live, every dummy can be struck, and the Wayfarer has an errand for you.", PARCHMENT, 12)
	add_action_button("Restart the demo", _on_restart)
	add_paragraph("Restarting returns Aldric to the road beside the old well.", MUTED, 11)

func set_hints_enabled(enabled: bool) -> void:
	if _hints_check != null:
		_hints_check.set_pressed_no_signal(enabled)
	_values["hints"] = enabled
	SettingsStore.save_all(_values)

func set_vignette_enabled(enabled: bool) -> void:
	if _vignette_check != null:
		_vignette_check.set_pressed_no_signal(enabled)
	_values["vignette"] = enabled
	SettingsStore.save_all(_values)

func _make_check_row(text: String, pressed: bool, callback: Callable) -> CheckButton:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", PARCHMENT)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 2)
	row.add_child(label)

	var check := CheckButton.new()
	check.button_pressed = pressed
	check.focus_mode = Control.FOCUS_NONE
	check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	check.add_theme_color_override("font_color", PARCHMENT)
	check.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	check.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)
	check.toggled.connect(callback)
	row.add_child(check)
	content_box.add_child(row)
	return check

func _make_slider_row(
	text: String,
	min_value: float,
	max_value: float,
	step: float,
	value: float,
	format: String,
	callback: Callable
) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", PARCHMENT)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 2)
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size = Vector2(250.0, 24.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = clampf(value, min_value, max_value)
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.value_changed.connect(callback)
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(56.0, 24.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.text = format % roundi(slider.value)
	value_label.add_theme_font_size_override("font_size", 12)
	value_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	value_label.add_theme_color_override("font_outline_color", OUTLINE)
	value_label.add_theme_constant_override("outline_size", 2)
	row.add_child(value_label)
	slider.set_meta("value_label", value_label)
	slider.set_meta("format", format)

	content_box.add_child(row)
	return slider

func _on_fullscreen_toggled(enabled: bool) -> void:
	_values["fullscreen"] = enabled
	SettingsStore.apply_fullscreen(enabled)
	SettingsStore.save_all(_values)

func _on_vignette_toggled(enabled: bool) -> void:
	_values["vignette"] = enabled
	SettingsStore.save_all(_values)
	vignette_toggled.emit(enabled)

func _on_hints_toggled(enabled: bool) -> void:
	_values["hints"] = enabled
	SettingsStore.save_all(_values)
	hints_toggled.emit(enabled)

func _on_volume_changed(value: float) -> void:
	SettingsStore.apply_volume(value)
	_values["volume"] = value
	SettingsStore.save_all(_values)
	if _volume_value != null:
		_volume_value.text = "%d%%" % roundi(value)

func _on_camera_changed(value: float) -> void:
	var scale := clampf(value / 100.0, 0.25, 2.0)
	_values["camera_sensitivity"] = scale
	SettingsStore.save_all(_values)
	if _camera_value != null:
		_camera_value.text = "%d%%" % roundi(value)
	camera_sensitivity_changed.emit(scale)

func _on_restart() -> void:
	restart_requested.emit()
