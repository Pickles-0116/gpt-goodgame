extends RefCounted

const City = preload("res://scripts/city_visuals.gd")
const Actors = preload("res://scripts/actor_visual.gd")
static var material_cache: Dictionary = {}

static func material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var key = str(color) + str(glow)
	if material_cache.has(key): return material_cache[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.5
	material_cache[key] = m
	return m

static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = material(color)
	parent.add_child(mesh)
	mesh.position = at
	return mesh

static func cylinder(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, top: float = -1.0) -> MeshInstance3D:
	var mesh = MeshInstance3D.new()
	var shape = CylinderMesh.new()
	shape.top_radius = radius if top < 0 else top
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 8
	mesh.mesh = shape
	mesh.material_override = material(color)
	parent.add_child(mesh)
	mesh.position = at
	return mesh

static func label(parent: Node3D, text: String, at: Vector3, color: Color = Color("c4dbd2")) -> Label3D:
	var l = Label3D.new()
	l.text = text
	l.position = at
	l.font_size = 40
	l.pixel_size = 0.019
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = color
	l.outline_size = 8
	l.visible = false
	parent.add_child(l)
	return l

static func ring(parent: Node3D, at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh = MeshInstance3D.new()
	var shape = TorusMesh.new()
	shape.inner_radius = radius - 0.035
	shape.outer_radius = radius + 0.035
	shape.rings = 32
	shape.ring_segments = 6
	mesh.mesh = shape
	mesh.material_override = material(color, true)
	parent.add_child(mesh)
	mesh.position = at
	return mesh

static func actor(parent: Node3D, color: Color, kind: String = "human") -> Node3D:
	return Actors.create(parent, color, kind)

static func animate_actor(node: Node3D, moving: bool, delta: float) -> void:
	Actors.animate(node, moving, delta)

static func structure(parent: Node3D, id: String, at: Vector3) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	root.position = at
	if id == "wall" or id == "gate":
		var width = 4.0 if id == "gate" else 1.88
		box(root, Vector3(0,0.66,0), Vector3(width,1.3,0.55), Color("4e5655"))
		for x in [-width/2.0+0.12, width/2.0-0.12]:
			box(root, Vector3(x,0.95,0), Vector3(0.18,1.9,0.75), Color("464c43"))
		box(root, Vector3(0,1.32,0), Vector3(width,0.12,0.65), Color("737b72"))
		box(root, Vector3(0,0.85,-0.31), Vector3(width,0.09,0.07), Color("364341"))
		for i in range(4):
			var panel = box(root, Vector3(-width * 0.375 + float(i) * width / 4.0,0.67,0.293), Vector3(width / 4.0 - 0.04,1.15,0.04), Color("65706b") if i % 2 else Color("62665c"))
			panel.rotation.z = -0.035 if i % 2 else 0.025
		for height in [0.35,1.02]:
			box(root,Vector3(0,height,0.34),Vector3(width,0.08,0.09),Color("343f40"))
		for x in [-width * 0.32,width * 0.32]:
			for height in [0.35,1.02]:
				cylinder(root,Vector3(x,height,0.41),0.045,0.035,Color("b0a984")).rotation.x = PI/2
	elif id in ["bench","aid","clinic","cook","repair"]:
		var top_color=Color("759797") if id in ["aid","clinic"] else Color("7c8f84") if id=="repair" else Color("847249")
		box(root,Vector3(0,0.07,0),Vector3(2.8,0.14,2.7),Color("414c49"))
		box(root,Vector3(0,0.83,0),Vector3(2.3,0.18,1.35),top_color)
		for x in [-0.9,0.9]:box(root,Vector3(x,0.42,0),Vector3(0.18,0.75,1.05),Color("414b47"))
		if id in ["aid","clinic"]:
			box(root,Vector3(0.63,1.04,-0.12),Vector3(0.65,0.23,0.76),Color("c3c6b6"))
			box(root,Vector3(-0.88,1.36,-0.55),Vector3(0.46,0.68,0.40),Color("6c8f89"))
			box(root,Vector3(-0.88,1.47,-0.32),Vector3(0.28,0.08,0.03),Color("e8e4d7"))
			box(root,Vector3(-0.88,1.47,-0.32),Vector3(0.08,0.27,0.03),Color("e8e4d7"))
			if id=="clinic":box(root,Vector3(0,1.82,-0.72),Vector3(2.4,1.8,0.12),Color("658984"))
		elif id=="cook":
			cylinder(root,Vector3(0.4,1.07,0),0.36,0.3,Color("303c3c"))
			cylinder(root,Vector3(0.4,1.24,0),0.38,0.08,Color("a09c80"))
		elif id=="repair":
			box(root,Vector3(0,1.2,0),Vector3(1.1,0.26,0.7),Color("3f5354"))
			box(root,Vector3(0.35,1.4,0),Vector3(0.35,0.42,0.35),Color("c39b59"))
			for x in [-0.75,0.75]:cylinder(root,Vector3(x,0.94,0.55),0.08,0.5,Color("b8c3b7"))
		else:
			box(root,Vector3(0,1.39,-0.57),Vector3(2.3,0.88,0.1),Color("5b6155"))
			for x in [-0.65,0.0,0.65]:box(root,Vector3(x,1.45,-0.49),Vector3(0.12,0.38,0.06),Color("a6ac9c"))
	elif id == "tent":
		box(root,Vector3(0,0.1,0),Vector3(2.8,0.2,2.7),Color("514d3c"))
		var canopy=cylinder(root,Vector3(0,1.05,0),1.65,1.8,Color("898363"),0.05)
		canopy.rotation.y=PI/4
		box(root,Vector3(0,0.7,1.12),Vector3(0.7,1.2,0.04),Color("302f29"))
		for x in [-0.65,0.65]:box(root,Vector3(x,0.22,0),Vector3(0.55,0.18,1.8),Color("707865"))
	elif id == "house":
		City.model(root,"building_C_withoutBase",Vector3.ZERO,Vector3(4.7,4.8,4.7),0.0,Color(0.64,0.69,0.7))
	elif id == "lumber":
		box(root,Vector3(0,0.12,0),Vector3(2.8,0.24,2.7),Color("4b4e43"))
		box(root,Vector3(0,1.35,-0.55),Vector3(2.5,0.18,1.8),Color("7b6650"))
		for x in [-1.05,1.05]:
			for z in [-1.2,0.65]:box(root,Vector3(x,0.85,z),Vector3(0.17,1.55,0.17),Color("66523e"))
		for i in range(4):
			var log=cylinder(root,Vector3(-0.85+i*0.56,0.45,0.2),0.22,1.35,Color("9a7650"))
			log.rotation.z=PI/2
	elif id == "farm":
		box(root, Vector3(0,0.1,0), Vector3(5,0.2,5), Color("534b38"))
		for x in range(-2,3):
			box(root, Vector3(x,0.3,0), Vector3(0.35,0.3,4.5), Color("71945c"))
	else:
		box(root, Vector3(0,0.18,0), Vector3(5,0.35,5), Color("6c7774"))
		cylinder(root, Vector3(0,1.5,0), 1.3, 2.5, Color("639c9f"))
		cylinder(root, Vector3(0,2.8,0), 1.45, 0.12, Color("ced3ba"))
	return root

static func turret(parent: Node3D) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	cylinder(root, Vector3(0,1.65,0), 0.48, 0.35, Color("444e4b"))
	box(root, Vector3(0,1.98,0.1), Vector3(0.68,0.38,0.65), Color("829990"))
	box(root, Vector3(0,2.04,0.75), Vector3(0.13,0.13,1.25), Color("263737"))
	box(root, Vector3(-0.37,1.95,0), Vector3(0.18,0.3,0.4), Color("d3a85e"))
	return root

static func patrol_robot(parent: Node3D) -> Node3D:
	var root=Node3D.new();parent.add_child(root)
	box(root,Vector3(0,0.34,0),Vector3(0.9,0.34,0.62),Color("596a68"))
	box(root,Vector3(0,0.72,0),Vector3(0.68,0.5,0.52),Color("829a91"))
	cylinder(root,Vector3(-0.34,0.2,0),0.2,0.42,Color("2c3a3c")).rotation.z=PI/2
	cylinder(root,Vector3(0.34,0.2,0),0.2,0.42,Color("2c3a3c")).rotation.z=PI/2
	box(root,Vector3(0,1.08,0),Vector3(0.42,0.26,0.38),Color("a5bbb0"))
	cylinder(root,Vector3(0,1.08,0.29),0.11,0.12,Color("e3b35e")).rotation.x=PI/2
	box(root,Vector3(0.26,0.84,0.46),Vector3(0.14,0.14,0.92),Color("263536"))
	box(root,Vector3(-0.24,0.96,-0.18),Vector3(0.16,0.56,0.16),Color("758d83"))
	return root

static func build(parent: Node3D) -> Dictionary:
	var data = {"pois":[], "small_sites":[], "search_props":[], "walls":[], "obstacles":[], "core":null}
	var rng = RandomNumberGenerator.new()
	rng.seed = 72142
	box(parent, Vector3(0,-0.28,0), Vector3(150,0.5,150), Color("48544b"))
	# Walkable ground stays at y=0; varied paving and verge islands give the
	# district depth without introducing invisible height collision.
	for gx in range(-65,66,10):
		for gz in range(-65,66,10):
			var green = Color("59604e") if (gx + gz) % 30 == 0 else Color("505c50")
			box(parent,Vector3(gx,-0.015,gz),Vector3(9.92,0.025,9.92),green)
	box(parent, Vector3(0,0.006,0), Vector3(27,0.04,27), Color("666b5c"))
	for z in range(-10,12,2):
		for x in range(-10,12,2):
			if abs(x) < 4 and z > 1: continue
			box(parent,Vector3(x,0.032,z),Vector3(1.95,0.025,1.95),Color("707367") if (x + z) % 6 == 0 else Color("696e63"))
	for x in [-22,22]:
		box(parent, Vector3(x,0.025,0), Vector3(7,0.06,120), Color("343e40"))
		for z in range(-55,56,7):
			box(parent, Vector3(x,0.063,z), Vector3(0.13,0.015,2.8), Color("bbb59a"))
		for side in [-1,1]:
			box(parent,Vector3(x + side * 4.7,0.055,0),Vector3(2.4,0.12,120),Color("7a8079"))
			box(parent,Vector3(x + side * 3.65,0.10,0),Vector3(0.22,0.21,120),Color("94988c"))
			for z in range(-56,57,4):
				box(parent,Vector3(x + side * 4.7,0.12,z),Vector3(2.4,0.015,0.035),Color("5b6561"))
	for z in [-24,26]:
		box(parent, Vector3(0,0.03,z), Vector3(120,0.06,7), Color("374144"))
		for x in range(-55,56,7):
			box(parent, Vector3(x,0.07,z), Vector3(2.8,0.015,0.13), Color("bbb59a"))
		for side in [-1,1]:
			box(parent,Vector3(0,0.045,z + side * 4.7),Vector3(120,0.1,2.4),Color("7a8079"))
			box(parent,Vector3(0,0.095,z + side * 3.65),Vector3(120,0.20,0.22),Color("94988c"))
	# Zebra crossings make the street network legible from the camera.
	for x in [-22,22]:
		for z in [-24,26]:
			box(parent,Vector3(x,0.08,z),Vector3(7,0.03,7),Color("374144"))
			for line in range(-2,3):
				box(parent,Vector3(x + line * 1.15,0.10,z + 3.0),Vector3(0.6,0.015,2),Color("bbbda9"))
	var core = Node3D.new()
	parent.add_child(core)
	City.model(core,"building_H_withoutBase",Vector3(0,0,-1),Vector3(6,4.2,4.5),0.0,Color(0.61,0.67,0.68))
	box(core,Vector3(0,0.04,1.5),Vector3(5,0.08,0.5),Color("8c8a75"))
	box(core,Vector3(0,1.95,1.33),Vector3(2.6,0.42,0.12),Color("283e3e"))
	box(core,Vector3(0,1.96,1.4),Vector3(0.65,0.12,0.03),Color("d2ae6c"))
	box(core, Vector3(2.3,4.8,-2), Vector3(0.08,3.0,0.08), Color("333e3c"))
	box(core, Vector3(2.3,6.2,-2), Vector3(1.3,0.06,0.06), Color("333e3c"))
	label(core, "余烬据点", Vector3(0,3.2,-1), Color("e8d3a0"))
	data.core = core
	data.obstacles.append({"pos":Vector3(0,0,-1),"size":Vector2(6,4.5)})
	# Camp paths, provision pallets and a warm signal fire make the starting
	# compound readable before the player begins expanding it.
	box(parent,Vector3(0,0.023,7),Vector3(3.8,0.028,9),Color("a09a7d"))
	box(parent,Vector3(-1,0.022,-7),Vector3(3.8,0.025,8),Color("a09a7d"))
	for at in [Vector3(-5,0,0),Vector3(-6,0,0),Vector3(5,0,-2)]:
		box(parent,at+Vector3(0,0.4,0),Vector3(0.85,0.8,0.85),Color("8a7959"))
		box(parent,at+Vector3(0,0.84,0),Vector3(0.9,0.08,0.9),Color("bdac79"))
	for at in [Vector3(4.5,0,1.5),Vector3(5.3,0,1.9)]:
		cylinder(parent,at+Vector3(0,0.5,0),0.35,1,Color("527c7e"))
		cylinder(parent,at+Vector3(0,0.82,0),0.37,0.055,Color("adb6a1"))
	var fire_at=Vector3(6,0,6)
	for i in range(8):
		var angle=float(i)*TAU/8
		box(parent,fire_at+Vector3(cos(angle)*0.65,0.13,sin(angle)*0.65),Vector3(0.32,0.26,0.32),Color("626b5b"))
	var flame=cylinder(parent,fire_at+Vector3(0,0.55,0),0.35,0.8,Color("dda555"),0.03)
	flame.material_override=material(Color("dda555"),true)
	var fire_light=OmniLight3D.new();parent.add_child(fire_light);fire_light.position=fire_at+Vector3(0,0.8,0);fire_light.light_color=Color("efb66c");fire_light.light_energy=0.7;fire_light.omni_range=6
	for at in [Vector3(-7.5,0,5),Vector3(-7.5,0,8)]:
		box(parent,at+Vector3(0,0.12,0),Vector3(2.4,0.24,2.1),Color("6e7762"))
		var tent=cylinder(parent,at+Vector3(0,1.05,0),1.25,1.8,Color("9a9872"),0.12)
		tent.rotation.y=PI/4
		data.obstacles.append({"pos":at,"size":Vector2(2.1,2.1),"soft":true})
	for x in [-2,0]:
		ring(parent,Vector3(x,0.07,-12),0.65,Color("d4ad65"))
	for x in range(-10,11,2):
		if not x in [-2,0]:
			add_wall(parent, data, Vector3(x,0,-12))
		if not x in [-2,0,2]:
			add_wall(parent, data, Vector3(x,0,12))
	for z in range(-12,13,2):
		add_wall(parent, data, Vector3(-12,0,z), true)
		add_wall(parent, data, Vector3(12,0,z), true)
	var gate_node = structure(parent,"gate",Vector3(0,0,12))
	gate_node.scale.x = 1.5
	data.walls.append({"id":"gate","pos":Vector3(0,0,12),"hp":400.0,"max_hp":400.0,"node":gate_node,"initial":true,"open":true,"vertical":false,"turret":false,"level":1})
	gate_node.position.y = -1.5
	var poi_defs = [
		{"id":"near_home","name":"01 旧街民居","kind":"home","pos":Vector3(-8,0,-21),"loot":{"food":6,"water":6,"wood":12,"ammo9":12,"cloth":4,"bandage":1},"people":2},
		{"id":"market","name":"02 长街超市","kind":"market","pos":Vector3(-33,0,-22),"loot":{"food":12,"water":6},"people":0},
		{"id":"police","name":"03 警务检查站","kind":"police","pos":Vector3(3,0,-37),"loot":{"ammo9":36,"ammo_rifle":18,"ammo_shell":6,"grenade":1,"trap":2,"medkit":1,"medical":2,"hemostat":1,"cleanser":1},"people":0},
		{"id":"works","name":"04 五金维修厂","kind":"works","pos":Vector3(33,0,-17),"loot":{"wood":24,"metal":6,"rubber":4},"people":0},
		{"id":"water","name":"05 旧水塔","kind":"water","pos":Vector3(32,0,23),"loot":{"water":18,"wood":12},"people":0},
		{"id":"shelter","name":"06 居民避难所","kind":"home","pos":Vector3(-31,0,24),"loot":{"food":6,"water":6,"wood":12,"metal":3,"cloth":3,"bandage":1},"people":0},
		{"id":"depot","name":"07 工程物资仓","kind":"works","pos":Vector3(30,0,-39),"loot":{"ammo9":24,"ammo_rifle":12,"wood":24,"metal":10,"trap":1,"rubber":3},"people":0}
	]
	for p in poi_defs:
		var building = Node3D.new()
		parent.add_child(building)
		building.position = p.pos + Vector3(0,0,-4)
		var variants = {"near_home":["building_A_withoutBase",7.3],"market":["building_E_withoutBase",4.8],"police":["building_F_withoutBase",5.9],"works":["building_D_withoutBase",5.2],"water":["watertower",10.0],"shelter":["building_B_withoutBase",8.8],"depot":["building_G_withoutBase",6.4]}
		var variant: Array = variants[p.id]
		City.model(building,variant[0],Vector3.ZERO,Vector3(8,float(variant[1]),6),0.0,Color(0.64,0.68,0.69))
		for x in [-2.4,2.4]:
			box(building,Vector3(x,1.4,3.06),Vector3(1.25,1.35,0.07),Color("333c39"))
			for angle in [-0.38,0.3]:
				var plank=box(building,Vector3(x,1.4,3.15),Vector3(1.55,0.18,0.1),Color("81755a"));plank.rotation.z=angle
		box(building,Vector3(0,-0.01,0),Vector3(8.2,0.08,6.2),Color("797d72"))
		# Each destination has a recognisable real-world frontage.
		if p.id == "market":
			for i in range(-4,5):
				box(building,Vector3(i * 0.8,2.4,3.3),Vector3(0.78,0.16,1.4),Color("796d50") if i % 2 else Color("c4b789"))
			City.model(building,"dumpster",Vector3(-3.3,0,4.0),Vector3(1.3,1.1,0.8))
			data.obstacles.append({"pos":building.position + Vector3(-3.3,0,4.0),"size":Vector2(1.3,0.8)})
		elif p.id == "police":
			box(building,Vector3(0,2.4,3.08),Vector3(4.6,0.6,0.16),Color("344f61"))
			for x in [-2,2]:
				var lamp = box(building,Vector3(x,2.42,3.2),Vector3(0.22,0.22,0.12),Color("719bb6"))
				lamp.material_override = material(Color("719bb6"),true)
		elif p.id == "works" or p.id == "depot":
			for x in [-2.5,0,2.5]:
				box(building,Vector3(x,1.2,3.08),Vector3(1.9,2.3,0.08),Color("4d5b5c"))
				for y in [0.4,0.8,1.2,1.6,2.0]: box(building,Vector3(x,y,3.14),Vector3(1.9,0.025,0.03),Color("77807a"))
		elif p.id == "water":
			for x in [-3.6,3.6]:
				box(building,Vector3(x,0.75,0),Vector3(0.12,1.5,5.6),Color("596862"))
			City.model(building,"box_B",Vector3(2.5,0,2.0),Vector3(1.1,0.8,1.0))
		data.obstacles.append({"pos":building.position,"size":Vector2(8,6)})
		label(building,p.name,Vector3(0,4.2,0))
		var marker = Node3D.new()
		parent.add_child(marker)
		marker.position = p.pos
		City.model(marker,"box_A",Vector3.ZERO,Vector3(1.15,0.85,0.85),0.0,Color(0.85,0.78,0.62))
		ring(marker,Vector3(0,0.06,0),1.4,Color("d5b66e"))
		p["marker"] = marker
		p["building"] = building
		p["label"] = p.name.substr(3)
		p["search_time"] = 1.65 if p.kind in ["police","works"] else 1.35
		data.pois.append(p)
		if int(p.people) > 0:
			for i in range(int(p.people)):
				var civilian = actor(marker,Color("a9a283"))
				civilian.rotation.y = 0.71
				civilian.position = Vector3(1.7 + i*0.8,0,0)
	_build_city_blocks(parent,data,rng)
	var cars = [[Vector3(-22,0,-9),"car_stationwagon",0.1],[Vector3(23,0,9),"car_hatchback",-0.18],[Vector3(-39,0,26),"car_sedan",PI/2],[Vector3(8,0,-34),"car_police",PI/2],[Vector3(29,0,-11),"car_taxi",0.2]]
	var car_loot = [{"food":1,"cloth":1},{"water":1},{"metal":1,"rubber":1},{"ammo9":6,"bandage":1},{"rubber":1}]
	for i in range(cars.size()):
		var car = cars[i]
		City.model(parent,car[1],car[0],Vector3(1.8,1.5,3.6),car[2],Color(0.64,0.69,0.68))
		var car_sine = absf(sin(float(car[2])))
		var car_cosine = absf(cos(float(car[2])))
		data.obstacles.append({"pos":car[0],"size":Vector2(1.8 * car_cosine + 3.6 * car_sine,3.6 * car_cosine + 1.8 * car_sine)})
		var offset = Vector3(0,0,-2.4).rotated(Vector3.UP,float(car[2]))
		data.search_props.append({"id":"car-%d" % i,"label":"弃车后备箱","kind":"car","pos":car[0]+offset,"loot":car_loot[i]})
	for at in [Vector3(-9,0,-8),Vector3(9,0,-8),Vector3(-9,0,8),Vector3(9,0,8)]:
		cylinder(parent,at+Vector3(0,1.6,0),0.08,3.2,Color("3e4b42"))
		var lamp = box(parent,at+Vector3(0,3.25,0),Vector3(0.45,0.35,0.45),Color("ebc87c"))
		lamp.material_override = material(Color("ebc87c"),true)
		var light = OmniLight3D.new()
		parent.add_child(light)
		light.position = at + Vector3(0,3.1,0)
		light.light_color = Color("ffd296")
		light.light_energy = 0.8
		light.omni_range = 9
	_build_aftermath(parent,data,rng)
	for prop in data.search_props:
		_add_small_search(parent,data,prop)
	return data

static func _add_small_search(parent: Node3D, data: Dictionary, prop: Dictionary) -> void:
	# Choose a standing point beside the prop, clear of its own collision and surrounding buildings.
	var at: Vector3 = prop.pos
	var placed = false
	for offset in [Vector3.ZERO,Vector3(0.7,0,0),Vector3(-0.7,0,0),Vector3(0,0,0.7),Vector3(0,0,-0.7),Vector3(1.2,0,0),Vector3(-1.2,0,0)]:
		var candidate: Vector3 = prop.pos + offset
		if absf(candidate.x)>58 or absf(candidate.z)>54: continue
		var clear = true
		for obstacle in data.obstacles:
			if absf(candidate.x-obstacle.pos.x)<obstacle.size.x*0.5+0.52 and absf(candidate.z-obstacle.pos.z)<obstacle.size.y*0.5+0.52:
				clear = false
				break
		if clear:
			at = candidate
			placed = true
			break
	if not placed: return
	var marker = Node3D.new()
	parent.add_child(marker)
	marker.position = at
	var signal_ring = ring(marker,Vector3(0,0.14,0),0.50,Color("88c1b2"))
	var container: MeshInstance3D
	if prop.kind == "tree":
		container = box(marker,Vector3(0,0.17,0),Vector3(0.46,0.3,0.35),Color("89704d"))
		container.rotation.y = 0.26
	elif prop.kind == "debris":
		container = box(marker,Vector3(0,0.14,0),Vector3(0.52,0.25,0.35),Color("807965"))
		container.rotation.y = -0.27
	var site = prop.duplicate(true)
	site.pos = at
	site["marker"] = marker
	site["signal_ring"] = signal_ring
	site["container"] = container
	site["people"] = 0
	site["small"] = true
	site["search_time"] = 0.65 if prop.kind != "car" else 0.85
	data.small_sites.append(site)

static func _build_aftermath(parent: Node3D, data: Dictionary, rng: RandomNumberGenerator) -> void:
	# Damage follows the streets and tells a story, while leaving readable routes.
	for at in [Vector3(-19,0,-16),Vector3(24,0,15),Vector3(10,0,-27)]:
		var scorch=cylinder(parent,at+Vector3(0,0.12,0),2.3,0.018,Color("272c2a"))
		scorch.scale.z=0.62
		var wreck=Node3D.new();parent.add_child(wreck);wreck.position=at;wreck.rotation_degrees=Vector3(0,rng.randf_range(0,180),12)
		box(wreck,Vector3(0,0.45,0),Vector3(1.7,0.65,3.2),Color("3b3e39"))
		box(wreck,Vector3(0,0.94,0),Vector3(1.5,0.5,1.4),Color("272e2e"))
		for x in [-0.85,0.85]:
			for z in [-1,1]:cylinder(wreck,Vector3(x,0.3,z),0.32,0.18,Color("242b2b")).rotation.z=PI/2
		data.obstacles.append({"pos":at,"size":Vector2(3.5,3.5)})
		var smoke=CPUParticles3D.new();parent.add_child(smoke);smoke.position=at+Vector3(0,1.2,0)
		smoke.amount=12;smoke.lifetime=4.5;smoke.preprocess=3;smoke.direction=Vector3(0.3,1,0.1);smoke.spread=18
		smoke.gravity=Vector3(0,0.1,0);smoke.initial_velocity_min=0.3;smoke.initial_velocity_max=0.65;smoke.scale_amount_min=0.7;smoke.scale_amount_max=2.2
		var mesh=SphereMesh.new();mesh.radius=0.23;mesh.height=0.46;mesh.radial_segments=6;mesh.rings=3
		var mat=material(Color("3b4141")).duplicate();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color.a=0.32;mesh.material=mat;smoke.mesh=mesh
		var fade=Gradient.new();fade.set_color(0,Color(1,1,1,0.55));fade.set_color(1,Color(1,1,1,0));smoke.color_ramp=fade
	for i in range(32):
		var at=Vector3(rng.randf_range(-48,48),0.13,[-24,26][i%2]+rng.randf_range(-2.2,2.2))
		for j in range(3):
			var crack=box(parent,at+Vector3(j*0.4,0,j*0.12),Vector3(0.65,0.014,0.045),Color("252e2e"));crack.rotation.y=rng.randf_range(-0.7,0.7)
	# An abandoned evacuation checkpoint outside the compound.
	for at in [Vector3(-5,0,-30),Vector3(8,0,-30),Vector3(-8,0,31)]:
		var barricade=Node3D.new();parent.add_child(barricade);barricade.position=at
		box(barricade,Vector3(0,0.65,0),Vector3(2.4,0.85,0.35),Color("716a52"))
		for x in [-0.8,0,0.8]:
			var stripe=box(barricade,Vector3(x,0.65,0.2),Vector3(0.32,0.85,0.025),Color("333a35"));stripe.rotation.z=-0.35
		for x in [-0.9,0.9]:box(barricade,Vector3(x,0.2,0),Vector3(0.16,0.4,0.9),Color("4d5148"))
		data.obstacles.append({"pos":at,"size":Vector2(2.5,0.9),"soft":true})
		data.search_props.append({"id":"debris-%d-%d" % [int(at.x),int(at.z)],"label":"废弃路障杂物","kind":"debris","pos":at+Vector3(0.9,0,1.15),"loot":{"wood":2} if at.x<0 else {"wood":1}})
	for at in [Vector3(-11,0,-22),Vector3(6,0,-38),Vector3(-33,0,21)]:
		box(parent,at+Vector3(0,0.58,0),Vector3(0.9,1.15,0.08),Color("343f3b"))
		for i in range(3):box(parent,at+Vector3(0,0.9-i*0.22,0.055),Vector3(0.62 if i!=1 else 0.4,0.06,0.015),Color("b8aa84"))

static func _build_city_blocks(parent: Node3D, data: Dictionary, rng: RandomNumberGenerator) -> void:
	# Deep street fronts surround the playable routes, rather than a lone row
	# of identical boxes. Every substantial footprint also enters collision.
	var index = 0
	for x in [-58,-46,46,58]:
		for z in [-49,-36,-8,8,41,54]:
			var at = Vector3(x,0,z)
			var variants = ["building_A_withoutBase","building_B_withoutBase","building_C_withoutBase","building_D_withoutBase","building_E_withoutBase","building_F_withoutBase","building_G_withoutBase","building_H_withoutBase"]
			City.model(parent,variants[index % 8],at,Vector3(8,5.5 + float(index % 4) * 1.65,7),PI if x > 0 else 0.0,Color(0.54,0.60,0.63) if index % 2 else Color(0.64,0.61,0.56))
			box(parent,at + Vector3(0,0.01,0),Vector3(9.2,0.07,8.2),Color("71786e"))
			data.obstacles.append({"pos":at,"size":Vector2(8,7)})
			index += 1
	for z in [-55,45,57]:
		for x in [-8,7]:
			var at = Vector3(x,0,z)
			City.model(parent,"building_C_withoutBase" if x < 0 else "building_H_withoutBase",at,Vector3(8,7.5 if x < 0 else 5.5,7),0.0,Color(0.59,0.65,0.64))
			data.obstacles.append({"pos":at,"size":Vector2(8,7)})
	# Trees are branch-and-crown silhouettes with irregular foliage, not cones.
	for x in [-15.5,15.5,-39,39]:
		var tree_searches = 0
		for z in [-48,-35,-14,2,15,38,51]:
			var at = Vector3(x,0,z)
			if not _decor_clear(at,data,2.4): continue
			box(parent,at + Vector3(0,0.12,0),Vector3(2.4,0.24,2.4),Color("555c50"))
			box(parent,at + Vector3(0,0.25,0),Vector3(2.05,0.05,2.05),Color("414a39"))
			cylinder(parent,at + Vector3(0,1.4,0),0.14,2.8,Color("554e3e"))
			for offset in [Vector3(-0.4,2.6,0.2),Vector3(0.45,3.0,-0.15),Vector3(0.0,3.65,0.15)]:
				City.model(parent,"bush",at + offset,Vector3(2.0,1.7,1.8),rng.randf_range(0,TAU),Color(0.64,0.71,0.54))
			data.obstacles.append({"pos":at,"size":Vector2(0.45,0.45)})
			if tree_searches < 2 and z >= -35 and z <= 38:
				data.search_props.append({"id":"tree-%s-%d" % [str(x),z],"label":"树下遗落包裹","kind":"tree","pos":at+Vector3(0.95 if x<0 else -0.95,0,0.85),"loot":{"water":1} if tree_searches==0 else {"cloth":1,"food":1}})
				tree_searches += 1
	# Street furniture leaves both road lanes and all camp entrances usable.
	for x in [-27.1,17.1]:
		for z in [-48,-12,8,43]:
			var at = Vector3(x,0,z)
			City.model(parent,"streetlight",at,Vector3(0.9,5.4,0.7),PI if x < 0 else 0.0,Color(0.69,0.72,0.68))
			if z == -12 or z == 43:
				City.model(parent,"bench",at + Vector3(0,0,2.0),Vector3(1.7,0.95,0.7),PI/2)
				City.model(parent,"trash_A",at + Vector3(0,0,3.4),Vector3(0.5,0.8,0.5))
				data.obstacles.append({"pos":at + Vector3(0,0,2.0),"size":Vector2(0.7,1.7)})
				data.obstacles.append({"pos":at + Vector3(0,0,3.4),"size":Vector2(0.5,0.5)})
				data.search_props.append({"id":"bin-%s-%d" % [str(x),z],"label":"路边废物桶","kind":"bin","pos":at+Vector3(0.9 if x<0 else -0.9,0,3.4),"loot":{"wood":1} if z==-12 else {"cloth":1}})
	for at in [Vector3(-28,0,-18),Vector3(28,0,20),Vector3(17,0,-28)]:
		City.model(parent,"firehydrant",at,Vector3(0.5,0.85,0.5),0.0,Color(0.70,0.61,0.51))
	for at in [Vector3(-28,0,-28),Vector3(28,0,22),Vector3(18,0,-20)]:
		City.model(parent,"trafficlight_A",at,Vector3(0.7,4.7,0.8),0.0,Color(0.72,0.72,0.61))
	for i in range(100):
		var at = Vector3(rng.randf_range(-62,62),0,rng.randf_range(-58,58))
		if absf(absf(at.x)-22) < 6.7 or absf(at.z + 24) < 6.7 or absf(at.z-26) < 6.7: continue
		if not _decor_clear(at,data,2.7): continue
		if i % 4 == 0:
			var mound = cylinder(parent,at + Vector3(0,-0.03,0),rng.randf_range(1.2,2.8),0.22,Color("62644c"),0.8)
			mound.scale.z = 0.65
			City.model(parent,"bush",at,Vector3(1.5,0.8,1.4),rng.randf_range(0,TAU),Color(0.67,0.72,0.58))
		elif i % 4 == 1:
			City.model(parent,"trash_B",at,Vector3(0.7,0.34,0.6),rng.randf_range(0,TAU),Color(0.69,0.65,0.55))
		elif i % 4 == 2:
			City.model(parent,"box_B",at,Vector3(0.7,0.55,0.6),rng.randf_range(0,TAU),Color(0.65,0.64,0.56))
		else:
			var rubble = box(parent,at + Vector3(0,0.13,0),Vector3(0.7,0.26,0.5),Color("73766b"))
			rubble.rotation.y = rng.randf_range(0,TAU)
	# Sandbag-like barricades and supply stacks flank the inner paths.
	for at in [Vector3(-9,0,-5),Vector3(9,0,4)]:
		for layer in range(2):
			for i in range(3):
				var bag = box(parent,at + Vector3(float(i)*0.55,0.18 + float(layer)*0.28,float(layer)*0.07),Vector3(0.60,0.30,0.44),Color("8a876d"))
				bag.rotation.y = 0.08 if i % 2 else -0.07
	for at in [Vector3(-6,0,-5),Vector3(7,0,-5)]:
		City.model(parent,"box_A",at,Vector3(1.0,0.8,0.9),0.12,Color(0.73,0.69,0.55))
		City.model(parent,"box_B",at + Vector3(0.1,0.8,0),Vector3(0.7,0.6,0.7),-0.1,Color(0.74,0.72,0.64))

static func _decor_clear(at: Vector3, data: Dictionary, margin: float) -> bool:
	if absf(at.x) < 14 and absf(at.z) < 16: return false
	for p in data.pois:
		if at.distance_to(p.pos) < 5.0 + margin: return false
	for obstacle in data.obstacles:
		if absf(at.x - obstacle.pos.x) < obstacle.size.x * 0.5 + margin and absf(at.z - obstacle.pos.z) < obstacle.size.y * 0.5 + margin: return false
	return true

static func add_wall(parent: Node3D, data: Dictionary, at: Vector3, vertical: bool = false) -> void:
	var node = structure(parent,"wall",at)
	if vertical: node.rotation.y = PI / 2.0
	data.walls.append({"id":"wall","pos":at,"hp":300.0,"max_hp":300.0,"node":node,"initial":true,"open":false,"vertical":vertical,"turret":false,"level":1})
