extends Node3D

@export var item_scene: PackedScene
@export var player: Node3D
@export var player_camera: Camera3D

@export_group("Spawn Distance")
@export var min_spawn_distance := 40.0
@export var max_spawn_distance := 100.0
@export var spawn_y := 0.0

@export_group("Spawn Settings")
@export var max_spawn_attempts := 40
@export_flags_3d_physics var obstacle_collision_mask := 1

@export_group("Spawn Timing")
@export var initial_spawn_delay := 120.0
@export var min_spawn_time := 5.0
@export var max_spawn_time := 15.0

@export_group("Clown Rotation")
@export var reverse_direction := true

@export_group("Clown Visibility")
@export var disappear_delay := 0.5
@export_range(5.0, 90.0) var disappear_angle := 25.0

@export_group("Aggro")
@export var aggro_distance := 10.0
@export var run_speed := 8.0
@export var aggro_duration := 10.0
@export var run_animation_name: StringName = "Clown_running"

@export_group("Kill")
@export var kill_distance := 3.0
@export var jumpscare_scale := 1.5
@export var jumpscare_hold := 1.1
@export var jumpscare_db := 9.0

@export_group("Sound")
@export var appear_sound_path := "res://sounds/clown-laughter.mp3"
@export var vanish_sound_path := "res://sounds/clown_vanish.wav"
@export var sound_db := -3.0
@export var sound_unit_size := 30.0
@export_range(0.0, 1.0) var echo_amount := 0.35
@export var sound_max_distance := 160.0
@export_range(500.0, 20000.0) var far_cutoff_hz := 3500.0
@export_range(-40.0, 0.0) var far_cutoff_db := -6.0

var current_clown: Node3D = null
var has_been_seen := false
var invisible_timer := 0.0
var is_aggressive := false
var aggro_timer := 0.0
var killed := false
var _clown_anim: AnimationPlayer
var _appear: AudioStream
var _vanish: AudioStream
var _echo_bus := ""


func _ready():
	randomize()
	_setup_echo()
	_appear = _load_stream(appear_sound_path)
	_vanish = _load_stream(vanish_sound_path)
	print("Clown setup: scene=", item_scene != null,
		" player=", player != null,
		" camera=", player_camera != null,
		" appear=", _appear != null,
		" vanish=", _vanish != null)
	if item_scene == null or player == null:
		push_error("Clown spawner needs Item Scene and Player set.")
	if player_camera == null:
		push_error("Clown spawner needs Player Camera set, or no clown will spawn.")
	spawn_loop()


func _setup_echo():
	_echo_bus = "ClownEcho"
	if AudioServer.get_bus_index(_echo_bus) != -1:
		return
	AudioServer.add_bus()
	var index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, _echo_bus)
	AudioServer.set_bus_send(index, "Master")
	var reverb = AudioEffectReverb.new()
	reverb.room_size = 0.9
	reverb.damping = 0.35
	reverb.spread = 1.0
	reverb.wet = echo_amount
	reverb.dry = 1.0
	AudioServer.add_bus_effect(index, reverb)


func _load_stream(path: String) -> AudioStream:
	if path != "" and ResourceLoader.exists(path):
		return load(path) as AudioStream
	push_warning("Clown sound missing: " + path)
	var fallback := _first_sound()
	if fallback == "":
		push_error("No sound found in res://sounds/.")
		return null
	push_warning("Clown will use " + fallback + " instead.")
	return load(fallback) as AudioStream


func _first_sound() -> String:
	var folder := "res://sounds/"
	if not DirAccess.dir_exists_absolute(folder):
		push_error("Folder res://sounds/ not found.")
		return ""
	var pick := ""
	for file in DirAccess.get_files_at(folder):
		var lower := file.to_lower()
		if lower.ends_with(".import") or lower.ends_with(".uid"):
			continue
		if not (lower.ends_with(".mp3") or lower.ends_with(".wav") or lower.ends_with(".ogg")):
			continue
		if lower.contains("vanish") or lower.contains("appear"):
			continue
		if lower.contains("laugh"):
			return folder + file
		if pick == "":
			pick = folder + file
	return pick


func spawn_loop():
	await get_tree().create_timer(initial_spawn_delay).timeout
	while true:
		if killed:
			return
		if not is_instance_valid(current_clown):
			spawn_clown()
		await get_tree().create_timer(
			randf_range(min_spawn_time, max_spawn_time)
		).timeout


func spawn_clown():
	if item_scene == null or player == null:
		return

	for attempt in range(max_spawn_attempts):
		var angle = randf_range(0.0, TAU)
		var distance = randf_range(
			min_spawn_distance,
			max_spawn_distance
		)

		var x = player.global_position.x + cos(angle) * distance
		var z = player.global_position.z + sin(angle) * distance

		var spawn_position = Vector3(x, spawn_y, z)

		if not has_clear_view(spawn_position):
			continue

		current_clown = item_scene.instantiate()
		get_tree().current_scene.add_child(current_clown)

		current_clown.global_position = spawn_position

		has_been_seen = false
		invisible_timer = 0.0
		is_aggressive = false
		aggro_timer = 0.0
		_clown_anim = current_clown.find_child("AnimationPlayer", true, false) as AnimationPlayer
		play_sound(_appear, spawn_position)
		return


func has_clear_view(spawn_position: Vector3) -> bool:
	if player_camera == null:
		return false

	var space_state = get_world_3d().direct_space_state

	var target_points = [
		spawn_position + Vector3.UP * 0.5,
		spawn_position + Vector3.UP * 1.5,
		spawn_position + Vector3.UP * 2.5
	]

	var exclude = []

	if player is CollisionObject3D:
		exclude.append(player.get_rid())

	for target in target_points:
		var query = PhysicsRayQueryParameters3D.create(
			player_camera.global_position,
			target,
			obstacle_collision_mask,
			exclude
		)

		var result = space_state.intersect_ray(query)

		if not result.is_empty():
			return false

	return true


func play_sound(stream: AudioStream, at: Vector3, extra_db := 0.0) -> void:
	if stream == null:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.volume_db = sound_db + extra_db
	audio.unit_size = sound_unit_size
	audio.max_distance = sound_max_distance
	audio.attenuation_filter_cutoff_hz = far_cutoff_hz
	audio.attenuation_filter_db = far_cutoff_db
	if _echo_bus != "":
		audio.bus = _echo_bus
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		print("Clown sound: ", stream.resource_path,
			" at ", roundi(cam.global_position.distance_to(at)), " m")
	scene.add_child(audio)
	audio.global_position = at + Vector3.UP * 1.5
	audio.finished.connect(_free_later.bind(audio))
	audio.play()


func _free_later(audio) -> void:
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(audio):
		audio.queue_free()


func _process(delta):
	if killed:
		return

	if not is_instance_valid(current_clown):
		current_clown = null
		return

	if player == null or player_camera == null:
		return

	var target = Vector3(
		player.global_position.x,
		current_clown.global_position.y,
		player.global_position.z
	)

	var direction = player.global_position - current_clown.global_position
	direction.y = 0.0
	var distance = direction.length()

	if direction.length_squared() > 0.001:
		current_clown.look_at(target, Vector3.UP)
		if reverse_direction:
			current_clown.rotate_y(PI)

	if distance <= kill_distance:
		_kill()
		return

	if not is_aggressive and distance <= aggro_distance:
		_start_aggro()

	if is_aggressive:
		aggro_timer += delta
		if direction.length_squared() > 0.001:
			current_clown.global_position += direction.normalized() * run_speed * delta
		if aggro_timer >= aggro_duration:
			play_sound(_vanish, current_clown.global_position)
			current_clown.queue_free()
			current_clown = null
			is_aggressive = false
			has_been_seen = false
			_clown_anim = null
		return

	var to_clown = (
		current_clown.global_position - player_camera.global_position
	).normalized()

	var camera_forward = -player_camera.global_transform.basis.z

	var dot = clamp(camera_forward.dot(to_clown), -1.0, 1.0)

	var angle = rad_to_deg(acos(dot))

	var in_front = not player_camera.is_position_behind(
		current_clown.global_position
	)

	var can_see_clown = in_front and angle <= disappear_angle

	if can_see_clown:
		has_been_seen = true
		invisible_timer = 0.0

	elif has_been_seen:
		invisible_timer += delta

		if invisible_timer >= disappear_delay:
			play_sound(_vanish, current_clown.global_position)
			current_clown.queue_free()
			current_clown = null
			has_been_seen = false
			invisible_timer = 0.0
			_clown_anim = null


func _start_aggro() -> void:
	is_aggressive = true
	aggro_timer = 0.0
	has_been_seen = true
	invisible_timer = 0.0
	if _clown_anim == null and is_instance_valid(current_clown):
		_clown_anim = current_clown.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _clown_anim == null:
		return
	if _clown_anim.has_animation(run_animation_name):
		_clown_anim.play(run_animation_name)
	elif _clown_anim.get_animation_list().size() > 0:
		_clown_anim.play(_clown_anim.get_animation_list()[0])


func _kill() -> void:
	if killed:
		return
	killed = true
	var cam := player_camera
	if cam == null:
		cam = get_viewport().get_camera_3d()
	_freeze_player()
	var face := player.global_position
	if cam != null:
		face = cam.global_position
	if is_instance_valid(current_clown):
		if cam != null:
			var front := -cam.global_transform.basis.z
			var spot := cam.global_position + front * 1.2
			current_clown.global_position = Vector3(spot.x, cam.global_position.y - 0.2, spot.z)
			current_clown.look_at(Vector3(cam.global_position.x, current_clown.global_position.y, cam.global_position.z), Vector3.UP)
		current_clown.scale = Vector3.ONE * jumpscare_scale
	play_sound(_appear, face, jumpscare_db)
	_show_death()


func _freeze_player() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player == null:
		return
	if "controls_enabled" in player:
		player.set("controls_enabled", false)
	var body := player as CharacterBody3D
	if body != null:
		body.velocity = Vector3.ZERO
		body.set_physics_process(false)


func _show_death() -> void:
	var flash := CanvasLayer.new()
	flash.layer = 19
	add_child(flash)
	var white := ColorRect.new()
	white.color = Color(1, 1, 1, 0.8)
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.add_child(white)
	var fade := create_tween()
	fade.tween_property(white, "color:a", 0.0, 0.3)

	await get_tree().create_timer(jumpscare_hold).timeout
	if not is_inside_tree():
		return

	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0.0, 0.0, 0.0, 0.0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)

	var title := Label.new()
	title.text = "THE CLOWN GOT YOU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.85, 0.12, 0.1, 1.0))
	box.add_child(title)

	var hint := Label.new()
	hint.text = "Press R to try again"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9, 1.0))
	box.add_child(hint)

	var reveal := create_tween()
	reveal.tween_property(black, "color:a", 0.94, 0.5)
	box.modulate.a = 0.0
	var text_in := create_tween()
	text_in.tween_property(box, "modulate:a", 1.0, 0.4).set_delay(0.45)


func _input(event: InputEvent) -> void:
	if not killed:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_tree().reload_current_scene()
