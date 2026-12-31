extends Node3D
## Authored Spirit Valley landscape with terrain layers, village, paths, river and foliage.
const SIZE := 160.0
const RES := 128
const TERRAIN_COLLISION_BUILDER = preload("res://scripts/world/terrain_collision_builder.gd")
var terrain_noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var ground_body: StaticBody3D
var terrain3d: Node3D
var voxel_terrain: Node3D
var voxel_viewer: Node3D
var has_native_terrain := false
var has_voxel_terrain := false
var has_pbr_terrain_materials := false
var pbr_material_cache: Dictionary = {}
var chunk_streamer: Node
var player_camera: Camera3D
var player_node: Node3D
var chunk_builder = preload("res://scripts/world/world_chunk_builder.gd").new()
var quality_level := 1
var terrain_ready := false
var initial_build_complete := false


func _ready() -> void:
	rng.seed = 20261230
	terrain_noise.seed = 20261230
	terrain_noise.frequency = 0.018
	terrain_noise.fractal_octaves = 5
	terrain_noise.fractal_gain = 0.48
	terrain_noise.fractal_lacunarity = 2.05
	detail_noise.seed = 20261231
	detail_noise.frequency = 0.095
	detail_noise.fractal_octaves = 3
	chunk_streamer = Node.new()
	chunk_streamer.name = "WorldChunkStreamer"
	chunk_streamer.set_script(preload("res://scripts/world/world_chunk_streamer.gd"))
	chunk_streamer.call("configure", self)
	add_child(chunk_streamer)
	await _build_terrain()
	terrain_ready = true
	print("WORLD_BOOT_STAGE terrain_ready=true")
	await get_tree().process_frame
	_build_river()
	await get_tree().process_frame
	await _build_paths()
	await get_tree().process_frame
	await _build_village()
	await get_tree().process_frame
	_build_landmarks()
	_build_breakables()
	initial_build_complete = true
	if is_instance_valid(player_node):
		_apply_player_streaming()


func river_center_x(z: float) -> float:
	return 13.0 + sin(z * 0.032) * 5.2 + sin(z * 0.081 + 1.4) * 1.6


func height_at(x: float, z: float) -> float:
	# Hand-shaped valley: high western ridge, rounded eastern foothills,
	# a broad low floodplain, and fine-scale erosion from two noise bands.
	var broad = terrain_noise.get_noise_2d(x, z) * 3.6
	var detail = detail_noise.get_noise_2d(x, z) * 0.62
	var ridge_axis = x + z * 0.52 + 30.0
	var ridge = exp(-pow(ridge_axis / 28.0, 2.0)) * 13.0
	var foothill = exp(-pow((x - 53.0) / 34.0, 2.0)) * 5.2
	var floodplain = -exp(-pow((x - river_center_x(z)) / 19.0, 2.0)) * 1.7
	var channel = -exp(-pow((x - river_center_x(z)) / 5.2, 2.0)) * 2.4
	var rolling = sin(x * 0.035) * 1.15 + cos(z * 0.041) * 1.3
	var base = broad + detail + ridge + foothill + floodplain + channel + rolling
	# Keep the village green and its approach road gently buildable.
	var village_mask = exp(-Vector2(x + 12.0, z + 4.0).length_squared() / 520.0)
	return lerpf(base, base * 0.42 + 0.25, village_mask * 0.72)


func get_region_name(world_position: Vector3) -> String:
	var x = world_position.x
	var z = world_position.z
	if Vector2(x + 12.0, z + 4.0).length() < 18.0:
		return "Old Hearth Village"
	if abs(x - river_center_x(z)) < 10.0:
		return "Silverrun River"
	if Vector2(x - 26.0, z + 26.0).length() < 13.0:
		return "Rootbound Shrine"
	if x + z * 0.52 < -30.0:
		return "Westwatch Highlands"
	if x > 38.0:
		return "Eastern Pinewood"
	return "Greenvale Meadows"


func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _pbr_mat(asset: String, tint := Color.WHITE, roughness := 0.88) -> StandardMaterial3D:
	if pbr_material_cache.has(asset):
		var cached = pbr_material_cache[asset] as StandardMaterial3D
		var instance = cached.duplicate() as StandardMaterial3D
		instance.albedo_color = tint
		instance.roughness = roughness
		return instance
	var material = StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = (
		load("res://assets/materials/cc0/" + asset + "_albedo_height.png") as Texture2D
	)
	material.normal_enabled = true
	material.normal_texture = (
		load("res://assets/materials/cc0/" + asset + "_nrm_roughness.png") as Texture2D
	)
	material.normal_scale = 0.72
	material.roughness_texture = (
		load("res://assets/materials/cc0/" + asset + "_roughness.png") as Texture2D
	)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.roughness = roughness
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	pbr_material_cache[asset] = material
	return material.duplicate() as StandardMaterial3D


func _visual_box(
	parent: Node3D, pos: Vector3, size: Vector3, material: Material, rot := 0.0
) -> MeshInstance3D:
	var visual = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = pos
	visual.rotation.y = rot
	visual.material_override = material
	parent.add_child(visual)
	return visual


func _make_gable(parent: Node3D, z: float, wall_material: Material, scale: float) -> void:
	var vertices = PackedVector3Array(
		[
			Vector3(-2.5, 2.55, z) * scale,
			Vector3(2.5, 2.55, z) * scale,
			Vector3(0.0, 4.0, z) * scale
		]
	)
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(.5, 0)])
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual = MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = wall_material
	parent.add_child(visual)


func _make_ground_texture(kind: int) -> Texture2D:
	var image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var wave = (
				sin(float(x) * 0.19 + sin(float(y) * 0.07)) * 0.5 + cos(float(y) * 0.23) * 0.25
			)
			var grain = rng.randf_range(-0.055, 0.055)
			var value = clampf(0.78 + wave * 0.18 + grain, 0.48, 1.0)
			if kind == 0 and (x + y * 3) % 37 < 2:
				value *= 0.66
			if kind == 1 and (x * 5 + y) % 43 < 3:
				value *= 0.72
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	return ImageTexture.create_from_image(image)


func _build_terrain() -> void:
	if await _build_terrain3d():
		await TERRAIN_COLLISION_BUILDER.build(self, Callable(self, "height_at"), SIZE)
		return
	var vertex_count := RES + 1
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var height_data := PackedFloat32Array()
	vertices.resize(vertex_count * vertex_count)
	uvs.resize(vertex_count * vertex_count)
	height_data.resize(vertex_count * vertex_count)
	for z in range(vertex_count):
		for x in range(vertex_count):
			var wx := (float(x) / RES - 0.5) * SIZE
			var wz := (float(z) / RES - 0.5) * SIZE
			var index := z * vertex_count + x
			var height := height_at(wx, wz)
			vertices[index] = Vector3(wx, height, wz)
			uvs[index] = Vector2(float(x) / RES * 8.0, float(z) / RES * 8.0)
			height_data[index] = height
		if z % 16 == 0:
			await get_tree().process_frame
	print("WORLD_BOOT_STAGE procedural_mesh_vertices_ready")
	for z in range(RES):
		for x in range(RES):
			var a := z * vertex_count + x
			var b := a + 1
			var c := a + vertex_count
			var d := c + 1
			indices.append(a)
			indices.append(c)
			indices.append(b)
			indices.append(b)
			indices.append(c)
			indices.append(d)
		if z % 16 == 0:
			await get_tree().process_frame
	print("WORLD_BOOT_STAGE procedural_mesh_indices_ready")
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var raw_mesh := ArrayMesh.new()
	raw_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var surface_tool := SurfaceTool.new()
	surface_tool.create_from(raw_mesh, 0)
	surface_tool.generate_normals()
	var mesh := surface_tool.commit()
	print("WORLD_BOOT_STAGE procedural_mesh_surface_ready")
	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/terrain_layers.gdshader")
	for layer in [["grass", "Grass002"], ["soil", "Ground106"], ["rock", "Rock038"]]:
		var prefix: String = layer[0]
		var asset: String = layer[1]
		terrain_mat.set_shader_parameter(
			prefix + "_texture", load("res://assets/materials/cc0/" + asset + "_albedo_height.png")
		)
		terrain_mat.set_shader_parameter(
			prefix + "_normal", load("res://assets/materials/cc0/" + asset + "_nrm_roughness.png")
		)
	mesh.surface_set_material(0, terrain_mat)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	# A HeightMapShape3D represents the same regular grid as the rendered terrain.
	# It avoids the expensive mesh.get_faces() + ConcavePolygonShape3D conversion,
	# which can stall ARM Android startup for minutes on a 128x128 terrain.
	var cell_size := SIZE / float(RES)
	var collision_heights := PackedFloat32Array()
	collision_heights.resize(height_data.size())
	for i in range(height_data.size()):
		collision_heights[i] = height_data[i] / cell_size
	var height_shape := HeightMapShape3D.new()
	height_shape.map_width = vertex_count
	height_shape.map_depth = vertex_count
	height_shape.map_data = collision_heights
	ground_body = StaticBody3D.new()
	add_child(ground_body)
	var collision_shape := CollisionShape3D.new()
	collision_shape.shape = height_shape
	collision_shape.scale = Vector3.ONE * cell_size
	ground_body.add_child(collision_shape)
	print("WORLD_BOOT_STAGE collision_heightmap_ready")


func _build_terrain3d() -> bool:
	# Terrain3D's generated GLES3 material shader can exceed the 16 KiB uniform
	# block and fragment-uniform limits exposed by Android compatibility drivers.
	# Keep the native extension staged and validated, but use the deterministic
	# procedural mesh/collision path on Android until the mobile shader path is
	# proven on the target GPU. This avoids a black or partially rendered world.
	if OS.get_name() == "Android":
		print("WORLD_BOOT_STAGE terrain=procedural_android_compatibility")
		return false
	if OS.get_environment("LUO_HEADLESS_SMOKE") == "1":
		print("WORLD_BOOT_STAGE terrain=procedural_headless_smoke")
		return false
	if not ClassDB.class_exists("Terrain3D"):
		return false
	var terrain = ClassDB.instantiate("Terrain3D") as Node3D
	if terrain == null:
		return false
	terrain.name = "Terrain3D_MainLandscape"
	terrain.set("free_editor_textures", false)
	var region_size = ClassDB.class_get_integer_constant("Terrain3D", "SIZE_256")
	var height_resolution := 256
	if region_size < 0:
		region_size = ClassDB.class_get_integer_constant("Terrain3D", "SIZE_1024")
		height_resolution = 1024
	if region_size >= 0:
		terrain.set("region_size", region_size)
	add_child(terrain)
	var half_resolution := float(height_resolution) * 0.5
	var height_image = Image.create(height_resolution, height_resolution, false, Image.FORMAT_RF)
	for z in range(height_resolution):
		for x in range(height_resolution):
			var wx = float(x) - half_resolution
			var wz = float(z) - half_resolution
			var normalized = clampf((height_at(wx, wz) + 20.0) / 40.0, 0.0, 1.0)
			height_image.set_pixel(x, z, Color(normalized, 0, 0, 1))
		if z % 8 == 0:
			await get_tree().process_frame
	var data = terrain.get("data")
	if data == null:
		terrain.queue_free()
		return false
	var images: Array[Image] = [height_image, null, null]
	data.call("import_images", images, Vector3(-half_resolution, 0, -half_resolution), -20.0, 40.0)
	# Terrain3D v1.1 import_images returns void; verify the resulting region instead.
	if int(data.call("get_region_count")) <= 0:
		push_warning(
			"Terrain3D heightmap import produced no regions; using procedural mesh fallback."
		)
		terrain.queue_free()
		return false
	var assets = terrain.get("assets")
	if assets and ClassDB.class_exists("Terrain3DTextureAsset"):
		var texture_sets = [
			[
				"Meadow Grass",
				"res://assets/materials/cc0/Grass002_albedo_height.png",
				"res://assets/materials/cc0/Grass002_nrm_roughness.png",
				0.08
			],
			[
				"Riverbank Soil",
				"res://assets/materials/cc0/Ground106_albedo_height.png",
				"res://assets/materials/cc0/Ground106_nrm_roughness.png",
				0.10
			],
			[
				"Weathered Rock",
				"res://assets/materials/cc0/Rock038_albedo_height.png",
				"res://assets/materials/cc0/Rock038_nrm_roughness.png",
				0.09
			]
		]
		for texture_index in range(texture_sets.size()):
			var texture_set = texture_sets[texture_index]
			var texture_asset = _make_terrain_asset(
				texture_set[0], texture_set[1], texture_set[2], texture_set[3]
			)
			if texture_asset == null:
				push_warning("PBR texture import failed; using the procedural terrain fallback.")
				terrain.queue_free()
				return false
			assets.call("set_texture_asset", texture_index, texture_asset)
		has_pbr_terrain_materials = true
	var material = terrain.get("material")
	if material:
		material.set("auto_shader_enabled", true)
		if material.has_method("set_shader_param"):
			material.call("set_shader_param", "auto_slope", 10.0)
	terrain.set("collision_radius", 52)
	terrain.set("collision_shape_size", 16)
	terrain3d = terrain
	has_native_terrain = true
	return true


func _make_terrain_asset(
	asset_name: String, albedo_path: String, normal_path: String, uv_scale: float
) -> Resource:
	var asset = ClassDB.instantiate("Terrain3DTextureAsset")
	asset.call("set_asset_name", asset_name)
	var albedo = load(albedo_path) as Texture2D
	var normal = load(normal_path) as Texture2D
	if albedo == null or normal == null:
		push_error("Missing packed PBR texture set: " + asset_name)
		return null
	asset.set("albedo_texture", albedo)
	asset.set("normal_texture", normal)
	asset.set("uv_scale", uv_scale)
	asset.set("normal_depth", 0.85)
	return asset


func set_player_camera(camera: Camera3D, player: Node3D) -> void:
	player_camera = camera
	player_node = player
	_apply_player_streaming()


func _apply_player_streaming() -> void:
	if is_instance_valid(chunk_streamer) and is_instance_valid(player_node):
		chunk_streamer.call("set_player", player_node)
		chunk_streamer.call("set_camera", player_camera)
	if terrain3d:
		terrain3d.call("set_camera", player_camera)
		terrain3d.set("clipmap_target", player_node)
		terrain3d.set("collision_target", player_node)
	if has_voxel_terrain and is_instance_valid(player_node):
		if voxel_viewer == null and ClassDB.class_exists("VoxelViewer"):
			voxel_viewer = ClassDB.instantiate("VoxelViewer") as Node3D
			voxel_viewer.name = "PlayerVoxelViewer"
			voxel_viewer.set("view_distance", 48)
			voxel_viewer.set("requires_collisions", true)
			voxel_viewer.set("requires_visuals", true)
			player_node.add_child(voxel_viewer)


func set_quality_profile(level: int) -> void:
	quality_level = clampi(level, 0, 2)
	if is_instance_valid(chunk_streamer):
		chunk_streamer.call("invalidate_all")
	var scene := get_tree().current_scene
	if scene:
		var sun := scene.get_node_or_null("ValleySun") as DirectionalLight3D
		if sun:
			sun.shadow_enabled = quality_level > 0
			sun.directional_shadow_max_distance = [38.0, 52.0, 68.0][quality_level]


func activate_underground() -> bool:
	if has_voxel_terrain:
		return true
	if not ClassDB.class_exists("VoxelLodTerrain"):
		return false
	_build_voxel_underground()
	_apply_player_streaming()
	return has_voxel_terrain


func _build_voxel_underground() -> void:
	if (
		not ClassDB.class_exists("VoxelLodTerrain")
		or not ClassDB.class_exists("VoxelGeneratorNoise2D")
		or not ClassDB.class_exists("VoxelMesherTransvoxel")
	):
		return
	var generator = ClassDB.instantiate("VoxelGeneratorNoise2D")
	var noise = FastNoiseLite.new()
	noise.frequency = .006
	noise.fractal_octaves = 4
	noise.fractal_gain = .48
	generator.set("noise", noise)
	generator.set("height_range", 24.0)
	var volume = ClassDB.instantiate("VoxelLodTerrain") as Node3D
	volume.name = "VoxelUnderground"
	volume.set("generator", generator)
	volume.set("mesher", ClassDB.instantiate("VoxelMesherTransvoxel"))
	volume.set("lod_count", 2)
	volume.set("generate_collisions", true)
	volume.set("collision_lod_count", 1)
	volume.position = Vector3(0, -38, 0)
	add_child(volume)
	voxel_terrain = volume
	has_voxel_terrain = true
	call_deferred("_carve_initial_cavern")


func _carve_initial_cavern() -> void:
	for frame in range(30):
		await get_tree().physics_frame
	carve_underground_sphere(Vector3(0, -19, 0), 7.0)
	carve_underground_sphere(Vector3(8, -20, 0), 4.5)


func carve_underground_sphere(world_position: Vector3, radius: float) -> void:
	if not voxel_terrain or not voxel_terrain.has_method("get_voxel_tool"):
		return
	var tool = voxel_terrain.call("get_voxel_tool")
	if tool:
		tool.set("mode", 1)
		tool.call("do_sphere", voxel_terrain.to_local(world_position), radius)


func _build_breakables() -> void:
	for pos in [
		Vector3(-3, height_at(-3, 3) + .4, 3),
		Vector3(-5, height_at(-5, 2) + .4, 2),
		Vector3(-8, height_at(-8, 4) + .4, 4)
	]:
		var prop = StaticBody3D.new()
		prop.set_script(preload("res://scripts/combat/breakable_prop.gd"))
		prop.position = pos
		var visual = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(.9, .8, .9)
		visual.mesh = box
		var mat = _mat(Color(.34, .22, .12))
		visual.material_override = mat
		visual.position.y = .4
		prop.add_child(visual)
		var shape = CollisionShape3D.new()
		var collision = BoxShape3D.new()
		collision.size = box.size
		shape.shape = collision
		shape.position.y = .4
		prop.add_child(shape)
		add_child(prop)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rot := 0.0) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation.y = rot
	m.material_override = _mat(color)
	parent.add_child(m)
	var body = StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot
	body.add_to_group("world_static_geometry")
	var collision = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return m


func _build_house(pos: Vector3, scale := 1.0, wall_tint := Color(0.78, 0.70, 0.56)) -> void:
	var house = Node3D.new()
	house.name = "MedievalTimberPlasterHouse"
	house.add_to_group("settlement_buildings")
	house.position = pos
	add_child(house)
	var plaster = _pbr_mat("Plaster007", wall_tint, 0.94)
	var timber = _pbr_mat("Wood035", Color(0.58, 0.38, 0.22), 0.84)
	var roof = _pbr_mat("Wood035", Color(0.31, 0.27, 0.23), 0.91)
	var masonry = _pbr_mat("Bricks113A", Color(0.72, 0.68, 0.60), 0.95)
	var foundation = _box(
		house,
		Vector3(0, 0.30 * scale, 0),
		Vector3(5.25, 0.60, 4.25) * scale,
		Color(0.35, 0.33, 0.29)
	)
	foundation.material_override = masonry
	var walls = _box(house, Vector3(0, 1.75 * scale, 0), Vector3(5.0, 2.9, 4.0) * scale, wall_tint)
	walls.material_override = plaster
	# Heavy corner posts and horizontal beams form a readable medieval timber frame.
	for x in [-2.36, 2.36]:
		for z in [-1.86, 1.86]:
			_visual_box(
				house,
				Vector3(x * scale, 1.78 * scale, z * scale),
				Vector3(.25, 2.95, .25) * scale,
				timber
			)
	for y in [0.48, 2.82]:
		_visual_box(
			house, Vector3(0, y * scale, 2.04 * scale), Vector3(4.85, .20, .20) * scale, timber
		)
		_visual_box(
			house, Vector3(0, y * scale, -2.04 * scale), Vector3(4.85, .20, .20) * scale, timber
		)
	for x in [-2.43, 2.43]:
		_visual_box(
			house, Vector3(x * scale, 1.78 * scale, 0), Vector3(.20, 2.95, 3.85) * scale, timber
		)
	# Diagonal braces and gable framing give the facade a handcrafted silhouette.
	for x in [-1.62, 1.62]:
		var brace = _visual_box(
			house,
			Vector3(x * scale, 2.12 * scale, 2.10 * scale),
			Vector3(.14, 1.15, .16) * scale,
			timber
		)
		brace.rotation.z = -0.62 if x < 0 else 0.62
	_make_gable(house, 2.03, plaster, scale)
	_make_gable(house, -2.03, plaster, scale)
	# Recessed windows with warm emissive glass and real timber shutters.
	var glass = StandardMaterial3D.new()
	glass.albedo_color = Color(0.95, 0.48, 0.17)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.38, 0.10)
	glass.emission_energy_multiplier = 0.55
	glass.roughness = 0.3
	for x in [-1.35, 1.35]:
		_visual_box(
			house,
			Vector3(x * scale, 1.92 * scale, 2.075 * scale),
			Vector3(.70, .78, .055) * scale,
			glass
		)
		for dx in [-0.39, 0.39]:
			_visual_box(
				house,
				Vector3((x + dx) * scale, 1.92 * scale, 2.13 * scale),
				Vector3(.10, .98, .14) * scale,
				timber
			)
		_visual_box(
			house,
			Vector3(x * scale, 1.92 * scale, 2.13 * scale),
			Vector3(.84, .10, .14) * scale,
			timber
		)
		_visual_box(
			house,
			Vector3(x * scale, 1.47 * scale, 2.17 * scale),
			Vector3(1.02, .13, .32) * scale,
			timber
		)
	# Recessed plank door, iron latch and projecting stone lintel.
	_visual_box(
		house, Vector3(0, 1.13 * scale, 2.085 * scale), Vector3(.94, 2.08, .10) * scale, timber
	)
	var iron = _mat(Color(0.20, 0.22, 0.23), 0.38, 0.72)
	_visual_box(
		house,
		Vector3(.30 * scale, 1.08 * scale, 2.17 * scale),
		Vector3(.07, .07, .055) * scale,
		iron
	)
	_visual_box(
		house, Vector3(0, 2.28 * scale, 2.16 * scale), Vector3(1.18, .18, .30) * scale, masonry
	)
	# Two sloped roof planes, overhanging eaves and a ridge cap.
	var roof_left = _box(
		house,
		Vector3(-1.28 * scale, 3.34 * scale, 0),
		Vector3(3.35, .22, 4.72) * scale,
		Color(0.31, 0.27, 0.23)
	)
	roof_left.rotation.z = -0.48
	roof_left.material_override = roof
	var roof_right = _box(
		house,
		Vector3(1.28 * scale, 3.34 * scale, 0),
		Vector3(3.35, .22, 4.72) * scale,
		Color(0.31, 0.27, 0.23)
	)
	roof_right.rotation.z = 0.48
	roof_right.material_override = roof
	_visual_box(house, Vector3(0, 4.10 * scale, 0), Vector3(.28, .24, 4.90) * scale, timber)
	# Masonry chimney with a dark flue and cap stones.
	var chimney = _box(
		house,
		Vector3(1.62 * scale, 4.00 * scale, -0.82 * scale),
		Vector3(.72, 1.55, .76) * scale,
		Color(0.48, 0.40, 0.33)
	)
	chimney.material_override = masonry
	_visual_box(
		house,
		Vector3(1.62 * scale, 4.82 * scale, -0.82 * scale),
		Vector3(.88, .16, .92) * scale,
		masonry
	)


func _build_village() -> void:
	_build_house(Vector3(-12, height_at(-12, -9), -9), 1.0, Color(0.78, 0.69, 0.54))
	await get_tree().process_frame
	_build_house(Vector3(-21, height_at(-21, -1), -1), 0.88, Color(0.68, 0.70, 0.64))
	await get_tree().process_frame
	_build_house(Vector3(-9, height_at(-9, 7), 7), 0.92, Color(0.77, 0.64, 0.48))
	await get_tree().process_frame
	_build_house(Vector3(0, height_at(0, -18), -18), 1.08, Color(0.70, 0.66, 0.56))
	await get_tree().process_frame
	_build_house(Vector3(-25, height_at(-25, -12), -12), 0.78, Color(0.72, 0.72, 0.62))
	await get_tree().process_frame
	_build_house(Vector3(-2, height_at(-2, 12), 12), 0.82, Color(0.78, 0.67, 0.52))
	await get_tree().process_frame
	# Broad cobbled market square and a stone-lined village well.
	var square = _box(
		self,
		Vector3(-12, height_at(-12, -4) + .08, -4),
		Vector3(12, .12, 9),
		Color(0.30, 0.25, 0.19)
	)
	square.material_override = _pbr_mat("PavingStones153", Color(0.82, 0.79, 0.70), 0.96)
	var well = CSGCylinder3D.new()
	well.radius = 1.0
	well.height = 1.0
	well.position = Vector3(-12, height_at(-12, -4) + .6, -4)
	well.material = _pbr_mat("Bricks113A", Color(0.78, 0.76, 0.68), 0.95)
	add_child(well)
	var well_body = StaticBody3D.new()
	well_body.position = well.position
	add_child(well_body)
	var well_col = CollisionShape3D.new()
	var well_shape = CylinderShape3D.new()
	well_shape.radius = 1.0
	well_shape.height = 1.0
	well_col.shape = well_shape
	well_body.add_child(well_col)
	for i in range(8):
		var angle = float(i) * TAU / 8.0
		_box(
			self,
			Vector3(
				-12 + cos(angle) * 3.5,
				height_at(-12 + cos(angle) * 3.5, -4 + sin(angle) * 3.5) + .6,
				-4 + sin(angle) * 3.5
			),
			Vector3(.16, 1.2, .16),
			Color(.20, .13, .08),
			-angle
		)
	# Market stalls: timber frames, plank counters and striped canvas canopies.
	for stall_index in range(2):
		var stall = Node3D.new()
		stall.name = "MarketStall_%d" % stall_index
		stall.add_to_group("settlement_market_stalls")
		stall.position = Vector3(
			-17.0 + stall_index * 7.0, height_at(-17.0 + stall_index * 7.0, -5.0) + .1, -5.0
		)
		add_child(stall)
		var canvas = _mat(
			Color(0.54, 0.22, 0.15) if stall_index == 0 else Color(0.72, 0.62, 0.40), 0.98
		)
		for x in [-1.65, 1.65]:
			for z in [-1.05, 1.05]:
				_visual_box(
					stall,
					Vector3(x, 1.30, z),
					Vector3(.12, 2.6, .12),
					_pbr_mat("Wood035", Color(.52, .34, .20))
				)
		_visual_box(stall, Vector3(0, 1.18, 0), Vector3(3.5, .22, 2.3), canvas)
		var counter = _box(
			stall, Vector3(0, .62, 1.25), Vector3(3.2, .95, .62), Color(.35, .22, .12)
		)
		counter.material_override = _pbr_mat("Wood035", Color(.58, .39, .24))
		await get_tree().process_frame
	# Four warm lanterns establish a readable settlement focal point at dusk.
	for lamp_pos in [
		Vector3(-18, 0, -4), Vector3(-6, 0, -4), Vector3(-12, 0, -12), Vector3(-12, 0, 4)
	]:
		var lamp = Node3D.new()
		lamp.name = "WarmVillageLantern"
		lamp.add_to_group("settlement_lanterns")
		lamp.position = Vector3(lamp_pos.x, height_at(lamp_pos.x, lamp_pos.z), lamp_pos.z)
		add_child(lamp)
		_visual_box(
			lamp,
			Vector3(0, 1.55, 0),
			Vector3(.13, 3.1, .13),
			_pbr_mat("Wood035", Color(.32, .20, .12))
		)
		_visual_box(lamp, Vector3(0, 3.15, 0), Vector3(.55, .12, .55), _mat(Color(.16, .13, .09)))
		var lantern_glass = StandardMaterial3D.new()
		lantern_glass.albedo_color = Color(1.0, .48, .16)
		lantern_glass.emission_enabled = true
		lantern_glass.emission = Color(1.0, .30, .07)
		lantern_glass.emission_energy_multiplier = 2.0
		_visual_box(lamp, Vector3(0, 2.83, 0), Vector3(.32, .48, .32), lantern_glass)
		# Emissive lantern glass provides the warm source cue without adding
		# another per-object GLES3 light uniform set on mobile.
		lantern_glass.emission_energy_multiplier = 2.6
		await get_tree().process_frame


func _build_river() -> void:
	var vertices = PackedVector3Array()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()
	const SEGMENTS := 96
	for i in range(SEGMENTS + 1):
		var z = -76.0 + float(i) / SEGMENTS * 152.0
		var center = river_center_x(z)
		var bank_y = height_at(center, z) + 0.48
		vertices.append(Vector3(center - 5.2, bank_y, z))
		vertices.append(Vector3(center + 5.2, bank_y, z))
		uvs.append(Vector2(0.0, float(i) / SEGMENTS * 9.0))
		uvs.append(Vector2(1.0, float(i) / SEGMENTS * 9.0))
		if i < SEGMENTS:
			var a = i * 2
			indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var water = MeshInstance3D.new()
	water.mesh = mesh
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/river.gdshader")
	water.material_override = mat
	add_child(water)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 5
	var rock_transforms: Array[Transform3D] = []
	for i in range(24):
		var z = -72.0 + float(i) * 6.2
		for side in [-1.0, 1.0]:
			var x = river_center_x(z) + side * rng.randf_range(5.4, 8.2)
			var size = rng.randf_range(0.35, 0.9)
			var pos = Vector3(x, height_at(x, z) + 0.22, z)
			var scale = Vector3(1.2 * size, 0.65 * size, 1.5 * size)
			rock_transforms.append(Transform3D(Basis.from_scale(scale), pos))
	var river_rocks := MultiMesh.new()
	river_rocks.transform_format = MultiMesh.TRANSFORM_3D
	river_rocks.mesh = rock_mesh
	river_rocks.instance_count = rock_transforms.size()
	for i in range(rock_transforms.size()):
		river_rocks.set_instance_transform(i, rock_transforms[i])
	var river_rock_instance := MultiMeshInstance3D.new()
	river_rock_instance.multimesh = river_rocks
	river_rock_instance.material_override = _mat(Color(0.25, 0.27, 0.25))
	river_rock_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river_rock_instance)


func _build_paths() -> void:
	var paths = [
		[Vector2(-12, 28), Vector2(-12, -4), 2.8],
		[Vector2(-12, -4), Vector2(2, -10), 2.1],
		[Vector2(-12, -4), Vector2(14, 0), 2.4],
		[Vector2(14, 0), Vector2(26, -26), 1.9],
		[Vector2(-12, -4), Vector2(-25, -20), 1.8],
		[Vector2(-25, -20), Vector2(-29, -26), 1.6]
	]
	for path in paths:
		var a: Vector2 = path[0]
		var b: Vector2 = path[1]
		var width: float = path[2]
		var length = a.distance_to(b)
		var steps = maxi(8, int(length * 2.0))
		var vertices = PackedVector3Array()
		var uvs = PackedVector2Array()
		var indices = PackedInt32Array()
		var direction = (b - a).normalized()
		var side = Vector2(-direction.y, direction.x) * width * 0.5
		for i in range(steps + 1):
			var point = a.lerp(b, float(i) / steps)
			var left = point + side
			var right = point - side
			vertices.append(Vector3(left.x, height_at(left.x, left.y) + 0.075, left.y))
			vertices.append(Vector3(right.x, height_at(right.x, right.y) + 0.075, right.y))
			uvs.append(Vector2(0, float(i) / steps * length * 0.6))
			uvs.append(Vector2(1, float(i) / steps * length * 0.6))
			if i < steps:
				var index = i * 2
				indices.append_array(
					PackedInt32Array([index, index + 1, index + 2, index + 1, index + 3, index + 2])
				)
		var arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var trail = MeshInstance3D.new()
		trail.name = "PavedVillageRoad"
		trail.add_to_group("village_paths")
		trail.mesh = mesh
		trail.material_override = _pbr_mat("PavingStones153", Color(0.78, 0.72, 0.60), 0.98)
		add_child(trail)
		await get_tree().process_frame


func build_stream_chunk(coord: Vector2i, chunk_size: float) -> Node3D:
	return chunk_builder.build(self, coord, chunk_size, quality_level)


func _build_landmarks() -> void:
	# Broken Spirit Bridge spans the river from bank to bank, with a missing
	# central pair of planks and timber rails on both sides of the crossing.
	var bridge_center = river_center_x(0.0)
	var bridge_level = (
		maxf(height_at(bridge_center - 6.0, 0.0), height_at(bridge_center + 6.0, 0.0)) + 0.48
	)
	for plank in range(-7, 8):
		if abs(plank) < 2:
			continue
		var plank_x = bridge_center + float(plank) * 0.92
		_box(
			self,
			Vector3(plank_x, bridge_level, 0.0),
			Vector3(0.94, 0.22, 2.9),
			Color(0.25, 0.16, 0.09)
		)
	for side in [-1.0, 1.0]:
		for plank in range(-7, 8, 2):
			var rail_x = bridge_center + float(plank) * 0.92
			_box(
				self,
				Vector3(rail_x, bridge_level + 0.72, side * 1.25),
				Vector3(0.16, 1.1, 0.16),
				Color(0.17, 0.11, 0.07)
			)
		_box(
			self,
			Vector3(bridge_center, bridge_level + 1.18, side * 1.25),
			Vector3(12.6, 0.16, 0.16),
			Color(0.17, 0.11, 0.07)
		)
	# Moss shrine and old-root stone ring
	for i in range(8):
		var a = float(i) * TAU / 8
		var x = 26 + cos(a) * 4
		var z = -26 + sin(a) * 4
		_box(
			self,
			Vector3(x, height_at(x, z) + .8, z),
			Vector3(.8, 1.6, .8),
			Color(.34, .35, .31),
			-a
		)
	_box(self, Vector3(26, height_at(26, -26) + 2, -26), Vector3(3, .25, 3), Color(.26, .29, .25))
