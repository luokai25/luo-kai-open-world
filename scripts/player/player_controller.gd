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
var hud: Node
var npc: Node3D
var enemy: Node3D
var qi := 0
var body_power := 1
var hp := 100
var attack_cd := 0.0
var dodge_cd := 0.0
var inventory: Array[String] = ["Worn Sword", "Qi Stone"]
var rig_motion: Node
var move_touch := Vector2.ZERO
var charge_active := false
var charge_frames := 0
var last_charge_frames := 0
var last_hit_stop_frames := 0
var hit_stop_active := false
var previous_time_scale := 1.0
var jump_buffer := 0.0
var coyote_timer := 0.0
var dodge_burst_time := 0.0
var last_move_direction := Vector3.FORWARD


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.32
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
	for action in [
		"move_forward",
		"move_back",
		"move_left",
		"move_right",
		"attack",
		"dodge",
		"jump",
		"sprint",
		"interact",
		"cultivate"
	]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var model = _load_rigged("res://assets/characters/male_fighter.glb")
	if model:
		model.name = "MaleFighterRig"
		model.rotation.y = PI
		add_child(model)
		var sk = model.find_child("Skeleton3D", true, false) as Skeleton3D
		rig_motion = preload("res://scripts/characters/rig_motion.gd").new()
		add_child(rig_motion)
		rig_motion.bind(sk, false)
		_attach_sword(sk)
	_bind_key("move_forward", KEY_W)
	_bind_key("move_forward", KEY_UP)
	_bind_key("move_back", KEY_S)
	_bind_key("move_back", KEY_DOWN)
	_bind_key("move_left", KEY_A)
	_bind_key("move_left", KEY_LEFT)
	_bind_key("move_right", KEY_D)
	_bind_key("move_right", KEY_RIGHT)
	_bind_key("attack", KEY_J)
	_bind_key("dodge", KEY_K)
	_bind_key("jump", KEY_SPACE)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("interact", KEY_E)
	_bind_key("cultivate", KEY_C)


func _load_rigged(path: String) -> Node3D:
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_file(path, state)
	if err != OK:
		push_error("Unable to load rigged character: " + path)
		return Node3D.new()
	return doc.generate_scene(state)


func _bind_key(action: String, code: int) -> void:
	var ev = InputEventKey.new()
	ev.physical_keycode = code
	InputMap.action_add_event(action, ev)


func _physics_process(delta: float) -> void:
	attack_cd = maxf(0, attack_cd - delta)
	dodge_cd = maxf(0, dodge_cd - delta)
	if Input.is_action_just_pressed("attack"):
		begin_attack_charge()
	if charge_active:
		charge_frames += 1
		if charge_frames >= FULL_CHARGE_FRAMES:
			release_attack(true)
	if Input.is_action_just_released("attack"):
		release_attack()
	var input = (
		Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
		)
		+ move_touch
	)
	input = input.limit_length(1.0)
	var basis = camera.global_basis if camera else global_basis
	var forward = -basis.z
	forward.y = 0
	forward = forward.normalized()
	var right = basis.x
	right.y = 0
	right = right.normalized()
	var dir = (right * input.x + forward * input.y).normalized()
	var speed = sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	if dir.length_squared() > 0.01:
		last_move_direction = dir
	var target_velocity = dir * speed
	var horizontal = Vector3(velocity.x, 0.0, velocity.z)
	var acceleration = ground_acceleration if is_on_floor() else air_acceleration
	if dir.length_squared() < 0.01 and is_on_floor():
		acceleration = ground_deceleration
	horizontal = horizontal.move_toward(target_velocity, acceleration * delta)
	if dodge_burst_time > 0.0:
		dodge_burst_time = maxf(0.0, dodge_burst_time - delta)
	else:
		velocity.x = horizontal.x
		velocity.z = horizontal.z
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump"):
		jump_buffer = jump_buffer_time
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)
	if jump_buffer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_velocity
		jump_buffer = 0.0
		coyote_timer = 0.0
	if dir.length() > .1 and has_node("MaleFighterRig"):
		$MaleFighterRig.rotation.y = lerp_angle(
			$MaleFighterRig.rotation.y, atan2(dir.x, dir.z), delta * 10.0
		)
	if rig_motion:
		rig_motion.set_motion(Vector2(velocity.x, velocity.z).length() / sprint_speed)
	if Input.is_action_just_pressed("dodge"):
		dodge(dir)
	if Input.is_action_just_pressed("interact") and npc:
		npc.interact(self)
	if Input.is_action_just_pressed("cultivate"):
		qi += 10
		if hud:
			hud.toast("Qi gathered +10")
	move_and_slide()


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
	charge_active = false
	charge_frames = 0
	_perform_attack(charged, frames)


func attack() -> void:
	# Compatibility entry point for scripted/light attacks.
	_perform_attack(false, 0)


func _perform_attack(charged: bool, _held_frames: int) -> void:
	if attack_cd > 0:
		return
	attack_cd = .72 if charged else .52
	if rig_motion:
		rig_motion.set_motion(0.0, true)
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


func dodge(dir: Vector3) -> void:
	if dodge_cd > 0.0:
		return
	dodge_cd = 0.78
	dodge_burst_time = 0.18
	var direction := dir if dir.length() > 0.1 else last_move_direction
	var burst := direction.normalized() * 12.5
	velocity.x = burst.x
	velocity.z = burst.z
	if hud:
		hud.toast("Dodge")


func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	if hud:
		hud.toast("Hit taken • HP %d" % hp)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and camera:
		# The left side is reserved for the movement stick; the right side orbits.
		if event.position.x < get_viewport().get_visible_rect().size.x * 0.42:
			return
		var pivot = camera.get_parent()
		if pivot is Node3D:
			pivot.rotate_y(-event.relative.x * 0.0045)
			pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * 0.0035, -0.62, 0.22)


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
