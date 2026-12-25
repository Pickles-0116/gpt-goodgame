extends SceneTree

func _init() -> void: call_deferred("run")

func capture(name: String) -> void:
	for i in range(12): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.5.2-"+name+".png")
	print("CAPTURED ",name)

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.save_path="user://visual-v052.json";g.ui.close();g.set_physics_process(false)
	var s=g.state
	s.day=2;s.phase="night";s.completed["first_night_bonus"]=true;s.gold=1000;g.night_total=24
	s.stock={"food":8,"water":8,"wood":22,"metal":6,"cloth":5,"rubber":3,"medical":2,"tendon":1,"bone":2}
	s.ammo={"9mm":72,"rifle":60,"shell":4}
	s.warehouse_ammo={"9mm":40,"rifle":45,"shell":0}
	s.weapons=["pistol","rifle"];s.levels={"pistol":2,"rifle":1};s.clips={"pistol":12,"rifle":24};s.current_weapon="rifle"
	s.add_resident("林舟");s.add_resident("许安")
	s.residents[0].role="rifleman";s.residents[0].clip=15;s.residents[0].patrol_side=0
	s.residents[1].role="gunner";s.residents[1].clip=30;s.residents[1].patrol_side=2
	g._dawn()
	await capture("day-report")
	g.queue_free();await process_frame;quit(0)
