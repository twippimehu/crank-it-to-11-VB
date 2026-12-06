extends Node3D

@export var player: Player
@export var lava: Lava
@export var world_environment: WorldEnvironment
@export var look_target: Node3D            # Marker3D the camera turns toward
@export var crank_display: CrankDisplay

@export_group("Reveal")
@export var forest_fog_density := 0.008    # thick haze hides the mountain
@export var reveal_fog_density := 0.001    # haze thins so the mountain appears
@export var turn_duration := 2.5           # seconds to turn toward the mountain
@export var fog_lift_duration := 5.0       # seconds for the fog to clear
@export var look_up_degrees := 12.0        # camera pitch at the end of the turn
@export var lava_start_delay := 2.0        # seconds after control returns

var section := 1


func _ready() -> void:
	# Set the fog on every start: the Environment resource is shared and keeps
	# runtime changes, so without this a restart after dying would keep the
	# thin reveal fog.
	var env := world_environment.environment
	env.fog_enabled = true
	env.fog_density = forest_fog_density

	crank_display.set_level(1, false)

	var goal = get_tree().get_first_node_in_group("section_goal")
	if goal:
		goal.reached.connect(_on_section_one_finished)
	else:
		push_warning("No node in group 'section_goal' found - is Segment1 in the scene?")


func _on_section_one_finished() -> void:
	if section != 1:
		return
	section = 2

	# lock controls and stop sliding
	player.controls_enabled = false
	player.velocity.x = 0.0
	player.velocity.z = 0.0

	crank_display.set_level(2, true)

	# turn to face the mountain
	var to_target := look_target.global_position - player.global_position
	var target_yaw := atan2(-to_target.x, -to_target.z)
	var start_yaw := player.rotation.y

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		func(w: float) -> void: player.rotation.y = lerp_angle(start_yaw, target_yaw, w),
		0.0, 1.0, turn_duration)
	tween.tween_property(player.camera_pivot, "rotation:x", deg_to_rad(look_up_degrees), turn_duration)
	tween.tween_property(world_environment.environment, "fog_density", reveal_fog_density, fog_lift_duration)
	await tween.finished

	# player takes over again, then the lava starts
	player.controls_enabled = true
	await get_tree().create_timer(lava_start_delay).timeout
	lava.start()
