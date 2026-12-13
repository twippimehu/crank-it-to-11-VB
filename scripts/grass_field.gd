extends Node3D
## Makes grass as MultiMesh nodes when the game starts.
## Put this node near the player start, add your grass scenes, then press F5.

@export_group("Grass")
## Drop your grass .tscn files here. One MultiMesh is made for each.
@export var grass_scenes: Array[PackedScene] = []
## Plants per square meter. Start at 0.2.
@export var density: float = 0.2
@export var scale_min: float = 0.8
@export var scale_max: float = 1.4
@export var rng_seed: int = 1

@export_group("Area")
## Size of the rectangle in meters. The node position is the center.
@export var area_size: Vector2 = Vector2(300, 300)
## Height of the grass. Your flat ground top is at y = 0.
@export var ground_height: float = 0.0
## Slower at load. Turn on only if the grass must follow hills.
@export var snap_to_ground: bool = false

@export_group("Render")
@export var view_distance: float = 60.0
@export var cast_shadows: bool = false


func _ready() -> void:
	if snap_to_ground:
		await get_tree().physics_frame
	_build()


func _build() -> void:
	var start := Time.get_ticks_msec()

	if grass_scenes.is_empty():
		push_warning("GrassField: no grass scenes set.")
		return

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
			materials.append(mi.material_override)
		else:
			push_warning("GrassField: no mesh in %s." % scene.resource_path)
		inst.free()

	if meshes.is_empty():
		push_warning("GrassField: found no meshes in the grass scenes.")
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	var buckets: Array = []
	for i in meshes.size():
		var list: Array[Transform3D] = []
		buckets.append(list)

	var space: PhysicsDirectSpaceState3D = null
	if snap_to_ground:
		space = get_world_3d().direct_space_state

	var center := global_position
	var half := area_size * 0.5
	var total := int(area_size.x * area_size.y * density)
	var placed := 0

	for i in total:
		var pos := Vector3(
			center.x + rng.randf_range(-half.x, half.x),
			ground_height,
			center.z + rng.randf_range(-half.y, half.y)
		)

		if space != null:
			var params := PhysicsRayQueryParameters3D.new()
			params.from = Vector3(pos.x, center.y + 200.0, pos.z)
			params.to = Vector3(pos.x, center.y - 200.0, pos.z)
			var hit := space.intersect_ray(params)
			if hit.is_empty():
				continue
			pos.y = hit.position.y

		var s := rng.randf_range(scale_min, scale_max)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		var model := rng.randi_range(0, meshes.size() - 1)
		buckets[model].append(Transform3D(basis, pos))
		placed += 1

	if placed == 0:
		push_warning("GrassField: nothing placed. Check Area Size, Density and Snap To Ground.")
		return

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
		add_child(mmi)

	print(
		"GrassField: placed %d plants in %d batches, %d ms."
		% [placed, meshes.size(), Time.get_ticks_msec() - start]
	)


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null
