
extends RigidBody3D
## Pick this item up with E.

@export var item_name := "gas can"
@export var pickup_range := 3.0
@export var glow_color := Color(1.0, 0.86, 0.6)
@export var glow_energy := 0.9
@export var glow_range := 2.5
@export var held_yaw_degrees := 0.0
@export var held_forward := 0.0

var player_camera: Camera3D
var hand_position: Marker3D
var is_held := false

var _looking := false
var _glow: OmniLight3D
var _glow_tween: Tween
static var _prompt: Label


func _ready() -> void:
	player_camera = get_tree().get_first_node_in_group("player_camera")
	hand_position = get_tree().get_first_node_in_group("hand_position")

	# Identify this item as a hammer if its name is "hammer".
	if item_name.to_lower() == "hammer":
		add_to_group("hammer")

	_glow = OmniLight3D.new()
	_glow.light_color = glow_color
	_glow.light_energy = 0.0
	_glow.omni_range = glow_range
	_glow.shadow_enabled = false
	_glow.position = Vector3(0.0, 0.4, 0.0)
	add_child(_glow)

	_make_prompt.call_deferred()

	print("ITEM SCRIPT RUNNING: ", item_name)


func _process(_delta: float) -> void:
	if is_held and hand_position:
		global_transform = hand_position.global_transform

		if held_yaw_degrees != 0.0:
			rotate_object_local(Vector3(0, 1, 0), deg_to_rad(held_yaw_degrees))

		if held_forward != 0.0:
			translate_object_local(Vector3(0, 0, held_forward))


func _physics_process(_delta: float) -> void:
	if is_held or player_camera == null:
		_set_looking(false)
		return

	_set_looking(_is_under_crosshair())


func _is_under_crosshair() -> bool:
	var direction := -player_camera.global_transform.basis.z

	var query := PhysicsRayQueryParameters3D.create(
		player_camera.global_position,
		player_camera.global_position + direction * pickup_range
	)

	var result := get_world_3d().direct_space_state.intersect_ray(query)

	return result.get("collider") == self


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return

	if is_held:
		drop_item()
		return

	if _looking:
		pickup_item()


func pickup_item() -> void:
	is_held = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

	add_to_group("currently_held_item")

	_set_looking(false)

	print("PICKED UP: ", item_name)
	print("GROUPS: ", get_groups())


func drop_item() -> void:
	is_held = false
	freeze = false

	remove_from_group("currently_held_item")

	print("DROPPED: ", item_name)


func _set_looking(value: bool) -> void:
	if _looking == value:
		return

	_looking = value
	_tween_glow(glow_energy if value else 0.0)
	_update_prompt()


func _tween_glow(target: float) -> void:
	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()

	_glow_tween = create_tween()
	_glow_tween.tween_property(
		_glow,
		"light_energy",
		target,
		0.2
	).set_trans(Tween.TRANS_SINE)


func _make_prompt() -> void:
	if is_instance_valid(_prompt):
		return

	var scene := get_tree().current_scene
	if scene == null:
		return

	var hud := scene.get_node_or_null("HUD")
	if hud == null:
		push_warning("No HUD node found. The 'Press E' text will not show.")
		return

	_prompt = Label.new()
	_prompt.name = "PickupPrompt"
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 0.5
	_prompt.anchor_bottom = 0.5
	_prompt.offset_left = -300.0
	_prompt.offset_right = 300.0
	_prompt.offset_top = 70.0
	_prompt.offset_bottom = 110.0
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color(1, 1, 1))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.visible = false

	hud.add_child(_prompt)


func _update_prompt() -> void:
	if not is_instance_valid(_prompt):
		return

	_prompt.text = "Press E to pick up the " + item_name
	_prompt.visible = _looking
