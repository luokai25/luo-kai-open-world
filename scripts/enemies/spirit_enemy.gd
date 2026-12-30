extends CharacterBody3D
var hp := 45
var speed := 2.7
var target: Node3D
var attack_timer := 0.0
func _ready() -> void:
	add_to_group("enemies"); var col=CollisionShape3D.new(); var cap=CapsuleShape3D.new(); cap.radius=.55; cap.height=1.8; col.shape=cap; col.position.y=.9; add_child(col)
	var body=MeshInstance3D.new(); var mesh=CapsuleMesh.new(); mesh.radius=.5; mesh.height=1.8; body.mesh=mesh; body.position.y=.9; var mat=StandardMaterial3D.new(); mat.albedo_color=Color(.15,.48,.43); mat.emission_enabled=true; mat.emission=Color(.04,.35,.27); mat.roughness=.3; body.material_override=mat; add_child(body)
	var light=OmniLight3D.new(); light.position.y=1.2; light.light_color=Color(.12,.9,.64); light.light_energy=1.4; light.omni_range=5; add_child(light)
func _physics_process(delta: float) -> void:
	attack_timer=maxf(0,attack_timer-delta)
	if not target:
		target=get_tree().get_first_node_in_group("player")
	if target:
		var d=target.global_position-global_position; d.y=0
		if d.length()>1.7: velocity.x=d.normalized().x*speed; velocity.z=d.normalized().z*speed
		else:
			velocity.x=move_toward(velocity.x,0,12*delta); velocity.z=move_toward(velocity.z,0,12*delta)
			if attack_timer<=0 and target.has_method("take_damage"): target.take_damage(6); attack_timer=1.2
	velocity.y-=18*delta; move_and_slide()
func take_damage(amount: int) -> void:
	hp-=amount; if hp<=0: queue_free()
