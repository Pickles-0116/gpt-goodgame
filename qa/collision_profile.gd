extends SceneTree
func _init() -> void:call_deferred("run")
func run() -> void:
	var game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	game.ui.close();game.set_physics_process(false)
	var start=Time.get_ticks_usec()
	for i in range(10000):game._blocked_static(Vector3((i%31)-15,0,-18-(i%10)),0.5)
	print("COLLISION_PROFILE obstacles=",game.obstacles.size()," queries=10000 elapsed_ms=",float(Time.get_ticks_usec()-start)/1000.0)
	game.queue_free();await process_frame;quit(0)
