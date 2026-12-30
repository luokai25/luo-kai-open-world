extends CanvasLayer
var player: Node
var npc: Node
var world_state: Node
var world: Node3D
var stats: Label
var health_bar: ColorRect
var message: Label
var dialogue_panel: PanelContainer
var dialogue_label: Label
var message_timer := 0.0
var root: Control
var status_refresh := 0.0


func _ready() -> void:
	add_to_group("game_hud")
	root = Control.new()
	root.name = "TouchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	_build_status()
	_build_mobile_controls()
	_build_dialogue()


func _glass_style(radius := 14, alpha := 0.54) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.048, alpha)
	style.border_color = Color(0.72, 0.80, 0.88, 0.24)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _build_status() -> void:
	var panel := PanelContainer.new()
	panel.name = "PlayerStatusGlass"
	panel.position = Vector2(18, 16)
	panel.custom_minimum_size = Vector2(260, 68)
	panel.add_theme_stylebox_override("panel", _glass_style(13, 0.48))
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	stats = Label.new()
	stats.add_theme_font_size_override("font_size", 13)
	stats.add_theme_color_override("font_color", Color(0.91, 0.94, 0.97))
	box.add_child(stats)
	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(230, 5)
	track.color = Color(0.45, 0.49, 0.54, 0.48)
	box.add_child(track)
	health_bar = ColorRect.new()
	health_bar.color = Color(0.72, 0.82, 0.88, 0.95)
	health_bar.size = Vector2(230, 5)
	track.add_child(health_bar)
	message = Label.new()
	message.anchor_left = 0.5
	message.anchor_right = 0.5
	message.anchor_top = 0.0
	message.anchor_bottom = 0.0
	message.position = Vector2(-190, 96)
	message.size = Vector2(380, 34)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 14)
	message.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	root.add_child(message)


func _build_mobile_controls() -> void:
	var stick := Control.new()
	stick.set_script(preload("res://scripts/ui/virtual_joystick.gd"))
	stick.name = "MovementJoystick"
	stick.anchor_left = 0.0
	stick.anchor_top = 1.0
	stick.anchor_right = 0.0
	stick.anchor_bottom = 1.0
	stick.offset_left = 24
	stick.offset_top = -190
	stick.offset_right = 192
	stick.offset_bottom = -22
	root.add_child(stick)
	stick.vector_changed.connect(_on_move_vector)
	_add_action_button(
		"ATTACK", "A", Vector2(-108, -116), Vector2(76, 76), _attack_down, _attack_up, true
	)
	_add_action_button("JUMP", "↑", Vector2(-184, -188), Vector2(60, 60), _jump)
	_add_action_button("DODGE", "↗", Vector2(-184, -112), Vector2(60, 60), _dodge)
	_add_action_button(
		"SPRINT", "»", Vector2(-258, -112), Vector2(54, 54), _sprint_down, _sprint_up, true
	)
	_add_action_button("QI", "✦", Vector2(-258, -48), Vector2(48, 48), _cultivate)
	_add_action_button("INTERACT", "E", Vector2(-108, -202), Vector2(54, 54), _interact)
	var hint := Label.new()
	hint.text = "DRAG TO LOOK"
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.position = Vector2(40, -27)
	hint.size = Vector2(150, 18)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98, 0.34))
	root.add_child(hint)


func _add_action_button(
	label: String,
	glyph: String,
	pos: Vector2,
	button_size: Vector2,
	down: Callable,
	up := Callable(),
	hold := false
) -> void:
	var button := Control.new()
	button.set_script(preload("res://scripts/ui/touch_action_button.gd"))
	button.name = label
	button.set("caption", label)
	button.set("glyph", glyph)
	button.size = button_size + Vector2(0, 14)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = pos
	root.add_child(button)
	button.action_down.connect(down)
	if hold and up.is_valid():
		button.action_up.connect(up)


func _build_dialogue() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_left = 24
	dialogue_panel.offset_right = -24
	dialogue_panel.offset_top = -116
	dialogue_panel.offset_bottom = -66
	dialogue_panel.visible = false
	dialogue_panel.add_theme_stylebox_override("panel", _glass_style(16, 0.88))
	root.add_child(dialogue_panel)
	dialogue_label = Label.new()
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.add_theme_font_size_override("font_size", 15)
	dialogue_label.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	dialogue_panel.add_child(dialogue_label)


func bind(p: Node, n: Node) -> void:
	player = p
	npc = n


func _process(delta: float) -> void:
	status_refresh -= delta
	if status_refresh <= 0.0 and player:
		status_refresh = 0.20
		var region: String = (
			world.get_region_name(player.global_position) if world else "Greenvale Meadows"
		)
		var weather: String = world_state.get_status_text() if world_state else "Clear"
		var charge := (
			"   CHARGE %d%%" % int(float(player.charge_frames) / 40.0 * 100.0)
			if player.charge_active
			else ""
		)
		stats.text = (
			"HP %d   ·   QI %d   ·   BODY %d%s\n%s  ·  %s"
			% [player.hp, player.qi, player.body_power, charge, region, weather]
		)
		if health_bar:
			health_bar.size.x = 230.0 * clampf(float(player.hp) / 100.0, 0.0, 1.0)
	message_timer = maxf(0.0, message_timer - delta)
	if message_timer <= 0.0:
		message.text = ""


func _on_move_vector(value: Vector2) -> void:
	if player:
		player.move_touch = Vector2(value.x, -value.y)


func toast(value: String) -> void:
	message.text = value
	message_timer = 2.5


func dialogue(value: String) -> void:
	dialogue_label.text = value
	dialogue_panel.visible = true


func _attack_down() -> void:
	if player:
		player.begin_attack_charge()


func _attack_up() -> void:
	if player:
		player.release_attack()


func _dodge() -> void:
	if player:
		player.dodge(Vector3.ZERO)


func _jump() -> void:
	if player:
		player.request_jump()


func _sprint_down() -> void:
	if player:
		player.sprint_touch = true


func _sprint_up() -> void:
	if player:
		player.sprint_touch = false


func _interact() -> void:
	if player and player.npc:
		player.npc.interact(player)


func _cultivate() -> void:
	if player:
		player.qi += 10
		toast("Qi gathered +10")
