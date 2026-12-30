extends Node3D
## Procedural locomotion layer: momentum lean, counter-swing, grounded gait and run posture.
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


func bind(target: Skeleton3D, female := false) -> void:
	skeleton = target
	is_female = female
	bone_ids.clear()
	if not is_instance_valid(skeleton):
		return
	for bone_name in [
		"hips",
		"spine",
		"chest",
		"upper_arm.L",
		"upper_arm.R",
		"forearm.L",
		"forearm.R",
		"thigh.L",
		"thigh.R",
		"shin.L",
		"shin.R",
		"foot.L",
		"foot.R"
	]:
		bone_ids[bone_name] = skeleton.find_bone(bone_name)


func set_motion(
	speed: float,
	attacking := false,
	velocity_local := Vector3.ZERO,
	on_ground := true,
	sprinting := false
) -> void:
	locomotion = clampf(speed, 0.0, 1.0)
	local_velocity = velocity_local
	if on_ground and not grounded:
		landing_pulse = 1.0
	grounded = on_ground
	running = sprinting and speed > 0.42
	if attacking:
		attack_blend = 1.0


func _process(delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	var horizontal_speed := Vector2(local_velocity.x, local_velocity.z).length()
	var gait_rate := lerpf(2.0, 10.2, locomotion)
	phase += delta * gait_rate
	attack_blend = move_toward(attack_blend, 0.0, delta * 3.0)
	landing_pulse = move_toward(landing_pulse, 0.0, delta * 3.8)
	var speed_blend := smoothstep(0.04, 0.82, locomotion)
	var run_blend := 1.0 if running else 0.0
	var forward_lean := clampf(horizontal_speed / 9.0, 0.0, 1.0) * (0.075 + run_blend * 0.10)
	var lateral_lean := clampf(-local_velocity.x / 9.0, -1.0, 1.0) * 0.12
	lean = move_toward(lean, forward_lean, delta * 2.8)
	var stride := sin(phase) * speed_blend if grounded else 0.0
	var opposite := sin(phase + PI) * speed_blend if grounded else 0.0
	var knee_left := maxf(0.0, -stride) * (0.62 + run_blend * 0.18)
	var knee_right := maxf(0.0, -opposite) * (0.62 + run_blend * 0.18)
	var bob := (
		absf(sin(phase * 2.0)) * (0.035 + run_blend * 0.045) * speed_blend if grounded else 0.0
	)
	var breathe := sin(phase * 0.46) * 0.018
	_pose("hips", Vector3(-lean * 0.22 + landing_pulse * 0.12, 0.0, lateral_lean * 0.30))
	_pose("spine", Vector3(-lean - breathe + bob + landing_pulse * 0.16, 0.0, lateral_lean))
	_pose("chest", Vector3(lean * 0.28, 0.0, -lateral_lean * 0.42))
	_pose("upper_arm.L", Vector3(opposite * 0.54 - run_blend * 0.08, 0.0, -lateral_lean * 0.25))
	_pose(
		"upper_arm.R",
		Vector3(stride * 0.54 - attack_blend * 0.92 - run_blend * 0.08, 0.0, -lateral_lean * 0.25)
	)
	_pose("forearm.L", Vector3(-0.12 - knee_left * 0.18, 0.0, 0.0))
	_pose("forearm.R", Vector3(-0.12 - knee_right * 0.18 - attack_blend * 0.34, 0.0, 0.0))
	_pose("thigh.L", Vector3(-stride * (0.58 + run_blend * 0.20), 0.0, 0.0))
	_pose("thigh.R", Vector3(-opposite * (0.58 + run_blend * 0.20), 0.0, 0.0))
	_pose("shin.L", Vector3(knee_left, 0.0, 0.0))
	_pose("shin.R", Vector3(knee_right, 0.0, 0.0))
	_pose("foot.L", Vector3(-stride * 0.16, 0.0, 0.0))
	_pose("foot.R", Vector3(-opposite * 0.16, 0.0, 0.0))


func _pose(bone_name: String, euler: Vector3) -> void:
	var bone_id: int = bone_ids.get(bone_name, -1)
	if bone_id >= 0:
		skeleton.set_bone_pose_rotation(bone_id, Quaternion.from_euler(euler))
