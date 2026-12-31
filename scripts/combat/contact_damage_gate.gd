extends RefCounted
## Pair-scoped damage cooldown. Collision resolution may continue while repeat damage is gated.
static var _last_hit_ms: Dictionary = {}


static func try_claim(attacker: Object, victim: Object, cooldown_seconds: float) -> bool:
	if not is_instance_valid(attacker) or not is_instance_valid(victim):
		return false
	var key := "%d:%d" % [attacker.get_instance_id(), victim.get_instance_id()]
	var now := Time.get_ticks_msec()
	var cooldown_ms := maxi(0, roundi(cooldown_seconds * 1000.0))
	if _last_hit_ms.has(key) and now - int(_last_hit_ms[key]) < cooldown_ms:
		return false
	_last_hit_ms[key] = now
	if _last_hit_ms.size() > 128:
		for old_key in _last_hit_ms.keys():
			if now - int(_last_hit_ms[old_key]) > 10000:
				_last_hit_ms.erase(old_key)
	return true


static func clear() -> void:
	_last_hit_ms.clear()
