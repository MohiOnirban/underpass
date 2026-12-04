extends RefCounted
## Submit repeated static fittings in local batches. The material sees the original shape coordinates.
static func batch(region: Node3D, changing_lenses: Array[MeshInstance3D]) -> void:
	var groups := {}
	for child in region.get_children():
		var fitting := child as MeshInstance3D
		if fitting == null or fitting in changing_lenses or fitting.material_override == null: continue
		var mesh := fitting.mesh
		var profile := ""
		if mesh is BoxMesh:
			profile = "b" + str(mesh.size)
		elif mesh is CylinderMesh:
			profile = "c/%f/%f/%f/%d/%d" % [mesh.top_radius,mesh.bottom_radius,mesh.height,mesh.radial_segments,mesh.rings]
		else: continue
		var sector := Vector3i((fitting.position / 9.0).floor())
		var key := "%s/%s/%d/%d" % [sector,profile,fitting.material_override.get_instance_id(),fitting.cast_shadow]
		if not groups.has(key): groups[key] = []
		groups[key].append(fitting)
	for group: Array in groups.values():
		if group.size() < 4: continue
		var first := group[0] as MeshInstance3D
		var batch_node := MultiMeshInstance3D.new()
		batch_node.material_override = first.material_override
		batch_node.cast_shadow = first.cast_shadow
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = first.mesh
		instances.instance_count = group.size()
		for i in group.size():
			var piece := group[i] as MeshInstance3D
			instances.set_instance_transform(i,piece.transform)
			region.remove_child(piece)
			piece.free()
		batch_node.multimesh = instances
		region.add_child(batch_node)
