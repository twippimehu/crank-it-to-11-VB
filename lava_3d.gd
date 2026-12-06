extends Node3D
# Called when the node enters the scene tree for the first time.

@export var rise_speed: float = 0.5
# Called when the node enters the scene tree for the first time.

	

# Called every frame. 'delta' is the elapsed time since the previous frame.


func _process(delta: float) -> void:
	var growth = rise_speed * delta

	# Grow the visible lava upwards
	$MeshInstance3D.scale.y += growth
	$MeshInstance3D.position.y += growth / 2.0

	# Grow the detection area upwards
	$Area3D.scale.y += growth
	$Area3D.position.y += growth / 2.0
	
func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		print("Player died: ", name)
	
