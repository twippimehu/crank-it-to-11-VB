class_name Lava
extends Node3D

@export var rise_speed: float = 0.35
var active := false

func start():
	active = true

func _process(delta: float) -> void:
	if not active:
		return
	
	var growth = rise_speed * delta

	#grow the visible lava upwards
	$MeshInstance3D.scale.y += growth
	$MeshInstance3D.position.y += growth / 2.0

	#grow the detection area upwards
	$Area3D.scale.y += growth
	$Area3D.position.y += growth / 2.0
	
func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		print("Player died: ", name)
		get_tree().reload_current_scene.call_deferred()
	
