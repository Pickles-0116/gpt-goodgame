extends RefCounted

static var scenes: Dictionary = {}
static var materials: Dictionary = {}
const AGED=preload("res://shaders/aged_city.gdshader")

static func model(parent: Node3D, asset: String, at: Vector3, size: Vector3, angle: float = 0.0, tint: Color = Color(0.70,0.73,0.74)) -> Node3D:
	var path = "res://assets/city/" + asset + ".gltf"
	if not scenes.has(path): scenes[path] = load(path)
	if scenes[path] == null: return Node3D.new()
	var holder = Node3D.new()
	parent.add_child(holder)
	holder.position = at
	holder.rotation.y = angle
	var instance: Node3D = scenes[path].instantiate()
	holder.add_child(instance)
	var bounds = bounds_of(instance)
	if bounds.size.x > 0.001 and bounds.size.y > 0.001 and bounds.size.z > 0.001:
		var factor = Vector3(size.x / bounds.size.x, size.y / bounds.size.y, size.z / bounds.size.z)
		instance.scale = factor
		instance.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	for mesh in instance.find_children("*", "MeshInstance3D", true, false):
		for i in range(mesh.mesh.get_surface_count()):
			var original = mesh.get_active_material(i)
			if original == null or not original is StandardMaterial3D: continue
			var key = str(original.get_instance_id()) + str(tint)
			if not materials.has(key):
				var mat = ShaderMaterial.new()
				mat.shader=AGED
				mat.set_shader_parameter("tint",original.albedo_color*tint)
				mat.set_shader_parameter("textured",original.albedo_texture!=null)
				if original.albedo_texture!=null:mat.set_shader_parameter("palette",original.albedo_texture)
				materials[key] = mat
			mesh.set_surface_override_material(i, materials[key])
	return holder

static func bounds_of(node: Node3D) -> AABB:
	return _bounds(node, Transform3D.IDENTITY)

static func _bounds(node: Node3D, transform: Transform3D) -> AABB:
	var result = AABB()
	var current = transform * node.transform
	if node is MeshInstance3D and node.visible:
		result = current * node.get_aabb()
	for child in node.get_children():
		if not child is Node3D: continue
		var child_bounds = _bounds(child, current)
		if child_bounds.size == Vector3.ZERO: continue
		result = child_bounds if result.size == Vector3.ZERO else result.merge(child_bounds)
	return result
