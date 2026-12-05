extends CharacterBody3D
## Shared physical fighter. Local +Z faces forward. Seconds and distances are game tuning.

signal downed(fighter: CharacterBody3D)
signal impact(attacker: CharacterBody3D, victim: CharacterBody3D, kind: String, at: Vector3)
signal cue(kind: String, at: Vector3)
signal equipped(id: String)

const WORLD_LAYER := 1
const PLAYER_LAYER := 4
const ENEMY_LAYER := 8
const FIGHTER_MASK := WORLD_LAYER | PLAYER_LAYER | ENEMY_LAYER
const FighterVisual := preload("res://actors/combat_visual.gd")
const STEP_HEIGHT := 0.25
const PICKUP_ARM_REACH := 0.70
const PICKUP_APPROACH_TIME := 0.68
const EQUIPMENT_TRANSFER_FRACTION := 0.44
const MAX_STAMINA := 100.0
const ENEMY_MAX_HP := 46.0
const PLAYER_MAX_HP := ENEMY_MAX_HP * 6.0
const WEAPONS := ["hands", "knife", "baton"]
const REACH := {"hands": 1.28, "knife": 1.48, "baton": 1.82}
const SWEEP_ARCS := {"hands": Vector2(0.49, 0.64), "knife": Vector2(0.55, 0.75), "baton": Vector2(0.75, 0.94)}
const SWEEP_HEIGHT := {"hands": 0.76, "knife": 0.71, "baton": 0.73}
const DAMAGE := {"hands": 15.0, "knife": 23.0, "baton": 26.0}
const ATTACKS := ["light", "light2", "heavy", "counter"]

var role := "civilian"
var weapon := "hands"
var hp := PLAYER_MAX_HP
var max_hp := PLAYER_MAX_HP
var stamina := MAX_STAMINA
var action := "idle"
var attack_phase := ""
var attack_progress := 0.0
var active := true:
	set(value):
		active = value
		if not value:
			_intent = Vector3.ZERO
			velocity = Vector3.ZERO
			_horizontal_velocity = Vector3.ZERO
			_sprinting = false
			set_guard(false)
var capsule_radius := 0.34
var capsule_height := 1.76

var _visual: FighterVisual
var _intent := Vector3.ZERO
var _horizontal_velocity := Vector3.ZERO
var _impulse := Vector3.ZERO
var _phase_elapsed := 0.0
var _duration := 0.0
var _windup := 0.0
var _contact_end := 0.0
var _strike_heavy := false
var _strike_resolved := false
var _odd_light := false
var _combo_left := 0.0
var _guard_held := false
var _parry_left := 0.0
var _parry_rearm := 0.0
var _counter_left := 0.0
var _stamina_delay := 0.0
var _tired_cue_left := 0.0
var _sprinting := false
var _sprint_exhausted := false
var _dodge_heading := Vector3.ZERO
var _turn_intent := 0.0
var _stride_distance := 0.0
var _queued_equipment := ""
var _employing := ""
var _pickup_queued := false
var _pickup_approach_left := 0.0
var pickup_point := Vector3.INF
var seasoned := false


func _ready() -> void:
	add_to_group("combat_fighters")
	if role == "heavy":
		capsule_radius = 0.40
		capsule_height = 1.88
	max_hp = PLAYER_MAX_HP if role == "civilian" else ENEMY_MAX_HP
	hp = max_hp
	collision_layer = PLAYER_LAYER if role == "civilian" else ENEMY_LAYER
	collision_mask = FIGHTER_MASK
	floor_snap_length = 0.36
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(47.0)
	safe_margin = 0.004
	var capsule := CapsuleShape3D.new()
	capsule.radius = capsule_radius
	capsule.height = capsule_height
	var collider := CollisionShape3D.new()
	collider.name = "FighterCapsule"
	collider.position.y = capsule.height * 0.5
	collider.shape = capsule
	add_child(collider)
	_visual = FighterVisual.new()
	_visual.name = "Visual"
	add_child(_visual)
	_visual.setup(role)
	_visual.equip(weapon)


func drive(direction: Vector3, speed: float, _delta: float) -> void:
	direction.y = 0.0
	_intent = direction.limit_length() * maxf(0.0, speed) if active else Vector3.ZERO


func face_toward(point: Vector3, max_turn: float = INF) -> void:
	if action == "down" or action == "hit" or action == "dodge":
		return
	if action in ATTACKS and _phase_elapsed >= _windup * 0.58:
		return
	var direction := point - global_position
	if Vector2(direction.x, direction.z).length_squared() > 0.0001:
		var heading := atan2(direction.x, direction.z)
		if action == "idle" and not is_inf(max_turn):
			_turn_intent = angle_difference(rotation.y, heading)
		rotation.y = heading if is_inf(max_turn) else rotate_toward(rotation.y, heading, max_turn)


func is_busy() -> bool:
	return action != "idle" and action != "guard"


func attack_reach(heavy: bool) -> float:
	return float(REACH[weapon]) + (0.16 if heavy else 0.0) + (0.12 if role == "heavy" else 0.0)


func try_attack(heavy: bool, aim := Vector3.ZERO) -> bool:
	if not active or hp <= 0.0 or (is_busy() and action != "parry"):
		return false
	var counter := _counter_left > 0.0
	var cost := 8.0 if counter else (24.0 if heavy else 11.0)
	if stamina < cost:
		_cue_tired()
		return false
	var strike := "heavy" if heavy else ("light2" if _odd_light and _combo_left > 0.0 else "light")
	if counter:
		strike = "counter"
		_counter_left = 0.0
	_strike_heavy = heavy or counter
	_odd_light = strike == "light"
	_combo_left = 1.05
	_strike_resolved = false
	_parry_left = 0.0
	var timing := _attack_timing(strike)
	_windup = timing.x
	_contact_end = timing.x + timing.y
	_spend_stamina(cost)
	_enter_action(strike, _contact_end + timing.z, aim)
	attack_phase = "windup"
	cue.emit("windup", global_position + Vector3.UP * 1.1)
	return true


func try_dodge(direction: Vector3) -> bool:
	if not active or hp <= 0.0 or (is_busy() and action != "parry"):
		return false
	if stamina < 22.0:
		_cue_tired()
		return false
	direction.y = 0.0
	_dodge_heading = direction.normalized() if direction.length_squared() > 0.01 else -global_basis.z
	_parry_left = 0.0
	_spend_stamina(22.0)
	_enter_action("dodge", 0.43, global_basis.inverse() * _dodge_heading)
	cue.emit("dodge", global_position)
	return true


func set_guard(held: bool) -> void:
	if _guard_held == held:
		return
	_guard_held = held and active and hp > 0.0
	if is_busy():
		return
	if _guard_held:
		_parry_left = 0.16 if role == "civilian" and _parry_rearm <= 0.0 else 0.0
		if _parry_left > 0.0:
			_parry_rearm = 0.25
		_enter_action("guard", 0.0)
		cue.emit("guard", global_position)
	else:
		_parry_left = 0.0
		_enter_action("idle", 0.0)


func set_weapon(id: String) -> void:
	if id not in WEAPONS:
		return
	if not is_node_ready():
		weapon = id
		return
	if action == "down":
		return
	_queued_equipment = id
	if not is_busy():
		_start_equipment()


func handling_weapon() -> String:
	return _employing if not _employing.is_empty() else weapon


func show_pickup(id: String = "", at := Vector3.INF) -> void:
	if active and hp > 0.0:
		_pickup_queued = true
		if id in WEAPONS:
			_queued_equipment = id
		pickup_point = at
		if not is_busy():
			_start_equipment()


func update_pickup_target(at: Vector3) -> void:
	if action == "pickup" and at.is_finite():
		pickup_point = at
		_visual.set_pickup_target(pickup_point)


func _physics_process(delta: float) -> void:
	if not active:
		if action == "down" and is_instance_valid(_visual) and _phase_elapsed < 1.24:
			_phase_elapsed += delta
			_visual.motion(0.0, delta)
		return
	if action == "down" and _phase_elapsed > 1.24 and is_on_floor():
		# The landed body retains its final skinned pose and world transform.
		set_physics_process(false)
		return
	var before := global_position
	var previous_time := _phase_elapsed
	_phase_elapsed += delta
	_parry_left = maxf(0.0, _parry_left - delta)
	_parry_rearm = maxf(0.0, _parry_rearm - delta)
	_counter_left = maxf(0.0, _counter_left - delta)
	_combo_left = maxf(0.0, _combo_left - delta)
	_tired_cue_left = maxf(0.0, _tired_cue_left - delta)
	_move_body(delta)
	if action in ATTACKS:
		_advance_attack(before, previous_time)
	elif _pickup_approach_left > 0.0:
		_advance_pickup_approach(delta)
	if _duration > 0.0 and _phase_elapsed >= _duration and action != "down":
		_enter_action("guard" if _guard_held else "idle", 0.0)
	if not is_busy() and (not _queued_equipment.is_empty() or _pickup_queued):
		_start_equipment()
	_stamina_delay = maxf(0.0, _stamina_delay - delta)
	if hp > 0.0 and _stamina_delay <= 0.0 and not _sprinting:
		var recovery := 13.0 if action == "guard" else 27.0
		stamina = minf(MAX_STAMINA, stamina + recovery * delta)
	var travel := global_position - before
	travel.y = 0.0
	var speed := travel.length() / delta
	var local_direction := global_basis.inverse() * travel.normalized()
	if is_instance_valid(_visual):
		_visual.set_locomotion_grounded(is_on_floor(), _turn_intent)
		_visual.motion(speed, delta, local_direction)
	# The wrist now carries the pose for this physics tick. Transfer ownership
	# only after that pose is visible, so the floor and held models agree.
	if action in ["pickup","equip"] and _duration > 0.0 and not _employing.is_empty() and _phase_elapsed >= _duration * EQUIPMENT_TRANSFER_FRACTION:
		weapon = _employing
		_employing = ""
		_visual.transfer_weapon(weapon)
		equipped.emit(weapon)
	if is_on_floor() and not is_busy() and travel.length_squared() > 0.00002:
		_stride_distance += travel.length()
		var stride := _footstep_spacing(speed, local_direction)
		if _stride_distance >= stride:
			_stride_distance -= stride
			cue.emit("sprint" if _sprinting else "step", global_position)
	_intent = Vector3.ZERO
	_turn_intent = 0.0


func _footstep_spacing(speed: float, local_direction: Vector3) -> float:
	var spacing := 1.255 if speed >= 2.7 and action == "idle" else 0.67
	if local_direction.z < -0.40:
		spacing = 0.465
	elif absf(local_direction.x) > 0.80:
		spacing = 0.51
	return spacing * (1.1 if role == "heavy" else 1.0)


func _attack_timing(strike: String) -> Vector3:
	# Windup, contact, recovery. Opposition deliberately shows longer windups.
	if strike == "counter":
		return Vector3(0.18, 0.10, 0.23)
	if role == "heavy":
		return Vector3(0.62, 0.14, 0.55) if _strike_heavy else Vector3(0.43, 0.12, 0.37)
	if role == "standard":
		return Vector3(0.47, 0.13, 0.42) if _strike_heavy else Vector3(0.31, 0.10, 0.28)
	return Vector3(0.31, 0.13, 0.37) if _strike_heavy else Vector3(0.16, 0.09, 0.22)


func _opponent_range(aim: Vector3) -> float:
	# Short captured alternatives are reserved for a nearby body in the
	# current attack arc. Their selection does not extend the physical sweep.
	var nearest := INF
	var heading := global_basis.z if aim.is_zero_approx() else aim.normalized()
	var center := global_position + Vector3.UP * 0.98
	var space := get_world_3d().direct_space_state
	for opponent in get_tree().get_nodes_in_group("combat_fighters"):
		if (opponent.role == "civilian") == (role == "civilian") or not opponent.active or opponent.hp <= 0.0:
			continue
		var offset: Vector3 = opponent.global_position - global_position
		if absf(offset.y) > 0.60:
			continue
		offset.y = 0.0
		var distance := offset.length()
		if distance > 1.25 or distance >= nearest or heading.dot(offset.normalized()) < 0.88:
			continue
		var ray := PhysicsRayQueryParameters3D.create(center, opponent.global_position + Vector3.UP * 0.98, WORLD_LAYER)
		if space.intersect_ray(ray).is_empty():
			nearest = distance
	return nearest


func _move_body(delta: float) -> void:
	var desired := _intent
	if stamina >= 15.0:
		_sprint_exhausted = false
	_sprinting = action == "idle" and role == "civilian" and desired.length() > 3.7
	if _sprinting:
		if stamina <= 5.0 or _sprint_exhausted:
			if not _sprint_exhausted:
				_sprint_exhausted = true
				_cue_tired()
			desired = desired.limit_length(2.4)
			_sprinting = false
		else:
			_spend_stamina(9.5 * delta)
	if action in ATTACKS:
		# A short forward weight shift is capped by the body collider.
		var lift_off := _windup * 0.58
		var step := smoothstep(lift_off, _windup, _phase_elapsed)
		step *= 1.0 - smoothstep(_windup, _contact_end + 0.06, _phase_elapsed)
		var forward := global_basis.z
		var approach := maxf(0.0, desired.dot(forward)) * (1.0 - smoothstep(_windup, _contact_end, _phase_elapsed))
		desired = forward * (approach * 0.22 + step * (2.35 if _strike_heavy else 1.7))
	elif _pickup_approach_left > 0.0:
		face_toward(pickup_point, 10.0 * delta)
		var toward := pickup_point - global_position
		toward.y = 0.0
		desired = toward.normalized() * clampf((toward.length() - 0.52) * 6.4, 0.0, 2.1)
	elif action == "pickup" and pickup_point.is_finite():
		if _phase_elapsed < _duration * EQUIPMENT_TRANSFER_FRACTION and _pickup_distance() > 0.12:
			face_toward(pickup_point,13.0*delta)
		desired = Vector3.ZERO
	elif action == "dodge":
		var fraction := _phase_elapsed / _duration
		desired = _dodge_heading * 6.1 * (1.0 - smoothstep(0.15, 0.98, fraction))
	elif action == "guard" or action == "parry":
		desired = desired.limit_length(1.55)
	elif is_busy():
		desired = Vector3.ZERO
	var acceleration := 8.5 if not is_on_floor() else (29.0 if action == "dodge" else 20.0)
	if desired.length_squared() < 0.01:
		acceleration = 24.0
	_horizontal_velocity = _horizontal_velocity.move_toward(desired, acceleration * delta)
	var horizontal := _horizontal_velocity + _impulse
	_impulse = _impulse.move_toward(Vector3.ZERO, 13.0 * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if is_on_floor():
		velocity.y = 0.0
		_try_step(horizontal * delta)
	else:
		velocity.y = maxf(velocity.y - 18.0 * delta, -23.0)
	move_and_slide()
	if is_on_wall():
		# Remove pressure into walls without slowing movement along them.
		var normal := get_wall_normal()
		normal.y = 0.0
		if normal.length_squared() > 0.05:
			normal = normal.normalized()
			if _horizontal_velocity.dot(normal) < 0.0:
				_horizontal_velocity = _horizontal_velocity.slide(normal)
			if _impulse.dot(normal) < 0.0:
				_impulse = _impulse.slide(normal)


func _try_step(motion: Vector3) -> void:
	if motion.length_squared() < 0.000025:
		return
	var obstacle := KinematicCollision3D.new()
	if not test_move(global_transform, motion, obstacle) or obstacle.get_normal().y >= cos(floor_max_angle):
		return
	var body := obstacle.get_collider() as CollisionObject3D
	if body == null or (body.collision_layer & WORLD_LAYER) == 0:
		return
	var lift := Vector3.UP * STEP_HEIGHT
	if test_move(global_transform, lift):
		return
	var elevated := global_transform.translated(lift)
	var advance := motion + motion.normalized() * 0.075
	if test_move(elevated, advance):
		return
	var landing := KinematicCollision3D.new()
	if test_move(elevated.translated(advance), -lift, landing) and landing.get_normal().y >= cos(floor_max_angle):
		global_position += lift


func _advance_attack(before: Vector3, previous_time: float) -> void:
	attack_progress = clampf(_phase_elapsed / _duration, 0.0, 1.0)
	if _phase_elapsed < _windup:
		return
	attack_phase = "active" if _phase_elapsed <= _contact_end else "recovery"
	if previous_time < _windup:
		cue.emit("swing", global_position + Vector3.UP * (capsule_height * 0.68))
	if not _strike_resolved and previous_time <= _contact_end:
		_sweep_attack(before, previous_time)


func _sweep_attack(before: Vector3, previous_time: float) -> void:
	var span := _contact_end - _windup
	var start := clampf((previous_time - _windup) / span, 0.0, 1.0)
	var finish := clampf((_phase_elapsed - _windup) / span, 0.0, 1.0)
	var arcs: Vector2 = SWEEP_ARCS[weapon]
	var arc := arcs.y if _strike_heavy else arcs.x
	var samples := maxi(1, ceili((finish - start) * arc * 2.0 / 0.11))
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = FIGHTER_MASK
	query.exclude = [get_rid()]
	query.hit_from_inside = true
	var sweep_direction := -1.0 if action == "light2" else 1.0
	var extent := attack_reach(_strike_heavy) - 0.30
	var height := capsule_height * float(SWEEP_HEIGHT[weapon])
	for index in range(samples + 1):
		var fraction := lerpf(start, finish, float(index) / float(samples))
		var sample_time := lerpf(_windup, _contact_end, fraction)
		var movement := inverse_lerp(previous_time, _phase_elapsed, sample_time)
		var root := before.lerp(global_position, clampf(movement, 0.0, 1.0))
		var heading := global_basis.z.rotated(Vector3.UP, lerpf(-arc, arc, fraction) * sweep_direction)
		var center := root + Vector3.UP * (capsule_height * 0.62)
		# The active edge is shorter near the windup and follow-through poses.
		var tip := root + heading * (extent - 0.13 * absf(2.0 * fraction - 1.0))
		tip.y += height + (lerpf(0.12, -0.10, fraction) if _strike_heavy else 0.0)
		for vertical_tolerance in [0.0, -0.16, 0.14]:
			query.from = center
			query.to = tip + Vector3.UP * float(vertical_tolerance)
			var contact := space.intersect_ray(query)
			var victim = contact.get("collider")
			if victim == null or not victim.has_method("_receive_strike"):
				continue
			if (role == "civilian") == (victim.role == "civilian") or not victim.active or victim.hp <= 0.0:
				continue
			_strike_resolved = true
			_resolve_contact(victim, contact["position"])
			return


func _resolve_contact(victim: CharacterBody3D, at: Vector3) -> void:
	var damage: float = DAMAGE[weapon]
	if action == "counter":
		damage *= 1.95
	elif _strike_heavy:
		damage *= 1.64
	elif action == "light2":
		damage *= 1.15
	if role != "civilian":
		damage *= 0.64 if role == "standard" else 0.79
	var countering := action == "counter"
	var result: String = victim._receive_strike(self, damage, _strike_heavy, countering)
	if result == "parry":
		_take_recoil(victim, 0.52, 1.8)
	impact.emit(self, victim, result, at)
	if victim.hp <= 0.0:
		victim.downed.emit(victim)


func _receive_strike(attacker: CharacterBody3D, damage: float, heavy: bool, countering: bool) -> String:
	if action == "dodge" and _phase_elapsed >= 0.045 and _phase_elapsed <= 0.28:
		return "dodge"
	var incoming := attacker.global_position - global_position
	incoming.y = 0.0
	var facing := incoming.normalized().dot(global_basis.z) >= 0.27
	if action == "guard" and facing and not countering and _parry_left > 0.0 and stamina >= 5.0:
		_spend_stamina(5.0)
		_parry_left = 0.0
		_counter_left = 0.66
		_enter_action("parry", 0.21)
		return "parry"
	# A planted veteran's shoulder absorbs a frontal jab during the committed part
	# of a heavy swing. A flank, heavy blow or timed counter still interrupts it.
	if seasoned and role == "heavy" and action == "heavy" and facing and not heavy and _phase_elapsed > 0.14 and _phase_elapsed < _contact_end:
		var absorbed := damage * 0.37
		if hp > absorbed:
			hp -= absorbed
			return "brace"
	if seasoned and role == "heavy" and facing and not heavy:
		damage *= 0.76
	var kind := "counter" if countering else "hit"
	if action == "guard" and facing:
		var guard_cost := 25.0 if heavy else 12.0
		_parry_left = 0.0
		if stamina >= guard_cost:
			_spend_stamina(guard_cost)
			_impulse = -incoming.normalized() * (1.5 if heavy else 0.65)
			if is_instance_valid(_visual):
				_visual.perform_block(heavy)
			return "block"
		_spend_stamina(stamina)
		kind = "guard_break"
		damage *= 0.72
	hp = maxf(0.0, hp - damage)
	var reaction_time := 0.37 if heavy else 0.24
	if kind == "guard_break":
		reaction_time = 0.62
	var severity := "strong" if heavy else "normal"
	if kind == "guard_break":
		severity = "guard_break"
	elif attacker._visual.is_sweep_strike():
		severity = "sweep"
	_take_recoil(attacker, reaction_time, 2.55 if heavy else 1.42, severity)
	return kind


func _take_recoil(from: CharacterBody3D, seconds: float, force: float, severity := "") -> void:
	var direction := global_position - from.global_position
	direction.y = 0.0
	_impulse = direction.normalized() * force
	_counter_left = 0.0
	_parry_left = 0.0
	var interrupted_equip := not _employing.is_empty()
	if interrupted_equip:
		if action != "pickup" and _queued_equipment.is_empty():
			_queued_equipment = _employing
		_employing = ""
	if hp <= 0.0:
		collision_layer = 0
		collision_mask = WORLD_LAYER
		_enter_action("down", 0.76, global_basis.inverse() * direction.normalized(), severity)
		cue.emit("down", global_position)
	else:
		_enter_action("hit", seconds, global_basis.inverse() * direction.normalized(), severity)
	if interrupted_equip and is_instance_valid(_visual):
		_visual.equip(weapon)


func _spend_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_stamina_delay = 0.48


func _cue_tired() -> void:
	if _tired_cue_left <= 0.0:
		_tired_cue_left = 0.32
		cue.emit("tired", global_position + Vector3.UP)


func _start_equipment() -> void:
	if _queued_equipment == weapon and not _pickup_queued:
		_queued_equipment = ""
		return
	var next := "pickup" if _pickup_queued else "equip"
	_pickup_queued = false
	_employing = _queued_equipment
	_queued_equipment = ""
	_parry_left = 0.0
	if next == "pickup" and pickup_point.is_finite() and _pickup_distance() > PICKUP_ARM_REACH:
		_pickup_approach_left = PICKUP_APPROACH_TIME
		_enter_action("pickup", 0.0)
		return
	_begin_hand_transfer(next)


func _pickup_distance() -> float:
	var offset := pickup_point - global_position
	return Vector2(offset.x, offset.z).length()


func _advance_pickup_approach(delta: float) -> void:
	_pickup_approach_left = maxf(0.0, _pickup_approach_left - delta)
	if _pickup_distance() <= PICKUP_ARM_REACH:
		_pickup_approach_left = 0.0
		_begin_hand_transfer("pickup")
	elif _pickup_approach_left <= 0.0:
		# The director releases the claim when there is no active reach.
		_employing = ""
		_enter_action("guard" if _guard_held else "idle", 0.0)


func _begin_hand_transfer(next: String) -> void:
	if next == "pickup":
		_visual.set_pickup_target(pickup_point)
	_enter_action(next, 0.63 if next == "pickup" else 0.43)
	cue.emit(next, global_position)


func _enter_action(next: String, duration: float, direction := Vector3.ZERO, severity := "") -> void:
	action = next
	_phase_elapsed = 0.0
	_duration = duration
	if next != "pickup":
		_pickup_approach_left = 0.0
	if next not in ATTACKS:
		attack_phase = ""
		attack_progress = 0.0
	if is_instance_valid(_visual):
		if next in ATTACKS:
			var sprint_entry := _sprinting and _intent.dot(global_basis.z) > 3.0
			var close_range := _opponent_range(direction) if weapon == "hands" and next != "light" else INF
			_visual.perform_attack(next, duration, _windup / duration, _contact_end / duration, sprint_entry,
				close_range)
		elif next == "equip":
			_visual.perform_equip(_employing, duration)
		elif next == "dodge":
			_visual.perform_dodge(duration, direction, _sprinting)
		elif next == "parry":
			_visual.perform_parry(duration)
		elif next in ["hit", "down"]:
			_visual.perform_reaction(next, duration, direction, severity, hp <= max_hp * 0.22)
		else:
			_visual.perform("idle" if _pickup_approach_left > 0.0 else next, duration, direction)
