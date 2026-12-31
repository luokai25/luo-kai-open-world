extends RefCounted
## Loads the imported GLB scene through ResourceLoader so exported Android builds
## use Godot's remapped .scn resource instead of trying to open a stripped source GLB.
## PackedScene keeps mesh/material resources shared while each actor owns its pose.
static var _packed_scenes: Dictionary = {}


static func instantiate_rig(path: String) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("Character rig asset does not exist: " + path)
		return null
	var cached := _packed_scenes.get(path) as PackedScene
	if cached != null:
		return cached.instantiate() as Node3D
	var imported_scene := ResourceLoader.load(path) as PackedScene
	if imported_scene == null:
		push_error("Character rig did not import as a PackedScene: " + path)
		return null
	_packed_scenes[path] = imported_scene
	return imported_scene.instantiate() as Node3D


static func cached_asset_count() -> int:
	return _packed_scenes.size()


static func clear_cache() -> void:
	_packed_scenes.clear()
