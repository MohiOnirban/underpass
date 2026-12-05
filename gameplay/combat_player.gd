extends "res://gameplay/combat_fighter.gd"
## Camera-relative keyboard and mouse input for the civilian.

signal pickup_requested()
signal camera_distance_requested(metres: float)
signal weapon_requested(id: String)

const FollowCamera := preload("res://gameplay/combat_camera.gd")
const MOUSE_RADIANS := 0.00225
const WALK_SPEED := 1.80
const SPRINT_SPEED := 4.60
const INPUT_BUFFER := 0.23
const DEFAULT_PITCH := 0.22

var camera: FollowCamera = FollowCamera.new()
var yaw := 0.0
var sensitivity := 1.0
var _pitch := DEFAULT_PITCH
var _controlled := false
var _turn_rate := 0.0
var _strike_heading := Vector3.ZERO
var _command := ""
var _command_left := 0.0
var _pending_pickup := false
var _pending_weapon := ""
var _camera_snap := true
var _framing_delay := 0.0


func _ready() -> void:
	super._ready()
	add_to_group("combat_player")
	rotation.y = yaw + PI
	camera.name = "FollowCamera"
	add_child(camera)


func set_controlled(enabled: bool) -> void:
	_controlled = enabled
	_command = ""
	_command_left = 0.0
	_pending_pickup = false
	_pending_weapon = ""
	set_guard(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE


func reset_camera() -> void:
	_camera_snap = true
	_pitch = DEFAULT_PITCH
	rotation.y = yaw + PI


func _unhandled_input(event: InputEvent) -> void:
	if not _controlled or not active or hp <= 0.0:
		return
	if event is InputEventMouseMotion:
		var movement: Vector2 = event.screen_relative * MOUSE_RADIANS * sensitivity
		yaw = wrapf(yaw - movement.x, -PI, PI)
		_pitch = clampf(_pitch + movement.y, -0.17, 0.67)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT: _queue_command("light")
			MOUSE_BUTTON_WHEEL_UP: camera_distance_requested.emit(camera.preferred_distance-0.25)
			MOUSE_BUTTON_WHEEL_DOWN: camera_distance_requested.emit(camera.preferred_distance+0.25)
			_: return
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		match key:
			KEY_Q:
				_queue_command("heavy")
			KEY_SPACE:
				_queue_command("dodge")
			KEY_E:
				_pending_pickup = true
			KEY_1:
				_pending_weapon = "hands"
			KEY_2:
				_pending_weapon = "knife"
			KEY_3:
				_pending_weapon = "baton"
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _controlled and active and hp > 0.0:
		_control(delta)
	super._physics_process(delta)
	_framing_delay -= delta
	if _framing_delay <= 0.0:
		_framing_delay = 0.10
		camera.combat_framing = _combat_framing()
	camera.pickup_focus = pickup_point if action == "pickup" else Vector3.INF
	camera.follow(global_position, yaw, _pitch, delta, _camera_snap)
	_camera_snap = false


func _combat_framing() -> float:
	if not active or hp <= 0.0: return 0.0
	var strength := 0.0
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw + camera.orbit_adjustment)
	for rival in get_tree().get_nodes_in_group("combat_enemy"):
		if rival.hp <= 0: continue
		var offset: Vector3 = rival.global_position-global_position
		var distance := offset.length()
		if distance < 4.8 and absf(offset.y) < 0.95:
			var angle := forward.dot(offset.normalized())
			strength = maxf(strength,(1.0-smoothstep(2.2,4.8,distance))*smoothstep(0.16,0.72,angle))
	return strength


func _control(delta: float) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw + camera.orbit_adjustment)
	var direction := _movement_direction(forward)
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	if action == "idle" and direction.length_squared() > 0.01:
		# Take weight off the leading foot before reversing the body.
		var alignment := global_basis.z.dot(direction)
		speed *= lerpf(0.28,1.0,smoothstep(-0.85,0.55,alignment))
	drive(direction,speed,delta)
	set_guard(Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	if action == "guard":
		face_toward(global_position + _aim_direction(forward, 2.05), 18.0 * delta)
	elif action == "idle" and direction.length_squared() > 0.01:
		var angle := absf(angle_difference(rotation.y,atan2(direction.x,direction.z)))
		_turn_rate = move_toward(_turn_rate,clampf(angle*10.0,1.8,8.4),delta*42.0)
		face_toward(global_position+direction,_turn_rate*delta)
	elif attack_phase == "windup" and _strike_heading != Vector3.ZERO:
		face_toward(global_position+_strike_heading,delta*13.5)
	else:
		_turn_rate = move_toward(_turn_rate,0.0,delta*24.0)
	if _pending_pickup:
		_pending_pickup = false
		pickup_requested.emit()
	if not _pending_weapon.is_empty():
		var requested := _pending_weapon
		_pending_weapon = ""
		weapon_requested.emit(requested)
	if not _command.is_empty():
		_command_left -= delta
		if _command_left < 0.0:
			_command = ""
		elif not is_busy() or action == "parry":
			var next := _command
			_command = ""
			if next == "dodge":
				try_dodge(direction)
			else:
				var heavy := next == "heavy"
				var intent := direction.normalized() if direction.length_squared() > 0.01 else forward
				var aiming := _aim_direction(intent, attack_reach(heavy) + 0.66)
				if try_attack(heavy, aiming):
					_strike_heading = aiming
					face_toward(global_position+aiming,13.5*delta)


func _queue_command(value: String) -> void:
	_command = value
	_command_left = INPUT_BUFFER


func _movement_direction(forward: Vector3) -> Vector3:
	var x := float(_key_pressed(KEY_D, KEY_RIGHT)) - float(_key_pressed(KEY_A, KEY_LEFT))
	var z := float(_key_pressed(KEY_W, KEY_UP)) - float(_key_pressed(KEY_S, KEY_DOWN))
	return (forward.cross(Vector3.UP) * x + forward * z).limit_length()


func _key_pressed(primary: Key, alternate: Key) -> bool:
	return Input.is_physical_key_pressed(primary) or Input.is_physical_key_pressed(alternate)


func _aim_direction(direction: Vector3, radius: float) -> Vector3:
	# A nearby visible opponent can guide a committed input within a limited arc.
	var origin := global_position + Vector3.UP * 0.98
	var chosen := direction
	var best := INF
	for node in get_tree().get_nodes_in_group("combat_fighters"):
		var other := node as CharacterBody3D
		if other == null or other == self or other.role == "civilian" or not other.active or other.hp <= 0.0:
			continue
		var offset := other.global_position - global_position
		if absf(offset.y) > 0.85:
			continue
		offset.y = 0.0
		var distance := offset.length()
		if distance > radius or distance < 0.01:
			continue
		var heading := offset / distance
		var alignment := heading.dot(direction)
		var score := distance + (1.0 - alignment) * 1.35
		if alignment < 0.58 or score >= best:
			continue
		var target := other.global_position + Vector3.UP * 0.98
		var ray := PhysicsRayQueryParameters3D.create(origin, target, WORLD_LAYER, [get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			chosen = heading
			best = score
	return chosen
