extends RefCounted
## Existing head morphs carry gaze, breath and the brief protective blink at impact.
## The physics controller still owns every decision about sight and contact.

const SHAPES := [&"blink_left",&"blink_right",&"mouth_open",&"mouth_press",&"brow_tense",&"look_left",&"look_right",&"look_down",&"look_up"]
var _meshes: Array[MeshInstance3D] = []
var _indices: Array[PackedInt32Array] = []
var _actor: CharacterBody3D
var _civilian := false
var _clock := 0.0
var _next_blink := 0.0
var _until_pose := 0.0
var _until_gaze := 0.0
var _attention := Vector2.ZERO
var _look := Vector2.ZERO
var _brow := 0.0
var _mouth := 0.0
var _jaw := 0.0
var _flinch := 0.0
var _previous := ""
static var _hair_finishes: Dictionary = {}

func bind(model: Node3D, body: CharacterBody3D, role: String) -> void:
	_actor = body
	_civilian = role == "civilian"
	_clock = fposmod(body.position.z*0.47 + body.position.x*1.77,2.8)
	_next_blink = _clock+1.8+fposmod(body.position.x,1.0)
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if String(mesh.name).begins_with("Hair_"):
			_finish_hair(mesh)
		if mesh.get_blend_shape_count() == 0: continue
		var indices := PackedInt32Array()
		for shape in SHAPES: indices.append(mesh.find_blend_shape_by_name(shape))
		_indices.append(indices)
		_meshes.append(mesh)

func _finish_hair(mesh: MeshInstance3D) -> void:
	var source := mesh.get_active_material(0) as StandardMaterial3D
	if source == null: return
	var id := source.get_instance_id()
	if not _hair_finishes.has(id):
		var finish := source.duplicate() as StandardMaterial3D
		finish.roughness = 0.63
		finish.anisotropy_enabled = true
		finish.anisotropy = 0.40
		finish.albedo_color = finish.albedo_color.lightened(0.045)
		finish.alpha_scissor_threshold = 0.29
		_hair_finishes[id] = finish
	mesh.set_surface_override_material(0,_hair_finishes[id])

func advance(delta: float, action: String, pace: float) -> void:
	_clock += delta
	_until_pose -= delta
	if action == "hit" and action != _previous: _flinch = 1.0
	_previous = action
	if _until_pose > 0.0: return
	var elapsed := 1.0/30.0 - _until_pose
	_until_pose = 1.0/30.0
	var camera := _actor.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(_actor.global_position) > 105.0: return
	_until_gaze -= elapsed
	if _until_gaze <= 0.0:
		_until_gaze = 0.16
		_attention = _find_attention(action)
	_look = _look.lerp(_attention,1.0-exp(-14.0*elapsed))
	if _clock > _next_blink+0.17:
		_next_blink = _clock+2.7+1.4*absf(sin(_clock*1.3))
	var blink := sin(clampf((_clock-_next_blink)/0.17,0.0,1.0)*PI)
	var striking := action in ["light","light2","heavy","counter","parry"]
	var strain := clampf((70.0-float(_actor.get("stamina")))/60.0,0,1)
	var exertion := maxf(strain,smoothstep(2.0,4.8,pace))
	_flinch = maxf(0.0,_flinch-elapsed*3.7)
	var closed := maxf(blink,0.82*_flinch)
	var tired := 0.04+exertion*(0.19+0.06*sin(_clock*6.2))
	var focused := 0.48 if striking or action == "guard" else 0.15
	_mouth = lerpf(_mouth,0.42 if action == "hit" else tired,1.0-exp(-elapsed*11.0))
	_jaw = lerpf(_jaw,0.38 if striking else 0.04,1.0-exp(-elapsed*12.0))
	_brow = lerpf(_brow,maxf(focused,_flinch*0.68),1.0-exp(-elapsed*8.0))
	if action == "down": closed = maxf(0.84,closed)
	var weights := [closed,closed*0.97,_mouth,_jaw,_brow,maxf(0,_look.x),maxf(0,-_look.x),maxf(0,-_look.y),maxf(0,_look.y)]
	for i in _meshes.size():
		for n in SHAPES.size():
			var index := _indices[i][n]
			if index >= 0: _meshes[i].set_blend_shape_value(index,weights[n])

func _find_attention(action: String) -> Vector2:
	if action == "pickup": return Vector2(0.10,-0.68)
	if action == "down": return Vector2.ZERO
	var target: Node3D
	if _civilian:
		var nearest := 20.0
		for rival in _actor.get_tree().get_nodes_in_group("combat_enemy"):
			if rival.hp <= 0: continue
			var gap: Vector3 = rival.global_position-_actor.global_position
			var distance := gap.length_squared()
			if distance < nearest and _actor.global_basis.z.dot(gap) > 0.0:
				target = rival
				nearest = distance
	else:
		target = _actor.get("player")
	if not is_instance_valid(target): return Vector2.ZERO
	var local := _actor.to_local(target.global_position+Vector3.UP*1.53)-Vector3.UP*1.58
	if local.z <= 0.0: return Vector2.ZERO
	return Vector2(clampf(local.x/maxf(local.z,0.45),-0.56,0.56),clampf(local.y/maxf(local.z,0.45),-0.46,0.46))
