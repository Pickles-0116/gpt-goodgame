extends SceneTree

var g
var failures=0

func _init() -> void: call_deferred("run")

func find_button(node: Node, title: String):
	if node is Button and node.is_visible_in_tree() and title in node.text:
		return node
	for child in node.get_children():
		if child.is_queued_for_deletion():continue
		var found=find_button(child,title)
		if found!=null:return found
	return null

func click(title: String) -> void:
	for i in range(4):await process_frame
	var button=find_button(g.ui.root,title)
	if button==null:
		failures+=1
		printerr("Button missing: ",title)
		return
	for down in [true,false]:
		var press=InputEventMouseButton.new()
		press.button_index=MOUSE_BUTTON_LEFT
		press.position=button.get_global_rect().get_center()
		press.pressed=down
		root.push_input(press,true)
		await process_frame

func capture(name: String) -> void:
	for i in range(5):await process_frame
	await RenderingServer.frame_post_draw
	var result=root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.4-"+name+".png")
	if result!=OK:failures+=1

func run() -> void:
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.save_path="user://test-ui-only-v04.json"
	g.ui.close();g.set_physics_process(false)
	await click("建造  B")
	await click("制作与医疗")
	if g.ui.mode!="build" or g.ui.build_tab!="facilities":failures+=1
	await capture("build")
	g.ui.close()
	await click("采购  P")
	await click("医疗与后勤")
	await click("15 金币")
	if int(g.state.items.get("bandage",0))!=1 or g.state.gold!=485:failures+=1
	g.ui.close()
	g.state.day=2
	g.survival.hurt(8,"raider")
	var shortcut=InputEventKey.new()
	shortcut.keycode=KEY_M;shortcut.pressed=true
	root.push_input(shortcut,true)
	await capture("medical")
	if g.ui.mode!="medical":failures+=1
	await click("使用 · 库存 1")
	if g.survival.treatment.get("id","")!="bandage" or g.ui.is_open:failures+=1
	g.survival.update_treatment(3)
	if g.survival.health.bleed!=0:failures+=1
	g.state.day=3
	g.survival.prepare_day()
	g.player.position=Vector3(37,0,-29)
	g.camera.position=g.player.position+g.CAMERA_OFFSET
	g.camera.look_at(g.player.position)
	g._update_interaction(0.0)
	await capture("toxic-site")
	print("V04 PACKAGED UI: ",failures," failures")
	g.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
