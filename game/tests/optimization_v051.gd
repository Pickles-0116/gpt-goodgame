extends SceneTree

var failures=0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func _init() -> void: call_deferred("run")

func has_button(node: Node, text: String) -> bool:
	if node is Button and text in node.text and not node.is_queued_for_deletion(): return true
	for child in node.get_children():
		if not child.is_queued_for_deletion() and has_button(child,text): return true
	return false

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.ui.close();g.set_physics_process(false);g.save_path="user://optimization-v051.json"
	var s=g.state
	s.gold=2000
	s.add_resident("巡逻测试")
	check(s.train("rifleman").is_empty(),"rifleman can be trained")
	s.advance_training(11)
	var person=s.residents[0]
	check(person.role=="rifleman" and not person.training,"rifleman training completes")
	s.warehouse_ammo.rifle=60
	s.phase="night"
	g._update_residents(0.1)
	var guard=g.defenders[person.id]
	var start:Vector3=guard.node.position
	g._update_residents(1.0)
	var after:Vector3=guard.node.position
	check(after.distance_to(start)>0.5 and absf(after.x)<=10.6 and absf(after.z)<=10.6,"rifleman patrols back and forth along the wall")
	guard.cooldown=0.0
	var clip_before=int(person.clip)
	var enemy=g._spawn_enemy("walker",Vector3(5,0,-5))
	var target=g._defense_target(guard.node.position,18.0,Vector3(-0.7,0,-0.7),true)
	check(not target.is_empty(),"rifleman any-direction target includes old back cone")
	g._update_residents(0.1)
	check(int(person.clip)<clip_before or enemy.hp<60.0,"rifleman fires at an enemy outside the old forward cone")
	g._damage_enemy(enemy,1000)
	s.ammo.rifle=40;s.warehouse_ammo.rifle=5
	var err=s.transfer_ammo_to_warehouse("rifle")
	check(err.is_empty() and int(s.ammo.rifle)==0 and int(s.warehouse_ammo.rifle)==45,"all personal rifle ammo transfers to warehouse")
	s.ammo.rifle=20;s.warehouse_ammo.rifle=0
	err=s.transfer_ammo_to_warehouse("rifle",10)
	check(err.is_empty() and int(s.ammo.rifle)==10 and int(s.warehouse_ammo.rifle)==10,"partial ammo transfer")
	s.ammo.shell=0
	check(not s.transfer_ammo_to_warehouse("shell").is_empty(),"empty personal ammo is rejected")
	g.ui.close()
	for tab in ["gear","items","bag","stock","ammo"]:
		g.ui.show_inventory(tab)
		check(g.ui.is_open and g.ui.mode=="inventory" and g.ui.inventory_tab==tab,"inventory tab opens: "+tab)
	g.ui.show_inventory("gear")
	check(has_button(g.ui.modal,"全部转入仓库"),"inventory exposes ammo transfer button")
	g.ui.show_shop("ammo")
	check(g.ui.is_open and g.ui.mode=="shop" and has_button(g.ui.modal,"9mm 全部转入"),"ammo shop exposes transfer buttons")
	print("V051 OPTIMIZATION: %d failures" % failures)
	g.queue_free();await process_frame
	quit(0 if failures==0 else 1)
