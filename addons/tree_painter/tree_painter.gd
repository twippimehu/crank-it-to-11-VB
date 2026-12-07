@tool
extends EditorPlugin

const PAINTED_GROUP: StringName = &"simple_tree_painter_objects"

var dock: VBoxContainer
var scene_path: LineEdit
var radius_slider: HSlider
var density_slider: HSlider
var scale_min: SpinBox
var scale_max: SpinBox
var status_label: Label
var paint_button: Button
var erase_button: Button

var paint_enabled: bool = false
var erase_enabled: bool = false
var is_dragging: bool = false
var object_scene: PackedScene
var last_paint_position: Vector3 = Vector3.INF


func _enter_tree() -> void:
	randomize()
	# Ensure the plugin receives 3D viewport input so painting does not
	# fall through to the editor's normal marquee-selection tool.
	set_input_event_forwarding_always_enabled()
	_build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)


func _exit_tree() -> void:
	paint_enabled = false
	erase_enabled = false
	is_dragging = false
	if is_instance_valid(dock):
		remove_control_from_docks(dock)
		dock.queue_free()


func _handles(_object: Object) -> bool:
	return true


func _build_dock() -> void:
	dock = VBoxContainer.new()
	dock.name = "Tree Painter"
	dock.custom_minimum_size = Vector2(260.0, 0.0)

	var heading: Label = Label.new()
	heading.text = "Tree / Object Painter"
	heading.add_theme_font_size_override("font_size", 16)
	dock.add_child(heading)

	var path_label: Label = _make_label("PackedScene path (.glb or .tscn)")
	dock.add_child(path_label)

	scene_path = LineEdit.new()
	scene_path.placeholder_text = "res://assets/Spruce.glb"
	scene_path.text = "res://assets/Spruce.glb"
	dock.add_child(scene_path)

	var load_button: Button = Button.new()
	load_button.text = "Load object"
	load_button.pressed.connect(_load_object)
	dock.add_child(load_button)

	dock.add_child(_make_label("Brush radius (metres)"))
	radius_slider = HSlider.new()
	radius_slider.min_value = 1.0
	radius_slider.max_value = 30.0
	radius_slider.step = 0.5
	radius_slider.value = 6.0
	radius_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock.add_child(radius_slider)

	dock.add_child(_make_label("Objects per brush dab"))
	density_slider = HSlider.new()
	density_slider.min_value = 1.0
	density_slider.max_value = 20.0
	density_slider.step = 1.0
	density_slider.value = 5.0
	density_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock.add_child(density_slider)

	dock.add_child(_make_label("Random scale (minimum / maximum)"))
	var scale_row: HBoxContainer = HBoxContainer.new()
	scale_min = SpinBox.new()
	scale_min.min_value = 0.2
	scale_min.max_value = 3.0
	scale_min.step = 0.05
	scale_min.value = 0.8
	scale_min.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_max = SpinBox.new()
	scale_max.min_value = 0.2
	scale_max.max_value = 3.0
	scale_max.step = 0.05
	scale_max.value = 1.2
	scale_max.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(scale_min)
	scale_row.add_child(scale_max)
	dock.add_child(scale_row)

	paint_button = Button.new()
	paint_button.text = "Paint (left-click and drag in 3D)"
	paint_button.toggle_mode = true
	paint_button.toggled.connect(_on_paint_toggled)
	dock.add_child(paint_button)

	erase_button = Button.new()
	erase_button.text = "Erase (left-click near painted objects)"
	erase_button.toggle_mode = true
	erase_button.toggled.connect(_on_erase_toggled)
	dock.add_child(erase_button)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.text = "1. Enter and load a .glb or .tscn.\n2. Select your map node in the Scene tree.\n3. Enable Paint and drag in the 3D viewport.\nThe map needs a StaticBody3D/collision surface. Save the scene after painting."
	dock.add_child(status_label)


func _make_label(label_text: String) -> Label:
	var result: Label = Label.new()
	result.text = label_text
	return result


func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message


func _load_object() -> void:
	if not is_instance_valid(scene_path):
		push_warning("Tree Painter: the object path field is not ready.")
		return

	var path: String = scene_path.text.strip_edges()
	if path.is_empty():
		_set_status("Enter a model path, for example res://assets/Spruce.glb.")
		return

	if not ResourceLoader.exists(path):
		_set_status("File not found: " + path + ". Check the path in the FileSystem dock.")
		return

	var loaded_resource: Resource = ResourceLoader.load(path)
	if loaded_resource is PackedScene:
		object_scene = loaded_resource as PackedScene
		_set_status("Loaded: " + path.get_file() + "\nSelect your map node, enable Paint, then drag in the 3D viewport.")
	else:
		object_scene = null
		_set_status("Could not load this file as a PackedScene. Use an imported .glb or a .tscn file.")


func _on_paint_toggled(enabled: bool) -> void:
	paint_enabled = enabled
	if enabled:
		erase_enabled = false
		if is_instance_valid(erase_button):
			erase_button.button_pressed = false
		last_paint_position = Vector3.INF
		if object_scene == null:
			_set_status("Enter an object path and click Load object before painting.")
		else:
			_set_status("Paint mode ON. Select the map node, then left-click and drag in the 3D viewport.")
	else:
		_set_status("Paint mode OFF.")


func _on_erase_toggled(enabled: bool) -> void:
	erase_enabled = enabled
	if enabled:
		paint_enabled = false
		if is_instance_valid(paint_button):
			paint_button.button_pressed = false
		last_paint_position = Vector3.INF
		_set_status("Erase mode ON. Left-click near an object created by this painter.")
	else:
		_set_status("Erase mode OFF.")


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if not paint_enabled and not erase_enabled:
		return EditorPlugin.AFTER_GUI_INPUT_PASS

	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			if mouse_button.pressed:
				is_dragging = true
				_process_brush(camera, mouse_button.position)
			else:
				is_dragging = false
				last_paint_position = Vector3.INF
			return EditorPlugin.AFTER_GUI_INPUT_STOP

	if event is InputEventMouseMotion and is_dragging:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		_process_brush(camera, mouse_motion.position)
		return EditorPlugin.AFTER_GUI_INPUT_STOP

	return EditorPlugin.AFTER_GUI_INPUT_PASS


func _get_target_parent() -> Node3D:
	var edited_root: Node = get_editor_interface().get_edited_scene_root()
	if edited_root == null:
		return null

	var target: Node = edited_root
	var selected_nodes: Array[Node] = get_editor_interface().get_selection().get_selected_nodes()
	if not selected_nodes.is_empty():
		target = selected_nodes[0]

	if target is Node3D:
		return target as Node3D
	return null


func _process_brush(camera: Camera3D, mouse_position: Vector2) -> void:
	var edited_root: Node = get_editor_interface().get_edited_scene_root()
	if edited_root == null:
		_set_status("Open a 3D scene before painting.")
		return

	var target_parent: Node3D = _get_target_parent()
	if target_parent == null:
		_set_status("Select a Node3D map node in the Scene tree before painting.")
		return

	if paint_enabled and object_scene == null:
		_set_status("Load a .glb or .tscn object before painting.")
		return

	var world: World3D = camera.get_world_3d()
	if world == null:
		_set_status("The 3D viewport world is not available.")
		return

	var ray_origin: Vector3 = camera.project_ray_origin(mouse_position)
	var ray_normal: Vector3 = camera.project_ray_normal(mouse_position)
	var ray_end: Vector3 = ray_origin + ray_normal * 5000.0
	var ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	ray_query.collide_with_areas = false
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	var hit_result: Dictionary = space_state.intersect_ray(ray_query)
	if hit_result.is_empty():
		_set_status("No collision hit. Make sure the ground has a StaticBody3D collision shape.")
		return

	var hit_value: Variant = hit_result.get("position", Vector3.ZERO)
	if not (hit_value is Vector3):
		return
	var hit_position: Vector3 = hit_value as Vector3

	if erase_enabled:
		_erase_near(target_parent, hit_position)
		return

	var dab_spacing: float = maxf(0.5, radius_slider.value * 0.18)
	if last_paint_position != Vector3.INF and last_paint_position.distance_to(hit_position) < dab_spacing:
		return
	last_paint_position = hit_position

	var object_count: int = int(density_slider.value)
	for _index: int in range(object_count):
		var angle: float = randf_range(0.0, TAU)
		var distance: float = sqrt(randf()) * radius_slider.value
		var offset: Vector3 = Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		var candidate: Vector3 = hit_position + offset

		var ground_start: Vector3 = candidate + Vector3.UP * 1000.0
		var ground_end: Vector3 = candidate - Vector3.UP * 1000.0
		var ground_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ground_start, ground_end)
		ground_query.collide_with_areas = false
		var ground_result: Dictionary = space_state.intersect_ray(ground_query)
		if ground_result.is_empty():
			continue

		var ground_value: Variant = ground_result.get("position", Vector3.ZERO)
		if not (ground_value is Vector3):
			continue
		var ground_position: Vector3 = ground_value as Vector3

		var instance_node: Node = object_scene.instantiate()
		if not (instance_node is Node3D):
			instance_node.free()
			continue

		var instance_3d: Node3D = instance_node as Node3D
		target_parent.add_child(instance_3d)
		instance_3d.owner = edited_root
		instance_3d.add_to_group(PAINTED_GROUP, true)
		instance_3d.global_position = ground_position
		instance_3d.global_rotation = Vector3(0.0, randf_range(0.0, TAU), 0.0)

		var min_scale_value: float = minf(scale_min.value, scale_max.value)
		var max_scale_value: float = maxf(scale_min.value, scale_max.value)
		var chosen_scale: float = randf_range(min_scale_value, max_scale_value)
		instance_3d.scale = Vector3.ONE * chosen_scale


func _erase_near(target_parent: Node3D, world_position: Vector3) -> void:
	var closest_node: Node3D = null
	var closest_distance: float = maxf(0.75, radius_slider.value * 0.25)

	for child: Node in target_parent.get_children():
		if child is Node3D and child.is_in_group(PAINTED_GROUP):
			var child_3d: Node3D = child as Node3D
			var distance_to_brush: float = child_3d.global_position.distance_to(world_position)
			if distance_to_brush < closest_distance:
				closest_distance = distance_to_brush
				closest_node = child_3d

	if closest_node != null:
		closest_node.queue_free()
