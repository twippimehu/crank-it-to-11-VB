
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

var current_clown: Node3D = null
var has_been_seen := false
var invisible_timer := 0.0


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


func _process(delta):
	if not is_instance_valid(current_clown):
		current_clown = null
		return

	if player == null or player_camera == null:
		return

	# Face the player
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

	# Check viewing angle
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
			current_clown.queue_free()
			current_clown = null
			has_been_seen = false
			invisible_timer = 0.0
