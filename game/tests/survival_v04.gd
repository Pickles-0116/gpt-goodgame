extends SceneTree

var g
var failures=0

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func build(id: String, at: Vector3) -> Dictionary:
	g.aim=at
	g.start_build(id)
	g._place_build()
	g._cancel_build()
	for structure in g.placed_buildings:
		if structure.id==id and structure.pos==at:return structure
	return {}

func people_waiting() -> int:
	var count: int=g.followers.size()
	for p in g.pois:count+=int(p.people)
	return count

func run() -> void:
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_physics_process(false)
	g.ui.close()
	g.save_path="user://test-survival-v04.json"
	var s=g.state
	check(people_waiting()==2 and s.gold==500,"new game has two people on the map and original budget")
	g._search_poi(g.pois[0])
	var first_id: String=g.followers[0].survivor_id
	g.player.position=Vector3(0,0,4)
	for f in g.followers:f.node.position=g.player.position
	Input.action_press("interact")
	g._update_interaction(0.0)
	Input.action_release("interact")
	g._update_interaction(0.0)
	check(s.residents.size()==2 and s.residents[0].survivor_id==first_id and g.followers.is_empty(),"admission keeps the same person identity")
	check(g.pois[0].loot.is_empty(),"initial container exhausted")
	g._dawn()
	var after_dawn=people_waiting()
	check(after_dawn in [1,2] and g.pois[0].loot.is_empty() and g.survival.caches.size()==2,"day two generates two supply caches and limited rescues")
	s.gold=3000
	s.stock.wood=50;s.stock.metal=20;s.stock.rubber=6;s.stock.cloth=10;s.stock.medical=8
	var bench=build("bench",Vector3(6,0,4))
	var aid=build("aid",Vector3(-6,0,-6))
	check(not bench.is_empty() and not aid.is_empty(),"build menu places bench and aid station in the world")
	g.begin_night()
	g._update_night(3.0)
	check(g.enemies[0].kind=="runner","night two guarantees a runner")
	var runner=g.enemies[0]
	g._damage_enemy(runner,1000)
	g._damage_enemy(runner,1000)
	check(g.survival.caches.size()==3,"death produces a material drop on the first runner")
	g.survival.collect(g.survival.caches.back())
	s.deposit()
	check(int(s.stock.tendon)==1 and g.survival.begin_craft("foam",bench),"looted and deposited tendon starts foam crafting")
	g.survival.update_craft(5)
	g.save_game()
	g.load_game()
	await process_frame
	check(g.survival.craft.left==5 and int(s.stock.tendon)==0,"reload preserves materials already reserved and remaining work")
	g.survival.update_craft(5)
	check(s.items.foam==1,"recipe completes exactly once")
	s.phase="day"
	g.aim=Vector3(4,0,-16)
	g.start_build("foam");g._place_build();g._cancel_build()
	s.phase="night"
	g._spawn_enemy("walker",Vector3(4,0,-16))
	g._update_traps(0.01)
	check(g.traps.size()==1 and g.traps[0].active and s.items.foam==0,"placed foam trap activates without exploding")
	g.save_game();g.load_game();await process_frame
	check(g.traps[0].active and g.traps[0].left==8,"active trap survives reload without reset")
	g._update_traps(8)
	check(g.traps.is_empty(),"foam ends once")
	var brute=g._spawn_enemy("brute",Vector3(6,0,-17))
	g._damage_enemy(brute,1000)
	g.survival.collect(g.survival.caches.back());s.deposit()
	for b in g.placed_buildings:
		if b.id=="bench":bench=b
		if b.id=="aid":aid=b
	check(g.survival.begin_craft("plate",bench),"brute drop enables plate")
	g.survival.update_craft(15)
	s.phase="day";g.player.position=Vector3(6,0,-10)
	g.survival.install_plate()
	var wall=g._nearest_wall(4.5)
	var wall_hp: float=wall.hp
	brute=g._spawn_enemy("brute",Vector3(6,0,-14.0))
	g._update_enemy(brute,0.9)
	check(wall.get("plated",false) and wall.hp==wall_hp-45,"installed plate reduces brute wall damage")
	g.survival.buy_supply("hemostat")
	g.survival.hurt(25,"brute")
	check(g.survival.health.bleed==2 and g.survival.start_treatment("hemostat"),"heavy injury selects appropriate field treatment")
	g.player.position.x+=1
	g.survival.update_treatment(2)
	check(s.items.hemostat==1 and g.survival.health.bleed==2,"movement cancels aid without using supplies")
	g.survival.start_treatment("hemostat");g.survival.update_treatment(2)
	check(s.items.hemostat==0 and g.survival.health.bleed==0 and g.survival.health.wound,"field treatment stabilizes wound without curing it")
	g._dawn()
	check(people_waiting()<=2 and g.pois[0].loot.is_empty(),"unrescued people occupy slots across days")
	check(g.survival.toxic_open and not g._blocked(g.survival.VENT_SITE,0.38),"optional toxic zone has accessible exterior shutoff")
	g.player.position=g.survival.TOXIC_SITE
	g.survival.update(3)
	check(g.survival.health.poison>20,"toxic site causes exposure")
	g.player.position=g.survival.VENT_SITE
	check(g.survival.interact(g.player.position,true) and g.survival.vented,"exterior control shuts down poison source")
	g.player.position=g.survival.TOXIC_SITE
	var poison: float=g.survival.health.poison
	g.survival.update(1)
	check(g.survival.health.poison<poison,"ventilation makes the cache reachable without further exposure")
	check(g.survival.upgrade_aid(aid),"existing aid station upgrades to clinic")
	g.player.position=aid.pos+Vector3(0,0,2)
	g.survival.start_treatment("care",aid);g.survival.update_treatment(8)
	check(g.survival.health.poison==0 and not g.survival.health.wound,"clinic finishes treatment")
	var patient=s.residents[0]
	patient.hp=45
	g.survival.admit_patient(patient,aid)
	var care_post: Vector3=g.survival.patient_post(patient)
	g.survival.advance_patient(patient,care_post,care_post,30)
	check(patient.hp==80 and not patient.has("care") and patient.survivor_id==first_id,"resident care restores health and preserves identity")
	g.save_game();g.load_game();await process_frame
	check(g.survival.vented and g.survival.health.poison==0 and s.residents[0].survivor_id==first_id,"world, health and identity persist together")
	g.queue_free()
	await process_frame
	print("V04 SURVIVAL: %d failures" % failures)
	quit(0 if failures==0 else 1)
