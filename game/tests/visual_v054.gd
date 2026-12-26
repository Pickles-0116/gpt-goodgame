extends SceneTree

func _init() -> void: call_deferred("run")

func capture(file_name: String) -> void:
	for i in range(12): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/"+file_name+".png")
	print("CAPTURED ",file_name," ",root.size)

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.ui.close();g.set_physics_process(false)
	var s=g.state
	s.day=1;s.phase="day";s.day_time=137;s.gold=20;s.stock={"food":6,"water":6,"wood":60,"metal":16,"cloth":4,"rubber":2,"medical":1}
	g.ui.show_build("living")
	await capture("0.5.4-build-fixed")
	g.queue_free();await process_frame;quit(0)
