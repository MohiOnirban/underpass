extends "strafe_study.gd"
## Preserve the input replay and skin every boot material surface for the sole trace.

var boot_trace: FileAccess
var surfaces: Array = []
var joint_ids := PackedInt32Array()
var inverse_binds: Array[Transform3D] = []
var floor_height: float

func _prepare_boots() -> bool:
	var boot := player.find_child("Cloth_boots", true, false) as MeshInstance3D
	if not is_instance_valid(boot) or boot.mesh == null or boot.skin == null:
		return false
	for index in boot.skin.get_bind_count():
		var joint_name := boot.skin.get_bind_name(index)
		var joint := boot.skin.get_bind_bone(index) if joint_name.is_empty() else rig.find_bone(joint_name)
		if joint < 0:
			return false
		joint_ids.append(joint)
		inverse_binds.append(boot.skin.get_bind_pose(index))
	for index in boot.mesh.get_surface_count():
		var arrays := boot.mesh.surface_get_arrays(index)
		if not arrays[Mesh.ARRAY_VERTEX].is_empty():
			surfaces.append(arrays)
	var start: Vector3 = player.global_position + Vector3.UP * 0.9
	var ray := PhysicsRayQueryParameters3D.create(start, start - Vector3.UP * 2.0, 1)
	var contact: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	if contact.is_empty() or surfaces.is_empty():
		return false
	floor_height = contact.position.y
	var folder := OS.get_environment("UNDERPASS_DATA_DIR")
	boot_trace = FileAccess.open(folder.path_join("strafe-soles.csv"), FileAccess.WRITE)
	if boot_trace == null:
		return false
	boot_trace.store_line("tick,segment,clip,phase,minimum_sole")
	return true

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if failed or segment.is_empty():
		return
	if not boot_trace and not _prepare_boots():
		check(false, "The footwear can be skinned on the physical floor")
		return
	var matrices: Array[Transform3D] = []
	for index in joint_ids.size():
		matrices.append(rig.get_bone_global_pose(joint_ids[index]) * inverse_binds[index])
	var minimum := INF
	for surface in surfaces:
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var joints: PackedInt32Array = surface[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
		var stride := joints.size() / vertices.size()
		for index in vertices.size():
			var position := Vector3.ZERO
			for weight_index in stride:
				var influence := index * stride + weight_index
				var weight := weights[influence]
				if weight > 0.00001:
					position += (matrices[joints[influence]] * vertices[index]) * weight
			minimum = minf(minimum, rig.to_global(position).y - floor_height)
	boot_trace.store_csv_line(PackedStringArray([tick - 1, segment, visual._playing, visual._gait_phase, minimum]))
