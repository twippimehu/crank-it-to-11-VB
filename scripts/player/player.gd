
extends CharacterBody3D

@export_group("Movement")
@export var speed := 8.0                 # top runn speed ( m/s )
@export var ground_acceleration := 60.0  # how fast you reach top speed on ground
@export var ground_friction := 40.0      # how fast you stop when no key is held
@export var air_acceleration := 20     # how much you can steer in the air

@export_group("Jumping")
@export var jump_velocity := 7.5         # upward speed at jump start
@export var gravity_multiplier := 2    # higher = snappier, less floaty
@export var jump_cut := 0.5              # releasing jump early multiplies upward speed by this
@export var coyote_time := 0.1           # grace period to jump after leaving a ledge
@export var jump_buffer_time := 0.1      # grace period for pressing jump just before

@export_group("Speed Feel")
@export var camera: Camera3D
@export var base_fov := 80.0            # FOV when standing still
@export var max_fov_bonus := 25.0       # extra degrees at top speed
@export var fov_full_speed := 12.0      # horizontal speed (m/s) where the bonus maxes out
@export var fov_smoothing := 6.0
@export var tilt_amount := 2.0          # degrees of roll when strafing
@export var tilt_smoothing := 8.0

@export_group("Camera")
@export var mouse_sensitivity = 0.002
@onready var camera_pivot = $CameraPivot

@export_group("Debug")
@export var debug_label: Label  # assign in the Inspector. F3 toggle

var coyote_timer := 0.0
var jump_buffer_timer := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		# horizontal rotation
		rotate_y(-event.relative.x * mouse_sensitivity)

		# vertical camera rotation
		camera_pivot.rotate_x(-event.relative.y * mouse_sensitivity)
		camera_pivot.rotation.x = clamp(
			camera_pivot.rotation.x,
			deg_to_rad(-89),
			deg_to_rad(89)
		)

	# F3 toggles the debug readout
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		if debug_label:
			debug_label.visible = not debug_label.visible

	# release mouse with esc
	if event.is_action_pressed("cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# recapture mouse with left click
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()

	# timers
	if on_floor:
		coyote_timer = coyote_time
	else:
		coyote_timer = max(coyote_timer - delta, 0.0)

	if Input.is_action_just_pressed("ui_accept"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = max(jump_buffer_timer - delta, 0.0)

	#grav
	if not on_floor:
		velocity += get_gravity() * gravity_multiplier * delta

	#jump
	var jumped := false
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		jumped = true

	# releasing jump early while rising gives a shorter hop
	if Input.is_action_just_released("ui_accept") and velocity.y > 0.0:
		velocity.y *= jump_cut

	# horizontal movement
	var input_dir := Input.get_vector("left", "right", "up", "down")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)

	# a frame where you jump counts as in the air so friction cant eat momentum
	if on_floor and not jumped:
		if direction != Vector3.ZERO:
			horizontal = horizontal.move_toward(direction * speed, ground_acceleration * delta)
		else:
			horizontal = horizontal.move_toward(Vector3.ZERO, ground_friction * delta)
	else:
		# air: you can add speed in your input direction up to the top speed,
		# but excess momentum (from a fast jump) is never taken away
		if direction != Vector3.ZERO:
			var along := horizontal.dot(direction)
			var add := clampf(speed - along, 0.0, air_acceleration * delta)
			horizontal += direction * add

	velocity.x = horizontal.x
	velocity.z = horizontal.z

func _process(delta: float) -> void:
	if camera == null:
		return

	# fov widens as horizontal speed goes up, starts at half of top speed
	var h_speed := Vector2(velocity.x, velocity.z).length()
	var t := clampf(inverse_lerp(speed * 0.5, fov_full_speed, h_speed), 0.0, 1.0)
	var target_fov := base_fov + max_fov_bonus * t
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-fov_smoothing * delta))

	# slight roll toward the direction youre strafing
	var strafe := Input.get_axis("left", "right")
	var target_roll := deg_to_rad(-strafe * tilt_amount)
	camera.rotation.z = lerpf(camera.rotation.z, target_roll, 1.0 - exp(-tilt_smoothing * delta))

	move_and_slide()
	
	
	# debug readout (after move_and_slide so it shows the real velocity)
	if debug_label and debug_label.visible:
		var horizontal_speed := Vector2(velocity.x, velocity.z).length()
		debug_label.text = "Speed: %.1f m/s\nVertical: %.1f m/s\nOn floor: %s" % [
			horizontal_speed, velocity.y, is_on_floor()
		]
		
		
		
