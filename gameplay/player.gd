extends CharacterBody3D

const WORLD_LAYER := 1
const INTERACTION_LAYERS := 1 | 2 | 8
const SHOT_LAYERS := 1 | 8
const STANDING_HEIGHT := 1.74
const CROUCH_HEIGHT := 1.03
const CAPSULE_RADIUS := 0.32
const STANDING_EYES := 1.60
const CROUCH_EYES := 0.92
const WALK_SPEED := 3.15
const SPRINT_SPEED := 5.15
const CROUCH_SPEED := 1.72
const STEP_HEIGHT := 0.27
const INTERACTION_REACH := 3.0
const MOUSE_RADIANS := 0.0022

var camera := Camera3D.new()
var crouched := false
var _capsule := CapsuleShape3D.new()
var _shape := CollisionShape3D.new()
var _lamp := SpotLight3D.new()
var _tools := Node3D.new()
var _flashlight := Node3D.new()
var _weapon := Node3D.new()
var _muzzle := OmniLight3D.new()
var _flash := MeshInstance3D.new()
var _pending_interact := false
var _pending_shot := false
var _step_distance := 0.0
var _recoil := 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 4
	collision_mask = WORLD_LAYER
	floor_snap_length = 0.32
	floor_constant_speed = true
	_capsule.radius = CAPSULE_RADIUS
	_shape.shape = _capsule
	add_child(_shape)
	_set_crouch(false)
	camera.name = "Eyes"
	camera.position.y = STANDING_EYES
	camera.fov = 76.0
	camera.near = 0.035
	add_child(camera)
	camera.add_to_group("eyes")
	camera.make_current()
	_make_tools()
	Run.mode_changed.connect(_on_mode_changed)
	_on_mode_changed()


func reset_view(yaw: float) -> void:
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	camera.position.y = STANDING_EYES
	_set_crouch(false)
	_step_distance = 0.0
	_recoil = 0.0
	_pending_interact = false
	_pending_shot = false
	reset_physics_interpolation()


func _on_mode_changed() -> void:
	_pending_interact = false
	_pending_shot = false
	Run.look_prompt = ""
	_tools.visible = Run.mode == "play"
	if Run.mode == "play":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		velocity = Vector3.ZERO
		_recoil = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if Run.mode != "play":
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity := float(Run.settings.get("sensitivity", 1.0))
		var movement: Vector2 = event.screen_relative * MOUSE_RADIANS * sensitivity
		rotate_y(-movement.x)
		camera.rotation.x = clampf(camera.rotation.x - movement.y, -1.49, 1.49)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_pending_shot = true
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				_pending_interact = true
			KEY_F:
				Run.toggle_lamp()
			KEY_R:
				Run.use_cell()
			KEY_H:
				Run.heal()
			_:
				return
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if Run.mode != "play":
		return
	_move_player(delta)
	var target := _interaction_node()
	var action := "" if target == null else String(target.get_meta("action_id"))
	Run.look_prompt = "" if action.is_empty() else Run.prompt_for(action)
	if action == "ball" and Run.look_prompt.is_empty():
		Run.look_prompt = "Pass to Ivo" if Run.target() == "pass_return" else "Kick football"
	if _pending_interact:
		_pending_interact = false
		if action == "ball" and target.has_method("kick"):
			target.call("kick", self)
		elif not action.is_empty():
			Run.act(action)
	if _pending_shot and Run.mode == "play":
		_pending_shot = false
		_fire()


func _process(delta: float) -> void:
	var light_on: bool = Run.lamp and Run.power > 0.0
	_lamp.visible = light_on and Run.mode != "menu"
	_lamp.shadow_enabled = bool(Run.settings.get("quality", true))
	var weapon_ready: bool = Run.mode == "play" and Run.chapter == 5 and (
		Run.target() == "defend" or bool(Run.flags.get("arm", false))
	)
	_weapon.visible = weapon_ready
	_flashlight.position.x = -0.25 if weapon_ready else 0.29
	_flashlight.position.y = -0.28 if light_on else -0.37
	_recoil = move_toward(_recoil, 0.0, delta * 4.4)
	_weapon.position.z = -0.49 + _recoil * 0.079
	_weapon.rotation.x = _recoil * 0.13
	_muzzle.visible = _recoil > 0.67
	_flash.visible = _muzzle.visible
	camera.position.y = lerpf(
		camera.position.y,
		CROUCH_EYES if crouched else STANDING_EYES,
		1.0 - exp(-delta * 14.0)
	)


func _move_player(delta: float) -> void:
	var wants_crouch := Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
	if wants_crouch != crouched and (wants_crouch or _can_stand()):
		_set_crouch(wants_crouch)

	var motion := Vector2(
		float(_key_pressed(KEY_D, KEY_RIGHT)) - float(_key_pressed(KEY_A, KEY_LEFT)),
		float(_key_pressed(KEY_S, KEY_DOWN)) - float(_key_pressed(KEY_W, KEY_UP))
	).limit_length()
	var direction := transform.basis * Vector3(motion.x, 0.0, motion.y)
	var sprinting := not crouched and motion.y < 0.0 and Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := CROUCH_SPEED if crouched else (SPRINT_SPEED if sprinting else WALK_SPEED)
	var acceleration := 30.0 if is_on_floor() else 10.0
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	if is_on_floor():
		velocity.y = 0.0
		_try_step(Vector3(velocity.x, 0.0, velocity.z) * delta)
	else:
		velocity.y = maxf(velocity.y - 18.0 * delta, -27.0)
	var from := global_position
	move_and_slide()
	if is_on_floor() and motion.length_squared() > 0.0:
		var traveled := Vector2(global_position.x - from.x, global_position.z - from.z).length()
		_step_distance += traveled
		var stride := 1.52 if sprinting else (1.23 if crouched else 1.32)
		if _step_distance >= stride:
			_step_distance -= stride
			Run.sfx("sprint" if sprinting else "step", global_position + Vector3.UP * 0.15)


func _key_pressed(primary: Key, alternate: Key) -> bool:
	return Input.is_physical_key_pressed(primary) or Input.is_physical_key_pressed(alternate)


func _try_step(motion: Vector3) -> void:
	if motion.length_squared() < 0.00001:
		return
	var obstacle := KinematicCollision3D.new()
	if not test_move(global_transform, motion, obstacle) or obstacle.get_normal().y > 0.2:
		return
	var lift := Vector3.UP * STEP_HEIGHT
	if test_move(global_transform, lift):
		return
	var elevated := global_transform.translated(lift)
	var advance := motion + motion.normalized() * 0.08
	if test_move(elevated, advance):
		return
	var landing := KinematicCollision3D.new()
	var above_landing := elevated.translated(advance)
	if test_move(above_landing, -lift, landing) and landing.get_normal().y >= cos(floor_max_angle):
		global_position += lift


func _set_crouch(value: bool) -> void:
	crouched = value
	_capsule.height = CROUCH_HEIGHT if value else STANDING_HEIGHT
	_shape.position.y = _capsule.height * 0.5


func _can_stand() -> bool:
	var clearance := CapsuleShape3D.new()
	clearance.radius = CAPSULE_RADIUS
	clearance.height = STANDING_HEIGHT - CROUCH_HEIGHT + CAPSULE_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = clearance
	query.transform.origin = global_position + Vector3.UP * (STANDING_HEIGHT - clearance.height * 0.5)
	query.collision_mask = WORLD_LAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _interaction_node() -> Node:
	var hit := _ray(INTERACTION_REACH, INTERACTION_LAYERS)
	var node := hit.get("collider") as Node
	while is_instance_valid(node):
		if node.has_meta("action_id"):
			return node
		node = node.get_parent()
	return null


func _ray(reach: float, mask: int) -> Dictionary:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(
		from, from - camera.global_basis.z * reach, mask, [get_rid()]
	)
	query.collide_with_areas = true
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)


func _fire() -> void:
	if not Run.shoot():
		return
	_recoil = 1.0
	var hit := _ray(28.0, SHOT_LAYERS)
	var node := hit.get("collider") as Node
	while is_instance_valid(node):
		if node.has_method("hit"):
			node.call("hit")
			return
		node = node.get_parent()


func _make_tools() -> void:
	_lamp.name = "TorchBeam"
	_lamp.light_color = Color(0.82, 0.9, 1.0)
	_lamp.light_energy = 2.5
	_lamp.spot_range = 17.0
	_lamp.shadow_bias = 0.15
	_lamp.spot_angle = 36.0
	_lamp.spot_angle_attenuation = 1.7
	_lamp.position = Vector3(0.12, -0.05, -0.06)
	camera.add_child(_lamp)
	camera.add_child(_tools)
	_tools.add_child(_flashlight)
	_tools.add_child(_weapon)
	_flashlight.position = Vector3(0.29, -0.28, -0.49)
	_weapon.position = Vector3(0.23, -0.32, -0.49)

	var fabric := _material(Color(0.22, 0.24, 0.20))
	var gloves := _material(Color(0.18, 0.13, 0.10))
	var torch_body := _material(Color(0.24, 0.26, 0.17), 0.24)
	var rubber := _material(Color(0.11, 0.12, 0.10))
	var rim := _material(Color(0.37, 0.39, 0.31), 0.43)
	var lens := _material(Color(0.55, 0.63, 0.61), 0.15)
	_tool_box(_flashlight, Vector3(0.115, 0.115, 0.28), Vector3(0.01, -0.11, 0.16), fabric)
	_tool_box(_flashlight, Vector3(0.090, 0.078, 0.125), Vector3(0.0, -0.04, 0.05), gloves)
	_tool_cylinder(_flashlight, 0.040, 0.24, 0.015, torch_body)
	_tool_cylinder(_flashlight, 0.049, 0.074, -0.110, torch_body)
	_tool_cylinder(_flashlight, 0.053, 0.023, -0.149, rim)
	_tool_cylinder(_flashlight, 0.043, 0.004, -0.162, lens)
	_tool_cylinder(_flashlight, 0.044, 0.020, 0.132, rubber)
	for ring in 3:
		_tool_cylinder(_flashlight, 0.042, 0.012, 0.062 + ring * 0.025, rubber)
	_tool_box(_flashlight, Vector3(0.033, 0.012, 0.037), Vector3(0, 0.038, -0.047), rubber)

	var steel := _material(Color(0.24, 0.26, 0.25), 0.4)
	var iron := _material(Color(0.13, 0.15, 0.14), 0.45)
	_tool_box(_weapon, Vector3(0.12, 0.115, 0.29), Vector3(0.012, -0.081, 0.15), fabric)
	_tool_box(_weapon, Vector3(0.092, 0.10, 0.13), Vector3(0.0, -0.041, 0.028), gloves)
	_tool_box(_weapon, Vector3(0.060, 0.105, 0.055), Vector3(0.0, -0.054, 0.009), rubber)
	_tool_box(_weapon, Vector3(0.061, 0.057, 0.205), Vector3(0.0, 0.012, -0.073), steel)
	_tool_box(_weapon, Vector3(0.065, 0.021, 0.20), Vector3(0.0, -0.023, -0.071), iron)
	_tool_cylinder(_weapon, 0.020, 0.024, -0.177, iron)
	_tool_box(_weapon, Vector3(0.017, 0.010, 0.017), Vector3(0.0, 0.045, -0.153), iron)
	_tool_box(_weapon, Vector3(0.040, 0.009, 0.015), Vector3(0.0, 0.045, 0.014), iron)

	_muzzle.position = Vector3(0, 0.010, -0.24)
	_muzzle.omni_range = 2.8
	_muzzle.light_color = Color(1.0, 0.58, 0.24)
	_muzzle.light_energy = 4.0
	_muzzle.visible = false
	_weapon.add_child(_muzzle)
	var flare := SphereMesh.new()
	flare.radius = 0.033
	flare.height = 0.12
	_flash.mesh = flare
	_flash.position = _muzzle.position
	_flash.rotation.x = PI * 0.5
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	var flare_material := _material(Color(1.0, 0.72, 0.38))
	flare_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.material_override = flare_material
	_weapon.add_child(_flash)


func _material(color: Color, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.78
	return material


func _tool_box(parent: Node3D, size: Vector3, at: Vector3, material: StandardMaterial3D) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_tool_mesh(parent, mesh, at, material)


func _tool_cylinder(
	parent: Node3D, radius: float, length: float, depth: float, material: StandardMaterial3D
) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	var instance := _tool_mesh(parent, mesh, Vector3(0, 0, depth), material)
	instance.rotation.x = PI * 0.5


func _tool_mesh(
	parent: Node3D, mesh: Mesh, at: Vector3, material: StandardMaterial3D
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
