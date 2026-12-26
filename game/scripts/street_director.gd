extends RefCounted

# Daytime humans have a separate lifecycle: they never count as night zombies.
const World=preload("res://scripts/world_builder.gd")
const ROUTES=[
	[Vector3(22,0,-38),Vector3(22,0,-30),Vector3(18,0,-30),Vector3(18,0,-38)],
	[Vector3(-22,0,16),Vector3(-22,0,36),Vector3(-18,0,36),Vector3(-18,0,16)],
	[Vector3(22,0,32),Vector3(22,0,45),Vector3(18,0,45),Vector3(18,0,32)]
]
const CLUSTER_SITES=[
	Vector3(28,0,43),Vector3(-28,0,42),Vector3(41,0,27),Vector3(41,0,-27),
	Vector3(27,0,-43),Vector3(-27,0,-43),Vector3(-43,0,-25),Vector3(-43,0,18),
	Vector3(-20,0,44),Vector3(9,0,45),Vector3(-41,0,-41),Vector3(39,0,39)
]
var game
var raiders: Array=[]
var drops: Array=[]
var generated_day=0
var gas_pending: Array=[]
var gas_clouds: Array=[]
var gas_inside=false

func prepare_day() -> void:
	if game.state.phase!="day" or generated_day==game.state.day:return
	clear_raiders()
	generated_day=game.state.day
	if generated_day<2:return
	var total=mini(12,4+(generated_day-2))
	var cluster_count=1 if total<=6 else 2
	var cluster_sizes:Array=[total]
	if cluster_count==2:
		var first=clampi(total-6,3,6)
		cluster_sizes=[first,total-first]
	var site_indices=[]
	for index in range(CLUSTER_SITES.size()):
		if CLUSTER_SITES[index].length()>26.0 and CLUSTER_SITES[index].distance_to(game.player.position)>=18.0:
			site_indices.append(index)
	if site_indices.is_empty():
		for index in range(CLUSTER_SITES.size()): site_indices.append(index)
	for i in range(site_indices.size()-1,0,-1):
		var swap_index=game.rng.randi_range(0,i)
		var swap=site_indices[i];site_indices[i]=site_indices[swap_index];site_indices[swap_index]=swap
	for cluster in range(cluster_count):
		var base=game._valid_enemy_position(CLUSTER_SITES[int(site_indices[cluster % site_indices.size()])],0.8)
		var route:Array=[base,base+Vector3(4,0,0),base+Vector3(4,0,4),base+Vector3(0,0,4)]
		var role="hunter" if cluster==0 else "ambush"
		for i in range(int(cluster_sizes[cluster])):
			var scatter=Vector3(game.rng.randf_range(-2.0,2.0),0,game.rng.randf_range(-2.0,2.0))
			_spawn(base+scatter,route,0,role)
	var cap=0 if generated_day<3 else 1 if generated_day<5 else 2 if generated_day<8 else 3
	for index in range(mini(cap,raiders.size())):
		raiders[index]["grenadier"]=true
		raiders[index]["gas_left"]=1
		_decorate_grenadier(raiders[index])
	var extra="；其中%d名掷弹手，注意毒气落点" % _grenadier_count() if _grenadier_count()>0 else ""
	game.ui.toast("街区情报：%d名掠夺者分%d处活动%s；可绕行或战斗搜刮" % [raiders.size(),cluster_count,extra])

func _grenadier_count() -> int:
	var count=0
	for r in raiders:
		if r.get("grenadier",false): count+=1
	return count

func _spawn(at: Vector3, route: Array, waypoint: int, role: String="hunter") -> Dictionary:
	var node=World.actor(game.world,Color("b67b50"),"raider")
	at=game._valid_enemy_position(at,0.4);node.position=at;node.rotation.y=0.71
	World.ring(node,Vector3(0,0.06,0),0.55,Color("e68f5b"))
	var day_value=game.state.day
	var hp=minf(120.0,72.0+4.0*float(maxi(0,day_value-2)))
	var damage=minf(14.0,8.0+float(floor(float(maxi(0,day_value-2))/2.0)))
	var reward=mini(55,35+2*maxi(0,day_value-2))
	var r={"id":game.enemy_serial,"kind":"raider","hp":hp,"max_hp":hp,"damage":damage,"reward":reward,"pos":at,"node":node,"route":route,"waypoint":waypoint,"cooldown":1.2,"windup":0.0,"aim_pos":at,"alert":false,"role":role,"grenadier":false,"gas_left":0,"gas_cooldown":0.0,"gas_windup":0.0,"gas_target":at,"last_seen":at,"search_target":at,"search_left":0.0,"heard":0.0,"investigate":at}
	game.enemy_serial+=1;raiders.append(r)
	return r

func _decorate_grenadier(r: Dictionary) -> void:
	if r.get("grenadier_mark",false): return
	var node=World.box(r.node,Vector3(-0.32,1.35,-0.28),Vector3(0.28,0.5,0.28),Color("6f9d5d"))
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r["grenadier_mark"]=true

func clear_raiders() -> void:
	for r in raiders:
		if is_instance_valid(r.node):r.node.queue_free()
	raiders.clear()
	clear_gas()

func clear_gas() -> void:
	for p in gas_pending:
		if is_instance_valid(p.node):p.node.queue_free()
		if p.has("canister") and is_instance_valid(p.canister):p.canister.queue_free()
	gas_pending.clear()
	for c in gas_clouds:
		if is_instance_valid(c.node):c.node.queue_free()
	gas_clouds.clear()
	gas_inside=false

func _visible(from: Vector3, to: Vector3) -> bool:
	for cover in game._shot_cover():
		if game._segment_rect(from,to,cover.pos,cover.size):return false
	for w in game.walls:
		if w.hp>0 and not w.get("open",false) and game._segment_rect(from,to,w.pos,game._wall_size(w)):return false
	return true

func hear_shot(at: Vector3) -> void:
	for raider in raiders:
		if raider.pos.distance_to(at)<24:
			raider["heard"]=4.0
			raider["investigate"]=at
			raider["search_target"]=at
			raider["search_left"]=maxf(float(raider.get("search_left",0.0)),4.0)

func _call_allies(source: Dictionary, at: Vector3) -> void:
	for other in raiders:
		if other==source or other.hp<=0: continue
		if other.pos.distance_to(source.pos)<=12.0:
			other["heard"]=maxf(float(other.get("heard",0.0)),4.0)
			other["investigate"]=at
			other["search_target"]=at
			other["search_left"]=maxf(float(other.get("search_left",0.0)),4.0)

func update(delta: float) -> void:
	if game.state.phase!="day":return
	prepare_day()
	for r in raiders.duplicate():
		var distance=r.pos.distance_to(game.player.position)
		var old:Vector3=r.pos
		r.cooldown=maxf(0,r.cooldown-delta)
		r.gas_cooldown=maxf(0,float(r.get("gas_cooldown",0.0))-delta)
		r.heard=maxf(0,float(r.get("heard",0.0))-delta)
		var detection=5.5 if game.crouching and not r.alert else 11.0
		var was_alert=bool(r.alert)
		r.alert=distance<detection and _visible(r.pos,game.player.position)
		if r.alert:
			r.last_seen=game.player.position
			r.search_left=0.0
			if not was_alert:_call_allies(r,r.last_seen)
		elif was_alert:
			r.search_left=6.0
			r.search_target=r.last_seen
		# 毒气起手
		if float(r.get("gas_windup",0.0))>0.0:
			r.gas_windup=maxf(0.0,float(r.gas_windup)-delta)
			var gas_direction=r.gas_target-r.pos;gas_direction.y=0
			if gas_direction.length()>0.1:r.node.rotation.y=atan2(gas_direction.x,gas_direction.z)
			if float(r.gas_windup)<=0.0:_release_gas(r)
			r.node.position=r.pos
			World.animate_actor(r.node,old.distance_to(r.pos)>0.005,delta)
			continue
		# 枪械瞄准
		if r.windup>0:
			r.windup=maxf(0.0,r.windup-delta)
			if r.windup<=0:
				game._tracer(r.pos+Vector3(0,1.1,0),r.aim_pos+Vector3(0,1.1,0),Color("eb986e"))
				game._sound("shot")
				if game.player.position.distance_to(r.aim_pos)<1.25 and _visible(r.pos,game.player.position):
					game.survival.hurt(float(r.get("damage",8.0)),"raider")
				r.cooldown=2.2
			r.node.position=r.pos
			World.animate_actor(r.node,false,delta)
			continue
		if r.alert:
			# 掷弹手在 6—12 米内先投毒气；只在能确认目标位置时投掷
			if r.grenadier and int(r.gas_left)>0 and r.gas_cooldown<=0 and distance>=6.0 and distance<=12.0 and _visible(r.pos,game.player.position):
				r.gas_windup=1.0
				r.gas_target=game.player.position
				r.gas_left-=1
				r.gas_cooldown=12.0
				game.ui.toast("毒气弹！注意落点，离开绿色毒雾")
				var gas_facing=r.gas_target-r.pos;gas_facing.y=0
				if gas_facing.length()>0.1:r.node.rotation.y=atan2(gas_facing.x,gas_facing.z)
				r.node.position=r.pos
				World.animate_actor(r.node,false,delta)
				continue
			var direction:Vector3=game.player.position-r.pos
			r.node.rotation.y=atan2(direction.x,direction.z)
			if distance<8.5 and r.cooldown<=0:
				r.windup=0.8;r.aim_pos=game.player.position
			elif distance>=8:
				_move(r,game.player.position,delta,2.1)
		elif r.search_left>0:
			r.search_left=maxf(0.0,r.search_left-delta)
			_move(r,r.search_target,delta,2.0)
			if r.pos.distance_to(r.search_target)<0.9:r.search_left=0.0
		elif r.heard>0:
			_move(r,r.investigate,delta,2.1)
		elif r.role=="ambush":
			pass
		else:
			var target:Vector3=r.route[int(r.waypoint)%r.route.size()]
			if r.pos.distance_to(target)<0.7:r.waypoint=(int(r.waypoint)+1)%r.route.size()
			_move(r,r.route[int(r.waypoint)],delta,1.55)
		r.node.position=r.pos
		World.animate_actor(r.node,old.distance_to(r.pos)>0.005,delta)
	_update_gas(delta)

func _release_gas(r: Dictionary) -> void:
	var target=Vector3(r.gas_target.x,0.0,r.gas_target.z)
	_add_gas_pending(r.pos,target,1.0,1.0)

func _add_gas_pending(origin: Vector3, target: Vector3, left: float=1.0, duration: float=1.0) -> void:
	var marker=World.ring(game.world,target+Vector3(0,0.12,0),3.0,Color("b7d05b"))
	var canister=World.cylinder(game.world,origin+Vector3(0,1.2,0),0.15,0.30,Color("b7d05b"))
	gas_pending.append({"origin":origin,"target":target,"left":left,"duration":duration,"node":marker,"canister":canister})

func _spawn_gas_cloud(at: Vector3, left: float=8.0, radius: float=3.0) -> void:
	var root=Node3D.new();game.world.add_child(root);root.position=at
	World.ring(root,Vector3(0,0.13,0),radius,Color("b8c96a"))
	var disc=World.cylinder(root,Vector3(0,0.06,0),radius,0.02,Color("98b84d"))
	var dm=disc.material_override.duplicate();dm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;dm.albedo_color=Color(0.60,0.72,0.25,0.18);dm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;disc.material_override=dm;disc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vapor=CPUParticles3D.new();root.add_child(vapor);vapor.position.y=0.4;vapor.amount=26;vapor.lifetime=2.8;vapor.preprocess=2.0;vapor.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE;vapor.emission_sphere_radius=2.4;vapor.gravity=Vector3(0.08,0.2,0.04)
	var puff=SphereMesh.new();puff.radius=0.6;puff.height=1.2;puff.radial_segments=7;puff.rings=4
	var pm=StandardMaterial3D.new();pm.albedo_color=Color(0.56,0.67,0.24,0.22);pm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;pm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;puff.material=pm;vapor.mesh=puff
	var fade=Gradient.new();fade.set_color(0,Color.WHITE);fade.set_color(1,Color(1,1,1,0));vapor.color_ramp=fade
	gas_clouds.append({"pos":at,"radius":radius,"left":left,"node":root})

func _update_gas(delta: float) -> void:
	for pending in gas_pending.duplicate():
		pending.left-=delta
		var t=1.0-clampf(float(pending.left)/maxf(float(pending.duration),0.01),0.0,1.0)
		if is_instance_valid(pending.canister):
			pending.canister.position=Vector3(pending.origin.x,pending.origin.y+1.2,pending.origin.z).lerp(pending.target+Vector3(0,1.2,0),t)+Vector3(0,sin(t*PI)*3.0,0)
		if pending.left<=0:
			if is_instance_valid(pending.node):pending.node.queue_free()
			if is_instance_valid(pending.canister):pending.canister.queue_free()
			gas_pending.erase(pending)
			_spawn_gas_cloud(pending.target)
	for cloud in gas_clouds.duplicate():
		cloud.left-=delta
		if cloud.left<=0:
			if is_instance_valid(cloud.node):cloud.node.queue_free()
			gas_clouds.erase(cloud)
	var inside=false
	for cloud in gas_clouds:
		if cloud.pos.distance_to(game.player.position)<float(cloud.radius) and game._line_clear(cloud.pos,game.player.position):
			inside=true;break
	if inside:
		game.survival.health.poison=minf(100.0,float(game.survival.health.poison)+12.0*delta)
		if not gas_inside:game.ui.toast("毒气云 · 离开落点，解毒剂可降低中毒")
	gas_inside=inside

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
	if r.hp>0:
		r.alert=true
		r.last_seen=game.player.position
		r.search_target=game.player.position
		r.search_left=4.0
		r.heard=maxf(4.0,float(r.get("heard",0.0)))
		r.investigate=game.player.position
		_call_allies(r,game.player.position)
		return
	var reward=int(r.get("reward",35))
	game.state.reward_kill(int(r.id),reward)
	var metal_drop=2+int(maxi(0,int(game.state.day)-2)/4)
	_spawn_drop(r.pos,{"ammo9":18,"food":2,"metal":metal_drop})
	r.node.queue_free();raiders.erase(r)
	game.ui.toast("掠夺者被击败 +%d金币 · 靠近战利品按 E 搜刮" % reward)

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
	var result={"generated_day":generated_day,"raiders":[],"drops":[],"gas_pending":[],"gas_clouds":[]}
	for r in raiders:
		var record={}
		for key in ["id","hp","damage","reward","waypoint","cooldown","windup","alert","role","grenadier","gas_left","gas_cooldown","gas_windup","search_left","grenadier_mark"]:record[key]=r.get(key,false if not key in ["id","hp","damage","reward","waypoint","cooldown","windup","gas_left"] else 0)
		record.pos=game._pack_pos(r.pos);record.aim_pos=game._pack_pos(r.aim_pos);record.route=[]
		record.heard=float(r.get("heard",0.0))
		record.investigate=game._pack_pos(r.get("investigate",r.pos))
		record.gas_target=game._pack_pos(r.get("gas_target",r.pos))
		record.last_seen=game._pack_pos(r.get("last_seen",r.pos))
		record.search_target=game._pack_pos(r.get("search_target",r.pos))
		for at in r.route:record.route.append(game._pack_pos(at))
		result.raiders.append(record)
	for drop in drops:result.drops.append({"pos":game._pack_pos(drop.pos),"loot":drop.loot.duplicate()})
	for pending in gas_pending:
		result.gas_pending.append({"origin":game._pack_pos(pending.origin),"target":game._pack_pos(pending.target),"left":pending.left,"duration":pending.duration})
	for cloud in gas_clouds:
		result.gas_clouds.append({"pos":game._pack_pos(cloud.pos),"left":cloud.left,"radius":cloud.radius})
	return result

func restore(data: Dictionary) -> void:
	clear_raiders()
	for drop in drops:
		if is_instance_valid(drop.node):drop.node.queue_free()
	drops.clear();generated_day=int(data.get("generated_day",0))
	for record in data.get("raiders",[]):
		var route=[]
		for at in record.route:route.append(game._unpack_pos(at))
		var r=_spawn(game._unpack_pos(record.pos),route,int(record.waypoint),str(record.get("role","hunter")))
		for key in ["id","hp","damage","reward","waypoint","cooldown","windup","alert","grenadier","gas_left","gas_cooldown","gas_windup","search_left"]:
			if record.has(key):r[key]=record.get(key,r[key])
		r.aim_pos=game._unpack_pos(record.aim_pos) if record.has("aim_pos") else r.aim_pos
		r.heard=float(record.get("heard",0))
		r.investigate=game._unpack_pos(record.get("investigate",record.pos))
		r.gas_target=game._unpack_pos(record.get("gas_target",record.pos))
		r.last_seen=game._unpack_pos(record.get("last_seen",record.pos))
		r.search_target=game._unpack_pos(record.get("search_target",record.pos))
		if r.get("grenadier",false):_decorate_grenadier(r)
	for drop in data.get("drops",[]):_spawn_drop(game._unpack_pos(drop.pos),drop.loot)
	for pending in data.get("gas_pending",[]):
		_add_gas_pending(game._unpack_pos(pending.origin),game._unpack_pos(pending.target),float(pending.get("left",1.0)),float(pending.get("duration",1.0)))
	for cloud in data.get("gas_clouds",[]):
		_spawn_gas_cloud(game._unpack_pos(cloud.pos),float(cloud.get("left",8.0)),float(cloud.get("radius",3.0)))
	if game.state.phase=="day" and generated_day==game.state.day:return
	if game.state.phase=="day":prepare_day()
