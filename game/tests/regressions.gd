extends SceneTree

const State = preload("res://scripts/game_state.gd")
var failures: Array[String] = []
var checks = 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message);printerr("FAIL: "+message)
	else: print("PASS: "+message)

func _init() -> void:
	call_deferred("run")

func key(g, code: Key) -> void:
	var event=InputEventKey.new();event.keycode=code;event.pressed=true
	g._unhandled_input(event)

func empty_enemies(g) -> void:
	for e in g.enemies: e.node.queue_free()
	g.enemies=[]

func building(g, id: String, at: Vector3, uid: int) -> Dictionary:
	var record={"id":id,"pos":at,"hp":400.0,"max_hp":400.0,"uid":uid,"node":g.World.structure(g.world,id,at)}
	g.placed_buildings.append(record)
	g.state.buildings.append({"id":id,"uid":uid,"hp":400.0})
	return record

func actor_count(p) -> int:
	var count=0
	for child in p.marker.get_children():
		if child is Node3D and child.get_meta("is_actor",false) and child.visible: count+=1
	return count

func button_with(node: Node, text: String):
	if node is Button and node.text==text: return node
	for child in node.get_children():
		if child.is_queued_for_deletion(): continue
		var found=button_with(child,text)
		if found!=null: return found
	return null

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.ui.close();g.set_physics_process(false);g.save_path="user://regression_test_save.json"
	g.rng.seed=1234
	var valid=true
	for i in range(120):
		var e=g._spawn_enemy()
		if g._blocked(e.pos,0.45,false): valid=false
	check(valid,"R1 all northern random spawn positions are navigable")
	empty_enemies(g)
	var stuck=g._spawn_enemy("walker",Vector3(0,0,-30));stuck.pos=Vector3(-8,0,-28);stuck.hp=23.0
	var identity=stuck.id;var gold=g.state.gold
	for i in range(16): g._update_enemy(stuck,0.5)
	check(not g._blocked_static(stuck.pos,0.45) and stuck.id==identity and stuck.hp==23.0 and g.state.gold==gold,"R1 stuck recovery keeps enemy identity health and reward state")
	empty_enemies(g)
	g.begin_night()
	for i in range(600):
		if g.state.phase!="night": break
		g._update_night(0.25)
		for e in g.enemies.duplicate():
			if e.pos.length()<20 and not g._segment_rect(e.pos,Vector3(0,0,-13),Vector3(-8,0,-25),Vector2(8,6)): g._damage_enemy(e,100)
	check(g.state.phase=="day" and g.state.total_kills==12 and g.spawn_left==0 and g.enemies.is_empty(),"R1 complete tutorial wave reaches defense range and clears all 12 enemies")
	g.state.day=1
	g.state.gold=10000
	for id in ["pistol","smg","shotgun","rifle"]: g.buy(id)
	g.state.current_weapon="pistol";g.state.clips.shotgun=3;gold=g.state.gold;g.buy("shotgun")
	check(g.state.current_weapon=="shotgun" and g.state.gold==gold and g.state.clips.shotgun==3,"R2 buying an owned gun reequips it without charging or losing its magazine")
	g.state.phase="night";g.state.items.grenade=1;g.player.position=Vector3(0,0,-10);g.aim=Vector3(0,0,-18)
	g._spawn_enemy("walker",Vector3(0,0,-18));g._throw_grenade();g._update_effects(0.6);g.save_game();g.load_game()
	var grenades=0
	for fx in g.effects:
		if fx.type=="grenade" and is_equal_approx(fx.left,0.9): grenades+=1
	check(grenades==1 and g.state.items.grenade==0,"R3 midflight grenade restores with remaining fuse")
	g._update_effects(0.95)
	check(g.enemies.is_empty(),"R3 restored grenade detonates once and damages saved enemy")
	gold=g.state.gold;g._update_effects(1)
	check(g.state.gold==gold,"R3 restored detonation cannot award the same kill twice")
	empty_enemies(g);g.state.phase="day";g.player.position=Vector3(6,0,-10.7);g.aim=Vector3(6,0,-20);g.stamina=100
	key(g,KEY_SPACE)
	check(g.player.position.z>-11.5,"R4 dodge cannot pass through an intact wall")
	g.player.position=Vector3(0,0,-16);g.aim=Vector3(0,0,-25);g.stamina=100
	g._spawn_enemy("walker",Vector3(0,0,-17.35));key(g,KEY_SPACE)
	check(g.player.position.z>-17.0,"R4 dodge cannot pass through an enemy")
	empty_enemies(g)
	check(g._wall_size({"id":"gate","vertical":true,"initial":false})==Vector2(0.75,4.0),"R5 rotated new gate collision follows its four metre model")
	var gate={}
	for w in g.walls:
		if w.id=="gate": gate=w
	check(g._wall_size(gate)==Vector2(6.0,0.75) and is_equal_approx(gate.node.scale.x,1.5),"R5 loaded original gate preserves six metre span")
	var s=State.new();s.add_resident();s.residents[0].job="farm";s.residents[0]["work"]=2.0
	s.train("rifleman");s.advance_training(11);s.dawn()
	check(s.stock.food==6 and s.count_role("rifleman")==1,"R6 completed farm output survives retraining and dawn consumption")
	s=State.new();s.add_resident();s.buildings=[{"id":"farm","hp":300},{"id":"water","hp":350}]
	s.assign_job("farm");s.advance_work(120);s.residents[0].job="water";s.advance_work(180);s.train("rifleman")
	var restored=State.new();restored.restore(s.snapshot());restored.dawn()
	check(restored.stock.food==6 and restored.stock.water==7 and restored.training.size()==1,"R6 both production types survive save and training across dawn")
	s=State.new();s.add_resident();s.gold=500;s.train("rifleman");s.residents.clear();s.advance_training(0.1)
	check(s.gold==500 and s.training.is_empty(),"Training death immediately refunds the paid fee")
	s=State.new();s.add_resident("Before save");s.save_to("user://regression_residents.json");restored=State.new();restored.load_from("user://regression_residents.json")
	check(typeof(restored.next_resident_id)==TYPE_INT and typeof(restored.residents[0].id)==TYPE_INT,"Loading preserves integer resident identifiers for recruitment and placement")
	g.state=State.new();g.state.add_resident();var farm=building(g,"farm",Vector3(8,0,5),771)
	g.state.assign_job("farm");g._physics_process(60);g._destroy_structure(farm);g._physics_process(60)
	var person=g.state.residents[0]
	check(person.job=="idle" and float(person.get("work",0))<=1.01,"R7 destruction stops the assigned production job")
	g.state=State.new();g.followers=[]
	var poi=g.pois[0];poi.loot={};poi.people=2
	g.state.beds=1;g._search_poi(poi)
	check(actor_count(poi)==1,"R8 partial rescue displays exactly the remaining survivor")
	poi.loot={};poi.people=0;poi.survivors=[];g._search_poi(poi);g._dawn()
	check(poi.loot.is_empty(),"R8 dawn does not refill an exhausted container")
	poi.people=0;poi.survivors=[];poi.loot={};g.save_game();g.load_game();poi=g.pois[0]
	check(not poi.marker.visible and actor_count(poi)==0,"R8 loading an exhausted point hides original survivors and crate")
	g.state.items.trap=2;g.player.position=Vector3(0,0,6);g.aim=Vector3(-4,0,-16)
	g.start_build("trap");g._place_build();g._place_build()
	check(g.traps.size()==1 and g.state.items.trap==1,"R9 repeated placement cannot stack traps on the same cell")
	g._cancel_build();g.player.position=Vector3(-4,0,-15)
	if not g.traps.is_empty(): g._recover_trap(g.traps[0])
	check(g.traps.is_empty() and g.state.items.trap==2,"R10 daytime recovery returns one unused trap")
	g.ended=true;g.ui.show_result(false);g.ui.close()
	check(g.ui.is_open,"R11 result panel cannot be dismissed into a frozen scene")
	key(g,KEY_ESCAPE);key(g,KEY_P)
	check(g.ui.is_open and button_with(g.ui.modal_body,"重新开始")!=null,"R11 pause and escape preserve the result recovery actions")
	g.save_path="user://nonexistent_regression_save.json"
	var load_button=button_with(g.ui.modal_body,"读取最近保存")
	if load_button!=null: load_button.pressed.emit()
	check(g.ui.is_open and button_with(g.ui.modal_body,"重新开始")!=null,"R11 failed load keeps the restart action reachable")
	var corrupt=FileAccess.open("user://regression_invalid_save.json",FileAccess.WRITE);corrupt.store_string('{"gold":123}');corrupt.close()
	var original_gold=g.state.gold;g.save_path="user://regression_invalid_save.json"
	check(not g.load_game() and g.state.gold==original_gold and g.ui.is_open,"R11 incomplete save is rejected without replacing the current result or state")
	g.ended=false;g.ui.close();g.state.phase="day";g.state.day_time=2.0;g.state.items.trap=1;g.aim=Vector3(-4,0,-16)
	g.start_build("trap");g._physics_process(3.0)
	check(g.state.phase=="day" and g.state.day_time==2.0 and g.build_mode=="trap","R12 build preview pauses the simulation before nightfall")
	g.aim=Vector3(8,0,-16);g._update_ghost()
	check(g.ghost.position==Vector3(8,0,-16),"R12 placement preview still updates while time is paused")
	g._cancel_build();g.save_path="user://regression_test_save.json";g.state.phase="night";g.save_game();g.save_path="user://regression_day_save.json";g._dawn();g.save_path="user://regression_test_save.json";g.load_game()
	check(g.environment.environment.background_color.is_equal_approx(Color("172e37")) and g.environment.environment.fog_light_color.is_equal_approx(Color("314c50")) and g.environment.environment.ambient_light_color.is_equal_approx(Color("a2bfc1")),"P3 night load restores sky fog and ambient colour")
	g.state.phase="night";empty_enemies(g);building(g,"house",Vector3(0,0,-16),772)
	var target=g._spawn_enemy("walker",Vector3(0,0,-20))
	check(not g._defense_target(Vector3(0,0,-10),20,Vector3.FORWARD).is_empty(),"P3 camp house no longer blocks defender target acquisition")
	g._hitscan(Vector3(0,1.1,-10),Vector3.FORWARD,20,100,Color.WHITE)
	check(target.hp<=0 and g.enemies.is_empty(),"P3 camp house no longer blocks personal and defender bullets")
	var blast_target=g._spawn_enemy("walker",Vector3(0,0,-20))
	g._explode(Vector3(0,0,-13),10,100,100)
	check(blast_target.hp==60.0,"P3 camp house still blocks blast damage")
	empty_enemies(g)
	g.state.add_resident();g.state.gold=1000;g.state.train("rifleman");g.state.advance_training(11);g.state.residents[0].post=0;g.state.warehouse_ammo.rifle=60
	var cover=building(g,"house",Vector3(-5,0,-15),773);empty_enemies(g);target=g._spawn_enemy("walker",Vector3(-5,0,-19))
	for i in range(12): g._update_residents(1)
	check(target.hp<=0 and g.enemies.is_empty() and g.state.residents[0].clip<15,"P3 camp house no longer blocks defenders' firing lane")
	g._destroy_structure(cover)
	for i in range(12): g._update_residents(1)
	check(g.enemies.is_empty(),"P3 destroyed camp house leaves no lingering target")
	g.state.phase="day";g.state.weapons=[];g.state.current_weapon="melee";g.state.bag={"wood":10};g.ui.close();key(g,KEY_ENTER)
	check(g.state.phase=="day" and g.ui.is_open,"Early night asks for confirmation with undeposited supplies and no gun ammunition")
	print("REGRESSIONS: %d checks, %d failures" % [checks,failures.size()])
	g.queue_free();await process_frame
	quit(0 if failures.is_empty() else 1)
