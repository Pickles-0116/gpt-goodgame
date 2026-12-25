extends SceneTree

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.close();game.set_physics_process(false)
	game.save_path="user://campaign_verification.json"
	game.rng.seed=20261225
	game._search_poi(game.pois[0])
	game._search_poi(game.pois[3])
	game.state.deposit()
	for f in game.followers.duplicate():
		game.state.add_resident(f.person_name);f.node.queue_free();game.followers.erase(f)
	game.buy("pistol");game.buy("ammo9");game.buy("ammo9");game.buy("medkit")
	game.build_north_gate()
	for gate in game.walls:
		if gate.id=="gate":gate.open=false;gate.node.position.y=0
	var outcomes=[]
	# Functional simulation: scripted searches, automatic aim and circular support.
	# This is intentionally not described as a human playtest or balance proof.
	for night in range(1,5):
		game.ui.close()
		if night==2:
			game.state.train("rifleman");game.state.advance_training(11)
			game.buy("ammo_rifle",true)
		if night==3:
			game._search_poi(game.pois[2]);game.state.deposit()
			game.aim=Vector3(6,0,0)
			game.start_build("house");game._update_ghost();game._place_build();game._cancel_build()
			game.state.add_resident("陈禾");game.state.add_resident("江岚")
		game.player.position=Vector3(4,0,-9)
		game.begin_night()
		var ticks=0
		while game.state.phase=="night" and not game.ended and ticks<9000:
			game._physics_process(1.0/30.0)
			if game.state.current_weapon!="melee":
				var ammo_type=game.Catalog.WEAPONS[game.state.current_weapon].ammo
				if game.state.ammo[ammo_type]<10 and game.state.gold>=60:
					game.buy("ammo9")
			if not game.enemies.is_empty():
				var target=game.enemies[0]
				for enemy in game.enemies:
					if enemy.pos.length()<target.pos.length(): target=enemy
				if night>=3:
					var angle=atan2(game.player.position.x,game.player.position.z)
					var target_angle=atan2(target.pos.x,target.pos.z)
					angle=rotate_toward(angle,target_angle,0.56/30.0)
					var outward=Vector3(sin(angle),0,cos(angle))
					var next=outward/maxf(absf(outward.x),absf(outward.z))*10.4
					if not game._blocked(next,0.38):game.player.position=next
				game.aim=target.pos
				game._fire_player()
			if night>=3 and game.state.gold>=710 and game.construction.is_empty():
				var any_turret=false
				for w in game.walls:
					if w.get("turret",false): any_turret=true
				if not any_turret:
					game.install_turret();game.buy("ammo9",true)
			ticks+=1
			if ticks%30==0: await process_frame
		var result={"night":night,"ticks":ticks,"remaining":game.enemies.size()+game.spawn_left,"gold":game.state.gold,"residents":game.state.residents.size(),"core":game.state.core_hp,"player_hp":game.state.hp}
		print(JSON.stringify(result));outcomes.append(result)
		if game.state.phase!="day" or game.state.core_hp<=0 or game.state.hp<=0:
			printerr("FAIL: 无法在实际场景模拟中清完第%d夜" % night)
			quit(1);return
	var has_turret=false
	for w in game.walls:
		if w.get("turret",false): has_turret=true
	if game.state.day<4 or game.state.residents.size()<4 or game.state.count_role("rifleman")<1 or not has_turret:
		printerr("FAIL: 四夜功能成长目标不完整");quit(1);return
	print("PASS: 四夜自动功能模拟完成；500金币开局，包含协防、住房、四向支援和自动机枪。此结果不是人工难度验收。")
	game.queue_free();await process_frame
	quit(0)
