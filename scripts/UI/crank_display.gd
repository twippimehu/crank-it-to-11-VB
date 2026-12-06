class_name CrankDisplay
extends Control

@onready var number_label: Label = $Number

func set_level(level: int, animate := true) -> void:
	number_label.text = str(level)
	if not animate:
		return

	# pop
	pivot_offset = size / 2.0
	scale = Vector2(1.6, 1.6)
	rotation = deg_to_rad(-12.0)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.6)
	tween.tween_property(self, "rotation", 0.0, 0.6)
