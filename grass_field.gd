@tool
extends Node3D
## Fills a rectangle with grass as MultiMesh nodes.
## Editor only: the game just draws what is saved in the scene.
## Add this script to a Node3D, set the values, then tick "Generate".

@export_group("Grass")
## Drop your grass .tscn files here. One MultiMesh is made for each.
@export var grass_scenes: Array[PackedScene] = []
## Plants per square meter. Start low: 0.2 to 0.5.
@export var density: float = 0.3
@export var scale_min: float = 0.8
@export var scale_max: float = 1.4
## Spin each plant around the vertical axis only.
@export var random_yaw: bool = true
@export var rng_seed: int = 1

@export_group("Area")
## Size of the rectangle, in meters. The node position is the center.
@export var area_size: Vector2 = Vector2(300, 300)
## Plants are skipped on ground steeper than this.
@export var max_slope_degrees: float = 25.0
@export var surface_collision_mask: int = 1

@export_group("Render")
@export var view_distance: float = 60.0
@export var cast_shadows: bool = false

@export_group("Build")
## Tick this to build. It unticks itself.
@export var generate: bool = false:
	set(value):
		generate = false
		if value and Engine.is_editor_hint():
			_build()


func _build() -> void:
	if grass_scenes.is_empty():
		push_warning("GrassField: add grass scenes first.")
		return

	await get_tree().physics_frame

	# Take the mesh and the color material from each grass scene.
	var meshes: Array[Mesh] = []
	var materials: Array = []
	for scene in grass_scenes:
		if scene == null:
			continue
		var inst := scene.instantiate()
		var mi := _find_mesh(inst)
		if mi != null and mi.mesh != null:
			meshes.append(mi.mesh)
			materials.append(mi.get_active_material(0))
		inst.free()

	if meshes.is_empty():
		push_warning("GrassField: no MeshInstance3D with a mesh found in the grass scenes.")
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	var buckets: Array = []
	for i in meshes.size():
		var list: Array[Transform3D] = []
		buckets.append(list)

	var space := get_world_3d().direct_space_state
	var min_normal_y := cos(deg_to_rad(max_slope_degrees))
	var center := global_position
	var half := area_size * 0.5
	var total_plants := int(area_size.x * area_size.y * density)

	for i in total_plants:
		var x := center.x + rng.randf_range(-half.x, half.x)
		var z := center.z + rng.randf_range(-half.y, half.y)

		var params := PhysicsRayQueryParameters3D.new()
		params.from = Vector3(x, center.y + 200.0, z)
		params.to = Vector3(x, center.y - 200.0, z)
		params.collision_mask = surface_collision_mask

		var hit := space.intersect_ray(params)
		if hit.is_empty():
			continue
		if hit.normal.y < min_normal_y:
			continue

		var s := rng.randf_range(scale_min, scale_max)
		var yaw := rng.randf() * TAU if random_yaw else 0.0
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
		var t := Transform3D(basis, hit.position)

		var model := rng.randi_range(0, meshes.size() - 1)
		buckets[model].append(t)

	# Remove the old batches, then make new ones.
	for child in get_children():
		if child is MultiMeshInstance3D:
			remove_child(child)
			child.free()

	var scene_owner := get_tree().edited_scene_root
	var placed := 0
	for i in meshes.size():
		var transforms: Array = buckets[i]
		if transforms.is_empty():
			continue

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[i]
		mm.instance_count = transforms.size()
		for j in transforms.size():
			mm.set_instance_transform(j, transforms[j])

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Grass_%d" % (i + 1)
		mmi.multimesh = mm
		if materials[i] != null:
			mmi.material_override = materials[i]
		if not cast_shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if view_distance > 0.0:
			mmi.visibility_range_end = view_distance

		add_child(mmi, true)
		if scene_owner != null:
			mmi.owner = scene_owner
		placed += transforms.size()

	print("GrassField: placed %d plants in %d batches." % [placed, meshes.size()])


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null
