class_name Player


extends CharacterBody3D

@export_group("Movement")
@export var speed := 8.0                 # top runn speed ( m/s )
@export var sprint_speed := 13.0
@export var ground_acceleration := 60.0  # how fast you reach top speed on ground
@export var ground_friction := 40.0      # how fast you stop when no key is held
@export var air_acceleration := 20.0     # how much you can steer in the air

@export_group("Jumping")
@export var jump_velocity := 7.5         # upward speed at jump start
@export var gravity_multiplier := 2.0    # higher = snappier nd less floaty
@export var jump_cut := 0.5              # releasing jump early multiplies upward speed by this
@export var coyote_time := 0.1           # grace period to jump after leaving a ledge
@export var jump_buffer_time := 0.1      # grace period for pressing jump just before

@export_group("Speed Feel")
@export var camera: Camera3D
@export var base_fov := 80.0            # FOV when standing still
@export var max_fov_bonus := 18.0       # extra degrees at top speed
@export var fov_full_speed := 13.0      # horizontal speed (m/s) where the bonus maxes out
@export var fov_widen_smoothing := 5.0
@export var fov_narrow_smoothing := 3.0
@export var tilt_amount := 1.0          # degrees of roll when strafing
@export var tilt_smoothing := 6.0

@export_group("Stamina")
@export var sprint_seconds := 3.5
@export var recover_seconds := 5.0
@export var recover_delay := 0.6
@export var tired_at := 0.3
@export var bar_width := 320.0

@export_group("Camera")
@export var look_sensitivity := 0.002
@onready var camera_pivot = $CameraPivot

@export_group("Debug")
@export var debug_label: Label  

var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var is_sprinting := false
var controls_enabled := true
var stamina := 1.0

var _tired := false
var _recover_pause := 0.0
var _bar_fill: ColorRect

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_stamina_bar()
	_add_compass()

func _add_compass() -> void:
	var script := load("res://scripts/UI/compass.gd")
	if script == null:
		push_warning("Compass script not found at res://scripts/UI/compass.gd")
		return
	var compass: Node = script.new()
	compass.name = "Compass"
	add_child(compass)

func _build_stamina_bar() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)

	var track := ColorRect.new()
	track.color = Color(1.0, 1.0, 1.0, 0.10)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.anchor_left = 0.5
	track.anchor_right = 0.5
	track.anchor_top = 1.0
	track.anchor_bottom = 1.0
	track.offset_left = -bar_width * 0.5
	track.offset_right = bar_width * 0.5
	track.offset_top = -64.0
	track.offset_bottom = -62.0
	layer.add_child(track)

	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(1.0, 1.0, 1.0, 0.88)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.anchor_left = 0.5
	_bar_fill.anchor_right = 0.5
	_bar_fill.anchor_top = 1.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.offset_left = -bar_width * 0.5
	_bar_fill.offset_right = bar_width * 0.5
	_bar_fill.offset_top = -64.0
	_bar_fill.offset_bottom = -62.0
	layer.add_child(_bar_fill)

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion:
		# horizontal rotation
		rotate_y(-event.relative.x * look_sensitivity)

		# vertical camera rotation
		camera_pivot.rotate_x(-event.relative.y * look_sensitivity)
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

	if controls_enabled and Input.is_action_just_pressed("ui_accept"):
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

	# horizontal movement and sprint yada yada
	var input_dir := Vector2.ZERO
	if controls_enabled:
		input_dir = Input.get_vector("left", "right", "up", "down")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var wants_sprint := Input.is_action_pressed("sprint") and input_dir != Vector2.ZERO
	is_sprinting = wants_sprint and not _tired and stamina > 0.0

	if is_sprinting:
		stamina = maxf(stamina - delta / maxf(sprint_seconds, 0.01), 0.0)
		_recover_pause = recover_delay
		if stamina <= 0.0:
			_tired = true
	else:
		_recover_pause = maxf(_recover_pause - delta, 0.0)
		if _recover_pause <= 0.0:
			stamina = minf(stamina + delta / maxf(recover_seconds, 0.01), 1.0)
		if _tired and stamina >= tired_at:
			_tired = false

	var target_speed := sprint_speed if is_sprinting else speed

	#horizontal movement
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)

	# jumpbuffer
	if on_floor and not jumped:
		if direction != Vector3.ZERO:
			horizontal = horizontal.move_toward(direction * target_speed, ground_acceleration * delta)
		else:
			horizontal = horizontal.move_toward(Vector3.ZERO, ground_friction * delta)
	else:
		if direction != Vector3.ZERO:
			var along := horizontal.dot(direction)
			var add := clampf(target_speed - along, 0.0, air_acceleration * delta)
			horizontal += direction * add
		if horizontal.length() > target_speed:
			horizontal = horizontal.normalized() * target_speed

	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _process(delta: float) -> void:
	if _bar_fill != null:
		_bar_fill.offset_right = -bar_width * 0.5 + bar_width * stamina
	if camera == null:
		return

	# fov widens as horizontal speed goes up, starts at half of top speed
	var h_speed := Vector2(velocity.x, velocity.z).length()
	var t := clampf(inverse_lerp(speed * 0.5, fov_full_speed, h_speed), 0.0, 1.0)
	var target_fov := base_fov + max_fov_bonus * t

# widen quickly, narrow slowly
	var smoothing := fov_widen_smoothing if target_fov > camera.fov else fov_narrow_smoothing
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-smoothing * delta))

	# slight roll toward the direction youre strafing
	var lateral := velocity.dot(global_transform.basis.x)
	var target_roll := deg_to_rad(-clampf(lateral / sprint_speed, -1.0, 1.0) * tilt_amount)
	camera.rotation.z = lerpf(camera.rotation.z, target_roll, 1.0 - exp(-tilt_smoothing * delta))

	move_and_slide()
	
	
	# debug readout (after move_and_slide so it shows the real velocity)
	if debug_label and debug_label.visible:
		var horizontal_speed := Vector2(velocity.x, velocity.z).length()
		debug_label.text = "Speed: %.1f m/s\nVertical: %.1f m/s\nOn floor: %s" % [
			horizontal_speed, velocity.y, is_on_floor()
		]
		
		
		
