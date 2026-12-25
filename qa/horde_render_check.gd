extends SceneTree

func _init() -> void:call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	game.ui.close();game.player.position=Vector3(0,0,-7);game.camera_distance=44;game.camera.size=44;game.camera.position=game.player.position+game.CAMERA_OFFSET;game.camera.look_at(game.player.position)
	game.begin_night();game.spawn_left=0
	for i in range(60):game._spawn_enemy("walker",Vector3(-14+(i%15)*2,0,-24-(i/15)*2))
	for i in range(20):await process_frame
	var start=Time.get_ticks_msec()
	var frames=180
	for i in range(frames):await process_frame
	var seconds=float(Time.get_ticks_msec()-start)/1000.0
	print("HORDE_RENDER enemies=",game.enemies.size()," elapsed=",seconds," average_fps=",float(frames)/seconds," engine_fps=",Engine.get_frames_per_second())
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.2-horde.png")
	game.queue_free();await process_frame;quit(0)
