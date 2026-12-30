extends CharacterBody3D
var hp := 45
var speed := 2.7
var target: Node3D
var attack_timer := 0.0
var repath_timer := 0.0
var navigation_agent: NavigationAgent3D
var knockback_velocity := Vector3.ZERO

func _ready() -> void:
	add_to_group("enemies")
	var col=CollisionShape3D.new(); var cap=CapsuleShape3D.new(); cap.radius=.55; cap.height=1.8; col.shape=cap; col.position.y=.9; add_child(col)
	var body=MeshInstance3D.new(); var mesh=CapsuleMesh.new(); mesh.radius=.5; mesh.height=1.8; body.mesh=mesh; body.position.y=.9; var mat=StandardMaterial3D.new(); mat.albedo_color=Color(.15,.48,.43); mat.emission_enabled=true; mat.emission=Color(.04,.35,.27); mat.roughness=.3; body.material_override=mat; add_child(body)
	var light=OmniLight3D.new(); light.position.y=1.2; light.light_color=Color(.12,.9,.64); light.light_energy=1.4; light.omni_range=5; add_child(light)
	navigation_agent=NavigationAgent3D.new(); navigation_agent.path_desired_distance=.8; navigation_agent.target_desired_distance=1.6; navigation_agent.radius=.5; add_child(navigation_agent)

func _physics_process(delta: float) -> void:
	attack_timer=maxf(0,attack_timer-delta); repath_timer=maxf(0,repath_timer-delta)
	if not target: target=get_tree().get_first_node_in_group("player")
	if target:
		if repath_timer<=0:
			navigation_agent.target_position=target.global_position; repath_timer=.35
		var next=target.global_position
		if navigation_agent.get_navigation_map().is_valid() and not navigation_agent.is_navigation_finished(): next=navigation_agent.get_next_path_position()
		var direction=next-global_position; direction.y=0
		if direction.length()>.35:
			direction=direction.normalized(); velocity.x=direction.x*speed+knockback_velocity.x; velocity.z=direction.z*speed+knockback_velocity.z
		else:
			velocity.x=knockback_velocity.x; velocity.z=knockback_velocity.z
			if global_position.distance_to(target.global_position)<2.0 and attack_timer<=0 and target.has_method("take_damage"):
				target.take_damage(6); attack_timer=1.2
	knockback_velocity=knockback_velocity.move_toward(Vector3.ZERO,10.0*delta)
	velocity.y-=18*delta; move_and_slide()

func take_damage(amount: int) -> void:
	hp-=amount
	if hp<=0: queue_free()

func apply_knockback(direction: Vector3, strength: float) -> void:
	knockback_velocity=direction.normalized()*strength+Vector3.UP*minf(5.0,strength*.22)
