extends Node3D
## Camera-local equipment visuals. The world lamp and interaction rays stay on Player.

const FLASHLIGHT = preload("res://gameplay/art/flashlight.glb")
const TORCH_GRIP_RIGHT = preload("res://gameplay/art/torch_grip_right.glb")
const TORCH_GRIP_LEFT = preload("res://gameplay/art/torch_grip_left.glb")
const SIDEARM = preload("res://gameplay/art/sidearm.glb")
const SIDEARM_GRIP = preload("res://gameplay/art/sidearm_grip.glb")
const REACH = preload("res://gameplay/art/reach.glb")
const EQUIPMENT_LAYER := 1 << 19
const RIGHT_TORCH_REST := Vector3(0.235, -0.205, -0.39)
const LEFT_TORCH_REST := Vector3(-0.229, -0.239, -0.42)
const SIDEARM_REST := Vector3(0.205, -0.185, -0.43)
const MUZZLE_POSITION := Vector3(0, 0.026, -0.133)
const SHOT_DURATION := 0.25
const FLASH_DURATION := 0.048
const REACH_DURATION := 0.44
const CELL_DURATION := 0.70

var _right_torch: Node3D
var _left_torch: Node3D
var _sidearm: Node3D
var _slide: Node3D
var _reach: Node3D
var _muzzle := OmniLight3D.new()
var _flash := MeshInstance3D.new()
var _lens := StandardMaterial3D.new()
var _sway := Vector2.ZERO
var _look_motion := Vector2.ZERO
var _phase := 0.0
var _gait := 0.0
var _lamp_pose := 0.0
var _armed_pose := 0.0
var _lowered_pose := 0.0
var _shot_age := SHOT_DURATION
var _reach_age := REACH_DURATION
var _cell_age := CELL_DURATION
var _lamp_lit := false


func _ready() -> void:
	name = "HeldEquipment"
	_right_torch = _equipment("RightTorch", FLASHLIGHT, TORCH_GRIP_RIGHT)
	_left_torch = _equipment("LeftTorch", FLASHLIGHT, TORCH_GRIP_LEFT)
	_sidearm = _equipment("Sidearm", SIDEARM, SIDEARM_GRIP)
	_slide = _sidearm.find_child("Slide", true, false) as Node3D
	_reach = REACH.instantiate() as Node3D
	_reach.name = "ReachingHand"
	add_child(_reach)
	_set_mesh_visibility(_reach)
	_make_flash()
	_make_fill("EquipmentKey", Vector3(-0.22, 0.18, -0.24), Color(0.84, 0.89, 1.0), 0.58)
	_make_fill("EquipmentBounce", Vector3(0.37, 0.05, -0.48), Color(1.0, 0.82, 0.66), 0.31)
	reset_pose()


func reset_pose() -> void:
	_sway = Vector2.ZERO
	_look_motion = Vector2.ZERO
	_phase = 0.0
	_gait = 0.0
	_lowered_pose = 0.0
	_shot_age = SHOT_DURATION
	_reach_age = REACH_DURATION
	_cell_age = CELL_DURATION


func turn_by(motion: Vector2) -> void:
	_look_motion = (_look_motion + motion).limit_length(0.13)


func fired() -> void:
	_shot_age = 0.0


func reaches() -> void:
	_reach_age = 0.0


func charge_cell() -> void:
	_cell_age = 0.0


func update_pose(
	delta: float, local_velocity: Vector3, grounded: bool, crouched: bool,
	light_on: bool, weapon_ready: bool, can_interact: bool
) -> void:
	var fast := 1.0 - exp(-delta * 16.0)
	var speed := Vector2(local_velocity.x, local_velocity.z).length()
	var walk_amount := minf(1.25, speed / 3.15) if grounded else 0.0
	_gait = lerpf(_gait, walk_amount, fast)
	_phase = fmod(_phase + delta * (1.55 + 6.5 * _gait), TAU)
	_sway = _sway.lerp(_look_motion + Vector2(-local_velocity.x * 0.012, 0), fast)
	_look_motion = _look_motion.lerp(Vector2.ZERO, fast)
	_lamp_pose = lerpf(_lamp_pose, float(light_on), fast)
	_armed_pose = move_toward(_armed_pose, float(weapon_ready), delta * 4.3)
	_lowered_pose = lerpf(_lowered_pose, float(can_interact and not weapon_ready), fast)
	if light_on != _lamp_lit:
		_set_lamp_lit(light_on)

	var movement := Vector3(sin(_phase * 0.5) * 0.013 * _gait,
		cos(_phase) * (0.004 + 0.009 * _gait), 0.003 * sin(_phase) * _gait)
	if crouched:
		movement.y -= 0.009
	position = movement + Vector3(-_sway.x * 0.17, _sway.y * 0.18, 0)
	rotation = Vector3(_sway.y * 0.85, _sway.x * 1.05, _sway.x * 0.38)

	var reach_arc := _arc(_reach_age, REACH_DURATION)
	var charge_arc := _arc(_cell_age, CELL_DURATION)
	var lower_torch := (1.0 - _lamp_pose) * 0.056 + _lowered_pose * 0.027
	var handoff := smoothstep(0.14, 0.86, _armed_pose)
	_right_torch.visible = handoff < 0.5
	_left_torch.visible = handoff >= 0.5
	_sidearm.visible = _armed_pose > 0.08
	var right_drop := handoff * 0.33 + lower_torch + reach_arc * 0.052 + charge_arc * 0.052
	var left_drop := (1.0 - handoff) * 0.33 + lower_torch + charge_arc * 0.025
	_right_torch.position = RIGHT_TORCH_REST - Vector3.UP * right_drop
	_left_torch.position = LEFT_TORCH_REST - Vector3.UP * left_drop
	_right_torch.rotation = Vector3(0.066 - right_drop * 2.5, 0.22 - charge_arc * 0.35,
		0.08 - reach_arc * 0.14 + charge_arc * 0.55)
	_left_torch.rotation = Vector3(0.04 - left_drop, -0.23 + charge_arc * 0.2, -0.08)

	var kick := exp(-_shot_age * 23.0) if _shot_age < SHOT_DURATION else 0.0
	var settle := smoothstep(0.02, 1.0, _armed_pose)
	_sidearm.position = SIDEARM_REST + Vector3(kick * 0.007, -(1.0 - settle) * 0.18, kick * 0.043)
	_sidearm.rotation = Vector3(0.074 + kick * 0.20 - (1.0 - settle) * 0.66, 0.29, 0.12 + kick * 0.027)
	_slide.position.z = kick * 0.022
	var firing := _shot_age < FLASH_DURATION
	_muzzle.visible = firing
	_flash.visible = firing
	_flash.scale = Vector3.ONE * lerpf(1.05, 0.60, _shot_age / FLASH_DURATION) if firing else Vector3.ONE

	var contact := maxf(reach_arc, charge_arc * 0.88)
	_reach.visible = contact > 0.025 and _armed_pose < 0.22
	_reach.position = Vector3(-0.226 + 0.316 * charge_arc, -0.49 + contact * 0.252,
		-0.30 - contact * 0.13 + charge_arc * 0.08)
	_reach.rotation = Vector3(0.11 - charge_arc * 0.04, -0.33 - charge_arc * 0.66, -0.12 + charge_arc * 0.27)
	_shot_age = minf(SHOT_DURATION, _shot_age + delta)
	_reach_age = minf(REACH_DURATION, _reach_age + delta)
	_cell_age = minf(CELL_DURATION, _cell_age + delta)


func _equipment(equipment_name: String, prop: PackedScene, grip: PackedScene) -> Node3D:
	var item := Node3D.new()
	item.name = equipment_name
	item.add_child(prop.instantiate())
	item.add_child(grip.instantiate())
	add_child(item)
	_set_mesh_visibility(item)
	return item


func _set_mesh_visibility(root: Node3D) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.layers = EQUIPMENT_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _set_lamp_lit(lit: bool) -> void:
	_lamp_lit = lit
	_lens.emission_enabled = lit


func _arc(age: float, duration: float) -> float:
	var phase := clampf(age / duration, 0, 1)
	return smoothstep(0.0, 0.31, phase) * (1.0 - smoothstep(0.45, 1.0, phase))


func _make_flash() -> void:
	for torch in [_right_torch, _left_torch]:
		var core := torch.find_child("LensCore", true, false) as MeshInstance3D
		core.material_override = _lens
	_lens.albedo_color = Color(0.65, 0.56, 0.42)
	_lens.metallic = 0.29
	_lens.roughness = 0.24
	_lens.emission = Color(1.0, 0.94, 0.80)
	_lens.emission_energy_multiplier = 0.78

	_muzzle.position = MUZZLE_POSITION
	_muzzle.omni_range = 2.8
	_muzzle.light_color = Color(1.0, 0.64, 0.34)
	_muzzle.light_energy = 3.7
	_muzzle.visible = false
	_sidearm.add_child(_muzzle)

	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var fan := Vector3(cos(a), sin(a), 0)
		var gap := Vector3(-sin(a), cos(a), 0) * 0.007
		var tip := fan * (0.021 + 0.010 * sin(float(i) * 3.0)) - Vector3.BACK * 0.063
		shape.set_color(Color(1.0, 0.89, 0.63))
		shape.add_vertex(gap)
		shape.add_vertex(-gap)
		shape.set_color(Color(0.93, 0.30, 0.06))
		shape.add_vertex(tip)
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.cull_mode = BaseMaterial3D.CULL_DISABLED
	fire.vertex_color_use_as_albedo = true
	_flash.mesh = shape.commit()
	_flash.material_override = fire
	_flash.position = MUZZLE_POSITION
	_flash.layers = EQUIPMENT_LAYER
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	_sidearm.add_child(_flash)


func _make_fill(fill_name: String, at: Vector3, tint: Color, energy: float) -> void:
	var fill := OmniLight3D.new()
	fill.name = fill_name
	fill.position = at
	fill.light_energy = energy
	fill.light_color = tint
	fill.light_cull_mask = EQUIPMENT_LAYER
	fill.omni_range = 1.15
	fill.omni_attenuation = 1.25
	add_child(fill)
