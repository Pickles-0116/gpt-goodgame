extends Node3D

const State = preload("res://scripts/game_state.gd")
const Catalog = preload("res://scripts/catalog.gd")
const World = preload("res://scripts/world_builder.gd")
const HUD = preload("res://scripts/hud_v2.gd")
const Street = preload("res://scripts/street_director.gd")
const Survival = preload("res://scripts/survival.gd")
var street
var survival
var state = State.new()
var world: Node3D
var player: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var environment: WorldEnvironment
var ui
var pois: Array = []
var small_sites: Array = []
var walls: Array = []
var obstacles: Array = []
var placed_buildings: Array = []
var enemies: Array = []
var followers: Array = []
var defenders = {}
var robots: Array = []
var robot_explosions: Array = []
var traps: Array = []
var effects: Array = []
var spawn_left = 0
var night_total = 0
var spawn_timer = 0.0
var enemy_serial = 1
var simulation_time = 0.0
var attack_left = 0.0
var reload_left = 0.0
var stamina = 100.0
var interaction_hint = ""
var search_progress = 0.0
var search_duration = 1.0
var search_target = ""
var aim = Vector3.ZERO
var build_mode = ""
var build_vertical = false
var ghost: Node3D
var ghost_valid = false
var ended = false
var guard_direction = 0
var grenade_cooldown = 0.0
var construction: Array = []
var camera_distance = 33.0
var sounds = {}
var rng = RandomNumberGenerator.new()
var loot_rng = RandomNumberGenerator.new()
const VERSION = "0.5.4"
const LEGACY_SAVE = "user://emberhold_save.json"
const CURRENT_SAVE = "user://emberhold_04.json"
var save_path = CURRENT_SAVE
var interact_was_down=false
var search_active=false
var repair_cooldown=0.0
var dodge_cooldown=0.0
var crouching=false
var sprint_toggled=false
var pointer_position=Vector2(720,450)
const CAMERA_OFFSET=Vector3(24,30,28)
const COLLISION_CELL=6.0
const GUARD_PATROLS=[
	[Vector3(-10.5,0,-10.5),Vector3(-2.5,0,-10.5)],
	[Vector3(10.5,0,-10.5),Vector3(2.5,0,-10.5)],
	[Vector3(10.5,0,-10.5),Vector3(10.5,0,-2.5)],
	[Vector3(-10.5,0,-10.5),Vector3(-10.5,0,-2.5)],
	[Vector3(-10.5,0,10.5),Vector3(-10.5,0,2.5)],
	[Vector3(10.5,0,10.5),Vector3(10.5,0,2.5)],
	[Vector3(-10.5,0,10.5),Vector3(-2.5,0,10.5)],
	[Vector3(10.5,0,10.5),Vector3(2.5,0,10.5)]
]
const GUARD_SIDE_ROUTES=[[0,1],[2,5],[3,4],[6,7]]
const ROBOT_SIDE_ENDPOINTS=[
	[Vector3(-10.5,0,-10.5),Vector3(10.5,0,-10.5)],
	[Vector3(10.5,0,-10.5),Vector3(10.5,0,10.5)],
	[Vector3(-10.5,0,10.5),Vector3(10.5,0,10.5)],
	[Vector3(-10.5,0,-10.5),Vector3(-10.5,0,10.5)]
]
var static_grid={}
var structure_grid={}
var indexed_obstacles=-1
var indexed_structures=-1
var auto_repair_timer=0.0
var auto_repair_note=""
var night_sides:Array=[]
var spawned_armored=0
var spawned_cyst=0
var safe_zone_visual:Node3D
var last_night_kills=0
var last_clear_bonus=0
var last_first_bonus=0

func _ready() -> void:
	Engine.max_fps=120
	rng.randomize()
	loot_rng.randomize()
	_setup_input()
	pointer_position=get_viewport().get_visible_rect().size*0.5
	_make_lighting()
	_make_world()
	street=Street.new();street.game=self
	survival=Survival.new();survival.game=self;survival.seed_waiting_people()
	_make_sounds()
	ui=HUD.new();ui.game=self;add_child(ui)
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	DisplayServer.window_set_title("余烬围城 · 资源刷新 0.5.4")
	if not "--smoke" in OS.get_cmdline_user_args():
		ui.show_intro()

func _make_lighting() -> void:
	environment=WorldEnvironment.new();add_child(environment)
	environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color("65757e")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("b3c0c7")
	environment.environment.ambient_light_energy=0.4
	environment.environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	environment.environment.fog_enabled=true
	environment.environment.fog_light_color=Color("6e7c84")
	environment.environment.fog_density=0.001
	sun=DirectionalLight3D.new();add_child(sun)
	sun.rotation_degrees=Vector3(-52,-35,0)
	sun.light_color=Color("e3e7e5");sun.light_energy=0.72;sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=70
	camera=Camera3D.new();add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=camera_distance;camera.far=220;camera.current=true

func _make_world() -> void:
	world=Node3D.new();add_child(world)
	var data=World.build(world)
	pois=data.pois;small_sites=data.small_sites;walls=data.walls;obstacles=data.obstacles
	_rebuild_collision_grid()
	player=World.actor(world,Color("c49b58"),"player")
	World.Actors.equip(player,state.current_weapon)
	player.position=Vector3(0,0,6)
	World.ring(player,Vector3(0,0.055,0),0.62,Color("f1d795"))
	camera.position=player.position+CAMERA_OFFSET
	camera.look_at(player.position)
	_rebuild_safe_zone_visual()

func _rebuild_safe_zone_visual() -> void:
	if is_instance_valid(safe_zone_visual):
		safe_zone_visual.queue_free()
	if world==null:
		return
	safe_zone_visual=Node3D.new();world.add_child(safe_zone_visual)
	var half=state.safe_half()
	var material=StandardMaterial3D.new()
	material.albedo_color=Color(0.36,0.82,0.72,0.55)
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for spec in [
		[Vector3(0,0.05,half),Vector3(half*2.0,0.025,0.09)],
		[Vector3(0,0.05,-half),Vector3(half*2.0,0.025,0.09)],
		[Vector3(half,0.05,0),Vector3(0.09,0.025,half*2.0)],
		[Vector3(-half,0.05,0),Vector3(0.09,0.025,half*2.0)]]:
		var edge=World.box(safe_zone_visual,spec[0],spec[1],Color("5ec7b7"))
		edge.material_override=material
		edge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _spawn_edge() -> Vector2:
	var half=state.safe_half()
	return Vector2(maxf(27.0,half+4.0),maxf(28.0,half+4.0))

func _inside_safe(p: Vector3, margin: float = 0.0) -> bool:
	var half=state.safe_half()+margin
	return absf(p.x)<=half and absf(p.z)<=half

func _ensure_night_side_choice() -> void:
	if state.phase=="day" and state.day>=2 and state.night_side_choice.is_empty():
		state.night_side_choice="east" if rng.randi_range(0,1)==0 else "west"

func _legacy_night_sides(day_value: int) -> Array:
	if day_value<=1: return [0]
	if day_value==2: return [0,1,2]
	return [0,1,2,3]

func _night_preview_sides() -> Array:
	if state.phase=="night" and not night_sides.is_empty():
		return night_sides
	_ensure_night_side_choice()
	return state.scheduled_night_sides()

func _sides_text(sides: Array) -> String:
	if sides.size()<=1: return "北侧"
	if sides.size()>=4: return "四向"
	if sides.size()==2 and int(sides[0])==0 and int(sides[1])==1: return "北侧 + 东侧（两路）"
	if sides.size()==2 and int(sides[0])==0 and int(sides[1])==2: return "北侧 + 西侧（两路）"
	var names=["北","东","西","南"]
	var parts:Array[String]=[]
	for side in sides: parts.append(names[int(side)])
	return " / ".join(parts)+"侧"

func _has_repair_station() -> bool:
	for b in placed_buildings:
		if b.id=="repair" and float(b.hp)>0: return true
	return false

func _auto_repair_target() -> Dictionary:
	var best={}
	var best_under=false
	var best_ratio=2.0
	var best_distance=INF
	for i in range(walls.size()):
		var w=walls[i]
		if float(w.hp)<=0 or float(w.hp)>=float(w.max_hp): continue
		var under=simulation_time-float(w.get("hit_time",-999.0))<=2.0
		var ratio=float(w.hp)/float(w.max_hp)
		var distance=w.pos.distance_to(Vector3(0,0,-1))
		if best.is_empty() or (under and not best_under) or (under==best_under and (ratio<best_ratio-0.0001 or (absf(ratio-best_ratio)<=0.0001 and distance<best_distance))):
			best=w;best_under=under;best_ratio=ratio;best_distance=distance
	return best

func _update_auto_repair(delta: float) -> void:
	if not _has_repair_station():
		auto_repair_timer=0.0;auto_repair_note="未建造维修站"
		return
	if not state.auto_repair_enabled:
		auto_repair_timer=0.0;auto_repair_note="自动维修已关闭"
		return
	auto_repair_timer+=delta
	if auto_repair_timer<4.0:
		return
	auto_repair_timer=0.0
	var target=_auto_repair_target()
	if target.is_empty():
		auto_repair_note="没有受损围墙";return
	if state.gold<10 or int(state.stock.get("wood",0))<1:
		auto_repair_note="等待材料：需要10金币和1木材";return
	state.gold-=10;state.stock.wood=int(state.stock.get("wood",0))-1
	target.hp=minf(float(target.max_hp),float(target.hp)+75.0)
	target["hit_time"]=-999.0
	if not target.has("node") or target.node==null: return
	target.node.scale.y=maxf(0.75,float(target.hp)/float(target.max_hp)*0.25+0.75)
	auto_repair_note="正在修补 %s（%d/%d）" % ["北门" if target.get("id","")=="gate" and target.pos.z<0 else "城门" if target.get("id","")=="gate" else "围墙",int(target.hp),int(target.max_hp)]

func auto_repair_status_text() -> String:
	if not _has_repair_station(): return "未建造维修站"
	if not state.auto_repair_enabled: return "自动维修已关闭"
	if auto_repair_note.is_empty(): return "自动维修运行中"
	return auto_repair_note

func toggle_auto_repair() -> void:
	if not _has_repair_station():
		ui.toast("请先在 B → 制作与医疗 建造自动维修站");return
	state.auto_repair_enabled=not state.auto_repair_enabled
	ui.toast("自动维修已开启" if state.auto_repair_enabled else "自动维修已关闭")

func expand_camp() -> void:
	if state.phase!="day":
		ui.toast("只能在白天扩建营地");return
	var err=state.expand_camp()
	if not err.is_empty():
		ui.toast(err);return
	_rebuild_safe_zone_visual()
	ui.toast("营地扩建至 %d×%d 米 · 可建造范围扩大" % [int(state.safe_half()*2.0),int(state.safe_half()*2.0)])

func sell_metal(amount: int) -> void:
	var metal_before=int(state.stock.get("metal",0))
	var gold_before=int(state.gold)
	var err=state.sell_metal(amount)
	if not err.is_empty():
		ui.toast(err);return
	ui.toast("回收 %d 废金属 · 金币 +%d" % [metal_before-int(state.stock.get("metal",0)),int(state.gold)-gold_before])

func buy_wood_pack() -> void:
	var wood_before=int(state.stock.get("wood",0))
	var err=state.buy_wood_pack()
	if not err.is_empty():
		ui.toast(err);return
	ui.toast("应急木材 +%d · 今日剩余 %d 包" % [int(state.stock.get("wood",0))-wood_before,int(Catalog.WOOD_PACK.daily)-state.wood_packs_today])

func transfer_ammo_to_warehouse(ammo_type: String, amount: int = -1) -> void:
	var before=int(state.ammo.get(ammo_type,0))
	var err=state.transfer_ammo_to_warehouse(ammo_type,amount)
	if not err.is_empty():
		ui.toast(err);return
	var moved=before-int(state.ammo.get(ammo_type,0))
	var names={"9mm":"9mm","rifle":"步枪弹","shell":"霰弹"}
	ui.toast("已转入公共仓库：%s ×%d" % [names.get(ammo_type,ammo_type),moved])

func recycle_food() -> void:
	var before=int(state.stock.get("food",0))
	var err=state.recycle_food()
	if not err.is_empty():
		ui.toast(err);return
	ui.toast("回收食物 %d 份 · 金币 +%d" % [before-int(state.stock.get("food",0)),int(state.gold)])

func recycle_water() -> void:
	var before=int(state.stock.get("water",0))
	var err=state.recycle_water()
	if not err.is_empty():
		ui.toast(err);return
	ui.toast("回收淡水 %d 份 · 金币 +%d" % [before-int(state.stock.get("water",0)),int(state.gold)])

func buy_repairkit() -> void:
	var err=state.buy_repairkit()
	if not err.is_empty():
		ui.toast(err);return
	ui.toast("应急加固包 +1 · 今日剩余 %d 个" % (int(Catalog.REPAIRKIT.daily)-state.repairkits_today))

func _try_use_repairkit() -> bool:
	if int(state.items.get("repairkit",0))<=0: return false
	var wall=_nearest_wall(3.0)
	if wall.is_empty() or float(wall.hp)>=float(wall.max_hp): return false
	state.items.repairkit=int(state.items.get("repairkit",0))-1
	var before=float(wall.hp)
	wall.hp=minf(float(wall.max_hp),float(wall.hp)+150.0)
	wall["hit_time"]=simulation_time
	ui.toast("应急加固：%s %d → %d" % [Catalog.BUILDINGS.get(wall.id,Catalog.BUILDINGS["wall"]).name,int(before),int(wall.hp)])
	return true

func _physics_process(delta: float) -> void:
	if ui==null or ui.is_open or ended: return
	if not build_mode.is_empty():
		_update_aim();_update_ghost();_update_interaction(0.0)
		return
	simulation_time+=delta
	attack_left=maxf(0,attack_left-delta)
	grenade_cooldown=maxf(0,grenade_cooldown-delta)
	repair_cooldown=maxf(0,repair_cooldown-delta)
	dodge_cooldown=maxf(0,dodge_cooldown-delta)
	if reload_left>0:
		reload_left-=delta
		if reload_left<=0: _finish_reload()
	state.advance_training(delta)
	_update_construction(delta)
	_update_auto_repair(delta)
	_update_aim()
	_move_player(delta)
	survival.update(delta)
	_update_followers(delta)
	_update_residents(delta)
	_update_interaction(delta)
	_update_effects(delta)
	if build_mode.is_empty():
		if Input.is_action_pressed("primary_fire") and not ui.pointer_over_interface():
			if search_active: _reset_search()
			_fire_player()
	else:
		_update_ghost()
	if state.phase=="day":
		street.update(delta)
		state.day_time=maxf(0,state.day_time-delta)
		state.advance_work(delta)
		if state.day_time<=0: begin_night()
	else:
		_update_night(delta)
	_update_traps(delta)
	if state.hp<=0 or state.core_hp<=0:
		ended=true;ui.show_result(false)

func _process(delta: float) -> void:
	if is_instance_valid(camera) and is_instance_valid(player) and ui!=null and not ui.is_open:
		var target=player.position+CAMERA_OFFSET
		camera.position=camera.position.lerp(target,1.0-exp(-delta*16.0))
		camera.look_at(camera.position-CAMERA_OFFSET)
		camera.size=lerpf(camera.size,camera_distance,1.0-exp(-delta*12.0))
	if ui!=null and not ui.is_open and not ended and not build_mode.is_empty():
		_update_aim();_update_ghost();_update_interaction(0.0)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pointer_position=event.position

func _unhandled_input(event: InputEvent) -> void:
	if ended:
		if not ui.is_open: ui.show_result(ui.result_won)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if ui.is_open and ui.mode=="day_report": return
		if event.keycode==KEY_P:
			if ui.is_open and ui.mode=="shop": ui.close()
			else: ui.show_shop()
			return
		if event.keycode==KEY_I:
			if ui.is_open and ui.mode=="inventory": ui.close()
			else: ui.show_inventory()
			return
		if event.keycode==KEY_ESCAPE:
			if not build_mode.is_empty(): _cancel_build()
			elif ui.is_open: ui.close()
			else: ui.show_pause()
			return
		if event.keycode==KEY_B:ui.show_build();return
		if event.keycode==KEY_TAB:ui.show_residents();return
		if event.keycode==KEY_F5:save_game();return
		if event.keycode==KEY_F9:
			if load_game():ui.close()
			return
		if ui.is_open: return
		match event.keycode:
			KEY_H: ui.show_help()
			KEY_ENTER:
				if state.phase=="day": ui.show_night_confirmation()
			KEY_R:
				if not build_mode.is_empty(): build_vertical=not build_vertical
				else:
					if not _try_use_repairkit(): _reload()
			KEY_G: _throw_grenade()
			KEY_Q: _heal()
			KEY_M: ui.show_medical()
			KEY_C:
				crouching=not crouching
				if crouching:sprint_toggled=false
				ui.toast("蹲行 · 帮派更难发现你" if crouching else "已站起")
			KEY_SHIFT:
				if crouching:
					ui.toast("蹲行中不能切换奔跑")
				elif sprint_toggled:
					sprint_toggled=false;ui.toast("已切回步行")
				elif stamina<=0:
					sprint_toggled=false;ui.toast("体力不足，无法进入奔跑")
				else:
					sprint_toggled=true;ui.toast("已切换奔跑 · 再按 Shift 回步行")
			KEY_V:
				if int(state.items.get("flare",0))>0:
					state.items.flare-=1
					survival.deploy_flare(player.position+(aim-player.position).limit_length(15))
				else: ui.toast("没有信号棒，可在医疗与后勤采购")
			KEY_B: ui.show_build()
			KEY_TAB: ui.show_residents()
			KEY_1:
				switch_weapon("pistol")
			KEY_2:
				switch_weapon("smg")
			KEY_3: switch_weapon("melee")
			KEY_4: switch_weapon("shotgun")
			KEY_5: switch_weapon("rifle")
			KEY_F5: save_game()
			KEY_F9: load_game()
			KEY_F:
				start_build("trap")
			KEY_SPACE:
				if build_mode.is_empty(): _dodge()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: camera_distance=clampf(camera_distance-3,26,63)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: camera_distance=clampf(camera_distance+3,26,63)
		if not build_mode.is_empty() and not ui.is_open:
			if event.button_index==MOUSE_BUTTON_RIGHT: _cancel_build()
			elif event.button_index==MOUSE_BUTTON_LEFT: _place_build()

func switch_weapon(id: String) -> void:
	if id!="melee" and not id in state.weapons:
		ui.toast("尚未拥有这把枪，按 P 采购；3 随时装备应急撬棍")
		return
	state.current_weapon=id;reload_left=0
	World.Actors.equip(player,id)
	ui.toast("已装备："+("应急撬棍 · 消耗体力，近距离左键挥击" if id=="melee" else Catalog.WEAPONS[id].name))

func _update_aim() -> void:
	var mouse=pointer_position
	var origin=camera.project_ray_origin(mouse)
	var direction=camera.project_ray_normal(mouse)
	var hit=Plane(Vector3.UP,0.0 if not build_mode.is_empty() else 1.05).intersects_ray(origin,direction)
	if hit!=null: aim=Vector3(hit.x,0,hit.z)
	var facing=aim-player.position;facing.y=0
	if facing.length()>0.1: player.rotation.y=atan2(facing.x,facing.z)

func _move_player(delta: float) -> void:
	var axis=Input.get_vector("move_left","move_right","move_up","move_down")
	var move=Vector3(axis.x,0,axis.y).normalized().rotated(Vector3.UP,camera.rotation.y)
	var running=not crouching and sprint_toggled and stamina>0 and move.length()>0 and not Input.is_action_pressed("primary_fire")
	var speed=8.0 if running else 5.6
	if crouching: speed*=0.64
	if running and survival.health.pain>0 and survival.health.suppressed_pain<=0: speed*=0.9
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): speed*=0.7
	stamina=clampf(stamina+(-20.0 if running else 15.0)*delta,0,100)
	if sprint_toggled and stamina<=0:
		sprint_toggled=false;ui.toast("体力耗尽，已切回步行")
	var step=move*speed*delta
	var next=player.position+Vector3(step.x,0,0)
	if not _blocked(next,0.38,true,true): player.position=next
	next=player.position+Vector3(0,0,step.z)
	if not _blocked(next,0.38,true,true): player.position=next
	player.position.x=clampf(player.position.x,-59,59);player.position.z=clampf(player.position.z,-55,55)
	player.position.y=0.0
	World.animate_actor(player,move.length()>0.05,delta)

func _setup_input() -> void:
	var keys={"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],"move_up":[KEY_W,KEY_UP],"move_down":[KEY_S,KEY_DOWN],"sprint":[KEY_SHIFT],"interact":[KEY_E]}
	for action in keys:
		if not InputMap.has_action(action):InputMap.add_action(action)
		for key in keys[action]:
			var event=InputEventKey.new();event.physical_keycode=key
			if not InputMap.action_has_event(action,event):InputMap.action_add_event(action,event)
	if not InputMap.has_action("primary_fire"):
		InputMap.add_action("primary_fire");var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;InputMap.action_add_event("primary_fire",event)

func _in_rect(p: Vector3, center: Vector3, size: Vector2, padding: float = 0) -> bool:
	return absf(p.x-center.x)<size.x*0.5+padding and absf(p.z-center.z)<size.y*0.5+padding

func _wall_size(w: Dictionary) -> Vector2:
	var size=Vector2(6.0 if w.get("initial",false) else 4.0,0.75) if w.id=="gate" else Vector2(1.88,0.75)
	return Vector2(size.y,size.x) if w.get("vertical",false) else size

func _structure_size(w: Dictionary) -> Vector2:
	if w.id in ["wall","gate"]: return _wall_size(w)
	var size=Catalog.BUILDINGS[w.id].size
	return Vector2(size.y,size.x) if w.get("vertical",false) else size

func _dodge() -> void:
	if stamina<30 or dodge_cooldown>0: return
	var direction=aim-player.position;direction.y=0
	if direction.length()<0.01: return
	direction=direction.normalized()
	var moved=false
	for i in range(27):
		var next=player.position+direction*0.1
		if absf(next.x)>59 or absf(next.z)>55 or _blocked(next,0.48,true,true): break
		var enemy_blocked=false
		for e in enemies:
			if e.hp>0 and Vector2(next.x-e.pos.x,next.z-e.pos.z).length()<(1.18 if e.kind=="brute" else 0.98): enemy_blocked=true;break
		if enemy_blocked: break
		player.position=next;moved=true
	if moved: stamina-=30;dodge_cooldown=0.45

func _blocked(p: Vector3, radius: float, include_core: bool = true, ignore_camp: bool = false) -> bool:
	_ensure_collision_grid()
	for ob in static_grid.get(_collision_key(p),[]):
		if not include_core and ob.pos.distance_to(Vector3(0,0,-1))<0.1: continue
		if ignore_camp and ob.get("soft",false): continue
		if _in_rect(p,ob.pos,ob.size,radius): return true
	for w in structure_grid.get(_collision_key(p),[]):
		if ignore_camp and w.id!="wall" and w.id!="gate": continue
		if w.hp>0 and not w.get("open",false) and _in_rect(p,w.pos,_structure_size(w),radius):return true
	return false

func _collision_key(at: Vector3) -> Vector2i:
	return Vector2i(int(floor(at.x/COLLISION_CELL)),int(floor(at.z/COLLISION_CELL)))

func _ensure_collision_grid() -> void:
	if indexed_obstacles!=obstacles.size() or indexed_structures!=walls.size()+placed_buildings.size():_rebuild_collision_grid()

func _grid_insert(grid: Dictionary, record: Dictionary, size: Vector2) -> void:
	var extent=size*0.5+Vector2.ONE*1.25
	var first=_collision_key(record.pos-Vector3(extent.x,0,extent.y))
	var last=_collision_key(record.pos+Vector3(extent.x,0,extent.y))
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			var key=Vector2i(x,z)
			if not grid.has(key):grid[key]=[]
			grid[key].append(record)

func _rebuild_collision_grid() -> void:
	static_grid.clear();structure_grid.clear()
	for ob in obstacles:_grid_insert(static_grid,ob,ob.size)
	for w in walls+placed_buildings:
		var size=_structure_size(w)
		var extent=maxf(size.x,size.y)
		_grid_insert(structure_grid,w,Vector2.ONE*extent)
	indexed_obstacles=obstacles.size();indexed_structures=walls.size()+placed_buildings.size()

func _update_interaction(delta: float) -> void:
	interaction_hint=""
	if not build_mode.is_empty():
		interaction_hint="左键放置 %s  ·  R 旋转  ·  右键取消%s" % [Catalog.RES_NAMES.get(build_mode,build_mode) if build_mode in ["trap","foam"] else Catalog.BUILDINGS[build_mode].name,"" if ghost_valid else "  ·  当前位置不可建造"]
		return
	var holding=Input.is_action_pressed("interact")
	var pressed=holding and not interact_was_down
	interact_was_down=holding
	var site = _near_search_site() if state.phase=="day" else {}
	if search_active:
		if not site.is_empty() and site.id==search_target:
			_update_site_search(site,pressed,delta)
			return
		_reset_search()
	if survival.interact(player.position,pressed): return
	if state.phase=="day":
		for drop in street.drops:
			if player.position.distance_to(drop.pos)<2.6:
				interaction_hint="[E] 搜刮帮派战利品 · 弹药 / 物资"
				if pressed:street.collect(drop)
				return
		for trap in traps:
			if player.position.distance_to(trap.pos)<2.2:
				interaction_hint="[E] 收回未触发的"+str(Catalog.RES_NAMES[trap.kind]) if not trap.active else "缠绕区域正在生效"
				if pressed: _recover_trap(trap)
				return
	if player.position.distance_to(Vector3(0,0,3))<3.6:
		interaction_hint="[E] 存放物资 / 接收幸存者    [Tab] 分配岗位    [B] 扩床位"
		if pressed:
			if not state.bag.is_empty(): state.deposit();ui.toast("物资已存入仓库")
			for f in followers.duplicate():
				if f.node.position.distance_to(Vector3(0,0,3))>7.0:
					ui.toast("等待护送者到达核心，再按 E 接收")
					continue
				if state.add_resident(f.person_name,f.get("survivor_id",""))>=0:
					state.residents.back().hp=float(f.get("hp",80.0))
					f.node.queue_free();followers.erase(f);ui.toast("幸存者已入籍 · Tab 安排工作 / P 训练协防 · B 建帐篷扩床位")
				else:ui.toast("床位已满，按 B → 居住与生产 建帐篷或住所")
		return
	if not site.is_empty():
		_update_site_search(site,pressed,delta)
		return
	var nearest=_nearest_wall(3.0)
	if not nearest.is_empty():
		if nearest.id=="gate":
			interaction_hint="[E] %s%s门" % ["关闭" if nearest.open else "打开","北" if nearest.pos.z<0 else "南"]
			if pressed:
				nearest.open=not nearest.open;nearest.node.position.y=-1.5 if nearest.open else 0
		else:
			interaction_hint="墙体 %d / %d    按住 [E] 修复  ·  [R] 应急加固包 %d  ·  [P] 强化与安装自动火力" % [int(nearest.hp),int(nearest.max_hp),int(state.items.get("repairkit",0))]
			if holding and nearest.hp<nearest.max_hp and repair_cooldown<=0:
				if state.gold>=10 and state.stock.wood>=1:
					state.gold-=10;state.stock.wood-=1;nearest.hp=minf(nearest.max_hp,nearest.hp+75);repair_cooldown=0.65
				else: ui.toast("维修需要10金币和1木材");repair_cooldown=1.0

func _near_search_site() -> Dictionary:
	var closest = INF
	var found: Dictionary = {}
	for site in pois+small_sites:
		var distance=player.position.distance_to(site.pos)
		if distance>(2.0 if site.get("small",false) else 3.8):continue
		var available=not site.loot.is_empty() or int(site.people)>0
		if available and search_active and site.id==search_target:return site
		# Nearby live containers take precedence over an already exhausted landmark.
		var priority=distance if available else distance+10.0
		if priority<closest:
			closest=priority
			found=site
	return found

func _reset_search() -> void:
	search_active=false
	search_progress=0.0
	search_target=""

func _update_site_search(site: Dictionary, pressed: bool, delta: float) -> void:
	var small=bool(site.get("small",false))
	var tier="零散补给" if small else "大型物资点"
	var name=str(site.label)
	if site.loot.is_empty() and int(site.people)==0:
		interaction_hint="%s · 已搜空" % name
		_reset_search()
		return
	if pressed and search_active:
		_reset_search()
		interaction_hint="[E] %s · %s" % [name,tier]
		return
	if pressed:
		search_active=true
		search_target=site.id
		search_duration=float(site.search_time)
		_sound("rummage")
	if not search_active:
		interaction_hint="[E] %s%s · %s" % ["继续搜查 " if site.get("opened",false) else "搜索 ",name,tier]
		return
	search_progress+=delta
	var offset: Vector3=site.pos-player.position
	if offset.length_squared()>0.05: player.rotation.y=atan2(offset.x,offset.z)
	interaction_hint="%s%s · %.1f秒  [E 取消]" % ["翻找" if small else "搜查",name,maxf(0,search_duration-search_progress)]
	if search_progress>=search_duration:
		_search_poi(site)
		_reset_search()
		interaction_hint="%s · %s" % [name,"已搜空" if site.loot.is_empty() and int(site.people)==0 else "仍有物资或幸存者"]

func _search_poi(p: Dictionary) -> void:
	p["opened"]=true
	var summary: Array[String]=[]
	for key in p.loot.keys():
		var taken=0
		while int(p.loot[key])>0:
			if not state.loot(key,1): break
			p.loot[key]-=1;taken+=1
		if taken>0: summary.append("%s+%d" % [Catalog.RES_NAMES.get(key,key),taken])
		if int(p.loot[key])<=0: p.loot.erase(key)
	while p.people>0 and followers.size()<2 and state.residents.size()+followers.size()<mini(state.beds,20):
		if p.get("survivors",[]).is_empty(): survival.add_survivor(p)
		var person: Dictionary=p.survivors.pop_front()
		p.people-=1
		var npc=World.actor(world,Color("aaa789"));npc.position=p.pos+Vector3(1,0,0)
		npc.rotation.y=atan2(player.position.x-npc.position.x,player.position.z-npc.position.z)
		followers.append({"node":npc,"person_name":person.name,"survivor_id":person.id})
		summary.append("1名幸存者跟随")
	_refresh_poi(p)
	if summary.is_empty():
		ui.toast("背包或床位不足，回据点存放物资 / 建造住房")
	else:
		ui.toast("%s · %s%s" % [p.label,"  ".join(summary)," · 还有物资" if not p.loot.is_empty() else ""])
		_sound("found")

func _refresh_poi(p: Dictionary) -> void:
	if p.get("small",false):
		p.signal_ring.visible=not p.loot.is_empty()
		if is_instance_valid(p.container):
			p.container.scale.y=0.62 if p.get("opened",false) else 1.0
		return
	p.marker.visible=not p.loot.is_empty() or p.people>0
	var actors=[]
	for child in p.marker.get_children():
		if child is Node3D and child.get_meta("is_actor",false): actors.append(child)
	while actors.size()<int(p.people):
		var npc=World.actor(p.marker,Color("a9a283"));npc.position=Vector3(1.7+actors.size()*0.8,0,0);npc.rotation.y=0.71;actors.append(npc)
	for i in range(actors.size()): actors[i].visible=i<int(p.people)
	for child in p.marker.get_children():
		if child is MeshInstance3D: child.visible=not p.loot.is_empty()

func _update_followers(delta: float) -> void:
	for f in followers.duplicate():
		var i=followers.find(f)
		var npc=f.node
		var target=player.position+Vector3(-1.0-i*0.8,0,1.4)
		var direction=target-npc.position;direction.y=0
		if direction.length()>1.1:
			npc.position+=direction.normalized()*minf(direction.length(),4.3*delta)
			npc.rotation.y=atan2(direction.x,direction.z)
		else:
			_face_idle(npc,delta)
		World.animate_actor(npc,direction.length()>1.1,delta)
		if float(f.get("hp",80))<=0:
			state.completed["gone/"+str(f.get("survivor_id",""))]=true
			f.node.queue_free();followers.erase(f);ui.toast("一位护送中的幸存者遇难")

func _face_idle(node: Node3D, delta: float) -> void:
	if not is_instance_valid(node): return
	var toward=player.position-node.position;toward.y=0.0
	if toward.length()<0.3:
		toward=Vector3(CAMERA_OFFSET.x,0.0,CAMERA_OFFSET.z)
	var target_angle=atan2(toward.x,toward.z)
	node.rotation.y=lerp_angle(node.rotation.y,target_angle,clampf(delta*3.0,0.0,1.0))

func report(error: String, success: String) -> void:
	ui.toast(success if error.is_empty() else error)

func buy(id: String, warehouse: bool = false) -> void:
	var result=state.buy(id,warehouse)
	report(result,"采购完成"+("，已送入仓库" if warehouse else ""))
	if result.is_empty() and Catalog.WEAPONS.has(id):reload_left=0
	if result.is_empty():World.Actors.equip(player,state.current_weapon)
	if result.is_empty() and state.current_weapon!="melee" and not warehouse and int(state.clips[state.current_weapon])==0:
		var ammo_type=Catalog.WEAPONS[state.current_weapon].ammo
		if int(state.ammo[ammo_type])>0:_reload()

func begin_night(robot_side: int = -1) -> void:
	if state.phase!="day" or ended: return
	if ui!=null and ui.is_open: ui.close()
	_cancel_build()
	_reset_search()
	_ensure_night_side_choice()
	_clear_robots(false)
	state.phase="night"
	street.clear_raiders()
	night_sides=state.scheduled_night_sides().duplicate()
	spawned_armored=0;spawned_cyst=0
	night_total=night_total_for_day(state.day)
	spawn_left=night_total;spawn_timer=2.5
	_apply_phase_lighting()
	ui.toast("第%d夜 · %d个目标 · %s" % [state.day,night_total,night_forecast()])
	_sound("alarm")
	if robot_side>=0 and int(state.items.get("robot",0))>0:
		state.items.robot=int(state.items.robot)-1
		_spawn_robot(robot_side)
		ui.toast("巡逻机器人已部署："+["北侧","东侧","南侧","西侧"][clampi(robot_side,0,3)]+"（使用公共仓库9mm）")

func night_total_for_day(day_value: int) -> int:
	if day_value<=1:return 12
	if day_value==2:return 24
	if day_value==3:return 32
	if day_value==4:return 40
	if day_value==5:return 44
	if day_value==6:return 48
	if day_value==7:return 52
	return 56

func stage_objective() -> String:
	if state.day<=1:return "第1天：买枪与弹药，搜旧街民居，修北门，守北侧首夜"
	if state.day<=4:return "第2—4天：收留并训练2—4名步枪手，尽量四向各一人，备好步枪弹"
	if state.day<=9:return "第5—9天：升级围墙、装墙载自动机枪、补自动维修站"
	if state.day<=14:return "第10—14天：继续加固防线、补弹药与维修；设施升级和最终战役在后续版本"
	return "第15天以后：继续守城；最终Boss战役在后续版本"

func _update_night(delta: float) -> void:
	spawn_timer-=delta
	if spawn_left>0 and spawn_timer<=0 and enemies.size()<32:
		_spawn_enemy();spawn_left-=1
		var group_size=4 if state.day==1 else 8 if state.day==2 else 12
		spawn_timer=3.0 if state.day==1 else 2.0
		if spawn_left>0 and (night_total-spawn_left)%group_size==0:
			spawn_timer=14.0
			ui.toast("下一批尸潮约14秒后抵达 · 及时换弹、补给与修复")
	_update_robots(delta)
	for enemy in enemies.duplicate():
		if enemy.hp<=0: continue
		_update_enemy(enemy,delta)
	for at in robot_explosions:
		_explode(at,4.0,180.0,80.0)
	robot_explosions.clear()
	if spawn_left==0 and enemies.is_empty(): _dawn()

func _spawn_enemy(kind_override: String = "", position_override = null) -> Dictionary:
	var kind=kind_override
	if kind.is_empty():
		kind="walker"
		var spawn_index=night_total-spawn_left
		if state.day==5 and spawn_index==0:
			kind="armored"
		elif state.day==6 and spawn_index==0:
			kind="cyst"
		else:
			if state.day>=2 and (spawn_index==0 or rng.randf()<0.18): kind="runner"
			if state.day>=3 and spawn_left==20: kind="brute"
			if state.day>=5 and kind=="walker" and spawned_armored<4 and rng.randf()<0.08: kind="armored"
			if state.day>=6 and kind=="walker" and spawned_cyst<3 and rng.randf()<0.07: kind="cyst"
	var d=Catalog.ENEMIES[kind]
	var hp=float(d.hp)*_enemy_hp_multiplier()
	var sides=_night_preview_sides()
	if sides.is_empty(): sides=[0]
	var side=int(sides[0]) if sides.size()==1 else int(sides[rng.randi_range(0,sides.size()-1)])
	var edge=_spawn_edge()
	var pos=Vector3(rng.randf_range(-10,10),0,-edge.y)
	if side==1: pos=Vector3(edge.x,0,rng.randf_range(-7,7))
	if side==2: pos=Vector3(-edge.x,0,rng.randf_range(-7,7))
	if side==3: pos=Vector3(rng.randf_range(-10,10),0,edge.y+1.0)
	if position_override!=null: pos=position_override
	pos=_valid_enemy_position(pos,0.75 if kind=="brute" else 0.45,position_override==null)
	var node_kind=kind if kind in ["brute","runner","armored","cyst"] else "zombie"
	var node=World.actor(world,Color(d.color),node_kind)
	node.position=pos;node.rotation.y=0.71
	var e={"id":enemy_serial,"kind":kind,"hp":hp,"max_hp":hp,"pos":pos,"node":node,"cooldown":0.0,"windup":0.0,"aim_pos":pos,"avoid_side":1 if int(enemy_serial)%2==0 else -1,"avoid_time":0.0}
	if kind=="armored": spawned_armored+=1
	if kind=="cyst": spawned_cyst+=1
	enemy_serial+=1;enemies.append(e)
	return e

func night_forecast() -> String:
	var sides_text=_sides_text(_night_preview_sides())
	if state.day==1:return sides_text+" · 3批小规模来袭"
	if state.day==2:return sides_text+" · 有跑者"
	if state.day==3:return sides_text+" · 跑者 / 破墙者"
	if state.day==4:return sides_text+" · 跑者 / 破墙者"
	if state.day==5:return sides_text+" · 护甲感染者首次出现"
	if state.day==6:return sides_text+" · 囊肿感染者首次出现"
	return sides_text+" · 跑者 / 破墙者 / 护甲 / 囊肿"

func _valid_enemy_position(preferred: Vector3, radius: float, outside_camp: bool = false) -> Vector3:
	if not _blocked(preferred,radius) and (not outside_camp or not _inside_safe(preferred,4.0)): return preferred
	for ring in range(1,81):
		for i in range(24):
			var candidate=preferred+Vector3(cos(i*TAU/24),0,sin(i*TAU/24))*float(ring)*0.75
			if absf(candidate.x)<59 and absf(candidate.z)<55 and not _blocked(candidate,radius) and (not outside_camp or not _inside_safe(candidate,4.0)): return candidate
	if outside_camp:
		var edge=_spawn_edge()
		return Vector3(0,0,-edge.y)
	return Vector3(0,0,-18)

func _recover_enemy(e: Dictionary) -> void:
	var at=e.pos
	var edge=_spawn_edge()
	# Recover on the same side of the perimeter so an intact defense is never skipped.
	if absf(at.x)>12.5 or absf(at.z)>12.5:
		if absf(at.z)>=absf(at.x): at=Vector3(clampf(at.x,-10,10),0,-edge.y if at.z<0 else edge.y+1.0)
		else: at=Vector3(-edge.x if at.x<0 else edge.x,0,clampf(at.z,-7,7))
	e.pos=_valid_enemy_position(at,0.75 if e.kind=="brute" else 0.45,true)
	e["progress_origin"]=e.pos;e["stuck_time"]=0.0

func _enemy_hp_multiplier() -> float:
	if state.day<5:return 1.0
	return minf(1.80,1.0+0.08*float(state.day-4))

func _enemy_damage_multiplier() -> float:
	if state.day<=6:return 1.0
	return minf(1.40,1.0+0.05*float(state.day-6))

func _enemy_breached(e: Dictionary) -> bool:
	if bool(e.get("breached",false)):return true
	return absf(e.pos.x)<=12.5 and absf(e.pos.z)<=12.5

func _nearest_survivor_to(at: Vector3, radius: float = 999.0) -> Dictionary:
	var chosen={}
	var best=radius
	for person in state.residents:
		if float(person.get("hp",0.0))<=0.0: continue
		if not defenders.has(person.id): continue
		var actor=defenders[person.id].get("node")
		if not is_instance_valid(actor): continue
		var distance=actor.position.distance_to(at)
		if distance<best:
			best=distance;chosen={"kind":"resident","pos":actor.position,"node":actor,"person":person}
	for f in followers:
		if float(f.get("hp",80.0))<=0.0: continue
		var node=f.get("node")
		if not is_instance_valid(node): continue
		var distance=node.position.distance_to(at)
		if distance<best:
			best=distance;chosen={"kind":"follower","pos":node.position,"node":node,"follower":f}
	for robot in robots:
		if float(robot.get("hp",0.0))<=0.0: continue
		var robot_node=robot.get("node")
		if not is_instance_valid(robot_node): continue
		var distance=robot.pos.distance_to(at)
		if distance<best:
			best=distance;chosen={"kind":"robot","pos":robot.pos,"node":robot_node,"robot":robot}
	return chosen

func _damage_survivor_target(target: Dictionary, amount: float) -> void:
	if target.is_empty(): return
	if target.kind=="resident":
		var person:Dictionary=target.person
		if not person in state.residents or float(person.get("hp",0.0))<=0.0: return
		person.hp=float(person.hp)-amount
		_hurt_flash(target.node)
		if float(person.hp)<=0.0:
			state.remove_resident(person)
			ui.toast("一位居民在守城中牺牲")
	else:
		if target.kind=="robot":
			var robot:Dictionary=target.get("robot",{})
			if robot.is_empty() or not robot in robots: return
			robot.hp=float(robot.get("hp",0.0))-amount
			_hurt_flash(target.node)
			if float(robot.hp)<=0.0:_destroy_robot(robot,true)
			return
		var follower:Dictionary=target.get("follower",{})
		if follower.is_empty() or not follower in followers: return
		follower["hp"]=float(follower.get("hp",80.0))-amount
		_hurt_flash(target.node)
		if float(follower.get("hp",0.0))<=0.0:
			state.completed["gone/"+str(follower.get("survivor_id",""))]=true
			if is_instance_valid(follower.node):follower.node.queue_free()
			followers.erase(follower)
			ui.toast("一位护送中的幸存者遇难")

func _spawn_robot(side: int, at_override = null, hp: float = 50.0, cooldown: float = 0.0, clip: int = 0) -> Dictionary:
	side=clampi(side,0,3)
	var route:Array=ROBOT_SIDE_ENDPOINTS[side]
	var pos:Vector3=route[0] if at_override==null else at_override
	var node=World.patrol_robot(world)
	node.position=pos
	var facing=route[1]-pos;facing.y=0.0
	if facing.length()>0.1:node.rotation.y=atan2(facing.x,facing.z)
	var robot={"node":node,"pos":pos,"hp":float(hp),"max_hp":50.0,"side":side,"cooldown":float(cooldown),"clip":int(clip),"goal":1}
	robots.append(robot)
	return robot

func _destroy_robot(robot: Dictionary, explode: bool = false) -> void:
	if not robot in robots:return
	robots.erase(robot)
	if explode:
		robot_explosions.append(robot.pos)
		ui.toast("巡逻机器人被毁 · 原地殉爆")
	if is_instance_valid(robot.get("node")):robot.node.queue_free()

func _clear_robots(explode: bool = false) -> void:
	for robot in robots.duplicate():
		_destroy_robot(robot,explode)

func _update_robots(delta: float) -> void:
	for robot in robots.duplicate():
		if float(robot.get("hp",0.0))<=0.0:
			_destroy_robot(robot,true)
			continue
		robot.cooldown=maxf(0.0,float(robot.get("cooldown",0.0))-delta)
		if int(robot.get("clip",0))<=0 and float(robot.cooldown)<=0.0:
			var amount=mini(60,int(state.warehouse_ammo.get("9mm",0)))
			state.warehouse_ammo["9mm"]=int(state.warehouse_ammo.get("9mm",0))-amount
			robot["clip"]=int(robot.get("clip",0))+amount
			if amount>0:robot.cooldown=2.5
		var target=_defense_target(robot.pos,18.0,Vector3.ZERO,true)
		if not target.is_empty():
			var direction=target.pos-robot.pos;direction.y=0.0;direction=direction.normalized()
			robot.node.rotation.y=atan2(direction.x,direction.z)
			if float(robot.cooldown)<=0.0 and int(robot.get("clip",0))>0:
				robot.clip=int(robot.get("clip",0))-1
				robot.cooldown=0.16
				_hitscan(robot.pos+Vector3(0,1.1,0),direction,18,12.0,Color("f1c97e"))
			robot.node.position=robot.pos
			continue
		var route:Array=ROBOT_SIDE_ENDPOINTS[int(robot.side)]
		var goal=route[int(robot.get("goal",1))]
		var old_position:Vector3=robot.pos
		var next_position=robot.pos.move_toward(goal,2.2*delta)
		robot.pos=next_position
		robot.node.position=next_position
		var movement=next_position-old_position
		if movement.length()>0.005:robot.node.rotation.y=atan2(movement.x,movement.z)
		if next_position.distance_to(goal)<0.25:robot["goal"]=0 if int(robot.get("goal",1))==1 else 1

func _update_enemy(e: Dictionary, delta: float) -> void:
	var previous_position:Vector3=e.pos
	var d=Catalog.ENEMIES[e.kind]
	var body_radius=0.75 if e.kind in ["brute","armored"] else 0.45
	if _blocked_static(e.pos,body_radius): _recover_enemy(e)
	e.cooldown=maxf(0,e.cooldown-delta)
	var interval=float(d.get("interval",1.0))
	var target=Vector3(0,0,0)
	var target_kind="core"
	var target_data={}
	if _enemy_breached(e):
		e["breached"]=true
		target_data=_nearest_survivor_to(e.pos)
		if not target_data.is_empty():
			target=target_data.pos;target_kind=str(target_data.kind)
		else:
			target=player.position;target_kind="player"
	elif e.pos.distance_to(player.position)<4.0:
		target=player.position;target_kind="player"
	var direction=target-e.pos;direction.y=0
	if float(e.get("windup",0.0))>0.0:
		e.windup=maxf(0.0,float(e.windup)-delta)
		var aim_direction=e.aim_pos-e.pos;aim_direction.y=0
		if aim_direction.length()>0.1: e.node.rotation.y=atan2(aim_direction.x,aim_direction.z)
		e.node.position=e.pos+Vector3(0,absf(sin(simulation_time*8+e.id))*0.045,0)
		World.animate_actor(e.node,false,delta)
		if float(e.windup)<=0.0: _cast_cyst(e)
		return
	if e.kind=="cyst":
		var pick=_cyst_target(e)
		if not pick.is_empty():
			var aim_direction=pick.pos-e.pos;aim_direction.y=0
			if aim_direction.length()>0.1: e.node.rotation.y=atan2(aim_direction.x,aim_direction.z)
			e.aim_pos=pick.pos
			if e.cooldown<=0:
				e.windup=1.2;e["windup_kind"]=pick.kind
			e.node.position=e.pos+Vector3(0,absf(sin(simulation_time*8+e.id))*0.045,0)
			World.animate_actor(e.node,false,delta)
			return
	var attacking=false
	if target_kind in ["resident","follower","robot"]:
		if e.pos.distance_to(target)<1.1:
			attacking=true
			if e.cooldown<=0:
				_damage_survivor_target(target_data,float(d.damage)*_enemy_damage_multiplier())
				e.cooldown=interval
	if target_kind=="player" and e.pos.distance_to(player.position)<1.1:
		attacking=true
		if e.cooldown<=0: survival.hurt(float(d.damage)*_enemy_damage_multiplier(),e.kind);e.cooldown=interval
	if not attacking:
		var speed=float(d.speed)
		for trap in traps:
			if trap.kind=="foam" and trap.active and e.pos.distance_to(trap.pos)<3:
				speed*=0.5
				break
		var walk_direction=direction.normalized()
		var direct_next=e.pos+walk_direction*speed*delta
		if float(e.get("avoid_time",0.0))>0.0:
			e.avoid_time=maxf(0.0,float(e.avoid_time)-delta)
			if not _blocked_static(direct_next,body_radius):
				e.avoid_time=0.0
			else:
				var avoid_dir=Vector3(-walk_direction.z,0,walk_direction.x)*float(e.get("avoid_side",1))
				walk_direction=(avoid_dir*0.95+walk_direction*0.08).normalized()
		var step=walk_direction*speed*delta
		var next=e.pos+step
		var blocked_wall={}
		var blocker_distance=INF
		_ensure_collision_grid()
		for w in structure_grid.get(_collision_key(next),[]):
			if w.hp<=0 or w.get("open",false): continue
			var size=_structure_size(w)
			if _in_rect(next,w.pos,size,0.75 if e.kind in ["brute","armored"] else 0.5):
				var distance=next.distance_squared_to(w.pos)
				if distance<blocker_distance:
					blocked_wall=w
					blocker_distance=distance
		if not blocked_wall.is_empty():
			attacking=true
			if e.cooldown<=0:
				if e.kind=="cyst":
					e.windup=1.2;e["windup_kind"]="wall";e.aim_pos=blocked_wall.pos
				else:
					var resistance=0.75 if e.kind=="brute" and blocked_wall.get("plated",false) else 1.0
					blocked_wall.hp-=float(d.wall_damage)*resistance*_enemy_damage_multiplier();e.cooldown=interval
					blocked_wall["hit_time"]=simulation_time
					blocked_wall.node.scale.y=maxf(0.75,float(blocked_wall.hp)/float(blocked_wall.max_hp)*0.25+0.75)
					if blocked_wall.hp<=0: _destroy_structure(blocked_wall)
		elif _blocked_static(next,body_radius):
			if float(e.get("avoid_time",0.0))<=0.0:
				e.avoid_time=4.0
				var probe=Vector3(-direction.z,0,direction.x).normalized()
				var pick=int(e.get("avoid_side",1))
				if _blocked_static(e.pos+probe,body_radius): pick=-pick
				e.avoid_side=pick
			var side_dir=Vector3(-direction.z,0,direction.x).normalized()*float(e.get("avoid_side",1))
			var side_next=e.pos+side_dir*speed*delta
			if not _blocked_static(side_next,body_radius): e.pos=side_next
			else:
				e.avoid_side=-int(e.get("avoid_side",1))
				var other=e.pos-side_dir*speed*delta
				if not _blocked_static(other,body_radius): e.pos=other
		else: e.pos=next
	if attacking:
		e["stuck_time"]=0.0;e["progress_origin"]=e.pos
	else:
		e["stuck_time"]=float(e.get("stuck_time",0.0))+delta
		if not e.has("progress_origin"): e["progress_origin"]=e.pos
		if e.stuck_time>=4.0:
			if e.progress_origin.distance_to(target)-e.pos.distance_to(target)<0.5: _recover_enemy(e)
			e["stuck_time"]=0.0;e["progress_origin"]=e.pos
	e.node.position=e.pos+Vector3(0,absf(sin(simulation_time*8+e.id))*0.045,0)
	if float(e.get("windup",0.0))<=0.0:
		e.node.rotation.y=atan2(direction.x,direction.z)
	World.animate_actor(e.node,e.pos.distance_to(previous_position)>0.005,delta)

func _line_clear(from: Vector3, to: Vector3) -> bool:
	for ob in _shot_cover():
		if _segment_rect(from,to,ob.pos,ob.size): return false
	for w in walls:
		if w.hp>0 and not w.get("open",false) and _segment_rect(from,to,w.pos,_wall_size(w)): return false
	return true

func _cyst_target(e: Dictionary) -> Dictionary:
	var d=Catalog.ENEMIES[e.kind]
	var reach=float(d.get("range",10.0))
	if _enemy_breached(e):
		var survivor=_nearest_survivor_to(e.pos)
		if not survivor.is_empty() and survivor.pos.distance_to(e.pos)<=reach and _line_clear(e.pos,survivor.pos):
			return {"kind":"survivor","pos":survivor.pos}
	if e.pos.distance_to(player.position)<=reach and _line_clear(e.pos,player.position):
		return {"kind":"player","pos":player.position}
	return {}

func _cast_cyst(e: Dictionary) -> void:
	var d=Catalog.ENEMIES[e.kind]
	var at=Vector3(e.aim_pos.x,0.0,e.aim_pos.z)
	_create_spit_effect(at,e.pos+Vector3(0,1.2,0)-at,1.0,1.0,str(e.get("windup_kind","player")),float(d.damage)*_enemy_damage_multiplier(),20.0,float(d.wall_damage)*_enemy_damage_multiplier())
	e.windup=0.0
	e.cooldown=float(d.get("interval",4.5))

func _create_spit_effect(at: Vector3, start_offset: Vector3, left: float, duration: float, kind: String, damage: float, poison: float, wall_damage: float) -> void:
	var root=Node3D.new();world.add_child(root);root.position=at
	World.ring(root,Vector3(0,0.1,0),1.6,Color("b8d36b"))
	var orb=World.cylinder(root,start_offset,0.18,0.36,Color("b8d36b"))
	effects.append({"node":root,"type":"spit","left":left,"duration":duration,"target":at,"start_offset":start_offset,"kind":kind,"damage":damage,"poison":poison,"wall_damage":wall_damage,"orb":orb})

func _apply_spit(fx: Dictionary) -> void:
	if fx.kind=="player":
		if player.position.distance_to(fx.target)<=1.6:
			survival.hurt(float(fx.damage),"cyst")
			survival.health.poison=minf(100.0,float(survival.health.poison)+float(fx.poison))
			ui.toast("囊肿感染者命中 · 中毒累积，离开落点并使用解毒剂")
	elif fx.kind=="core":
		if Vector3(0,0,-1).distance_to(fx.target)<=2.2:
			state.core_hp-=float(fx.wall_damage)
	elif fx.kind=="survivor":
		var target=_nearest_survivor_to(fx.target,1.6)
		if not target.is_empty(): _damage_survivor_target(target,float(fx.damage))
	elif fx.kind=="wall":
		var best={}
		for w in walls:
			if w.hp>0 and w.pos.distance_to(fx.target)<1.1: best=w;break
		if not best.is_empty():
			best.hp-=float(fx.wall_damage);best["hit_time"]=simulation_time
			best.node.scale.y=maxf(0.75,float(best.hp)/float(best.max_hp)*0.25+0.75)
			if best.hp<=0: _destroy_structure(best)

func _blocked_static(p: Vector3, radius: float) -> bool:
	_ensure_collision_grid()
	for ob in static_grid.get(_collision_key(p),[]):
		if ob.get("soft",false): continue
		if ob.pos.distance_to(Vector3(0,0,-1))<0.1: continue
		if _in_rect(p,ob.pos,ob.size,radius): return true
	return false

func _destroy_structure(w: Dictionary) -> void:
	w.hp=0;w.node.hide()
	if w.get("turret",false) and is_instance_valid(w.get("turret_node")): w.turret_node.hide()
	if w.id=="house": state.beds=maxi(2,state.beds-4)
	if w.id=="tent": state.beds=maxi(2,state.beds-2)
	for b in state.buildings:
		if b.get("uid",-1)==w.get("uid",-2): b.hp=0
	state.reconcile_jobs()
	ui.toast("%s被摧毁，注意防线缺口！" % Catalog.BUILDINGS[w.id].name)

func _dawn() -> void:
	var bonus=state.day==1 and not state.completed.get("first_night_bonus",false)
	if bonus:state.gold+=180;state.completed.first_night_bonus=true
	var clear_bonus=0
	if state.day>=2:
		clear_bonus=80+30*int(state.day)
		state.gold+=clear_bonus
	last_night_kills=night_total
	last_clear_bonus=clear_bonus
	last_first_bonus=180 if bonus else 0
	state.dawn()
	_clear_robots(false)
	robot_explosions.clear()
	var auto_deposited=survival.auto_collect_kill_drops()
	night_sides=[]
	_ensure_night_side_choice()
	_apply_phase_lighting()
	survival.prepare_day()
	street.prepare_day()
	save_game()
	_sound("dawn")
	ui.show_day_report({"night_day":int(state.day)-1,"kills":last_night_kills,"first_bonus":last_first_bonus,"clear_bonus":clear_bonus,"supply_note":survival.supply_note,"auto_deposited":auto_deposited})

func _apply_phase_lighting() -> void:
	var night=state.phase=="night"
	sun.light_energy=0.28 if night else 0.72;sun.light_color=Color("95b9c9" if night else "e3e7e5")
	environment.environment.ambient_light_color=Color("a2bfc1" if night else "b3c0c7")
	environment.environment.ambient_light_energy=0.42 if night else 0.4
	environment.environment.background_color=Color("172e37" if night else "65757e")
	environment.environment.fog_light_color=Color("314c50" if night else "6e7c84")

func _reload() -> void:
	if state.current_weapon=="melee" or reload_left>0: return
	var w=Catalog.WEAPONS[state.current_weapon]
	if state.clips[state.current_weapon]>=_mag_size(): return
	if state.ammo[w.ammo]<=0: ui.toast("没有备用弹药 · 3 切撬棍 / P 采购 / 白天搜索弹药");return
	reload_left=float(w.reload)

func _mag_size() -> int:
	var w=Catalog.WEAPONS[state.current_weapon]
	return int(ceil(float(w.mag)*(1.25 if int(state.levels[state.current_weapon])>=3 else 1.0)))

func _finish_reload() -> void:
	if state.current_weapon=="melee": return
	var w=Catalog.WEAPONS[state.current_weapon]
	var amount=mini(_mag_size()-int(state.clips[state.current_weapon]),int(state.ammo[w.ammo]))
	state.clips[state.current_weapon]+=amount;state.ammo[w.ammo]-=amount

func _fire_player() -> void:
	if not survival.treatment.is_empty(): return
	if attack_left>0 or reload_left>0: return
	var direction=aim-player.position;direction.y=0;direction=direction.normalized()
	if state.current_weapon=="melee":
		if stamina<15:return
		stamina-=15
		attack_left=0.65
		for e in combat_targets():
			if e.pos.distance_to(player.position)<2.2 and direction.dot((e.pos-player.position).normalized())>0:
				var clear=true
				for ob in _shot_cover():
					if _segment_rect(player.position,e.pos,ob.pos,ob.size):clear=false;break
				if clear:_damage_enemy(e,30.0,player.position)
		_flash(player.position+direction+Vector3(0,1,0),Color("d4e4ad"),0.18)
		return
	var id=state.current_weapon
	var w=Catalog.WEAPONS[id]
	if int(state.clips[id])<=0: _reload();return
	state.clips[id]-=1;attack_left=float(w.rate)
	if state.phase=="day":street.hear_shot(player.position)
	var pellets=8 if id=="shotgun" else 1
	for i in range(pellets):
		var spread=float(w.spread)*(0.5 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 1.0)
		if survival.health.pain>0 and survival.health.suppressed_pain<=0: spread*=1.15
		var shot=direction.rotated(Vector3.UP,rng.randf_range(-spread,spread))
		_hitscan(player.position+Vector3(0,1.1,0),shot,float(w.range),Catalog.weapon_damage(id,int(state.levels[id])),Color("e8cc8d"))
	_sound("shot")

func _hitscan(origin: Vector3, direction: Vector3, distance: float, damage: float, color: Color) -> void:
	var hit_enemy={}
	var hit_distance=distance
	for ob in _shot_cover():
		var entry=_segment_rect_entry(origin,origin+direction*distance,ob.pos,ob.size)
		if entry>=0: hit_distance=minf(hit_distance,entry*distance)
	for enemy in combat_targets():
		if enemy.hp<=0: continue
		var offset=enemy.pos-Vector3(origin.x,0,origin.z)
		var along=offset.dot(direction)
		var radius=0.7 if enemy.kind=="brute" else 0.5
		if along>0 and along<hit_distance and (offset-direction*along).length()<radius:
			hit_enemy=enemy;hit_distance=along
	var end=origin+direction*hit_distance
	_tracer(origin,end,color)
	if not hit_enemy.is_empty(): _damage_enemy(hit_enemy,damage,origin)

func _segment_rect(from: Vector3, to: Vector3, at: Vector3, rect_size: Vector2) -> bool:
	return _segment_rect_entry(from,to,at,rect_size)>=0

func _segment_rect_entry(from: Vector3, to: Vector3, at: Vector3, rect_size: Vector2) -> float:
	var a=Vector2(from.x,from.z)-Vector2(at.x,at.z)
	var step=Vector2(to.x-from.x,to.z-from.z);var half=rect_size*0.5
	var enter=0.0;var leave=1.0
	for axis in range(2):
		if absf(step[axis])<0.00001:
			if absf(a[axis])>half[axis]: return -1.0
		else:
			var low=(-half[axis]-a[axis])/step[axis];var high=(half[axis]-a[axis])/step[axis]
			enter=maxf(enter,minf(low,high));leave=minf(leave,maxf(low,high))
			if enter>leave: return -1.0
	return enter

func _shot_cover() -> Array:
	var cover:Array=[]
	for ob in obstacles:
		if not ob.get("soft",false): cover.append(ob)
	return cover

func _blast_cover() -> Array:
	var cover=_shot_cover()
	for b in placed_buildings:
		if b.hp>0 and b.id!="farm": cover.append({"pos":b.pos,"size":_structure_size(b)})
	return cover

func _damage_enemy(e: Dictionary, damage: float, source = null) -> void:
	if e.kind=="raider":street.damage(e,damage);return
	if e.hp<=0: return
	if e.kind=="armored" and source != null:
		var front=Vector3(sin(e.node.rotation.y),0,cos(e.node.rotation.y))
		var to_source=source-e.pos;to_source.y=0
		if to_source.length()>0.01 and front.dot(to_source.normalized())>0.3:
			damage*=1.0-float(Catalog.ENEMIES[e.kind].get("front_armor",0.0))
	e.hp-=damage
	_hurt_flash(e.node)
	if e.hp<=0:
		if not int(e.id) in state.rewarded: survival.enemy_drop(e)
		state.reward_kill(int(e.id),int(Catalog.ENEMIES[e.kind].reward))
		_flash(e.pos+Vector3(0,0.4,0),Color("bca77b"),0.28)
		e.node.queue_free();enemies.erase(e)

func combat_targets() -> Array:
	return enemies.duplicate()+street.raiders.duplicate()

func _throw_grenade() -> void:
	if state.items.grenade<=0: ui.toast("没有手雷，一级制作台可制作；警务点也有首次奖励");return
	if grenade_cooldown>0: return
	state.items.grenade-=1;grenade_cooldown=1.0
	var target=aim
	var delta=target-player.position
	if delta.length()>18: target=player.position+delta.normalized()*18
	var node=World.cylinder(world,player.position+Vector3(0,1,0),0.15,0.28,Color("c6b572"))
	effects.append({"node":node,"type":"grenade","left":1.5,"duration":1.5,"start":player.position+Vector3(0,1,0),"target":target})

func _explode(at: Vector3, radius: float, center_damage: float, edge_damage: float) -> void:
	for e in combat_targets():
		var distance=e.pos.distance_to(at)
		if distance<=radius:
			var occluded=false
			for ob in _blast_cover():
				if _segment_rect(at,e.pos,ob.pos,ob.size): occluded=true;break
			if not occluded: _damage_enemy(e,lerpf(center_damage,edge_damage,distance/radius))
	var node=World.cylinder(world,at+Vector3(0,0.3,0),radius,0.5,Color("e6a759"))
	var mat=node.material_override;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color.a=0.65;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	effects.append({"node":node,"type":"blast","left":0.45,"duration":0.45})
	_sound("boom")

func _heal() -> void:
	if survival.health.bleed==2 and int(state.items.get("hemostat",0))>0:
		survival.start_treatment("hemostat")
	elif survival.health.bleed==1 and int(state.items.get("bandage",0))>0:
		survival.start_treatment("bandage")
	else:
		survival.start_treatment("medkit")

func _update_residents(delta: float) -> void:
	var alive_ids=[]
	for person in state.residents:
		alive_ids.append(person.id)
		if not defenders.has(person.id):
			var actor=World.actor(world,Color("78aa9b") if person.role!="civilian" else Color("a89d7a"),"guard" if person.role!="civilian" else "human")
			defenders[person.id]={"node":actor,"cooldown":0.0,"role":person.role}
		var actor_data=defenders[person.id]
		if actor_data.role!=person.role:
			actor_data.node.queue_free();actor_data.node=World.actor(world,Color("78aa9b"),"guard");actor_data.role=person.role
		if person.role=="civilian" or person.has("care"):
			var target=Vector3(-3.5+float(person.id%4)*1.3,0,5.5)
			var medical_post=survival.patient_post(person)
			if medical_post!=null:
				target=medical_post
			elif person.job in ["farm","water","wood"] and state.phase=="day":
				var work_sites=[]
				for site in placed_buildings:
					if site.id==person.job and site.hp>0:work_sites.append(site)
				if not work_sites.is_empty():target=work_sites[int(person.id/2)%work_sites.size()].pos+Vector3(-0.9 if person.id%2 else 0.9,0,1.8)
			if not actor_data.get("positioned",false):actor_data.node.position=Vector3(-3.5,0,5.5);actor_data["positioned"]=true
			var old_position:Vector3=actor_data.node.position
			var destination=target
			if _segment_rect(old_position,target,Vector3(0,0,-1),Vector2(7,5.5)):
				destination=Vector3(5 if target.x>=0 else -5,0,old_position.z)
				if absf(old_position.x-destination.x)<0.2:destination=Vector3(destination.x,0,target.z)
			actor_data.node.position=old_position.move_toward(destination,2.4*delta)
			var movement:Vector3=actor_data.node.position-old_position
			if movement.length()>0.01:actor_data.node.rotation.y=atan2(movement.x,movement.z)
			else:_face_idle(actor_data.node,delta)
			World.animate_actor(actor_data.node,movement.length()>0.01,delta)
			survival.advance_patient(person,actor_data.node.position,medical_post,delta)
			continue
		var guard_side=guard_side_for(person)
		var patrol_info=_guard_patrol_info(person)
		var patrol:Array=patrol_info.route
		var guard_slot=int(patrol_info.slot)
		var endpoint_a:Vector3=patrol[0]
		var endpoint_b:Vector3=patrol[1]
		if int(actor_data.get("guard_slot",-1))!=guard_slot:
			actor_data["guard_slot"]=guard_slot
			actor_data["guard_side"]=guard_side
			actor_data["patrol_goal"]=1
			actor_data.node.position=endpoint_a
		var at:Vector3=actor_data.node.position
		actor_data.cooldown=maxf(0,actor_data.cooldown-delta)
		var target={}
		if state.phase=="night" and not person.training:
			var ammo_type="rifle" if person.role=="rifleman" else "9mm"
			var mag=15 if person.role=="rifleman" else 60
			if int(person.clip)<=0 and actor_data.cooldown<=0:
				var amount=mini(mag,int(state.warehouse_ammo[ammo_type]))
				state.warehouse_ammo[ammo_type]-=amount;person.clip=amount
				if amount>0: actor_data.cooldown=2.5
			# 守城人员沿墙巡逻时，只要敌人进入射程且有射界就打，不再限制正面扇区。
			target=_defense_target(at,18.0,Vector3.ZERO,true)
			var aim_delay=0.7 if person.role=="rifleman" else 0.0
			if target.is_empty():
				actor_data["aim_id"]=-1
				actor_data["aim_left"]=0.0
			else:
				if int(actor_data.get("aim_id",-1))!=int(target.id):
					actor_data["aim_id"]=int(target.id)
					actor_data["aim_left"]=aim_delay
				actor_data["aim_left"]=maxf(0.0,float(actor_data.get("aim_left",0.0))-delta)
		else:
			actor_data["aim_id"]=-1
			actor_data["aim_left"]=0.0
		if not target.is_empty():
			var direction=(target.pos-at).normalized();actor_data.node.rotation.y=atan2(direction.x,direction.z)
			if actor_data.cooldown<=0 and int(person.clip)>0 and float(actor_data.get("aim_left",0.0))<=0.0:
				person.clip-=1;actor_data.cooldown=2.0 if person.role=="rifleman" else 0.16
				_hitscan(at+Vector3(0,1.1,0),direction,18,30 if person.role=="rifleman" else 12,Color("9bdac5"))
			World.animate_actor(actor_data.node,false,delta)
		elif person.training:
			actor_data.node.position=at
			_face_idle(actor_data.node,delta)
			World.animate_actor(actor_data.node,false,delta)
		else:
			var patrol_goal=endpoint_b if int(actor_data.get("patrol_goal",1))==1 else endpoint_a
			var old_position:Vector3=at
			var next_position=at.move_toward(patrol_goal,2.2*delta)
			actor_data.node.position=next_position
			var movement=next_position-old_position
			if movement.length()>0.005:
				actor_data.node.rotation.y=atan2(movement.x,movement.z)
			elif next_position.distance_to(patrol_goal)<0.25:
				actor_data["patrol_goal"]=0 if int(actor_data.get("patrol_goal",1))==1 else 1
				var other=endpoint_a if patrol_goal==endpoint_b else endpoint_b
				var facing=other-next_position;facing.y=0.0
				if facing.length()>0.01: actor_data.node.rotation.y=atan2(facing.x,facing.z)
			World.animate_actor(actor_data.node,movement.length()>0.005,delta)
	for person in state.residents.duplicate():
		if person.hp<=0:
			state.remove_resident(person);alive_ids.erase(person.id);ui.toast("一位居民在守城中牺牲")
	for id in defenders.keys():
		if not id in alive_ids:
			defenders[id].node.queue_free();defenders.erase(id)
	for w in walls:
		if not w.get("turret",false) or w.hp<=0: continue
		w["gun_cooldown"]=maxf(0,float(w.get("gun_cooldown",0))-delta)
		if state.phase!="night": continue
		var clip=int(w.get("gun_clip",0))
		if clip<=0 and w.gun_cooldown<=0:
			var amount=mini(60,int(state.warehouse_ammo["9mm"]))
			state.warehouse_ammo["9mm"]-=amount;w["gun_clip"]=amount
			if amount>0: w.gun_cooldown=3.0
		var target=_defense_target(w.pos,18,w.pos.normalized())
		if not target.is_empty():
			var direction=(target.pos-w.pos).normalized();w.turret_node.rotation.y=atan2(direction.x,direction.z)
			if w.gun_cooldown<=0 and int(w.get("gun_clip",0))>0:
				w.gun_clip-=1;w.gun_cooldown=0.2
				_hitscan(w.pos+Vector3(0,2.1,0),direction,18,12,Color("f1c97e"))

func _defense_target(at: Vector3, distance: float, forward: Vector3, any_direction: bool = false) -> Dictionary:
	var chosen={};var best=distance
	for enemy in enemies:
		var direction=enemy.pos-at;direction.y=0
		if direction.length()>best or (not any_direction and direction.normalized().dot(forward)<0.2): continue
		var blocked=false
		for ob in _shot_cover():
			if _segment_rect(at,enemy.pos,ob.pos,ob.size): blocked=true;break
		if not blocked: chosen=enemy;best=direction.length()
	return chosen

func guard_side_for(person: Dictionary) -> int:
	if person.has("patrol_side"):
		return clampi(int(person.patrol_side),0,3)
	var index=clampi(int(person.get("post",0)),0,7)
	return [0,0,1,3,3,1,2,2][index]

func _guard_patrol_info(person: Dictionary) -> Dictionary:
	var side=guard_side_for(person)
	var same_side=[]
	for other in state.residents:
		if other.role!="civilian" and guard_side_for(other)==side: same_side.append(other)
	var half=0
	for i in range(same_side.size()):
		if int(same_side[i].id)==int(person.id):
			half=i%2
			break
	return {"route":GUARD_PATROLS[int(GUARD_SIDE_ROUTES[side][half])],"slot":side*2+half}

func set_guard_side(person_id: int, side: int) -> void:
	for person in state.residents:
		if int(person.id)==person_id and person.role!="civilian":
			person["patrol_side"]=clampi(side,0,3)
			ui.toast("巡逻侧已调整："+["北侧","东侧","南侧","西侧"][clampi(side,0,3)])
			return

func auto_assign_guard_sides() -> void:
	var guards=[]
	for person in state.residents:
		if person.role!="civilian": guards.append(person)
	guards.sort_custom(func(a,b):return int(a.id)<int(b.id))
	for i in range(guards.size()):
		guards[i]["patrol_side"]=i%4
	ui.toast("已自动分散 %d 名协防到四个方向" % guards.size())

func rotate_guard_posts() -> void:
	guard_direction=(guard_direction+1)%4
	ui.toast("巡逻墙段已调整："+["北侧","东侧","南侧","西侧"][guard_direction])

func _nearest_wall(distance: float = 5.0) -> Dictionary:
	var best={};var closest=distance
	for w in walls:
		if w.hp<=0: continue
		var d=w.pos.distance_to(player.position)
		if d<closest: closest=d;best=w
	return best

func start_build(id: String) -> void:
	if state.phase!="day": ui.toast("新设施与陷阱只能在白天部署");return
	if id=="lumber" and state.safe_level<1: ui.toast("完成一级营地扩建后解锁伐木棚");return
	if id in ["trap","foam"] and int(state.items.get(id,0))<=0: ui.toast("库存没有该陷阱，一级制作台可制作爆破陷阱");return
	_cancel_build();build_mode=id
	_reset_search()
	ghost=World.structure(world,"wall" if id in ["trap","foam"] else id,Vector3.ZERO)
	for child in ghost.get_children():
		if child is MeshInstance3D:
			var mat=child.material_override.duplicate();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color=Color(0.5,0.9,0.7,0.45);child.material_override=mat;child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_ghost()

func build_north_gate() -> void:
	if state.phase!="day":ui.toast("请在白天修建北门");return
	var at=Vector3(-1,0,-12);var replaced=[]
	for w in walls:
		if w.hp<=0:continue
		if w.id=="gate" and w.pos.distance_to(at)<3:ui.toast("北门已经建好，靠近按 E 开关");return
		if _in_rect(w.pos,at,Vector2(3.9,1)):
			if w.id!="wall" or w.get("turret",false) or w.get("constructing",false):ui.toast("请先保留北门位置，带设备的墙段不能直接改门");return
			replaced.append(w)
	if _in_rect(player.position,at,Vector2(4,0.75),0.5):ui.toast("请离开北门缺口后再修建");return
	var price=maxi(0,80-40*replaced.size());var wood=maxi(0,10-5*replaced.size())
	if state.gold<price or state.stock.wood<wood:ui.toast("修北门需要 %d金币和%d已入库木材；原缺口木墙可折抵" % [price,wood]);return
	state.gold-=price;state.stock.wood-=wood
	for w in replaced:w.node.queue_free();walls.erase(w)
	var node=World.structure(world,"gate",at)
	walls.append({"id":"gate","pos":at,"hp":400.0,"max_hp":400.0,"node":node,"initial":false,"open":false,"vertical":false,"turret":false,"level":1})
	_rebuild_collision_grid()
	ui.toast("北门已修好 · 靠近按 E 开关 · 原有两段木墙已折抵造价")

func _update_ghost() -> void:
	if not is_instance_valid(ghost): return
	ghost.position=Vector3(roundf(aim.x/2)*2,0,roundf(aim.z/2)*2)
	if build_mode=="gate" and not build_vertical and absf(aim.z+12)<2 and absf(aim.x+1)<3:ghost.position=Vector3(-1,0,-12)
	ghost.rotation.y=PI/2 if build_vertical else 0
	ghost_valid=absf(ghost.position.x)<=state.safe_half() and absf(ghost.position.z)<=state.safe_half()
	var size=Vector2(1.3,1.3) if build_mode in ["trap","foam"] else _structure_size({"id":build_mode,"vertical":build_vertical})
	for w in walls+placed_buildings:
		if w.hp<=0: continue
		var other_size=_structure_size(w)
		if absf(w.pos.x-ghost.position.x)<(other_size.x+size.x)*0.5-0.1 and absf(w.pos.z-ghost.position.z)<(other_size.y+size.y)*0.5-0.1: ghost_valid=false
	for ob in obstacles:
		if absf(ob.pos.x-ghost.position.x)<(ob.size.x+size.x)*0.5 and absf(ob.pos.z-ghost.position.z)<(ob.size.y+size.y)*0.5: ghost_valid=false
	for trap in traps:
		if absf(trap.pos.x-ghost.position.x)<(1.3+size.x)*0.5 and absf(trap.pos.z-ghost.position.z)<(1.3+size.y)*0.5: ghost_valid=false
	for site in pois+small_sites:
		var protected=2.0+maxf(size.x,size.y)*0.5
		if site.pos.distance_to(ghost.position)<protected: ghost_valid=false
	if survival!=null:
		for cache in survival.caches:
			var protected=2.0+maxf(size.x,size.y)*0.5
			if cache.pos.distance_to(ghost.position)<protected: ghost_valid=false
	if _in_rect(player.position,ghost.position,size,0.5): ghost_valid=false

func _place_build() -> void:
	_update_ghost()
	if not is_instance_valid(ghost) or not ghost_valid: ui.toast("这个位置无法放置");return
	var at=ghost.position
	if build_mode in ["trap","foam"]:
		if int(state.items.get(build_mode,0))<=0: ui.toast("陷阱已用完");_cancel_build();return
		state.items[build_mode]-=1
		_add_trap(build_mode,at)
		ui.toast(str(Catalog.RES_NAMES[build_mode])+"已部署 · 敌人靠近自动触发")
		_update_ghost()
		return
	var err=state.pay_build(build_mode)
	if not err.is_empty(): ui.toast(err);return
	var d=Catalog.BUILDINGS[build_mode]
	var node=World.structure(world,build_mode,at)
	node.rotation.y=PI/2 if build_vertical else 0
	var record={"id":build_mode,"pos":at,"hp":float(d.hp),"max_hp":float(d.hp),"node":node,"initial":false,"open":false,"vertical":build_vertical,"turret":false,"level":1,"uid":Time.get_ticks_usec()}
	if build_mode in ["wall","gate"]: walls.append(record)
	else:
		placed_buildings.append(record)
		state.buildings.append({"id":build_mode,"uid":record.uid,"hp":record.hp,"level":1})
	ui.toast("%s建造完成" % d.name)
	_update_ghost()

func can_afford(cost: Dictionary) -> bool:
	if state.gold<int(cost.get("gold",0)):return false
	for key in cost:
		if key=="gold":continue
		if int(state.stock.get(key,0))<int(cost[key]):return false
	return true

func upgrade_workbench(building: Dictionary) -> bool:
	if building.id!="bench" or float(building.get("hp",0.0))<=0.0:return false
	var level=int(building.get("level",1))
	if level>=3:
		ui.toast("制作台已满级")
		return false
	var cost:Dictionary=Catalog.BENCH_UPGRADES[level+1]
	if not can_afford(cost):
		ui.toast("升级所需金币或材料不足")
		return false
	state.gold-=int(cost.gold)
	for key in cost:
		if key=="gold":continue
		state.stock[key]=int(state.stock.get(key,0))-int(cost[key])
	building["level"]=level+1
	for b in state.buildings:
		if int(b.get("uid",-1))==int(building.get("uid",-2)):
			b["level"]=level+1
	ui.toast("制作台升级至 Lv.%d" % (level+1))
	return true

func _recover_trap(trap: Dictionary) -> void:
	if state.phase!="day" or not trap in traps or trap.get("active",false): return
	if player.position.distance_to(trap.pos)>=2.2: return
	state.items[trap.kind]=int(state.items.get(trap.kind,0))+1;trap.node.queue_free();traps.erase(trap)
	ui.toast("已收回尚未触发的陷阱")

func _cancel_build() -> void:
	build_mode=""
	if is_instance_valid(ghost): ghost.queue_free()
	ghost=null

func install_turret() -> void:
	if not construction.is_empty(): ui.toast("已有一项城防施工正在进行");return
	if state.day<3: ui.toast("自动机枪在守住第二夜后开放");return
	var w=_nearest_wall(4.5)
	if w.is_empty() or w.id=="gate": ui.toast("请站到要安装机枪的墙段旁边");return
	if w.turret or w.get("constructing",false): ui.toast("该墙段已有设备或正在施工");return
	if state.gold<650 or state.stock.metal<10: ui.toast("需要650金币与10已入库金属");return
	state.gold-=650;state.stock.metal-=10
	w["constructing"]=true;construction.append({"wall":w,"kind":"turret","left":8.0})
	ui.toast("自动机枪安装开始，8秒后上线")

func upgrade_wall() -> void:
	if not construction.is_empty(): ui.toast("已有一项城防施工正在进行");return
	if state.day<2: ui.toast("守住首夜后开放围墙强化");return
	var w=_nearest_wall(4.5)
	if w.is_empty() or w.id=="gate": ui.toast("请靠近一段围墙");return
	if w.level>=2 or w.get("constructing",false): ui.toast("该墙已强化或正在施工");return
	if state.gold<120 or state.stock.metal<5: ui.toast("需要120金币与5已入库金属");return
	state.gold-=120;state.stock.metal-=5
	w["constructing"]=true;construction.append({"wall":w,"kind":"upgrade","left":8.0})
	ui.toast("围墙强化开始，保持原剩余耐久比例")

func _update_construction(delta: float) -> void:
	for task in construction.duplicate():
		var w=task.wall
		if w.hp<=0:
			state.gold+=650 if task.kind=="turret" else 120;state.stock.metal+=10 if task.kind=="turret" else 5
			construction.erase(task);continue
		task.left-=delta
		if task.left>0: continue
		w.constructing=false
		if task.kind=="turret":
			w.turret=true;w["turret_node"]=World.turret(world);w.turret_node.position=w.pos
		else:
			w.hp=float(w.hp)/float(w.max_hp)*700;w.max_hp=700;w.level=2
			World.box(w.node,Vector3(0,0.6,0.35),Vector3(1.75,0.95,0.12),Color("7d9690"))
		construction.erase(task)
		ui.toast("城防施工完成")

func _add_trap(kind: String, at: Vector3, left: float=0.0) -> void:
	var color=Color("78aa91") if kind=="foam" else Color("a58f5f")
	var node=World.box(world,at+Vector3(0,0.08,0),Vector3(1.3,0.16,1.3),color)
	World.ring(node,Vector3(0,0.03,0),1.0,color.lightened(0.35))
	if left>0:World.ring(node,Vector3(0,0.03,0),3.0,color.lightened(0.35))
	traps.append({"pos":at,"node":node,"kind":kind,"active":left>0,"left":left})

func _update_traps(delta: float=0.0) -> void:
	for trap in traps.duplicate():
		if trap.active:
			trap.left-=delta
			if trap.left<=0:trap.node.queue_free();traps.erase(trap)
	if state.phase!="night": return
	for trap in traps.duplicate():
		if trap.active: continue
		for enemy in enemies.duplicate():
			if enemy.pos.distance_to(trap.pos)<2.0:
				if trap.kind=="foam":
					trap.active=true;trap.left=8.0
					World.ring(trap.node,Vector3(0,0.03,0),3.0,Color("78c6aa"))
					break
				_explode(trap.pos,4.0,180,80)
				trap.node.queue_free();traps.erase(trap);break

func _tracer(from: Vector3, to: Vector3, color: Color) -> void:
	var node=World.box(world,(from+to)*0.5,Vector3(0.035,0.035,maxf(0.1,from.distance_to(to))),color)
	if from.distance_to(to)>0.1: node.look_at(to,Vector3.UP)
	node.material_override=World.material(color,true)
	effects.append({"node":node,"type":"tracer","left":0.065,"duration":0.065})
	_flash(from,Color("f6cf83"),0.045)

func _flash(at: Vector3, color: Color, duration: float) -> void:
	var node=World.box(world,at,Vector3(0.24,0.24,0.24),color)
	node.material_override=World.material(color,true)
	effects.append({"node":node,"type":"flash","left":duration,"duration":duration})

func _hurt_flash(actor: Node3D) -> void:
	_flash(actor.position+Vector3(0,1.1,0),Color("d88164"),0.09)

func _update_effects(delta: float) -> void:
	for fx in effects.duplicate():
		fx.left-=delta
		if fx.type=="grenade":
			var t=1.0-float(fx.left)/float(fx.duration)
			fx.node.position=fx.start.lerp(fx.target,t)+Vector3(0,sin(t*PI)*4,0)
			if fx.left<=0: _explode(fx.target,4,100,40)
		elif fx.type=="blast":
			fx.node.scale=Vector3.ONE*(1.2-float(fx.left)/float(fx.duration)*0.2)
		elif fx.type=="spit":
			var t=1.0-float(fx.left)/float(fx.duration)
			if is_instance_valid(fx.orb):
				fx.orb.position=fx.start_offset.lerp(Vector3(0,0.8,0),t)+Vector3(0,sin(t*PI)*2.0,0)
			if fx.left<=0: _apply_spit(fx)
		if fx.left<=0:
			fx.node.queue_free();effects.erase(fx)

func _make_sounds() -> void:
	for id in ["shot","boom","alarm","dawn","rummage","found"]:
		var duration=0.075 if id=="shot" else (0.4 if id=="boom" else 0.28 if id in ["rummage","found"] else 0.55)
		var bytes=PackedByteArray();var samples=int(22050*duration)
		bytes.resize(samples*2)
		for i in range(samples):
			var t=float(i)/22050.0;var envelope=pow(1.0-float(i)/samples,2)
			var wave=sin(t*TAU*(700 if id=="alarm" else 440))
			if id in ["shot","boom"]: wave=randf_range(-1,1)*0.6+sin(t*TAU*(130 if id=="shot" else 55))*0.4
			if id=="rummage": wave=randf_range(-1,1)*0.28*(0.5+0.5*sin(t*TAU*13))
			if id=="found": wave=sin(t*TAU*(420 if t<0.08 else 570))*0.24
			bytes.encode_s16(i*2,int(wave*envelope*9500))
		var stream=AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS;stream.mix_rate=22050;stream.data=bytes
		sounds[id]=stream
	if DisplayServer.get_name()=="headless":return
	var wind_bytes=PackedByteArray();var sample_count=22050*6;wind_bytes.resize(sample_count*2)
	var wind_rng=RandomNumberGenerator.new();wind_rng.seed=813;var low=0.0
	for i in range(sample_count):
		low=lerpf(low,wind_rng.randf_range(-1,1),0.045)
		var t=float(i)/22050.0
		var fade=sin(PI*float(i)/sample_count)
		var wind=low*(0.6+0.4*sin(t*TAU/6))+sin(t*TAU*48)*0.025
		wind_bytes.encode_s16(i*2,int(wind*fade*11000))
	var ambience=AudioStreamWAV.new();ambience.format=AudioStreamWAV.FORMAT_16_BITS;ambience.mix_rate=22050;ambience.data=wind_bytes;ambience.loop_mode=AudioStreamWAV.LOOP_FORWARD;ambience.loop_end=sample_count
	var wind_player=AudioStreamPlayer.new();add_child(wind_player);wind_player.stream=ambience;wind_player.volume_db=-17;wind_player.play()

func _sound(id: String) -> void:
	if DisplayServer.get_name()=="headless": return
	var audio=AudioStreamPlayer.new();add_child(audio);audio.stream=sounds[id];audio.volume_db=-13 if id=="shot" else -8;audio.finished.connect(audio.queue_free);audio.play()

func _pack_pos(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func _unpack_pos(a: Array) -> Vector3:
	return Vector3(float(a[0]),float(a[1]),float(a[2]))

func save_game() -> void:
	var data={"player":_pack_pos(player.position),"enemies":[],"walls":[],"buildings":[],"pois":[],"traps":[],"robots":[],"spawn_left":spawn_left,"night_total":night_total,"spawn_timer":spawn_timer,"enemy_serial":enemy_serial,"guard_direction":guard_direction,"followers":[],"construction":[],"grenades":[],"spits":[],"stamina":stamina,"attack_left":attack_left,"reload_left":reload_left,"grenade_cooldown":grenade_cooldown,"night_sides":night_sides.duplicate(),"spawned_armored":spawned_armored,"spawned_cyst":spawned_cyst}
	data.street=street.snapshot()
	data.survival=survival.snapshot()
	data.crouching=crouching
	for e in enemies:
		var saved_enemy={"id":e.id,"kind":e.kind,"hp":e.hp,"pos":_pack_pos(e.pos),"cooldown":e.cooldown,"windup":float(e.get("windup",0.0)),"aim_pos":_pack_pos(e.get("aim_pos",e.pos)),"windup_kind":str(e.get("windup_kind",""))}
		data.enemies.append(saved_enemy)
	for group in [[walls,"walls"],[placed_buildings,"buildings"]]:
		for w in group[0]:
			var packed={}
			for key in w:
				if key in ["node","turret_node"]: continue
				packed[key]=_pack_pos(w.pos) if key=="pos" else w[key]
			data[group[1]].append(packed)
	for p in pois+small_sites: data.pois.append({"id":p.id,"loot":p.loot.duplicate(),"people":p.people,"survivors":p.get("survivors",[]).duplicate(true),"opened":p.get("opened",false)})
	for t in traps: data.traps.append({"pos":_pack_pos(t.pos),"kind":t.kind,"left":t.get("left",0.0)})
	for robot in robots: data.robots.append({"pos":_pack_pos(robot.pos),"hp":float(robot.hp),"side":int(robot.side),"cooldown":float(robot.get("cooldown",0.0)),"clip":int(robot.get("clip",0))})
	for f in followers: data.followers.append({"pos":_pack_pos(f.node.position),"person_name":f.person_name,"hp":f.get("hp",80.0),"survivor_id":f.get("survivor_id","")})
	for c in construction: data.construction.append({"index":walls.find(c.wall),"kind":c.kind,"left":c.left})
	for fx in effects:
		if fx.type=="grenade": data.grenades.append({"left":fx.left,"duration":fx.duration,"start":_pack_pos(fx.start),"target":_pack_pos(fx.target)})
		elif fx.type=="spit": data.spits.append({"left":fx.left,"duration":fx.duration,"target":_pack_pos(fx.target),"start_offset":_pack_pos(fx.start_offset),"kind":fx.kind,"damage":fx.damage,"poison":fx.poison,"wall_damage":fx.wall_damage})
	state.world_save=data
	var result=state.save_to(save_path)
	ui.toast("进度已保存到本机" if result==OK else "保存失败，请检查目录权限")

func load_game() -> bool:
	var source=save_path
	if source==CURRENT_SAVE and not FileAccess.file_exists(source):source=LEGACY_SAVE
	if not state.load_from(source): ui.toast("尚未找到有效存档，可重新开始或继续当前进度");return false
	_cancel_build()
	_reset_search()
	sprint_toggled=false
	world.queue_free()
	walls=[];enemies=[];placed_buildings=[];followers=[];defenders={};robots=[];robot_explosions=[];traps=[];effects=[];construction=[]
	_make_world()
	street=Street.new();street.game=self
	survival=Survival.new();survival.game=self
	var data=state.world_save
	crouching=bool(data.get("crouching",false))
	night_sides=[]
	for side in data.get("night_sides",[]): night_sides.append(int(side))
	if state.phase=="night" and night_sides.is_empty(): night_sides=_legacy_night_sides(state.day)
	if data.is_empty(): ended=false;_apply_phase_lighting();street.prepare_day();survival.seed_waiting_people();return true
	player.position=_unpack_pos(data.player)
	for w in walls: w.node.queue_free()
	walls=[]
	for group in [["walls",walls],["buildings",placed_buildings]]:
		for packed in data.get(group[0],[]):
			var w=packed.duplicate(true);w.pos=_unpack_pos(packed.pos)
			w.node=World.structure(world,w.id,w.pos)
			if w.id=="gate" and w.get("initial",false): w.node.scale.x=1.5
			if w.get("vertical",false): w.node.rotation.y=PI/2
			if w.get("open",false): w.node.position.y=-1.5
			if w.get("turret",false): w.turret_node=World.turret(world);w.turret_node.position=w.pos
			if w.get("plated",false):survival.decorate_plate(w)
			if float(w.hp)<=0: w.node.hide()
			group[1].append(w)
	_rebuild_collision_grid()
	spawned_armored=0;spawned_cyst=0
	for e in data.get("enemies",[]):
		var record=_spawn_enemy(e.kind,_unpack_pos(e.pos));record.id=int(e.id);record.hp=float(e.hp);record.cooldown=float(e.cooldown)
		record["windup"]=float(e.get("windup",0.0))
		record["aim_pos"]=_unpack_pos(e.aim_pos) if e.has("aim_pos") else record.pos
		record["windup_kind"]=str(e.get("windup_kind",""))
	if data.has("spawned_armored"): spawned_armored=int(data.spawned_armored)
	if data.has("spawned_cyst"): spawned_cyst=int(data.spawned_cyst)
	var sites_by_id={}
	for p in pois+small_sites:sites_by_id[p.id]=p
	for packed in data.get("pois",[]):
		if sites_by_id.has(packed.id):
			var p=sites_by_id[packed.id]
			p.loot=packed.loot;p.people=int(packed.people)
			p.opened=bool(packed.get("opened",false))
			if packed.has("survivors"):p.survivors=packed.survivors
	for p in pois+small_sites: _refresh_poi(p)
	for t in data.get("traps",[]):
		_add_trap(t.kind,_unpack_pos(t.pos),float(t.get("left",0)))
	for robot in data.get("robots",[]):
		_spawn_robot(int(robot.get("side",0)),_unpack_pos(robot.pos),float(robot.get("hp",50.0)),float(robot.get("cooldown",0.0)),int(robot.get("clip",0)))
	for f in data.get("followers",[]):
		var node=World.actor(world,Color("aaa789"));node.position=_unpack_pos(f.pos)
		followers.append({"node":node,"person_name":f.person_name,"hp":f.get("hp",80.0),"survivor_id":f.get("survivor_id","")})
	for c in data.get("construction",[]):
		if int(c.index)>=0 and int(c.index)<walls.size(): construction.append({"wall":walls[int(c.index)],"kind":c.kind,"left":float(c.left)})
	for packed in data.get("grenades",[]):
		var start=_unpack_pos(packed.start);var target=_unpack_pos(packed.target)
		var node=World.cylinder(world,start,0.15,0.28,Color("c6b572"))
		effects.append({"node":node,"type":"grenade","left":float(packed.left),"duration":float(packed.duration),"start":start,"target":target})
	for packed in data.get("spits",[]):
		_create_spit_effect(_unpack_pos(packed.target),_unpack_pos(packed.start_offset),float(packed.left),float(packed.duration),str(packed.get("kind","player")),float(packed.damage),float(packed.poison),float(packed.wall_damage))
	spawn_left=int(data.get("spawn_left",0));night_total=int(data.get("night_total",0));spawn_timer=float(data.get("spawn_timer",1));enemy_serial=int(data.get("enemy_serial",1000));guard_direction=int(data.get("guard_direction",0))
	street.restore(data.get("street",{}))
	survival.restore(data.get("survival",{}))
	_rebuild_collision_grid()
	_apply_phase_lighting();state.reconcile_jobs()
	stamina=float(data.get("stamina",100));attack_left=float(data.get("attack_left",0));reload_left=float(data.get("reload_left",0));grenade_cooldown=float(data.get("grenade_cooldown",0))
	ended=false;_update_effects(0.0);ui.toast("已恢复保存时的完整进度")
	auto_repair_timer=0.0
	_ensure_night_side_choice()
	return true
