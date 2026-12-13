
extends Node3D

@onready var body = $"utility-helicopter_a7a6c22"
@onready var main_blade = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/main_rotor"
@onready var tail = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/tail"
@onready var tail_rotor = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/tail_rotor"

@onready var rotor_fix = $RotorFix

var repair_timer = 0.0
var rotor_repaired = false
var repair_speed = 1.0


func _ready():
	print("HELICOPTER READY")

	body.rotation_degrees.z = 30
	body.rotation_degrees.x = 5
	body.position.y -= 1.5

	main_blade.rotation_degrees.z = 40
	main_blade.position.y -= 2
	main_blade.position.x -= 1.5

	tail.rotation_degrees.x = -20
	tail_rotor.visible = false


func _process(delta):
	if rotor_repaired:
		return

	var hammer = get_tree().get_first_node_in_group("hammer")

	if hammer == null:
		return

	if not hammer.is_held:
		return

	if Input.is_action_pressed("Tool") and looking_at_rotor():
		repair_timer += delta * repair_speed
		print("Repair progress: ", snapped(repair_timer, 0.1))

		if repair_timer >= 4.0:
			repair_rotor()
	else:
		repair_timer = 0.0


func looking_at_rotor() -> bool:
	var camera = get_tree().get_first_node_in_group("player_camera")

	if camera == null:
		return false

	var query = PhysicsRayQueryParameters3D.create(
		camera.global_position,
		camera.global_position - camera.global_transform.basis.z * 5.0
	)

	var result = get_world_3d().direct_space_state.intersect_ray(query)

	if result.is_empty():
		return false

	return result.collider.is_in_group("repairable_rotor")


func repair_rotor():
	print("ROTOR REPAIRED!")

	main_blade.global_transform = rotor_fix.global_transform

	body.rotation_degrees.z = 0
	body.rotation_degrees.x = 0
	body.position.y += 1.2
	main_blade.rotation_degrees.z = 0
	main_blade.position.x = 0
	main_blade.position.z = -0.3
	tail.rotation_degrees.x = 0

	rotor_repaired = true
