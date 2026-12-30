extends Node3D
## Lightweight procedural skeletal motion for mobile: idle breathing, walk gait, and strike recoil.
var skeleton: Skeleton3D
var phase := 0.0
var locomotion := 0.0
var attack_blend := 0.0
var is_female := false
func bind(target: Skeleton3D, female := false) -> void:
	skeleton=target; is_female=female
func set_motion(speed: float, attacking := false) -> void:
	locomotion=clampf(speed,0.0,1.0); if attacking: attack_blend=1.0
func _process(delta: float) -> void:
	if not skeleton: return
	phase+=delta*(2.0+locomotion*9.0); attack_blend=move_toward(attack_blend,0.0,delta*3.2)
	var swing=sin(phase)*locomotion*.62; var breathe=sin(phase*.48)*.025
	_pose("spine",Vector3(breathe,0,0)); _pose("chest",Vector3(-breathe*.5,0,0))
	_pose("upper_arm.L",Vector3(swing*.55,0,0)); _pose("upper_arm.R",Vector3(-swing*.55-attack_blend*.95,0,0))
	_pose("forearm.L",Vector3(-absf(swing)*.28,0,0)); _pose("forearm.R",Vector3(-attack_blend*.35,0,0))
	_pose("thigh.L",Vector3(-swing,0,0)); _pose("thigh.R",Vector3(swing,0,0))
	_pose("shin.L",Vector3(maxf(0,swing)*.65,0,0)); _pose("shin.R",Vector3(maxf(0,-swing)*.65,0,0))
func _pose(name: String, euler: Vector3) -> void:
	var id=skeleton.find_bone(name); if id>=0: skeleton.set_bone_pose_rotation(id,Quaternion.from_euler(euler))
