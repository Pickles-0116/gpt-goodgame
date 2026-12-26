extends SceneTree

const Catalog = preload("res://scripts/catalog.gd")
var failures=0
var game_counter=0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func _init() -> void: call_deferred("run")

func new_game() -> Node:
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_physics_process(false)
	g.ui.close()
	game_counter+=1
	g.save_path="user://optimization-v053-%d.json" % game_counter
	return g

func build(g, id: String, at: Vector3) -> Dictionary:
	g.aim=at
	g.start_build(id)
	g._place_build()
	g._cancel_build()
	for structure in g.placed_buildings:
		if structure.id==id and structure.pos==at:return structure
	return {}

func count_robots(g) -> int:
	return g.robots.size()

func run() -> void:
	var g=await new_game()
	var s=g.state
	s.gold=5000;s.stock.wood=200;s.stock.metal=200;s.stock.cloth=200;s.stock.rubber=200;s.stock.tendon=50;s.stock.bone=50
	var bench=build(g,"bench",Vector3(6,0,4))
	check(not bench.is_empty() and int(bench.get("level",0))==1,"workbench starts at level one")
	check(not Catalog.RECIPES.has("foam") and not Catalog.RECIPES.has("plate") and not Catalog.RECIPES.has("bandage"),"old workbench recipes are removed from the catalog")
	check(not g.survival.begin_craft("ammo9",bench),"level one cannot make ammunition")
	check(g.survival.begin_craft("grenade",bench),"level one starts grenade crafting")
	g.survival.update_craft(18.0)
	check(int(s.items.grenade)==1,"level one completes a grenade")
	check(not g.survival.begin_craft("foam",bench),"old foam recipe is gone")
	check(g.upgrade_workbench(bench) and int(bench.level)==2,"workbench upgrades to level two immediately with resources")
	var gold_before=int(s.gold)
	check(g.upgrade_workbench(bench) and int(bench.level)==3,"workbench upgrades to level three immediately")
	check(gold_before-int(s.gold)==280,"level three upgrade uses the existing 280 gold cost")
	s.warehouse_ammo["9mm"]=0;s.ammo.rifle=0
	check(g.survival.begin_craft("ammo9",bench,"warehouse"),"level two starts public warehouse ammo crafting")
	g.survival.update_craft(18.0)
	check(int(s.warehouse_ammo["9mm"])==24,"ammo craft sends 24 rounds to public warehouse")
	check(g.survival.begin_craft("ammo_rifle",bench,"personal"),"level two can craft ammunition for personal reserve")
	g.survival.update_craft(24.0)
	check(int(s.ammo.rifle)==18,"ammo craft sends 18 rifle rounds to personal ammo")
	s.warehouse_ammo["9mm"]=0
	check(g.survival.begin_craft("ammo9",bench,"warehouse"),"an ammo craft can be started before save/load")
	g.survival.update_craft(8.0)
	g.save_game();g.load_game();await process_frame
	s=g.state
	check(not g.survival.craft.is_empty() and is_equal_approx(float(g.survival.craft.left),10.0) and str(g.survival.craft.get("destination",""))=="warehouse","in-progress ammo craft and destination survive save/load")
	g.survival.update_craft(10.0)
	check(int(s.warehouse_ammo["9mm"])==24,"reloaded ammo craft completes once")
	bench={}
	for structure in g.placed_buildings:
		if structure.id=="bench":bench=structure;break
	s.items.robot=0
	check(g.survival.begin_craft("robot",bench),"level three starts patrol robot crafting")
	g.survival.update_craft(35.0)
	check(int(s.items.robot)==1,"level three completes one patrol robot")
	check(not g.survival.begin_craft("robot",bench),"patrol robot stock is capped at one")
	g.save_game();g.load_game();await process_frame
	bench={}
	for structure in g.placed_buildings:
		if structure.id=="bench":bench=structure;break
	check(not bench.is_empty() and int(bench.get("level",0))==3 and int(g.state.items.get("robot",0))==1,"workbench level and robot stock survive save/load")
	s=g.state
	s.phase="day";s.day=1;s.warehouse_ammo["9mm"]=100
	g.begin_night(1)
	check(count_robots(g)==1 and int(g.robots[0].side)==1 and int(s.items.robot)==0 and float(g.robots[0].get("max_hp",0.0))==50.0,"night deployment consumes one robot with 50 health on the selected side")
	g.save_game();g.load_game();await process_frame
	check(count_robots(g)==1 and int(g.robots[0].side)==1 and int(g.state.items.robot)==0,"active robot survives save/load without double consumption")
	s=g.state
	var robot=g.robots[0]
	robot.hp=50.0
	robot.clip=0
	robot.cooldown=0.0
	g.player.position=Vector3(40,0,40)
	var target=g._spawn_enemy("walker",robot.pos+Vector3(0,0,2.0))
	target.cooldown=0.0
	g._update_robots(0.1)
	check(int(robot.get("clip",0))==60 and int(s.warehouse_ammo["9mm"])==40,"robot loads 60 public warehouse 9mm like the gunner")
	robot.cooldown=0.0
	g._update_robots(0.01)
	check(int(robot.get("clip",0))==59 and target.hp<60.0,"robot fires with the gunner damage profile")
	for enemy in g.enemies.duplicate():
		if is_instance_valid(enemy.node):enemy.node.queue_free()
	g.enemies.clear()
	var attacker=g._spawn_enemy("walker",robot.pos+Vector3(0,0,1.0))
	attacker.cooldown=0.0
	g._update_enemy(attacker,0.1)
	check(float(robot.hp)<50.0,"zombies can bite the patrol robot")
	robot.hp=1.0;attacker.cooldown=0.0
	g._update_enemy(attacker,0.1)
	check(count_robots(g)==0 and not g.robot_explosions.is_empty(),"robot death queues its explosion")
	g._update_night(0.01)
	check(not g.enemies.has(attacker) and g.robot_explosions.is_empty(),"robot explosion resolves once and clears nearby infected")
	s.phase="day";s.items.robot=1
	g.begin_night(-1)
	check(count_robots(g)==0 and int(s.items.robot)==1,"choosing not to deploy leaves the robot in stock")
	g.queue_free();await process_frame
	print("V053 OPTIMIZATION: %d failures" % failures)
	quit(0 if failures==0 else 1)
