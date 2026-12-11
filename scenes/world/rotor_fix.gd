extends Node3D

var timer = 0.0
var repaired = false

@onready var RotorFix = $RotorFix.transform


func _process(delta):
	if repaired:
		return

	var hammer = get_tree().get_first_node_in_group("currently_held_item")

	if hammer and hammer.is_in_group("hammer") and Input.is_action_pressed("interact"):
		timer += delta

		if timer >= 4.0:
			position = RotorFix.position
			rotation = RotorFix.rotation
			repaired = true
	else:
		timer = 0.0
