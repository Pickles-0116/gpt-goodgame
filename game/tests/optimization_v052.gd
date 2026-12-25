extends SceneTree

var failures=0
var game_counter=0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func _init() -> void: call_deferred("run")

func key(g, code: Key) -> void:
	var event=InputEventKey.new();event.keycode=code;event.pressed=true
	g._unhandled_input(event)

func has_button(node: Node, text: String) -> bool:
	if node is Button and text in node.text and not node.is_queued_for_deletion(): return true
	for child in node.get_children():
		if not child.is_queued_for_deletion() and has_button(child,text): return true
	return false

func has_text(node: Node, text: String) -> bool:
	if node is Label and text in node.text and not node.is_queued_for_deletion(): return true
	for child in node.get_children():
		if not child.is_queued_for_deletion() and has_text(child,text): return true
	return false

func new_game() -> Node:
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_physics_process(false)
	g.ui.close()
	game_counter+=1
	g.save_path="user://optimization-v052-%d.json" % game_counter
	return g

func clear_enemies(g) -> void:
	for e in g.enemies.duplicate():
		if is_instance_valid(e.get("node")):e.node.queue_free()
	g.enemies.clear()

func count_supply(g) -> int:
	var count=0
	for cache in g.survival.caches:
		if str(cache.id).begins_with("supply-"): count+=1
	return count

func build(g, id: String, at: Vector3) -> Dictionary:
	g.aim=at
	g.start_build(id)
	g._place_build()
	g._cancel_build()
	for structure in g.placed_buildings:
		if structure.id==id and structure.pos==at:return structure
	return {}

func run() -> void:
	# 阶段结算弹窗与清夜奖励
	var g=await new_game()
	var s=g.state
	s.day=2;s.phase="night";s.completed["first_night_bonus"]=true;s.gold=1000;g.night_total=24
	g._dawn()
	check(s.day==3 and s.phase=="day","dawn advances to the next day")
	check(s.gold==1140,"day two clear bonus is 140 gold")
	check(g.ui.is_open and g.ui.mode=="day_report","night clear opens the day report modal")
	check(has_button(g.ui.modal,"进入第 3 天") and has_text(g.ui.modal,"营地资源") and has_text(g.ui.modal,"阶段目标"),"day report shows data and next-day button")
	g.ui.close()
	check(not g.ui.is_open and g.ui.mode=="","next-day button closes the report and starts the day")
	g.queue_free();await process_frame

	# 突破后目标、玩家死亡、敌人不消失、活跃上限与数值成长
	g=await new_game();s=g.state
	s.day=2;s.phase="night";s.hp=100.0
	s.add_resident("甲")
	g._update_residents(0.1)
	var resident=s.residents[0]
	resident.hp=80.0
	g.defenders[resident.id].node.position=Vector3(0,0,7.0)
	g.player.position=Vector3(0,0,4.0)
	var enemy=g._spawn_enemy("walker",Vector3(0,0,7.8))
	enemy.cooldown=0.0
	g._update_enemy(enemy,0.1)
	check(resident.hp<80.0,"breached infected prioritise the nearest survivor")
	resident.hp=1.0;enemy.cooldown=0.0
	g._update_enemy(enemy,0.1)
	check(s.residents.is_empty() and g.enemies.has(enemy),"survivor dies and the infected remains alive")
	g.player.position=Vector3(0,0,7.0);enemy.cooldown=0.0;s.hp=100.0
	g._update_enemy(enemy,0.1)
	check(s.hp<100.0,"without survivors the infected attacks the player")
	check(g.enemies.has(enemy),"infected does not despawn after reaching its target")
	clear_enemies(g)
	s.day=5;s.phase="night"
	var scale_target=g._spawn_enemy("walker",Vector3(20,0,20))
	check(is_equal_approx(scale_target.hp,64.8),"day five walker HP scales to 1.08")
	clear_enemies(g)
	for i in range(32):g._spawn_enemy("walker",Vector3(20,0,20))
	g.spawn_left=10;g.spawn_timer=0.0;g.night_total=42
	g._update_night(0.01)
	check(g.enemies.size()==32 and g.spawn_left==10,"active cap pauses spawning without removing live infected")
	clear_enemies(g)
	s.day=2;s.phase="day";s.hp=0.0
	g._physics_process(0.1)
	check(g.ended and g.ui.mode=="result","player death ends the run immediately")
	g.queue_free();await process_frame

	# 步枪手瞄准延迟/2秒间隔、独立巡逻侧、Shift 切换
	g=await new_game();s=g.state
	s.day=2;s.phase="night";s.warehouse_ammo.rifle=60
	s.add_resident("射手")
	var shooter=s.residents[0]
	shooter.role="rifleman";shooter.post=0;shooter.patrol_side=0;shooter.clip=15;shooter.hp=100.0
	g._update_residents(0.1)
	var guard=g.defenders[shooter.id]
	guard.cooldown=0.0
	var target=g._spawn_enemy("walker",guard.node.position+Vector3(0,0,2.5))
	var clip_before=int(shooter.clip)
	g._update_residents(0.1)
	check(int(shooter.clip)==clip_before,"rifleman does not fire on first sight")
	g._update_residents(0.7)
	check(int(shooter.clip)<clip_before,"rifleman fires after the aim delay")
	var clip_after_first=int(shooter.clip)
	g._update_residents(1.0)
	check(int(shooter.clip)==clip_after_first,"rifleman shot interval is at least two seconds")
	g.set_guard_side(int(shooter.id),3)
	var west_route=g._guard_patrol_info(shooter).route
	check(g.guard_side_for(shooter)==3 and west_route[0].x<0.0 and absf(west_route[0].x)>8.0,"individual guard patrol side moves the route")
	g.ui.close();s.phase="day";g.crouching=false;g.sprint_toggled=false;g.stamina=100.0
	key(g,KEY_SHIFT)
	check(g.sprint_toggled,"Shift press enables running")
	key(g,KEY_SHIFT)
	check(not g.sprint_toggled,"second Shift press returns to walking")
	g.stamina=0.0;key(g,KEY_SHIFT)
	check(not g.sprint_toggled,"running cannot be enabled without stamina")
	g.queue_free();await process_frame

	# 资源循环、修理包、伐木棚、补给与掉落
	g=await new_game();s=g.state
	s.stock.food=100;s.stock.water=100;s.gold=0
	g.recycle_food()
	check(s.gold==10 and s.stock.food==80,"food recycling sells up to 20 food for 10 gold")
	g.recycle_water()
	check(s.gold==15 and s.stock.water==80,"water recycling sells up to 20 water for 5 gold")
	check(s.food_recycled_today==20 and s.water_recycled_today==20,"food and water recycling respect daily caps")
	check(not s.recycle_food().is_empty() and not s.recycle_water().is_empty(),"daily recycling caps reject extra food and water")
	s.day=2;s.gold=1000;s.buy("pistol")
	var level_before=int(s.levels.get("pistol",1))
	s.upgrade_weapon()
	check(int(s.levels.get("pistol",0))==level_before+1,"player weapon upgrade remains available as extra power")
	s.gold=1000;s.repairkits_today=0;s.items.repairkit=0
	g.buy_repairkit()
	check(int(s.items.repairkit)==1,"emergency repair kit can be bought")
	var wall={}
	for candidate in g.walls:
		if candidate.hp>0:wall=candidate;break
	g.player.position=wall.pos+Vector3(0,0,2.0)
	var near=g._nearest_wall(3.0)
	if not near.is_empty():
		wall=near
	wall.hp=float(wall.max_hp)-200.0
	var hp_before=float(wall.hp)
	check(g._try_use_repairkit() and int(s.items.repairkit)==0 and wall.hp>hp_before,"repair kit restores a damaged wall near the player")
	s.safe_level=1;s.gold=2000;s.stock.wood=120;s.stock.metal=60
	var lumber=build(g,"lumber",Vector3(6,0,6))
	check(not lumber.is_empty(),"lumber shed can be built after camp level one")
	s.add_resident("伐木工")
	var worker=s.residents.back()
	check(s.assign_person_job(int(worker.id),"wood").is_empty(),"civilian can be assigned to the lumber shed")
	s.advance_work(240.0)
	var wood_before=int(s.stock.wood)
	s.dawn()
	check(int(s.stock.wood)>=wood_before+5,"lumber shed produces wood at dawn")
	s.day=2;s.phase="day";g.survival.generated_day=1
	g.survival.prepare_day()
	check(count_supply(g)==2,"day two creates two daily supply caches")
	s.day=5;s.phase="day";g.survival.generated_day=4
	g.survival.prepare_day()
	check(count_supply(g)==3,"day five creates three daily supply caches")
	s.day=8;s.phase="day";g.survival.generated_day=7
	g.survival.prepare_day()
	check(count_supply(g)==4,"day eight creates four daily supply caches")
	var food_caches=0;var material_caches=0
	for cache in g.survival.caches:
		if not str(cache.id).begins_with("supply-"): continue
		if cache.loot.has("food") or cache.loot.has("water"): food_caches+=1
		if cache.loot.has("wood") or cache.loot.has("metal"): material_caches+=1
	check(food_caches==1 and material_caches>=1,"daily supply separates food/water from building materials")
	var total2=g.survival._daily_supply_total(2)
	var total8=g.survival._daily_supply_total(8)
	check(int(total2.food)==int(total8.food) and int(total2.wood)==20 and int(total8.wood)==40,"daily supply keeps food flat and raises wood")
	var caches_before=g.survival.caches.size()
	g.survival.enemy_drop({"kind":"runner","id":9001,"pos":Vector3(0,0,20)})
	check(g.survival.caches.size()==caches_before+1,"first runner guarantees a material drop")
	var tendon_before=int(s.stock.get("tendon",0))
	var deposit_note=g.survival.auto_collect_kill_drops()
	check(not deposit_note.is_empty() and int(s.stock.get("tendon",0))==tendon_before+1,"uncollected kill drop is auto-deposited at dawn")
	s.completed["drop_first_runner"]=true;s.completed["drop_dry_runner"]=3
	caches_before=g.survival.caches.size()
	g.survival.enemy_drop({"kind":"runner","id":9002,"pos":Vector3(0,0,20)})
	check(g.survival.caches.size()==caches_before+1,"three dry runner kills force a material drop")
	s.day=3;s.phase="day";g.street.clear_raiders();g.street.generated_day=0;g.street.prepare_day()
	check(g.street.raiders.size()==5 and g.street._grenadier_count()==1,"day three gang has five raiders and one grenadier")
	s.day=10;s.phase="day";g.street.clear_raiders();g.street.generated_day=0;g.street.prepare_day()
	check(g.street.raiders.size()==12 and g.street._grenadier_count()==3,"day ten gang has twelve raiders and three grenadiers")
	g.queue_free();await process_frame
	print("V052 OPTIMIZATION: %d failures" % failures)
	quit(0 if failures==0 else 1)
