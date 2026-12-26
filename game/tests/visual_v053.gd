extends SceneTree

func _init() -> void: call_deferred("run")

func capture(name: String) -> void:
	for i in range(12): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.5.3-"+name+".png")
	print("CAPTURED ",name)

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.save_path="user://visual-v053.json";g.ui.close();g.set_physics_process(false)
	var s=g.state
	s.gold=5000;s.stock={"food":8,"water":8,"wood":120,"metal":60,"cloth":30,"rubber":20,"medical":2,"tendon":5,"bone":3}
	g.aim=Vector3(6,0,4);g.start_build("bench");g._place_build();g._cancel_build()
	var bench={}
	for b in g.placed_buildings:
		if b.id=="bench":bench=b;break
	bench["level"]=2
	g.ui.show_facility(bench);await capture("workbench-l2")
	bench["level"]=3
	g.ui.show_facility(bench);await capture("workbench-l3")
	s.items.robot=1;s.warehouse_ammo["9mm"]=60
	g.ui.show_night_confirmation();await capture("night-robot")
	g.queue_free();await process_frame;quit(0)
