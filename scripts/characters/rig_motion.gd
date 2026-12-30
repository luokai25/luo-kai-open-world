extends Node3D
## Hybrid procedural animation layer for the 14-bone fighter rigs.
## Motion names resolve through MotionCatalog (400 deterministic movement variants).
const MotionCatalog = preload("res://scripts/characters/motion_catalog.gd")
var skeleton: Skeleton3D
var bone_ids: Dictionary = {}
var phase := 0.0
var locomotion := 0.0
var attack_blend := 0.0
var is_female := false
var local_velocity := Vector3.ZERO
var grounded := true
var running := false
var lean := 0.0
var landing_pulse := 0.0
var active_motion := "idle_breathing_01"
var motion_profile: Dictionary = {}
var motion_time := 0.0
var motion_weight := 0.0
var motion_duration := 0.0
var motion_loop := true
var action_strength := 1.0

func bind(target: Skeleton3D, female := false) -> void:
	skeleton = target
	is_female = female
	bone_ids.clear()
	if not is_instance_valid(skeleton):
		return
	for bone_name in [
		"hips", "spine", "chest", "upper_arm.L", "upper_arm.R",
		"forearm.L", "forearm.R", "thigh.L", "thigh.R",
		"shin.L", "shin.R", "foot.L", "foot.R",
		"neck", "head", "shoulder.L", "shoulder.R",
		"hand.L", "hand.R", "toe.L", "toe.R"
	]:
		bone_ids[bone_name] = skeleton.find_bone(bone_name)
	play_motion("idle_breathing_01", 0.25)

func set_motion(speed: float, attacking := false, velocity_local := Vector3.ZERO, on_ground := true, sprinting := false) -> void:
	locomotion = clampf(speed, 0.0, 1.0)
	local_velocity = velocity_local
	if on_ground and not grounded:
		landing_pulse = 1.0
	grounded = on_ground
	running = sprinting and speed > 0.42
	if not motion_loop and motion_time < motion_duration and not attacking:
		return
	if attacking:
		play_motion("sword_slash_horizontal_01", 1.0, 0.42)
	elif not on_ground:
		if velocity_local.y > 0.0:
			play_motion("jump_rising_01", 0.8, 0.35)
		else:
			play_motion("jump_falling_01", 0.8, 0.35)
	elif speed < 0.04:
		if not active_motion.begins_with("idle"):
			play_motion("idle_breathing_01", 0.22)
	elif sprinting:
		if not active_motion.begins_with("run_sprint"):
			play_motion("run_sprint_01", 0.3)
	else:
		if not active_motion.begins_with("walk_forward"):
			play_motion("walk_forward_01", 0.25)

func play_motion(motion_name: String, strength := 1.0, duration_override := -1.0) -> bool:
	var profile := MotionCatalog.get_profile(motion_name)
	if profile.is_empty():
		push_warning("Unknown motion clip: " + motion_name)
		return false
	if active_motion == motion_name and (motion_loop or motion_time < motion_duration):
		return true
	active_motion = motion_name
	motion_profile = profile
	motion_time = 0.0
	motion_weight = 0.0
	action_strength = clampf(strength, 0.0, 1.5)
	motion_duration = duration_override if duration_override > 0.0 else float(profile.duration)
	motion_loop = bool(profile.loop)
	return true

func _process(delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	var horizontal_speed := Vector2(local_velocity.x, local_velocity.z).length()
	var tempo := float(motion_profile.get("tempo", 1.0))
	var amplitude := float(motion_profile.get("amplitude", 1.0))
	var phase_offset := float(motion_profile.get("phase", 0.0))
	phase += delta * lerpf(2.0, 10.2, locomotion) * tempo
	motion_time += delta
	motion_weight = move_toward(motion_weight, 1.0, delta * 5.0)
	attack_blend = move_toward(attack_blend, 0.0, delta * 3.0)
	landing_pulse = move_toward(landing_pulse, 0.0, delta * 3.8)
	if not motion_loop and motion_time >= motion_duration:
		motion_weight = move_toward(motion_weight, 0.0, delta * 7.0)
	var speed_blend := smoothstep(0.04, 0.82, locomotion)
	var run_blend := 1.0 if running else 0.0
	var forward_lean := clampf(horizontal_speed / 9.0, 0.0, 1.0) * (0.075 + run_blend * 0.10)
	var lateral_lean := clampf(-local_velocity.x / 9.0, -1.0, 1.0) * 0.12
	lean = move_toward(lean, forward_lean, delta * 2.8)
	var gait_phase := phase + phase_offset
	var stride := sin(gait_phase) * speed_blend if grounded else 0.0
	var opposite := sin(gait_phase + PI) * speed_blend if grounded else 0.0
	var knee_left := maxf(0.0, -stride) * (0.62 + run_blend * 0.18)
	var knee_right := maxf(0.0, -opposite) * (0.62 + run_blend * 0.18)
	var bob := absf(sin(gait_phase * 2.0)) * (0.035 + run_blend * 0.045) * speed_blend if grounded else 0.0
	var breathe := sin(phase * 0.46) * 0.018
	var pulse := sin(motion_time * TAU / maxf(motion_duration, 0.1)) * motion_weight * action_strength * amplitude
	var family := str(motion_profile.get("family", "idle_breathing"))
	var action := _action_pose(family, pulse, stride, opposite)
	_pose("hips", Vector3(-lean * 0.22 + landing_pulse * 0.12 + action.x, 0.0, lateral_lean * 0.30 + action.z))
	_pose("spine", Vector3(-lean - breathe + bob + landing_pulse * 0.16 + action.y, 0.0, lateral_lean))
	_pose("chest", Vector3(lean * 0.28 - action.y * 0.28, 0.0, -lateral_lean * 0.42))
	_pose("neck", Vector3(-breathe * 0.45 - action.y * 0.12, 0.0, lateral_lean * 0.24))
	_pose("head", Vector3(breathe * 0.3 + sin(phase * 0.19) * 0.012, 0.0, -lateral_lean * 0.12))
	_pose("shoulder.L", Vector3(0.0, 0.0, -lateral_lean * 0.12 + action.y * 0.18))
	_pose("shoulder.R", Vector3(0.0, 0.0, -lateral_lean * 0.12 - action.y * 0.18))
	_pose("upper_arm.L", Vector3(opposite * 0.54 - run_blend * 0.08 + action.y * 0.8, 0.0, -lateral_lean * 0.25))
	_pose("upper_arm.R", Vector3(stride * 0.54 - attack_blend * 0.92 - run_blend * 0.08 - action.y, 0.0, -lateral_lean * 0.25))
	_pose("forearm.L", Vector3(-0.12 - knee_left * 0.18 + absf(action.x) * 0.25, 0.0, 0.0))
	_pose("forearm.R", Vector3(-0.12 - knee_right * 0.18 - attack_blend * 0.34 + absf(action.x) * 0.25, 0.0, 0.0))
	_pose("hand.L", Vector3(-0.08 - opposite * 0.12, 0.0, action.y * 0.18))
	_pose("hand.R", Vector3(-0.08 - stride * 0.12, 0.0, -action.y * 0.18))
	_pose("thigh.L", Vector3(-stride * (0.58 + run_blend * 0.20) + action.x * 0.35, 0.0, 0.0))
	_pose("thigh.R", Vector3(-opposite * (0.58 + run_blend * 0.20) - action.x * 0.35, 0.0, 0.0))
	_pose("shin.L", Vector3(knee_left + maxf(0.0, -action.x) * 0.4, 0.0, 0.0))
	_pose("shin.R", Vector3(knee_right + maxf(0.0, action.x) * 0.4, 0.0, 0.0))
	_pose("foot.L", Vector3(-stride * 0.16 - action.x * 0.15, 0.0, 0.0))
	_pose("foot.R", Vector3(-opposite * 0.16 + action.x * 0.15, 0.0, 0.0))
	_pose("toe.L", Vector3(maxf(0.0, stride) * 0.12, 0.0, 0.0))
	_pose("toe.R", Vector3(maxf(0.0, opposite) * 0.12, 0.0, 0.0))

func _action_pose(family: String, pulse: float, stride: float, opposite: float) -> Vector3:
	var strength := action_strength * float(motion_profile.get("amplitude", 1.0))
	if family.begins_with("sword") or family.begins_with("greatsword") or family.begins_with("two_hand"):
		return Vector3(sin(pulse * 2.0) * 0.34, sin(pulse * 2.0) * 0.82 * strength, cos(pulse) * 0.12)
	if family.begins_with("qi") or family.begins_with("cultivate") or family.begins_with("meditate") or family.begins_with("energy") or family.begins_with("element"):
		return Vector3(sin(pulse) * 0.035, sin(pulse * 0.65) * 0.16 * strength, cos(pulse * 0.7) * 0.05)
	if family.begins_with("hit") or family.begins_with("stagger") or family.begins_with("knockdown"):
		return Vector3(-0.24 * strength, -0.42 * strength, sin(pulse * 2.0) * 0.22)
	if family.begins_with("jump") or family.begins_with("fall") or family.begins_with("dodge") or family.begins_with("vault"):
		return Vector3(sin(pulse * 2.0) * 0.5, -0.16 * strength, sin(pulse) * 0.16)
	if family.begins_with("run") or family.begins_with("walk") or family.begins_with("jog") or family.begins_with("strafe") or family.begins_with("combat_advance"):
		return Vector3((stride - opposite) * 0.08, -0.04, 0.0)
	return Vector3(0.0, sin(pulse * 0.5) * 0.035 * strength, 0.0)

func _pose(bone_name: String, euler: Vector3) -> void:
	var bone_id: int = bone_ids.get(bone_name, -1)
	if bone_id >= 0:
		skeleton.set_bone_pose_rotation(bone_id, Quaternion.from_euler(euler))
