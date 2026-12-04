extends CharacterBody3D

const Figure := preload("res://actors/figure.gd")
const ARRIVAL_DISTANCE := 0.19

var kind := ""
var goal := Vector3.ZERO
var facing := Vector3.INF
var pace := 1.9
var stance := ""
var tension := 0.0
var target_hit: Callable
var _figure := Figure.new()
var _nav := NavigationAgent3D.new()
var _shape := CollisionShape3D.new()
var _capsule := CapsuleShape3D.new()
var _stand_height := 1.82
var _active_layer := 0
var _gesture_left := 0.0
var _gesture := ""
var _stride := 0.0
var _navigation_goal := Vector3.INF


func _ready() -> void:
	add_to_group(kind)
	if kind in ["mara", "ivo"]:
		set_meta("action_id", kind)
	_active_layer = 2 if kind in ["mara", "ivo"] else 8
	collision_mask = 1
	floor_snap_length = 0.32
	floor_constant_speed = true
	_stand_height = 2.08 if kind == "shade" else (1.87 if kind == "human" else 1.82)
	_capsule.radius = 0.27 if kind != "shade" else 0.30
	_shape.shape = _capsule
	_adjust_capsule("")
	add_child(_shape)
	# The baked floor is raised by one voxel plus its collision margin.
	_nav.path_height_offset = 0.26
	_nav.path_desired_distance = 0.38
	_nav.target_desired_distance = ARRIVAL_DISTANCE
	add_child(_nav)
	_figure.build(kind)
	add_child(_figure)


func place(at: Vector3, toward: Vector3) -> void:
	global_position = at
	goal = at
	facing = toward
	velocity = Vector3.ZERO
	_stride = 0.0
	_gesture_left = 0.0
	_navigation_goal = Vector3.INF
	_turn(toward)
	reset_physics_interpolation()


func set_present(value: bool) -> void:
	visible = value
	collision_layer = _active_layer if value else 0


func go(at: Vector3, speed: float, toward := Vector3.INF, posture := "") -> void:
	goal = at
	pace = speed
	facing = toward
	stance = posture


func pose_now(posture: String) -> void:
	stance = posture
	_adjust_capsule(posture)
	_figure.animate(0, 0, posture, tension, true)


func arrived(radius := ARRIVAL_DISTANCE) -> bool:
	return global_position.distance_squared_to(goal) < radius * radius


func show_tool(value: bool) -> void:
	_figure.show_tool(value)


func gesture(name: String, seconds: float) -> void:
	_gesture = name
	_gesture_left = seconds


func football_kick() -> void:
	if kind != "ivo" or not visible:
		return
	var ball := get_tree().get_first_node_in_group("football") as Node3D
	if ball != null:
		_turn(ball.global_position)
	gesture("kick", 0.44)


func hit() -> void:
	if target_hit.is_valid():
		target_hit.call()


func recoil() -> void:
	_figure.recoil()


func update_motion(delta: float) -> void:
	if not visible:
		return
	var before := global_position
	var moving := not arrived(ARRIVAL_DISTANCE)
	var offset := Vector3.ZERO
	if moving:
		offset = _horizontal(_next_position() - global_position)
		if offset.length_squared() < 0.0016:
			offset = _horizontal(goal - global_position)
	var motion := offset.normalized() * minf(pace, offset.length() / maxf(delta, 0.001))
	velocity.x = motion.x
	velocity.z = motion.z
	velocity.y = 0.0 if is_on_floor() else maxf(-20.0, velocity.y - delta * 18.0)
	var posture := stance
	if _gesture_left > 0.0:
		posture = "sit_talk" if _gesture == "talk" and stance.begins_with("sit") else _gesture
	_adjust_capsule(posture)
	move_and_slide()
	var folding := kind == "shade" and posture == "flinch"
	if motion.length_squared() > 0.01 and posture != "kick" and not folding:
		_face(global_position + motion, delta)
	elif facing != Vector3.INF and posture != "kick":
		_face(facing, delta)
	var distance := _horizontal(global_position - before).length()
	_stride += distance
	if _stride > (0.96 if kind == "shade" else 1.65):
		_stride = 0.0
		Run.sfx("shade" if kind == "shade" else "step", global_position)
	var blend := clampf(distance / (delta * 2.75), 0.0, 1.0)
	var expression := clampf(_gesture_left / 0.44, 0.0, 1.0) if posture == "kick" else tension
	_figure.animate(delta, blend, posture, expression)
	_gesture_left = maxf(0.0, _gesture_left - delta)


func _next_position() -> Vector3:
	if global_position.distance_squared_to(goal) < 0.36:
		return goal
	if NavigationServer3D.map_get_iteration_id(_nav.get_navigation_map()) == 0:
		return goal
	if _navigation_goal == Vector3.INF or _navigation_goal.distance_squared_to(goal) > 0.15:
		_navigation_goal = goal
		_nav.target_position = goal
	if _nav.is_navigation_finished():
		return goal
	return _nav.get_next_path_position()


func _adjust_capsule(posture: String) -> void:
	var lowered := posture in ["hide", "flinch"] or posture.begins_with("sit")
	var height := 1.37 if lowered else _stand_height
	if is_equal_approx(_capsule.height, height):
		return
	_capsule.height = height
	_shape.position.y = height * 0.5


func _turn(point: Vector3) -> void:
	var offset := _horizontal(point - global_position)
	if offset.length_squared() > 0.0025:
		rotation.y = atan2(offset.x, offset.z)


func _face(point: Vector3, delta: float) -> void:
	var offset := _horizontal(point - global_position)
	if offset.length_squared() > 0.0025:
		rotation.y = lerp_angle(rotation.y, atan2(offset.x, offset.z), 1.0 - exp(-delta * 9.0))


func _horizontal(offset: Vector3) -> Vector3:
	return Vector3(offset.x, 0.0, offset.z)
