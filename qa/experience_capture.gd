extends SceneTree

func _init() -> void:call_deferred("run")

func capture(id: String) -> void:
	for i in range(12):await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.2-"+id+".png")
	print("CAPTURED "+id)

func run() -> void:
	var game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	game.ui.close();game.set_physics_process(false)
	await capture("day")
	game.ui.show_shop("weapons");await capture("shop")
	game.ui.show_shop("ammo");await capture("ammo")
	game.ui.show_build();await capture("build")
	game.ui.show_residents();await capture("residents")
	game.ui.show_pause();await capture("pause")
	game.ui.close();game.player.position=Vector3(-6,0,-13);game.camera.position=game.player.position+game.CAMERA_OFFSET;game.camera.look_at(game.player.position)
	await capture("street")
	game.player.position=Vector3(0,0,6);game.camera.position=game.player.position+game.CAMERA_OFFSET;game.camera.look_at(game.player.position)
	game.begin_night()
	for x in [-9,-6,-3,3,6,9]:game._spawn_enemy("walker",Vector3(x,0,-18))
	game._spawn_enemy("brute",Vector3(8,0,-23))
	await capture("night")
	game.queue_free();await process_frame;quit(0)
