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
	player = preload("res://scripts/player/player_controller.gd").new()
	player.name = "Player"
	player.position = Vector3(0, world.height_at(0, 5) + 0.1, 5)
	add_child(player)
	var pivot = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position.y = 1.55
	player.add_child(pivot)
	var camera_arm = SpringArm3D.new()
	camera_arm.name = "CameraSpringArm"
	camera_arm.spring_length = 6.8
	camera_arm.margin = 0.28
	camera_arm.collision_mask = 1
	camera_arm.position.y = 0.42
	camera_arm.rotation.y = PI
	pivot.add_child(camera_arm)
	var cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.rotation_degrees = Vector3(-13, 180, 0)
	camera_arm.add_child(cam)
	cam.current = true
	player.camera = cam
	world.set_player_camera(cam, player)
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
	_build_recast_navigation()
	player.hud = hud
	player.npc = npc
	player.enemy = enemy


func _build_recast_navigation() -> void:
	var region = NavigationRegion3D.new()
	region.name = "RecastNavigationRegion"
	var nav = NavigationMesh.new()
	nav.agent_radius = .42
	nav.agent_height = 1.85
	nav.agent_max_slope = 42.0
	nav.cell_size = .3
	nav.cell_height = .25
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	region.navigation_mesh = nav
	add_child(region)
	await get_tree().process_frame
	region.bake_navigation_mesh()


func _build_environment() -> void:
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = ProceduralSkyMaterial.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.61, 0.69)
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.55, 0.62, 0.67)
	e.fog_density = 0.006
	env.environment = e
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	world_state = preload("res://scripts/world/living_world_state.gd").new()
	world_state.name = "WorldState"
	add_child(world_state)
	world_state.bind(sun, e)
