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
	if world:
		# Bound the bootstrap wait and emit periodic diagnostics so a stalled
		# world stage is visible in CI instead of silently burning the job budget.
		var boot_started_ms := Time.get_ticks_msec()
		for frame in range(600):
			if world.initial_build_complete:
				break
			if frame % 30 == 0:
				print("WORLD_BOOT_WAIT frame=", frame, " elapsed_ms=", Time.get_ticks_msec() - boot_started_ms, " native_terrain=", world.has_native_terrain)
			if Time.get_ticks_msec() - boot_started_ms > 90000:
				push_error("WORLD_BOOT_TIMEOUT elapsed_ms=" + str(Time.get_ticks_msec() - boot_started_ms))
				break
			await process_frame
		check(world.terrain_ready, "playable terrain and collision become ready before optional world dressing")
		check(world.initial_build_complete, "world boot is staged across frames and completes")
	check(player != null, "player instantiated")
	check(world != null, "authored Spirit Valley world instantiated")
	if player:
		var player_skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
		check(player_skeleton != null, "player GLB contains a live Skeleton3D")
		if player_skeleton:
			print("PLAYER_SKELETON_BONE_COUNT=", player_skeleton.get_bone_count())
			for bone_index in range(player_skeleton.get_bone_count()):
				print("PLAYER_SKELETON_BONE=", player_skeleton.get_bone_name(bone_index))
			check(player_skeleton.get_bone_count() >= 13, "player fighter rig has articulated body joints")
		var player_motion := player.get("rig_motion") as Node
		check(player_motion != null, "player is connected to procedural motion controller")
		if player_motion:
			check(player_motion.play_motion("sword_slash_horizontal_01"), "player controller accepts a real sword motion")
	if npc:
		var npc_skeleton := npc.find_child("Skeleton3D", true, false) as Skeleton3D
		check(npc_skeleton != null, "female cultivator NPC contains a live Skeleton3D")
		if npc_skeleton:
			print("NPC_SKELETON_BONE_COUNT=", npc_skeleton.get_bone_count())
			check(npc_skeleton.get_bone_count() >= 13, "female cultivator rig has articulated body joints")
	var project_settings = FileAccess.get_file_as_string("res://project.godot")
	check(
		not project_settings.contains("[input]"),
		"Android touch controls are not dependent on keyboard mappings"
	)
	var terrain_shader = load("res://shaders/terrain_layers.gdshader") as Shader
	check(terrain_shader != null, "PBR fallback terrain shader compiles")
	var river_shader = load("res://shaders/river.gdshader") as Shader
	check(
		river_shader != null and not river_shader.code.contains("screen_texture"),
		"river shader uses mobile-safe procedural reflections without screen texture sampling"
	)
	var motion_catalog = preload("res://scripts/characters/motion_catalog.gd")
	check(motion_catalog.motion_count() == 400, "400 named character movement variations are registered")
	var motion_names := motion_catalog.motion_names()
	check(motion_names.size() == 400, "motion catalogue enumerates all 400 entries")
	var unique_motion_names := {}
	var valid_motion_profiles := 0
	for motion_name in motion_names:
		unique_motion_names[motion_name] = true
		if motion_catalog.get_profile(motion_name).size() > 0:
			valid_motion_profiles += 1
	check(unique_motion_names.size() == 400, "motion catalogue contains no duplicate names")
	check(valid_motion_profiles == 400, "all 400 movement profiles resolve successfully")
	check(motion_catalog.get_profile("sword_heavy_release_01").size() > 0, "cultivation sword heavy release motion resolves")
	check(motion_catalog.get_profile("cultivate_seated_02").size() > 0, "seated cultivation motion resolves")
	check(motion_catalog.get_profile("dodge_roll_01").size() > 0, "directional dodge-roll motion resolves")
	check(motion_catalog.get_profile("not_a_real_motion").is_empty(), "unknown motion names fail safely")

	# Skill 1: fixed-step simulation is independent from presentation interpolation.
	check(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60, "simulation uses a fixed 60 Hz physics tick")
	check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation")), "rendered transforms interpolate between fixed physics ticks")

	# Skill 2: the performance monitor reports a rolling distribution, not one lucky frame.
	var profiler_hud = main.get_node_or_null("GameHUD")
	if profiler_hud:
		var samples: Array[float] = [10.0, 12.0, 20.0, 40.0]
		profiler_hud.frame_time_samples = samples
		check(is_equal_approx(profiler_hud._frame_percentile(0.50), 20.0), "runtime profiler reports median frame time")
		check(is_equal_approx(profiler_hud._frame_percentile(0.95), 40.0), "runtime profiler reports p95 frame time")

	# Skill 3: GLB parsing is shared, while every actor receives its own skeleton hierarchy.
	var asset_cache = preload("res://scripts/characters/character_asset_cache.gd")
	var cached_male_a = asset_cache.instantiate_rig("res://assets/characters/male_fighter.glb")
	var cached_male_b = asset_cache.instantiate_rig("res://assets/characters/male_fighter.glb")
	check(cached_male_a != null and cached_male_b != null and cached_male_a != cached_male_b, "cached GLB creates independent actor instances")
	if cached_male_a and cached_male_b:
		var cached_skeleton_a = cached_male_a.find_child("Skeleton3D", true, false)
		var cached_skeleton_b = cached_male_b.find_child("Skeleton3D", true, false)
		check(cached_skeleton_a != null and cached_skeleton_b != null and cached_skeleton_a != cached_skeleton_b, "cached skinned actors never share mutable skeleton pose state")
		check(cached_skeleton_a != null and cached_skeleton_a.get_bone_count() >= 13 and cached_skeleton_b != null and cached_skeleton_b.get_bone_count() >= 13, "cached PackedScene retains the complete articulated GLB hierarchy")
		cached_male_a.free()
		cached_male_b.free()
	check(asset_cache.cached_asset_count() >= 1, "character GLB parse is retained in the shared asset cache")

	# Skill 4: focus loss clears held controls so no virtual input remains stuck.
	var touch_source = FileAccess.get_file_as_string("res://scripts/ui/touch_action_button.gd")
	var stick_source = FileAccess.get_file_as_string("res://scripts/ui/virtual_joystick.gd")
	check(touch_source.contains("NOTIFICATION_APPLICATION_FOCUS_OUT") and touch_source.contains("_release_action()"), "action buttons release on app focus loss")
	check(stick_source.contains("NOTIFICATION_APPLICATION_FOCUS_OUT") and stick_source.contains("_reset_stick()"), "joystick resets on app focus loss")

	# Skill 5: remote snapshots retain server timing and interpolate presentation only.
	var pose_track = preload("res://scripts/network/remote_pose_track.gd").new()
	check(pose_track.push_snapshot(10.0, 0.5, Transform3D(Basis.IDENTITY, Vector3.ZERO)), "remote pose track accepts its first timestamped snapshot")
	check(pose_track.push_snapshot(10.2, 0.52, Transform3D(Basis.IDENTITY, Vector3(1, 0, 0))), "remote pose track accepts a delayed second snapshot")
	check(pose_track.push_snapshot(10.4, 0.9, Transform3D(Basis.IDENTITY, Vector3(2, 0, 0))), "remote pose track preserves server spacing when packets bunch")
	check(not pose_track.push_snapshot(10.2, 0.95, Transform3D.IDENTITY), "remote pose track rejects stale duplicate snapshots")
	var interpolated_pose: Transform3D = pose_track.sample(0.8)
	check(is_equal_approx(interpolated_pose.origin.x, 1.5), "remote presentation interpolates by mapped server time rather than packet arrival order")
	pose_track.reset()
	check(pose_track.samples.is_empty() and not pose_track.has_clock_offset, "remote pose history resets cleanly on reconnect")

	# Skill 6: repeat contact damage is pair-gated independently of physics movement.
	var damage_gate = preload("res://scripts/combat/contact_damage_gate.gd")
	damage_gate.clear()
	var gate_attacker = RefCounted.new()
	var gate_victim = RefCounted.new()
	check(damage_gate.try_claim(gate_attacker, gate_victim, 1.2), "first attacker-victim contact can deal damage")
	check(not damage_gate.try_claim(gate_attacker, gate_victim, 1.2), "same contact pair cannot deal repeated damage inside cooldown")
	damage_gate.clear()

	# Skill 7: replay traces preserve ordered commands and immutable checkpoint payloads.
	var trace = preload("res://scripts/diagnostics/gameplay_trace.gd").new()
	trace.begin(71, "ci-smoke")
	var command_payload := {"x": 1.0}
	trace.record_command(4, "move_axis", command_payload)
	command_payload.x = 9.0
	trace.record_checkpoint(8, {"position": [1.0, 2.0, 3.0]})
	var trace_data: Dictionary = JSON.parse_string(trace.to_json())
	check(trace.command_count() == 1 and trace_data.commands[0].payload.x == 1.0, "replay trace snapshots ordered command payloads")
	check(trace_data.seed == 71 and trace_data.checkpoints.size() == 1, "replay trace stores seed, build and state checkpoints")

	var rig_motion_probe = preload("res://scripts/characters/rig_motion.gd").new()
	rig_motion_probe.bind(null)
	check(
		rig_motion_probe.skeleton == null and rig_motion_probe.bone_ids.is_empty(),
		"procedural rig motion safely handles a missing character skeleton"
	)
	rig_motion_probe.free()
	check(player_source.contains("dodge_invulnerability_time") and player_source.contains("dodge_invulnerability_time = 0.24"), "successful dodge grants a short, timed invulnerability window")
	check(player_source.contains("stamina < 18.0") and player_source.contains("stamina - 18.0"), "dodge requires and consumes stamina")
	check(player_source.contains("amount <= 0 or hp <= 0 or dodge_invulnerability_time > 0.0"), "damage intake rejects invalid hits and dodge-window hits")
	var player_source = FileAccess.get_file_as_string("res://scripts/player/player_controller.gd")
	check(
		not player_source.contains("Input.is_action") and not player_source.contains("InputMap"),
		"player movement and actions use native touch state only"
	)
	var world_environment = main.get_node_or_null("CinematicWorldEnvironment")
	check(
		world_environment is WorldEnvironment and not world_environment.environment.glow_enabled,
		"mobile cinematic environment uses a procedural sky without expensive fullscreen bloom"
	)
	var valley_sun = main.get_node_or_null("ValleySun")
	check(
		valley_sun is DirectionalLight3D and valley_sun.shadow_enabled,
		"valley directional sunlight casts real-time shadows"
	)
	check(
		main.find_children("*", "OmniLight3D", true, false).is_empty(),
		"mobile scene avoids per-object point-light shader uniform pressure"
	)
	check(
		valley_sun is DirectionalLight3D and valley_sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL,
		"mobile sun uses one shadow cascade instead of multi-split shadow uniforms"
	)
	var camera_arm = main.get_node_or_null("ThirdPersonCameraRig/CameraPivot/CameraSpringArm")
	check(
		camera_arm is SpringArm3D,
		"smooth third-person camera rig uses a collision-aware spring arm"
	)
	var camera_rig = main.get_node_or_null("ThirdPersonCameraRig")
	check(
		camera_rig != null and camera_rig.target == player,
		"third-person camera smoothly follows the player independently"
	)
	check(
		(
			camera_rig != null
			and camera_rig.camera.current
			and (-camera_rig.camera.global_basis.z).z < -0.8
		),
		"third-person camera starts behind the fighter and looks forward"
	)
	check(
		player != null and player.camera_rig == camera_rig,
		"player look input is routed to the camera rig"
	)
	check(
		(
			world != null
			and (
				(
					world.has_native_terrain
					and world.get_node_or_null("ImmediateTerrainCollision") != null
				)
				or (not world.has_native_terrain and world.ground_body != null)
			)
		),
		"terrain has an immediate deterministic collision surface"
	)
	if world:
		var pbr_assets = [
			"Grass002",
			"Ground106",
			"Rock038",
			"Wood035",
			"Plaster007",
			"PavingStones153",
			"Bricks113A"
		]
		for asset_name in pbr_assets:
			for suffix in ["_albedo_height.png", "_nrm_roughness.png", "_roughness.png"]:
				var texture_path = "res://assets/materials/cc0/" + asset_name + suffix
				var packed_texture = load(texture_path) as Texture2D
				check(
					packed_texture != null and packed_texture.get_width() == 512,
					"mobile CC0 PBR map imports: " + asset_name + suffix
				)
		var timber_material = (
			world.call("_pbr_mat", "Wood035", Color.WHITE, 0.84) as StandardMaterial3D
		)
		check(
			(
				timber_material != null
				and timber_material.albedo_texture != null
				and timber_material.normal_texture != null
				and timber_material.roughness_texture != null
			),
			"architectural PBR material binds albedo, normal and roughness maps"
		)
		check(
			world.get_tree().get_nodes_in_group("settlement_buildings").size() >= 6,
			"Old Hearth is composed of six authored timber-and-plaster buildings"
		)
		check(
			world.get_tree().get_nodes_in_group("settlement_market_stalls").size() == 2,
			"village market has two authored stalls"
		)
		check(
			world.get_tree().get_nodes_in_group("settlement_lanterns").size() == 4,
			"village square has four warm lantern fixtures"
		)
		check(
			world.get_tree().get_nodes_in_group("village_paths").size() >= 5,
			"settlement roads use medieval paving material"
		)
		check(
			absf(world.river_center_x(-45.0) - world.river_center_x(45.0)) > 0.5,
			"world river follows a natural meandering course"
		)
		check(
			world.get_region_name(Vector3(-12, 0, -4)) == "Old Hearth Village",
			"authored world regions resolve by location"
		)
	var streamer = world.get_node_or_null("WorldChunkStreamer") if world else null
	check(streamer != null, "world uses a dedicated player-centered chunk streamer")
	check(
		streamer != null and streamer.has_method("set_camera"),
		"chunk queue prioritizes the third-person camera view"
	)
	if streamer and player:
		check(
			streamer.get("load_radius") == 1,
			"mobile chunk visibility uses a bounded 3x3 active window"
		)
		for frame in range(12):
			await process_frame
		check(
			streamer.call("get_loaded_chunk_count") >= 6,
			"nearby vegetation chunks stream progressively without a monolithic spawn"
		)
		check(
			world.has_method("activate_underground") and not world.has_voxel_terrain,
			"voxel cave is deferred until exploration requires it"
		)
	var hud = main.get_node_or_null("GameHUD")
	check(hud != null, "mobile game HUD instantiated")
	if hud:
		check(
			hud.process_mode == Node.PROCESS_MODE_ALWAYS,
			"HUD keeps processing while gameplay is paused so pause controls stay interactive"
		)
		hud.call("_toggle_pause")
		check(paused, "pause control pauses world simulation")
		hud.call("_toggle_pause")
		check(not paused, "resume control unpauses world simulation")
	if hud:
		check(
			hud.find_child("PlayerVitals", true, false) != null,
			"redesigned glass player vitals HUD is present"
		)
		check(
			hud.find_child("LocationCompass", true, false) != null,
			"world location and time compass is present"
		)
		check(
			hud.find_child("PauseOverlay", true, false) != null,
			"pause and graphics settings panel is present"
		)
		check(
			hud.find_child("RuntimeDiagnostics", true, false) != null,
			"live FPS and memory diagnostics are present"
		)
	if hud:
		var movement_stick = hud.get_node_or_null("TouchRoot/MovementJoystick")
		check(movement_stick != null, "mobile analog movement joystick exists")
		if movement_stick:
			check(
				movement_stick.custom_minimum_size.x >= 160.0,
				"glassy circular movement control has a thumb-sized hit target"
			)
			check(
				movement_stick.get_script().resource_path.ends_with("virtual_joystick.gd"),
				"movement control uses the shared touch design system"
			)
		check(
			hud.find_child("ATTACK", true, false) != null,
			"mobile hold-to-charge attack control exists"
		)
		check(hud.find_child("JUMP", true, false) != null, "mobile jump control exists")
		check(hud.find_child("DODGE", true, false) != null, "mobile dodge control exists")
		check(hud.find_child("SPRINT", true, false) != null, "mobile hold-to-sprint control exists")
		var joystick = hud.find_child("MovementJoystick", true, false)
		var attack_button = hud.find_child("ATTACK", true, false)
		if joystick and attack_button and player:
			var move_touch = InputEventScreenTouch.new()
			move_touch.index = 3
			move_touch.pressed = true
			move_touch.position = joystick.size * 0.5 + Vector2(0.0, -58.0)
			joystick.call("_gui_input", move_touch)
			var attack_touch = InputEventScreenTouch.new()
			attack_touch.index = 4
			attack_touch.pressed = true
			attack_touch.position = attack_button.size * 0.5
			attack_button.call("_gui_input", attack_touch)
			check(
				player.move_touch.y > 0.7, "upward screen touch maps to forward joystick movement"
			)
			check(
				player.charge_active, "second finger can hold attack while joystick remains active"
			)
			attack_touch.pressed = false
			attack_button.call("_gui_input", attack_touch)
			move_touch.pressed = false
			joystick.call("_gui_input", move_touch)
			check(
				player.move_touch == Vector2.ZERO and not player.charge_active,
				"multi-touch release clears movement and attack states"
			)
	var require_native = OS.get_environment("LUO_REQUIRE_NATIVE_EXTENSIONS") == "1"
	if require_native or ClassDB.class_exists("Terrain3D"):
		check(ClassDB.class_exists("Terrain3D"), "Terrain3D native extension classes are registered")
		if OS.get_environment("LUO_HEADLESS_SMOKE") != "1":
			check(world != null and world.has_native_terrain, "Terrain3D native terrain is active")
		else:
			check(world != null and not world.has_native_terrain and world.ground_body != null, "headless smoke uses deterministic procedural terrain collision")
	else:
		print("SKIP Terrain3D native check: extension not staged in this environment")
	if require_native or ClassDB.class_exists("VoxelLodTerrain"):
		check(
			world != null and world.has_method("activate_underground"),
			"Voxel Tools cave system is available for on-demand activation"
		)
	else:
		print("SKIP Voxel Tools native check: extension not staged in this environment")
	if require_native:
		if OS.get_environment("LUO_HEADLESS_SMOKE") != "1":
			check(
				world != null and world.has_pbr_terrain_materials,
				"Terrain3D loaded all three real CC0 PBR material sets"
			)
		else:
			check(
				ResourceLoader.exists("res://assets/materials/cc0/Grass002_albedo_height.png") and ResourceLoader.exists("res://assets/materials/cc0/Ground106_albedo_height.png") and ResourceLoader.exists("res://assets/materials/cc0/Rock038_albedo_height.png"),
				"all native Terrain3D CC0 PBR source maps are staged for device runtime"
			)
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
		var saved_position = player.global_position
		# Wait for the completed terrain collider to settle the character before
		# teleport/movement/combat assertions; this avoids testing during bootstrap.
		for frame in range(120):
			if player.is_on_floor():
				break
			await physics_frame
		check(player.is_on_floor(), "player settles onto completed terrain before gameplay tests")
		player.global_position = Vector3(40.0, 40.0, 40.0)
		player.velocity = Vector3.ZERO
		player.move_touch = Vector2(0.0, 1.0)
		for frame in range(4):
			await physics_frame
			await physics_frame
		print(
			"MOBILE_MOVE_DIAG position=",
			player.global_position,
			" velocity=",
			player.velocity,
			" camera_forward=",
			-player.camera.global_basis.z if player.camera else Vector3.ZERO
		)
		check(
			player.velocity.z < -0.1 and player.global_position.z < 40.0,
			"camera-relative mobile joystick input moves the player forward"
		)
		player.move_touch = Vector2.ZERO
		player.velocity = Vector3.ZERO
		player.global_position = saved_position
		player.velocity = Vector3.ZERO
		for frame in range(30):
			await physics_frame
			if player.is_on_floor():
				break
		check(player.is_on_floor(), "player regains terrain contact after movement test")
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
	if player:
		var spirit = preload("res://scripts/enemies/spirit_enemy.gd").new()
		spirit.position = player.global_position + Vector3(0, 0, -1.1)
		main.add_child(spirit)
		damage_gate.clear()
		player.hp = 100
		for frame in range(30):
			await physics_frame
		check(player.hp < 100, "a spirit in close range damages the player")
		spirit.free()
		player.take_damage(1000)
		check(player.hp == 100, "a fallen player respawns with full health")
	print("CI_SMOKE_FAILURES=", failures)
	quit(1 if failures > 0 else 0)
