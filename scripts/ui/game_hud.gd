extends CanvasLayer

var player: Node
var npc: Node
var world_state: Node
var world: Node3D
var stats: Label
var message: Label
var dialogue_panel: PanelContainer
var dialogue_label: Label
var message_timer := 0.0
var root: Control


func _ready() -> void:
	root = Control.new()
	root.name = "TouchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	_build_status()
	_build_mobile_controls()
	_build_dialogue()


func _build_status() -> void:
	var panel = PanelContainer.new()
	panel.position = Vector2(16, 14)
	panel.custom_minimum_size = Vector2(300, 66)
	root.add_child(panel)
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	panel.add_child(margin)
	var box = VBoxContainer.new()
	margin.add_child(box)
	stats = Label.new()
	stats.add_theme_font_size_override("font_size", 16)
	box.add_child(stats)
	message = Label.new()
	message.add_theme_font_size_override("font_size", 16)
	message.position = Vector2(18, 88)
	root.add_child(message)


func _build_mobile_controls() -> void:
	var stick = Control.new()
	stick.set_script(preload("res://scripts/ui/virtual_joystick.gd"))
	stick.name = "MovementJoystick"
	stick.anchor_left = 0.0
	stick.anchor_top = 1.0
	stick.anchor_right = 0.0
	stick.anchor_bottom = 1.0
	stick.offset_left = 22
	stick.offset_top = -194
	stick.offset_right = 198
	stick.offset_bottom = -18
	root.add_child(stick)
	stick.connect("vector_changed", _on_move_vector)
	_add_action_button(
		"ATTACK", Vector2(-130, -208), Vector2(112, 58), _attack_down, _attack_up, true
	)
	_add_action_button("JUMP", Vector2(-230, -140), Vector2(88, 52), _jump)
	_add_action_button("DODGE", Vector2(-130, -140), Vector2(92, 52), _dodge)
	_add_action_button("QI", Vector2(-330, -76), Vector2(76, 46), _cultivate)
	_add_action_button("INTERACT", Vector2(-230, -76), Vector2(88, 46), _interact)
	_add_action_button(
		"SPRINT", Vector2(-130, -76), Vector2(92, 46), _sprint_down, _sprint_up, true
	)
	var hint = Label.new()
	hint.text = "LEFT STICK · DRAG RIGHT SIDE TO LOOK"
	hint.add_theme_font_size_override("font_size", 11)
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.position = Vector2(-125, -28)
	hint.size = Vector2(250, 22)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)


func _add_action_button(
	label: String,
	pos: Vector2,
	button_size: Vector2,
	down: Callable,
	up := Callable(),
	hold := false
) -> void:
	var button = Control.new()
	button.set_script(preload("res://scripts/ui/touch_action_button.gd"))
	button.name = label
	button.set("caption", label)
	button.size = button_size
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = pos
	root.add_child(button)
	button.connect("action_down", down)
	if hold and up.is_valid():
		button.connect("action_up", up)


func _build_dialogue() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_left = 24
	dialogue_panel.offset_right = -24
	dialogue_panel.offset_top = -112
	dialogue_panel.offset_bottom = -72
	dialogue_panel.visible = false
	root.add_child(dialogue_panel)
	dialogue_label = Label.new()
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.add_theme_font_size_override("font_size", 17)
	dialogue_panel.add_child(dialogue_label)


func bind(p: Node, n: Node) -> void:
	player = p
	npc = n


func _process(delta: float) -> void:
	if player:
		var charge = "  CHARGE %d / 40" % player.charge_frames if player.charge_active else ""
		var region = world.get_region_name(player.global_position) if world else "Greenvale Meadows"
		var weather = world_state.get_status_text() if world_state else "Clear"
		var status = region + "  ·  " + weather
		stats.text = (
			"HP %d / 100    QI %d    BODY %d%s\n%s"
			% [player.hp, player.qi, player.body_power, charge, status]
		)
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
