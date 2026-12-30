extends StaticBody3D
@export var fragment_color := Color(.31, .20, .11)
var broken := false


func _ready() -> void:
	add_to_group("shockwave_physics")
	add_to_group("breakable_props")


func break_apart(direction: Vector3, strength: float = 18.0) -> void:
	if broken:
		return
	broken = true
	var parent = get_tree().current_scene if get_tree().current_scene else get_parent()
	for i in range(8):
		var piece = RigidBody3D.new()
		piece.add_to_group("physics_fragments")
		piece.mass = .7
		piece.gravity_scale = 1.0
		piece.linear_damp = .15
		piece.angular_damp = .2
		var mesh = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(randf_range(.22, .48), randf_range(.22, .48), randf_range(.22, .48))
		mesh.mesh = box
		var mat = StandardMaterial3D.new()
		mat.albedo_color = fragment_color
		mat.roughness = .92
		mesh.material_override = mat
		piece.add_child(mesh)
		var shape = CollisionShape3D.new()
		var box_shape = BoxShape3D.new()
		box_shape.size = box.size
		shape.shape = box_shape
		piece.add_child(shape)
		parent.add_child(piece)
		piece.global_position = (
			global_position
			+ Vector3(randf_range(-.45, .45), randf_range(.1, .8), randf_range(-.45, .45))
		)
		var impulse = (
			(
				(
					direction
					+ Vector3(randf_range(-.5, .5), randf_range(.25, 1.0), randf_range(-.5, .5))
				)
				. normalized()
			)
			* strength
			* randf_range(.65, 1.25)
		)
		piece.apply_central_impulse(impulse)
		piece.apply_torque_impulse(Vector3(randf(), randf(), randf()) * strength * .3)
		var cleanup_timer = get_tree().create_timer(7.0)
		cleanup_timer.timeout.connect(piece.queue_free)
	queue_free()
