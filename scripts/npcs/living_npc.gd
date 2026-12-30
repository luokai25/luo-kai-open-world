extends Node3D
var player_ref: Node3D
var affinity := 0
var accepted := false
var completed := false
var routine_time := 0.0
var rig_motion: Node


func _ready() -> void:
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_file("res://assets/characters/female_fighter.glb", state)
	var model = doc.generate_scene(state) if err == OK else Node3D.new()
	model.name = "FemaleCultivatorRig"
	add_child(model)
	var sk = model.find_child("Skeleton3D", true, false) as Skeleton3D
	rig_motion = preload("res://scripts/characters/rig_motion.gd").new()
	add_child(rig_motion)
	if sk != null:
		rig_motion.bind(sk, true)
	var col = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 1.5
	col.shape = sphere
	var area = Area3D.new()
	area.add_child(col)
	add_child(area)
	area.body_entered.connect(_on_entered)
	area.body_exited.connect(_on_exited)
	var label = Label3D.new()
	label.text = "Elder Shen"
	label.position.y = 2.5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	add_child(label)


func _process(delta: float) -> void:
	routine_time += delta
	rotation.y = sin(routine_time * .18) * .08


func _on_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_ref = body
		body.npc = self


func _on_exited(body: Node3D) -> void:
	if body == player_ref:
		body.npc = null
		player_ref = null


func interact(player: Node) -> void:
	if completed:
		_say("You have my thanks, cultivator. The old bridge is safe again.")
		return
	if not accepted:
		accepted = true
		_say(
			(
				"The Spirit River crossing is broken. Gather 3 Qi Stones and return; "
				+ "the shrine road must be reopened."
			)
		)
		return
	var count = player.inventory.count("Qi Stone")
	if count < 3:
		_say("Bring me %d more Qi Stones. Search the mossy shrine and old roots." % (3 - count))
		return
	for i in range(3):
		player.inventory.erase("Qi Stone")
	player.qi += 35
	player.body_power += 1
	completed = true
	affinity += 1
	_say("The bridge ward is restored. Qi +35 • Body tier strengthened.")


func _say(message: String) -> void:
	var hud = get_tree().get_first_node_in_group("game_hud")
	if hud:
		hud.dialogue(message)
