extends SceneTree

var issues=0

func _init() -> void:call_deferred("run")

func check(ok: bool, message: String) -> void:
	if ok:print("PASS: "+message)
	else:issues+=1;printerr("FAIL: "+message)

func find_button(node: Node, text: String):
	if node is Button and node.text==text and node.is_visible_in_tree():return node
	for child in node.get_children():
		var found=find_button(child,text)
		if found!=null:return found
	return null

func find_product(node: Node, id: String):
	if node.get_meta("product_id","")==id:return node
	for child in node.get_children():
		var found=find_product(child,id)
		if found!=null:return found
	return null

func product_button(node: Node):
	if node is Button:return node
	for child in node.get_children():
		var found=product_button(child)
		if found!=null:return found
	return null

func click(button: Button) -> void:
	var at=button.get_global_rect().get_center()
	for pressed in [true,false]:
		var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=at;event.global_position=at;event.pressed=pressed
		root.push_input(event,true)
		await process_frame
	await process_frame

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
	g.save_path="user://input_replay.json";g.ui.close()
	g.player.position=Vector3(-22,0,4)
	var start=g.player.position
	Input.action_press("move_right");await create_timer(0.65).timeout;Input.action_release("move_right")
	check(g.player.position.distance_to(start)>3.0,"持续移动输入在真实帧中即时驱动角色")
	await click(find_button(g.ui.root,"采购  P"))
	check(g.ui.is_open and g.ui.mode=="shop","鼠标真实点击进入采购界面")
	var item=find_product(g.ui.modal_body,"pistol")
	await click(product_button(item))
	check(g.state.gold==320 and "pistol" in g.state.weapons,"点击商品实际完成采购")
	await click(find_button(g.ui.modal_body,"弹药补给"))
	item=find_product(g.ui.modal_body,"ammo9")
	await click(product_button(item))
	check(g.state.ammo["9mm"]==60 and g.reload_left>0,"买到弹药自动开始装填")
	g.ui.close();await create_timer(1.6).timeout
	check(g.state.clips.pistol==12,"关闭采购后装填在真实时间完成")
	g.player.position=g.pois[0].pos+Vector3(0,0,1.2)
	Input.action_press("interact");await create_timer(0.06).timeout;Input.action_release("interact")
	await create_timer(1.7).timeout
	check(not g.state.bag.is_empty() and g.followers.size()==2,"轻按E完成搜索并让幸存者跟随")
	g.player.position=Vector3(4,0,-8);await create_timer(0.3).timeout
	g.begin_night();var enemy=g._spawn_enemy("walker",Vector3(4,0,-18))
	await create_timer(0.1).timeout
	var motion=InputEventMouseMotion.new();motion.position=g.camera.unproject_position(enemy.pos+Vector3(0,1.05,0));motion.global_position=motion.position;root.push_input(motion,true)
	print("AIM_REPLAY expected=",motion.position," input=",g.pointer_position," player=",g.player.position," enemy=",enemy.pos)
	Input.action_press("primary_fire");await create_timer(1.3).timeout;Input.action_release("primary_fire")
	print("FIRE_REPLAY aim=",g.aim," clip=",g.state.clips.pistol," hp=",enemy.hp," blocked_ui=",g.ui.pointer_over_interface()," reload=",g.reload_left)
	check(g.state.total_kills>0,"真实鼠标目标与连续开火能击杀目标")
	g.ui.show_pause();await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.2-input-replay.png")
	print("INPUT_REPLAY: %d failures; render_fps=%d" % [issues,Engine.get_frames_per_second()])
	g.queue_free();await process_frame;quit(0 if issues==0 else 1)
