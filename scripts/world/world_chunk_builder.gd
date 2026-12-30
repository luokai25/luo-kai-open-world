extends RefCounted
## Builds one deterministic, mobile-budgeted vegetation chunk.
const WORLD_SIZE := 160.0
var material_cache: Dictionary = {}


func _stream_material(key: String, color: Color, roughness := 0.94) -> StandardMaterial3D:
	if material_cache.has(key):
		return material_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material_cache[key] = material
	return material


func _grass_material() -> StandardMaterial3D:
	if material_cache.has("grass"):
		return material_cache["grass"]
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for blade in range(5):
		var center_x := 6 + blade * 12
		for y in range(18, 64):
			var spread := int(float(y - 18) * 0.055)
			for dx in range(-spread, spread + 1):
				var px := clampi(center_x + dx, 0, 63)
				var shade := 0.78 + float(blade % 3) * 0.09
				image.set_pixel(px, y, Color(0.30 * shade, 0.50 * shade, 0.16 * shade, 1.0))
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.82, 0.92, 0.70)
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.38
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	material_cache["grass"] = material
	return material


func _add_stream_multimesh(
	parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], material: Material, shadows: bool
) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])
	multimesh.custom_aabb = AABB(Vector3(0, -8, 0), Vector3(48, 56, 48))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(instance)


func build(world: Node3D, coord: Vector2i, chunk_size: float, quality_level: int) -> Node3D:
	var chunk := Node3D.new()
	chunk.name = "WorldChunk_%d_%d" % [coord.x, coord.y]
	var origin := Vector3(float(coord.x) * chunk_size, 0.0, float(coord.y) * chunk_size)
	chunk.position = origin
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = abs((coord.x * 73856093) ^ (coord.y * 19349663) ^ 20261230)
	var trunk_transforms: Array[Transform3D] = []
	var canopy_transforms: Array[Transform3D] = []
	var grass_transforms: Array[Transform3D] = []
	var rock_transforms: Array[Transform3D] = []
	var collision_positions: Array[Vector3] = []
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.11
	trunk_mesh.bottom_radius = 0.19
	trunk_mesh.height = 2.5
	trunk_mesh.radial_segments = 6
	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 0.0
	canopy_mesh.bottom_radius = 1.0
	canopy_mesh.height = 2.2
	canopy_mesh.radial_segments = 6
	var grass_mesh := PlaneMesh.new()
	grass_mesh.size = Vector2(0.34, 0.52)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 4
	var tree_attempts := 8 + quality_level * 4
	for i in range(tree_attempts):
		var lx := local_rng.randf_range(2.0, chunk_size - 2.0)
		var lz := local_rng.randf_range(2.0, chunk_size - 2.0)
		var wx := origin.x + lx
		var wz := origin.z + lz
		if absf(wx) > WORLD_SIZE * 0.5 or absf(wz) > WORLD_SIZE * 0.5:
			continue
		if (
			absf(wx - float(world.call("river_center_x", wz))) < 12.0
			or Vector2(wx + 12.0, wz + 4.0).length() < 14.0
		):
			continue
		var scale := local_rng.randf_range(0.78, 1.35)
		var ground := float(world.call("height_at", wx, wz))
		var tree_base := Vector3(lx, ground, lz)
		trunk_transforms.append(
			Transform3D(
				Basis.from_scale(Vector3(scale, scale, scale)),
				tree_base + Vector3(0, 1.25 * scale, 0)
			)
		)
		for tier in range(3):
			var tier_scale := scale * (1.18 - float(tier) * 0.25)
			var tier_y := (2.05 + float(tier) * 0.72) * scale
			canopy_transforms.append(
				Transform3D(
					Basis.from_scale(Vector3(tier_scale, tier_scale, tier_scale)),
					tree_base + Vector3(0, tier_y, 0)
				)
			)
		if collision_positions.size() < 3:
			collision_positions.append(Vector3(lx, ground, lz))
	for i in range(28 + quality_level * 18):
		var lx := local_rng.randf_range(0.0, chunk_size)
		var lz := local_rng.randf_range(0.0, chunk_size)
		var wx := origin.x + lx
		var wz := origin.z + lz
		if absf(wx) > WORLD_SIZE * 0.5 or absf(wz) > WORLD_SIZE * 0.5:
			continue
		if (
			absf(wx - float(world.call("river_center_x", wz))) < 9.5
			or Vector2(wx + 12.0, wz + 4.0).length() < 11.0
		):
			continue
		var scale := local_rng.randf_range(0.58, 1.18)
		var angle := local_rng.randf_range(0.0, TAU)
		var pos := Vector3(lx, float(world.call("height_at", wx, wz)) + 0.22, lz)
		var grass_basis := Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, angle)
		grass_basis = grass_basis.scaled(Vector3(scale, scale, scale))
		var crossed_basis := Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, angle + PI * 0.5)
		crossed_basis = crossed_basis.scaled(Vector3(scale, scale, scale))
		grass_transforms.append(Transform3D(grass_basis, pos))
		grass_transforms.append(Transform3D(crossed_basis, pos))
	for i in range(2 + quality_level * 2):
		var lx := local_rng.randf_range(0.0, chunk_size)
		var lz := local_rng.randf_range(0.0, chunk_size)
		var wx := origin.x + lx
		var wz := origin.z + lz
		if (
			absf(wx) > WORLD_SIZE * 0.5
			or absf(wz) > WORLD_SIZE * 0.5
			or absf(wx - float(world.call("river_center_x", wz))) < 10.0
		):
			continue
		var scale := local_rng.randf_range(0.45, 1.10)
		var pos := Vector3(lx, float(world.call("height_at", wx, wz)) + scale * 0.32, lz)
		var basis := Basis(Vector3.UP, local_rng.randf_range(0.0, TAU)).scaled(
			Vector3(scale * 1.2, scale * 0.72, scale * 1.35)
		)
		rock_transforms.append(Transform3D(basis, pos))
	_add_stream_multimesh(
		chunk,
		trunk_mesh,
		trunk_transforms,
		_stream_material("trunk", Color(0.20, 0.12, 0.065)),
		true
	)
	_add_stream_multimesh(
		chunk,
		canopy_mesh,
		canopy_transforms,
		_stream_material("canopy", Color(0.12, 0.25, 0.15)),
		false
	)
	_add_stream_multimesh(chunk, grass_mesh, grass_transforms, _grass_material(), false)
	_add_stream_multimesh(
		chunk, rock_mesh, rock_transforms, _stream_material("rock", Color(0.30, 0.31, 0.29)), false
	)
	for tree_pos in collision_positions:
		var body := StaticBody3D.new()
		body.position = tree_pos
		var collision := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.27
		shape.height = 2.5
		collision.shape = shape
		collision.position.y = 1.25
		body.add_child(collision)
		chunk.add_child(body)
	return chunk
