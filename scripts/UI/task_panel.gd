extends CanvasLayer

signal task_changed(task: String)

@export var prefix := "Task: "
@export var current_task := "Fix the helicopter."
@export var wait_for_intro := true

@export_group("Place")
@export var corner_margin := 26.0
@export var top_offset := 300.0

@export_group("Look")
@export var font_size := 20
@export var text_color := Color(0.93, 0.93, 0.88, 1.0)

var _label: Label


func _ready() -> void:
	layer = 5
	_build()
	_label.visible = false
	if wait_for_intro:
		var intro := get_tree().root.find_child("IntroDialogue", true, false)
		if intro != null and intro.has_signal("finished"):
			intro.connect("finished", _show)
			return
	_show()


# call this from any script to change the task
func set_task(text: String, _hint: String = "") -> void:
	current_task = text
	if _label != null:
		_label.text = prefix + text
	task_changed.emit(text)
	_show()


# call this when the task is done
func complete_task() -> void:
	pass


func _show() -> void:
	if _label != null:
		_label.visible = true


func _build() -> void:
	_label = Label.new()
	_label.name = "TaskLabel"
	_label.text = prefix + current_task
	_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_label.offset_left = corner_margin
	_label.offset_top = top_offset
	_label.offset_right = corner_margin
	_label.offset_bottom = top_offset
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", text_color)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 3)
	add_child(_label)
