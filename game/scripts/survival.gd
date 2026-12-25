extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")
const World = preload("res://scripts/world_builder.gd")
const SUPPLY_SITES = [Vector3(-19,0,-8), Vector3(19,0,9), Vector3(-17,0,21), Vector3(19,0,-19)]
const RESCUE_SITES = ["near_home", "shelter", "depot", "market", "water"]
const TOXIC_SITE = Vector3(32,0,-29)
const VENT_SITE = Vector3(39,0,-29)
const MED_TIME = {"bandage":3.0,"hemostat":2.0,"cleanser":3.0,"medkit":1.5,"painkiller":1.0,"antibiotic":2.0,"antidote":3.0,"meal":2.0,"care":8.0}

var game
var serial = 1
var generated_day = 1
var supply_note = ""
var rescue_note = ""
var caches: Array = []
var craft: Dictionary = {}
var treatment: Dictionary = {}
var health = {"bleed":0, "bleed_left":0.0, "wound":false, "pollution":0.0, "infection_wait":0.0, "infection":false, "pain":0.0, "suppressed_pain":0.0, "suppressed_infection":0.0, "poison":0.0}
var vented = false
var toxic_open = false
var hazard: Node3D
var lights: Array = []

func add_survivor(poi: Dictionary) -> void:
	var names = ["林舟","许安","陈禾","江岚","沈川","周宁","叶雨","陆然","苏晓","方岑","程林","夏遥"]
	if not poi.has("survivors"):
		poi.survivors = []
	poi.survivors.append({"id":"rescue-%d" % serial,"name":names[(serial-1)%names.size()]})
	serial += 1

func seed_waiting_people() -> void:
	for poi in game.pois:
		var count = int(poi.people)
		if not poi.has("survivors"):
			for i in range(count): add_survivor(poi)
			if count == 0: poi.survivors = []
		poi.people = poi.survivors.size()
		game._refresh_poi(poi)

func prepare_day() -> void:
	if game.state.phase != "day" or generated_day >= game.state.day:
		return
	generated_day = game.state.day
	seed_waiting_people()
	var waiting: int = game.followers.size()
	for poi in game.pois: waiting += int(poi.people)
	var target = 2 if game.rng.randf() < 0.35 else 1
	var sites = RESCUE_SITES.duplicate()
	# Use the run's random generator so the day's assignments can be reproduced in QA.
	for i in range(sites.size()-1,0,-1):
		var j: int = game.rng.randi_range(0,i)
		var swap = sites[i]
		sites[i] = sites[j]
		sites[j] = swap
	for site in sites:
		if waiting >= target: break
		for poi in game.pois:
			if poi.id == site and int(poi.people) == 0:
				add_survivor(poi)
				poi.people = poi.survivors.size()
				game._refresh_poi(poi)
				waiting += 1
				break
	var places: Array[String] = []
	for poi in game.pois:
		if int(poi.people) > 0: places.append(poi.name.substr(3))
	rescue_note = "求助：" + ("、".join(places) if not places.is_empty() else "暂无新的求助地点")
	var index = (generated_day-2) % SUPPLY_SITES.size()
	var need: int = game.state.residents.size()+1
	var stock = {"food":maxi(6,need), "water":maxi(6,need), "wood":14, "metal":3}
	if generated_day % 2 == 0:
		stock.merge({"rubber":4,"cloth":4,"bandage":1})
	else:
		stock.merge({"medical":2,"ammo9":18})
	spawn_cache("supply-%d" % generated_day, game._valid_enemy_position(SUPPLY_SITES[index],0.5), stock,"新到补给")
	supply_note = "浅蓝点：第%d天新补给" % generated_day
	if generated_day >= 3 and not toxic_open:
		open_toxic_site()

func spawn_cache(id: String, at: Vector3, loot: Dictionary, title: String) -> void:
	var node = Node3D.new()
	game.world.add_child(node)
	node.position = at
	var color = Color("79c8c0") if id.begins_with("supply") else Color("ddba75")
	World.box(node,Vector3(0,0.22,0),Vector3(0.82,0.44,0.66),Color("5b5749"))
	World.box(node,Vector3(0,0.45,0),Vector3(0.86,0.08,0.70),color)
	World.ring(node,Vector3(0,0.07,0),0.87,color)
	caches.append({"id":id,"pos":at,"loot":loot.duplicate(),"title":title,"node":node})

func enemy_drop(enemy: Dictionary) -> void:
	if enemy.kind == "runner":
		spawn_cache("kill-%d" % int(enemy.id),enemy.pos,{"tendon":1},"跑者韧腱")
	elif enemy.kind == "brute":
		spawn_cache("kill-%d" % int(enemy.id),enemy.pos,{"bone":2},"破墙者骨甲片")
	elif enemy.kind == "armored" and game.rng.randf() < 0.5:
		spawn_cache("kill-%d" % int(enemy.id),enemy.pos,{"bone":1},"护甲感染者骨甲片")

func collect(cache: Dictionary) -> void:
	var gained: Array[String] = []
	for id in cache.loot.keys():
		var count = 0
		while int(cache.loot[id]) > 0 and game.state.loot(id,1):
			cache.loot[id] -= 1
			count += 1
		if count > 0: gained.append("%s +%d" % [Catalog.RES_NAMES.get(id,id),count])
		if int(cache.loot[id]) <= 0: cache.loot.erase(id)
	if cache.loot.is_empty():
		cache.node.queue_free()
		caches.erase(cache)
	game.ui.toast("随身容量不足，物资留在原处" if gained.is_empty() else "  ".join(gained))

func open_toxic_site() -> void:
	toxic_open = true
	spawn_cache("toxic-locker",TOXIC_SITE,{"medical":5,"antidote":2,"hemostat":2,"metal":5},"受污染的医疗储柜")
	show_hazard()

func show_hazard() -> void:
	if not toxic_open or vented: return
	hazard = Node3D.new()
	game.world.add_child(hazard)
	hazard.position = TOXIC_SITE
	World.ring(hazard,Vector3(0,0.13,0),5.0,Color("a4b958"))
	World.ring(hazard,Vector3(0,0.14,0),4.6,Color("6c883e"))
	var vapor=CPUParticles3D.new()
	hazard.add_child(vapor)
	vapor.position.y=0.4
	vapor.amount=28
	vapor.lifetime=3.0
	vapor.preprocess=2.0
	vapor.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	vapor.emission_sphere_radius=2.5
	vapor.gravity=Vector3(0.13,0.22,0.06)
	var cloud=SphereMesh.new()
	cloud.radius=0.65;cloud.height=1.3;cloud.radial_segments=7;cloud.rings=4
	var material=StandardMaterial3D.new()
	material.albedo_color=Color(0.52,0.60,0.20,0.18)
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud.material=material;vapor.mesh=cloud
	var fade=Gradient.new()
	fade.set_color(0,Color.WHITE);fade.set_color(1,Color(1,1,1,0));vapor.color_ramp=fade
	World.box(hazard,VENT_SITE-TOXIC_SITE+Vector3(0,0.65,0),Vector3(0.8,1.3,0.65),Color("539c95"))

func interact(at: Vector3, pressed: bool) -> bool:
	if toxic_open and not vented and at.distance_to(VENT_SITE)<2.3:
		game.interaction_hint = "[E] 启动外侧排风，清除储柜周围毒雾"
		if pressed:
			vented = true
			if is_instance_valid(hazard): hazard.queue_free()
			game.ui.toast("排风已启动，储柜周围可以安全通过")
		return true
	for cache in caches:
		if at.distance_to(cache.pos) < 2.4:
			game.interaction_hint = "[E] 领取 %s%s" % [cache.title," · 毒雾！外侧有排风开关" if cache.id=="toxic-locker" and not vented else ""]
			if pressed: collect(cache)
			return true
	for building in game.placed_buildings:
		if float(building.hp) <= 0 or at.distance_to(building.pos) >= 3.2: continue
		if building.id=="repair":
			game.interaction_hint = "[E] 查看自动维修站"
			if pressed: game.ui.show_repair_station(building)
			return true
		if building.id in ["aid","clinic","bench","cook"]:
			game.interaction_hint = "[E] 使用 " + str(Catalog.BUILDINGS[building.id].name)
			if pressed: game.ui.show_facility(building)
			return true
	return false

func buy_supply(id: String) -> void:
	var price = int(Catalog.LOGISTICS[id].price)
	if game.state.gold < price:
		game.ui.toast("金币不足，需要%d金币" % price)
		return
	var account: Dictionary = game.state.stock if id in ["food","water"] else game.state.items
	game.state.gold -= price
	account[id] = int(account.get(id,0))+1
	game.ui.toast("已采购 " + str(Catalog.RES_NAMES[id]))

func begin_craft(id: String, building: Dictionary) -> bool:
	if not craft.is_empty():
		game.ui.toast("已有一项制作正在进行")
		return false
	if float(building.hp)<=0 or (id=="meal" and building.id!="cook") or (id!="meal" and building.id!="bench"):
		return false
	var recipe: Dictionary = Catalog.RECIPES[id]
	for key in recipe.cost:
		if int(game.state.stock.get(key,0)) < int(recipe.cost[key]):
			game.ui.toast("仓库缺少 " + str(Catalog.RES_NAMES[key]) + "。" + str(recipe.detail))
			return false
	for key in recipe.cost: game.state.stock[key] -= recipe.cost[key]
	craft = {"id":id,"uid":building.uid,"left":recipe.seconds,"cost":recipe.cost.duplicate()}
	game.ui.toast("开始制作 " + str(Catalog.RES_NAMES[id]))
	return true

func cancel_craft() -> void:
	if craft.is_empty(): return
	for key in craft.cost:
		game.state.stock[key] = int(game.state.stock.get(key,0)) + int(craft.cost[key])
	craft.clear()
	game.ui.toast("制作取消，材料已退回仓库")

func update_craft(delta: float) -> void:
	if craft.is_empty(): return
	var station_exists = false
	for building in game.placed_buildings:
		if int(building.get("uid",0)) == int(craft.uid) and float(building.hp)>0:
			station_exists = true
			break
	if not station_exists:
		cancel_craft()
		return
	craft.left -= delta
	if float(craft.left) > 0: return
	var id: String = craft.id
	game.state.items[id] = int(game.state.items.get(id,0))+int(Catalog.RECIPES[id].amount)
	craft.clear()
	game.ui.toast("制作完成 · " + str(Catalog.RES_NAMES[id]))

func install_plate() -> void:
	var wall: Dictionary = game._nearest_wall(4.5)
	if game.state.phase != "day" or wall.is_empty() or wall.id != "wall":
		game.ui.toast("白天靠近要安装护板的围墙")
		return
	if wall.get("plated",false) or int(game.state.items.get("plate",0)) == 0:
		game.ui.toast("该墙已装护板，或库存没有护板")
		return
	game.state.items.plate -= 1
	wall.plated = true
	decorate_plate(wall)
	game.ui.toast("护板已安装 · 破墙者对这段墙的伤害降低25%")

func decorate_plate(wall: Dictionary) -> void:
	World.box(wall.node,Vector3(0,0.77,-0.36),Vector3(1.58,0.78,0.12),Color("64767b"))

func upgrade_aid(station: Dictionary) -> bool:
	if station.id != "aid" or station.hp<=0 or game.state.phase!="day": return false
	var error: String = game.state.pay_build("clinic")
	if not error.is_empty():
		game.ui.toast(error)
		return false
	var ratio = float(station.hp)/float(station.max_hp)
	station.id = "clinic"
	station.max_hp = float(Catalog.BUILDINGS.clinic.hp)
	station.hp = ratio*station.max_hp
	station.node.queue_free()
	station.node = World.structure(game.world,"clinic",station.pos)
	if station.vertical: station.node.rotation.y = PI/2
	for building in game.state.buildings:
		if int(building.uid)==int(station.uid):
			building.id = "clinic"
			building.hp = station.hp
	game.ui.toast("医疗站已升级")
	return true

func resident_capacity(person: Dictionary) -> float:
	return 80.0 if person.role=="civilian" else 100.0 if person.role=="rifleman" else 120.0

func admit_patient(person: Dictionary, station: Dictionary) -> void:
	if person.hp>=resident_capacity(person) or person.training or person.has("care") or station.hp<=0:
		game.ui.toast("该居民目前不能安排护理")
		return
	var occupied=0
	for resident in game.state.residents:
		if int(resident.get("care",{}).get("uid",0))==int(station.uid): occupied+=1
	if occupied>=(2 if station.id=="clinic" else 1):
		game.ui.toast("没有空余护理位")
		return
	if int(game.state.stock.get("medical",0))<=0:
		game.ui.toast("仓库缺少医疗辅料")
		return
	game.state.stock.medical-=1
	person.care={"uid":station.uid,"left":30.0 if station.id=="clinic" else 50.0}
	game.ui.toast(str(person.name)+"前往护理，暂时离开岗位")

func patient_post(person: Dictionary) -> Variant:
	if not person.has("care"): return null
	for station in game.placed_buildings:
		if int(station.get("uid",0))==int(person.care.uid) and station.hp>0:
			return station.pos+Vector3(-0.65 if int(person.id)%2 else 0.65,0,2.1)
	return null

func advance_patient(person: Dictionary, at: Vector3, destination: Variant, delta: float) -> void:
	if not person.has("care"):return
	if destination==null:
		person.erase("care")
		game.state.stock.medical=int(game.state.stock.get("medical",0))+1
		game.ui.toast(str(person.name)+"离开已损毁的护理设施，辅料已退回")
		return
	if at.distance_to(destination)>0.6:return
	person.care.left-=delta
	if person.care.left<=0:
		person.hp=minf(resident_capacity(person),person.hp+40)
		person.erase("care")
		game.ui.toast(str(person.name)+"护理完成，返回原岗位")

func hurt(amount: float, source: String) -> void:
	if not treatment.is_empty():
		treatment.clear()
		game.ui.toast("受到攻击，处理已中断，用品未消耗")
	game.state.hp -= amount
	game._hurt_flash(game.player)
	if game.state.day < 2: return
	var severity = 2 if source == "brute" else 1 if source in ["runner","raider"] else 0
	if severity > 0 and int(health.bleed) < severity:
		health.wound = true
		health.bleed = severity
		health.bleed_left = 40.0 if severity==2 else 35.0
		health.pain = maxf(health.pain,60.0)
		game.ui.toast("重出血 · M 选择止血包" if severity==2 else "伤口出血 · Q 包扎 / M 医疗")

func symptoms() -> String:
	var labels: Array[String] = []
	if int(health.bleed)>0: labels.append("重出血" if int(health.bleed)==2 else "出血")
	if health.infection: labels.append("感染" if health.suppressed_infection<=0 else "感染已抑制")
	elif health.pollution>0: labels.append("伤口污染 %d%%" % int(health.pollution))
	if health.poison>0: labels.append("中毒 %d%%" % int(ceil(health.poison)))
	if health.pain>0: labels.append("疼痛" if health.suppressed_pain<=0 else "止痛中")
	if labels.is_empty() and health.wound: labels.append("已稳定伤口")
	return "、".join(labels) if not labels.is_empty() else "身体状态稳定"

func start_treatment(id: String, station: Dictionary = {}) -> bool:
	if not treatment.is_empty():
		game.ui.toast("正在处理伤情，移动可中断")
		return false
	var count: int = game.state.items.get(id,0)
	if id=="care":
		count = int(game.state.stock.get("medical",0))
		if station.is_empty() or station.hp<=0 or not station.id in ["aid","clinic"]: return false
	if count<=0:
		game.ui.toast("缺少 " + str(Catalog.RES_NAMES.get(id,"医疗辅料")))
		return false
	var useful = false
	match id:
		"bandage": useful = health.bleed == 1 or (health.bleed == 0 and game.state.hp < 100)
		"hemostat": useful = health.bleed > 0
		"cleanser": useful = health.pollution > 0 and not health.infection
		"medkit": useful = game.state.hp<100 or health.bleed==1
		"painkiller": useful = health.pain>0 and health.suppressed_pain<=0
		"antibiotic": useful = health.infection and health.suppressed_infection<=0
		"antidote": useful = health.poison>0
		"meal": useful = game.state.completed.get("meal_day",0)!=game.state.day or game.stamina<100
		"care": useful = health.wound or game.state.hp<100 or (station.id=="clinic" and (health.infection or health.poison>0))
	if not useful:
		game.ui.toast("当前状态不需要这项处理")
		return false
	treatment = {"id":id,"left":MED_TIME[id],"pos":game._pack_pos(game.player.position),"uid":station.get("uid",0)}
	return true

func update_treatment(delta: float) -> void:
	if treatment.is_empty(): return
	var id: String = treatment.id
	var station: Dictionary = {}
	if id == "care":
		for b in game.placed_buildings:
			if int(b.get("uid",0))==int(treatment.uid) and b.hp>0: station=b;break
	if game.player.position.distance_to(game._unpack_pos(treatment.pos))>0.45 or (id=="care" and station.is_empty()):
		treatment.clear()
		game.ui.toast("处理已中断，用品未消耗")
		return
	treatment.left -= delta
	if treatment.left > 0: return
	treatment.clear()
	if id=="care":
		if int(game.state.stock.get("medical",0))<=0: return
		game.state.stock.medical -= 1
		health.bleed=0
		health.pain=0.0
		if station.id=="clinic" or not health.infection:
			health.wound=false
			health.pollution=0.0
			health.infection_wait=0.0
		if station.id=="clinic":
			health.infection=false
			health.poison=0.0
		heal(25)
	else:
		if int(game.state.items.get(id,0))<=0: return
		game.state.items[id] -= 1
		match id:
			"bandage":
				if health.bleed==1: health.bleed=0
				heal(15)
			"hemostat": health.bleed=0
			"cleanser": health.pollution=0.0;health.infection_wait=0.0
			"medkit":
				if health.bleed==1: health.bleed=0
				heal(50)
			"painkiller": health.suppressed_pain=60.0
			"antibiotic": health.suppressed_infection=60.0
			"antidote": health.poison=maxf(0,health.poison-75)
			"meal":
				game.stamina=minf(100,game.stamina+35)
				game.state.completed.meal_day=game.state.day
	game.ui.toast("处理完成 · " + symptoms())

func heal(amount: float) -> void:
	var maximum = 85.0 if health.infection and health.suppressed_infection<=0 else 100.0
	game.state.hp=maxf(game.state.hp,minf(maximum,game.state.hp+amount))

func deploy_flare(at: Vector3, remaining: float = 20.0) -> void:
	var node = Node3D.new()
	game.world.add_child(node)
	node.position = at
	World.ring(node,Vector3(0,0.08,0),1.2,Color("edb46e"))
	var lamp = OmniLight3D.new()
	node.add_child(lamp)
	lamp.position.y = 1.15
	lamp.light_color = Color("ffb971")
	lamp.light_energy = 2.0
	lamp.omni_range = 10.0
	lights.append({"node":node,"left":remaining})

func update(delta: float) -> void:
	update_craft(delta)
	update_treatment(delta)
	for key in ["pain","suppressed_pain","suppressed_infection"]: health[key]=maxf(0,float(health[key])-delta)
	if health.bleed>0:
		var step = minf(delta,health.bleed_left)
		var floor_hp = 1.0 if health.bleed==1 else 0.0
		if game.state.hp>floor_hp: game.state.hp=maxf(floor_hp,game.state.hp-step*(0.2 if health.bleed==1 else 1.0))
		health.bleed_left=maxf(0,health.bleed_left-delta)
		if health.bleed_left<=0: health.bleed=0
	if toxic_open and not vented and game.player.position.distance_to(TOXIC_SITE)<5.0:
		if health.poison==0:game.ui.toast("进入毒雾 · 立即退出，外侧蓝绿控制柜可启动排风")
		health.poison=minf(100,health.poison+12*delta)
		if health.wound and not health.infection: health.pollution=minf(100,health.pollution+20*delta)
	else:
		health.poison=maxf(0,health.poison-1.6*delta)
	if health.poison>=20 and game.state.hp>1: game.state.hp=maxf(1,game.state.hp-delta*health.poison/90.0)
	if health.pollution>60 and not health.infection:
		health.infection_wait+=delta
		if health.infection_wait>=120:
			health.infection=true
			game.ui.toast("伤口感染。抑菌药可暂时缓解，医疗站可治疗")
	if health.infection and health.suppressed_infection<=0: game.state.hp=minf(game.state.hp,85)
	for light in lights.duplicate():
		light.left-=delta
		if light.left<=0:
			light.node.queue_free()
			lights.erase(light)

func snapshot() -> Dictionary:
	var data = {"serial":serial,"generated_day":generated_day,"supply_note":supply_note,"rescue_note":rescue_note,"health":health,"treatment":treatment,"craft":craft,"vented":vented,"toxic_open":toxic_open,"caches":[],"lights":[]}
	for cache in caches:
		data.caches.append({"id":cache.id,"pos":game._pack_pos(cache.pos),"loot":cache.loot,"title":cache.title})
	for light in lights:
		data.lights.append({"pos":game._pack_pos(light.node.position),"left":light.left})
	return data.duplicate(true)

func restore(data: Dictionary) -> void:
	serial=int(data.get("serial",1))
	generated_day=int(data.get("generated_day",game.state.day))
	supply_note=data.get("supply_note","")
	rescue_note=data.get("rescue_note","")
	health.merge(data.get("health",{}),true)
	treatment=data.get("treatment",{})
	craft=data.get("craft",{})
	vented=bool(data.get("vented",false))
	toxic_open=bool(data.get("toxic_open",false))
	for cache in data.get("caches",[]): spawn_cache(cache.id,game._unpack_pos(cache.pos),cache.loot,cache.title)
	for light in data.get("lights",[]): deploy_flare(game._unpack_pos(light.pos),float(light.left))
	show_hazard()
	seed_waiting_people()
	for follower in game.followers:
		if str(follower.get("survivor_id", "")).is_empty():
			follower.survivor_id="rescue-%d" % serial
			serial+=1
