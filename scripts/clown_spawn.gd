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
@export var min_spawn_time := 5.0
@export var max_spawn_time := 15.0

@export_group("Clown Rotation")
@export var reverse_direction := true

@export_group("Clown Visibility")
@export var disappear_delay := 0.5
@export_range(5.0, 90.0) var disappear_angle := 25.0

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
var _appear: AudioStream
var _vanish: AudioStream
var _echo_bus := ""


func _ready():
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
	while true:
		await get_tree().create_timer(
			randf_range(min_spawn_time, max_spawn_time)
		).timeout

		if not is_instance_valid(current_clown):
			spawn_clown()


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


func play_sound(stream: AudioStream, at: Vector3) -> void:
	if stream == null:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.volume_db = sound_db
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

	var direction = target - current_clown.global_position

	if direction.length_squared() > 0.001:
		current_clown.look_at(target, Vector3.UP)

		if reverse_direction:
			current_clown.rotate_y(PI)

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
