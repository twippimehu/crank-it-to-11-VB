extends Control
class_name CrankDisplay

# 11 hour system. The number under the crank counts from 1 to 11.

signal hour_changed(hour: int)
signal night_over

@export_group("Clock")
@export var seconds_per_hour := 150.0
@export var start_hour := 1
@export var last_hour := 11
@export var wait_for_intro := true

@export_group("Look")
@export var flash_alpha := 1.0

var hour := 1

var _number: Label
var _flash: ColorRect
var _elapsed := 0.0
var _running := false
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number = _number_label()
	_flash = _flash_rect()
	hour = clampi(start_hour, 1, last_hour)
	_number.text = str(hour)
	if wait_for_intro:
		var intro := get_tree().root.find_child("IntroDialogue", true, false)
		if intro != null and intro.has_signal("finished"):
			intro.connect("finished", start_clock)
			return
	start_clock()



func set_level(level: int, animate: bool = true) -> void:
	set_hour(level, animate)


func set_hour(new_hour: int, animate: bool = true) -> void:
	var target := clampi(new_hour, 1, last_hour)
	if target == hour:
		return
	hour = target
	if animate:
		_play_change(target)
	else:
		_number.text = str(target)
	hour_changed.emit(hour)


func start_clock() -> void:
	_elapsed = 0.0
	_running = true


func stop_clock() -> void:
	_running = false


func _process(delta: float) -> void:
	if not _running:
		return
	if seconds_per_hour <= 0.0:
		return
	_elapsed += delta
	if _elapsed < seconds_per_hour:
		return
	_elapsed -= seconds_per_hour
	if hour >= last_hour:
		_running = false
		night_over.emit()
		return
	hour += 1
	_play_change(hour)
	hour_changed.emit(hour)


#fnaf hur hur hu hur hur
func _play_change(new_hour: int) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_flash.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_flash, "modulate:a", flash_alpha, 0.15)
	_tween.tween_callback(_write_number.bind(str(new_hour)))
	_tween.tween_interval(0.55)
	_tween.tween_property(_flash, "modulate:a", 0.0, 0.40)


func _write_number(text: String) -> void:
	_number.text = text


func _number_label() -> Label:
	var found := get_node_or_null("Number")
	if found is Label:
		return found
	var label := Label.new()
	label.name = "Number"
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 96)
	label.add_theme_color_override("font_color", Color(0.91, 0.72, 0.29, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.30, 0.16, 0.07, 1.0))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label



func _flash_rect() -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "HourFlash"
	rect.color = Color(0, 0, 0, 1)
	rect.modulate = Color(1, 1, 1, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 100
	var holder: Node = get_parent()
	if not (holder is CanvasLayer):
		holder = self
	_add_flash.call_deferred(holder, rect)
	get_viewport().size_changed.connect(_fit_flash.bind(rect))
	return rect


func _add_flash(holder: Node, rect: ColorRect) -> void:
	holder.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.size = get_viewport_rect().size


func _fit_flash(rect: ColorRect) -> void:
	if is_instance_valid(rect):
		rect.size = get_viewport_rect().size
