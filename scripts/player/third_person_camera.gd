extends Node3D
## Smooth, collision-aware third-person camera for landscape mobile play.
@export var follow_smoothing := 10.0
@export var camera_distance := 5.8
@export var look_sensitivity := 0.0042
@export var minimum_pitch := -0.58
@export var maximum_pitch := 0.24
var target: Node3D
var pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.12
var initialized := false


func _ready() -> void:
	pivot = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position.y = 1.58
	add_child(pivot)
	spring_arm = SpringArm3D.new()
	spring_arm.name = "CameraSpringArm"
	spring_arm.spring_length = camera_distance
	spring_arm.rotation.y = PI
	spring_arm.margin = 0.24
	spring_arm.collision_mask = 1
	pivot.add_child(spring_arm)
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.rotation.y = PI
	camera.fov = 68.0
	spring_arm.add_child(camera)
	camera.current = true
	pivot.rotation = Vector3(pitch, yaw, 0.0)


func bind(follow_target: Node3D) -> void:
	target = follow_target
	if is_instance_valid(target):
		spring_arm.add_excluded_object(target.get_rid())
		global_position = target.global_position
		initialized = true


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var desired := target.global_position
	if not initialized:
		global_position = desired
		initialized = true
	else:
		global_position = global_position.lerp(desired, 1.0 - exp(-follow_smoothing * delta))
	pivot.rotation = Vector3(pitch, yaw, 0.0)


func orbit(screen_delta: Vector2) -> void:
	yaw += screen_delta.x * look_sensitivity
	pitch = clampf(pitch - screen_delta.y * look_sensitivity * 0.78, minimum_pitch, maximum_pitch)


func set_zoom(distance: float) -> void:
	camera_distance = clampf(distance, 3.4, 8.0)
	spring_arm.spring_length = camera_distance
