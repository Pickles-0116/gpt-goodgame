extends SceneTree

func _init() -> void: call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.close()
	game.set_physics_process(false)
	var car: Dictionary={}
	for site in game.small_sites:
		if site.kind=="car": car=site;break
	game.player.position=car.pos+Vector3(0,0,0.65)
	game.camera.position=game.player.position+game.CAMERA_OFFSET
	game.camera.look_at(game.player.position)
	Input.action_press("interact")
	game._update_interaction(0.0)
	Input.action_release("interact")
	game._update_interaction(0.34)
	for i in range(8): await process_frame
	await RenderingServer.frame_post_draw
	var captured=root.get_texture().get_image().save_png("D:/project/末日求生/qa/visual/0.4.1-trunk.png")
	var passed=game.ui.search_bar.visible and "弃车后备箱" in game.ui.prompt.text and captured==OK
	game._update_interaction(0.6)
	passed=passed and car.loot.is_empty() and "已搜空" in game.interaction_hint
	print("V041 RENDERED SEARCH: ","PASS" if passed else "FAIL")
	game.queue_free()
	await process_frame
	quit(0 if passed else 1)
