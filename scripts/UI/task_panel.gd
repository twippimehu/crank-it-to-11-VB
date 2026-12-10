extends CanvasLayer

signal task_changed(task: String)

@export_group("Task")
@export var title := "Things to do"
@export var current_task := "Fix the helicopter."
@export var hint := "Find fuel, tools and parts in the forest."
@export var wait_for_intro := true
@export var show_delay := 0.4

@export_group("Place")
@export var corner_margin := 26.0
@export var top_offset := 360.0
@export var panel_width := 340.0
@export_range(-6.0, 6.0) var tilt_degrees := -1.2

@export_group("Paper")
@export var paper_color := Color(0.94, 0.91, 0.82, 1.0)
@export var ink_color := Color(0.17, 0.14, 0.10, 1.0)
@export var ink_soft := Color(0.44, 0.38, 0.28, 1.0)
@export var line_color := Color(0.55, 0.47, 0.33, 0.35)
@export var title_size := 15
@export var task_size := 22
@export var hint_size := 15
@export var fade_time := 0.35
@export var tick_hold := 1.2

var _paper: PanelContainer
var _check_box: Panel
var _check_mark: Label
var _title_label: Label
var _task_label: Label
var _hint_label: Label
var _shown := false


func _ready() -> void:
	layer = 5
	_build()
	_paper.modulate.a = 0.0
	_paper.visible = false
	if wait_for_intro:
		var intro := get_tree().root.find_child("IntroDialogue", true, false)
		if intro != null and intro.has_signal("finished"):
			intro.connect("finished", _reveal)
			return
	_reveal()


# call this from any script to change the task
func set_task(text: String, new_hint: String = "") -> void:
	current_task = text
	hint = new_hint
	if _task_label != null:
		_task_label.text = text
		_hint_label.text = new_hint
		_hint_label.visible = new_hint != ""
		_check_mark.visible = false
	task_changed.emit(text)
	if not _shown:
		_reveal()


func complete_task() -> void:
	if not _shown:
		return
	_check_mark.visible = true
	await get_tree().create_timer(tick_hold).timeout
	if _paper == null:
		return
	var tween := create_tween()
	tween.tween_property(_paper, "modulate:a", 0.0, fade_time)
	tween.tween_callback(_hide_after_complete)


func _hide_after_complete() -> void:
	_shown = false
	_paper.visible = false


func _reveal() -> void:
	if _shown or _paper == null:
		return
	_shown = true
	_paper.visible = true
	if show_delay > 0.0:
		await get_tree().create_timer(show_delay).timeout
		if _paper == null:
			return
	var tween := create_tween()
	tween.tween_property(_paper, "modulate:a", 1.0, fade_time)


func _place_paper() -> void:
	if _paper == null:
		return
	_paper.offset_right = corner_margin + panel_width
	_paper.offset_bottom = top_offset
	_paper.pivot_offset = Vector2(panel_width * 0.5, _paper.size.y * 0.5)
	_paper.rotation = deg_to_rad(tilt_degrees)


func _build() -> void:
	var pad := 16.0

	var style := StyleBoxFlat.new()
	style.bg_color = paper_color
	style.border_color = Color(0.62, 0.53, 0.38, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(1)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 10
	style.shadow_offset = Vector2(4, 6)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad - 2.0
	style.content_margin_bottom = pad - 2.0

	_paper = PanelContainer.new()
	_paper.name = "TaskNote"
	_paper.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_paper.offset_left = corner_margin
	_paper.offset_top = top_offset
	_paper.offset_right = corner_margin + panel_width
	_paper.offset_bottom = top_offset
	_paper.custom_minimum_size = Vector2(panel_width, 0)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_theme_stylebox_override("panel", style)
	add_child(_paper)
	_paper.resized.connect(_place_paper)

	var vbox := VBoxContainer.new()
	vbox.name = "Text"
	vbox.add_theme_constant_override("separation", 9)
	_paper.add_child(vbox)

	_title_label = _make_label(title_size, ink_color, false)
	_title_label.text = title.to_upper()
	vbox.add_child(_title_label)

	vbox.add_child(_make_rule())

	var row := HBoxContainer.new()
	row.name = "Current"
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	_check_box = Panel.new()
	_check_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_check_box.custom_minimum_size = Vector2(20, 20)
	_check_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(1, 1, 1, 0.35)
	box_style.border_color = ink_color
	box_style.set_border_width_all(2)
	_check_box.add_theme_stylebox_override("panel", box_style)
	_check_box.resized.connect(_fit_tick)
	row.add_child(_check_box)

	_check_mark = Label.new()
	_check_mark.text = "x"
	_check_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_check_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_check_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_check_mark.add_theme_font_size_override("font_size", 18)
	_check_mark.add_theme_color_override("font_color", ink_color)
	_check_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_check_mark.visible = false
	_check_box.add_child(_check_mark)

	_task_label = _make_label(task_size, ink_color, true)
	_task_label.text = current_task
	_task_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_task_label)

	var hint_row := HBoxContainer.new()
	hint_row.name = "Hint"
	hint_row.add_theme_constant_override("separation", 0)
	vbox.add_child(hint_row)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(30, 0)
	hint_row.add_child(spacer)

	_hint_label = _make_label(hint_size, ink_soft, true)
	_hint_label.text = hint
	_hint_label.visible = hint != ""
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_row.add_child(_hint_label)

	_place_paper()


func _fit_tick() -> void:
	if _check_box != null and _check_mark != null:
		_check_mark.size = _check_box.size
		_check_mark.position = Vector2.ZERO


func _make_rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = line_color
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _make_label(size: int, color: Color, wrap: bool) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 3
	return label
