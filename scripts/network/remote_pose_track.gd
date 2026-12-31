extends RefCounted
## Timestamp-preserving remote pose buffer. Smooths presentation only; never owns authority.
const MAX_SAMPLES := 16
const TELEPORT_DISTANCE := 12.0
var samples: Array[Dictionary] = []
var clock_offset := 0.0
var has_clock_offset := false
var last_server_time := -INF


func push_snapshot(server_time: float, arrival_time: float, pose: Transform3D) -> bool:
	if not is_finite(server_time) or not is_finite(arrival_time):
		return false
	if server_time <= last_server_time:
		return false
	if not has_clock_offset:
		clock_offset = arrival_time - server_time
		has_clock_offset = true
	var mapped_time := server_time + clock_offset
	if not samples.is_empty():
		var previous: Transform3D = samples.back().pose
		if previous.origin.distance_to(pose.origin) > TELEPORT_DISTANCE:
			samples.clear()
	samples.append({"time": mapped_time, "pose": pose})
	last_server_time = server_time
	while samples.size() > MAX_SAMPLES:
		samples.pop_front()
	return true


func sample(playback_time: float) -> Transform3D:
	if samples.is_empty():
		return Transform3D.IDENTITY
	if playback_time <= float(samples[0].time):
		return samples[0].pose
	for index in range(1, samples.size()):
		var before: Dictionary = samples[index - 1]
		var after: Dictionary = samples[index]
		if playback_time <= float(after.time):
			var span := maxf(0.0001, float(after.time) - float(before.time))
			var alpha := clampf((playback_time - float(before.time)) / span, 0.0, 1.0)
			var a: Transform3D = before.pose
			var b: Transform3D = after.pose
			var rotation := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), alpha)
			return Transform3D(Basis(rotation), a.origin.lerp(b.origin, alpha))
	return samples.back().pose


func prune_before(playback_time: float) -> void:
	while samples.size() > 2 and float(samples[1].time) < playback_time:
		samples.pop_front()


func reset() -> void:
	samples.clear()
	clock_offset = 0.0
	has_clock_offset = false
	last_server_time = -INF
