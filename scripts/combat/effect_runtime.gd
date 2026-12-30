class_name EffekseerRuntime
extends RefCounted


## Thin bridge to the official EffekseerForGodot4 runtime.
## Falls back safely when the extension is absent.
static func spawn(
	parent: Node, effect_path: String, at: Vector3, tint: Color = Color.WHITE, speed: float = 1.0
) -> Node:
	if not ClassDB.class_exists("EffekseerEmitter3D"):
		return null
	if not ResourceLoader.exists(effect_path):
		return null
	var effect = load(effect_path)
	if effect == null:
		return null
	var emitter = ClassDB.instantiate("EffekseerEmitter3D")
	if emitter == null:
		return null
	emitter.set("effect", effect)
	emitter.set("autoplay", false)
	emitter.set("autofree", true)
	emitter.set("color", tint)
	emitter.set("speed", speed)
	parent.add_child(emitter)
	emitter.global_position = at
	emitter.call("play")
	return emitter
