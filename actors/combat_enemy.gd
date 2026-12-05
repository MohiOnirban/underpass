extends "res://gameplay/combat_fighter.gd"

const STAIR_FOOT := 17.65
const ENGAGE_DISTANCE := 3.2
const RELEASE_DISTANCE := 3.7
const ALLY_SPACE := 1.35
const SUPPORT_DISTANCE := 2.26
const ROUTE_INTERVAL := 0.19

var player: CharacterBody3D
var director: Node

var _navigation := NavigationAgent3D.new()
var _random := RandomNumberGenerator.new()
var _entry_end := Vector3.INF
var _route_goal := Vector3.INF
var _route_left := 0.0
var _uses_path := false
var _flank_side := 1.0
var _next_attempt := 0.0
var _guard_left := 0.0
var _circle_left := 0.0
var _reaction_left := -1.0
var _read_windup := false
var _engaged := false
var _use_heavy := false
var _attack_chosen := false
var _reserved := false
var _repelled := false
var _read_pressure := 0.0
var _interrupted := false
var _last_position := Vector3.ZERO
var _last_drive := Vector3.ZERO
var _stuck_time := 0.0
var _detour_left := 0.0


func _ready() -> void:
	super._ready()
	add_to_group("combat_enemy")
	_navigation.path_desired_distance = 0.50
	_navigation.target_desired_distance = 0.45
	_navigation.path_height_offset = 0.26
	add_child(_navigation)
	_random.seed = hash(Vector3i(roundi(global_position.x * 100.0), roundi(global_position.z * 100.0), int(role == "heavy")))
	_flank_side = -1.0 if _random.randf() < 0.5 else 1.0
	_last_position = global_position
	if absf(global_position.z) > 18.2:
		_entry_end = Vector3(clampf(global_position.x, -1.4, 1.4), 0.0, signf(global_position.z) * STAIR_FOOT)
		face_toward(_entry_end)
	downed.connect(_on_downed)
	impact.connect(_on_impact)
	if is_instance_valid(player):
		player.connect("impact", _on_impact)


func _exit_tree() -> void:
	_release_attack()


func _physics_process(delta: float) -> void:
	_update_intent(delta)
	super._physics_process(delta)


func _update_intent(delta: float) -> void:
	if not active or hp <= 0.0 or not is_instance_valid(player):
		_last_position = global_position
		_last_drive = Vector3.ZERO
		return

	_read_pressure = maxf(0.0,_read_pressure - delta * 0.36)
	_route_left -= delta
	_next_attempt -= delta
	_guard_left -= delta
	_circle_left -= delta
	_detour_left -= delta
	_measure_progress(delta)
	var to_player := _flat(player.global_position - global_position)
	var range_to_player := to_player.length()
	if _reserved and attack_phase == "":
		_release_attack()
		_next_attempt = maxf(_next_attempt, _random.randf_range(0.72, 1.02) if role == "heavy" else _random.randf_range(0.40, 0.67))
		_circle_left = maxf(_circle_left, 0.21)
		if _repelled:
			_next_attempt += 0.23
			_circle_left = 0.44
			_flank_side *= -1.0
		_repelled = false
	if _interrupted:
		_interrupted = false
		_next_attempt = maxf(_next_attempt, 0.32)
	if is_busy():
		face_toward(player.global_position, _turn_speed() * delta)
		return

	var engagement_distance := RELEASE_DISTANCE if _engaged else ENGAGE_DISTANCE
	var with_player := range_to_player < engagement_distance and absf(player.global_position.y - global_position.y) < 0.86
	if _entry_end != Vector3.INF:
		if absf(global_position.z) <= STAIR_FOOT + 0.18:
			_entry_end = Vector3.INF
		elif not with_player or not _clear_between(global_position, player.global_position, 0.0):
			set_guard(false)
			_travel(_entry_end, _pace(false), delta)
			return

	if not with_player:
		_engaged = false
	if not with_player or not _clear_between(global_position, player.global_position, 0.0):
		set_guard(false)
		_travel(player.global_position, _pace(false), delta)
		return

	if not _engaged:
		_engaged = true
		_next_attempt = maxf(_next_attempt, _random.randf_range(0.33, 0.53))
		_attack_chosen = false
	_face_and_react(to_player, range_to_player, delta)
	if is_busy():
		return
	if _guard_left > 0.0:
		set_guard(true)
		return
	set_guard(false)
	var toward := to_player.normalized()
	if _next_attempt <= 0.0 and _circle_left <= 0.0:
		if global_basis.z.dot(toward) > 0.90 and _try_commit(range_to_player):
			return
	_step_near(toward, range_to_player, delta)


func _try_commit(distance: float) -> bool:
	if not _attack_chosen:
		_use_heavy = _random.randf() < (0.67 if role == "heavy" else 0.20)
		_attack_chosen = true
	if distance > attack_reach(_use_heavy) - 0.14:
		return false
	if not is_instance_valid(director) or not director.call("claim_attack", self):
		_circle_left = _random.randf_range(0.29, 0.49)
		if _random.randf() < 0.52:
			_guard_left = _circle_left
		return false
	_reserved = true
	_attack_chosen = false
	if try_attack(_use_heavy):
		return true
	_release_attack()
	_next_attempt = 0.23
	return false


func _step_near(toward: Vector3, distance: float, delta: float) -> void:
	var attacker: CharacterBody3D
	if is_instance_valid(director):
		attacker = director.get("current_attacker") as CharacterBody3D
	var supporting := is_instance_valid(attacker) and attacker != self
	var resting := supporting or _circle_left > 0.0 or _next_attempt > 0.0
	var strike_distance := attack_reach(_attack_chosen and _use_heavy) - 0.22
	var desired_distance := strike_distance
	if resting:
		desired_distance = maxf(1.65, strike_distance + 0.34)
	if supporting:
		desired_distance = maxf(desired_distance, SUPPORT_DISTANCE)
	var advance := clampf((distance - desired_distance) * 2.6, -0.80 if resting else 0.0, 1.0)
	var sideways := _flank_side * Vector3(-toward.z, 0.0, toward.x)
	var orbit := 0.0
	if resting:
		orbit = 0.64 if _circle_left > 0.0 else 0.34
	if supporting:
		var attacker_lane := _flat(attacker.global_position - player.global_position).normalized()
		if attacker_lane.dot(-toward) > 0.60:
			# Keep a clean lane between the committed fighter and the player.
			if sideways.dot(attacker_lane) > 0.09:
				sideways = -sideways
			orbit = 0.72
		else:
			orbit = 0.24
	var move := toward * advance + sideways * orbit
	if not _clear_step(move):
		move = toward * advance - sideways * orbit
		if _clear_step(move):
			_flank_side *= -1.0
		elif advance < 0.0:
			move = Vector3.ZERO
		else:
			# The center of the player can be visible past the corner of a prop
			# even when there isn't room for both shoulders to follow.
			move = _detour_direction(_route_direction(player.global_position))
	move = _make_room(move)
	_move(move, _pace(true), delta)


func _face_and_react(to_player: Vector3, distance: float, delta: float) -> void:
	face_toward(player.global_position, _turn_speed() * delta)
	if player.get("attack_phase") != "windup":
		_read_windup = false
		_reaction_left = -1.0
		return
	if not _read_windup:
		_read_windup = true
		_reaction_left = _random.randf_range(0.11, 0.23) if seasoned else _random.randf_range(0.16, 0.28)
	if _reaction_left <= 0.0:
		return
	_reaction_left -= delta
	if _reaction_left > 0.0 or distance > 2.06 or player.global_basis.z.dot(-to_player.normalized()) < 0.53:
		return
	var response := _random.randf()
	if role != "heavy" and player.get("action") == "heavy" and response < 0.22:
		var sidestep := Vector3(-to_player.z, 0.0, to_player.x).normalized() * _flank_side
		if not _clear_step(sidestep, 1.30):
			sidestep = -sidestep
		if _clear_step(sidestep, 1.30) and try_dodge(sidestep):
			_next_attempt = maxf(_next_attempt, 0.32)
			return
	if response < (0.46 if role == "heavy" else 0.57) + minf(0.30,_read_pressure * 0.12):
		_guard_left = maxf(_guard_left, _random.randf_range(0.35, 0.57))
		_next_attempt = maxf(_next_attempt, _guard_left)


func _travel(goal: Vector3, pace: float, delta: float) -> void:
	var move := _make_room(_detour_direction(_route_direction(goal)))
	face_toward(global_position + move, _turn_speed() * delta)
	_move(move, pace, delta)


func _detour_direction(direction: Vector3) -> Vector3:
	if _detour_left > 0.0:
		var around := direction.rotated(Vector3.UP, _flank_side * 0.96)
		if _clear_step(around):
			return around
	return direction


func _route_direction(goal: Vector3) -> Vector3:
	var direct := _flat(goal - global_position).normalized()
	var nav_map := _navigation.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return direct
	if _route_left <= 0.0 or _route_goal.distance_squared_to(goal) > 1.2:
		_route_left = ROUTE_INTERVAL
		_route_goal = goal
		_uses_path = not _clear_between(global_position, goal, capsule_radius)
		if _uses_path:
			_navigation.target_position = goal
	if _uses_path and not _navigation.is_navigation_finished():
		var next := _flat(_navigation.get_next_path_position() - global_position)
		if next.length_squared() > 0.01:
			return next.normalized()
	return direct


func _make_room(move: Vector3) -> Vector3:
	if move.length_squared() < 0.01:
		return move
	for node in get_tree().get_nodes_in_group("combat_enemy"):
		var ally := node as CharacterBody3D
		if ally == null or ally == self or ally.collision_layer == 0:
			continue
		if absf(ally.global_position.y - global_position.y) > 0.8:
			continue
		var to_ally := _flat(ally.global_position - global_position)
		var distance := to_ally.length()
		if distance > ALLY_SPACE or move.dot(to_ally) < 0.06:
			continue
		var side := Vector3(-move.z, 0.0, move.x).normalized()
		if side.dot(to_ally) > 0.05:
			side = -side
		var pressure := 1.0 - smoothstep(capsule_radius + float(ally.get("capsule_radius")), ALLY_SPACE, distance)
		var steer := side * lerpf(0.24, 0.88, pressure)
		var forward := move * lerpf(0.88, 0.38, pressure)
		if _clear_step(side):
			return (forward + steer).limit_length()
		if _clear_step(-side):
			return (forward - steer).limit_length()
	return move


func _measure_progress(delta: float) -> void:
	var traveled := _flat(global_position - _last_position).dot(_last_drive.normalized())
	_last_position = global_position
	if _last_drive.length_squared() < 0.26 or traveled > delta * 0.42:
		_stuck_time = 0.0
	else:
		_stuck_time += delta
	if _stuck_time > 0.32:
		_stuck_time = 0.0
		_route_left = 0.0
		_flank_side *= -1.0
		_detour_left = 0.42
	_last_drive = Vector3.ZERO


func _move(direction: Vector3, pace: float, delta: float) -> void:
	_last_drive = direction.limit_length()
	drive(_last_drive, pace, delta)


func _clear_step(direction: Vector3, distance := 0.66) -> bool:
	if direction.length_squared() < 0.01:
		return true
	return _clear_between(global_position, global_position + direction.normalized() * distance, capsule_radius)


func _clear_between(from: Vector3, to: Vector3, width: float) -> bool:
	var side := _flat(to - from).normalized().cross(Vector3.UP) * width
	var probe_height := 0.72
	if width > 0.0 and absf(to.y - from.y) < 0.30:
		probe_height = 0.33
	var height := Vector3.UP * probe_height
	var space := get_world_3d().direct_space_state
	for offset in [Vector3.ZERO, side, -side] if width > 0.0 else [Vector3.ZERO]:
		var query := PhysicsRayQueryParameters3D.create(from + height + offset, to + height + offset, WORLD_LAYER)
		if not space.intersect_ray(query).is_empty():
			return false
	return true


func _on_impact(attacker: Node, victim: Node, kind: String, _at: Vector3) -> void:
	if seasoned and victim == self and kind in ["block","brace"]:
		_guard_left = 0.0
		_circle_left = 0.0
		_next_attempt = 0.03
		_attack_chosen = true
		_use_heavy = role == "heavy"
		return
	if attacker == self and kind in ["block", "parry", "dodge"]:
		_repelled = true
	elif victim == self and kind in ["hit", "counter", "guard_break"]:
		_interrupted = true
		if seasoned and kind == "hit":
			_read_pressure = minf(3.0,_read_pressure+1.0)
			_guard_left = 0.85 if _read_pressure > 1.2 else 0.55
		else:
			_guard_left = 0.0
		_circle_left = maxf(_circle_left, 0.22)


func _on_downed(_fighter: Node) -> void:
	_release_attack()


func _release_attack() -> void:
	if _reserved:
		_reserved = false
		if is_instance_valid(director):
			director.call("release_attack", self)


func _pace(near: bool) -> float:
	if role == "heavy":
		return 1.56 if near else 2.55
	return 2.05 if near else 3.55


func _turn_speed() -> float:
	return 5.8 if role == "heavy" else 8.4


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
