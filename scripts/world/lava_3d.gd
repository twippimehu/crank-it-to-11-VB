extends Node3D
# Called when the node enters the scene tree for the first time.

@export var rise_speed: float = 0.5
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	
	$MeshInstance3D.position.y += rise_speed * delta
	$Area3D.position.y += rise_speed * delta
