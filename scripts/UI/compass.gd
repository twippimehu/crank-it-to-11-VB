extends CanvasLayer

@export var target: Node3D
@export var bar_width := 460.0
@export var top_offset := 26.0
@export var visible_degrees := 200.0
@export var label_size := 20
@export var small_size := 14
@export var text_color := Color(0.95, 0.94, 0.88, 1.0)
@export var target_color := Color(0.96, 0.74, 0.32, 1.0)
@export var item_color := Color(0.55, 0.9, 1.0, 1.0)
@export var target_name := "HELI"
@export var max_heli_distance := 800.0
@export var max_item_markers := 2

var _camera: Camera3D
var _bar: Control
var _search_clock := 0.0
var _items: Array[Node3D] = []
var _item_tries := 0


func _ready() -> void:
	layer = 3
	_bar = Control.new()
	_bar.name = "Bar"
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.offset_left = -bar_width * 0.5
	_bar.offset_right = bar_width * 0.5
	_bar.offset_top = top_offset
	_bar.offset_bottom = top_offset + 170.0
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
		if _items.is_empty() and _item_tries < 8:
			_item_tries += 1
			_collect_items()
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


func _collect_items() -> void:
	_items.clear()
	var scene := get_tree().current_scene
	if scene == null:
		return
	_walk(scene)


func _walk(node: Node) -> void:
	for child in node.get_children():
		if "is_held" in child:
			_items.append(child as Node3D)
		_walk(child)


func _rotor_fixed() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not ("rotor_repaired" in target):
		return false
	return bool(target.get("rotor_repaired"))


func _in_range(node: Node3D) -> bool:
	if target == null or not is_instance_valid(target):
		return true
	return node.global_position.distance_to(target.global_position) <= max_heli_distance


func _objectives() -> Array:
	var hammer: Array = []
	var gas: Array = []
	for node in _items:
		if not is_instance_valid(node):
			continue
		if bool(node.get("is_held")):
			continue
		if not _in_range(node):
			continue
		var text := str(node.name).to_lower()
		if "item_name" in node:
			text += " " + str(node.get("item_name")).to_lower()
		if node.is_in_group("hammer") or text.contains("hammer"):
			hammer.append(node)
		elif text.contains("gas"):
			gas.append(node)
	var list: Array = hammer if not _rotor_fixed() else gas
	if list.is_empty():
		list = gas if not _rotor_fixed() else hammer
	if list.is_empty():
		return []
	var cam := _camera_node()
	var origin := Vector3.ZERO
	if cam != null:
		origin = cam.global_position
	var from := origin
	list.sort_custom(func(a, b): return from.distance_to(a.global_position) < from.distance_to(b.global_position))
	return list.slice(0, max_item_markers)


func _objective_name(node: Node3D) -> String:
	var label := str(node.name).to_lower()
	if node.is_in_group("hammer") or label.contains("hammer"):
		return "HAMMER"
	if not ("item_name" in node):
		return label.to_upper()
	var text := str(node.get("item_name")).to_lower()
	if text.contains("hammer"):
		return "HAMMER"
	if text.contains("gas"):
		return "GAS"
	return text.to_upper()


func _rel(deg: float, heading: float) -> float:
	return wrapf(deg - heading + 180.0, 0.0, 360.0) - 180.0


func _text(font: Font, pos: Vector2, text: String, size: int, color: Color) -> void:
	_bar.draw_string(font, pos + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.8))
	_bar.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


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

	_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(area.x, 58.0)), Color(0, 0, 0, 0.48))
	_bar.draw_line(Vector2(0, 57), Vector2(area.x, 57), Color(1, 1, 1, 0.3), 1.0)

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
		_text(font, Vector2(x - w * 0.5, 46), text, fs, color)

	_bar.draw_colored_polygon(PackedVector2Array([
		Vector2(center - 5, 0), Vector2(center + 5, 0), Vector2(center, 9)
	]), white)

	var heli_x := -9999.0
	if target != null and is_instance_valid(target):
		var to := target.global_position - cam.global_position
		var bearing := wrapf(rad_to_deg(atan2(to.x, -to.z)), 0.0, 360.0)
		heli_x = _draw_target(font, area, center, half, _rel(bearing, heading), target_name, roundi(to.length()), target_color, false, 88.0)

	var placed: Array = [Vector2(heli_x, 88.0)]
	for entry in _objectives():
		var item: Node3D = entry
		var to: Vector3 = item.global_position - cam.global_position
		var bearing := wrapf(rad_to_deg(atan2(to.x, -to.z)), 0.0, 360.0)
		var rel := _rel(bearing, heading)
		var x := center + rel / half * center
		if absf(rel) > half:
			x = area.x - 12.0 if rel > 0.0 else 12.0
		var label_y := 88.0
		var guard := 0
		while guard < 4 and _crowded(placed, x, label_y):
			label_y += 18.0
			guard += 1
		placed.append(Vector2(x, label_y))
		_draw_target(font, area, center, half, rel, _objective_name(item), roundi(to.length()), item_color, true, label_y)


func _crowded(placed: Array, x: float, y: float) -> bool:
	for spot in placed:
		if absf(spot.y - y) < 16.0 and absf(spot.x - x) < 120.0:
			return true
	return false


func _draw_target(font: Font, area: Vector2, center: float, half: float, rel: float, name: String, dist: int, color: Color, diamond: bool, label_y: float) -> float:
	var label := name + "  " + str(dist) + " m"
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size).x
	var x := 0.0
	if absf(rel) > half:
		var edge := area.x - 12.0 if rel > 0.0 else 12.0
		var tip := edge + 7.0 if rel > 0.0 else edge - 7.0
		_bar.draw_colored_polygon(PackedVector2Array([
			Vector2(edge, 2), Vector2(edge, 10), Vector2(tip, 6)
		]), color)
		x = edge
	else:
		x = center + rel / half * center
		if diamond:
			_bar.draw_colored_polygon(PackedVector2Array([
				Vector2(x, 58), Vector2(x + 6, 64), Vector2(x, 70), Vector2(x - 6, 64)
			]), color)
		else:
			_bar.draw_colored_polygon(PackedVector2Array([
				Vector2(x - 6, 60), Vector2(x + 6, 60), Vector2(x, 68)
			]), color)
	var lx := clampf(x - lw * 0.5, 6.0, area.x - lw - 6.0)
	_text(font, Vector2(lx, label_y), label, small_size, color)
	return x
