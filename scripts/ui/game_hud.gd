extends CanvasLayer
var player: Node
var npc: Node
var world_state: Node
var stats: Label
var message: Label
var dialogue_panel: PanelContainer
var dialogue_label: Label
var message_timer := 0.0
func _ready() -> void:
	add_to_group("game_hud"); var root=Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	var panel=PanelContainer.new(); panel.position=Vector2(18,16); panel.custom_minimum_size=Vector2(360,94); root.add_child(panel)
	var vb=VBoxContainer.new(); panel.add_child(vb); stats=Label.new(); stats.add_theme_font_size_override("font_size",18); vb.add_child(stats)
	message=Label.new(); message.position=Vector2(20,120); message.add_theme_font_size_override("font_size",18); root.add_child(message)
	dialogue_panel=PanelContainer.new(); dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); dialogue_panel.offset_left=20; dialogue_panel.offset_right=-20; dialogue_panel.offset_top=-145; dialogue_panel.offset_bottom=-78; dialogue_panel.visible=false; root.add_child(dialogue_panel)
	dialogue_label=Label.new(); dialogue_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; dialogue_label.add_theme_font_size_override("font_size",19); dialogue_panel.add_child(dialogue_label)
	_add_move_button(root,"▲",Vector2(112, -170),Vector2(0,-1)); _add_move_button(root,"▼",Vector2(112, -58),Vector2(0,1)); _add_move_button(root,"◀",Vector2(56, -114),Vector2(-1,0)); _add_move_button(root,"▶",Vector2(168, -114),Vector2(1,0))
	_add_button(root,"ATTACK",Vector2(-190,-170),Callable(self,"_attack")); _add_button(root,"DODGE",Vector2(-190,-112),Callable(self,"_dodge")); _add_button(root,"INTERACT",Vector2(-190,-54),Callable(self,"_interact")); _add_button(root,"QI",Vector2(-300,-54),Callable(self,"_cultivate"))
	var hint=Label.new(); hint.text="WASD move • J strike • K dodge • E interact • C cultivate"; hint.position=Vector2(20,-34); hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); root.add_child(hint)
func bind(p: Node,n: Node) -> void: player=p; npc=n
func _process(delta: float) -> void:
	if player: stats.text="HP  %d / 100     QI  %d     BODY  %d\n%s" % [player.hp,player.qi,player.body_power,world_state.get_status_text() if world_state else "Spirit Forest"]
	message_timer=maxf(0,message_timer-delta); if message_timer==0: message.text=""
func _add_button(root: Control,text: String,pos: Vector2,cb: Callable) -> void:
	var b=Button.new(); b.text=text; b.size=Vector2(100,48); b.anchor_left=1; b.anchor_right=1; b.anchor_top=1; b.anchor_bottom=1; b.position=pos; b.pressed.connect(cb); root.add_child(b)
func toast(t: String) -> void: message.text=t; message_timer=2.5
func dialogue(t: String) -> void: dialogue_label.text=t; dialogue_panel.visible=true
func _attack() -> void: if player: player.attack()
func _dodge() -> void: if player: player.dodge(Vector3.ZERO)
func _interact() -> void: if player and player.npc: player.npc.interact(player)
func _cultivate() -> void: if player: player.qi+=10; toast("Qi gathered +10")

func _add_move_button(root: Control, text: String, pos: Vector2, dir: Vector2) -> void:
	var b=Button.new(); b.text=text; b.size=Vector2(52,52); b.anchor_left=0; b.anchor_right=0; b.anchor_top=1; b.anchor_bottom=1; b.position=pos; b.button_down.connect(func(): if player: player.move_touch=dir); b.button_up.connect(func(): if player: player.move_touch=Vector2.ZERO); root.add_child(b)
