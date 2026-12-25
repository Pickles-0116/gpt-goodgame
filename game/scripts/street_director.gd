extends RefCounted

# Daytime humans have a separate lifecycle: they never count as night zombies.
const World=preload("res://scripts/world_builder.gd")
var game
var raiders: Array=[]
var drops: Array=[]
var generated_day=0

func prepare_day() -> void:
	if game.state.phase!="day" or generated_day==game.state.day:return
	clear_raiders()
	generated_day=game.state.day
	if generated_day<2:return
	var routes=[
		[Vector3(22,0,-38),Vector3(22,0,-30),Vector3(18,0,-30),Vector3(18,0,-38)],
		[Vector3(-22,0,16),Vector3(-22,0,36),Vector3(-18,0,36),Vector3(-18,0,16)],
		[Vector3(22,0,32),Vector3(22,0,45),Vector3(18,0,45),Vector3(18,0,32)]
	]
	for group in range(2 if generated_day==2 else 3):
		for i in range(2):
			var route:Array=routes[group]
			_spawn(route[i*2],route,i*2)
	game.ui.toast("街区情报：%d名掠夺者出没，橙色标记为敌对帮派；可绕行或战斗搜刮" % raiders.size())

func _spawn(at: Vector3, route: Array, waypoint: int) -> Dictionary:
	var node=World.actor(game.world,Color("b67b50"),"raider")
	at=game._valid_enemy_position(at,0.4);node.position=at
	World.ring(node,Vector3(0,0.06,0),0.55,Color("e68f5b"))
	var r={"id":game.enemy_serial,"kind":"raider","hp":72.0,"max_hp":72.0,"pos":at,"node":node,"route":route,"waypoint":waypoint,"cooldown":1.2,"windup":0.0,"aim_pos":at,"alert":false}
	game.enemy_serial+=1;raiders.append(r)
	return r

func clear_raiders() -> void:
	for r in raiders:
		if is_instance_valid(r.node):r.node.queue_free()
	raiders.clear()

func _visible(from: Vector3, to: Vector3) -> bool:
	for cover in game._shot_cover():
		if game._segment_rect(from,to,cover.pos,cover.size):return false
	for w in game.walls:
		if w.hp>0 and not w.get("open",false) and game._segment_rect(from,to,w.pos,game._wall_size(w)):return false
	return true

func hear_shot(at: Vector3) -> void:
	for raider in raiders:
		if raider.pos.distance_to(at)<18:
			raider["heard"]=3.0
			raider["investigate"]=at

func update(delta: float) -> void:
	if game.state.phase!="day":return
	prepare_day()
	for r in raiders:
		var distance=r.pos.distance_to(game.player.position)
		var old:Vector3=r.pos
		r.cooldown=maxf(0,r.cooldown-delta)
		var detection = 5.5 if game.crouching and not r.alert else 11.0
		r.alert=distance<detection and _visible(r.pos,game.player.position)
		r["heard"]=maxf(0,float(r.get("heard",0))-delta)
		if r.windup>0:
			r.windup-=delta
			if r.windup<=0:
				game._tracer(r.pos+Vector3(0,1.1,0),r.aim_pos+Vector3(0,1.1,0),Color("eb986e"))
				game._sound("shot")
				if game.player.position.distance_to(r.aim_pos)<1.25 and _visible(r.pos,game.player.position):
					game.survival.hurt(8,"raider")
				r.cooldown=2.2
		elif r.alert:
			var direction:Vector3=game.player.position-r.pos
			r.node.rotation.y=atan2(direction.x,direction.z)
			if distance<8.5 and r.cooldown<=0:
				r.windup=0.8;r.aim_pos=game.player.position
			elif distance>=8:
				_move(r,game.player.position,delta,2.1)
		elif r.heard>0:
			_move(r,r.investigate,delta,2.1)
		else:
			var target:Vector3=r.route[int(r.waypoint)%r.route.size()]
			if r.pos.distance_to(target)<0.7:r.waypoint=(int(r.waypoint)+1)%r.route.size()
			_move(r,r.route[int(r.waypoint)],delta,1.55)
		r.node.position=r.pos
		World.animate_actor(r.node,old.distance_to(r.pos)>0.005,delta)

func _move(r: Dictionary, target: Vector3, delta: float, speed: float) -> void:
	var direction=target-r.pos;direction.y=0
	if direction.length()<0.1:return
	var step=direction.normalized()*minf(speed*delta,direction.length())
	var next:Vector3=r.pos+step
	if not game._blocked(next,0.4):r.pos=next
	else:
		var side=Vector3(-step.z,0,step.x)
		if not game._blocked(r.pos+side,0.4):r.pos+=side
		elif not game._blocked(r.pos-side,0.4):r.pos-=side
	r.node.rotation.y=atan2(direction.x,direction.z)

func damage(r: Dictionary, amount: float) -> void:
	if r.hp<=0:return
	r.hp-=amount;game._hurt_flash(r.node)
	if r.hp>0:return
	game.state.reward_kill(int(r.id),35)
	_spawn_drop(r.pos,{"ammo9":18,"food":2,"metal":2})
	r.node.queue_free();raiders.erase(r)
	game.ui.toast("掠夺者被击败 +35金币 · 靠近战利品按 E 搜刮")

func _spawn_drop(at: Vector3, loot: Dictionary) -> void:
	var node=Node3D.new();game.world.add_child(node);node.position=at
	World.box(node,Vector3(0,0.22,0),Vector3(0.75,0.44,0.55),Color("795b42"))
	World.box(node,Vector3(0,0.47,0),Vector3(0.8,0.06,0.6),Color("c7985d"))
	World.ring(node,Vector3(0,0.06,0),0.9,Color("e6a561"))
	drops.append({"pos":at,"loot":loot.duplicate(),"node":node})

func collect(drop: Dictionary) -> void:
	if not drop in drops or game.player.position.distance_to(drop.pos)>2.6:return
	var results:Array[String]=[]
	for id in drop.loot.keys():
		var taken=0
		while int(drop.loot[id])>0 and game.state.loot(id,1):
			drop.loot[id]-=1;taken+=1
		if taken>0:results.append("%s+%d" % [game.Catalog.RES_NAMES.get(id,id),taken])
		if int(drop.loot[id])<=0:drop.loot.erase(id)
	if drop.loot.is_empty():drop.node.queue_free();drops.erase(drop)
	game.ui.toast("背包已满，回核心存放后再取" if results.is_empty() else "战利品："+"  ".join(results))

func snapshot() -> Dictionary:
	var result={"generated_day":generated_day,"raiders":[],"drops":[]}
	for r in raiders:
		var record={}
		for key in ["id","hp","waypoint","cooldown","windup","alert"]:record[key]=r[key]
		record.pos=game._pack_pos(r.pos);record.aim_pos=game._pack_pos(r.aim_pos);record.route=[]
		record.heard=r.get("heard",0)
		record.investigate=game._pack_pos(r.get("investigate",r.pos))
		for at in r.route:record.route.append(game._pack_pos(at))
		result.raiders.append(record)
	for drop in drops:result.drops.append({"pos":game._pack_pos(drop.pos),"loot":drop.loot.duplicate()})
	return result

func restore(data: Dictionary) -> void:
	clear_raiders()
	for drop in drops:
		if is_instance_valid(drop.node):drop.node.queue_free()
	drops.clear();generated_day=int(data.get("generated_day",0))
	for record in data.get("raiders",[]):
		var route=[]
		for at in record.route:route.append(game._unpack_pos(at))
		var r=_spawn(game._unpack_pos(record.pos),route,int(record.waypoint))
		for key in ["id","hp","waypoint","cooldown","windup","alert"]:r[key]=record.get(key,r[key])
		r.aim_pos=game._unpack_pos(record.aim_pos)
		r.heard=float(record.get("heard",0))
		r.investigate=game._unpack_pos(record.get("investigate",record.pos))
	for drop in data.get("drops",[]):_spawn_drop(game._unpack_pos(drop.pos),drop.loot)
	if game.state.phase=="day":prepare_day()
