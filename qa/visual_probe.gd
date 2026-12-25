extends SceneTree

func _init() -> void:
	call_deferred("run")

func capture(game, id: String) -> void:
	for i in range(6): await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	image.save_png("D:/project/末日求生/qa/visual/"+id+".png")
	var white=0
	for y in range(170,image.get_height()-150,4):
		for x in range(300,image.get_width()-250,4):
			var color=image.get_pixel(x,y)
			if minf(color.r,minf(color.g,color.b))>0.85: white+=1
	print(id+" white_samples="+str(white))

func run() -> void:
	DirAccess.make_dir_recursive_absolute("D:/project/末日求生/qa/visual")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.close();game.set_physics_process(false);game.set_process(false)
	await capture(game,"before")
	game.environment.environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	await capture(game,"linear-tonemap")
	game.queue_free();await process_frame
	quit(0)
