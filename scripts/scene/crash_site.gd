extends Node3D

@export var fire_on := true
@export var scorch_radius := 13.0
@export var scorch_stretch := 1.7
@export var debris_count := 14
@export var seed_value := 7

var _fire_light: OmniLight3D
var _fire_energy := 1.1
var _t := 0.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_add_scorch()
	_add_skid_marks()
	_add_torn_ground(rng)
	_add_debris(rng)
	_add_broken_blade(rng)
	if fire_on:
		_add_fire()


func _process(delta: float) -> void:
	if _fire_light == null:
		return
	_t += delta
	var flicker := 0.82 + 0.12 * sin(_t * 17.0) + 0.06 * sin(_t * 31.0)
	_fire_light.light_energy = _fire_energy * flicker


func _soft_circle() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


func _scorch_texture() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var size := 256
	var img := Image.create(size, size, true, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(size) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var angle := atan2(v, u)
			var edge := 0.78 + 0.14 * sin(angle * 5.0 + 1.3) + 0.08 * sin(angle * 9.0 + 0.4)
			var a := clampf((edge - r) / 0.32, 0.0, 1.0)
			a = a * a * (2.0 - a)
			var shade := 0.03 + 0.04 * rng.randf()
			img.set_pixel(x, y, Color(shade, shade * 0.96, shade * 0.9, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _metal(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mat.metallic = 0.35
	return mat


func _add_piece(size: Vector3, look: Transform3D, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _metal(color)
	node.transform = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(node)


func _add_scorch() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(scorch_radius * 2.0, scorch_radius * 2.0 * scorch_stretch)
	mesh.subdivide_width = 2
	mesh.subdivide_depth = 2
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _scorch_texture()
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(0, 0.06, 0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _add_skid_marks() -> void:
	var length := scorch_radius * 1.5
	for side in [-1.0, 1.0]:
		var look := Transform3D(Basis(Vector3.UP, deg_to_rad(18.0)), Vector3(side * 1.6, 0.05, 1.0))
		_add_piece(Vector3(0.9, 0.06, length), look, Color(0.07, 0.055, 0.04))
		var look2 := Transform3D(Basis(Vector3.UP, deg_to_rad(18.0)), Vector3(side * 7.0, 0.05, -6.0))
		_add_piece(Vector3(0.6, 0.06, length * 0.5), look2, Color(0.08, 0.06, 0.045))


func _add_torn_ground(rng: RandomNumberGenerator) -> void:
	for i in 14:
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(3.0, scorch_radius * 0.95)
		var pos := Vector3(cos(angle) * dist, rng.randf_range(0.05, 0.12), sin(angle) * dist * scorch_stretch * 0.7)
		var size := Vector3(rng.randf_range(1.2, 3.6), rng.randf_range(0.06, 0.16), rng.randf_range(1.0, 3.0))
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var shade := rng.randf_range(0.1, 0.18)
		_add_piece(size, Transform3D(basis, pos), Color(shade, shade * 0.82, shade * 0.62))


func _add_debris(rng: RandomNumberGenerator) -> void:
	for i in debris_count:
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(3.0, scorch_radius)
		var size := Vector3(rng.randf_range(0.25, 1.1), rng.randf_range(0.04, 0.14), rng.randf_range(0.25, 1.4))
		var pos := Vector3(cos(angle) * dist, size.y * 0.5 + 0.02, sin(angle) * dist * 0.9)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		basis = basis.rotated(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		var shade := rng.randf_range(0.14, 0.3)
		_add_piece(size, Transform3D(basis, pos), Color(shade, shade, shade * 1.05))


func _add_broken_blade(rng: RandomNumberGenerator) -> void:
	var pos := Vector3(rng.randf_range(-4.0, 4.0), 0.2, rng.randf_range(4.0, 8.0))
	var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
	basis = basis.rotated(Vector3.RIGHT, deg_to_rad(-14.0))
	_add_piece(Vector3(0.34, 0.05, 5.2), Transform3D(basis, pos), Color(0.22, 0.22, 0.24))
	var tip := pos + basis.z * 2.5
	_add_piece(Vector3(0.34, 0.05, 0.5), Transform3D(basis, tip), Color(0.5, 0.16, 0.12))


func _add_fire() -> void:
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.62, 0.28)
	_fire_light.light_energy = _fire_energy
	_fire_light.omni_range = 6.0
	_fire_light.position = Vector3(0.4, 0.9, 0.3)
	_fire_light.shadow_enabled = false
	add_child(_fire_light)
	add_child(_make_smoke())
	add_child(_make_flames())


func _build_particles(amount: int, lifetime: float, tex: ImageTexture) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	quad.material = mat
	p.draw_pass_1 = quad
	return p


func _make_smoke() -> GPUParticles3D:
	var tex := _soft_circle()
	var p := _build_particles(14, 5.0, tex)
	p.name = "Smoke"
	p.position = Vector3(0.4, 1.6, 0.3)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0.1, 0.3, 0.0)
	pm.scale_min = 1.4
	pm.scale_max = 2.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 2.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	grad.colors = PackedColorArray([
		Color(0.2, 0.2, 0.2, 0.0),
		Color(0.16, 0.15, 0.15, 0.45),
		Color(0.13, 0.13, 0.13, 0.22),
		Color(0.12, 0.12, 0.12, 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	p.process_material = pm
	return p


func _make_flames() -> GPUParticles3D:
	var tex := _soft_circle()
	var p := _build_particles(18, 0.9, tex)
	p.name = "Flames"
	p.position = Vector3(0.4, 0.35, 0.3)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0, 1.2, 0)
	pm.scale_min = 0.5
	pm.scale_max = 0.9
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.15))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.62, 0.24, 0.45),
		Color(0.9, 0.34, 0.1, 0.3),
		Color(0.45, 0.09, 0.04, 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	p.process_material = pm
	var quad := p.draw_pass_1 as QuadMesh
	var mat := quad.material as StandardMaterial3D
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return p
