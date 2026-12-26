extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")
var gold = 500
var day = 1
var phase = "day"
var hp = 100.0
var core_hp = 1000.0
var day_time = 240.0
var stock = {"food":6, "water":6, "wood":0, "metal":0}
var bag = {}
var items = {"grenade":0, "trap":0, "foam":0, "repairkit":0, "medkit":0, "robot":0}
var ammo = {"9mm":0, "rifle":0, "shell":0}
var warehouse_ammo = {"9mm":0, "rifle":0, "shell":0}
var weapons: Array = []
var levels = {}
var clips = {}
var current_weapon = "melee"
var residents: Array = []
var training: Array = []
var rewarded: Array = []
var completed = {}
var buildings: Array = []
var beds = 2
var shortage = 0
var total_kills = 0
var next_resident_id = 1
var world_save = {}
var safe_level = 0
var auto_repair_enabled = true
var wood_packs_today = 0
var night_side_choice = ""
var food_recycled_today = 0
var water_recycled_today = 0
var repairkits_today = 0

func buy(id: String, warehouse: bool = false) -> String:
	if Catalog.WEAPONS.has(id):
		if id in weapons:
			current_weapon = id
			return ""
		var price = int(Catalog.WEAPONS[id].price)
		if gold < price:
			return "金币不足，需要 %d 金币" % price
		gold -= price
		weapons.append(id)
		levels[id] = 1
		clips[id] = 0
		current_weapon = id
		return ""
	if Catalog.SUPPLIES.has(id):
		var d = Catalog.SUPPLIES[id]
		if gold < d.price:
			return "金币不足"
		gold -= int(d.price)
		if id == "medkit":
			items.medkit += 1
		elif warehouse:
			warehouse_ammo[d.ammo] += int(d.amount)
		else:
			ammo[d.ammo] += int(d.amount)
		return ""
	return "该物品不能采购；战术道具需要白天探索获取"

func sell_metal(amount: int) -> String:
	amount = int(amount)
	if amount <= 0:
		return "出售数量必须大于 0"
	if amount > int(stock.get("metal", 0)):
		return "废金属不足"
	stock.metal = int(stock.get("metal", 0)) - amount
	gold += amount * Catalog.METAL_SELL_PRICE
	return ""

func transfer_ammo_to_warehouse(ammo_type: String, amount: int = -1) -> String:
	if not ammo.has(ammo_type) or not warehouse_ammo.has(ammo_type):
		return "未知弹药类型"
	var available = int(ammo.get(ammo_type, 0))
	if available <= 0:
		return "主角战斗栏没有这种备用弹药"
	if amount < 0:
		amount = available
	amount = int(amount)
	if amount <= 0:
		return "转入数量必须大于 0"
	if amount > available:
		return "主角备用弹药不足"
	ammo[ammo_type] = available - amount
	warehouse_ammo[ammo_type] = int(warehouse_ammo.get(ammo_type, 0)) + amount
	return ""

func buy_wood_pack() -> String:
	if wood_packs_today >= int(Catalog.WOOD_PACK.daily):
		return "今日应急木材已售完，黎明后再来"
	var price = int(Catalog.WOOD_PACK.price)
	if gold < price:
		return "金币不足，需要 %d" % price
	gold -= price
	stock.wood = int(stock.get("wood", 0)) + int(Catalog.WOOD_PACK.amount)
	wood_packs_today += 1
	return ""

func recycle_food() -> String:
	var bundles=mini(10,mini((20-int(food_recycled_today))/2,int(stock.get("food",0))/2))
	if bundles<=0:return "食物不足或今日回收额度已满"
	var units=bundles*2
	stock.food=int(stock.get("food",0))-units
	food_recycled_today+=units
	gold+=bundles
	return ""

func recycle_water() -> String:
	var bundles=mini(5,mini((20-int(water_recycled_today))/4,int(stock.get("water",0))/4))
	if bundles<=0:return "淡水不足或今日回收额度已满"
	var units=bundles*4
	stock.water=int(stock.get("water",0))-units
	water_recycled_today+=units
	gold+=bundles
	return ""

func buy_repairkit() -> String:
	if repairkits_today>=int(Catalog.REPAIRKIT.daily):return "今日应急加固包已售罄"
	var price=int(Catalog.REPAIRKIT.price)
	if gold<price:return "金币不足，需要 %d" % price
	gold-=price;repairkits_today+=1
	items.repairkit=int(items.get("repairkit",0))+1
	return ""

func expand_camp() -> String:
	if safe_level >= Catalog.CAMP_LEVELS.size() - 1:
		return "营地已达到最大范围"
	var next = Catalog.CAMP_LEVELS[safe_level + 1]
	if gold < int(next.price) or int(stock.get("wood", 0)) < int(next.wood) or int(stock.get("metal", 0)) < int(next.metal):
		return "扩建需要 %d金币 / %d木材 / %d金属" % [int(next.price), int(next.wood), int(next.metal)]
	gold -= int(next.price)
	stock.wood = int(stock.get("wood", 0)) - int(next.wood)
	stock.metal = int(stock.get("metal", 0)) - int(next.metal)
	safe_level += 1
	return ""

func safe_half() -> float:
	var index = clampi(safe_level, 0, Catalog.CAMP_LEVELS.size() - 1)
	return float(Catalog.CAMP_LEVELS[index].half)

func scheduled_night_sides(day_value: int = -1) -> Array:
	var d = day if day_value < 0 else day_value
	if d <= 1:
		return [0]
	if d == 2:
		return [0, 1 if night_side_choice == "east" else 2]
	if d == 3:
		return [0, 1, 2]
	return [0, 1, 2, 3]

func upgrade_weapon() -> String:
	if current_weapon == "melee":
		return "请先装备需要升级的枪械"
	var level = int(levels[current_weapon])
	if level >= 3:
		return "武器已满级"
	if day <= 1 or (level == 2 and day <= 3):
		return "需要守住更多夜晚才能升级"
	var price = 200 if level == 1 else 450
	if gold < price:
		return "金币不足，需要 %d" % price
	gold -= price
	levels[current_weapon] = level + 1
	return ""

func add_resident(person_name: String = "", survivor_id: String = "") -> int:
	if residents.size() >= beds or residents.size() >= 20:
		return -1
	for person in residents:
		if not survivor_id.is_empty() and person.get("survivor_id", "") == survivor_id:
			return -1
	var id = next_resident_id
	next_resident_id += 1
	residents.append({"id":id, "survivor_id":survivor_id if not survivor_id.is_empty() else "resident-%d" % id, "name":person_name if not person_name.is_empty() else ["林舟","许安","陈禾","江岚","沈川","周宁"][id % 6], "role":"civilian", "hp":80.0, "job":"idle", "training":false, "post":0, "clip":0})
	return id

func count_role(role: String) -> int:
	var n = 0
	for person in residents:
		if person.role == role:
			n += 1
	return n

func train(role: String) -> String:
	if not role in ["rifleman", "gunner"]:
		return "未知协防职业"
	if role == "gunner" and day < 3:
		return "机枪手在守住第二夜后开放"
	if count_role("rifleman") + count_role("gunner") + training.size() >= 8:
		return "协防人数已达8人上限"
	var price = 300 if role == "rifleman" else 550
	if gold < price:
		return "金币不足，需要 %d" % price
	var candidate = null
	for person in residents:
		if person.role == "civilian" and not person.training and not person.has("care"):
			candidate = person
			if person.job == "idle":
				break
	if candidate == null:
		return "需要1名已入籍、未在训练的普通幸存者"
	gold -= price
	_preserve_work(candidate)
	candidate.training = true
	candidate.job = "idle"
	training.append({"id":candidate.id, "role":role, "left":10.0, "price":price})
	return ""

func advance_training(delta: float) -> void:
	for task in training.duplicate():
		var candidate = null
		for person in residents:
			if person.id == task.id and person.hp > 0: candidate = person;break
		if candidate == null:
			gold += int(task.price)
			training.erase(task)
			continue
		task.left -= delta
		if task.left > 0:
			continue
		for person in residents:
			if person.id == task.id:
				person.hp = float(person.hp) / 80.0 * (100.0 if task.role == "rifleman" else 120.0)
				person.role = task.role
				person.training = false
				person.post = count_role("rifleman") + count_role("gunner") - 1
				var side_counts=[0,0,0,0]
				for other in residents:
					if other.id==person.id or other.role=="civilian": continue
					side_counts[clampi(int(other.get("patrol_side",0)),0,3)]+=1
				var chosen_side=0
				for side in range(1,4):
					if side_counts[side]<side_counts[chosen_side]:chosen_side=side
				person["patrol_side"]=chosen_side
		training.erase(task)

func remove_resident(person: Dictionary) -> void:
	if person.has("survivor_id"):
		completed["gone/"+str(person.survivor_id)] = true
	residents.erase(person)
	advance_training(0.0)

# Keep each completed output with its original production type, including old saves.
func _preserve_work(person: Dictionary) -> void:
	if not person.has("production"): person["production"] = {}
	var work = float(person.get("work", 0.0))
	if work > 0 and person.job in ["farm", "water", "wood"]:
		person.production[person.job] = float(person.production.get(person.job, 0.0)) + work
	person["work"] = 0.0

func reconcile_jobs() -> void:
	var capacity = {"farm":0, "water":0, "wood":0}
	for b in buildings:
		if capacity.has(b.id) and float(b.get("hp", 0)) > 0: capacity[b.id] += 2
		if b.id=="lumber" and float(b.get("hp",0))>0:capacity["wood"]+=2
	for person in residents:
		_preserve_work(person)
		if not person.job in ["farm", "water", "wood"]: continue
		if person.role != "civilian" or person.training or capacity[person.job] <= 0:
			person.job = "idle"
		else: capacity[person.job] -= 1

func advance_work(delta: float) -> void:
	reconcile_jobs()
	for person in residents:
		if person.has("care"): continue
		if person.job in ["farm", "water"]:
			person.production[person.job] = minf(4.0, float(person.production.get(person.job, 0.0)) + delta / 60.0)
		elif person.job=="wood":
			person.production["wood"] = minf(5.0, float(person.production.get("wood", 0.0)) + delta * 5.0 / 240.0)

func bag_slots(candidate = null) -> int:
	if candidate == null:
		candidate = bag
	var slots = 0
	for key in candidate:
		slots += int(ceil(float(candidate[key]) / float(Catalog.STACK.get(key, 2))))
	return slots

func loot(id: String, amount: int) -> bool:
	if amount<=0: return false
	if id in ["ammo9","ammo_rifle","ammo_shell"]:
		var ammo_type=Catalog.SUPPLIES[id].ammo
		if int(ammo[ammo_type])+amount>600: return false
		ammo[ammo_type]+=amount
		return true
	if id == "grenade":
		if items.grenade + amount > 6:
			return false
		items.grenade += amount
		return true
	if id in ["medkit","bandage","hemostat","cleanser","painkiller","antibiotic","antidote","flare","meal"]:
		items[id] = int(items.get(id, 0)) + amount
		return true
	var changed = bag.duplicate()
	changed[id] = int(changed.get(id, 0)) + amount
	if bag_slots(changed) > 8:
		return false
	bag = changed
	return true

func deposit() -> void:
	for key in bag:
		if key in ["food","water","wood","metal","cloth","rubber","tendon","bone","medical"]:
			stock[key] = int(stock.get(key, 0)) + int(bag[key])
		else:
			items[key] = int(items.get(key, 0)) + int(bag[key])
	bag.clear()

func reward_kill(enemy_id: int, amount: int) -> void:
	if enemy_id in rewarded:
		return
	rewarded.append(enemy_id)
	gold += amount
	total_kills += 1

func pay_build(id: String) -> String:
	if not Catalog.BUILDINGS.has(id):
		return "未知建筑"
	var d = Catalog.BUILDINGS[id]
	if gold < d.price or stock.wood < d.wood or stock.metal < d.metal:
		var missing:Array[String]=[]
		if gold < int(d.price): missing.append("%d金币" % (int(d.price)-gold))
		if int(stock.get("wood",0)) < int(d.wood): missing.append("%d木材" % (int(d.wood)-int(stock.get("wood",0))))
		if int(stock.get("metal",0)) < int(d.metal): missing.append("%d金属" % (int(d.metal)-int(stock.get("metal",0))))
		var message="缺少已入库建材：还需要 "+" / ".join(missing)
		if int(stock.get("wood",0)) < int(d.wood): message+="；应急木材可在 P → 资源回收购买"
		return message
	for key in ["cloth","medical"]:
		if int(stock.get(key,0)) < int(d.get(key,0)):
			return "还需要 %d %s入库" % [int(d[key]), Catalog.RES_NAMES[key]]
	for key in ["cloth","medical"]:
		if d.has(key): stock[key] -= int(d[key])
	gold -= int(d.price)
	stock.wood -= int(d.wood)
	stock.metal -= int(d.metal)
	if id == "house":
		beds += 4
	elif id == "tent":
		beds += 2
	return ""

func assign_job(job: String) -> String:
	if not job in ["farm", "water", "wood"]: return "未知生产岗位"
	reconcile_jobs()
	var valid_building = "farm" if job == "farm" else "water" if job == "water" else "lumber"
	var capacity = 0
	for b in buildings:
		if b.id == valid_building and float(b.get("hp", 1)) > 0:
			capacity += 2
	var working = 0
	for person in residents:
		if person.job == job:
			working += 1
	if working >= capacity:
		return "需要建造相应生产建筑，或岗位已满"
	for person in residents:
		if person.role == "civilian" and not person.training and person.job == "idle":
			return assign_person_job(int(person.id),job)
	return "没有待命普通幸存者"

func assign_person_job(person_id: int, job: String) -> String:
	if not job in ["idle","farm","water","wood"]: return "未知岗位"
	reconcile_jobs()
	var person={}
	for resident in residents:
		if int(resident.id)==person_id: person=resident;break
	if person.is_empty() or person.role!="civilian" or person.training or person.has("care"): return "只能调度未在训练或护理的普通居民"
	if job!="idle":
		var capacity=0;var occupied=0
		var building_id="lumber" if job=="wood" else job
		for b in buildings:
			if b.id==building_id and float(b.get("hp",0))>0:capacity+=2
		for resident in residents:
			if resident.id!=person_id and resident.job==job:occupied+=1
		if occupied>=capacity:return "请先在 B 建造相应生产设施，每处提供2个岗位"
	_preserve_work(person)
	person.job=job
	return ""

func dawn() -> void:
	var efficiency = 0.5 if shortage > 0 else 1.0
	for person in residents:
		_preserve_work(person)
		stock.food += int(floor(float(person.production.get("farm", 0.0)) * efficiency))
		stock.water += int(floor(float(person.production.get("water", 0.0)) * efficiency))
		stock.wood += int(floor(float(person.production.get("wood", 0.0)) * efficiency))
		person.production.clear()
	var need = residents.size() + 1
	var food_need = need - int(completed.get("meal_day",0) == day)
	var lacking = stock.food < food_need or stock.water < need
	stock.food = maxi(0, int(stock.food) - food_need)
	stock.water = maxi(0, int(stock.water) - need)
	shortage = shortage + 1 if lacking else 0
	if shortage >= 2 and not residents.is_empty():
		remove_resident(residents.back())
	day += 1
	phase = "day"
	day_time = 240.0
	wood_packs_today = 0
	food_recycled_today = 0
	water_recycled_today = 0
	repairkits_today = 0

func snapshot() -> Dictionary:
	var data = {}
	for key in ["gold","day","phase","hp","core_hp","day_time","stock","bag","items","ammo","warehouse_ammo","weapons","levels","clips","current_weapon","residents","training","rewarded","completed","buildings","beds","shortage","total_kills","next_resident_id","world_save","safe_level","auto_repair_enabled","wood_packs_today","night_side_choice","food_recycled_today","water_recycled_today","repairkits_today"]:
		data[key] = get(key)
	return data.duplicate(true)

func restore(data: Dictionary) -> void:
	# New fields are optional for 0.4.1 saves; reset them before applying data.
	safe_level = int(data.get("safe_level", 0))
	auto_repair_enabled = bool(data.get("auto_repair_enabled", true))
	wood_packs_today = int(data.get("wood_packs_today", 0))
	night_side_choice = str(data.get("night_side_choice", ""))
	food_recycled_today = int(data.get("food_recycled_today", 0))
	water_recycled_today = int(data.get("water_recycled_today", 0))
	repairkits_today = int(data.get("repairkits_today", 0))
	for key in snapshot():
		if data.has(key):
			set(key, data[key])
	for key in ["grenade","trap","foam","repairkit","medkit","robot"]:
		if not items.has(key):items[key]=0
	# JSON represents every number as a float; identifiers feed integer arithmetic.
	for key in ["gold","day","beds","shortage","total_kills","next_resident_id","safe_level","wood_packs_today","food_recycled_today","water_recycled_today","repairkits_today"]: set(key, int(get(key)))
	safe_level = clampi(safe_level, 0, Catalog.CAMP_LEVELS.size() - 1)
	for person in residents:
		for key in ["id","post","clip"]: person[key] = int(person[key])
		if not person.has("survivor_id"): person.survivor_id = "resident-%d" % person.id
	for task in training:
		task.id = int(task.id);task.price = int(task.price)

func save_to(path: String = "user://emberhold_save.json") -> Error:
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(snapshot()))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path)

func load_from(path: String = "user://emberhold_save.json") -> bool:
	if not FileAccess.file_exists(path):
		return false
	var result = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not result is Dictionary or not _valid_snapshot(result):
		return false
	restore(result)
	return true

func _valid_snapshot(data: Dictionary) -> bool:
	var optional = ["safe_level","auto_repair_enabled","wood_packs_today","night_side_choice","food_recycled_today","water_recycled_today","repairkits_today"]
	for key in snapshot():
		if not data.has(key):
			if key in optional: continue
			return false
		var kind = typeof(get(key));var actual = typeof(data[key])
		if kind in [TYPE_INT, TYPE_FLOAT]:
			if not actual in [TYPE_INT, TYPE_FLOAT]: return false
		elif actual != kind: return false
	if not data.phase in ["day", "night"] or data.day < 1: return false
	for field in ["stock", "items", "ammo", "warehouse_ammo"]:
		var required = get(field).keys()
		if field=="stock": required=["food","water","wood","metal"]
		if field=="items": required=["grenade","trap","foam","repairkit","medkit"]
		for key in required:
			if not data[field].has(key) or not typeof(data[field][key]) in [TYPE_INT, TYPE_FLOAT]: return false
	for id in data.weapons:
		if not Catalog.WEAPONS.has(id) or not data.levels.has(id) or not data.clips.has(id): return false
	if data.current_weapon != "melee" and not data.current_weapon in data.weapons: return false
	for person in data.residents:
		if not person is Dictionary: return false
		for key in ["id", "name", "role", "hp", "job", "training", "post", "clip"]:
			if not person.has(key): return false
		if not person.role in ["civilian", "rifleman", "gunner"]: return false
	for task in data.training:
		if not task is Dictionary: return false
		for key in ["id", "role", "left", "price"]:
			if not task.has(key): return false
	var saved_world = data.world_save
	if not saved_world.is_empty():
		if not saved_world.get("player") is Array or saved_world.player.size() != 3: return false
		for group in ["enemies", "walls", "buildings", "pois", "traps", "followers", "construction"]:
			if not saved_world.get(group) is Array: return false
	return true
