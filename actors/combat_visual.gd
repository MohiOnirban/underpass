extends Node3D
## Renders the fighter's authoritative state on a skinned character with local +Z forward.

const MODELS := {
	"civilian": preload("res://actors/combat_art/civilian.glb"),
	"standard": preload("res://actors/combat_art/standard.glb"),
	"heavy": preload("res://actors/combat_art/heavy.glb"),
}

var _model: Node3D
var _player: AnimationPlayer
var _grip: BoneAttachment3D
var _grip_pose: Transform3D
var _belt: BoneAttachment3D
var _held: Node3D
var _stowed: Dictionary[String, Node3D] = {}
var _weapon := "hands"
var _staged_weapon := ""
var _action := "idle"
var _age := 0.0
var _duration := 0.0
var _playing := ""
var _wardrobe: Array[MeshInstance3D] = []


func setup(role: String) -> void:
	_model = MODELS.get(role, MODELS.civilian).instantiate() as Node3D
	add_child(_model)
	for piece: MeshInstance3D in _model.find_children("*","MeshInstance3D",true,false):
		# At a distance a belt clip occupies less than a pixel, but each shadowed
		# light would otherwise submit a draw. Retain the clothing/body silhouette.
		var detail := String(piece.name).to_lower()
		if detail.contains("zipper") or detail.contains("clip") or detail in ["eyebrows","eyelashes"]:
			piece.visibility_range_end = 6.5
			piece.visibility_range_end_margin = 0.75
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if role != "civilian": _wardrobe.append(piece)
	_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var rig := _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_grip = BoneAttachment3D.new()
	_grip.name = "RightGrip"
	_grip.bone_name = "hand_r"
	rig.add_child(_grip)
	var hand := rig.get_bone_global_rest(rig.find_bone("hand_r"))
	var index := rig.get_bone_global_rest(rig.find_bone("index_01_r")).origin
	var middle := rig.get_bone_global_rest(rig.find_bone("middle_01_r")).origin
	var pinky := rig.get_bone_global_rest(rig.find_bone("pinky_01_r")).origin
	var palm := (middle - hand.origin).normalized()
	var across := (index - pinky).normalized()
	var palm_normal := across.cross(palm).normalized()
	var forward := palm_normal.cross(across).normalized()
	var center := hand.origin + palm * 0.091 + palm_normal * 0.022
	_grip_pose = hand.affine_inverse() * Transform3D(Basis(forward, palm_normal, across), center)
	if role == "civilian":
		_belt = BoneAttachment3D.new()
		_belt.name = "EquipmentBelt"
		_belt.bone_name = "pelvis"
		rig.add_child(_belt)
	_play("idle", 0.0, 1.0)


func motion(speed: float, delta: float, local_direction: Vector3 = Vector3.ZERO) -> void:
	if _action != "idle":
		_age += delta
		if _staged_weapon != "" and _age >= _duration * 0.44:
			_apply_weapon(_staged_weapon)
			_staged_weapon = ""
		if _duration > 0.0 and _age >= _duration and _action not in ["guard", "down"]:
			_action = "idle"
	if _action in ["idle", "guard"]:
		var clip := "idle"
		if speed > 0.16:
			if local_direction.z < -0.40 and _player.has_animation("backstep"):
				clip = "backstep"
			elif absf(local_direction.x) > 0.80 and _player.has_animation("side_l"):
				clip = "side_l" if local_direction.x > 0 else "side_r"
			else:
				clip = "run" if speed > 3.25 and _action == "idle" else "walk"
		var baseline := 4.2 if clip == "run" else (1.88 if clip == "walk" else 1.22)
		var rate := 1.0 if clip == "idle" else clampf(speed / baseline, 0.33, 1.6)
		if _action == "guard":
			if _player.has_animation("guard_walk"):
				_play("guard" if clip == "idle" else "guard_" + clip, 0.11, rate)
		else:
			if clip == "idle" and _weapon != "hands" and _player.has_animation("idle_armed"):
				clip = "idle_armed"
			_play(clip, 0.13, rate)
	_player.advance(delta)


func perform(action: String, duration: float, local_direction: Vector3 = Vector3.ZERO) -> void:
	_staged_weapon = ""
	if action == "" or action == "idle":
		_action = "idle"
		return
	_action = action
	if action == "down":
		for piece in _wardrobe:
			piece.lod_bias = 0.38
			var part := String(piece.name).to_lower()
			if part != "base" and not part.begins_with("cloth"):
				piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_age = 0.0
	_duration = maxf(0.0, duration)
	var clip := action
	if action == "dodge":
		if absf(local_direction.x) > absf(local_direction.z):
			var side := "dodge_l" if local_direction.x > 0.0 else "dodge_r"
			if _player.has_animation(side):
				clip = side
		elif local_direction.z < -0.2 and _player.has_animation("dodge_back"):
			clip = "dodge_back"
	var armed := clip + "_" + _weapon
	if _player.has_animation(armed):
		clip = armed
	if not _player.has_animation(clip):
		_action = "idle"
		return
	var seconds := _player.get_animation(clip).length
	var playback := seconds / duration if duration > 0.001 else 1.0
	_play(clip, 0.07 if action in ["hit", "parry"] else 0.10, playback, true)


func equip(id: String) -> void:
	if _action in ["pickup", "equip"] and _duration > 0.0 and _age < _duration * 0.44:
		_staged_weapon = id
		return
	_apply_weapon(id)


func _apply_weapon(id: String) -> void:
	if id == _weapon:
		return
	if _belt and _weapon != "hands" and not _stowed.has(_weapon):
		_stowed[_weapon] = _make_stowed_weapon(_weapon)
	for stored_id: String in _stowed:
		_stowed[stored_id].visible = stored_id != id
	_weapon = id
	if is_instance_valid(_held):
		_held.hide()
		_held.queue_free()
		_held = null
	if id not in ["baton", "knife"]:
		return
	_held = weapon_mesh(id)
	_grip.add_child(_held)
	_held.transform = _grip_pose


func _make_stowed_weapon(id: String) -> Node3D:
	var weapon := weapon_mesh(id)
	_belt.add_child(weapon)
	if id == "knife":
		var leather := _material(Color(0.105, 0.092, 0.072), 0.0, 0.89)
		_rod(weapon, 0.028, 0.021, 0.05, 0.247, leather).scale.z = 0.53
		weapon.position = Vector3(-0.205, -0.02, -0.045)
		weapon.rotation = Vector3(1.42, -0.11, -0.19)
	else:
		weapon.position = Vector3(-0.182, 0.016, -0.139)
		weapon.rotation = Vector3(1.58, 0.41, 0.04)
	return weapon


func _play(clip: String, blend: float, speed: float, restart := false) -> void:
	var animation := _player.get_animation(clip)
	if clip in ["idle", "idle_armed", "walk", "run", "backstep", "side_l", "side_r"] or clip.begins_with("guard_"):
		animation.loop_mode = Animation.LOOP_LINEAR
	if clip != _playing or restart:
		if restart and clip == _playing:
			_player.seek(0.0)
		_player.play(clip, blend)
		_playing = clip
	_player.speed_scale = speed


static func weapon_mesh(id: String) -> Node3D:
	var prop := Node3D.new()
	prop.name = "UtilityKnife" if id == "knife" else "WornBaton"
	var steel := _material(Color(0.31, 0.33, 0.34), 0.74, 0.43)
	var guard := _material(Color(0.14, 0.15, 0.14), 0.50, 0.53)
	var handle := _material(Color(0.10, 0.086, 0.062), 0.06, 0.88)
	if id == "knife":
		_rod(prop, 0.018, 0.016, -0.064, 0.062, handle).scale.x = 0.78
		for line: int in range(9):
			var z := -0.054 + float(line) * 0.012
			_rod(prop, 0.0182, 0.017, z, z + 0.003, guard).scale.x = 0.80
		_rod(prop, 0.027, 0.026, 0.060, 0.072, guard).scale.x = 0.58
		_rod(prop, 0.017, 0.017, -0.070, -0.062, guard).scale.x = 0.82
		var blade := MeshInstance3D.new()
		blade.name = "Beveled steel"
		blade.mesh = _knife_profile()
		blade.material_override = steel
		prop.add_child(blade)
	elif id == "baton":
		_rod(prop, 0.021, 0.017, -0.075, 0.46, steel)
		_rod(prop, 0.023, 0.022, -0.078, 0.079, handle)
		for line: int in range(8):
			var z := -0.068 + float(line) * 0.019
			_rod(prop, 0.024, 0.024, z, z + 0.006, handle)
		_rod(prop, 0.026, 0.026, -0.081, -0.069, guard)
		_rod(prop, 0.024, 0.024, 0.070, 0.087, guard)
		_rod(prop, 0.022, 0.021, 0.447, 0.464, guard)
	return prop


static func _material(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = rough
	return material


static func _rod(parent: Node3D, near: float, far: float, start: float, end: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = end - start
	mesh.top_radius = far
	mesh.bottom_radius = near
	mesh.radial_segments = 12
	mesh.rings = 0
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position.z = (start + end) * 0.5
	part.rotation.x = PI * 0.5
	part.material_override = material
	parent.add_child(part)
	return part


static func _knife_profile() -> ArrayMesh:
	var vertices: Array[Vector3] = [
		Vector3(-0.020, 0.0, 0.066), Vector3(0.020, 0.0, 0.066),
		Vector3(0.018, 0.0, 0.176), Vector3(-0.010, 0.0, 0.225),
		Vector3(-0.020, 0.0, 0.190), Vector3(-0.004, 0.006, 0.117),
		Vector3(-0.004, -0.006, 0.117),
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for index: int in range(5):
		var next := (index + 1) % 5
		for vertex: int in [index, next, 5, next, index, 6]:
			surface.add_vertex(vertices[vertex])
	surface.generate_normals()
	return surface.commit()
