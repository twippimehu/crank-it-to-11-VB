extends RigidBody3D

@export var pickup_range: float = 8.0

var player_camera: Camera3D
var hand_position: Marker3D
var is_held = false

func _ready():
	player_camera = get_tree().get_first_node_in_group("player_camera")
	hand_position = get_tree().get_first_node_in_group("hand_position")

func _process(_delta):
	if is_held and hand_position:
		global_transform = hand_position.global_transform
		rotate_object_local(Vector3(0, 1, 0), deg_to_rad(-45))
		translate_object_local(Vector3(0, 0, -1))

func _input(event):
	if event.is_action_pressed("interact"):
		print("E PRESSED!")

		if is_held:
			drop_item()
			print("ITEM DROPPED")
			return

		if player_camera and hand_position:
			var distance = player_camera.global_position.distance_to(global_position)
			print("Distance: ", distance)

			if distance <= pickup_range:
				var direction = -player_camera.global_transform.basis.z
				var space = get_world_3d().direct_space_state

				var query = PhysicsRayQueryParameters3D.create(
					player_camera.global_position,
					player_camera.global_position + direction * pickup_range
				)

				var result = space.intersect_ray(query)

				if result:
					print("Ray hit: ", result.collider)

					if result.collider == self:
						pickup_item()
						print("GAS CAN PICKED UP!")
				else:
					print("RAY HIT NOTHING")
			else:
				print("TOO FAR")

func pickup_item():
	is_held = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

func drop_item():
	is_held = false
	freeze = false
