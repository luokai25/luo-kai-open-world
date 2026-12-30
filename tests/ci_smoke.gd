extends SceneTree
var failures := 0
func _initialize() -> void:
	call_deferred("run_tests")
func check(ok: bool, label: String) -> void:
	if ok: print("PASS ",label)
	else: failures+=1; push_error("FAIL "+label)
func run_tests() -> void:
	var packed=load("res://scenes/Main.tscn") as PackedScene
	check(packed!=null,"main scene loads")
	if packed==null: quit(1); return
	var main=packed.instantiate(); root.add_child(main)
	await process_frame; await process_frame; await process_frame
	var player=main.get_node_or_null("Player"); var world=main.get_node_or_null("LivingWorld"); var npc=main.get_node_or_null("ElderShen"); var enemy=main.get_node_or_null("ForestSpirit"); var state=main.get_node_or_null("WorldState")
	check(player!=null,"player instantiated")
	check(world!=null,"procedural world instantiated")
	check(npc!=null,"NPC instantiated")
	check(enemy!=null,"enemy instantiated")
	check(state!=null and state.get_status_text()!="","living world clock and weather state")
	var psk=player.find_child("Skeleton3D",true,false) if player else null
	var nsk=npc.find_child("Skeleton3D",true,false) if npc else null
	check(psk!=null and psk.get_bone_count()==14,"male fighter has 14-bone skin")
	check(nsk!=null and nsk.get_bone_count()==14,"female fighter has 14-bone skin")
	if player and enemy:
		enemy.global_position=player.global_position+Vector3(0,0,-2); var before=enemy.hp; player.attack(); check(enemy.hp<before,"player sword attack damages enemy")
	if player and npc:
		player.inventory.append("Qi Stone"); player.inventory.append("Qi Stone"); player.npc=npc; npc.interact(player); npc.interact(player); check(npc.completed,"NPC request completes and rewards player")
	print("CI_SMOKE_FAILURES=",failures)
	quit(1 if failures>0 else 0)
