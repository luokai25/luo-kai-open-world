extends SceneTree

func _initialize() -> void:
	var orientation = ProjectSettings.get_setting("display/window/handheld/orientation", -1)
	var viewport_width = ProjectSettings.get_setting("display/window/size/viewport_width", 0)
	var viewport_height = ProjectSettings.get_setting("display/window/size/viewport_height", 0)
	var physics_engine = ProjectSettings.get_setting("physics/3d/physics_engine", "")
	var export_text = FileAccess.get_file_as_string("res://export_presets.cfg")
	assert(orientation == 0, "Handheld orientation must be landscape (SCREEN_LANDSCAPE=0)")
	assert(viewport_width > viewport_height, "Game viewport must be landscape")
	assert(export_text.contains("screen/orientation=0"), "Android export preset must lock landscape")
	assert(physics_engine == "Jolt Physics", "Jolt Physics must be explicitly selected")
	print("LANDSCAPE_CONFIG_OK orientation=", orientation, " viewport=", viewport_width, "x", viewport_height, " physics=", physics_engine)
	quit()
