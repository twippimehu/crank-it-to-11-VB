
extends Node3D

@export var item_scene: PackedScene
@export var player: Node3D
@export var player_camera: Camera3D

@export_group("Spawn Distance")
@export var min_spawn_distance := 40.0
@export var max_spawn_distance := 100.0
@export var spawn_y := 0.0

@export_group("Clown Rotation")
@export var model_rotation_offset := 0.0

@export_group("Spawn Timing")
@export var min_spawn_time := 5.0
@export var max_spawn_time := 15.0

var current_clown: Node3D = null
var has_been_seen := false


func _ready():
	randomize()
	spawn_loop()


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

	current_clown = item_scene.instantiate()
	get_tree().current_scene.add_child(current_clown)

	var angle = randf_range(0.0, TAU)

	var distance = randf_range(
		min_spawn_distance,
		max_spawn_distance
	)

	var x = player.global_position.x + cos(angle) * distance
	var z = player.global_position.z + sin(angle) * distance

	current_clown.global_position = Vector3(x, spawn_y, z)

	has_been_seen = false


func _process(_delta):
	if not is_instance_valid(current_clown):
		current_clown = null
		return

	if player == null or player_camera == null:
		return

	# Calculate direction towards player
	var direction = player.global_position - current_clown.global_position
	direction.y = 0

	# Rotate clown towards player
	if direction.length_squared() > 0.001:
		var target_angle = atan2(-direction.x, -direction.z)

		current_clown.global_rotation.y = (
			target_angle + deg_to_rad(model_rotation_offset)
		)

	# Check if player is looking at clown
	var to_clown = (
		current_clown.global_position - player_camera.global_position
	).normalized()

	var camera_forward = -player_camera.global_transform.basis.z

	var looking = camera_forward.dot(to_clown) > 0.985

	if looking:
		has_been_seen = true

	elif has_been_seen:
		current_clown.queue_free()
		current_clown = null
		has_been_seen = false
