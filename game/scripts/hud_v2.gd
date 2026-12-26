extends CanvasLayer

const Catalog=preload("res://scripts/catalog.gd")
const INK=Color("eef2ed")
const MUTED=Color("a9bac5")
const GOLD=Color("edb46e")
const TEAL=Color("76cbb0")
const SURFACE=Color("17252f")
var game
var root: Control
var modal: Control
var modal_body: VBoxContainer
var modal_title: Label
var modal_subtitle: Label
var modal_notice: Label
var close_button: Button
var is_open=false
var result_won=false
var mode=""
var shop_tab="weapons"
var inventory_tab="gear"
var warehouse_delivery=false
var build_tab="living"
var status: Label
var resources: Label
var health: ProgressBar
var stamina_bar: ProgressBar
var health_label: Label
var condition_label: Label
var weapon_label: Label
var ammo_label: Label
var equipment_label: Label
var task_label: Label
var task_panel: PanelContainer
var prompt: Label
var prompt_frame: PanelContainer
var search_bar: ProgressBar
var toast_label: Label
var toast_frame: PanelContainer
var toast_time=0.0
var location_labels={}
var minimap
var footer_hint: Label
var settings_volume=0.65
var workbench_ammo_destination="warehouse"

class AimOverlay extends Control:
	var game
	func _process(_delta: float) -> void:queue_redraw()
	func _draw() -> void:
		if game==null or game.ui==null or game.ui.is_open or game.ui.pointer_over_interface():return
		var actor_marker=game.camera.unproject_position(game.player.position+Vector3(0,2.1,0))
		draw_colored_polygon(PackedVector2Array([actor_marker+Vector2(-9,-12),actor_marker+Vector2(9,-12),actor_marker+Vector2(0,1)]),Color("101b24"))
		draw_colored_polygon(PackedVector2Array([actor_marker+Vector2(-5,-10),actor_marker+Vector2(5,-10),actor_marker+Vector2(0,-3)]),Color("edb46e"))
		var center=game.pointer_position
		var gap=5.0+minf(4.0,game.attack_left*12)
		for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_line(center+direction*gap,center+direction*(gap+7),Color("101b24"),5,true)
			draw_line(center+direction*gap,center+direction*(gap+7),Color("f3eee0"),2,true)
		for enemy in game.combat_targets():
			if (enemy.hp>=enemy.max_hp and enemy.kind!="raider") or enemy.hp<=0 or enemy.pos.distance_to(game.player.position)>26:continue
			var at=game.camera.unproject_position(enemy.pos+Vector3(0,2.1,0))
			draw_rect(Rect2(at-Vector2(18,2),Vector2(36,5)),Color("101b24"))
			draw_rect(Rect2(at-Vector2(17,1),Vector2(34*enemy.hp/enemy.max_hp,3)),Color("d58b69"))
			if enemy.kind=="raider":
				draw_string(game.ui.root.theme.default_font,at+Vector2(-20,-8),"掠夺者",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f1b877"))
				if enemy.windup>0:
					var target=game.camera.unproject_position(enemy.aim_pos+Vector3(0,0.15,0))
					draw_line(at,target,Color(1,0.4,0.2,0.7),2,true)
					draw_arc(target,20,0,TAU,32,Color("f2a061"),3,true)
				if enemy.get("grenadier",false):
					draw_string(game.ui.root.theme.default_font,at+Vector2(24,-8),"掷弹手",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("b7d05b"))
				if float(enemy.get("gas_windup",0.0))>0:
					var gas_target=game.camera.unproject_position(enemy.gas_target+Vector3(0,0.15,0))
					draw_line(at,gas_target,Color(0.7,0.9,0.3,0.7),2,true)
					draw_arc(gas_target,20,0,TAU,32,Color("b7d05b"),3,true)
			elif enemy.kind in ["armored","cyst"]:
				draw_string(game.ui.root.theme.default_font,at+Vector2(-28,-8),Catalog.ENEMIES[enemy.kind].name,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("c8d99a") if enemy.kind=="cyst" else Color("c0cac4"))

class MiniMap extends Control:
	var game
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("101b24"))
		var c=size*0.5;var scale_factor=size.x/126.0
		for i in range(-2,3):
			draw_line(Vector2(c.x+i*size.x/5,0),Vector2(c.x+i*size.x/5,size.y),Color(0.5,0.65,0.7,0.12))
			draw_line(Vector2(0,c.y+i*size.y/5),Vector2(size.x,c.y+i*size.y/5),Color(0.5,0.65,0.7,0.12))
		if game==null:return
		draw_rect(Rect2(c-Vector2(12,12)*scale_factor,Vector2(24,24)*scale_factor),Color("728e91"),false,1.5)
		var safe_half=game.state.safe_half()
		draw_rect(Rect2(c-Vector2(safe_half,safe_half)*scale_factor,Vector2(safe_half*2.0,safe_half*2.0)*scale_factor),Color(0.36,0.82,0.72,0.65),false,1.0)
		var compass=[Vector2(c.x,3),Vector2(size.x-3,c.y),Vector2(3,c.y),Vector2(c.x,size.y-3)]
		var compass_font=game.ui.root.theme.default_font
		draw_string(compass_font,Vector2(c.x-5,15),"北",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("a9bac5"))
		draw_string(compass_font,Vector2(size.x-15,c.y-5),"东",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("a9bac5"))
		draw_string(compass_font,Vector2(4,c.y-5),"西",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("a9bac5"))
		draw_string(compass_font,Vector2(c.x-5,size.y-4),"南",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("a9bac5"))
		for side in game._night_preview_sides():
			draw_circle(compass[int(side)],3.0,Color("edb46e"))
		for p in game.pois:
			var color=Color("edb46e") if not p.loot.is_empty() else Color("556574")
			if p.people>0:color=Color("76cbb0")
			draw_circle(c+Vector2(p.pos.x,p.pos.z)*scale_factor,3.0,color)
		for enemy in game.enemies:
			if enemy.hp>0:
				var enemy_color=Color("ed867b")
				if enemy.kind=="armored":enemy_color=Color("a7b3ac")
				elif enemy.kind=="cyst":enemy_color=Color("b8cf65")
				draw_circle(c+Vector2(enemy.pos.x,enemy.pos.z)*scale_factor,1.8,enemy_color)
		if game.street!=null:
			for r in game.street.raiders:draw_circle(c+Vector2(r.pos.x,r.pos.z)*scale_factor,3,Color("ed9b59"))
			for drop in game.street.drops:draw_circle(c+Vector2(drop.pos.x,drop.pos.z)*scale_factor,2.5,Color("f3d09a"))
			for cloud in game.street.gas_clouds:draw_arc(c+Vector2(cloud.pos.x,cloud.pos.z)*scale_factor,float(cloud.radius)*scale_factor,0,TAU,20,Color("b8c96a"),1.5,true)
		if game.survival!=null:
			for cache in game.survival.caches:
				var marker=c+Vector2(cache.pos.x,cache.pos.z)*scale_factor
				draw_rect(Rect2(marker-Vector2(2,2),Vector2(5,5)),Color("86e4e0") if cache.id.begins_with("supply") else Color("e9bb78"))
			if game.survival.toxic_open and not game.survival.vented:
				var site=game.survival.TOXIC_SITE
				draw_arc(c+Vector2(site.x,site.z)*scale_factor,5*scale_factor,0,TAU,24,Color("bfd374"),1.5,true)
		for w in game.walls:
			if w.id=="gate" and w.hp>0:draw_circle(c+Vector2(w.pos.x,w.pos.z)*scale_factor,2.5,Color("dd9879") if w.open else Color("76cbb0"))
		if is_instance_valid(game.player):
			var p=c+Vector2(game.player.position.x,game.player.position.z)*scale_factor
			draw_circle(p,4.0,Color("f5f4e9"));draw_arc(p,7,0,TAU,20,Color("edb46e"),1.2)
		draw_string(ThemeDB.fallback_font,Vector2(8,15),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("a9bac5"))

class ItemIcon extends Control:
	var kind="pistol"
	func _draw() -> void:
		var c=size*0.5
		var color=Color("c8d6d3")
		if kind in ["pistol","smg","rifle","shotgun"]:
			var length=70.0 if kind!="pistol" else 43.0
			draw_style_box(_rounded(Color("101b24")),Rect2(Vector2.ZERO,size))
			draw_rect(Rect2(c+Vector2(-length/2,-7),Vector2(length,12)),color)
			draw_rect(Rect2(c+Vector2(-14,4),Vector2(13,20)),Color("b89a73"))
			draw_rect(Rect2(c+Vector2(length/2,-3),Vector2(15,4)),color)
			if kind!="pistol":
				draw_rect(Rect2(c+Vector2(-length/2-14,-3),Vector2(16,12)),Color("697f83"))
				draw_rect(Rect2(c+Vector2(2,5),Vector2(10,18)),Color("697f83"))
		elif kind.begins_with("ammo"):
			for i in range(5):
				var x=c.x-26+i*13
				draw_rect(Rect2(Vector2(x,c.y-11),Vector2(8,29)),Color("d7ac64"))
				draw_colored_polygon(PackedVector2Array([Vector2(x,c.y-11),Vector2(x+4,c.y-19),Vector2(x+8,c.y-11)]),Color("ddd2aa"))
		elif kind in ["rifleman","gunner","units"]:
			draw_circle(c+Vector2(0,-12),12,Color("76cbb0"));draw_rect(Rect2(c+Vector2(-18,3),Vector2(36,24)),Color("6b8c89"));draw_line(c+Vector2(-24,17),c+Vector2(31,-3),color,6)
		elif kind in ["medkit","aid","clinic","hemostat"]:
			draw_style_box(_rounded(Color("7a4846")),Rect2(c-Vector2(27,22),Vector2(54,44)));draw_rect(Rect2(c-Vector2(5,14),Vector2(10,28)),color);draw_rect(Rect2(c-Vector2(14,5),Vector2(28,10)),color)
		elif kind=="bandage":
			draw_style_box(_rounded(Color("ded1aa")),Rect2(c-Vector2(26,12),Vector2(52,24)))
			draw_rect(Rect2(c-Vector2(9,8),Vector2(18,16)),Color("b89875"))
		elif kind in ["cleanser","painkiller","antibiotic","antidote"]:
			var tint=Color("78b3aa") if kind=="cleanser" else Color("aa905d") if kind=="painkiller" else Color("84a879") if kind=="antibiotic" else Color("9e8ab6")
			draw_style_box(_rounded(tint),Rect2(c-Vector2(15,14),Vector2(30,35)))
			draw_rect(Rect2(c-Vector2(11,21),Vector2(22,9)),color)
			draw_line(c+Vector2(-7,4),c+Vector2(7,4),Color("eae5d8"),3)
		elif kind in ["meal","food","cook"]:
			draw_style_box(_rounded(Color("a48857")),Rect2(c-Vector2(27,2),Vector2(54,21)))
			for x in [-12,0,12]:draw_line(c+Vector2(x,-7),c+Vector2(x+3,-21),Color("dae5dc"),2,true)
		elif kind=="bench":
			draw_rect(Rect2(c-Vector2(28,8),Vector2(56,10)),Color("c7a773"))
			for x in [-22,17]:draw_rect(Rect2(c+Vector2(x,2),Vector2(5,22)),Color("849c92"))
			draw_line(c+Vector2(-12,-11),c+Vector2(8,-22),color,6,true)
		elif kind=="flare":
			draw_line(c+Vector2(-19,16),c+Vector2(16,-12),Color("d08c69"),8,true)
			draw_circle(c+Vector2(19,-15),7,Color("ffc681"))
		elif kind in ["turret","upgrade"]:
			draw_rect(Rect2(c+Vector2(-23,12),Vector2(46,8)),Color("647d82"));draw_line(c+Vector2(0,12),c+Vector2(0,-3),color,6);draw_rect(Rect2(c+Vector2(-19,-18),Vector2(38,18)),Color("76cbb0"));draw_line(c+Vector2(12,-10),c+Vector2(43,-17),color,6)
		elif kind=="wall" or kind=="gate":
			draw_rect(Rect2(c+Vector2(-30,-5),Vector2(60,28)),Color("849c92"))
			for x in [-30,-6,18]:draw_rect(Rect2(c+Vector2(x,-17),Vector2(12,13)),color)
			if kind=="gate":draw_rect(Rect2(c+Vector2(-8,1),Vector2(16,22)),Color("14232e"))
		elif kind in ["trap","foam","plate"]:
			draw_rect(Rect2(c+Vector2(-29,4),Vector2(58,15)),Color("879681"));draw_line(c+Vector2(-20,-14),c+Vector2(20,14),Color("e3af67"),5);draw_line(c+Vector2(20,-14),c+Vector2(-20,14),Color("e3af67"),5)
		elif kind=="water":
			draw_circle(c+Vector2(0,8),17,Color("7bb8c8"));draw_colored_polygon(PackedVector2Array([c+Vector2(-15,0),c+Vector2(0,-26),c+Vector2(15,0)]),Color("7bb8c8"))
		elif kind=="farm":
			draw_line(c+Vector2(0,23),c+Vector2(0,-15),Color("9bba86"),5);draw_ellipse(c+Vector2(-14,-4),Color("9bba86"));draw_ellipse(c+Vector2(13,-15),Color("9bba86"))
		elif kind=="wood":
			draw_style_box(_rounded(Color("101b24")),Rect2(Vector2.ZERO,size))
			for i in range(3):
				var y=c.y-15+i*14
				draw_rect(Rect2(Vector2(c.x-28,y),Vector2(46,11)),Color("a78358"))
				draw_circle(Vector2(c.x+20,y+5.5),5.5,Color("d0a56f"));draw_circle(Vector2(c.x+20,y+5.5),2.5,Color("8a6a47"))
		elif kind=="metal":
			draw_style_box(_rounded(Color("101b24")),Rect2(Vector2.ZERO,size))
			draw_circle(c,22,Color("8b9998"));draw_circle(c,10,Color("20303d"))
			for i in range(8):
				var a=TAU*float(i)/8.0
				draw_line(c+Vector2(cos(a),sin(a))*17,c+Vector2(cos(a),sin(a))*27,Color("8b9998"),7)
		elif kind=="cloth":
			draw_style_box(_rounded(Color("101b24")),Rect2(Vector2.ZERO,size))
			draw_rect(Rect2(c-Vector2(28,16),Vector2(56,32)),Color("7da69f"))
			draw_line(c+Vector2(-20,-7),c+Vector2(18,-7),Color("c6d9cc"),3);draw_line(c+Vector2(-8,0),c+Vector2(24,0),Color("4f716d"),3)
		elif kind=="rubber":
			draw_circle(c,23,Color("2e383c"));draw_circle(c,11,Color("101b24"));draw_circle(c,5,Color("4f5e61"))
		elif kind=="tendon":
			draw_arc(c+Vector2(0,1),19,-1.4,1.4,14,Color("cf8a7d"),7,true)
			draw_circle(c+Vector2(-19,8),5,Color("b7675f"));draw_circle(c+Vector2(19,-7),5,Color("b7675f"))
		elif kind=="bone":
			draw_line(c+Vector2(-17,12),c+Vector2(17,-12),Color("e3e0cf"),9,true)
			for offset in [Vector2(-20,9),Vector2(-14,17),Vector2(14,-17),Vector2(20,-9)]:draw_circle(c+offset,6,Color("e3e0cf"))
		elif kind=="medical":
			draw_style_box(_rounded(Color("688f8b")),Rect2(c-Vector2(27,22),Vector2(54,44)))
			draw_rect(Rect2(c-Vector2(6,15),Vector2(12,30)),Color("eef2ed"));draw_rect(Rect2(c-Vector2(15,6),Vector2(30,12)),Color("eef2ed"))
		elif kind=="grenade":
			draw_circle(c,20,Color("536b4e"));draw_rect(Rect2(c+Vector2(-7,-27),Vector2(14,9)),Color("a9b49a"));draw_arc(c+Vector2(8,-27),8,-1.2,0.8,8,Color("c8b474"),4,true)
		elif kind=="repairkit":
			draw_style_box(_rounded(Color("7b8a7f")),Rect2(c-Vector2(27,17),Vector2(54,34)));draw_rect(Rect2(c+Vector2(-8,0),Vector2(16,4)),Color("d8c58c"));draw_arc(c+Vector2(0,-18),14,PI,TAU,10,Color("b7c3b3"),4,true)
		elif kind=="robot":
			draw_rect(Rect2(c+Vector2(-24,6),Vector2(48,16)),Color("596a68"))
			draw_rect(Rect2(c+Vector2(-16,-12),Vector2(32,15)),Color("829a91"))
			draw_circle(c+Vector2(-12,20),7,Color("2c3a3c"));draw_circle(c+Vector2(12,20),7,Color("2c3a3c"))
			draw_circle(c+Vector2(0,-16),4,Color("e3b35e"))
			draw_line(c+Vector2(14,-2),c+Vector2(37,-10),color,6,true)
		elif kind=="crowbar":
			draw_line(c+Vector2(-20,20),c+Vector2(16,-16),Color("b86f54"),8,true);draw_arc(c+Vector2(17,-16),12,-1.6,0.6,10,Color("b86f54"),7,true)
		elif kind=="lumber":
			draw_style_box(_rounded(Color("101b24")),Rect2(Vector2.ZERO,size))
			for i in range(3):
				var y=c.y-14+i*13
				draw_rect(Rect2(c.x-27,y,44,11),Color("9b764e"));draw_circle(Vector2(c.x+19,y+5.5),5.5,Color("d0a56f"))
			draw_colored_polygon(PackedVector2Array([c+Vector2(-28,-10),c+Vector2(0,-29),c+Vector2(28,-10)]),Color("6b5944"))
		elif kind=="repair":
			draw_style_box(_rounded(Color("3f5354")),Rect2(c-Vector2(28,20),Vector2(56,40)))
			draw_line(c+Vector2(-18,12),c+Vector2(12,-16),Color("d9c27d"),7,true);draw_circle(c+Vector2(15,-19),8,Color("d9c27d"));draw_circle(c+Vector2(15,-19),3,Color("3f5354"))
		elif kind=="camp":
			draw_style_box(_rounded(Color("101b24")),Rect2(Vector2.ZERO,size))
			draw_rect(Rect2(c-Vector2(27,21),Vector2(54,42)),Color("5ec7b7"),false,3)
			draw_rect(Rect2(c-Vector2(8,8),Vector2(16,16)),Color("edb46e"))
		else:
			draw_rect(Rect2(c-Vector2(25,7),Vector2(50,33)),Color("849c92"));draw_colored_polygon(PackedVector2Array([c+Vector2(-32,-7),c+Vector2(0,-30),c+Vector2(32,-7)]),Color("c7a773"));draw_rect(Rect2(c+Vector2(-5,7),Vector2(10,19)),Color("1b2b35"))
	func _rounded(color: Color) -> StyleBoxFlat:
		var b=StyleBoxFlat.new();b.bg_color=color;b.set_corner_radius_all(8);return b
	func draw_ellipse(at: Vector2, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([at+Vector2(-13,0),at+Vector2(0,-8),at+Vector2(13,0),at+Vector2(0,8)]),color)

func _ready() -> void:
	root=Control.new();add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var theme=Theme.new();var font=SystemFont.new();font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","sans-serif"]);theme.default_font=font;theme.default_font_size=17;root.theme=theme
	var top=_frame(root,SURFACE,14);top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE);top.offset_left=18;top.offset_right=-18;top.offset_top=16;top.offset_bottom=87
	var row=HBoxContainer.new();top.add_child(row);row.add_theme_constant_override("separation",12)
	var brand=VBoxContainer.new();row.add_child(brand);_label(brand,"余烬围城",23,INK);_label(brand,"EMBERHOLD  /  0.5.4",10,GOLD)
	var info=VBoxContainer.new();row.add_child(info);info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status=_label(info,"",18,INK);resources=_label(info,"",15,MUTED)
	for entry in [["采购  P",func():show_shop()],["建造  B",func():show_build()],["居民  Tab",show_residents],["背包  I",show_inventory],["暂停  Esc",show_pause]]:
		var top_button=_button(row,entry[0],entry[1],entry[0].begins_with("采购"))
		top_button.custom_minimum_size.x=95
	task_panel=_frame(root,Color("15232d"),14);task_panel.position=Vector2(18,103);task_panel.size=Vector2(245,125)
	var task_box=VBoxContainer.new();task_panel.add_child(task_box)
	_label(task_box,"今日安排",13,GOLD)
	task_label=_label(task_box,"",16,INK);task_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var map_panel=_frame(root,SURFACE,8);map_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);map_panel.offset_left=-199;map_panel.offset_right=-18;map_panel.offset_top=103;map_panel.offset_bottom=304
	var mapbox=VBoxContainer.new();map_panel.add_child(mapbox);_label(mapbox,"城镇 07    ·    近郊",12,MUTED)
	minimap=MiniMap.new();minimap.game=game;minimap.custom_minimum_size=Vector2(163,163);mapbox.add_child(minimap)
	var hp_frame=_frame(root,SURFACE,14);hp_frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT);hp_frame.offset_left=18;hp_frame.offset_right=322;hp_frame.offset_top=-162;hp_frame.offset_bottom=-40
	var hpbox=VBoxContainer.new();hp_frame.add_child(hpbox)
	health_label=_label(hpbox,"",15,INK);health=_bar(hpbox,TEAL,8);stamina_bar=_bar(hpbox,Color("ccb47e"),4)
	condition_label=_label(hpbox,"",13,GOLD);condition_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var gun_frame=_frame(root,SURFACE,14);gun_frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT);gun_frame.offset_left=-390;gun_frame.offset_right=-18;gun_frame.offset_top=-170;gun_frame.offset_bottom=-40
	var gunbox=VBoxContainer.new();gun_frame.add_child(gunbox)
	var gunrow=HBoxContainer.new();gunbox.add_child(gunrow);weapon_label=_label(gunrow,"",17,INK);weapon_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ammo_label=_label(gunrow,"",25,GOLD)
	equipment_label=_label(gunbox,"",14,MUTED)
	_label(gunbox,"1 手枪  2 冲锋  3 撬棍  4 霰弹  5 步枪",13,GOLD)
	footer_hint=_label(root,"WASD 移动   Shift 切换奔跑   左键攻击   R 换弹/应急加固   E 交互   P 采购   B 建造   Tab 居民   I 背包   H 操作教程",12,MUTED);footer_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);footer_hint.offset_left=22;footer_hint.offset_top=-29;footer_hint.offset_bottom=-8
	prompt_frame=_frame(root,Color("101c25"),12);prompt_frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM);prompt_frame.offset_left=-295;prompt_frame.offset_right=295;prompt_frame.offset_top=-119;prompt_frame.offset_bottom=-53
	var promptbox=VBoxContainer.new();prompt_frame.add_child(promptbox);prompt=_label(promptbox,"",18,INK);prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;search_bar=_bar(promptbox,GOLD,4)
	toast_frame=_frame(root,Color("20392f"),10);toast_frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP);toast_frame.offset_left=-350;toast_frame.offset_right=350;toast_frame.offset_top=100;toast_frame.offset_bottom=148
	toast_label=_label(toast_frame,"",16,INK);toast_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;toast_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;toast_frame.hide()
	var aim_overlay=AimOverlay.new();aim_overlay.game=game;root.add_child(aim_overlay);aim_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);aim_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_make_modal()

func _process(delta: float) -> void:
	if game==null or game.state==null:return
	var s=game.state
	status.text="第 %d 天    %s    %s     核心 %d%%" % [s.day,"白昼 · 搜索整备" if s.phase=="day" else "入夜 · 尸潮防御",("%02d:%02d" % [int(s.day_time)/60,int(s.day_time)%60]) if s.phase=="day" else "剩余 %d" % [game.enemies.size()+game.spawn_left],int(s.core_hp/10)]
	resources.text="金币 %d     食物 %d   淡水 %d     木材 %d   金属 %d     居民 %d/%d   营地 %d×%d%s" % [s.gold,s.stock.food,s.stock.water,s.stock.wood,s.stock.metal,s.residents.size(),s.beds,int(s.safe_half()*2),int(s.safe_half()*2),"   维修 "+("开" if s.auto_repair_enabled else "关") if game._has_repair_station() else ""]
	health.value=s.hp;stamina_bar.value=game.stamina;health_label.text="生命 %d / 100       体力 %d" % [int(s.hp),int(game.stamina)]
	condition_label.text=("蹲行 · " if game.crouching else ("奔跑 · " if game.sprint_toggled else ""))+"M 医疗 · "+game.survival.symptoms()
	if not game.survival.treatment.is_empty():
		condition_label.text="处理中 %.1f秒 · 移动可中断" % game.survival.treatment.left
	var bag=s.bag_slots()
	if s.phase=="day":
		if s.day==1:
			if s.weapons.is_empty():task_label.text="先按 P 购买手枪与弹药\n北侧民居：补给 / 两名幸存者\nH 查看操作与换枪"
			elif not game.followers.is_empty() or bag>0:task_label.text="回核心门口按 E\n存放物资并接收幸存者\n随后按 B → 城防 修北门"
			else:task_label.text="北侧民居：搜索并救人\nB → 城防：修建北门\n首夜12只 / 3批，Enter 入夜"
		else:task_label.text=game.stage_objective()+"\n"+game.survival.supply_note+"\n"+game.survival.rescue_note
	else:
		task_label.text=game.night_forecast()+"\nR 换弹 · 3 撬棍 · G 投雷\n下一只约 %.0fs · E 修墙" % maxf(0,game.spawn_timer)
	if s.phase=="day":
		task_label.text+="\n今晚："+game.night_forecast()
	elif not game.robots.is_empty():
		var active_robot=game.robots[0]
		task_label.text+="\n巡逻机器人：%s  %d/50" % [["北侧","东侧","南侧","西侧"][clampi(int(active_robot.get("side",0)),0,3)],int(active_robot.get("hp",0.0))]
	if not game.survival.craft.is_empty():
		task_label.text+="\n制作中 %.0f秒" % game.survival.craft.left
	if s.current_weapon=="melee":weapon_label.text="应急撬棍";ammo_label.text="近战"
	else:
		var w=Catalog.WEAPONS[s.current_weapon];weapon_label.text=w.name+"  ·  "+str(s.levels[s.current_weapon])+"级";ammo_label.text="%d / %d" % [s.clips[s.current_weapon],s.ammo[w.ammo]]
	if game.reload_left>0:ammo_label.text="装填 %.1fs" % game.reload_left
	equipment_label.text="手雷 %d   陷阱 %d   机器人 %d   医疗 %d    背包 %d/8" % [s.items.grenade,s.items.trap,int(s.items.get("robot",0)),s.items.medkit,bag]
	prompt.text=game.interaction_hint
	prompt_frame.visible=not is_open and not game.interaction_hint.is_empty()
	search_bar.visible=game.search_active and not is_open
	search_bar.value=clampf(game.search_progress/game.search_duration*100,0,100)
	toast_time-=delta;toast_frame.visible=toast_time>0
	modal_notice.text=toast_label.text if toast_time>0 else ""
	minimap.queue_redraw()
	_update_location_labels()

func _update_location_labels() -> void:
	for key in location_labels:location_labels[key].hide()
	for site in game.small_sites:
		site.signal_ring.visible=not is_open and game.state.phase=="day" and not site.loot.is_empty() and site.pos.distance_squared_to(game.player.position)<81.0
	if is_open:return
	var candidates=[]
	for p in game.pois:
		var distance=p.pos.distance_to(game.player.position)
		if distance<27 and not game.camera.is_position_behind(p.pos):candidates.append({"poi":p,"distance":distance})
	candidates.sort_custom(func(a,b):return a.distance<b.distance)
	var viewport=root.size
	for i in range(mini(2,candidates.size())):
		var p=candidates[i].poi
		if not location_labels.has(p.id):
			var panel=_frame(root,Color("14232e"),8);panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
			var l=_label(panel,"",14,INK);location_labels[p.id]=panel
		var panel=location_labels[p.id]
		var state_hint=" · 有幸存者" if p.people>0 else " · 已搜空" if p.loot.is_empty() else ""
		(panel.get_child(0) as Label).text="%s  ·  %dm%s" % [p.label,int(candidates[i].distance),state_hint]
		panel.reset_size();var screen=game.camera.unproject_position(p.pos+Vector3(0,1.8,0))
		panel.position=Vector2(clampf(screen.x-panel.size.x/2,275,viewport.x-205-panel.size.x),clampf(screen.y-34,94,viewport.y-175));panel.show()

func toast(message: String) -> void:
	toast_label.text=message;toast_time=3.0
	if modal_notice!=null:modal_notice.add_theme_color_override("font_color",Color("e99a86") if "不足" in message or "需要" in message or "没有" in message or "无法" in message else TEAL)

func pointer_over_interface() -> bool:
	if is_open:return true
	var p=game.pointer_position;var s=root.size
	return p.y<90 or p.y>s.y-38 or (p.x<325 and p.y>s.y-165) or (p.x>s.x-395 and p.y>s.y-175) or (p.x>s.x-205 and p.y<310) or (p.x<265 and p.y<task_panel.get_global_rect().end.y)

func _make_modal() -> void:
	modal=Control.new();root.add_child(modal);modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade=ColorRect.new();modal.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.color=Color(0.025,0.045,0.065,0.68)
	var panel=_frame(modal,Color("111e28"),24);panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);panel.offset_left=94;panel.offset_right=-94;panel.offset_top=103;panel.offset_bottom=-58
	var col=VBoxContainer.new();panel.add_child(col);col.add_theme_constant_override("separation",12)
	var head=HBoxContainer.new();col.add_child(head);var text=VBoxContainer.new();head.add_child(text);text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	modal_title=_label(text,"",27,INK);modal_subtitle=_label(text,"",14,MUTED)
	close_button=_button(head,"返回  Esc",close)
	var line=HSeparator.new();col.add_child(line)
	modal_notice=_label(col,"",16,TEAL);modal_notice.custom_minimum_size.y=24
	modal_body=VBoxContainer.new();col.add_child(modal_body);modal_body.size_flags_vertical=Control.SIZE_EXPAND_FILL;modal_body.add_theme_constant_override("separation",12)
	modal.hide()

func clear_body(title: String, subtitle: String) -> void:
	for child in modal_body.get_children():modal_body.remove_child(child);child.queue_free()
	modal_title.text=title;modal_subtitle.text=subtitle;close_button.visible=not game.ended;modal.show();is_open=true

func close() -> void:
	if game.ended:return
	is_open=false;modal.hide();mode=""

func show_intro() -> void:
	mode="intro";clear_body("余烬围城","白天搜城 · 入夜守城    /    资源刷新 0.5.4")
	var title=_label(modal_body,"让余烬成为新的家园。",36,GOLD);title.custom_minimum_size.y=95
	var row=HBoxContainer.new();modal_body.add_child(row);row.add_theme_constant_override("separation",16)
	for text in [["01  搜索城镇","找到食物、淡水与幸存者。\n制作台可做手雷、爆破陷阱与弹药。"],["02  建起防线","修墙、训练步枪手、架设自动机枪。\n每笔金币都会改变下一晚的防守。"],["03  守到黎明","亲自瞄准射击，支援薄弱防线。\n清完尸潮，迎来新的白天。"]]:
		var card=_frame(row,Color("20303c"),20);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;var v=VBoxContainer.new();card.add_child(v);_label(v,text[0],21,INK);var l=_label(v,text[1],16,MUTED);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var spacer=Control.new();modal_body.add_child(spacer);spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_label(modal_body,"WASD 移动 · 左键攻击 · R 换弹 · 3 撬棍 · E 搜索 · P 采购 · B 建造 · Tab 居民 · I 背包",16,MUTED)
	var actions=HBoxContainer.new();modal_body.add_child(actions);_button(actions,"开始生存  →",close,true);_button(actions,"操作与首日指引  H",show_help);_button(actions,"继续上次存档",func():if game.load_game():close())

func show_shop(tab: String="weapons") -> void:
	if tab=="build":show_build();return
	if tab=="units":tab="units"
	if tab=="supply":tab="ammo"
	mode="shop";shop_tab=tab;clear_body("采购中心","当前金币 %d    ·    采购时暂停    ·    手雷与爆破陷阱可在制作台制作" % game.state.gold)
	var tabs=HBoxContainer.new();modal_body.add_child(tabs)
	for entry in [["weapons","个人枪械"],["ammo","弹药补给"],["medical","医疗与后勤"],["units","协防训练"],["defense","城防改装"],["recycle","资源回收"]]:
		_button(tabs,entry[1],show_shop.bind(entry[0]),entry[0]==tab)
	_button(tabs,"住房 / 农田 / 净水 →",func():show_build("living"))
	if tab=="ammo":
		var receiver=HBoxContainer.new();modal_body.add_child(receiver);_label(receiver,"投送至",16,MUTED)
		var option=OptionButton.new();receiver.add_child(option);option.add_item("主角战斗栏");option.add_item("公共弹药仓库");option.selected=1 if warehouse_delivery else 0;option.custom_minimum_size=Vector2(240,42);option.item_selected.connect(func(index):warehouse_delivery=index==1)
		_label(receiver,"  余量  主角9mm %d / 步枪 %d     仓库9mm %d / 步枪 %d" % [game.state.ammo["9mm"],game.state.ammo.rifle,game.state.warehouse_ammo["9mm"],game.state.warehouse_ammo.rifle],15,MUTED)
		var transfer_row=HBoxContainer.new();modal_body.add_child(transfer_row);transfer_row.add_theme_constant_override("separation",10)
		_label(transfer_row,"主角备用 → 公共仓库",15,MUTED)
		for entry in [["9mm","9mm"],["rifle","步枪弹"],["shell","霰弹"]]:
			var transfer_type: String=entry[0]
			var transfer_label: String=entry[1]
			var transfer_button=_button(transfer_row,"%s 全部转入" % transfer_label,func():game.transfer_ammo_to_warehouse(transfer_type);show_shop("ammo"))
			transfer_button.disabled=int(game.state.ammo.get(transfer_type,0))<=0
	if tab=="recycle":
		var s=game.state
		_label(modal_body,"废金属 %d  ·  回收价 %d 金币/个  ·  只收废金属，不出售金属" % [int(s.stock.get("metal",0)),Catalog.METAL_SELL_PRICE],18,INK)
		_label(modal_body,"金属仍用于净水站、机枪、强化墙、护板和医疗站；卖出前请留下防线所需。",15,MUTED)
		var sell_row=HBoxContainer.new();modal_body.add_child(sell_row);sell_row.add_theme_constant_override("separation",12)
		for amount in [1,5]:
			var sell_button=_button(sell_row,"卖出 %d 金属  +%d金币" % [amount,amount*Catalog.METAL_SELL_PRICE],func():game.sell_metal(amount);show_shop("recycle"))
			sell_button.disabled=int(s.stock.get("metal",0))<amount
		var all_button=_button(sell_row,"卖出全部",show_metal_confirm)
		all_button.disabled=int(s.stock.get("metal",0))<=0
		_label(modal_body,"应急木材包  ·  10 木材 / 80 金币  ·  今日剩余 %d/%d 包（黎明重置）" % [maxi(0,int(Catalog.WOOD_PACK.daily)-s.wood_packs_today),int(Catalog.WOOD_PACK.daily)],18,INK)
		var buy_button=_button(modal_body,"购买应急木材包  -80金币 / +10木材",func():game.buy_wood_pack();show_shop("recycle"),true)
		buy_button.disabled=s.gold<int(Catalog.WOOD_PACK.price) or s.wood_packs_today>=int(Catalog.WOOD_PACK.daily)
		_label(modal_body,"当前金币 %d  ·  当前木材 %d" % [s.gold,int(s.stock.get("wood",0))],15,MUTED)
		_label(modal_body,"食水回收：食物 2 份→1 金币，淡水 4 份→1 金币；每日各最多回收 20 份，只在有多余库存时使用。" ,15,MUTED)
		var recycle_row=HBoxContainer.new();modal_body.add_child(recycle_row);recycle_row.add_theme_constant_override("separation",10)
		var food_button=_button(recycle_row,"回收食物（今日 %d/20）" % int(s.food_recycled_today),func():game.recycle_food();show_shop("recycle"))
		food_button.disabled=int(s.stock.food)<2 or int(s.food_recycled_today)>=20
		var water_button=_button(recycle_row,"回收淡水（今日 %d/20）" % int(s.water_recycled_today),func():game.recycle_water();show_shop("recycle"))
		water_button.disabled=int(s.stock.water)<4 or int(s.water_recycled_today)>=20
		return
	var grid=_grid(modal_body,3)
	var s=game.state
	if tab=="weapons":
		for id in Catalog.WEAPONS:
			var w=Catalog.WEAPONS[id];var owned=id in s.weapons
			var damage_text="8 × 10" if id=="shotgun" else str(int(w.damage))
			_product(grid,id,w.name,"伤害 %s   弹匣 %d\n%s · 不附赠弹药" % [damage_text,w.mag,"9mm" if w.ammo=="9mm" else "步枪弹" if w.ammo=="rifle" else "霰弹"],"装备 · 已拥有" if owned else "%d 金币" % w.price,func():game.buy(id);show_shop(tab))
		_product(grid,"upgrade","强化当前枪械","II级伤害 +25%\nIII级伤害 +50% · 扩容弹匣","200 / 450 金币",func():game.report(s.upgrade_weapon(),"武器升级完成");show_shop(tab))
	elif tab=="ammo":
		for id in Catalog.SUPPLIES:
			if id=="medkit":continue
			var d=Catalog.SUPPLIES[id]
			_product(grid,id,d.name,"%s\n采购即达，装填仍需正常换弹。" % ("恢复50生命" if id=="medkit" else "按顶部选项送达主角或公共仓库"),"%d 金币" % d.price,func():game.buy(id,warehouse_delivery and id!="medkit");show_shop(tab))
	elif tab=="medical":
		for id in Catalog.LOGISTICS:
			var offer=Catalog.LOGISTICS[id]
			_product(grid,id,Catalog.RES_NAMES[id],offer.detail,"%d 金币" % offer.price,func():game.survival.buy_supply(id);show_shop(tab))
	elif tab=="units":
		_product(grid,"rifleman","守城步枪手","消耗1名普通幸存者 · 训练10秒\n自带专属步枪，沿墙巡逻并自动索敌，使用仓库步枪弹","300 金币 + 1人",func():game.report(s.train("rifleman"),"训练开始，完成后沿墙巡逻");show_shop(tab))
		_product(grid,"gunner","驻防机枪手","消耗1名普通幸存者 · 训练10秒\n持续压制，使用仓库9mm弹药","550 金币 + 1人",func():game.report(s.train("gunner"),"机枪手训练开始");show_shop(tab))
		_label(modal_body,"可训练普通幸存者 %d 人。生产岗位与驻防分配请打开居民面板 [Tab]。" % s.count_role("civilian"),16,MUTED)
	else:
		_product(grid,"turret","墙载自动机枪","无需人员 · 18米射程\n靠近目标墙段安装，使用仓库9mm","650 金币 + 10金属",func():game.install_turret();show_shop(tab))
		_product(grid,"upgrade","强化围墙","耐久上限 300 → 700\n靠近目标墙段改装，保留耐久比例","120 金币 + 5金属",func():game.upgrade_wall();show_shop(tab))
		if int(s.items.get("plate",0))>0:
			_product(grid,"plate","复合护板","破墙者伤害降低25%\n旧版库存仍可安装","库存 %d" % int(s.items.get("plate",0)),func():game.survival.install_plate();show_shop(tab))
		_product(grid,"repairkit","应急加固包","靠近受损围墙/城门按 R 立即修复 150 耐久\n每日最多 2 个 · 库存 %d" % int(s.items.get("repairkit",0)),"%d 金币" % int(Catalog.REPAIRKIT.price),func():game.buy_repairkit();show_shop(tab))
		_label(modal_body,"需要新建墙体、住房或部署陷阱？按 B 打开独立建造面板。",16,MUTED)

func show_build(tab: String="living") -> void:
	build_tab=tab
	mode="build";clear_body("建造与布防","金币 %d   木材 %d   金属 %d    ·    安全区 %d×%d    ·    白天放置，左键确认，右键取消" % [game.state.gold,game.state.stock.wood,game.state.stock.metal,int(game.state.safe_half()*2),int(game.state.safe_half()*2)])
	var tabs=HBoxContainer.new();modal_body.add_child(tabs)
	_button(tabs,"居住与生产 · 床位 / 食物 / 淡水",show_build.bind("living"),tab=="living")
	_button(tabs,"城防 · 北门 / 围墙 / 陷阱",show_build.bind("defense"),tab=="defense")
	_button(tabs,"制作与医疗",show_build.bind("facilities"),tab=="facilities")
	var note="回核心按 E 入库，设施放好后靠近按 E 使用。急救台可升级为医疗站。" if tab=="facilities" else "接回居民后，按 Tab 分配工作；农田 / 净水站 / 伐木棚各有2个岗位。木材和金属需要先回核心按 E 入库；伐木棚需先扩建到一级营地。"
	note+=" 木材不足可在 P → 资源回收购买应急木材包（10木材/80金币，每日2包）。"
	var note_label=_label(modal_body,note,15,MUTED)
	note_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var grid=_grid(modal_body,2 if tab=="living" else 3)
	if tab=="defense":_product(grid,"gate","修建北门 · 原缺口","固定修在北侧缺口 · 无需瞄准\n已有两段普通木墙可折抵全部造价","至多80金币 · 10木材",func():game.build_north_gate();show_build("defense"))
	var ids=["tent","house","farm","water","lumber"] if tab=="living" else ["wall","gate"] if tab=="defense" else ["bench","aid","cook","repair"]
	for id in ids:
		var b=Catalog.BUILDINGS[id]
		var extra=" · %d布料" % b.cloth if b.has("cloth") else ""
		_product(grid,id,b.name,b.desc,"%d金币 · %d木材 · %d金属%s" % [b.price,b.wood,b.metal,extra],func():close();game.start_build(id))
	if tab=="living":
		var s=game.state
		if s.safe_level<Catalog.CAMP_LEVELS.size()-1:
			var next=Catalog.CAMP_LEVELS[s.safe_level+1]
			_product(grid,"camp","营地扩建 · "+next.name,"安全区扩大到 %d×%d 米；不增加床位或资源，只扩大可建造范围。" % [int(next.half*2),int(next.half*2)],"%d金币 · %d木材 · %d金属" % [int(next.price),int(next.wood),int(next.metal)],func():game.expand_camp();show_build("living"))
		else:
			_label(grid,"营地已达到本版上限：%d×%d 米" % [int(s.safe_half()*2),int(s.safe_half()*2)],15,MUTED)
	if tab=="facilities":
		_label(modal_body,"自动维修："+game.auto_repair_status_text()+"（每4秒最多75点，10金币+1木材）",15,MUTED)
		if game._has_repair_station():
			_button(modal_body,"关闭自动维修" if game.state.auto_repair_enabled else "开启自动维修",func():game.toggle_auto_repair();show_build("facilities"))
		else:
			var repair_note=_button(modal_body,"自动维修站建造后自动启用",func():pass)
			repair_note.disabled=true
	if tab=="defense":_product(grid,"trap","爆破陷阱","一级制作台制作 · 触发后消耗\n白天预埋，未触发可按 E 回收","部署 · 库存 %d" % game.state.items.trap,func():close();game.start_build("trap"))
	if tab=="defense" and int(game.state.items.get("foam",0))>0:_product(grid,"foam","缠绕陷阱","旧版库存 · 区域减速持续8秒","部署 · 库存 %d" % int(game.state.items.get("foam",0)),func():close();game.start_build("foam"))

func show_medical() -> void:
	mode="medical"
	clear_body("随身医疗与补给",game.survival.symptoms()+"    ·    处理期间请停步，移动或遇袭会中断")
	var links=HBoxContainer.new();modal_body.add_child(links)
	_button(links,"采购医疗与后勤",func():show_shop("medical"))
	var grid=_grid(modal_body,4)
	for id in ["bandage","hemostat","cleanser","medkit","painkiller","antibiotic","antidote","meal"]:
		var detail="恢复35体力，计入今日口粮" if id=="meal" else str(Catalog.LOGISTICS[id].detail)
		_product(grid,id,Catalog.RES_NAMES[id],detail,"使用 · 库存 %d" % int(game.state.items.get(id,0)),func():if game.survival.start_treatment(id):close(),Vector2(240,185))

func show_facility(building: Dictionary) -> void:
	mode="facility"
	var bench_level=int(building.get("level",1))
	var heading=Catalog.BUILDINGS[building.id].name
	if building.id=="bench":heading+="  Lv.%d" % bench_level
	clear_body(heading,"仓库材料按用途预留    ·    关闭面板继续游戏时间")
	if building.id in ["aid","clinic"]:
		_label(modal_body,game.survival.symptoms(),19,INK)
		_label(modal_body,"护理消耗1医疗辅料。医疗站还可以处理中毒和感染。",16,MUTED)
		_button(modal_body,"开始护理 · 医疗辅料 %d" % int(game.state.stock.get("medical",0)),func():if game.survival.start_treatment("care",building):close(),true)
		if building.id=="aid":
			_button(modal_body,"升级医疗站 · 200金币 / 8金属 / 4医疗辅料",func():if game.survival.upgrade_aid(building):show_facility(building))
		_button(modal_body,"随身用品",show_medical)
		var patients=_grid(modal_body,3)
		for person in game.state.residents:
			if person.hp>=game.survival.resident_capacity(person) and not person.has("care"):continue
			var care=person.get("care",{})
			var detail="生命 %d / %d · 护理时暂停原岗位" % [int(person.hp),int(game.survival.resident_capacity(person))]
			_product(patients,"medkit",str(person.name),detail,"安排护理" if care.is_empty() else "护理剩余 %.0f秒" % care.left,func():game.survival.admit_patient(person,building);show_facility(building))
		return
	if not game.survival.craft.is_empty():
		_label(modal_body,"正在制作 %s，剩余 %.1f秒" % [Catalog.RES_NAMES[game.survival.craft.id],game.survival.craft.left],16,GOLD)
		if int(game.survival.craft.uid)==int(building.uid):
			_button(modal_body,"取消制作并退回材料",func():game.survival.cancel_craft();show_facility(building))
	if building.id=="cook":
		var cook_grid=_grid(modal_body,3)
		var meal_recipe=Catalog.RECIPES["meal"]
		var meal_costs:Array[String]=[]
		for key in meal_recipe.cost:meal_costs.append("%s %d/%d" % [Catalog.RES_NAMES[key],int(game.state.stock.get(key,0)),meal_recipe.cost[key]])
		_product(cook_grid,"meal","%s ×%d" % [Catalog.RES_NAMES.meal,meal_recipe.amount],"  ".join(meal_costs)+"\n"+meal_recipe.detail,"制作 · %d秒" % meal_recipe.seconds,func():if game.survival.begin_craft("meal",building):close())
		return
	if building.id!="bench":return
	if bench_level>=3:
		_label(modal_body,"制作台已满级：一级投掷物与陷阱，二级弹药，三级巡逻机器人。",15,MUTED)
	else:
		var next_level=bench_level+1
		var upgrade_cost:Dictionary=Catalog.BENCH_UPGRADES[next_level]
		var upgrade_parts:Array[String]=[]
		for key in upgrade_cost:upgrade_parts.append("%s %d" % [("金币" if key=="gold" else Catalog.RES_NAMES.get(key,key)),int(upgrade_cost[key])])
		var upgrade_button=_button(modal_body,"升级制作台至 Lv.%d · %s" % [next_level," / ".join(upgrade_parts)],func():if game.upgrade_workbench(building):show_facility(building))
		upgrade_button.disabled=not game.can_afford(upgrade_cost)
	if bench_level>=2:
		var receiver=HBoxContainer.new();modal_body.add_child(receiver);_label(receiver,"弹药成品去向",16,MUTED)
		var dest=OptionButton.new();receiver.add_child(dest);dest.custom_minimum_size=Vector2(210,42)
		dest.add_item("公共仓库");dest.add_item("随身")
		dest.selected=0 if workbench_ammo_destination=="warehouse" else 1
		dest.item_selected.connect(func(index):workbench_ammo_destination="warehouse" if index==0 else "personal")
		_label(receiver,"  仓库 9mm %d / 步枪 %d / 霰弹 %d" % [int(game.state.warehouse_ammo.get("9mm",0)),int(game.state.warehouse_ammo.get("rifle",0)),int(game.state.warehouse_ammo.get("shell",0))],15,MUTED)
	var grid=_grid(modal_body,3)
	for id in Catalog.BENCH_RECIPES:
		var recipe:Dictionary=Catalog.RECIPES[id]
		if int(recipe.get("bench_level",1))>bench_level:continue
		var costs:Array[String]=[]
		for key in recipe.cost:costs.append("%s %d/%d" % [Catalog.RES_NAMES[key],int(game.state.stock.get(key,0)),recipe.cost[key]])
		var title="%s ×%d" % [Catalog.RES_NAMES[id],int(recipe.amount)]
		if id=="robot":title+="  ·  库存 %d" % int(game.state.items.get("robot",0))
		_product(grid,id,title,"  ".join(costs)+"\n"+recipe.detail,"制作 · %d秒" % recipe.seconds,func():if game.survival.begin_craft(id,building,workbench_ammo_destination):close())
	if bench_level<2:
		_label(modal_body,"升级二级解锁：9mm、步枪弹、霰弹制作。",15,MUTED)
	if bench_level<3:
		_label(modal_body,"升级三级解锁：防守巡逻机器人。",15,MUTED)

func show_repair_station(building: Dictionary) -> void:
	mode="facility"
	clear_body("自动维修站","每4秒优先修补受击或低耐久围墙/城门 · 10金币 + 1木材 / 最多75点")
	_label(modal_body,"当前状态："+game.auto_repair_status_text(),20,INK)
	_label(modal_body,"维修站耐久 %d / %d" % [int(building.hp),int(building.max_hp)],16,MUTED)
	_label(modal_body,"自动维修不会重建已摧毁的墙段，也不修复核心或营地建筑。",15,MUTED)
	_button(modal_body,"关闭自动维修" if game.state.auto_repair_enabled else "开启自动维修",func():game.toggle_auto_repair();show_repair_station(building),true)
	_button(modal_body,"进入背包查看物资  I",show_inventory)
	_button(modal_body,"返回游戏  Esc",close)

func show_metal_confirm() -> void:
	mode="shop"
	var s=game.state
	var amount=int(s.stock.get("metal",0))
	clear_body("卖出全部废金属？","将卖出 %d 废金属，获得 %d 金币。" % [amount,amount*Catalog.METAL_SELL_PRICE])
	_label(modal_body,"金属仍用于净水站、自动机枪、强化墙、护板和医疗站。如果还要建设城防，建议只卖出多余部分。",16,INK)
	_button(modal_body,"确认卖出全部",func():game.sell_metal(amount);show_shop("recycle"),true)
	_button(modal_body,"取消，返回资源回收",func():show_shop("recycle"))

func show_inventory(tab: String = "") -> void:
	if not tab.is_empty(): inventory_tab=tab
	mode="inventory"
	var s=game.state
	clear_body("背包与物资","第 %d 天 · %s · 生命 %d/100 · 体力 %d · 背包 %d/8 格 · 金币 %d · %s" % [s.day,"白昼" if s.phase=="day" else "夜间",int(s.hp),int(game.stamina),s.bag_slots(),int(s.gold),game.survival.symptoms()])
	var tabs=HBoxContainer.new();modal_body.add_child(tabs);tabs.add_theme_constant_override("separation",10)
	for entry in [["gear","随身装备"],["items","药品与道具"],["bag","背包材料"],["stock","营地材料"],["ammo","公共弹药"]]:
		_button(tabs,entry[1],show_inventory.bind(entry[0]),entry[0]==inventory_tab)
	var grid=_grid(modal_body,3)
	match inventory_tab:
		"gear":
			var current_weapon="应急撬棍"
			if s.current_weapon!="melee":
				var cw=Catalog.WEAPONS[s.current_weapon]
				current_weapon="%s · %d级 · 弹匣 %d / 备用 %d" % [cw.name,int(s.levels.get(s.current_weapon,1)),int(s.clips.get(s.current_weapon,0)),int(s.ammo.get(cw.ammo,0))]
			_inventory_card(grid,"crowbar","应急撬棍","始终可用","近战 · 消耗体力 · 按 3 切换","装备" if s.current_weapon!="melee" else "",func():game.switch_weapon("melee");show_inventory("gear"),false)
			for id in s.weapons:
				var gun_id:String=id
				var w=Catalog.WEAPONS[gun_id]
				var is_current=gun_id==s.current_weapon
				var ammo_name={"9mm":"9mm","rifle":"步枪弹","shell":"霰弹"}.get(w.ammo,w.ammo)
				_inventory_card(grid,gun_id,w.name,"%d级%s" % [int(s.levels.get(gun_id,1))," · 当前" if is_current else ""],"弹匣 %d / 备用 %d · 使用%s" % [int(s.clips.get(gun_id,0)),int(s.ammo.get(w.ammo,0)),ammo_name],"已装备" if is_current else "装备",Callable() if is_current else func():game.switch_weapon(gun_id);show_inventory("gear"),false)
			if s.weapons.is_empty():
				_label(grid,"尚未购买枪械，可在 P → 个人枪械购买。",15,MUTED)
			for entry in [["9mm","ammo9","9mm 子弹"],["rifle","ammo_rifle","步枪弹"],["shell","ammo_shell","霰弹"]]:
				var ammo_type:String=entry[0]
				var personal=int(s.ammo.get(ammo_type,0))
				var stored=int(s.warehouse_ammo.get(ammo_type,0))
				var action_text="全部转入仓库" if personal>0 else ""
				var transfer_action=Callable()
				if personal>0:
					transfer_action=func():game.transfer_ammo_to_warehouse(ammo_type);show_inventory("gear")
				_inventory_card(grid,entry[1],entry[2],"%d / 600" % personal,"仓库 %d · 个人备用可转入公共仓库" % stored,action_text,transfer_action,personal<=0)
		"items":
			for id in ["bandage","hemostat","cleanser","medkit","painkiller","antibiotic","antidote","meal","flare","grenade","trap","foam","repairkit","plate","robot"]:
				var count=int(s.items.get(id,0))
				if id in ["foam","plate"] and count<=0:continue
				_inventory_card(grid,id,Catalog.RES_NAMES.get(id,id),"×%d" % count,_inventory_detail(id),"",Callable(),count<=0)
		"bag":
			if s.bag.is_empty():
				_label(grid,"背包当前为空。回核心按 E 可将材料存入营地仓库；背包最多 8 格。",16,MUTED)
			else:
				for id in s.bag:
					var bag_count=int(s.bag[id])
					_inventory_card(grid,id,Catalog.RES_NAMES.get(id,id),"×%d" % bag_count,_material_hint(id)+"\n尚未入库 · 回核心按 E 存入","",Callable(),false)
			_label(grid,"上限：背包 8 格 · 手雷 6 枚 · 个人每类弹药 600 发；超限时搜刮物会留在原处。",15,MUTED)
		"stock":
			for id in ["food","water","wood","metal","cloth","rubber","tendon","bone","medical"]:
				var stock_count=int(s.stock.get(id,0))
				_inventory_card(grid,id,Catalog.RES_NAMES.get(id,id),"×%d" % stock_count,_material_hint(id),"",Callable(),stock_count<=0)
		"ammo":
			for entry in [["9mm","ammo9","9mm 子弹"],["rifle","ammo_rifle","步枪弹"],["shell","ammo_shell","霰弹"]]:
				var ammo_type:String=entry[0]
				var stored=int(s.warehouse_ammo.get(ammo_type,0))
				_inventory_card(grid,entry[1],entry[2],"×%d" % stored,"公共弹药仓库 · 步枪手、机枪手、巡逻机器人和墙载自动机枪使用","",Callable(),stored<=0)
			_label(grid,"个人备用弹药请在“随身装备”页选择“全部转入仓库”。",15,MUTED)
	_button(modal_body,"关闭  I",close,true)

func _inventory_card(parent: Node, icon_id: String, title: String, count_text: String, detail: String, action_text: String="", action: Callable=Callable(), dim: bool=false) -> void:
	var panel=_frame(parent,Color("20303d"),15);panel.custom_minimum_size=Vector2(300,185);panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.set_meta("inventory_id",icon_id)
	var box=VBoxContainer.new();panel.add_child(box);box.add_theme_constant_override("separation",8)
	var row=HBoxContainer.new();box.add_child(row)
	var picture=ItemIcon.new();picture.kind=icon_id;picture.custom_minimum_size=Vector2(80,52);row.add_child(picture)
	var name_label=_label(row,title,18,INK if not dim else MUTED);name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_label(row,count_text,18,GOLD if not dim else MUTED)
	var description=_label(box,detail,14,MUTED);description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;description.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if not action_text.is_empty() and action.is_valid():
		_button(box,action_text,action,not dim)

func _inventory_detail(id: String) -> String:
	if Catalog.LOGISTICS.has(id):
		return str(Catalog.LOGISTICS[id].detail)
	match id:
		"grenade": return "一级制作台制作；原有探索奖励保留"
		"trap": return "爆破陷阱：一级制作台制作；白天预埋，触发爆炸；未触发可按 E 回收"
		"foam": return "旧版缠绕陷阱，仅供旧存档已有库存使用"
		"meal": return "恢复35体力，抵扣今日一份口粮；炊事台制作"
		"repairkit": return "靠近受损围墙或城门按 R：立即修复150耐久；每日可买2个"
		"plate": return "旧版复合护板，仅供旧存档已有库存安装"
		"robot": return "三级制作台制作；一次性，当晚巡逻；50生命，被僵尸咬到0血原地爆炸；按机枪手方式用公共仓库9mm"
	return "物品"

func _material_hint(id: String) -> String:
	match id:
		"food": return "营地口粮，黎明消耗；超市/民居/日常补给"
		"water": return "营地饮水，黎明消耗；水塔/民居/日常补给"
		"wood": return "建筑与修复主材；民居/五金厂/水塔/仓库/日常补给"
		"metal": return "城防与设施；可在 P 资源回收卖 4 金币"
		"cloth": return "手雷/爆破陷阱/弹药/巡逻机器人；民居/医疗补给"
		"rubber": return "手雷/爆破陷阱/弹药/巡逻机器人；五金厂/仓库/每日补给"
		"tendon": return "跑者掉落；制作巡逻机器人"
		"bone": return "破墙者/护甲感染者掉落；制作巡逻机器人"
		"medical": return "急救台护理/绷带；警务点/医疗补给"
	return "物资"

func show_residents() -> void:
	mode="residents";var s=game.state
	clear_body("居民与岗位","居民 %d / %d 床位   ·   普通幸存者 %d   ·   协防 %d   ·   食物 %d / 淡水 %d" % [s.residents.size(),s.beds,s.count_role("civilian"),s.count_role("rifleman")+s.count_role("gunner"),s.stock.food,s.stock.water])
	var actions=HBoxContainer.new();modal_body.add_child(actions)
	_button(actions,"扩床位 / 建农田 / 建净水站 →",func():show_build("living"),true)
	_button(actions,"自动分散巡逻",func():game.auto_assign_guard_sides();show_residents())
	_button(actions,"训练协防 →",func():show_shop("units"),true)
	var capacity={"farm":0,"water":0,"wood":0};var workers={"farm":0,"water":0,"wood":0}
	for b in s.buildings:
		if capacity.has(b.id) and b.hp>0:capacity[b.id]+=2
		if b.id=="lumber" and b.hp>0:capacity["wood"]+=2
	for person in s.residents:
		if workers.has(person.job):workers[person.job]+=1
	_label(modal_body,"农田岗位 %d/%d   净水岗位 %d/%d   伐木岗位 %d/%d   ·   普通居民不会自动战斗；先建设，再在每人右侧选择岗位。" % [workers.farm,capacity.farm,workers.water,capacity.water,workers.wood,capacity.wood],15,GOLD)
	_label(modal_body,"仓库弹药  9mm %d / 步枪 %d    ·    步枪手使用步枪弹，自动机枪使用9mm。" % [s.warehouse_ammo["9mm"],s.warehouse_ammo.rifle],15,MUTED)
	var scroll=ScrollContainer.new();modal_body.add_child(scroll);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var list=VBoxContainer.new();scroll.add_child(list);list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",10)
	if s.residents.is_empty():_label(list,"还没有正式居民。白天找到幸存者后，护送到核心按 E 接收入籍。",18,MUTED)
	for person in s.residents:
		var p=_frame(list,Color("20303c"),15);var row=HBoxContainer.new();p.add_child(row)
		var role={"civilian":"普通幸存者","rifleman":"守城步枪手","gunner":"机枪手"}.get(person.role,person.role)
		var job={"idle":"待命","farm":"农田工作","water":"取水工作","wood":"伐木工作"}.get(person.job,"驻防")
		var label=_label(row,"%s     %s" % [person.name,role],19,INK);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if person.has("care"):
			_label(row,"正在接受护理",16,TEAL)
		elif person.role=="civilian" and not person.training:
			var select=OptionButton.new();row.add_child(select);select.custom_minimum_size=Vector2(190,40)
			for text in ["待命休息","分配到农田","分配到净水站","分配到伐木棚"]:select.add_item(text)
			select.selected=["idle","farm","water","wood"].find(person.job)
			select.item_selected.connect(func(index):game.report(s.assign_person_job(int(person.id),["idle","farm","water","wood"][index]),"岗位已调整");show_residents())
		else:
			_label(row,"训练中" if person.training else "沿墙巡逻",16,TEAL)
			if not person.training and person.role in ["rifleman","gunner"]:
				var side_select=OptionButton.new();row.add_child(side_select);side_select.custom_minimum_size=Vector2(108,40)
				for side_text in ["北侧","东侧","南侧","西侧"]:side_select.add_item(side_text)
				side_select.selected=game.guard_side_for(person)
				side_select.item_selected.connect(func(index):game.set_guard_side(int(person.id),index);show_residents())
		_label(row,"生命 %d" % int(person.hp),16,MUTED)
	_label(modal_body,"所有居民都消耗食物与淡水。转职改变职业，不会增加或扣除总人口。",15,MUTED)

func show_pause() -> void:
	mode="pause";clear_body("游戏已暂停","时间已停止。可以保存进度、调整设置，或继续探索与守城。")
	var row=HBoxContainer.new();modal_body.add_child(row);row.size_flags_vertical=Control.SIZE_EXPAND_FILL;row.add_theme_constant_override("separation",30)
	var menu=VBoxContainer.new();row.add_child(menu);menu.custom_minimum_size.x=325;menu.add_theme_constant_override("separation",14)
	_button(menu,"继续游戏  Esc",close,true)
	_button(menu,"保存进度  F5",func():game.save_game())
	_button(menu,"读取存档  F9",func():if game.load_game():close())
	_button(menu,"背包与物资  I",show_inventory)
	_button(menu,"声音与镜头设置",show_settings)
	_button(menu,"操作教程 / 首日流程  H",show_help)
	var spacer=Control.new();menu.add_child(spacer);spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_button(menu,"重新开始",show_restart_confirmation);_button(menu,"退出游戏",show_exit_confirmation)
	var summary=_frame(row,Color("20303c"),26);summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var box=VBoxContainer.new();summary.add_child(box);box.add_theme_constant_override("separation",20)
	_label(box,"本次生存",23,GOLD)
	_label(box,"第 %d 天  ·  %s" % [game.state.day,"白昼探索" if game.state.phase=="day" else "夜间守城"],24,INK)
	_label(box,"居民 %d 人    击杀 %d    金币 %d" % [game.state.residents.size(),game.state.total_kills,game.state.gold],18,INK)
	var note=_label(box,"保存会保留角色位置、居民职业、物资、城墙和当前夜袭。\n\n读取后，整座聚落会回到上次保存的时刻。",17,MUTED);note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_label(box,"本机已有保存进度" if FileAccess.file_exists(game.save_path) else "本局尚未保存，建议离开前保存。",16,TEAL)

func show_settings() -> void:
	mode="settings";clear_body("声音与镜头","调整即时生效，按 Esc 返回游戏。")
	_label(modal_body,"主音量",18,INK);var volume=HSlider.new();modal_body.add_child(volume);volume.min_value=0;volume.max_value=1;volume.step=0.05;volume.value=settings_volume;volume.custom_minimum_size.y=40;volume.value_changed.connect(func(value):settings_volume=value;AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value,0.001))))
	_label(modal_body,"镜头距离 · 滚轮也可调整",18,INK);var zoom=HSlider.new();modal_body.add_child(zoom);zoom.min_value=26;zoom.max_value=52;zoom.value=game.camera_distance;zoom.custom_minimum_size.y=40;zoom.value_changed.connect(func(value):game.camera_distance=value;game.camera.size=value)
	var full=CheckButton.new();modal_body.add_child(full);full.text="全屏显示";full.button_pressed=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN;full.toggled.connect(func(on):DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	_button(modal_body,"返回暂停菜单",show_pause)

func show_restart_confirmation() -> void:
	clear_body("重新开始？","尚未保存的进度会丢失。")
	_button(modal_body,"确认重新开始",func():game.get_tree().reload_current_scene(),true);_button(modal_body,"返回",show_pause)

func show_exit_confirmation() -> void:
	clear_body("退出游戏？","可先保存，再退出到桌面。")
	_button(modal_body,"保存并退出",func():game.save_game();game.get_tree().quit(),true);_button(modal_body,"直接退出",func():game.get_tree().quit());_button(modal_body,"返回",show_pause)

func show_night_confirmation() -> void:
	mode="night";clear_body("准备提前入夜？","本夜预报："+game.night_forecast()+" · 确认后结束白天。")
	var warnings:Array[String]=[]
	if not game.state.bag.is_empty():warnings.append("背包物资尚未入库，不能用于建造与仓库补给。")
	if not game.followers.is_empty():warnings.append("还有跟随中的幸存者，尚未在核心接收入籍。")
	var ready=false
	for id in game.state.weapons:
		if int(game.state.clips.get(id,0))+int(game.state.ammo.get(Catalog.WEAPONS[id].ammo,0))>0:ready=true
	if not ready:warnings.append("尚未准备可用的个人枪弹，请先采购并装填。")
	var north=false
	for w in game.walls:
		if w.id=="gate" and w.hp>0:
			if w.pos.z<0:north=true
			if w.open:warnings.append(("北门" if w.pos.z<0 else "南门")+"还开着；敌人遇到开门可以直接通过。")
	if not north and game.state.day==1:warnings.append("北侧仍是缺口？可按 B → 城防 → 修建北门。")
	_label(modal_body,"\n\n".join(warnings) if not warnings.is_empty() else "物资已准备好，祝你守住这一晚。",20,INK)
	var robot_picker:OptionButton=null
	var robot_stock=int(game.state.items.get("robot",0))
	if robot_stock>0:
		var robot_note="巡逻机器人库存 %d：今晚可部署 1 台，消耗库存并使用公共仓库 9mm（同机枪手）。" % robot_stock
		if int(game.state.warehouse_ammo.get("9mm",0))<=0:robot_note+="\n注意：公共仓库 9mm 为 0，机器人今晚不会开火。"
		var note_label=_label(modal_body,robot_note,16,GOLD);note_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var robot_row=HBoxContainer.new();modal_body.add_child(robot_row);_label(robot_row,"机器人协助方向",16,MUTED)
		robot_picker=OptionButton.new();robot_row.add_child(robot_picker);robot_picker.custom_minimum_size=Vector2(210,42)
		for option in ["不部署","北侧","东侧","南侧","西侧"]:robot_picker.add_item(option)
		robot_picker.selected=0
	_button(modal_body,"确认入夜",func():close();game.begin_night(robot_picker.selected-1 if robot_picker!=null else -1),true);_button(modal_body,"继续准备",close)

func show_help() -> void:
	mode="help";clear_body("操作教程与生存流程","随时按 H 查看 · 打开菜单时暂停 · Esc 返回游戏")
	var scroll=ScrollContainer.new();modal_body.add_child(scroll);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var list=VBoxContainer.new();scroll.add_child(list);list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",10)
	for entry in [
		["移动与交互","WASD 移动 · Shift 切换奔跑/步行 · 空格向鼠标方向闪避 · E 轻按搜索；回核心门口 E 入库并接收跟随者。"],
		["大点与零散搜刮","民居和仓库货多。弃车尾、树下包裹、废物桶与路障旁有零散补给，靠近青色小圈按 E。搜空后保留空状态。"],
		["攻击与换枪","鼠标瞄准，按住左键攻击 · R 换弹 · 1 手枪 / 2 冲锋枪 / 3 应急撬棍 / 4 霰弹枪 / 5 步枪。未拥有的枪不能切换。"],
		["没子弹怎么办","按 3 随时切撬棍，近距离左键挥击消耗体力；也可 P 买个人弹药。白天民居、警务点和物资仓可搜索到子弹。"],
		["居民如何工作","B → 居住与生产：帐篷+2床、住所+4床；建农田或净水站后，Tab 在每人右侧选择岗位，夜间回营地休息。"],
		["守城步枪手","训练完成并选择巡逻侧后沿该侧墙来回巡逻；夜晚会自动攻击射程内、枪线可达的任意方向敌人。每人可在 Tab 居民面板单独换巡逻侧，点击“自动分散巡逻”可把协防分到四方。使用公共仓库步枪弹，接敌后先瞄准再开火。"],
		["首日建议","500金币：手枪180 + 两包9mm120 + 北门80，可另买医疗包60。搜索北侧民居，回核心 E，再 B → 城防修北门，靠近 E 开关。"],
		["夜袭与街头帮派","第1夜仅北侧；第2夜北+东北或西北；第3夜北/东/西；第4夜起四向。第二天白天起橙点是敌对帮派；第3天起留意掷弹手的毒气落点。"],
		["制作、医疗与补给","B → 制作与医疗建工作台、急救台、炊事台和自动维修站。E 打开制作台可升级 Lv.1→Lv.2→Lv.3；一级做手雷/爆破陷阱，二级做弹药，三级做巡逻机器人。E 领取夜间掉落和浅蓝临时补给。M 选药，Q 快速急救，V 投信号棒。"],
		["营地扩建与维修","B → 居住与生产可扩建安全区；B → 制作与医疗建自动维修站，每4秒用10金币+1木材修补最多75点。"],
		["资源回收与背包","P → 资源回收可卖废金属（4金币/个）、买应急木材包（10木材/80金币，每天2包）并回收多余食水；P → 城防改装可买应急加固包（每日2个），靠近受损墙体按 R 立即修复150耐久。按 I 查看枪械、药品、弹药、背包与仓库。"]
	]:
		var row=_frame(list,Color("20303c"),12);var box=VBoxContainer.new();row.add_child(box)
		_label(box,entry[0],18,GOLD);var detail=_label(box,entry[1],15,INK);detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_button(modal_body,"明白了，继续生存",close,true)

func show_result(won: bool) -> void:
	mode="result";result_won=won;clear_body("余烬不灭" if won else "防线失守","本轮结束，居民与据点的命运由下一次准备改变。")
	_label(modal_body,"守住 %d 夜  ·  击杀 %d  ·  居民 %d  ·  金币 %d" % [game.state.day-1,game.state.total_kills,game.state.residents.size(),game.state.gold],25,GOLD)
	_button(modal_body,"继续经营" if won else "读取最近保存",func():
		if won:game.ended=false;close()
		elif game.load_game():close(),true)
	_button(modal_body,"重新开始",func():game.get_tree().reload_current_scene())

func show_day_report(info: Dictionary) -> void:
	mode="day_report"
	var s=game.state
	var night_day=int(info.get("night_day",s.day-1))
	var kills=int(info.get("kills",0))
	var first_bonus=int(info.get("first_bonus",0))
	var clear_bonus=int(info.get("clear_bonus",0))
	clear_body("第 %d 天 · 阶段结算" % s.day,"第 %d 夜已守住 · 点击按钮后开始第 %d 天" % [night_day,s.day])
	close_button.visible=false
	var parts:Array[String]=[]
	if first_bonus>0:parts.append("首夜奖励 +%d" % first_bonus)
	if clear_bonus>0:parts.append("清夜奖励 +%d" % clear_bonus)
	var summary=_frame(modal_body,Color("20303d"),14)
	var summary_box=VBoxContainer.new();summary.add_child(summary_box);summary_box.add_theme_constant_override("separation",6)
	_label(summary_box,"昨夜击杀 %d%s" % [kills,("  ·  "+"  ·  ".join(parts)) if not parts.is_empty() else ""],19,GOLD)
	var forecast=_label(summary_box,"下一夜：%s  ·  预计 %d 只" % [game.night_forecast(),game.night_total_for_day(s.day)],15,INK)
	forecast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var objective=_label(summary_box,"阶段目标："+game.stage_objective(),15,TEAL)
	objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var scroll=ScrollContainer.new();modal_body.add_child(scroll);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var list=VBoxContainer.new();scroll.add_child(list);list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",10)
	_report_row(list,"营地资源","金币 %d  ·  木材 %d  ·  金属 %d\n食物 %d  ·  淡水 %d  ·  布料 %d  ·  橡胶 %d\n医疗辅料 %d  ·  韧腱 %d  ·  骨甲片 %d" % [s.gold,s.stock.wood,s.stock.metal,s.stock.food,s.stock.water,int(s.stock.get("cloth",0)),int(s.stock.get("rubber",0)),int(s.stock.get("medical",0)),int(s.stock.get("tendon",0)),int(s.stock.get("bone",0))])
	_report_row(list,"弹药与主角武器","个人：9mm %d / 步枪 %d / 霰弹 %d    仓库：9mm %d / 步枪 %d / 霰弹 %d\n当前武器：%s%s" % [int(s.ammo.get("9mm",0)),int(s.ammo.get("rifle",0)),int(s.ammo.get("shell",0)),int(s.warehouse_ammo.get("9mm",0)),int(s.warehouse_ammo.get("rifle",0)),int(s.warehouse_ammo.get("shell",0)),("应急撬棍" if s.current_weapon=="melee" else "%s %d级" % [Catalog.WEAPONS[s.current_weapon].name,int(s.levels.get(s.current_weapon,1))]),"（为主角额外战力，升级可继续强化）" if s.current_weapon!="melee" else ""])
	_report_row(list,"人员与营地","居民 %d / %d 床位  ·  步枪手 %d  ·  机枪手 %d  ·  普通幸存者 %d\n营地 %d×%d  ·  核心 %d%%  ·  自动维修 %s" % [s.residents.size(),s.beds,s.count_role("rifleman"),s.count_role("gunner"),s.count_role("civilian"),int(s.safe_half()*2),int(s.safe_half()*2),int(s.core_hp/10),("已开启" if game._has_repair_station() and s.auto_repair_enabled else "未开启" if game._has_repair_station() else "未建造")])
	_report_row(list,"阶段提示",game.stage_objective()+"\n"+str(info.get("supply_note",""))+("\n"+str(info.get("auto_deposited","")) if not str(info.get("auto_deposited","")).is_empty() else ""))
	_button(modal_body,"进入第 %d 天" % s.day,close,true)

func _report_row(parent: Node, title: String, detail: String) -> void:
	var panel=_frame(parent,Color("1c2d38"),13)
	var box=VBoxContainer.new();panel.add_child(box);box.add_theme_constant_override("separation",5)
	_label(box,title,17,GOLD)
	var text=_label(box,detail,15,INK);text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func _grid(parent: Node, columns: int) -> GridContainer:
	var scroll=ScrollContainer.new();parent.add_child(scroll);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var grid=GridContainer.new();scroll.add_child(grid);grid.columns=columns;grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;grid.add_theme_constant_override("h_separation",14);grid.add_theme_constant_override("v_separation",14);return grid

func _product(parent: Node, icon: String, title: String, detail: String, price: String, action: Callable, card_size: Vector2=Vector2(300,215)) -> void:
	var panel=_frame(parent,Color("20303d"),16);panel.custom_minimum_size=card_size;panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.set_meta("product_id",icon)
	var box=VBoxContainer.new();panel.add_child(box);box.add_theme_constant_override("separation",9)
	var row=HBoxContainer.new();box.add_child(row);var picture=ItemIcon.new();picture.kind=icon;picture.custom_minimum_size=Vector2(95,58);row.add_child(picture)
	var label=_label(row,title,19,INK);label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var description=_label(box,detail,15,MUTED);description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;description.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_button(box,price,action,true)

func _frame(parent: Node, color: Color, padding: int=0) -> PanelContainer:
	var panel=PanelContainer.new();parent.add_child(panel);var style=StyleBoxFlat.new();style.bg_color=color;style.set_corner_radius_all(9);style.border_color=Color("3a4e5a");style.set_border_width_all(1);style.set_content_margin_all(padding);panel.add_theme_stylebox_override("panel",style);return panel

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var label=Label.new();parent.add_child(label);label.text=text;label.add_theme_font_size_override("font_size",size);label.add_theme_color_override("font_color",color);label.mouse_filter=Control.MOUSE_FILTER_IGNORE;return label

func _button(parent: Node, text: String, action: Callable, accent: bool=false) -> Button:
	var button=Button.new();parent.add_child(button);button.text=text;button.custom_minimum_size=Vector2(115,43);button.focus_mode=Control.FOCUS_NONE;button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var style=StyleBoxFlat.new();style.bg_color=Color("d7a361") if accent else Color("2b414e");style.set_corner_radius_all(6);style.set_content_margin_all(11)
	var hover=style.duplicate();hover.bg_color=style.bg_color.lightened(0.13)
	button.add_theme_stylebox_override("normal",style);button.add_theme_stylebox_override("hover",hover);button.add_theme_stylebox_override("pressed",hover);button.add_theme_color_override("font_color",Color("15202a") if accent else INK);button.add_theme_color_override("font_hover_color",Color("15202a") if accent else INK);button.add_theme_font_size_override("font_size",16);button.pressed.connect(action);return button

func _bar(parent: Node, color: Color, height: int) -> ProgressBar:
	var bar=ProgressBar.new();parent.add_child(bar);bar.max_value=100;bar.show_percentage=false;bar.custom_minimum_size.y=height
	var background=StyleBoxFlat.new();background.bg_color=Color("0d1820");background.set_corner_radius_all(3);var fill=background.duplicate();fill.bg_color=color
	bar.add_theme_stylebox_override("background",background);bar.add_theme_stylebox_override("fill",fill);return bar
