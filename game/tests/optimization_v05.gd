extends SceneTree

const State = preload("res://scripts/game_state.gd")
var failures=0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func _init() -> void: call_deferred("run")

func build(g,id: String,at: Vector3) -> Dictionary:
	g.aim=at
	g.start_build(id)
	g._update_ghost()
	if not g.ghost_valid:
		g._cancel_build()
		return {}
	g._place_build()
	g._cancel_build()
	for structure in g.placed_buildings:
		if structure.id==id and structure.pos==at:return structure
	return {}

func empty_enemies(g) -> void:
	for e in g.enemies:
		if is_instance_valid(e.node):e.node.queue_free()
	g.enemies=[]

func key(g,code: Key) -> void:
	var event=InputEventKey.new();event.keycode=code;event.pressed=true
	g._unhandled_input(event)

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.ui.close();g.set_physics_process(false);g.save_path="user://optimization-v05.json"
	var s=g.state
	s.gold=3000;s.stock.wood=120;s.stock.metal=40
	# R2 安全区扩张
	check(is_equal_approx(s.safe_half(),17.0),"R2 initial camp is 34x34")
	g.aim=Vector3(20,0,0);g.start_build("house");g._update_ghost()
	check(not g.ghost_valid,"R2 building is rejected outside the initial camp")
	g._cancel_build()
	g.expand_camp()
	check(s.safe_level==1 and is_equal_approx(s.safe_half(),23.0),"R2 camp expansion reaches level one 46x46")
	var house=build(g,"house",Vector3(20,0,0))
	check(not house.is_empty(),"R2 expanded camp accepts a house outside the old boundary")
	# R2 软建筑透明
	check(not g._blocked(Vector3(20,0,0),0.38,true,true),"R2 player can pass through camp house")
	check(g._blocked(Vector3(20,0,0),0.38),"R2 enemy/raider collision still treats camp house as blocking")
	var target=g._spawn_enemy("walker",Vector3(20,0,3))
	g._hitscan(Vector3(20,1.1,-4),Vector3(0,0,1),20,100,Color.WHITE)
	check(target.hp<=0 and g.enemies.is_empty(),"R2 direct bullets ignore camp house")
	var blast_target=g._spawn_enemy("walker",Vector3(20,0,3))
	g._explode(Vector3(20,0,-4),10,100,100)
	check(blast_target.hp==60.0,"R2 camp house still blocks blast damage")
	empty_enemies(g)
	# R1 自动维修站
	var station=build(g,"repair",Vector3(6,0,4))
	check(not station.is_empty() and g._has_repair_station(),"R1 repair station can be built")
	var wall=g.walls[0];wall.hp=100.0
	var gold_before=s.gold;var wood_before=int(s.stock.wood)
	g._update_auto_repair(4.0)
	check(is_equal_approx(wall.hp,175.0) and s.gold==gold_before-10 and int(s.stock.wood)==wood_before-1,"R1 auto repair restores 75 for 10 gold + 1 wood")
	g.ui.close()
	g.ui.show_repair_station(station)
	check(g.ui.is_open and g.ui.mode=="facility","R1 repair station panel opens")
	g.ui.close()
	# R6 资源回收与应急木材
	var metal_before=int(s.stock.metal);var sale_gold_before=int(s.gold)
	g.sell_metal(5)
	check(int(s.stock.metal)==metal_before-5 and s.gold==sale_gold_before+20,"R6 selling 5 metal gives 20 gold")
	g.state.gold=500;g.state.stock.wood=0;g.state.wood_packs_today=0
	g.buy_wood_pack()
	check(int(s.stock.wood)==10 and s.gold==420 and s.wood_packs_today==1,"R6 emergency wood pack gives 10 wood for 80 gold")
	g.state.wood_packs_today=2;g.state.gold=500
	g.buy_wood_pack()
	check(s.gold==500 and s.wood_packs_today==2,"R6 daily wood pack limit stops the third purchase")
	# R3 方向排程与预报
	s.day=2;s.phase="day";s.night_side_choice="east";g.night_sides=[]
	check("北侧 + 东侧（两路）" in g.night_forecast(),"R3 day two east forecast lists north and east")
	s.night_side_choice="west"
	check("北侧 + 西侧（两路）" in g.night_forecast(),"R3 day two west forecast lists north and west")
	s.day=3
	check("南" not in g.night_forecast() and "北 / 东 / 西" in g.night_forecast(),"R3 day three has no south side")
	s.day=4
	check("四向" in g.night_forecast(),"R3 day four opens all four sides")
	s.day=2;s.night_side_choice="east";g.begin_night()
	check(g.night_sides==[0,1],"R3 night two spawns only north and the chosen adjacent side")
	# R5 护甲正面减伤与囊肿远程
	empty_enemies(g);s.phase="night"
	var armored=g._spawn_enemy("armored",Vector3(0,0,-20));armored.node.rotation.y=0.0
	g._damage_enemy(armored,100.0,Vector3(0,0,0))
	check(is_equal_approx(armored.hp,480.0-65.0),"R5 armored front takes 65 percent damage")
	armored.hp=480.0
	g._damage_enemy(armored,100.0,Vector3(0,0,-30))
	check(is_equal_approx(armored.hp,380.0),"R5 armored back takes full damage")
	empty_enemies(g);g.player.position=Vector3(0,0,4);s.hp=100.0;g.survival.health.poison=0.0
	var cyst=g._spawn_enemy("cyst",Vector3(0,0,10));g._update_enemy(cyst,0.1)
	check(cyst.windup>0.0,"R5 cysts wind up a ranged attack")
	g._update_enemy(cyst,1.3)
	check(g.effects.any(func(fx):return fx.type=="spit"),"R5 cysts launch a visible projectile")
	g._update_effects(1.1)
	check(s.hp<100.0 and g.survival.health.poison>0.0,"R5 cyst projectile damages and poisons")
	empty_enemies(g)
	# R5 第5/6夜新敌人保底
	s.day=5;s.phase="day";g.night_sides=[0];g.night_total=12;g.spawn_left=12;g.spawned_armored=0;g.spawned_cyst=0
	var first_armored=g._spawn_enemy()
	check(first_armored.kind=="armored","R5 night five introduces an armored infected")
	empty_enemies(g);s.day=6;g.spawn_left=12;g.spawned_cyst=0
	var first_cyst=g._spawn_enemy()
	check(first_cyst.kind=="cyst","R5 night six introduces a cyst infected")
	empty_enemies(g)
	# R4 帮派编制与毒气
	s.day=3;s.phase="day";g.street.clear_raiders();g.street.generated_day=0;g.street.prepare_day()
	check(g.street.raiders.size()==5 and g.street._grenadier_count()==1,"R4 day three has five raiders and one grenadier")
	g.street.clear_raiders();g.street.generated_day=s.day
	var r=g.street._spawn(Vector3(0,0,10),[Vector3(0,0,10)],0,"hunter")
	r["grenadier"]=true;r["gas_left"]=1;r["gas_cooldown"]=0.0
	g.player.position=Vector3(0,0,4);g.survival.health.poison=0.0
	g.street.update(0.1)
	check(r.gas_windup>0.0,"R4 grenadier winds up a gas throw")
	g.street.update(1.1);g.street.update(1.1)
	check(g.street.gas_clouds.size()==1,"R4 gas canister produces a gas cloud")
	g.street.update(0.5)
	check(g.survival.health.poison>0.0,"R4 gas cloud poisons the player")
	g.street.hear_shot(Vector3(0,0,10))
	check(float(r.get("heard",0.0))>0.0,"R4 gunshots make nearby raiders investigate")
	g.save_game();g.load_game();await process_frame
	check(g.street.gas_clouds.size()==1,"R4 gas cloud survives save/load")
	# R7 背包与回收页面
	g.ui.close();key(g,KEY_I)
	check(g.ui.is_open and g.ui.mode=="inventory","R7 I opens the backpack")
	g.ui.show_shop("recycle")
	check(g.ui.is_open and g.ui.mode=="shop","R7 resource recovery page opens")
	g.ui.show_build("living")
	check(g.ui.is_open and g.ui.mode=="build","R7 living build page opens with camp expansion")
	g.ui.show_build("facilities")
	check(g.ui.is_open and g.ui.mode=="build","R7 facilities build page opens")
	g.ui.close()
	# 状态新字段保存
	s.safe_level=2;s.auto_repair_enabled=false;s.wood_packs_today=1;s.night_side_choice="west"
	var copied=State.new();copied.restore(s.snapshot())
	check(copied.safe_level==2 and copied.auto_repair_enabled==false and copied.wood_packs_today==1 and copied.night_side_choice=="west","new state fields survive snapshot/restore")
	var old_snapshot=State.new().snapshot()
	for key in ["safe_level","auto_repair_enabled","wood_packs_today","night_side_choice"]: old_snapshot.erase(key)
	check(State.new()._valid_snapshot(old_snapshot),"old 0.4.1 snapshot without new fields is accepted")
	print("V05 OPTIMIZATION: %d failures" % failures)
	g.queue_free();await process_frame
	quit(0 if failures==0 else 1)
