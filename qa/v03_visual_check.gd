extends SceneTree

var g
var failures=0

func _init() -> void:call_deferred("run")

func capture(id: String) -> void:
	if not g.ui.is_open:g._update_interaction(0.0)
	for i in range(15):await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.3-"+id+".png")
	print("CAPTURED "+id)

func find_button(node: Node, text: String):
	if node is Button and text in node.text and node.is_visible_in_tree() and not node.is_queued_for_deletion():return node
	for child in node.get_children():
		if child.is_queued_for_deletion():continue
		var found=find_button(child,text)
		if found!=null:return found
	return null

func click(text: String) -> void:
	for i in range(3):await process_frame
	var button=find_button(g.ui.root,text)
	if button==null:failures+=1;printerr("BUTTON MISSING "+text);return
	var at=button.get_global_rect().get_center()
	for down in [true,false]:
		var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=at;event.pressed=down;root.push_input(event,true);await process_frame
	await process_frame

func key(code: Key) -> void:
	var event=InputEventKey.new();event.pressed=true;event.keycode=code;root.push_input(event,true)
	await process_frame

func run() -> void:
	g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
	g.save_path="user://v03_visual_only.json";g.ui.close();g.set_physics_process(false)
	await capture("day")
	await click("建造  B");await capture("build-living")
	await click("城防 ·");await capture("build-defense")
	g.state.stock.wood=30
	await click("至多80金币");await capture("north-gate")
	g.ui.close();await key(KEY_H);await capture("help")
	g.ui.close();g.state.add_resident("李禾");g.state.add_resident("周澜")
	g.state.gold=1500;g.state.stock.wood=70;g.state.stock.metal=20
	for entry in [["farm",Vector3(6,0,6)],["water",Vector3(-6,0,-6)]]:
		g.aim=entry[1];g.start_build(entry[0]);g._place_build();g._cancel_build()
	g.state.assign_person_job(1,"farm");g.state.assign_person_job(2,"water");g._update_residents(10)
	g.ui.show_residents();await capture("residents")
	g.ui.close();g.state.day=2;g.street.prepare_day()
	g.player.position=Vector3(18,0,-33);g.camera.position=g.player.position+g.CAMERA_OFFSET;g.camera.look_at(g.player.position)
	g.street.update(0.1);await capture("raiders")
	var r=g.street.raiders[0];g._damage_enemy(r,1000);await capture("loot")
	g.state.buy("pistol");g.state.current_weapon="pistol";g.reload_left=1
	await key(KEY_3)
	if g.state.current_weapon!="melee" or g.reload_left!=0:failures+=1
	await capture("crowbar")
	g.player.position=Vector3(4,0,-9);g.camera.position=g.player.position+g.CAMERA_OFFSET;g.camera.look_at(g.player.position)
	g.begin_night();g._spawn_enemy("walker",Vector3(4,0,-18));await capture("night")
	print("V03 GPU GUI INPUT: %d failures" % failures)
	g.queue_free();await process_frame;quit(0 if failures==0 else 1)
