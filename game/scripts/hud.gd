extends CanvasLayer

const Catalog = preload("res://scripts/catalog.gd")
var game
var root: Control
var top_text: Label
var resources: Label
var objective: Label
var weapon_text: Label
var prompt: Label
var toast_label: Label
var toast_time = 0.0
var modal: Control
var modal_body: VBoxContainer
var modal_title: Label
var modal_subtitle: Label
var shop_tab = "weapons"
var is_open = false
var minimap
var close_button: Button
var result_won = false

class TacticalMap extends Control:
	var game
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("15282b"))
		var center = size * 0.5
		var factor = size.x / 126.0
		for i in range(-2,3):
			draw_line(Vector2(center.x+i*size.x/5,0),Vector2(center.x+i*size.x/5,size.y),Color(0.5,0.65,0.6,0.12))
			draw_line(Vector2(0,center.y+i*size.y/5),Vector2(size.x,center.y+i*size.y/5),Color(0.5,0.65,0.6,0.12))
		if game == null: return
		draw_rect(Rect2(center-Vector2(12,12)*factor,Vector2(24,24)*factor),Color("899985"),false,1.3)
		for p in game.pois:
			var at = center+Vector2(p.pos.x,p.pos.z)*factor
			draw_circle(at,3.2,Color("dfbb72") if not p.loot.is_empty() or p.people > 0 else Color("536460"))
		for enemy in game.enemies:
			if enemy.hp > 0:
				draw_circle(center+Vector2(enemy.pos.x,enemy.pos.z)*factor,1.7,Color("dd836b"))
		if is_instance_valid(game.player):
			draw_circle(center+Vector2(game.player.position.x,game.player.position.z)*factor,4,Color("e9e5c7"))
			draw_arc(center+Vector2(game.player.position.x,game.player.position.z)*factor,7,0,TAU,20,Color("edbb6b"),1.0)
		draw_string(ThemeDB.fallback_font,Vector2(9,17),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("d7dfca"))

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var theme = Theme.new()
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","sans-serif"])
	theme.default_font = font
	theme.default_font_size = 16
	root.theme = theme
	var header = _panel(root,Color(0.055,0.1,0.11,0.95))
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 22
	header.offset_right = -22
	header.offset_top = 18
	header.offset_bottom = 101
	var h = HBoxContainer.new()
	header.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left=22; h.offset_right=-18; h.offset_top=10; h.offset_bottom=-10
	h.add_theme_constant_override("separation",26)
	var brand = VBoxContainer.new(); h.add_child(brand)
	_label(brand,"余烬围城",24,Color("efdbab"))
	_label(brand,"E M B E R H O L D  /  0 1",10,Color("849e96"))
	var status = VBoxContainer.new(); h.add_child(status); status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top_text = _label(status,"",18,Color("e8e4cf"))
	resources = _label(status,"",14,Color("a9bcb0"))
	_button(h,"采购与转职  [P]",func(): show_shop("weapons"))
	_button(h,"入夜  [Enter]",func(): game.begin_night())
	var missions = _panel(root,Color(0.055,0.1,0.11,0.9))
	missions.position=Vector2(22,120); missions.size=Vector2(258,218)
	var mv = _inset(missions,18)
	_label(mv,"FIELD NOTES / 行动目标",11,Color("d5b579"))
	objective = _label(mv,"",15,Color("c7d1bf")); objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var map_panel = _panel(root,Color(0.055,0.1,0.11,0.9))
	map_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	map_panel.offset_left=-222; map_panel.offset_right=-22; map_panel.offset_top=120; map_panel.offset_bottom=347
	var mapv = _inset(map_panel,10)
	_label(mapv,"SECTOR 07 / 城镇地图",11,Color("d5b579"))
	minimap = TacticalMap.new(); minimap.game=game; minimap.custom_minimum_size=Vector2(180,180); mapv.add_child(minimap)
	var footer = _panel(root,Color(0.055,0.1,0.11,0.94))
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left=22; footer.offset_right=-22; footer.offset_top=-100; footer.offset_bottom=-18
	var fv = _inset(footer,14)
	weapon_text = _label(fv,"",18,Color("e6d9ba"))
	_label(fv,"WASD 移动   Shift 冲刺   左键射击   R 换弹   E 交互   G 手雷   B 建造   P 采购   F5 保存 / F9 读取",12,Color("8ba79b"))
	prompt = _label(root,"",18,Color("fff0bf"))
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_left=-440; prompt.offset_right=440; prompt.offset_top=-155; prompt.offset_bottom=-120; prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast_label = _label(root,"",18,Color("f2ce86"))
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_left=-440; toast_label.offset_right=440; toast_label.offset_top=110; toast_label.offset_bottom=146; toast_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_make_modal()

func _process(delta: float) -> void:
	if game == null or game.state == null: return
	var s = game.state
	var time_text = "%02d:%02d" % [int(s.day_time)/60,int(s.day_time)%60] if s.phase == "day" else "剩余 %d / %d" % [game.enemies.size()+game.spawn_left,game.night_total]
	top_text.text="第 %02d 天  ·  %s  %s     生命 %d     核心 %d" % [s.day,"白昼探索" if s.phase=="day" else "夜间防御",time_text,int(s.hp),int(s.core_hp)]
	resources.text="金币 %d     食物 %d   淡水 %d   木材 %d   金属 %d     居民 %d/%d   协防 %d     背包 %d/8" % [s.gold,s.stock.food,s.stock.water,s.stock.wood,s.stock.metal,s.residents.size(),s.beds,s.count_role("rifleman")+s.count_role("gunner"),s.bag_slots()]
	if s.phase == "day":
		objective.text="白天没有僵尸。\n\n① 北门外旧街民居：物资与2名幸存者\n② 按 E 在核心存放物资\n③ 采购枪弹，补齐北墙缺口\n④ 警务点有手雷与爆破陷阱\n\n准备好后按 Enter 入夜。"
	else:
		objective.text="守住据点核心。\n\n优先处理奔跑者与破墙者。\n按 P 随时买弹药、训练协防。\n按 E 靠近墙体修复。\n手雷来自白天探索，不能购买。\n\n清完尸潮才进入黎明。"
	var weapon_name = "应急撬棍"
	var ammunition = "近战 / 免费"
	if s.current_weapon != "melee":
		var w = Catalog.WEAPONS[s.current_weapon]
		weapon_name = w.name+"  Lv."+str(s.levels[s.current_weapon])
		ammunition = "%d / %d" % [s.clips[s.current_weapon],s.ammo[w.ammo]]
	weapon_text.text="%s     %s%s     |     手雷 %d   爆破陷阱 %d   医疗包 %d     |     仓库弹药 9mm:%d  步枪:%d" % [weapon_name,ammunition,"  · 换弹中" if game.reload_left>0 else "",s.items.grenade,s.items.trap,s.items.medkit,s.warehouse_ammo["9mm"],s.warehouse_ammo.rifle]
	prompt.text=game.interaction_hint
	toast_time-=delta
	toast_label.visible=toast_time>0
	minimap.queue_redraw()

func toast(message: String) -> void:
	toast_label.text=message; toast_time=4.5

func _make_modal() -> void:
	modal=Control.new(); root.add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade=ColorRect.new(); modal.add_child(shade); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.color=Color(0.025,0.045,0.05,0.82)
	var outer=_panel(modal,Color("16292c"))
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.offset_left=150; outer.offset_right=-150; outer.offset_top=70; outer.offset_bottom=-105
	var column=_inset(outer,28)
	modal_title=_label(column,"",28,Color("ecdbac"))
	modal_subtitle=_label(column,"",13,Color("9eb5a8"))
	var scroll=ScrollContainer.new(); column.add_child(scroll); scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	modal_body=VBoxContainer.new(); scroll.add_child(modal_body); modal_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; modal_body.add_theme_constant_override("separation",12)
	close_button=_button(column,"继续游戏  [P / Esc]",close)
	modal.hide()

func close() -> void:
	if game.ended: return
	is_open=false; modal.hide()

func clear_body(title: String, subtitle: String) -> void:
	for child in modal_body.get_children(): child.queue_free()
	modal_title.text=title; modal_subtitle.text=subtitle
	close_button.visible=not game.ended
	is_open=true; modal.show()

func show_intro() -> void:
	clear_body("余烬围城  /  EMBERHOLD","原生 3D 单机试玩 · 3 个昼夜 · 程序化美术 · 进度保存在本机")
	_label(modal_body,"白天去城镇寻找物资和幸存者，夜晚守住这座城。",22,Color("e2d5b6"))
	_label(modal_body,"你只有 500 金币和一把撬棍。先按 P 买手枪与弹药，走出据点，靠近物资箱按住 E 搜查。\n\n带人回来后，靠近中央仓库按 E 入库和接收。第一次守城后，你就有钱把幸存者训练成步枪手。\n\n北墙有两个缺口；B 建造，鼠标选择位置，左键确认，右键取消。南门可按 E 开关。\n\n手雷与爆破陷阱只能在城镇里找到。先探索、再布防，按 Enter 可以提前入夜。",17,Color("b8cabb"))
	_button(modal_body,"开始生存  →",close)
	_button(modal_body,"读取本机存档",func():
		if game.load_game(): close())

func show_night_confirmation() -> void:
	clear_body("准备提前入夜？","确认后立即结束白天，开始本夜防御。")
	var warnings: Array[String]=[]
	if not game.state.bag.is_empty(): warnings.append("背包物资尚未入库，不能用于建造与仓库补给。")
	if not game.followers.is_empty(): warnings.append("还有跟随中的幸存者，尚未在核心接收入籍。")
	var ready=false
	for id in game.state.weapons:
		var ammo_type=Catalog.WEAPONS[id].ammo
		if int(game.state.clips.get(id,0))+int(game.state.ammo.get(ammo_type,0))>0: ready=true
	if not ready: warnings.append("尚未准备可用的个人枪弹：请购买枪械和对应弹药，并按 R 装填。")
	_label(modal_body,"\n\n".join(warnings) if not warnings.is_empty() else "物资已准备好。确认后开始尸潮。",18,Color("e2d5b6"))
	_button(modal_body,"确认入夜",func(): close();game.begin_night())
	_button(modal_body,"继续准备",close)

func show_shop(tab: String = "weapons") -> void:
	shop_tab=tab
	clear_body("采购 · 转职 · 防御整备","时间已暂停  /  金币来自夜间击杀  /  手雷和陷阱只能探索获取")
	var tabs=HBoxContainer.new(); modal_body.add_child(tabs)
	for def in [["weapons","个人武器"],["units","协防转职"],["defense","城墙火力"],["build","建筑生产"],["supply","补给与存档"]]:
		_button(tabs,def[1],show_shop.bind(def[0]))
	var s=game.state
	if tab=="weapons":
		for id in Catalog.WEAPONS:
			var w=Catalog.WEAPONS[id]
			_card(w.name,"伤害 %d · 弹匣 %d · 使用 %s 弹药\n购买不附赠子弹，按 R 装填。" % [w.damage,w.mag,w.ammo],("已装备" if s.current_weapon==id else "装备（已拥有）") if id in s.weapons else "%d 金币" % w.price,func(): game.buy(id);show_shop(shop_tab))
		_card("升级当前个人武器","II 级伤害 +25%；III 级伤害 +50% 并扩大弹匣。\n首夜后开放 II 级，第三夜后开放 III 级。","200 / 450 金币",func(): game.report(s.upgrade_weapon(),"武器升级完成");show_shop(shop_tab))
	elif tab=="units":
		_label(modal_body,"普通幸存者 %d  ·  步枪手 %d  ·  机枪手 %d  ·  训练中 %d" % [s.count_role("civilian"),s.count_role("rifleman"),s.count_role("gunner"),s.training.size()],17,Color("dec18b"))
		_card("守城步枪手","300 金币 + 1 名普通幸存者，训练 10 秒。\n自带绑定步枪，使用仓库步枪弹，总人口不变。","300 金币 + 1人",func(): game.report(s.train("rifleman"),"训练开始，10秒后步枪手自动驻防");show_shop(shop_tab))
		_card("机枪手","550 金币 + 1 名普通幸存者，第二夜后开放。\n连续火力，使用仓库 9mm 弹药。","550 金币 + 1人",func(): game.report(s.train("gunner"),"机枪手训练开始");show_shop(shop_tab))
		_card("驻防方向轮换","切换协防人员的主防方向：北 → 东 → 西 → 南。\n战斗职业不再承担农务与取水，仍消耗食物淡水。","免费调整",func(): game.rotate_guard_posts();show_shop(shop_tab))
	elif tab=="defense":
		_card("墙载自动机枪","第二夜后开放，无需幸存者。\n靠近要安装的墙段购买，消耗仓库9mm。","650 金币 + 10金属",func(): game.install_turret();show_shop(shop_tab))
		_card("强化最近围墙","首夜后开放，耐久上限 300 → 700。\n保留原耐久比例，夜间需要8秒施工。","120 金币 + 5金属",func(): game.upgrade_wall();show_shop(shop_tab))
		_card("爆破陷阱 · 探索专属","只有探索警务点才能获得。白天按下方按钮部署。\n敌人靠近自动引爆；白天靠近按 E 可收回未触发陷阱。","库存 %d 件" % s.items.trap,func(): close();game.start_build("trap"))
	elif tab=="build":
		for id in Catalog.BUILDINGS:
			var b=Catalog.BUILDINGS[id]
			_card(b.name,b.desc,"%d金币 + %d木材 + %d金属" % [b.price,b.wood,b.metal],func(): close();game.start_build(id))
		_card("安排1名农夫","需要已建成的农田和待命普通幸存者。","每人每天最多4食物",func(): game.report(s.assign_job("farm"),"农夫已安排");show_shop(shop_tab))
		_card("安排1名取水工","需要已建成的取水站和待命普通幸存者。","每人每天最多4淡水",func(): game.report(s.assign_job("water"),"取水工已安排");show_shop(shop_tab))
	else:
		for id in Catalog.SUPPLIES:
			var item=Catalog.SUPPLIES[id]
			_card(item.name,"直接送达主角战斗栏。","%d 金币" % item.price,func(): game.buy(id);show_shop(shop_tab))
		_card("仓库步枪弹 ×60","给步枪手供弹，采购后会正常装填。","90 金币",func(): game.buy("ammo_rifle",true);show_shop(shop_tab))
		_card("仓库9mm ×60","给机枪手和墙载自动机枪供弹。","60 金币",func(): game.buy("ammo9",true);show_shop(shop_tab))
		_card("保存当前进度","保留位置、居民、夜间敌人、墙体与探索库存。","本机单槽",func(): game.save_game();show_shop(shop_tab))
		_card("读取上次保存","将整体恢复到保存时刻。","本机存档",func():
			if game.load_game(): close())

func show_result(won: bool) -> void:
	result_won=won
	clear_body("黎明仍在前方" if not won else "余烬不灭 · 试炼完成","本轮结束  /  可以读取存档或重新开始")
	_label(modal_body,"守住了 %d 个夜晚，消灭 %d 只感染者。\n居民 %d 人，协防 %d 人，剩余金币 %d。" % [game.state.day-1,game.state.total_kills,game.state.residents.size(),game.state.count_role("rifleman")+game.state.count_role("gunner"),game.state.gold],21,Color("d7d4b8"))
	_button(modal_body,"继续经营" if won else "读取最近保存",func():
		if won: game.ended=false;close()
		elif game.load_game(): close())
	_button(modal_body,"重新开始",func(): game.get_tree().reload_current_scene())

func _card(title: String, description: String, price: String, action: Callable) -> void:
	var p=_panel(modal_body,Color("203638")); p.custom_minimum_size.y=103
	var h=HBoxContainer.new(); p.add_child(h); h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); h.offset_left=16;h.offset_right=-16;h.offset_top=12;h.offset_bottom=-12
	var v=VBoxContainer.new();h.add_child(v);v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_label(v,title,18,Color("e0d9ba"))
	_label(v,description,13,Color("a6bcaf"))
	_button(h,price+"  →",action)

func _panel(parent: Node, color: Color) -> PanelContainer:
	var p=PanelContainer.new();parent.add_child(p)
	var style=StyleBoxFlat.new(); style.bg_color=color; style.corner_radius_top_left=10;style.corner_radius_top_right=10;style.corner_radius_bottom_left=10;style.corner_radius_bottom_right=10;style.border_color=Color(0.55,0.65,0.55,0.25);style.set_border_width_all(1)
	style.content_margin_left=12;style.content_margin_right=12;style.content_margin_top=10;style.content_margin_bottom=10
	p.add_theme_stylebox_override("panel",style)
	return p

func _inset(parent: Control, margin: int) -> VBoxContainer:
	var m=MarginContainer.new(); parent.add_child(m);m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: m.add_theme_constant_override("margin_"+side,margin)
	var v=VBoxContainer.new();m.add_child(v);v.add_theme_constant_override("separation",8)
	return v

func _label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var l=Label.new();parent.add_child(l);l.text=text;l.add_theme_font_size_override("font_size",font_size);l.add_theme_color_override("font_color",color);l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b=Button.new();parent.add_child(b);b.text=text;b.custom_minimum_size=Vector2(138,40);b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;b.focus_mode=Control.FOCUS_NONE
	var normal=StyleBoxFlat.new();normal.bg_color=Color("344b43");normal.set_corner_radius_all(6);normal.content_margin_left=15;normal.content_margin_right=15;normal.content_margin_top=8;normal.content_margin_bottom=8
	var hover=normal.duplicate();hover.bg_color=Color("55664c")
	b.add_theme_stylebox_override("normal",normal);b.add_theme_stylebox_override("hover",hover);b.add_theme_stylebox_override("pressed",hover);b.add_theme_color_override("font_color",Color("e6d8b5"));b.add_theme_font_size_override("font_size",14);b.pressed.connect(action)
	return b
