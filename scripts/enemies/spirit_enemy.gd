extends CharacterBody3D

const ContactDamageGate = preload("res://scripts/combat/contact_damage_gate.gd")

## Mobile-friendly spirit combatant with readable locomotion and impact feedback.
## Knockback is integrated into the CharacterBody3D physics velocity.
var hp := 45
var speed := 2.7
var target: Node3D
var attack_timer := 0.0
var repath_timer := 0.0
var navigation_agent: NavigationAgent3D
var knockback_velocity := Vector3.ZERO
var animation_phase := 0.0
var hit_flash := 0.0
var dead := false
var home := Vector3.ZERO
var body_collision: CollisionShape3D
@export var aggro_range := 16.0
@export var attack_range := 1.5
@export var respawn_seconds := 12.0
var body_visual: MeshInstance3D
var spirit_material: StandardMaterial3D
var glow_energy := 1.4
var base_light_energy := 1.4
var base_color := Color(0.15, 0.48, 0.43)
var base_emission := Color(0.04, 0.35, 0.27)


func _ready() -> void:
	add_to_group("enemies")
	home = global_position
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	body_collision = col

	body_visual = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.8
	body_visual.mesh = mesh
	body_visual.position.y = 0.9
	spirit_material = StandardMaterial3D.new()
	spirit_material.albedo_color = base_color
	spirit_material.emission_enabled = true
	spirit_material.emission = base_emission
	spirit_material.roughness = 0.3
	body_visual.material_override = spirit_material
	add_child(body_visual)

	spirit_material.emission_energy_multiplier = base_light_energy

	navigation_agent = NavigationAgent3D.new()
	navigation_agent.path_desired_distance = 0.8
	navigation_agent.target_desired_distance = 1.6
	navigation_agent.radius = 0.5
	add_child(navigation_agent)


func _physics_process(delta: float) -> void:
	if dead:
		return

	attack_timer = maxf(0.0, attack_timer - delta)
	repath_timer = maxf(0.0, repath_timer - delta)
	hit_flash = move_toward(hit_flash, 0.0, delta * 4.5)
	animation_phase += delta * (5.0 + speed * 0.35)

	if not target or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node3D

	var desired_direction := Vector3.ZERO
	var chase_point := home
	var chasing := false
	if target and global_position.distance_to(target.global_position) <= aggro_range:
		chase_point = target.global_position
		chasing = true

	var gap := chase_point - global_position
	var flat_distance := Vector2(gap.x, gap.z).length()
	if chasing and flat_distance <= attack_range and absf(gap.y) < 1.8:
		# Strike from here: the two collision capsules stop the bodies from overlapping.
		if (
			attack_timer <= 0.0
			and target.has_method("take_damage")
			and ContactDamageGate.try_claim(self, target, 1.2)
		):
			target.take_damage(6)
			attack_timer = 1.2
			# Briefly brighten the spirit as it commits to a close-range strike.
			glow_energy = 3.0
	elif flat_distance > 0.35:
		if repath_timer <= 0.0:
			navigation_agent.target_position = chase_point
			repath_timer = 0.35
		var next_position := chase_point
		if (
			navigation_agent.get_navigation_map().is_valid()
			and not navigation_agent.is_navigation_finished()
		):
			next_position = navigation_agent.get_next_path_position()
		var offset := next_position - global_position
		offset.y = 0.0
		if offset.length() <= 0.35:
			offset = Vector3(gap.x, 0.0, gap.z)
		desired_direction = offset.normalized()

	if desired_direction.length_squared() > 0.001:
		velocity.x = desired_direction.x * speed + knockback_velocity.x
		velocity.z = desired_direction.z * speed + knockback_velocity.z
		rotation.y = lerp_angle(
			rotation.y, atan2(desired_direction.x, desired_direction.z), delta * 7.0
		)
	else:
		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 10.0 * delta)
	move_and_slide()
	_update_visual_motion(delta)


func _update_visual_motion(delta: float) -> void:
	if not body_visual:
		return
	var moving := Vector2(velocity.x, velocity.z).length()
	var gait := sin(animation_phase) * minf(1.0, moving / maxf(speed, 0.1))
	body_visual.position.y = 0.9 + absf(gait) * 0.09 + sin(animation_phase * 0.5) * 0.035
	body_visual.rotation.z = -gait * 0.09
	body_visual.rotation.x = sin(animation_phase * 0.5) * 0.035
	var glow := 1.0 + absf(sin(animation_phase * 0.8)) * 0.18
	glow_energy = lerpf(glow_energy, base_light_energy * glow, delta * 5.0)
	spirit_material.emission_energy_multiplier = glow_energy
	var flash_color := Color(0.95, 0.98, 1.0)
	spirit_material.albedo_color = base_color.lerp(flash_color, hit_flash)
	spirit_material.emission = base_emission.lerp(Color(0.8, 0.95, 1.0), hit_flash)


func take_damage(amount: int) -> void:
	if dead or amount <= 0:
		return
	hp -= amount
	hit_flash = 1.0
	glow_energy = 3.5
	spirit_material.emission_energy_multiplier = glow_energy
	if hp <= 0:
		_die()


func _die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if navigation_agent:
		navigation_agent.set_physics_process(false)
	if body_collision:
		body_collision.set_deferred("disabled", true)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("collect_qi_stone"):
		player.call_deferred("collect_qi_stone")
	var tween := create_tween()
	tween.set_parallel(true)
	(
		tween
		. tween_property(body_visual, "scale", Vector3(0.05, 0.05, 0.05), 0.32)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_IN)
	)
	tween.tween_property(body_visual, "position:y", 0.18, 0.32)
	tween.tween_property(spirit_material, "albedo_color", Color(0.025, 0.07, 0.065, 0.0), 0.32)
	tween.tween_property(spirit_material, "emission_energy_multiplier", 0.0, 0.32)
	tween.chain().tween_callback(_wait_to_respawn)


func _wait_to_respawn() -> void:
	visible = false
	# process_always = false, so the countdown stops while the game is paused.
	await get_tree().create_timer(respawn_seconds, false).timeout
	_respawn()


func _respawn() -> void:
	hp = 45
	dead = false
	global_position = home
	velocity = Vector3.ZERO
	knockback_velocity = Vector3.ZERO
	hit_flash = 0.0
	body_visual.scale = Vector3.ONE
	spirit_material.albedo_color = base_color
	spirit_material.emission_energy_multiplier = base_light_energy
	collision_layer = 1
	collision_mask = 1
	body_collision.disabled = false
	add_to_group("enemies")
	visible = true
	reset_physics_interpolation()


func apply_knockback(direction: Vector3, strength: float) -> void:
	if dead:
		return
	var horizontal := Vector3(direction.x, 0.0, direction.z).normalized()
	knockback_velocity = horizontal * strength
	velocity.y = maxf(velocity.y, minf(5.0, strength * 0.22))
	hit_flash = 1.0
