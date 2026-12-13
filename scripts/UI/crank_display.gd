extends Control
class_name CrankDisplay

# 11 hour system

signal hour_changed(hour: int)
signal night_over

@export_group("Clock")
@export var seconds_per_hour := 120.0
@export var start_hour := 1
@export var last_hour := 11
@export var wait_for_intro := true

@export_group("Hour lines")
@export var hour_lines: PackedStringArray = PackedStringArray([
	"The night is long. Eleven hours until dawn.",
	"Fog, trees, and one broken helicopter. Fine. Ten hours until dawn.",
	"Every sound out here is a tree. I hope. Nine hours until dawn.",
	"The light is going. My hands are cold. Eight hours until dawn.",
	"I can hear something walking. Not me. Seven hours until dawn.",
	"I keep telling myself it is only wind. Six hours until dawn.",
	"Half the night gone. The dark feels heavy now. Five hour until dawn.",
	"My legs are slow. I can't outrun anything. Four hours until dawn.",
	"It is close. I saw a shape between the trees. Three hours until dawn.",
	"One hour left. Keep moving.",
	"Last hour. If the rotor turns, I am gone.",
])
@export var note_hold := 4.0
@export var note_fade := 0.4
@export var note_font: Font

@export_group("Look")
@export var flash_alpha := 1.0
@export var note_font_size := 22

var hour := 1

var _number: Label
var _title: Label
var _flash: ColorRect
var _note: ColorRect
var _note_label: Label
var _note_tween: Tween
var _elapsed := 0.0
var _running := false
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number = _number_label()
	_title = get_node_or_null("Title") as Label
	_flash = _flash_rect()
	_note = _note_rect()
	hour = clampi(start_hour, 1, last_hour)
	_write_hour(hour)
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
		_write_hour(target)
	hour_changed.emit(hour)


func start_clock() -> void:
	_elapsed = 0.0
	_running = true
	_show_note(hour)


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


# fnaf hur hu hur hur hur
func _play_change(new_hour: int) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_flash.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_flash, "modulate:a", flash_alpha, 0.15)
	_tween.tween_callback(_write_hour.bind(new_hour))
	_tween.tween_interval(0.55)
	_tween.tween_property(_flash, "modulate:a", 0.0, 0.40)
	_tween.tween_callback(_show_note.bind(new_hour))


func _write_hour(n: int) -> void:
	if _number != null:
		_number.text = str(n)
	if _title != null:
		_title.text = "HOUR " + str(n)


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


func _note_rect() -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "HourNote"
	rect.color = Color(0.02, 0.02, 0.02, 0.85)
	rect.modulate = Color(1, 1, 1, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 60
	var holder: Node = get_parent()
	if not (holder is CanvasLayer):
		holder = self
	_add_note.call_deferred(holder, rect)
	get_viewport().size_changed.connect(_fit_note.bind(rect))
	return rect


func _add_note(holder: Node, rect: ColorRect) -> void:
	holder.add_child(rect)
	_fit_note(rect)

	var label := Label.new()
	label.name = "Text"
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 22
	label.offset_right = -22
	label.offset_top = 10
	label.offset_bottom = -10
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if note_font != null:
		label.add_theme_font_override("font", note_font)
	label.add_theme_font_size_override("font_size", note_font_size)
	label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.82, 1.0))
	rect.add_child(label)
	_note_label = label


func _fit_note(rect: ColorRect) -> void:
	if not is_instance_valid(rect):
		return
	var view := get_viewport_rect().size
	var w := minf(780.0, view.x * 0.74)
	var h := 92.0
	rect.size = Vector2(w, h)
	rect.position = Vector2((view.x - w) * 0.5, view.y - h - 150.0)


func _show_note(n: int) -> void:
	var index := n - 1
	if index < 0 or index >= hour_lines.size():
		return
	show_thought(hour_lines[index])


func show_thought(text: String, hold: float = -1.0) -> void:
	if text == "" or _note == null or _note_label == null:
		return
	_note_label.text = text
	if _note_tween != null and _note_tween.is_valid():
		_note_tween.kill()
	_note.modulate.a = 0.0
	_note_tween = create_tween()
	_note_tween.tween_property(_note, "modulate:a", 1.0, note_fade)
	_note_tween.tween_interval(note_hold if hold < 0.0 else hold)
	_note_tween.tween_property(_note, "modulate:a", 0.0, note_fade)
