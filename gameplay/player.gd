extends CharacterBody3D

const Viewmodel = preload("res://gameplay/viewmodel.gd")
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
var _tools := Viewmodel.new()
var _pending_interact := false
var _pending_shot := false
var _step_distance := 0.0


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
	_tools.reset_pose()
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
		_tools.reset_pose()


func _unhandled_input(event: InputEvent) -> void:
	if Run.mode != "play":
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity := float(Run.settings.get("sensitivity", 1.0))
		var movement: Vector2 = event.screen_relative * MOUSE_RADIANS * sensitivity
		rotate_y(-movement.x)
		camera.rotation.x = clampf(camera.rotation.x - movement.y, -1.49, 1.49)
		_tools.turn_by(movement)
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
				var prior_power: float = Run.power
				Run.use_cell()
				if Run.power > prior_power:
					_tools.charge_cell()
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
			if not Run.look_prompt.is_empty():
				_tools.reaches()
			Run.act(action)
	if _pending_shot and Run.mode == "play":
		_pending_shot = false
		_fire()


func _process(delta: float) -> void:
	var light_on: bool = Run.lamp and Run.power > 0.0
	_lamp.visible = light_on and Run.mode != "menu"
	var with_shadows: bool = Run.settings.get("quality", true)
	if _lamp.shadow_enabled != with_shadows:
		_lamp.shadow_enabled = with_shadows
		_lamp.light_projector = preload("res://gameplay/art/reflector.png") if with_shadows else null
	var weapon_ready: bool = Run.mode == "play" and Run.chapter == 5 and (
		Run.target() == "defend" or bool(Run.flags.get("arm", false))
	)
	if Run.mode == "play":
		_tools.update_pose(delta, global_basis.inverse() * velocity, is_on_floor(), crouched,
			light_on, weapon_ready, not Run.look_prompt.is_empty())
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
	_tools.fired()
	var hit := _ray(28.0, SHOT_LAYERS)
	var node := hit.get("collider") as Node
	while is_instance_valid(node):
		if node.has_method("hit"):
			node.call("hit")
			return
		node = node.get_parent()


func _make_tools() -> void:
	_lamp.name = "TorchBeam"
	_lamp.shadow_enabled = true
	_lamp.light_projector = preload("res://gameplay/art/reflector.png")
	_lamp.light_color = Color("eee8d5")
	_lamp.light_energy = 9.6
	_lamp.spot_attenuation = 0.87
	_lamp.light_volumetric_fog_energy = 1.25
	_lamp.spot_range = 17.0
	_lamp.shadow_bias = 0.15
	_lamp.spot_angle = 36.0
	_lamp.spot_angle_attenuation = 0.85
	_lamp.position = Vector3(0.12, -0.05, -0.06)
	camera.add_child(_lamp)
	camera.add_child(_tools)
