extends RefCounted

var _resources: Dictionary = {}
var _bounds: Dictionary = {}
var _parts: Dictionary = {}
var _styled: Dictionary = {}


func _scene(key: String) -> PackedScene:
	if not _resources.has(key):
		_resources[key] = load("res://world/assets/%s.glb" % key)
	return _resources[key]


func measure(key: String) -> AABB:
	if not _bounds.has(key):
		var temporary := _scene(key).instantiate() as Node3D
		var parts: Array = []
		_collect(temporary, Transform3D.IDENTITY, parts)
		var box: AABB = parts[0][1] * parts[0][0].get_aabb()
		for part in parts:
			var part_transform: Transform3D = part[1]
			box = box.merge(part_transform * part[0].get_aabb())
		_bounds[key] = box
		_parts[key] = parts
		temporary.free()
	return _bounds[key]


func _collect(node: Node, inherited: Transform3D, parts: Array) -> void:
	var transform := inherited
	if node is Node3D:
		transform *= (node as Node3D).transform
	# The adventurer backpack's bind-pose box extends below the boots.
	if node is MeshInstance3D and (node as MeshInstance3D).mesh and node.name != "Backpack":
		parts.append([(node as MeshInstance3D).mesh, transform])
	for child in node.get_children():
		_collect(child, transform, parts)


func _placement(key: String, at: Vector3, size: Vector3, yaw: float, fit: bool) -> Transform3D:
	var box := measure(key)
	var raw := box.size.max(Vector3.ONE * 0.00001)
	var rotation := Basis(Vector3.UP, yaw)
	var turned := Transform3D(rotation, Vector3.ZERO) * AABB(-raw * 0.5, raw)
	var factor := size / raw
	if fit:
		factor = Vector3.ONE * minf(size.x / turned.size.x, minf(size.y / raw.y, size.z / turned.size.z))
	var center := box.get_center()
	center.y = box.position.y
	var basis := rotation * Basis.from_scale(factor)
	return Transform3D(basis, at - basis * center)


func place(parent: Node3D, key: String, at: Vector3, size: Vector3, yaw := 0.0, fit := true) -> Node3D:
	var item := Node3D.new()
	parent.add_child(item)
	item.position = at
	var model := _scene(key).instantiate() as Node3D
	model.transform = _placement(key, Vector3.ZERO, size, yaw, fit) * model.transform
	item.add_child(model)
	return item


func actor(parent: Node3D, key: String, at: Vector3, height: float, yaw := 0.0) -> Node3D:
	return place(parent, key, at, Vector3(100, height, 100), yaw)


func tint(item: Node3D, color: Color, glow := 0.0) -> void:
	for child in item.find_children("*", "MeshInstance3D", true, false):
		var shape := child as MeshInstance3D
		if not shape.mesh:
			continue
		for i in shape.mesh.get_surface_count():
			var base := shape.mesh.surface_get_material(i) as BaseMaterial3D
			if not base:
				continue
			var key := "%d:%s:%s" % [base.get_instance_id(), color.to_html(), glow]
			if not _styled.has(key):
				var material := base.duplicate() as BaseMaterial3D
				material.albedo_color *= color
				material.roughness = 0.98
				material.metallic = 0.0
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				if glow > 0.0:
					material.emission_enabled = true
					material.emission = color
					material.emission_energy_multiplier = glow
				_styled[key] = material
			shape.set_surface_override_material(i, _styled[key])


func tiles(parent: Node3D, key: String, placements: Array, color: Color, replace_color := false,
		override: Material = null, capture_transforms := false) -> void:
	measure(key)
	for part in _parts[key]:
		var mesh: Mesh = part[0]
		var part_transform: Transform3D = part[1]
		if override == null:
			mesh = mesh.duplicate() as Mesh
			for surface in mesh.get_surface_count():
				var original := mesh.surface_get_material(surface) as BaseMaterial3D
				if original:
					var material := original.duplicate() as BaseMaterial3D
					if replace_color:
						material.albedo_texture = null
						material.albedo_color = color
					else:
						material.albedo_color *= color
					material.roughness = 0.95
					material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
					mesh.surface_set_material(surface, material)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = placements.size()
		var transforms: Array[Transform3D] = []
		for i in placements.size():
			var row: Array = placements[i]
			var transform := _placement(key, row[0], row[1], row[2], false) * part_transform
			batch.set_instance_transform(i, transform)
			if capture_transforms:
				transforms.append(transform)
		var item := MultiMeshInstance3D.new()
		item.multimesh = batch
		if capture_transforms:
			item.set_meta("transforms", transforms)
		item.material_override = override
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(item)
