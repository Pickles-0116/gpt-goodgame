extends SceneTree

var failures: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message);printerr("FAIL: "+message)
	else: print("PASS: "+message)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var scene=load("res://main.tscn")
	if scene==null: printerr("FAIL: main.tscn cannot load");quit(1);return
	var g=scene.instantiate();root.add_child(g)
	await process_frame
	g.save_path="user://integration_test_save.json"
	g.ui.close();g.set_physics_process(false)
	check(g.enemies.is_empty() and g.state.phase=="day","白天场景没有僵尸")
	check(g.pois.size()>=6 and g.walls.size()>30,"真实城镇地点与围墙已生成")
	var p=g.pois[0]
	g._search_poi(p)
	check(g.state.bag.get("food",0)>0 and g.followers.size()==2,"搜索获得食物且两名幸存者开始跟随")
	g.player.position=Vector3(0,0,5)
	for f in g.followers.duplicate():
		g.state.add_resident(f.person_name);f.node.queue_free();g.followers.erase(f)
	g.state.deposit()
	check(g.state.residents.size()==2 and g.state.stock.food>6,"入库与接收居民生效")
	g.begin_night();g.spawn_left=0
	var e=g._spawn_enemy("walker",Vector3(6,0,-13))
	var wall={}
	for w in g.walls:
		if w.pos.distance_to(Vector3(6,0,-12))<0.1: wall=w;break
	var old_hp=float(wall.hp)
	g._update_enemy(e,0.5)
	check(float(wall.hp)<old_hp,"僵尸遇到封闭墙段会拆墙")
	var before_gold=g.state.gold
	g._damage_enemy(e,100)
	check(g.state.gold==before_gold+15 and g.enemies.is_empty(),"场景击杀实际发金币并移除敌人")
	g.state.gold=1500;g.state.stock.metal=30;g.state.day=3
	check(g.state.train("rifleman").is_empty(),"场景中可训练步枪手")
	g.state.advance_training(11)
	g.state.warehouse_ammo.rifle=60
	g._update_residents(0.1)
	g._spawn_enemy("walker",Vector3(-5,0,-17))
	for i in range(12): g._update_residents(1.0)
	check(g.enemies.is_empty() and g.state.warehouse_ammo.rifle<60,"协防会自主装填射击并消耗仓库弹药")
	g.player.position=Vector3(-6,0,-10)
	var population=g.state.residents.size()
	g.install_turret();g._update_construction(9)
	var has_turret=false
	for w in g.walls:
		if w.turret: has_turret=true
	check(has_turret and g.state.residents.size()==population,"墙载自动机枪施工完成且不占人口")
	g.state.phase="day";g.state.items.trap=1;g.aim=Vector3(-4,0,-16)
	g.start_build("trap");g._update_ghost();g._place_build();g._cancel_build()
	check(g.traps.size()==1 and g.state.items.trap==0,"白天消耗一件探索陷阱进行实体部署")
	g.state.phase="night"
	g._spawn_enemy("walker",Vector3(-4,0,-16))
	g._update_traps()
	check(g.traps.is_empty() and g.enemies.is_empty(),"一次性陷阱触发爆炸后消失")
	g.state.items.grenade=1;g.aim=Vector3(0,0,-18)
	g._spawn_enemy("walker",Vector3(0,0,-18))
	g._throw_grenade();g._update_effects(1.6)
	check(g.state.items.grenade==0 and g.enemies.is_empty(),"投掷手雷真实爆炸并消耗库存")
	g.spawn_left=0
	g.state.phase="night"
	g._spawn_enemy("brute",Vector3(10,0,-20))
	g._update_night(0.01)
	check(g.state.phase=="night","有残敌时不能进入白天")
	for enemy in g.enemies.duplicate(): g._damage_enemy(enemy,10000)
	g._update_night(0.01)
	check(g.state.phase=="day","全夜敌人清完后进入无僵尸白天")
	g.state.gold=777;g.save_game();g.state.gold=0;g.load_game()
	check(g.state.gold==777 and g.state.count_role("rifleman")==1,"真实存档读取保留金币与转职身份")
	await process_frame
	print("INTEGRATION: %d failures" % failures.size())
	g.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
