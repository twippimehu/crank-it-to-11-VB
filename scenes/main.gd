extends Node3D

@export var player: Player
@export var world_environment: WorldEnvironment
@export var crank_display: CrankDisplay

@export_group("Fog")
@export var fog_density := 0.008    # haze over the forest


func _ready() -> void:
	var env := world_environment.environment
	env.fog_enabled = true
	env.fog_density = fog_density

	crank_display.set_level(1, false)
