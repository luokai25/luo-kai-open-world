extends RefCounted
## Parses each source GLB once, then creates an independent scene hierarchy per actor.
## Mesh/material resources remain shared through PackedScene; per-actor skeleton poses do not.
static var _packed_scenes: Dictionary = {}


static func instantiate_rig(path: String) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("Character rig asset does not exist: " + path)
		return null
	var cached := _packed_scenes.get(path) as PackedScene
	if cached != null:
		return cached.instantiate() as Node3D
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		push_error("Unable to parse character rig: " + path + " (" + str(error) + ")")
		return null
	var source := document.generate_scene(state) as Node3D
	if source == null:
		push_error("GLB did not generate a Node3D scene: " + path)
		return null
	var packed := PackedScene.new()
	_assign_scene_ownership(source, source)
	var pack_error := packed.pack(source)
	if pack_error != OK:
		source.free()
		push_error("Unable to cache parsed character scene: " + path)
		return null
	_packed_scenes[path] = packed
	var instance := packed.instantiate() as Node3D
	source.free()
	return instance


static func _assign_scene_ownership(node: Node, scene_root: Node) -> void:
	for child in node.get_children():
		child.owner = scene_root
		_assign_scene_ownership(child, scene_root)


static func cached_asset_count() -> int:
	return _packed_scenes.size()


static func clear_cache() -> void:
	_packed_scenes.clear()
