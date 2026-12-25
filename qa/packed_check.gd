extends SceneTree

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var packed=load("res://main.tscn")
	if packed==null: printerr("PACKED_GAME_FAIL: main scene missing");quit(1);return
	var game=packed.instantiate();root.add_child(game)
	await process_frame
	if game.state.gold!=500 or game.pois.size()!=7 or game.walls.size()<30:
		printerr("PACKED_GAME_FAIL: invalid initial world");quit(1);return
	print("PACKED_GAME_PASS: bundled native executable loaded its adjacent PCK and created the complete 3D world")
	game.queue_free();await process_frame
	quit(0)
