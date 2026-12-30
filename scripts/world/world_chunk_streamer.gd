extends Node
## Player-centered streamer; one visual chunk is built per frame.
@export var chunk_size := 48.0
@export var load_radius := 1
@export var unload_radius := 2
@export var refresh_interval := 0.25
var world: Node3D
var player: Node3D
var camera: Camera3D
var loaded: Dictionary = {}
var pending: Array[Vector2i] = []
var desired: Dictionary = {}
var refresh_timer := 0.0
var chunks_built := 0
var chunks_unloaded := 0


func configure(owner_world: Node3D) -> void:
	world = owner_world


func set_player(target: Node3D) -> void:
	player = target
	refresh_timer = 0.0


func set_camera(target: Camera3D) -> void:
	camera = target
	refresh_timer = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(world):
		return
	refresh_timer -= delta
	if refresh_timer <= 0.0:
		refresh_timer = refresh_interval
		_refresh_window()
	if pending.is_empty():
		return
	var coord: Vector2i = pending.pop_front()
	if not desired.has(coord) or loaded.has(coord):
		return
	var chunk: Node3D = world.call("build_stream_chunk", coord, chunk_size)
	if is_instance_valid(chunk):
		add_child(chunk)
		loaded[coord] = chunk
		chunks_built += 1


func _refresh_window() -> void:
	var center := Vector2i(
		floori(player.global_position.x / chunk_size), floori(player.global_position.z / chunk_size)
	)
	desired.clear()
	for z in range(-load_radius, load_radius + 1):
		for x in range(-load_radius, load_radius + 1):
			var coord := center + Vector2i(x, z)
			desired[coord] = true
			if not loaded.has(coord) and not pending.has(coord):
				pending.append(coord)
	for coord in loaded.keys():
		var offset: Vector2i = coord - center
		if absi(offset.x) > unload_radius or absi(offset.y) > unload_radius:
			var chunk: Node3D = loaded[coord]
			loaded.erase(coord)
			chunk.queue_free()
			chunks_unloaded += 1
	var retained: Array[Vector2i] = []
	for coord in pending:
		if desired.has(coord):
			retained.append(coord)
	pending = retained
	var forward := Vector2(0.0, -1.0)
	if is_instance_valid(camera):
		var camera_forward := -camera.global_basis.z
		forward = Vector2(camera_forward.x, camera_forward.z).normalized()
	var priorities: Dictionary = {}
	for coord in pending:
		var chunk_center := Vector2(
			(float(coord.x) + 0.5) * chunk_size, (float(coord.y) + 0.5) * chunk_size
		)
		var to_chunk := chunk_center - Vector2(player.global_position.x, player.global_position.z)
		var view_alignment := to_chunk.normalized().dot(forward)
		priorities[coord] = to_chunk.length() - view_alignment * 22.0
	pending.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool: return priorities[a] < priorities[b]
	)


func get_loaded_chunk_count() -> int:
	return loaded.size()


func invalidate_all() -> void:
	for chunk in loaded.values():
		if is_instance_valid(chunk):
			chunk.queue_free()
	loaded.clear()
	pending.clear()
	refresh_timer = 0.0
