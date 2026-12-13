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
@export var repair_speed_at_last_hour := 0.4


@export_group("Sound")
@export var sound_on := true
@export var wind_volume_db := -32.0
@export var rotor_volume_db := -16.0
@export var fx_volume_db := -6.0
@export var hit_volume_db := 0.0
@export var hammer_sound: AudioStream
@export var reveal_hold := 2.0
@export var gas_cue_seconds := 7.0
@export var rotor_near := 4.0
@export var rotor_far := 30.0
@export var start_volume_db := -22.0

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
var _snd_wind: AudioStreamPlayer
var _snd_rotor: AudioStreamPlayer
var _snd_fx: AudioStreamPlayer
var _snd_hit: AudioStreamPlayer
var _snd_start: AudioStreamPlayer
var _hammer_stream: AudioStream
var _gas_stream: AudioStream
var _start_stream: AudioStream
var _hit_clock := 0.0
var _was_repairing := false
var _blackout := false
var _gas_cue_locked := false
var _gas_cue_done := false



func _ready() -> void:
	_scene = get_tree().current_scene
	if helicopter == null:
		helicopter = _find_helicopter()
	if _scene != null:
		_task_panel = _scene.find_child("TaskPanel", true, false)
		_crank = _scene.find_child("CrankDisplay", true, false)
	_player = get_tree().get_first_node_in_group("player")
	_make_ui()
	_make_sound()
	print("TASK MANAGER: helicopter ", helicopter, " player ", _player)
	if _crank != null and _crank.has_signal("night_over"):
		_crank.connect("night_over", _on_night_over)
	_start()


func _process(delta: float) -> void:
	if ended or _blackout:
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
	_update_rotor_volume()
	_update_cold()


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
		_thought("Tank is full. Time to leave this forest.", 4.0)
		return
	escape()


func _update_cues() -> void:
	if _cue == null:
		return
	if _gas_cue_locked:
		return
	if _gas_cue_locked:
		_hide_cue()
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
			if _gas_cue_done:
				_hide_cue()
			else:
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
	for node in _hammer_list():
		if bool(node.get("is_held")):
			return true
	return false


func _is_hammer_node(node: Node) -> bool:
	if node.is_in_group("hammer"):
		return true
	var text := str(node.name).to_lower()
	if "item_name" in node:
		text += " " + str(node.get("item_name")).to_lower()
	return text.contains("hammer")


func _hammer_list() -> Array:
	var found := []
	if _scene == null:
		return found
	for node in _scene.find_children("*", "", true, false):
		if not ("is_held" in node):
			continue
		if not _is_hammer_node(node):
			continue
		found.append(node)
	return found


func _hammer_node() -> Node3D:
	for node in _hammer_list():
		if bool(node.get("is_held")):
			continue
		return node as Node3D
	return null
	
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
	_play_fx(_gas_stream)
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
	_play_start()
	_start_rotor_later(2.4)
	_gas_cue_locked = true
	if _black != null:
		_black.modulate.a = 1.0
	_blackout_reveal()


func _blackout_reveal() -> void:
	_blackout = true
	if _bar != null:
		_bar.visible = false
	if _cue_box != null:
		_cue_box.visible = false
	_hide_hint()
	await get_tree().create_timer(reveal_hold).timeout
	if _black != null and is_instance_valid(_black):
		var t := create_tween()
		t.tween_property(_black, "modulate:a", 0.0, 0.8)
		await t.finished
	_blackout = false
	if ended:
		return
		_thought("The rotor is fixed. Now the tank.", 4.0)
	if fuel_added:
		_set_task("Press F to get in the helicopter and fly away.")
	else:
		_set_task("Fill the tank. Find the gas can.")
	await get_tree().create_timer(3.7).timeout
	_gas_cue_locked = false
	await get_tree().create_timer(gas_cue_seconds).timeout
	_fade_gas_cue()


func escape() -> void:
	if ended:
		return
	ended = true
	_blackout = false
	escaped.emit()
	_stop_playing()
	_hide_hint()
	if _snd_rotor != null and sound_on:
		_snd_rotor.volume_db = rotor_volume_db + 6.0
		if not _snd_rotor.playing:
			_snd_rotor.play()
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

func _thought(text: String, hold: float = -1.0) -> void:
	if _crank != null and _crank.has_method("show_thought"):
		_crank.call("show_thought", text, hold)


func _hour_fraction() -> float:
	if _crank == null or not is_instance_valid(_crank):
		return 0.0
	if not ("hour" in _crank) or not ("last_hour" in _crank):
		return 0.0
	var last := float(_crank.get("last_hour"))
	if last <= 1.0:
		return 0.0
	return clampf((float(_crank.get("hour")) - 1.0) / (last - 1.0), 0.0, 1.0)


func _update_cold() -> void:
	if helicopter == null or not ("repair_speed" in helicopter):
		return
	helicopter.set("repair_speed", lerpf(1.0, repair_speed_at_last_hour, _hour_fraction()))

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



func _make_sound() -> void:
	if not sound_on:
		return
	_snd_wind = AudioStreamPlayer.new()
	_snd_wind.name = "Wind"
	_snd_wind.stream = _make_wind()
	_snd_wind.volume_db = wind_volume_db
	add_child(_snd_wind)
	_snd_wind.play()

	_snd_rotor = AudioStreamPlayer.new()
	_snd_rotor.name = "Rotor"
	_snd_rotor.stream = _make_rotor_loop()
	_snd_rotor.volume_db = rotor_volume_db
	add_child(_snd_rotor)

	_snd_fx = AudioStreamPlayer.new()
	_snd_fx.name = "Fx"
	_snd_fx.volume_db = fx_volume_db
	add_child(_snd_fx)
	_snd_hit = AudioStreamPlayer.new()
	_snd_hit.name = "Hit"
	_snd_hit.volume_db = hit_volume_db
	add_child(_snd_hit)
	_snd_start = AudioStreamPlayer.new()
	_snd_start.name = "Start"
	_snd_start.volume_db = start_volume_db
	add_child(_snd_start)

	_hammer_stream = _make_hammer()
	if hammer_sound != null and hammer_sound.get_length() > 0.05:
		_hammer_stream = hammer_sound
	print("HAMMER SOUND LENGTH ", _hammer_stream.get_length())

func _play_fx(stream: AudioStream) -> void:
	if not sound_on or _snd_fx == null or stream == null:
		return
	_snd_fx.stream = stream
	_snd_fx.play()

func _play_hit() -> void:
	if not sound_on or _snd_hit == null or _hammer_stream == null:
		return
	_snd_hit.stream = _hammer_stream
	_snd_hit.play()
	
func _play_start() -> void:
	if not sound_on or _snd_start == null or _start_stream == null:
		return
	_snd_start.stream = _start_stream
	_snd_start.play()


func _update_rotor_volume() -> void:
	if not sound_on or _snd_rotor == null or helicopter == null:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return
	var d := helicopter.global_position.distance_to(_player.global_position)
	var t := clampf(1.0 - (d - rotor_near) / maxf(rotor_far - rotor_near, 0.1), 0.0, 1.0)
	if t <= 0.0:
		_snd_rotor.volume_db = -80.0
	else:
		_snd_rotor.volume_db = rotor_volume_db + linear_to_db(t)


func _fade_gas_cue() -> void:
	if _cue_box == null or _cue == null or not _cue_box.visible:
		return
	if _cue.text != "Find the gas can and pick it up with E.":
		return
	_gas_cue_locked = true
	var t := create_tween()
	t.tween_property(_cue, "modulate:a", 0.0, 0.8)
	await t.finished
	_gas_cue_done = true
	_gas_cue_locked = false
	if _cue_box != null:
		_cue_box.visible = false
	_cue.modulate.a = 1.0
	

func _start_rotor_later(wait: float) -> void:
	if not sound_on or _snd_rotor == null:
		return
	await get_tree().create_timer(wait).timeout
	if _snd_rotor != null and is_instance_valid(_snd_rotor):
		_snd_rotor.play()


func _update_repair_sound() -> void:
	if not sound_on or rotor_fixed:
		_was_repairing = false
		return
	var node := _progress_node()
	var repairing := false
	if node != null and Input.is_action_pressed("Tool"):
		repairing = float(node.get("repair_timer")) > 0.0
	if repairing and not _was_repairing:
		_hit_clock = 0.0
		_play_hit()
	elif repairing:
		_hit_clock += get_process_delta_time()
		if _hit_clock >= 0.45:
			_hit_clock = 0.0
			_play_hit()
	_was_repairing = repairing


const SOUND_RATE := 22050


func _make_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SOUND_RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


func _make_hammer() -> AudioStreamWAV:
	var count := int(SOUND_RATE * 0.3)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var t := float(i) / SOUND_RATE
		var noise := randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.6
		var thud := sin(TAU * 120.0 * t) * exp(-t * 22.0) * 0.6
		var click := sin(TAU * 1800.0 * t) * exp(-t * 90.0) * 0.3
		out[i] = noise + thud + click
	return _make_wav(out, false)


func _make_gas() -> AudioStreamWAV:
	var count := int(SOUND_RATE * 1.4)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = 0.0
	var t := 0.05
	while t < 1.3:
		var start := int(t * SOUND_RATE)
		var freq := randf_range(240.0, 620.0)
		var life := int(randf_range(0.04, 0.09) * SOUND_RATE)
		for i in life:
			var k := start + i
			if k >= count:
				break
			var u := float(i) / SOUND_RATE
			out[k] += sin(TAU * freq * u) * exp(-u * 38.0) * 0.7
		t += randf_range(0.07, 0.16)
	return _make_wav(out, false)


func _make_rotor_start() -> AudioStreamWAV:
	var dur := 2.6
	var count := int(SOUND_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / SOUND_RATE
		var blend := clampf(t / dur, 0.0, 1.0)
		var freq := lerpf(28.0, 82.0, blend)
		phase += TAU * freq / SOUND_RATE
		var saw := fmod(phase / TAU, 1.0) * 2.0 - 1.0
		var slap := 0.55 + 0.45 * sin(TAU * lerpf(4.0, 15.0, blend) * t)
		var amp := clampf(t / 0.4, 0.0, 1.0)
		out[i] = (saw * 0.5 + randf_range(-1.0, 1.0) * 0.18) * slap * amp
	return _make_wav(out, false)


func _make_rotor_loop() -> AudioStreamWAV:
	var count := int(SOUND_RATE * 1.0)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var t := float(i) / SOUND_RATE
		var saw := fmod(78.0 * t, 1.0) * 2.0 - 1.0
		var slap := 0.6 + 0.4 * sin(TAU * 16.0 * t)
		var hum := sin(TAU * 156.0 * t) * 0.3
		out[i] = (saw * 0.45 + hum) * slap
	return _make_wav(out, true)


func _make_wind() -> AudioStreamWAV:
	var count := int(SOUND_RATE * 4.0)
	var fade := int(SOUND_RATE * 0.4)
	var buf := PackedFloat32Array()
	buf.resize(count + fade)
	var low := 0.0
	for i in buf.size():
		var t := float(i) / SOUND_RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.05)
		var swell := 0.6 + 0.4 * sin(TAU * 0.25 * t) * sin(TAU * 0.13 * t + 1.0)
		buf[i] = low * swell * 2.5
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = buf[i]
	for i in fade:
		var w := float(i) / float(fade)
		out[i] = buf[i] * w + buf[count + i] * (1.0 - w)
	return _make_wav(out, true)
