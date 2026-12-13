extends Control

signal closed

const LABEL_WIDTH := 250.0
const TEXT_COLOR := Color(0.88, 0.87, 0.82)

var _music_pick: OptionButton
var _music_slider: HSlider
var _music_number: Label
var _forest_slider: HSlider
var _forest_number: Label
var _sens_slider: HSlider
var _sens_number: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func open() -> void:
	_refresh()
	visible = true
	if _music_pick != null:
		_music_pick.grab_focus()


func close() -> void:
	Settings.save_settings()
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel"):
		close()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.06, 0.07, 0.97)
	panel_style.border_color = Color(0.62, 0.52, 0.30, 0.6)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(6)
	panel_style.set_content_margin_all(38)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	panel.add_child(column)

	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.93, 0.89, 0.80))
	column.add_child(title)

	var line := ColorRect.new()
	line.color = Color(0.62, 0.52, 0.30, 0.45)
	line.custom_minimum_size = Vector2(0, 1)
	column.add_child(line)

	# music track
	_music_pick = OptionButton.new()
	for track_name in Settings.TRACK_NAMES:
		_music_pick.add_item(track_name)
	_music_pick.item_selected.connect(_on_track_picked)
	column.add_child(_make_row("Music", _music_pick))

	# music volume
	_music_slider = _make_slider(0.0, 1.0, 0.01, Settings.music_volume)
	_music_number = _make_number()
	_music_slider.value_changed.connect(_on_music_changed)
	_music_slider.drag_ended.connect(_on_slider_released)
	column.add_child(_make_row("Music Volume", _make_slider_row(_music_slider, _music_number)))

	# forest sounds volume
	_forest_slider = _make_slider(0.0, 1.0, 0.01, Settings.forest_volume)
	_forest_number = _make_number()
	_forest_slider.value_changed.connect(_on_forest_changed)
	_forest_slider.drag_ended.connect(_on_slider_released)
	column.add_child(_make_row("Forest Volume", _make_slider_row(_forest_slider, _forest_number)))

	# mouse sensitivity
	_sens_slider = _make_slider(0.2, 3.0, 0.05, Settings.mouse_sensitivity)
	_sens_number = _make_number()
	_sens_slider.value_changed.connect(_on_sensitivity_changed)
	_sens_slider.drag_ended.connect(_on_slider_released)
	column.add_child(_make_row("Mouse Sensitivity", _make_slider_row(_sens_slider, _sens_number)))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	column.add_child(gap)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 46)
	back.add_theme_font_size_override("font_size", 20)
	_style_button(back)
	back.pressed.connect(close)
	column.add_child(back)

	_refresh()


func _make_row(label_text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)

	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	row.add_child(label)

	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	return row


func _make_slider(low: float, high: float, step: float, value: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(220, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return slider


func _make_number() -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(62, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.78, 0.72, 0.58))
	return label


func _make_slider_row(slider: HSlider, number: Label) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	row.add_child(number)
	return row


func _style_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.09, 0.10, 0.11, 0.9)
	normal.border_color = Color(0.55, 0.47, 0.30, 0.55)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(10)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.16, 0.17, 0.18, 0.95)
	hover.border_color = Color(0.86, 0.70, 0.38, 0.9)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.04, 0.05, 0.05, 0.95)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color(0.88, 0.87, 0.82))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.74))


func _refresh() -> void:
	if _music_pick != null:
		_music_pick.selected = maxi(0, Settings.TRACK_NAMES.find(Settings.music_track))
	if _music_slider != null:
		_music_slider.set_value_no_signal(Settings.music_volume)
	if _forest_slider != null:
		_forest_slider.set_value_no_signal(Settings.forest_volume)
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(Settings.mouse_sensitivity)
	_update_numbers()


func _update_numbers() -> void:
	if _music_number != null:
		_music_number.text = str(roundi(Settings.music_volume * 100.0)) + "%"
	if _forest_number != null:
		_forest_number.text = str(roundi(Settings.forest_volume * 100.0)) + "%"
	if _sens_number != null:
		_sens_number.text = str(snappedf(Settings.mouse_sensitivity, 0.05)) + "x"


func _on_track_picked(index: int) -> void:
	if index < 0 or index >= Settings.TRACK_NAMES.size():
		return
	Settings.set_music_track(Settings.TRACK_NAMES[index])


func _on_music_changed(value: float) -> void:
	Settings.set_music_volume(value)
	_update_numbers()


func _on_forest_changed(value: float) -> void:
	Settings.set_forest_volume(value)
	_update_numbers()


func _on_sensitivity_changed(value: float) -> void:
	Settings.set_mouse_sensitivity(value)
	_update_numbers()


func _on_slider_released(_changed: bool) -> void:
	Settings.save_settings()
