extends SceneTree

var failures=0
var checks=0

func check(ok: bool, message: String) -> void:
	checks+=1
	if ok: print("PASS: "+message)
	else: failures+=1;printerr("FAIL: "+message)

func _init() -> void: call_deferred("run")

func key(g, code: Key) -> void:
	var e=InputEventKey.new();e.keycode=code;e.pressed=true;g._unhandled_input(e)

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
	g.ui.close();g.set_physics_process(false);g.save_path="user://survival_v03_test.json"
	var s=g.state
	# Ammo exploration must produce usable ammunition without a warehouse trip.
	s.loot("ammo9",12)
	check(s.ammo["9mm"]==12 and not s.bag.has("ammo9"),"搜索到的子弹直接进入个人备用弹药")
	# A cheap bed expansion must actually admit the next rescued resident.
	s.gold=2000;s.stock.wood=100;s.stock.metal=30
	check(s.pay_build("tent").is_empty() and s.beds==4,"应急帐篷可支付并增加两个床位")
	for i in range(3):s.add_resident()
	check(s.residents.size()==3,"扩建床位后第三名幸存者可以入籍")
	# Working people must be independently reassignable and visible at their workplace.
	g.aim=Vector3(6,0,6);g.start_build("farm");g._place_build();g._cancel_build()
	check(not g.placed_buildings.is_empty(),"农田可以在营地内实际建造")
	check(s.assign_job("farm").is_empty(),"已建农田可以分配农夫")
	g._update_residents(5.0)
	var person=s.residents[0]
	check(g.defenders[person.id].node.position.distance_to(Vector3(6,0,6))<3.0,"农夫会走到实际农田而非站在核心待命")
	check(s.has_method("assign_person_job"),"居民支持逐人分配和撤回岗位")
	if s.has_method("assign_person_job"):
		check(s.assign_person_job(person.id,"idle").is_empty() and person.job=="idle","可以撤回指定农夫并保留其他居民岗位")
	# The original north gap center is x=-1, not a 2m placement grid point.
	check(g.has_method("build_north_gate"),"北侧缺口有可用的修门入口")
	if g.has_method("build_north_gate"):
		g.build_north_gate();var north={}
		for w in g.walls:
			if w.id=="gate" and w.pos.z<0:north=w
		check(not north.is_empty() and g._blocked(Vector3(-1,0,-12),0.38),"北门确实封住原北侧缺口")
		if not north.is_empty():
			north.open=true
			check(not g._blocked(Vector3(-1,0,-12),0.38),"打开北门后通行恢复")
	# A southern attacker must obey the same gate collision as a northern one.
	var south={}
	for w in g.walls:
		if w.id=="gate" and w.pos.z>0:south=w
	south.open=false;var intruder=g._spawn_enemy("walker",Vector3(0,0,13.2));var gate_hp=south.hp
	g._update_enemy(intruder,0.5)
	check(intruder.pos.z>12 and south.hp<gate_hp,"南门关闭时南侧敌人被挡住并攻击门")
	south.open=true;g._update_enemy(intruder,0.5);g._update_enemy(intruder,0.5)
	check(intruder.pos.z<12,"南门打开时敌人能穿门进入，不会凭空在门内生成")
	g._damage_enemy(intruder,1000)
	# Every firearm has a stable shortcut; crowbar must work when a reload is active.
	s.gold=10000;s.buy("pistol");s.buy("smg");s.buy("shotgun");s.buy("rifle");g.reload_left=1
	key(g,KEY_3);check(s.current_weapon=="melee" and g.reload_left==0,"按3随时切换撬棍并取消装填")
	g.player.position=Vector3(4,0,-8);var close_enemy=g._spawn_enemy("walker",Vector3(4,0,-9.6));g.aim=close_enemy.pos;g.attack_left=0;g.stamina=100
	g._fire_player()
	check(close_enemy.hp==30 and g.stamina==85,"撬棍实际近战造成伤害并消耗体力，无需子弹")
	g._damage_enemy(close_enemy,1000)
	key(g,KEY_5);check(s.current_weapon=="rifle","按5能装备第四种枪械")
	key(g,KEY_H);check(g.ui.is_open,"H键能打开含换枪说明的操作教程");g.ui.close()
	# No zombies by day; street faction content starts on day two and stays outdoors.
	check(g.get("street")!=null,"独立的白天街头遭遇系统已经接入")
	if g.get("street")!=null:
		var street=g.street;street.prepare_day()
		check(street.raiders.is_empty(),"第一天不会生成帮派")
		s.day=2;street.prepare_day()
		check(street.raiders.size()==4 and g.enemies.is_empty(),"第二天有少量帮派但依然没有白天僵尸")
		var r=street.raiders[0];var origin:Vector3=r.pos
		g.player.position=Vector3.ZERO;street.update(0.5)
		check(r.pos.distance_to(origin)>0,"未发现玩家时帮派实际沿街巡逻")
		g.player.position=r.pos+Vector3(0,0,4);var hp=s.hp
		for i in range(60):street.update(0.1)
		check(s.hp<hp,"进入敌对帮派射程且不躲避会受到攻击")
		for foe in street.raiders:foe.cooldown=10;foe.windup=0
		r.cooldown=0;g.player.position=r.pos+Vector3(0,0,4);street.update(0.1);hp=s.hp
		g.player.position+=Vector3(3,0,0)
		for i in range(10):street.update(0.1)
		check(s.hp==hp,"看到帮派预警后移开原位置可以躲过射击")
		var reserve=s.ammo["9mm"];g._damage_enemy(r,1000)
		check(street.raiders.size()==3 and street.drops.size()==1,"击败帮派会留下可搜刮战利品")
		g.player.position=street.drops[0].pos;street.collect(street.drops[0])
		check(street.drops.is_empty() and s.ammo["9mm"]>reserve,"搜刮战利品能得到实际可用子弹")
		g.save_game();street.raiders.clear();g.load_game();await process_frame
		check(g.street.raiders.size()==3,"读取保存后保留巡逻帮派人数且不重复生成")
		g.begin_night();check(g.street.raiders.is_empty(),"入夜后街头巡逻撤离，不计入尸潮清场条件")
	# Tutorial night leaves recovery time, and its reward still funds the first defender.
	s=g.state;s.day=1;s.phase="day";g.begin_night()
	check(g.night_total<=12,"教学首夜最多12只感染者")
	var count=0;var break_seen=false
	for i in range(900):
		if s.phase!="night":break
		g._update_night(0.25)
		for e in g.enemies.duplicate():g._damage_enemy(e,1000);count+=1
		if count==4 and g.spawn_timer>=10:break_seen=true
	check(count==12 and break_seen and s.phase=="day","首夜分小批来袭，批次之间有至少10秒整备时间")
	check(s.completed.get("first_night_bonus",false),"首夜结算有一次性守城奖金补足次日发展预算")
	print("SURVIVAL V03: %d checks, %d failures" % [checks,failures])
	g.queue_free();await process_frame;quit(0 if failures==0 else 1)
