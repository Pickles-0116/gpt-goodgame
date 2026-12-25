extends SceneTree

var failures=0

func check(ok: bool, message: String) -> void:
	if ok:print("PASS: "+message)
	else:failures+=1;printerr("FAIL: "+message)

func button_texts(node: Node) -> Array:
	var result=[]
	if node is Button:result.append(node.text)
	for child in node.get_children():
		if not child.is_queued_for_deletion():result.append_array(button_texts(child))
	return result

func _init() -> void:call_deferred("run")

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
	g.ui.close();g.set_physics_process(false);g.save_path="user://experience_test.json"
	check(g.environment.environment.tonemap_mode==Environment.TONE_MAPPER_LINEAR,"日间使用已验证不过曝的线性色调映射")
	check(g.sun.light_energy<=0.9 and g.environment.environment.ambient_light_energy<=0.5,"日光与环境光强度受控")
	var clean=true
	for tab in ["weapons","ammo","units","defense"]:
		g.ui.show_shop(tab)
		for text in button_texts(g.ui.modal_body):
			if "保存" in text or "读取" in text or "存档" in text:clean=false
	check(clean,"采购四类页面没有存读档入口")
	check(g.ui.has_method("show_pause") and g.ui.has_method("show_residents") and g.ui.has_method("show_build"),"暂停、居民、建造有独立页面")
	if g.ui.has_method("show_pause"):
		g.ui.show_pause();var texts=" ".join(button_texts(g.ui.modal_body))
		check("保存" in texts and "读取" in texts,"存读档位于独立暂停菜单")
	g.ui.close()
	var start=g.player.position
	if InputMap.has_action("move_right"):
		Input.action_press("move_right");g._move_player(0.2);Input.action_release("move_right")
	check(g.player.position.distance_to(start)>=0.95,"移动输入即时生效且基础速度更利落")
	g.player.position=g.pois[0].pos+Vector3(0,0,1.2)
	if InputMap.has_action("interact"):
		Input.action_press("interact");g._update_interaction(0.1);Input.action_release("interact")
		for i in range(18):g._update_interaction(0.1)
	check(not g.state.bag.is_empty(),"轻按一次E可完成搜索，无需一直按住")
	print("EXPERIENCE: %d failures" % failures)
	g.queue_free();await process_frame;quit(0 if failures==0 else 1)
