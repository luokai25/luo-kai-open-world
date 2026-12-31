extends RefCounted
## Compact ordered command trace for reproducing gameplay bugs independently of rendering.
var build_id := "dev"
var seed := 1
var commands: Array[Dictionary] = []
var checkpoints: Array[Dictionary] = []


func begin(trace_seed: int, version: String) -> void:
	seed = trace_seed
	build_id = version
	commands.clear()
	checkpoints.clear()


func record_command(tick: int, action: String, payload: Dictionary = {}) -> void:
	commands.append({"tick": tick, "action": action, "payload": payload.duplicate(true)})


func record_checkpoint(tick: int, state: Dictionary) -> void:
	checkpoints.append({"tick": tick, "state": state.duplicate(true)})


func to_json() -> String:
	return JSON.stringify({
		"build": build_id,
		"seed": seed,
		"commands": commands,
		"checkpoints": checkpoints
	})


func command_count() -> int:
	return commands.size()
