extends CharacterBody3D
const FULL_CHARGE_FRAMES := 40
const HIT_STOP_FRAMES := 10
const HIT_STOP_SCALE := 0.08
@export var walk_speed := 6.0
@export var sprint_speed := 9.0
@export var jump_velocity := 5.2
@export var gravity := 20.0
@export var ground_acceleration := 34.0
@export var ground_deceleration := 42.0
@export var air_acceleration := 13.0
@export var jump_buffer_time := 0.14
@export var coyote_time := 0.12
@export var attack_damage := 12
var camera: Camera3D
var camera_rig: Node3D
var hud: Node
var npc: Node3D
var enemy: Node3D
var qi := 0
var body_power := 1
var hp := 100
var stamina := 100.0
var attack_cd := 0.0
var dodge_cd := 0.0
var inventory: Array[String] = ["Worn Sword", "Qi Stone"]
var rig_motion: Node
var move_touch := Vector2.ZERO
var sprint_touch := false
var jump_touch_requested := false
var charge_active := false
var charge_frames := 0
var last_charge_frames := 0
var last_hit_stop_frames := 0
var hit_stop_active := false
var previous_time_scale := 1.0
var jump_buffer := 0.0
var coyote_timer := 0.0
var dodge_burst_time := 0.0
var dodge_invulnerability_time := 0.0
var last_move_direction := Vector3(0.0, 0.0, -1.0)
var local_move_velocity := Vector3.ZERO
var grounded_last_frame := false
var physics_tick := 0
var gameplay_trace: RefCounted
var last_traced_move := Vector2(999.0, 999.0)
var spawn_point := Vector3.ZERO


func _ready() -> void:
	add_to_group("player")
	spawn_point = global_position
	gameplay_trace = preload("res://scripts/diagnostics/gameplay_trace.gd").new()
	gameplay_trace.begin(20261230, "Godot-" + Engine.get_version_info().string)
	floor_snap_length = 0.42
	floor_constant_speed = true
	floor_block_on_wall = true
	floor_max_angle = deg_to_rad(48.0)
	safe_margin = 0.035
	max_slides = 6
	var col = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	capsule.radius = .38
	capsule.height = 1.8
	col.shape = capsule
	col.position.y = .9
	add_child(col)
	var model = _load_rigged("res://assets/characters/male_fighter.glb")
	if model:
		model.name = "MaleFighterRig"
		model.rotation.y = PI
		add_child(model)
		var skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
		rig_motion = preload("res://scripts/characters/rig_motion.gd").new()
		add_child(rig_motion)
		if skeleton != null:
			rig_motion.bind(skeleton, false)
			_attach_sword(skeleton)
		else:
			push_warning(
				"Player GLB loaded without a Skeleton3D; procedural rig motion is disabled."
			)


func _load_rigged(path: String) -> Node3D:
	return preload("res://scripts/characters/character_asset_cache.gd").instantiate_rig(path)


func _physics_process(delta: float) -> void:
	physics_tick += 1
	attack_cd = maxf(0, attack_cd - delta)
	dodge_cd = maxf(0, dodge_cd - delta)
	dodge_invulnerability_time = maxf(0.0, dodge_invulnerability_time - delta)
	if charge_active:
		charge_frames += 1
		if charge_frames >= FULL_CHARGE_FRAMES:
			release_attack(true)
	var input := move_touch.limit_length(1.0)
	if input.distance_squared_to(last_traced_move) > 0.0004:
		gameplay_trace.record_command(physics_tick, "move_axis", {"x": input.x, "y": input.y})
		last_traced_move = input
	var basis := camera.global_basis if is_instance_valid(camera) else global_basis
	var forward := -basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := basis.x
	right.y = 0.0
	right = right.normalized()
	var direction := (right * input.x + forward * input.y).limit_length(1.0)
	var moving := direction.length_squared() > 0.012
	if moving:
		last_move_direction = direction
	var sprinting_active := sprint_touch and moving and is_on_floor() and stamina > 0.5
	if sprinting_active:
		stamina = maxf(0.0, stamina - delta * 24.0)
		if stamina <= 0.0:
			sprinting_active = false
	else:
		stamina = minf(100.0, stamina + delta * 17.0)
	var speed := sprint_speed if sprinting_active else walk_speed
	var target_horizontal := direction * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var acceleration := ground_acceleration if is_on_floor() else air_acceleration
	if not moving and is_on_floor():
		acceleration = ground_deceleration
	horizontal = horizontal.move_toward(target_horizontal, acceleration * delta)
	if dodge_burst_time > 0.0:
		dodge_burst_time = maxf(0.0, dodge_burst_time - delta)
	else:
		velocity.x = horizontal.x
		velocity.z = horizontal.z
	if is_on_floor():
		coyote_timer = coyote_time
		if velocity.y < 0.0:
			velocity.y = -0.8
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
		velocity.y -= gravity * delta
	if jump_touch_requested:
		jump_buffer = jump_buffer_time
		jump_touch_requested = false
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)
	if jump_buffer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_velocity
		jump_buffer = 0.0
		coyote_timer = 0.0
		if rig_motion and rig_motion.has_method("play_motion"):
			rig_motion.play_motion("jump_rising_01", 0.9, 0.38)
	if moving and has_node("MaleFighterRig"):
		var model := get_node("MaleFighterRig") as Node3D
		model.rotation.y = lerp_angle(
			model.rotation.y, atan2(direction.x, direction.z), delta * 9.5
		)
	var model_basis := global_basis
	if has_node("MaleFighterRig"):
		model_basis = get_node("MaleFighterRig").global_basis
	local_move_velocity = model_basis.inverse() * velocity
	if rig_motion:
		var speed_ratio := Vector2(velocity.x, velocity.z).length() / sprint_speed
		rig_motion.set_motion(
			speed_ratio, false, local_move_velocity, is_on_floor(), sprinting_active
		)
	move_and_slide()
	grounded_last_frame = is_on_floor()
	if physics_tick % 120 == 0:
		gameplay_trace.record_checkpoint(physics_tick, {"position": [global_position.x, global_position.y, global_position.z], "velocity": [velocity.x, velocity.y, velocity.z], "hp": hp, "qi": qi, "grounded": is_on_floor()})


func get_replay_trace_json() -> String:
	return gameplay_trace.to_json() if gameplay_trace else "{}"


func _effect_parent() -> Node:
	var scene = get_tree().current_scene
	if scene:
		return scene
	var parent = get_parent()
	return parent if parent else get_tree().root


func _spawn_effekseer(effect_path: String, at_position: Vector3, tint: Color) -> void:
	# EffekseerForGodot4 exposes an EffekseerEmitter3D node, not a global
	# spawn_effect_3d singleton method. Use the documented emitter lifecycle.
	if not ClassDB.class_exists("EffekseerEmitter3D"):
		return
	if not ResourceLoader.exists(effect_path):
		return
	var effect = load(effect_path)
	if effect == null:
		return
	var emitter = ClassDB.instantiate("EffekseerEmitter3D") as Node3D
	if emitter == null:
		return
	emitter.set("effect", effect)
	emitter.set("autoplay", false)
	emitter.set("autofree", true)
	emitter.set("color", tint)
	_effect_parent().add_child(emitter)
	emitter.global_position = at_position
	var _play_result = emitter.call("play")


func begin_attack_charge() -> void:
	if attack_cd > 0 or charge_active:
		return
	charge_active = true
	charge_frames = 0
	gameplay_trace.record_command(physics_tick, "charge_begin")
	if rig_motion and rig_motion.has_method("play_motion"):
		rig_motion.play_motion("sword_heavy_charge_01", 1.0, 0.72)
	if hud:
		hud.toast("Power charge • hold for 40 frames")
	_spawn_effekseer(
		"res://assets/effects/effekseer/ef_parts_hit01.efkefc",
		global_position + Vector3(0, .2, 0),
		Color(.38, .75, 1.0)
	)


func release_attack(force_charged := false) -> void:
	if not charge_active:
		return
	var charged = force_charged or charge_frames >= FULL_CHARGE_FRAMES
	var frames = charge_frames
	last_charge_frames = frames
	gameplay_trace.record_command(physics_tick, "charge_release", {"frames": frames, "charged": charged})
	charge_active = false
	charge_frames = 0
	_perform_attack(charged, frames)


func attack() -> void:
	# Compatibility entry point for scripted/light attacks.
	_perform_attack(false, 0)


func _perform_attack(charged: bool, held_frames: int) -> void:
	if attack_cd > 0:
		return
	attack_cd = .72 if charged else .52
	gameplay_trace.record_command(physics_tick, "attack", {"charged": charged, "held_frames": held_frames})
	if rig_motion:
		if rig_motion.has_method("play_motion"):
			rig_motion.play_motion("sword_heavy_release_01" if charged else "sword_slash_horizontal_01", 1.0, 0.48)
		rig_motion.set_motion(0.0, false)
	var hit = false
	if (
		enemy
		and is_instance_valid(enemy)
		and global_position.distance_to(enemy.global_position) < (5.2 if charged else 3.2)
	):
		var damage = attack_damage + body_power * 2 + (34 if charged else 0)
		enemy.take_damage(damage)
		var direction = (enemy.global_position - global_position).normalized()
		if enemy.has_method("apply_knockback"):
			enemy.apply_knockback(direction, 15.0 if charged else 3.5)
		qi += 8 if charged else 5
		hit = true
		if charged:
			_spawn_shockwave(enemy.global_position)
		_spawn_effekseer(
			"res://assets/effects/effekseer/ef_parts_hit01.efkefc",
			enemy.global_position + Vector3(0, 1, 0),
			Color(.55, .88, 1.0)
		)
		_spawn_effekseer(
			"res://assets/effects/effekseer/ef_parts_hit01.efkefc",
			global_position + (-global_basis.z * 1.2) + Vector3(0, 1.1, 0),
			Color(.62, .82, 1.0)
		)
		if hud:
			hud.toast(
				(
					("POWER STRIKE • %d damage • Qi +8" % damage)
					if charged
					else "Strike landed • Qi +5"
				)
			)
	else:
		if hud:
			hud.toast("Charged strike missed" if charged else "Blade strike")
	if charged and hit:
		_run_hit_stop()
	if charged and hit:
		_apply_shockwave_physics()


func _spawn_shockwave(at_position: Vector3) -> void:
	_spawn_effekseer(
		"res://assets/effects/effekseer/ef_parts_hit01.efkefc", at_position, Color(.35, .78, 1.0)
	)
	var ring = Node3D.new()
	ring.set_script(preload("res://scripts/combat/shockwave_visual.gd"))
	_effect_parent().add_child(ring)
	ring.global_position = at_position + Vector3(0, .15, 0)


func _apply_shockwave_physics() -> void:
	var center = global_position + (-global_basis.z * 2.0) + Vector3(0, .8, 0)
	for body in get_tree().get_nodes_in_group("shockwave_physics"):
		if (
			body is RigidBody3D
			and is_instance_valid(body)
			and body.global_position.distance_to(center) < 7.0
		):
			var direction = (body.global_position - center).normalized() + Vector3.UP * .35
			body.apply_central_impulse(direction.normalized() * 18.0)
		elif body.has_method("break_apart") and body.global_position.distance_to(center) < 6.5:
			body.break_apart((body.global_position - center).normalized(), 22.0)


func _run_hit_stop() -> void:
	if hit_stop_active:
		return
	hit_stop_active = true
	previous_time_scale = Engine.time_scale
	Engine.time_scale = HIT_STOP_SCALE
	last_hit_stop_frames = 0
	for frame in range(HIT_STOP_FRAMES):
		await get_tree().physics_frame
		last_hit_stop_frames += 1
	Engine.time_scale = previous_time_scale
	hit_stop_active = false


func request_jump() -> void:
	jump_touch_requested = true
	gameplay_trace.record_command(physics_tick, "jump_press")


func dodge(dir: Vector3) -> void:
	if dodge_cd > 0.0 or stamina < 18.0:
		return
	stamina = maxf(0.0, stamina - 18.0)
	dodge_cd = 0.78
	dodge_invulnerability_time = 0.24
	gameplay_trace.record_command(physics_tick, "dodge", {"x": dir.x, "y": dir.y, "z": dir.z})
	dodge_burst_time = 0.18
	var direction := dir if dir.length() > 0.1 else last_move_direction
	var burst := direction.normalized() * 12.5
	velocity.x = burst.x
	velocity.z = burst.z
	if rig_motion and rig_motion.has_method("play_motion"):
		var model_basis := global_basis
		if has_node("MaleFighterRig"):
			model_basis = get_node("MaleFighterRig").global_basis
		var local_dodge := model_basis.inverse() * direction.normalized()
		var dodge_motion := "dodge_forward_01"
		if absf(local_dodge.x) > absf(local_dodge.z):
			dodge_motion = "dodge_right_01" if local_dodge.x > 0.0 else "dodge_left_01"
		elif local_dodge.z > 0.0:
			dodge_motion = "dodge_back_01"
		rig_motion.play_motion(dodge_motion, 1.0, 0.32)
	if hud:
		hud.toast("Dodge")


func take_damage(amount: int) -> void:
	if amount <= 0 or hp <= 0 or dodge_invulnerability_time > 0.0:
		return
	hp = maxi(0, hp - amount)
	gameplay_trace.record_command(physics_tick, "damage_received", {"amount": amount, "hp": hp})
	if rig_motion and rig_motion.has_method("play_motion"):
		rig_motion.play_motion("hit_light_front_01", 0.85, 0.38)
	if hud:
		hud.toast("Hit taken • HP %d" % hp)
	if hp <= 0:
		_respawn()


func _respawn() -> void:
	hp = 100
	stamina = 100.0
	charge_active = false
	charge_frames = 0
	dodge_invulnerability_time = 0.0
	dodge_burst_time = 0.0
	jump_buffer = 0.0
	coyote_timer = 0.0
	velocity = Vector3.ZERO
	global_position = spawn_point
	reset_physics_interpolation()
	if hud:
		hud.toast("You fell • Back at Old Hearth")


func collect_qi_stone() -> void:
	inventory.append("Qi Stone")
	if hud:
		hud.toast("Qi Stone found • You have %d" % inventory.count("Qi Stone"))


func _unhandled_input(event: InputEvent) -> void:
	var viewport_width = get_viewport().get_visible_rect().size.x
	if event is InputEventScreenDrag and camera:
		if event.position.x < viewport_width * 0.43:
			return
		_orbit_camera(event.relative)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_orbit_camera(event.relative)


func _orbit_camera(relative: Vector2) -> void:
	if is_instance_valid(camera_rig) and camera_rig.has_method("orbit"):
		camera_rig.orbit(relative)


func _attach_sword(sk: Skeleton3D) -> void:
	if not sk:
		return
	var id = sk.find_bone("forearm.R")
	if id < 0:
		return
	var grip = BoneAttachment3D.new()
	grip.bone_name = "forearm.R"
	sk.add_child(grip)
	var blade = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(.055, .62, .10)
	blade.mesh = bm
	blade.position = Vector3(.02, -.34, .02)
	var steel = StandardMaterial3D.new()
	steel.albedo_color = Color(.52, .61, .68)
	steel.metallic = .85
	steel.roughness = .22
	blade.material_override = steel
	grip.add_child(blade)
	var guard = MeshInstance3D.new()
	var gm = BoxMesh.new()
	gm.size = Vector3(.25, .045, .10)
	guard.mesh = gm
	guard.position = Vector3(.02, -.05, .02)
	var gold = StandardMaterial3D.new()
	gold.albedo_color = Color(.62, .40, .14)
	gold.metallic = .75
	guard.material_override = gold
	grip.add_child(guard)


func _exit_tree() -> void:
	if hit_stop_active:
		Engine.time_scale = previous_time_scale
