extends Area3D
# Tells Main the player reached the end of the section.

signal reached

func _ready() -> void:
	add_to_group("section_goal")
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		reached.emit()
