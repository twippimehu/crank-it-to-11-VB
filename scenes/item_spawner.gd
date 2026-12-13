
extends Node3D

@export var item_scene: PackedScene
@export var player: Node3D
@export var player_camera: Camera3D
@export var animation_player: AnimationPlayer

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

var current_clown: Node3D = null

var has_been_seen := false
var invisible_timer := 0.0

var is_aggressive := false
var aggro_timer := 0.0


func _ready():
	randomize()
	spawn_loop()


func spawn_loop():
	await get_tree().create_timer(initial_spawn_delay).timeout

	while true:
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

	# Direction towards player
	var direction = player.global_position - current_clown.global_position
	direction.y = 0.0

	var distance = direction.length()

	if direction.length_squared() > 0.001:

		# Face player
		var target_angle = atan2(-direction.x, -direction.z)

		if reverse_direction:
			target_angle += PI

		current_clown.global_rotation.y = target_angle

	# Check distance and activate aggression
	if not is_aggressive and distance <= aggro_distance:
		start_aggro()

	# AGGRESSIVE BEHAVIOUR
	if is_aggressive:

		aggro_timer += delta

		# Run towards player
		if direction.length_squared() > 0.001:
			current_clown.global_position += (
				direction.normalized() * run_speed * delta
			)

		# Disappear after 10 seconds
		if aggro_timer >= aggro_duration:
			current_clown.queue_free()
			current_clown = null

			is_aggressive = false
			has_been_seen = false
			return

		# Do not run normal disappearance checks
		return

	# NORMAL VISIBILITY CHECK
	var screen_position = player_camera.unproject_position(
		current_clown.global_position
	)

	var viewport_size = get_viewport().get_visible_rect().size

	var in_front = not player_camera.is_position_behind(
		current_clown.global_position
	)

	var to_clown = (
		current_clown.global_position - player_camera.global_position
	).normalized()

	var camera_forward = -player_camera.global_transform.basis.z

	var dot = clamp(camera_forward.dot(to_clown), -1.0, 1.0)

	var angle = rad_to_deg(acos(dot))

	var on_screen = (
		screen_position.x >= 0
		and screen_position.x <= viewport_size.x
		and screen_position.y >= 0
		and screen_position.y <= viewport_size.y
	)

	var can_see_clown = (
		in_front
		and on_screen
		and angle <= disappear_angle
	)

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


func start_aggro():
	is_aggressive = true
	aggro_timer = 0.0

	# Play running animation
	if animation_player != null:
		animation_player.play(run_animation_name)
