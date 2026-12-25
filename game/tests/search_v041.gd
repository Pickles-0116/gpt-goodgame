extends SceneTree

var g
var failures=0

func _init() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1

func tap_e() -> void:
	Input.action_press("interact")
	g._update_interaction(0.0)
	Input.action_release("interact")
	g._update_interaction(0.0)

func run() -> void:
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.ui.close();g.set_physics_process(false)
	g.save_path="user://test-search-v041.json"
	var counts={}
	var accessible=true
	for site in g.small_sites:
		counts[site.kind]=int(counts.get(site.kind,0))+1
		accessible=accessible and not g._blocked(site.pos,0.38)
	print("SMALL SITE COUNTS ",counts)
	check(counts.size()==4 and g.small_sites.size()>=16 and accessible,"street container types have accessible standing points")
	var car: Dictionary={}
	for site in g.small_sites:
		if site.kind=="car":car=site;break
	var car_id: String=car.id
	g.player.position=car.pos
	tap_e()
	g._update_interaction(0.3)
	check(g.search_active and car.loot.food==1 and "翻找" in g.interaction_hint,"car has a short search with no early award")
	g.player.position=Vector3(0,0,6)
	g._update_interaction(0.5)
	check(not g.search_active and g.search_progress==0 and car.loot.food==1,"leaving cancels search and keeps loot in place")
	g.player.position=car.pos
	g.state.bag={"wood":80}
	tap_e();g._update_interaction(1.0)
	check(car.opened and car.loot.food==1,"full bag leaves searched loot behind")
	g.state.bag.clear()
	tap_e();g._update_interaction(1.0)
	check(car.loot.is_empty() and int(g.state.bag.food)==1 and "已搜空" in g.interaction_hint,"returning collects the smaller reward exactly once")
	g.save_game()
	check(g.load_game(),"search state saved and loaded")
	await process_frame
	for site in g.small_sites:
		if site.id==car_id: car=site;break
	g.player.position=car.pos
	tap_e();g._update_interaction(1.0)
	check(car.loot.is_empty() and int(g.state.bag.food)==1,"reload does not refill exhausted trunk")
	var home=g.pois[0]
	g.player.position=home.pos
	tap_e();g._update_interaction(0.9)
	check(g.search_active and home.loot.food==6,"large site takes longer than trunk")
	g._update_interaction(0.6)
	check(not g.search_active and home.loot.is_empty() and g.followers.size()==2,"large search still receives supplies and recruits")
	g.begin_night()
	for site in g.small_sites:
		if not site.loot.is_empty():g.player.position=site.pos;break
	tap_e();g._update_interaction(1.0)
	check(not g.search_active,"daytime searches remain inactive at night")
	g.queue_free()
	await process_frame
	print("V041 SEARCH: %d failures" % failures)
	quit(0 if failures==0 else 1)
