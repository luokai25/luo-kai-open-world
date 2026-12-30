extends Node3D


func _ready() -> void:
	var ring = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = .82
	torus.outer_radius = 1.0
	ring.mesh = torus
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(.55, .88, 1.0, .8)
	mat.emission_enabled = true
	mat.emission = Color(.18, .58, 1.0)
	ring.material_override = mat
	ring.rotation.x = PI / 2
	add_child(ring)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector3(7, 7, 7), .42).from(Vector3(.2, .2, .2))
	tween.tween_property(mat, "albedo_color:a", 0.0, .42)
	tween.chain().tween_callback(queue_free)
