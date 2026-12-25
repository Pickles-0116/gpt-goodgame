extends SceneTree

func _init() -> void: call_deferred("run")

func capture(name: String) -> void:
	for i in range(12): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.5.1-"+name+".png")
	print("CAPTURED ",name)

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.save_path="user://visual-v051.json";g.ui.close();g.set_physics_process(false)
	var s=g.state
	s.gold=1350;s.stock.wood=48;s.stock.metal=20;s.stock.food=8;s.stock.water=8
	s.stock.cloth=6;s.stock.rubber=3;s.stock.medical=2
	s.ammo={"9mm":125,"rifle":90,"shell":6}
	s.warehouse_ammo={"9mm":0,"rifle":60,"shell":0}
	s.items["bandage"]=4;s.items["hemostat"]=1;s.items["medkit"]=1;s.items["grenade"]=1;s.items["trap"]=1
	s.bag={"cloth":4,"rubber":2}
	g.ui.show_inventory("gear");await capture("inventory-gear")
	g.ui.show_inventory("items");await capture("inventory-items")
	g.ui.show_inventory("bag");await capture("inventory-bag")
	g.ui.show_inventory("stock");await capture("inventory-stock")
	g.ui.show_inventory("ammo");await capture("inventory-ammo")
	g.ui.show_shop("ammo");await capture("ammo-transfer")
	g.queue_free();await process_frame;quit(0)
