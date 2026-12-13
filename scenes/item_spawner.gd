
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

@export_group("Stalking")
@export var stalk_speed := 1.0
@export var aggro_distance := 10.0

@export_group("Aggro")
@export var run_speed := 8.0
@export var aggro_duration := 10.0
@export var run_animation_name: StringName = "Clown_walking"

@export_group("Clown Rotation")
@export var rotation_speed := 8.0

@export_group("Visibility")
@export var disappear_delay := 0.5
@export var visibility_height := 1.5

var current_clown: Node3D = null

var has_been_seen := false
var invisible_timer := 0.0

var is_aggressive := false
var aggro_timer := 0.0


func _ready():
	randomize()
	spawn_loop()


# -------------------------
# ROTATION
# -------------------------

func get_player_angle() -> float:
	var direction = player.global_position - current_clown.global_position
	direction.y = 0.0

	return atan2(-direction.x, -direction.z) + PI


func face_player(delta: float, instant := false):
	if not is_instance_valid(current_clown):
		return

	if player == null:
		return

	var target_angle = get_player_angle()

	if instant:
		current_clown.global_rotation.y = target_angle
	else:
		current_clown.global_rotation.y = lerp_angle(
			current_clown.global_rotation.y,
			target_angle,
			1.0 - exp(-rotation_speed * delta)
		)


# -------------------------
# SPAWNING
# -------------------------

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

		# Spawn facing the player.
		face_player(0.0, true)

		has_been_seen = false
		invisible_timer = 0.0

		is_aggressive = false
		aggro_timer = 0.0

		return


# -------------------------
# CHECK SPAWN OBSTACLES
# -------------------------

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


# -------------------------
# CHECK PLAYER VISIBILITY
# -------------------------

func can_player_see_clown() -> bool:
	if not is_instance_valid(current_clown):
		return false

	var space_state = get_world_3d().direct_space_state

	var camera_position = player_camera.global_position

	var clown_position = (
		current_clown.global_position
		+ Vector3.UP * visibility_height
	)

	var exclude = []

	if player is CollisionObject3D:
		exclude.append(player.get_rid())

	var query = PhysicsRayQueryParameters3D.create(
		camera_position,
		clown_position,
		obstacle_collision_mask,
		exclude
	)

	var result = space_state.intersect_ray(query)

	if not result.is_empty():
		var hit_object = result.get("collider")

		if hit_object is Node and current_clown.is_ancestor_of(hit_object):
			return true

	return result.is_empty()


# -------------------------
# MAIN AI
# -------------------------

func _process(delta):
	if not is_instance_valid(current_clown):
		current_clown = null
		return

	if player == null or player_camera == null:
		return

	var direction = player.global_position - current_clown.global_position
	direction.y = 0.0

	var distance = direction.length()

	# Check aggro distance.
	if not is_aggressive and distance <= aggro_distance:
		start_aggro()

	# -------------------------
	# AGGRESSIVE MODE
	# -------------------------

	if is_aggressive:

		# Continuously rotate towards the player while running.
		face_player(delta)

		aggro_timer += delta

		if direction.length_squared() > 0.001:

			current_clown.global_position += (
				direction.normalized() * run_speed * delta
			)

		if aggro_timer >= aggro_duration:
			remove_clown()

		return

	# -------------------------
	# NORMAL VISIBILITY
	# -------------------------

	var screen_position = player_camera.unproject_position(
		current_clown.global_position
	)

	var viewport_size = get_viewport().get_visible_rect().size

	var in_front = not player_camera.is_position_behind(
		current_clown.global_position
	)

	var on_screen = (
		screen_position.x >= 0
		and screen_position.x <= viewport_size.x
		and screen_position.y >= 0
		and screen_position.y <= viewport_size.y
	)

	var can_see = (
		in_front
		and on_screen
		and can_player_see_clown()
	)

	# -------------------------
	# PLAYER SEES CLOWN
	# -------------------------

	if can_see:

		has_been_seen = true
		invisible_timer = 0.0

		# Freeze while watched.
		return

	# -------------------------
	# PLAYER LOOKS AWAY
	# -------------------------

	if has_been_seen:

		invisible_timer += delta

		if invisible_timer >= disappear_delay:
			remove_clown()

		return

	# -------------------------
	# STALKING MODE
	# -------------------------

	# Rotate towards the player while stalking.
	face_player(delta)

	if direction.length_squared() > 0.001:

		current_clown.global_position += (
			direction.normalized() * stalk_speed * delta
		)


# -------------------------
# START AGGRO
# -------------------------

func start_aggro():
	is_aggressive = true
	aggro_timer = 0.0

	var anim = current_clown.find_child(
		"AnimationPlayer",
		true,
		false
	)

	if anim != null:

		if anim.has_animation(run_animation_name):
			anim.play(run_animation_name)
			print("Clown running animation started!")

		else:
			print("Animation not found: ", run_animation_name)
			print("Available animations: ", anim.get_animation_list())

	else:
		print("AnimationPlayer not found inside Clown!")


# -------------------------
# REMOVE CLOWN
# -------------------------

func remove_clown():
	if is_instance_valid(current_clown):
		current_clown.queue_free()

	current_clown = null

	has_been_seen = false
	invisible_timer = 0.0

	is_aggressive = false
	aggro_timer = 0.0
