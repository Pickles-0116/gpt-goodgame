extends RefCounted

const City = preload("res://scripts/city_visuals.gd")
static var actor_scene: PackedScene
static var tinted_materials: Dictionary = {}
static var accessory_materials: Dictionary = {}
static var contact_shadow_mesh: CylinderMesh
static var contact_shadow_material: StandardMaterial3D
const CROWD_ANIMATION_INTERVAL = 1.0 / 12.0

static func create(parent: Node3D, color: Color, kind: String) -> Node3D:
	var root = Node3D.new()
	root.set_meta("is_actor", true)
	root.set_meta("anim_phase", randf() * TAU)
	root.set_meta("manual_animation", kind != "player")
	root.set_meta("animation_elapsed", randf() * CROWD_ANIMATION_INTERVAL)
	parent.add_child(root)
	if actor_scene == null: actor_scene = load("res://assets/characters/Rogue.glb") as PackedScene
	if actor_scene:
		var person: Node3D = actor_scene.instantiate()
		root.add_child(person)
		for mesh in person.find_children("*", "MeshInstance3D", true, false):
			var lower = mesh.name.to_lower()
			if kind == "zombie":
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if "knife" in lower or "crossbow" in lower or "quiver" in lower or "sword" in lower or "cape" in lower or "throwable" in lower:
				mesh.hide()
		var bounds = City.bounds_of(person)
		var factor = 1.84 / maxf(bounds.size.y, 0.1)
		person.scale = Vector3.ONE * factor
		person.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
		person.rotation.y = PI
		root.set_meta("visual", person)
		for node in person.find_children("*", "AnimationPlayer", true, false):
			root.set_meta("animation_player", node)
			if kind != "player":
				node.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			var names: PackedStringArray = node.get_animation_list()
			for animation_name in names:
				var lower = animation_name.to_lower()
				if "walk" in lower or "run" in lower:
					root.set_meta("walk_animation", animation_name)
				if "idle" in lower: root.set_meta("idle_animation", animation_name)
			if names.has("Walking_A"): root.set_meta("walk_animation", "Walking_A")
			if names.has("Idle"): root.set_meta("idle_animation", "Idle")
		for mesh in person.find_children("*", "MeshInstance3D", true, false):
			var lower = mesh.name.to_lower()
			if "knife" in lower or "crossbow" in lower or "quiver" in lower or "sword" in lower or "cape" in lower or "throwable" in lower:
				mesh.hide()
			if kind in ["zombie","brute","raider"]:
				for i in range(mesh.mesh.get_surface_count()):
					var original = mesh.get_active_material(i)
					if original is StandardMaterial3D:
						var key = str(original.get_instance_id()) + str(color)
						if not tinted_materials.has(key):
							var mat = original.duplicate() as StandardMaterial3D
							mat.albedo_color = color.darkened(0.2)
							tinted_materials[key] = mat
						mesh.set_surface_override_material(i, tinted_materials[key])
	if kind in ["player","guard","raider"]:
		_piece(root,Vector3(0,1.05,-0.23),Vector3(0.44,0.5,0.22),Color("394b46"))
		var gun=Node3D.new();root.add_child(gun);root.set_meta("gun",gun)
		_piece(gun,Vector3(0.24,1.10,0.33),Vector3(0.14,0.16,0.54),Color("263337"))
		_piece(gun,Vector3(0.24,1.12,0.72),Vector3(0.055,0.055,0.26),Color("171e22"))
		_piece(gun,Vector3(0.24,1.12,0.56),Vector3(0.12,0.12,0.23),Color("54594c"))
		_piece(gun,Vector3(0.24,1.02,0.02),Vector3(0.12,0.16,0.24),Color("54594c"))
		_piece(gun,Vector3(0.24,0.96,0.33),Vector3(0.09,0.22,0.12),Color("303c3c"))
		_piece(gun,Vector3(0.24,1.22,0.30),Vector3(0.065,0.065,0.13),Color("172326"))
		var crowbar=Node3D.new();root.add_child(crowbar);root.set_meta("crowbar",crowbar);crowbar.hide()
		_piece(crowbar,Vector3(0.32,0.95,0.48),Vector3(0.065,0.065,0.95),Color("ac684c"))
		_piece(crowbar,Vector3(0.32,1.05,0.91),Vector3(0.065,0.25,0.065),Color("bdc3b4"))
		_piece(crowbar,Vector3(0.32,1.15,0.84),Vector3(0.065,0.065,0.2),Color("bdc3b4"))
		_piece(root,Vector3(0,1.22,0.20),Vector3(0.32,0.30,0.08),Color("435c5d") if kind == "player" else Color("6e7153"))
	if kind == "zombie": _add_contact_shadow(root)
	if kind == "brute": root.scale = Vector3.ONE * 1.4
	animate(root, false, 0.0)
	return root

static func equip(root: Node3D, id: String) -> void:
	if not root.has_meta("gun"):return
	var gun:Node3D=root.get_meta("gun");var crowbar:Node3D=root.get_meta("crowbar")
	gun.visible=id!="melee";crowbar.visible=id=="melee"
	gun.scale.z=0.55 if id=="pistol" else 0.85 if id=="smg" else 1.15

static func _add_contact_shadow(parent: Node3D) -> void:
	if contact_shadow_mesh == null:
		contact_shadow_mesh = CylinderMesh.new()
		contact_shadow_mesh.top_radius = 0.35
		contact_shadow_mesh.bottom_radius = 0.35
		contact_shadow_mesh.height = 0.01
		contact_shadow_mesh.radial_segments = 14
		contact_shadow_mesh.rings = 1
		contact_shadow_mesh.cap_bottom = false
		contact_shadow_material = StandardMaterial3D.new()
		contact_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		contact_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		contact_shadow_material.albedo_color = Color(0.0,0.0,0.0,0.22)
	var shadow = MeshInstance3D.new()
	shadow.mesh = contact_shadow_mesh
	shadow.material_override = contact_shadow_material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shadow)
	shadow.position.y = 0.025

static func _piece(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	var key = str(color)
	if not accessory_materials.has(key):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		accessory_materials[key] = mat
	mesh.material_override = accessory_materials[key]
	parent.add_child(mesh)
	mesh.position = at

static func animate(root: Node3D, moving: bool, delta: float) -> void:
	if not is_instance_valid(root): return
	if root.has_meta("animation_player"):
		var player = root.get_meta("animation_player") as AnimationPlayer
		var key = "walk_animation" if moving else "idle_animation"
		if root.has_meta(key):
			var clip: String = root.get_meta(key)
			var manual: bool = root.get_meta("manual_animation", false)
			if player.current_animation != clip or not player.is_playing():
				player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				# Frozen idle poses cannot finish a blend on later frames.
				player.play(clip, 0.0 if manual else 0.16)
				if manual: player.advance(0.0)
			if manual and moving:
				var elapsed: float = float(root.get_meta("animation_elapsed", 0.0)) + delta
				if elapsed >= CROWD_ANIMATION_INTERVAL:
					player.advance(elapsed)
					elapsed = 0.0
				root.set_meta("animation_elapsed", elapsed)
			return
	var phase: float = float(root.get_meta("anim_phase", 0.0)) + delta * (9.0 if moving else 1.7)
	root.set_meta("anim_phase", phase)
	if root.has_meta("visual"):
		var visual = root.get_meta("visual") as Node3D
		visual.position.y = absf(sin(phase)) * 0.055 if moving else 0.0
