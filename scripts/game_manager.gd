extends Node

signal escaped
signal night_failed

@export var helicopter: Node3D
@export var interact_range := 7.0
@export var menu_scene := "res://main_menu.tscn"

@export_group("Use")
@export var use_key: Key = KEY_F
@export var aim_range := 6.0
@export var repair_seconds := 4.0
@export var pickup_cue_range := 6.0

var rotor_fixed := false
var fuel_added := false
var ended := false

var _scene: Node
var _player: Node
var _task_panel: Node
var _crank: Node
var _started := false
var _intro_wait := 0.0
var _timer_node: Node
var _ui: CanvasLayer
var _black: ColorRect
var _end_title: Label
var _end_sub: Label
var _hint: Label
var _hint_tween: Tween
var _cue_box: VBoxContainer
var _cue: Label
var _bar: ProgressBar
var _end_ready := false


func _ready() -> void:
	_scene = get_tree().current_scene
	if helicopter == null:
		helicopter = _find_helicopter()
	if _scene != null:
		_task_panel = _scene.find_child("TaskPanel", true, false)
		_crank = _scene.find_child("CrankDisplay", true, false)
	_player = get_tree().get_first_node_in_group("player")
	_make_ui()
	print("TASK MANAGER: helicopter ", helicopter, " player ", _player)
	if _crank != null and _crank.has_signal("night_over"):
		_crank.connect("night_over", _on_night_over)
	_start()


func _process(delta: float) -> void:
	if ended:
		return
	if not _started:
		_intro_wait += delta
		if _intro_wait > 5.0:
			_start_now()
	if helicopter == null:
		helicopter = _find_helicopter()
	if not rotor_fixed and helicopter != null:
		if "rotor_repaired" in helicopter and bool(helicopter.get("rotor_repaired")):
			on_rotor_fixed()
	_update_cues()


func _unhandled_input(event: InputEvent) -> void:
	if ended:
		if event.is_action_pressed("interact") and _end_ready:
			_back_to_menu()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == use_key:
		try_use()


func try_use() -> void:
	if ended or helicopter == null:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return
	if _player.global_position.distance_to(helicopter.global_position) > interact_range + 2.0:
		_show_hint("Too far from the helicopter.", 2.0)
		return
	if not rotor_fixed:
		_show_hint("The rotor is still broken.", 2.5)
		return
	if not fuel_added:
		var can := _held_fuel_can()
		if can == null:
			_show_hint("I need to hold the gas can.", 2.5)
			return
		_use_fuel(can)
		fuel_added = true
		_set_task("Press F to get in the helicopter and fly away.")
		_show_hint("The tank is full.", 3.0)
		return
	escape()


func _update_cues() -> void:
	if _cue == null:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		_hide_cue()
		return
	var near := 999.0
	if helicopter != null:
		near = helicopter.global_position.distance_to(_player.global_position)
	if not rotor_fixed:
		if near > 20.0 and helicopter != null:
			_hide_cue()
			return
		if not _holding_hammer():
			var hammer := _hammer_node()
			if hammer != null and _player.global_position.distance_to(hammer.global_position) <= pickup_cue_range:
				_show_cue("Pick up the hammer.", false)
			else:
				_hide_cue()
			return
		if Input.is_action_pressed("Tool"):
			var progress := _repair_progress()
			if progress > 0.0:
				_show_cue("Fixing the rotor... %d%%" % int(progress * 100.0), true)
			else:
				_show_cue("Aim at the rotor and hold left click.", false)
			return
		if _aiming_at_rotor():
			_show_cue("Hold left click to fix the rotor.", false)
		else:
			_show_cue("Look at the broken rotor. Then hold left click.", false)
		return
	if not fuel_added:
		if _held_fuel_can() == null:
			_show_cue("Find the gas can and pick it up with E.", false)
		elif near <= interact_range + 3.0:
			_show_cue("Press F to fill the tank.", false)
		else:
			_show_cue("Go to the helicopter with the gas can.", false)
		return
	if near <= interact_range + 3.0:
		_show_cue("Press F to fly away.", false)
	else:
		_show_cue("Go to the helicopter. Press F to fly away.", false)


func _show_cue(text: String, with_bar: bool) -> void:
	if _cue_box == null:
		return
	_cue_box.visible = true
	_cue.text = text
	_bar.visible = with_bar
	if with_bar:
		_bar.value = _repair_progress() * 100.0


func _hide_cue() -> void:
	if _cue_box == null:
		return
	_cue_box.visible = false
	_bar.visible = false


func _repair_progress() -> float:
	var node := _progress_node()
	if node == null or repair_seconds <= 0.0:
		return 0.0
	return clampf(float(node.get("repair_timer")) / repair_seconds, 0.0, 1.0)


func _progress_node() -> Node:
	if helicopter != null and "repair_timer" in helicopter:
		return helicopter
	if _timer_node == null or not is_instance_valid(_timer_node):
		_timer_node = _search_property(_scene, "repair_timer")
	return _timer_node


func _search_property(node: Node, prop: String) -> Node:
	if node == null:
		return null
	for child in node.get_children():
		if prop in child:
			return child
		if child.get_child_count() > 0:
			var found := _search_property(child, prop)
			if found != null:
				return found
	return null


func _aiming_at_rotor() -> bool:
	var camera := get_tree().get_first_node_in_group("player_camera") as Node3D
	if camera == null:
		return false
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * aim_range
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var result := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return false
	var hit := result.collider as Node
	if hit == null:
		return false
	if hit.is_in_group("repairable_rotor"):
		return true
	return _name_has_rotor(hit)


func _name_has_rotor(node: Node) -> bool:
	var current := node
	for i in 6:
		if current == null:
			return false
		if str(current.name).to_lower().contains("rotor"):
			return true
		current = current.get_parent()
	return false


func _holding_hammer() -> bool:
	var hammer := get_tree().get_first_node_in_group("hammer")
	if hammer != null:
		return "is_held" in hammer and bool(hammer.get("is_held"))
	return _holds_item("hammer")


func _hammer_node() -> Node3D:
	return
func _held_fuel_can() -> Node:
	if _scene == null:
		return null
	for node in _scene.find_children("*", "RigidBody3D", true, false):
		if not ("item_name" in node and "is_held" in node):
			continue
		if not bool(node.get("is_held")):
			continue
		var item := str(node.get("item_name")).to_lower()
		if item.contains("gas") or item.contains("fuel"):
			return node
	return null


func _holds_item(word: String) -> bool:
	if _scene == null:
		return false
	for node in _scene.find_children("*", "RigidBody3D", true, false):
		if not ("item_name" in node and "is_held" in node):
			continue
		if not bool(node.get("is_held")):
			continue
		if str(node.get("item_name")).to_lower().contains(word):
			return true
	return false


func _use_fuel(can: Node) -> void:
	if "is_held" in can:
		can.set("is_held", false)
	var body := can as RigidBody3D
	if body != null:
		body.freeze = true
		body.visible = false
	can.queue_free()


func on_rotor_fixed() -> void:
	if rotor_fixed or ended:
		return
	rotor_fixed = true
	print("TASK MANAGER: rotor is fixed")
	_bar.visible = false
	_show_hint("The rotor is fixed.", 3.0)
	if fuel_added:
		_set_task("Press F to get in the helicopter and fly away.")
	else:
		_set_task("Fill the tank. Find the gas can.")


func escape() -> void:
	if ended:
		return
	ended = true
	escaped.emit()
	_stop_playing()
	_hide_hint()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if helicopter != null:
		var lift := create_tween()
		lift.tween_property(helicopter, "position:y", helicopter.position.y + 16.0, 5.0).set_trans(Tween.TRANS_SINE)
	var fade := create_tween()
	fade.tween_property(_black, "modulate:a", 1.0, 3.0).set_delay(1.2)
	fade.tween_callback(_show_end.bind("JACK IS OUT", "Press E to return to the menu."))


func _on_night_over() -> void:
	if ended:
		return
	ended = true
	night_failed.emit()
	_stop_playing()
	_hide_hint()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var fade := create_tween()
	fade.tween_property(_black, "modulate:a", 1.0, 3.0)
	fade.tween_callback(_show_end.bind("DAWN", "Jack is still in the forest. Press E to return to the menu."))


func _stop_playing() -> void:
	_hide_cue()
	if _crank != null and _crank.has_method("stop_clock"):
		_crank.call("stop_clock")
	if _player != null and "controls_enabled" in _player:
		_player.set("controls_enabled", false)
	if _task_panel != null:
		_task_panel.visible = false


func _show_end(title: String, sub: String) -> void:
	_end_title.text = title
	_end_sub.text = sub
	_end_ready = true
	var t := create_tween()
	t.tween_property(_end_title, "modulate:a", 1.0, 0.8)
	t.parallel().tween_property(_end_sub, "modulate:a", 1.0, 0.8)


func _back_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(menu_scene)


func _set_task(text: String) -> void:
	if _task_panel != null and _task_panel.has_method("set_task"):
		_task_panel.call("set_task", text)


func _start() -> void:
	var intro := _find_intro()
	if intro == null or not intro.has_signal("finished"):
		_start_now()
		return
	if not intro.is_connected("finished", _start_now):
		intro.connect("finished", _start_now)


func _find_intro() -> Node:
	if _scene != null:
		var found := _scene.find_child("IntroDialogue", true, false)
		if found != null:
			return found
	return get_tree().root.find_child("IntroDialogue", true, false)


func _start_now() -> void:
	if _started or ended:
		return
	_started = true
	_set_task("Fix the broken rotor. Find the hammer.")


func _find_helicopter() -> Node3D:
	if _scene == null:
		return null
	var found := _search_helicopter(_scene)
	if found != null:
		return found
	return _search_name(_scene)


func _search_helicopter(node: Node) -> Node3D:
	for child in node.get_children():
		if "rotor_repaired" in child:
			return child as Node3D
		if child.get_child_count() > 0:
			var found := _search_helicopter(child)
			if found != null:
				return found
	return null


func _search_name(node: Node) -> Node3D:
	for child in node.get_children():
		if str(child.name).to_lower().contains("helicopter"):
			return child as Node3D
		if child.get_child_count() > 0:
			var found := _search_name(child)
			if found != null:
				return found
	return null


func _make_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.name = "GameManagerUI"
	_ui.layer = 40
	add_child(_ui)

	_black = ColorRect.new()
	_black.name = "Black"
	_black.color = Color(0, 0, 0, 1)
	_black.modulate.a = 0.0
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_black)

	var box := VBoxContainer.new()
	box.name = "End"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 18)
	_ui.add_child(box)

	_end_title = Label.new()
	_end_title.name = "EndTitle"
	_end_title.text = ""
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 62)
	_end_title.add_theme_color_override("font_color", Color(0.93, 0.89, 0.80, 1.0))
	_end_title.modulate.a = 0.0
	box.add_child(_end_title)

	_end_sub = Label.new()
	_end_sub.name = "EndSub"
	_end_sub.text = ""
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub.add_theme_font_size_override("font_size", 20)
	_end_sub.add_theme_color_override("font_color", Color(0.80, 0.78, 0.70, 1.0))
	_end_sub.modulate.a = 0.0
	box.add_child(_end_sub)

	_cue_box = VBoxContainer.new()
	_cue_box.name = "Cue"
	_cue_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cue_box.offset_top = -300
	_cue_box.offset_bottom = -220
	_cue_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cue_box.add_theme_constant_override("separation", 8)
	_cue_box.visible = false
	_ui.add_child(_cue_box)

	_cue = Label.new()
	_cue.name = "CueText"
	_cue.text = ""
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cue.add_theme_font_size_override("font_size", 24)
	_cue.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_cue.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_cue.add_theme_constant_override("outline_size", 6)
	_cue_box.add_child(_cue)

	_bar = ProgressBar.new()
	_bar.name = "CueBar"
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(340, 14)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	back.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.93, 0.89, 0.80, 0.95)
	fill.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	_cue_box.add_child(_bar)

	_hint = Label.new()
	_hint.name = "Hint"
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -190
	_hint.offset_bottom = -150
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.modulate.a = 0.0
	_ui.add_child(_hint)


func _show_hint(text: String, hold: float) -> void:
	if _hint == null:
		return
	_hint.text = text
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.2)
	_hint_tween.tween_interval(hold)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.4)


func _hide_hint() -> void:
	if _hint == null:
		return
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint.modulate.a = 0.0
