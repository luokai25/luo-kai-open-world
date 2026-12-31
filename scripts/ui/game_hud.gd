extends CanvasLayer
## Landscape action-game HUD: shared glass surfaces, safe thumb zones and live diagnostics.
const SILVER := Color(0.78, 0.84, 0.90)
const GOLD := Color(0.78, 0.61, 0.34)
const MUTED := Color(0.63, 0.70, 0.77)
var player: Node
var npc: Node
var world_state: Node
var world: Node3D
var root: Control
var hp_fill: ColorRect
var stamina_fill: ColorRect
var qi_fill: ColorRect
var vitals_text: Label
var region_title: Label
var region_subtitle: Label
var toast_label: Label
var toast_timer := 0.0
var refresh_timer := 0.0
var performance_timer := 0.0
var performance_panel: PanelContainer
var performance_label: Label
var pause_overlay: ColorRect
var quality_button: Button
var quality_level := 1
var performance_visible := false
var frame_time_samples: Array[float] = []
var qi_ready_ms := 0


func _ready() -> void:
	# Keep the HUD interactive while the world is paused so Resume remains usable.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_hud")
	root = Control.new()
	root.name = "TouchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	_build_vitals()
	_build_location()
	_build_mobile_controls()
	_build_toast()
	_build_performance_panel()
	_build_pause_menu()


func _glass_style(radius := 18, alpha := 0.70, accent := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.048, alpha)
	style.border_color = GOLD if accent else Color(0.72, 0.80, 0.88, 0.24)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _label(text_value: String, size: int, color: Color, bold := false) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	if bold:
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.45))
		label.add_theme_constant_override("outline_size", 1)
	return label


func _build_vitals() -> void:
	var panel := PanelContainer.new()
	panel.name = "PlayerVitals"
	panel.position = Vector2(22, 18)
	panel.custom_minimum_size = Vector2(286, 96)
	panel.add_theme_stylebox_override("panel", _glass_style(18, 0.76))
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var crest := Control.new()
	crest.custom_minimum_size = Vector2(54, 54)
	crest.draw.connect(_draw_player_crest.bind(crest))
	row.add_child(crest)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 4)
	row.add_child(details)
	var heading := HBoxContainer.new()
	details.add_child(heading)
	heading.add_child(_label("WANDERER", 12, SILVER, true))
	heading.add_spacer(false)
	vitals_text = _label("LV 01   ·   BODY 01", 10, MUTED)
	heading.add_child(vitals_text)
	hp_fill = _add_vital_bar(details, "HP", Color(0.74, 0.30, 0.27))
	stamina_fill = _add_vital_bar(details, "STAMINA", Color(0.76, 0.67, 0.40))
	qi_fill = _add_vital_bar(details, "QI", Color(0.38, 0.67, 0.83))


func _draw_player_crest(crest: Control) -> void:
	var c := crest.size * 0.5
	crest.draw_circle(c, 25.0, Color(0.10, 0.13, 0.16, 0.96))
	crest.draw_arc(c, 25.0, 0.0, TAU, 64, Color(0.76, 0.82, 0.88, 0.66), 1.3, true)
	crest.draw_arc(c, 21.0, -2.2, 0.6, 24, GOLD, 1.5, true)
	var font := ThemeDB.fallback_font
	crest.draw_string(font, c + Vector2(-11, 5), "L", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, SILVER)


func _add_vital_bar(parent: VBoxContainer, title: String, color: Color) -> ColorRect:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 7)
	parent.add_child(line)
	var caption := _label(title, 8, MUTED, true)
	caption.custom_minimum_size.x = 45
	line.add_child(caption)
	var track := Control.new()
	track.custom_minimum_size = Vector2(170, 5)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(track)
	var bg := ColorRect.new()
	bg.color = Color(0.54, 0.60, 0.66, 0.22)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track.add_child(bg)
	var fill := ColorRect.new()
	fill.color = color
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track.add_child(fill)
	return fill


func _set_bar(fill: ColorRect, value: float) -> void:
	if not is_instance_valid(fill) or not is_instance_valid(fill.get_parent()):
		return
	fill.anchor_right = clampf(value, 0.0, 1.0)
	fill.offset_right = 0.0


func _build_location() -> void:
	var panel := PanelContainer.new()
	panel.name = "LocationCompass"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -150
	panel.offset_right = 150
	panel.offset_top = 18
	panel.offset_bottom = 70
	panel.add_theme_stylebox_override("panel", _glass_style(16, 0.58, true))
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	region_title = _label("GREENVALE MEADOWS", 12, SILVER, true)
	region_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(region_title)
	region_subtitle = _label("SPRING  ·  06:30  ·  CLEAR", 9, MUTED)
	region_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(region_subtitle)
	var pause := _make_action(
		"PAUSE", "Ⅱ", Vector2(-78, 18), Vector2(54, 62), _toggle_pause, false, 0.72
	)
	pause.name = "PauseButton"
	var perf := _make_action(
		"PERF", "FPS", Vector2(-142, 18), Vector2(54, 62), _toggle_performance, false, 0.58
	)
	perf.name = "PerformanceButton"


func _build_mobile_controls() -> void:
	var stick := Control.new()
	stick.set_script(preload("res://scripts/ui/virtual_joystick.gd"))
	stick.name = "MovementJoystick"
	stick.anchor_left = 0.0
	stick.anchor_top = 1.0
	stick.anchor_right = 0.0
	stick.anchor_bottom = 1.0
	stick.offset_left = 24
	stick.offset_top = -202
	stick.offset_right = 202
	stick.offset_bottom = -24
	stick.custom_minimum_size = Vector2(178, 178)
	root.add_child(stick)
	stick.vector_changed.connect(_on_move_vector)
	_make_action(
		"ATTACK", "⚔", Vector2(-132, -132), Vector2(112, 112), _attack_down, true, 1.0, _attack_up
	)
	_make_action("JUMP", "↑", Vector2(-214, -202), Vector2(72, 80), _jump, false, 0.82)
	_make_action("DODGE", "↗", Vector2(-214, -104), Vector2(70, 78), _dodge, false, 0.72)
	_make_action(
		"SPRINT", "»", Vector2(-294, -104), Vector2(66, 76), _sprint_down, true, 0.72, _sprint_up
	)
	_make_action("QI", "✦", Vector2(-294, -188), Vector2(62, 70), _cultivate, false, 0.66)
	_make_action("INTERACT", "E", Vector2(-132, -232), Vector2(62, 70), _interact, false, 0.74)
	var hint := _label("DRAG TO ROTATE CAMERA", 8, Color(0.85, 0.90, 0.95, 0.34))
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.position = Vector2(-95, -22)
	hint.size = Vector2(190, 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)


func _make_action(
	caption: String,
	glyph: String,
	pos: Vector2,
	button_size: Vector2,
	down: Callable,
	hold := false,
	opacity := 1.0,
	up := Callable()
) -> Control:
	var button := Control.new()
	button.set_script(preload("res://scripts/ui/touch_action_button.gd"))
	button.name = caption
	button.set("caption", caption)
	button.set("glyph", glyph)
	button.set("opacity", opacity)
	button.custom_minimum_size = button_size
	button.size = button_size
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = pos
	root.add_child(button)
	button.action_down.connect(down)
	if hold and up.is_valid():
		button.action_up.connect(up)
	return button


func _build_toast() -> void:
	var panel := PanelContainer.new()
	panel.name = "CombatFeedback"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -180
	panel.offset_right = 180
	panel.offset_top = -78
	panel.offset_bottom = -42
	panel.add_theme_stylebox_override("panel", _glass_style(12, 0.82, true))
	panel.visible = false
	root.add_child(panel)
	toast_label = _label("", 12, SILVER, true)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.custom_minimum_size.x = 332
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.add_child(toast_label)
	toast_label.set_meta("panel", panel)


func _build_performance_panel() -> void:
	performance_panel = PanelContainer.new()
	performance_panel.name = "RuntimeDiagnostics"
	performance_panel.anchor_left = 1.0
	performance_panel.anchor_right = 1.0
	performance_panel.offset_left = -230
	performance_panel.offset_right = -18
	performance_panel.offset_top = 88
	performance_panel.offset_bottom = 174
	performance_panel.add_theme_stylebox_override("panel", _glass_style(12, 0.88))
	performance_panel.visible = false
	root.add_child(performance_panel)
	performance_label = _label("FPS  --", 10, SILVER)
	performance_panel.add_child(performance_label)


func _build_pause_menu() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.color = Color(0.01, 0.015, 0.02, 0.78)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.visible = false
	root.add_child(pause_overlay)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -170
	panel.offset_right = 170
	panel.offset_top = -142
	panel.offset_bottom = 142
	panel.add_theme_stylebox_override("panel", _glass_style(22, 0.98, true))
	pause_overlay.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := _label("LUO  /  PAUSED", 20, SILVER, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var subtitle := _label("SPIRIT VALLEY", 9, MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	var resume := _menu_button("RESUME EXPLORATION")
	resume.pressed.connect(_toggle_pause)
	box.add_child(resume)
	var quality := _menu_button("GRAPHICS  ·  BALANCED")
	quality.pressed.connect(_cycle_quality)
	box.add_child(quality)
	quality_button = quality
	var diagnostics := _menu_button("PERFORMANCE MONITOR")
	diagnostics.pressed.connect(_toggle_performance)
	box.add_child(diagnostics)


func _menu_button(caption: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 42)
	button.text = caption
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", SILVER)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _glass_style(10, 0.62))
	button.add_theme_stylebox_override("hover", _glass_style(10, 0.86, true))
	button.add_theme_stylebox_override("pressed", _glass_style(10, 0.95, true))
	return button


func bind(p: Node, n: Node) -> void:
	player = p
	npc = n


func _process(delta: float) -> void:
	frame_time_samples.append(delta * 1000.0)
	if frame_time_samples.size() > 180:
		frame_time_samples.pop_front()
	refresh_timer -= delta
	if refresh_timer <= 0.0 and is_instance_valid(player):
		refresh_timer = 0.18
		var region: String = (
			world.get_region_name(player.global_position)
			if is_instance_valid(world)
			else "Greenvale Meadows"
		)
		region_title.text = region.to_upper()
		region_subtitle.text = (
			world_state.get_status_text().to_upper()
			if is_instance_valid(world_state)
			else "SPIRIT VALLEY"
		)
		vitals_text.text = "LV 01   ·   BODY %02d" % player.body_power
		_set_bar(hp_fill, float(player.hp) / 100.0)
		_set_bar(stamina_fill, float(player.stamina) / 100.0)
		_set_bar(qi_fill, 1.0 if player.qi > 0 and player.qi % 100 == 0 else float(player.qi % 100) / 100.0)
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - delta)
		if toast_timer <= 0.0 and toast_label:
			toast_label.get_meta("panel").visible = false
	if performance_visible:
		performance_timer -= delta
		if performance_timer <= 0.0:
			performance_timer = 0.5
			_update_performance()


func _update_performance() -> void:
	var fps := int(Performance.get_monitor(Performance.TIME_FPS))
	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var median_ms := _frame_percentile(0.50)
	var p95_ms := _frame_percentile(0.95)
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var memory_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var chunks := 0
	if is_instance_valid(world) and is_instance_valid(world.chunk_streamer):
		chunks = world.chunk_streamer.call("get_loaded_chunk_count")
	performance_label.text = (
		(
			"FPS  %d    FRAME  %.1f ms (P50 %.1f / P95 %.1f)\n"
			+ "PHYSICS  %.1f ms    DRAWS  %d\n"
			+ "OBJECTS  %d    MEMORY  %.0f MB\n"
			+ "ACTIVE WORLD CHUNKS  %d"
		)
		% [fps, frame_ms, median_ms, p95_ms, physics_ms, draw_calls, objects, memory_mb, chunks]
	)


func _frame_percentile(percentile: float) -> float:
	if frame_time_samples.is_empty():
		return 0.0
	var ordered := frame_time_samples.duplicate()
	ordered.sort()
	var index := clampi(roundi((ordered.size() - 1) * percentile), 0, ordered.size() - 1)
	return ordered[index]


func _toggle_performance() -> void:
	performance_visible = not performance_visible
	performance_panel.visible = performance_visible
	if performance_visible:
		_update_performance()


func _toggle_pause() -> void:
	var next_state := not pause_overlay.visible
	pause_overlay.visible = next_state
	get_tree().paused = next_state


func _cycle_quality() -> void:
	quality_level = (quality_level + 1) % 3
	var names := ["PERFORMANCE", "BALANCED", "QUALITY"]
	quality_button.text = "GRAPHICS  ·  " + names[quality_level]
	if is_instance_valid(world) and world.has_method("set_quality_profile"):
		world.call("set_quality_profile", quality_level)


func _on_move_vector(value: Vector2) -> void:
	if is_instance_valid(player):
		player.move_touch = Vector2(value.x, -value.y)


func toast(value: String) -> void:
	if not is_instance_valid(toast_label):
		return
	toast_label.text = value.to_upper()
	toast_label.get_meta("panel").visible = true
	toast_timer = 2.2


func dialogue(value: String) -> void:
	toast("ELDER SHEN  ·  " + value)
	toast_timer = 6.0


func _attack_down() -> void:
	if is_instance_valid(player):
		player.begin_attack_charge()


func _attack_up() -> void:
	if is_instance_valid(player):
		player.release_attack()


func _dodge() -> void:
	if is_instance_valid(player):
		player.dodge(Vector3.ZERO)


func _jump() -> void:
	if is_instance_valid(player):
		player.request_jump()


func _sprint_down() -> void:
	if is_instance_valid(player):
		player.sprint_touch = true


func _sprint_up() -> void:
	if is_instance_valid(player):
		player.sprint_touch = false


func _interact() -> void:
	if is_instance_valid(player) and is_instance_valid(player.npc):
		player.npc.interact(player)


func _cultivate() -> void:
	if is_instance_valid(player):
		if Time.get_ticks_msec() < qi_ready_ms:
			toast("Meridians recovering")
			return
		qi_ready_ms = Time.get_ticks_msec() + 3000
		player.qi += 10
		toast("QI GATHERED  +10")
