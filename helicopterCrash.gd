extends Node3D

@onready var body = $"utility-helicopter_a7a6c22"
@onready var main_blade = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/main_rotor"
@onready var tail = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/tail"
@onready var tail_rotor = $"utility-helicopter_a7a6c22/utility-helicopter_a7a6c2/tail_rotor"

func _ready():
	# Rotate body
	body.rotation_degrees.x = 30

	# Rotate main blade
	main_blade.rotation_degrees.z = 30

	# Rotate tail
	tail.rotation_degrees.x = -15
	tail_rotor.rotation_degrees.x = -15


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
