extends CanvasLayer

@export var target: Node3D
@export var bar_width := 460.0
@export var top_offset := 26.0
@export var visible_degrees := 200.0
@export var label_size := 20
@export var small_size := 14
@export var text_color := Color(0.95, 0.94, 0.88, 1.0)
@export var target_color := Color(0.96, 0.74, 0.32, 1.0)
@export var target_name := "HELI"

var _camera: Camera3D
var _bar: Control
var _search_clock := 0.0


func _ready() -> void:
	layer = 3
	_bar = Control.new()
	_bar.name = "Bar"
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.offset_left = -bar_width * 0.5
	_bar.offset_right = bar_width * 0.5
	_bar.offset_top = top_offset
	_bar.offset_bottom = top_offset + 80.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_bar.draw.connect(_draw_bar)


func _process(delta: float) -> void:
	if _bar == null:
		return
	_search_clock += delta
	if _search_clock >= 1.0:
		_search_clock = 0.0
		if target == null or not is_instance_valid(target):
			target = null
			_find_target()
	_bar.queue_redraw()


func _camera_node() -> Camera3D:
	if _camera != null and is_instance_valid(_camera):
		return _camera
	_camera = get_tree().get_first_node_in_group("player_camera") as Camera3D
	return _camera


func _find_target() -> void:
	if target != null and is_instance_valid(target):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	target = _search(scene)


func _search(node: Node) -> Node3D:
	for child in node.get_children():
		if "rotor_repaired" in child:
			return child as Node3D
		var found := _search(child)
		if found != null:
			return found
	return null


func _rel(deg: float, heading: float) -> float:
	return wrapf(deg - heading + 180.0, 0.0, 360.0) - 180.0


func _draw_bar() -> void:
	var cam := _camera_node()
	if cam == null:
		return
	var area := _bar.size
	var center := area.x * 0.5
	var half := visible_degrees * 0.5
	var heading := wrapf(-rad_to_deg(cam.global_rotation.y), 0.0, 360.0)
	var font := ThemeDB.fallback_font
	var white := Color(1, 1, 1, 1)

	_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(area.x, 58.0)), Color(0, 0, 0, 0.30))
	_bar.draw_line(Vector2(0, 57), Vector2(area.x, 57), Color(1, 1, 1, 0.22), 1.0)

	for deg in range(0, 360, 10):
		var rel := _rel(float(deg), heading)
		if absf(rel) > half:
			continue
		var x := center + rel / half * center
		var length := 8.0 if deg % 30 == 0 else 4.0
		_bar.draw_line(Vector2(x, 12), Vector2(x, 12 + length), Color(1, 1, 1, 0.55), 1.0)

	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for deg in names:
		var rel := _rel(float(deg), heading)
		if absf(rel) > half:
			continue
		var x := center + rel / half * center
		var text: String = names[deg]
		var big: bool = deg % 90 == 0
		var fs := label_size if big else small_size
		var color := text_color if big else Color(text_color, 0.6)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_bar.draw_string(font, Vector2(x - w * 0.5, 46), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

	_bar.draw_colored_polygon(PackedVector2Array([
		Vector2(center - 5, 0), Vector2(center + 5, 0), Vector2(center, 9)
	]), white)

	_find_target()
	if target == null or not is_instance_valid(target):
		return

	var to := target.global_position - cam.global_position
	var bearing := wrapf(rad_to_deg(atan2(to.x, -to.z)), 0.0, 360.0)
	var rel := _rel(bearing, heading)
	var dist := roundi(to.length())
	var label := target_name + "  " + str(dist) + " m"
	var label_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size).x

	if absf(rel) > half:
		var edge_x := area.x - 12.0 if rel > 0.0 else 12.0
		var tip := edge_x + 7.0 if rel > 0.0 else edge_x - 7.0
		_bar.draw_colored_polygon(PackedVector2Array([
			Vector2(edge_x, 2), Vector2(edge_x, 10), Vector2(tip, 6)
		]), target_color)
		label = target_name + "  " + str(dist) + " m"
		var x := clampf(edge_x - label_w * 0.5, 6.0, area.x - label_w - 6.0)
		_bar.draw_string(font, Vector2(x, 76), label, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size, target_color)
		return

	var x := center + rel / half * center
	_bar.draw_colored_polygon(PackedVector2Array([
		Vector2(x - 6, 62), Vector2(x + 6, 62), Vector2(x, 70)
	]), target_color)
	var lx := clampf(x - label_w * 0.5, 6.0, area.x - label_w - 6.0)
	_bar.draw_string(font, Vector2(lx, 90), label, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size, target_color)
