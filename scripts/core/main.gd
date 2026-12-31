extends Node3D

var world
var player
var hud
var npc
var enemy
var world_state


func _ready() -> void:
	_build_environment()
	world = preload("res://scripts/world/native_world.gd").new()
	world.name = "LivingWorld"
	add_child(world)
	# Construct gameplay nodes immediately so the scene tree is complete while
	# terrain generation runs. Physics stays disabled until collision is ready.
	player = preload("res://scripts/player/player_controller.gd").new()
	player.name = "Player"
	player.position = Vector3(0, world.height_at(0, 5) + 1.6, 5)
	add_child(player)
	player.set_physics_process(false)
	var camera_rig = preload("res://scripts/player/third_person_camera.gd").new()
	camera_rig.name = "ThirdPersonCameraRig"
	add_child(camera_rig)
	camera_rig.bind(player)
	player.camera_rig = camera_rig
	player.camera = camera_rig.camera
	world.set_player_camera(camera_rig.camera, player)
	npc = preload("res://scripts/npcs/living_npc.gd").new()
	npc.name = "ElderShen"
	npc.position = Vector3(-5, world.height_at(-5, -7), -7)
	add_child(npc)
	enemy = preload("res://scripts/enemies/spirit_enemy.gd").new()
	enemy.name = "ForestSpirit"
	enemy.position = Vector3(6, world.height_at(6, -12), -12)
	add_child(enemy)
	hud = preload("res://scripts/ui/game_hud.gd").new()
	hud.name = "GameHUD"
	add_child(hud)
	hud.bind(player, npc)
	hud.world_state = world_state
	hud.world = world
	# Recast is staged for streamed regions; this starter scene has no active
	# NavigationAgent3D users, so avoid baking the full landscape during boot.
	player.hud = hud
	player.npc = npc
	player.enemy = enemy
	# Wait only after the full scene graph is assembled. This prevents the
	# character from falling before collision exists without hiding gameplay
	# nodes from scene-level observers and startup diagnostics.
	while not world.terrain_ready:
		await get_tree().process_frame
	player.set_physics_process(true)
	print("GAMEPLAY_READY player_physics_enabled=true")


func _build_environment() -> void:
	var world_environment = WorldEnvironment.new()
	world_environment.name = "CinematicWorldEnvironment"
	var environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.20, 0.31, 0.43)
	sky_material.sky_horizon_color = Color(0.72, 0.66, 0.55)
	sky_material.ground_bottom_color = Color(0.12, 0.16, 0.15)
	sky_material.ground_horizon_color = Color(0.43, 0.48, 0.42)
	sky_material.sun_angle_max = 14.0
	sky_material.energy_multiplier = 0.92
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_energy_multiplier = 0.9
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.78
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.05
	environment.tonemap_white = 6.0
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.02
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.06
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.60, 0.64, 0.62)
	environment.fog_density = 0.0027
	environment.fog_sky_affect = 0.16
	environment.fog_depth_begin = 30.0
	environment.fog_depth_end = 145.0
	# Restrained bloom catches lantern glass and sunlit water without washing out the scene.
	environment.glow_enabled = false
	environment.glow_intensity = 0.32
	environment.glow_strength = 0.55
	environment.glow_bloom = 0.045
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	world_environment.environment = environment
	add_child(world_environment)
	var sun = DirectionalLight3D.new()
	sun.name = "ValleySun"
	sun.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_max_distance = 48.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_angular_distance = 0.7
	add_child(sun)
	world_state = preload("res://scripts/world/living_world_state.gd").new()
	world_state.name = "WorldState"
	add_child(world_state)
	world_state.bind(sun, environment)
