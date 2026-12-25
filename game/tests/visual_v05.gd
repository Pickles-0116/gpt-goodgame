extends SceneTree

func _init() -> void: call_deferred("run")

func capture(name: String) -> void:
	for i in range(12): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.5-"+name+".png")
	print("CAPTURED ",name)

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.save_path="user://visual-v05.json";g.ui.close();g.set_physics_process(false)
	g.state.gold=1500;g.state.stock.wood=60;g.state.stock.metal=20
	await capture("day")
	g.ui.show_inventory();await capture("inventory");g.ui.close()
	g.ui.show_shop("recycle");await capture("recycle");g.ui.close()
	g.ui.show_build("living");await capture("build-living");g.ui.close()
	g.ui.show_build("facilities");await capture("build-facilities");g.ui.close()
	g.expand_camp();g.camera_distance=24
	g.player.position=Vector3(-8,0,-16);g.camera.position=g.player.position+g.CAMERA_OFFSET;g.camera.look_at(g.player.position);g.camera.size=24
	await capture("camp-expanded")
	g.state.day=2;g.street.prepare_day()
	g.player.position=Vector3(-8,0,-16);g.camera.position=g.player.position+g.CAMERA_OFFSET;g.camera.look_at(g.player.position);g.camera.size=24
	g.street._spawn(Vector3(-6,0,-16),[Vector3(-6,0,-16)],0,"hunter")
	await capture("raider")
	g.state.phase="night";g.street.clear_raiders()
	var kinds=["walker","runner","brute","armored","cyst"]
	for i in range(kinds.size()):
		g._spawn_enemy(kinds[i],Vector3(-10+i*2.1,0,-18))
	g.camera_distance=15;g.camera.size=15;g.camera.position=g.player.position+g.CAMERA_OFFSET;g.camera.look_at(g.player.position)
	await capture("infected")
	g.queue_free();await process_frame;quit(0)
