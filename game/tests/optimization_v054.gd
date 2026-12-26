extends SceneTree

const Catalog = preload("res://scripts/catalog.gd")
var failures=0
var checks=0

func check(ok: bool, label: String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func _init() -> void: call_deferred("run")

func new_game() -> Node:
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_physics_process(false)
	g.ui.close()
	return g

func has_kill_metal(g) -> bool:
	for cache in g.survival.caches:
		if str(cache.id).begins_with("kill-") and int(cache.loot.get("metal",0))>0:return true
	return false

func run() -> void:
	var g=await new_game()
	var s=g.state
	s.day=2;s.phase="day";s.residents.clear()
	var early=g.survival._daily_supply_total(2)
	s.day=8
	var late=g.survival._daily_supply_total(8)
	check(int(early.metal)==2 and int(late.metal)==12,"daily metal supply is low early and high late")
	check(int(early.wood)==20 and int(late.wood)==40 and int(early.food)==int(late.food),"daily supply keeps wood/food rules")
	check(g.survival._daytime_ammo_chance(4)==0.0 and g.survival._daytime_ammo_chance(5)>0.0 and g.survival._daytime_ammo_chance(8)>g.survival._daytime_ammo_chance(5),"daytime ammo chance unlocks midgame and rises late")
	check(g.survival.metal_drop_chance(2)<g.survival.metal_drop_chance(8),"zombie metal drop chance rises with day")
	s.day=8;s.phase="day";s.residents.clear();g.survival.generated_day=7
	var found=false
	for seed in range(1,40):
		g.loot_rng.seed=seed
		g.survival._spawn_daily_supplies(8)
		for cache in g.survival.caches:
			if str(cache.id).begins_with("supply-") and int(cache.loot.get("ammo9",0))==150 and int(cache.loot.get("ammo_rifle",0))==48:
				found=true;break
		if found:break
	check(found,"mid/late daily supply can include a bullet cache with 150 9mm and 48 rifle rounds")
	g.survival.clear_daily_supplies()
	s.day=8
	var metal_found=false
	for seed in range(1,60):
		g.loot_rng.seed=seed
		g.survival.enemy_drop({"kind":"walker","id":7000+seed,"pos":Vector3(0,0,20)})
		if has_kill_metal(g):
			metal_found=true;break
	check(metal_found,"infected can drop metal at night without replacing rare parts")
	g.street.clear_raiders()
	s.day=8
	var raider=g.street._spawn(Vector3(0,0,10),[Vector3(0,0,10)],0,"hunter")
	g.street.damage(raider,99999)
	check(not g.street.drops.is_empty() and int(g.street.drops.back().loot.get("metal",0))==3,"midgame gang loot metal scales by day")
	g.queue_free();await process_frame
	print("V054 OPTIMIZATION: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
