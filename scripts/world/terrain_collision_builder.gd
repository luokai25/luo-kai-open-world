extends RefCounted


## Lightweight static terrain collision fallback while Terrain3D streams native collision chunks.
static func build(parent: Node3D, height_source: Callable, world_size: float) -> StaticBody3D:
	const GRID := 80
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in range(GRID + 1):
		for x in range(GRID + 1):
			var wx := (float(x) / GRID - 0.5) * world_size
			var wz := (float(z) / GRID - 0.5) * world_size
			vertices.append(Vector3(wx, height_source.call(wx, wz), wz))
		if z % 8 == 0:
			await parent.get_tree().process_frame
	for z in range(GRID):
		for x in range(GRID):
			var a := z * (GRID + 1) + x
			var b := a + 1
			var c := a + GRID + 1
			var d := c + 1
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var body := StaticBody3D.new()
	body.name = "ImmediateTerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	shape.backface_collision = true
	collision.shape = shape
	body.add_child(collision)
	return body
