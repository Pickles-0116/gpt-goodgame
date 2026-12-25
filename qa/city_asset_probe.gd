extends SceneTree

func _init() -> void:
	for filename in DirAccess.get_files_at("res://assets/city"):
		if not filename.ends_with(".gltf"): continue
		var scene = load("res://assets/city/" + filename) as PackedScene
		if scene == null: continue
		var node = scene.instantiate()
		root.add_child(node)
		var bounds = bounds_of(node)
		print(filename, " bounds=", bounds)
		node.queue_free()
	quit()

func bounds_of(node: Node3D) -> AABB:
	var result = AABB()
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var aabb = child.global_transform * child.get_aabb()
		result = aabb if result.size == Vector3.ZERO else result.merge(aabb)
	return result
