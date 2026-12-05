extends "combat_route.gd"
## Skin the imported footwear on the CPU so a headless run can measure the visible soles.

var rig: Skeleton3D
var vertices: PackedVector3Array
var joints: PackedInt32Array
var weights: PackedFloat32Array
var influence_offsets := PackedInt32Array()
var vertex_sides := PackedByteArray()
var bones := PackedInt32Array()
var binds: Array[Transform3D] = []
var trace: FileAccess
var minima := {}
var samples := {}
var below_ticks := {}
var longest_below := {}

func _prepare_footwear() -> void:
	rig = player.find_children("*", "Skeleton3D", true, false)[0]
	var boots := player.find_child("Cloth_boots", true, false) as MeshInstance3D
	check(boots != null and boots.mesh != null and boots.skin != null, "Locate skinned gameplay footwear")
	if failed: return
	for surface in boots.mesh.get_surface_count():
		var arrays := boots.mesh.surface_get_arrays(surface)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var influences: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		check(not positions.is_empty() and indices.size() == influences.size() and
			indices.size() in [4 * positions.size(), 8 * positions.size()],
			"Every boot surface has complete skinning data")
		if failed: return
		var stride := indices.size() / positions.size()
		for vertex in positions.size():
			influence_offsets.append(joints.size() + vertex * stride)
		vertices.append_array(positions)
		joints.append_array(indices)
		weights.append_array(influences)
	influence_offsets.append(joints.size())
	print("FOOTWEAR sampled_vertices=", vertices.size(), " surfaces=", boots.mesh.get_surface_count())
	var left := rig.get_bone_global_rest(rig.find_bone("foot_l")).origin
	var right := rig.get_bone_global_rest(rig.find_bone("foot_r")).origin
	for vertex in vertices:
		vertex_sides.append(int(vertex.distance_squared_to(left) > vertex.distance_squared_to(right)))
	for i in boots.skin.get_bind_count():
		var bone := boots.skin.get_bind_bone(i)
		if not boots.skin.get_bind_name(i).is_empty():
			bone = rig.find_bone(boots.skin.get_bind_name(i))
		bones.append(bone)
		binds.append(boots.skin.get_bind_pose(i))
	check(not bones.has(-1) and not vertices.is_empty(), "The visible boot geometry and its complete skin bind to the rig")
	trace = FileAccess.open(OS.get_environment("UNDERPASS_DATA_DIR").path_join("pickup-clearance.csv"), FileAccess.WRITE)
	trace.store_line("tick,time,item,phase,left_sole,right_sole,left_toe,right_toe,left_knee,right_knee")

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if failed or not is_instance_valid(player) or game.state != "play" or player.action != "pickup" or player._duration <= 0.0: return
	if not is_instance_valid(rig): _prepare_footwear()
	if failed: return
	if failed: return
	var floor_y := PackedFloat32Array()
	for side in ["l","r"]:
		var toe := rig.to_global(rig.get_bone_global_pose(rig.find_bone("ball_" + side)).origin)
		var top := Vector3(toe.x, player.global_position.y + 1.1, toe.z)
		var ray := PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 2.0, 1)
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			check(false, "There is a physical floor under each reaching foot")
			return
		floor_y.append(hit.position.y)
	var matrices: Array[Transform3D] = []
	for i in bones.size():
		matrices.append(rig.get_bone_global_pose(bones[i]) * binds[i])
	var clearances := PackedFloat32Array([INF, INF])
	for i in vertices.size():
		var position := Vector3.ZERO
		for influence in range(influence_offsets[i], influence_offsets[i + 1]):
			var weight := weights[influence]
			if weight > 0.00001:
				position += (matrices[joints[influence]] * vertices[i]) * weight
		var side := vertex_sides[i]
		clearances[side] = minf(clearances[side], rig.to_global(position).y - floor_y[side])
	for name_ in ["ball_l","ball_r","calf_l","calf_r"]:
		var point := rig.to_global(rig.get_bone_global_pose(rig.find_bone(name_)).origin)
		clearances.append(point.y - floor_y[int(name_.ends_with("_r"))])
	var kind: String = player.handling_weapon()
	var phase: float = player._phase_elapsed / player._duration
	var row := PackedStringArray([Engine.get_physics_frames(),game.elapsed,kind,phase])
	for value in clearances: row.append(str(value))
	trace.store_csv_line(row)
	if not minima.has(kind): minima[kind] = clearances.duplicate()
	for i in clearances.size(): minima[kind][i] = minf(minima[kind][i], clearances[i])
	samples[kind] = 1 + int(samples.get(kind,0))
	below_ticks[kind] = 1 + int(below_ticks.get(kind,0)) if minf(clearances[0],clearances[1]) < -0.025 else 0
	longest_below[kind] = maxi(int(longest_below.get(kind,0)),below_ticks[kind])

func challenge() -> void:
	await super.challenge()
	if failed: return
	await wait_for_idle()
	if failed: return
	if trace: trace.flush()
	for kind in (["knife"] if route == "edge-pickup" else ["knife","baton"]):
		check(samples.get(kind,0) >= 30, "Sample the full " + kind + " reach")
		if failed: return
		var values: PackedFloat32Array = minima[kind]
		print("FLOOR_CLEARANCE %s samples=%d min_m[soles,toes,knees]=%s longest_sole_below_25mm_ticks=%d" % [kind,samples[kind],values,longest_below[kind]])
		check(minf(values[4],values[5]) >= -0.015, "Knees stay above the tile during the " + kind + " pickup")
		check(minf(values[0],values[1]) >= -0.045 and longest_below[kind] <= 2, "Boots keep clear of the tile through the " + kind + " pickup")
