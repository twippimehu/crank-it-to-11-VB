
extends Node3D

@onready var body = $"utility-helicopter_a7a6c22"
@onready var main_blade = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/main_rotor"
@onready var tail = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/tail"
@onready var tail_rotor = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/tail_rotor"

@onready var rotor_fix = $RotorFix

var repair_timer = 0.0
var rotor_repaired = false
var repair_speed = 1.0
var _hammers: Array[Node] = []
var _hammer_clock := 0.0
var _hammer_tries := 0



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
	_collect_hammers.call_deferred()


func _process(delta):
	if rotor_repaired:
		return

	_hammer_clock += delta
	if _hammer_clock >= 1.0 and _hammer_tries < 6:
		_hammer_clock = 0.0
		_hammer_tries += 1
		_collect_hammers()

	if not _holding_hammer():
		return

	if Input.is_action_pressed("Tool") and looking_at_rotor():
		repair_timer += delta * repair_speed
		print("Repair progress: ", snapped(repair_timer, 0.1))

		if repair_timer >= 4.0:
			repair_rotor()
	else:
		repair_timer = 0.0

func _collect_hammers() -> void:
	_hammers.clear()
	var scene := get_tree().current_scene
	if scene == null:
		return
	for node in scene.find_children("*", "", true, false):
		if not ("is_held" in node):
			continue
		if _is_hammer(node):
			_hammers.append(node)


func _is_hammer(node: Node) -> bool:
	if node.is_in_group("hammer"):
		return true
	var text := str(node.name).to_lower()
	if "item_name" in node:
		text += " " + str(node.get("item_name")).to_lower()
	return text.contains("hammer")


func _holding_hammer() -> bool:
	for node in _hammers:
		if not is_instance_valid(node):
			continue
		if "is_held" in node and bool(node.get("is_held")):
			return true
	for node in get_tree().get_nodes_in_group("hammer"):
		if "is_held" in node and bool(node.get("is_held")):
			return true
	return false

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
