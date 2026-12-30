extends SceneTree
var failures := 0


func _initialize() -> void:
	_load_native_extensions()
	call_deferred("run_tests")


func _load_native_extensions() -> void:
	for extension_path in [
		"res://addons/terrain_3d/terrain.gdextension",
		"res://addons/zylann.voxel/voxel.gdextension",
		"res://addons/effekseer/effekseer.gdextension"
	]:
		if FileAccess.file_exists(extension_path):
			var status = GDExtensionManager.load_extension(extension_path)
			print("NATIVE_EXTENSION_LOAD path=", extension_path, " status=", status)
		else:
			print("NATIVE_EXTENSION_NOT_STAGED path=", extension_path)


func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)


func run_tests() -> void:
	var packed = load("res://scenes/Main.tscn") as PackedScene
	check(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var main = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame
	var player = main.get_node_or_null("Player")
	var world = main.get_node_or_null("LivingWorld")
	var npc = main.get_node_or_null("ElderShen")
	var enemy = main.get_node_or_null("ForestSpirit")
	var state = main.get_node_or_null("WorldState")
	check(player != null, "player instantiated")
	check(world != null, "procedural world instantiated")
	var require_native = OS.get_environment("LUO_REQUIRE_NATIVE_EXTENSIONS") == "1"
	if require_native or ClassDB.class_exists("Terrain3D"):
		check(world != null and world.has_native_terrain, "Terrain3D native terrain is active")
	else:
		print("SKIP Terrain3D native check: extension not staged in this environment")
	if require_native or ClassDB.class_exists("VoxelLodTerrain"):
		check(world != null and world.has_voxel_terrain, "Voxel Tools underground volume is active")
	else:
		print("SKIP Voxel Tools native check: extension not staged in this environment")
	if require_native:
		check(Engine.has_singleton("EffekseerSystem"), "Effekseer runtime singleton is active")
		check(
			ClassDB.class_exists("EffekseerEmitter3D"), "Effekseer 3D emitter class is registered"
		)
		check(
			FileAccess.file_exists("res://assets/effects/effekseer/ef_parts_hit01.efkefc"),
			"combat Effekseer source resource is staged"
		)
	check(npc != null, "NPC instantiated")
	check(enemy != null, "enemy instantiated")
	check(state != null and state.get_status_text() != "", "living world clock and weather state")
	var psk = player.find_child("Skeleton3D", true, false) if player else null
	var nsk = npc.find_child("Skeleton3D", true, false) if npc else null
	check(psk != null and psk.get_bone_count() == 14, "male fighter has 14-bone skin")
	check(nsk != null and nsk.get_bone_count() == 14, "female fighter has 14-bone skin")
	if player:
		check(
			player.ground_acceleration > player.air_acceleration,
			"ground control is more responsive than air steering"
		)
		check(
			player.jump_buffer_time > 0.0 and player.coyote_time > 0.0,
			"jump buffer and coyote-time assists are enabled"
		)
		player.velocity = Vector3.ZERO
		player.dodge(Vector3.FORWARD)
		check(
			player.dodge_burst_time > 0.0 and player.velocity.z < -10.0,
			"dodge produces a short directional burst"
		)
	if player and enemy:
		# Align the test with a completed physics tick so exactly 40 subsequent
		# physics ticks are observed by both the test and the player's charge loop.
		await physics_frame
		enemy.set_physics_process(false)
		player.enemy = enemy
		player.attack_cd = 0.0
		enemy.global_position = player.global_position + Vector3(0, 0, -2)
		enemy.hp = 100  # Keep the test target alive after the 48-damage charged strike.
		var before = enemy.hp
		player.begin_attack_charge()
		for frame in range(39):
			await physics_frame
		await physics_frame
		print(
			"COMBAT_DIAG charge_active=",
			player.charge_active,
			" charge_frames=",
			player.charge_frames,
			" last_charge_frames=",
			player.last_charge_frames,
			" enemy_hp=",
			enemy.hp,
			" player_enemy_valid=",
			is_instance_valid(player.enemy),
			" hit_stop=",
			player.hit_stop_active,
			" time_scale=",
			Engine.time_scale
		)
		check(player.is_on_floor(), "player remains grounded on terrain during charge")
		check(
			not player.charge_active and player.last_charge_frames == 40,
			"charged attack releases at exactly 40 physics frames"
		)
		check(enemy.hp < before - 12, "charged sword hit applies powered damage")
		check(enemy.knockback_velocity.length() > 0.0, "charged shockwave applies enemy knockback")
		check(enemy.velocity.y > 0.0, "charged knockback includes a vertical launch impulse")
		check(
			player.hit_stop_active or Engine.time_scale < 1.0,
			"charged hit starts ten-frame hit-stop"
		)
		for frame in range(12):
			await physics_frame
		check(player.last_hit_stop_frames == 10, "hit-stop lasts exactly ten physics frames")
		check(is_equal_approx(Engine.time_scale, 1.0), "hit-stop restores global time scale")
		enemy.take_damage(1000)
		check(enemy.dead, "lethal damage enters the enemy death state")
		check(not enemy.is_in_group("enemies"), "defeated enemy leaves the active enemy group")
		var props = get_nodes_in_group("breakable_props")
		if props.size() > 0:
			props[0].break_apart(Vector3(0, 0, -1), 20.0)
		await process_frame
		check(
			get_nodes_in_group("physics_fragments").size() >= 1,
			"breakable props create physical debris"
		)
	if player and npc:
		player.inventory.append("Qi Stone")
		player.inventory.append("Qi Stone")
		player.npc = npc
		npc.interact(player)
		npc.interact(player)
		check(npc.completed, "NPC request completes and rewards player")
	print("CI_SMOKE_FAILURES=", failures)
	quit(1 if failures > 0 else 0)
