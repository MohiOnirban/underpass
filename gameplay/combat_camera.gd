extends Camera3D
## Third-person boom. A swept sphere keeps the lens and near plane outside the level.

const WALL_LAYER := 1
const BOOM_LENGTH := 4.15
const SHOULDER := 1.04
const PIVOT_HEIGHT := 1.29
const YAW_OFFSETS := [-0.62, 0.62, -0.94, 0.94]

var orbit_adjustment := 0.0
var _impact_dip := Vector2.ZERO
var _impact_velocity := Vector2.ZERO
var boom_distance := 0.0
var combat_framing := 0.0
var _paired := 0.0
var _follow := Vector3.ZERO
var _obstruction := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	top_level = true
	fov = 54.0
	near = 0.07
	far = 210.0
	var clearance := SphereShape3D.new()
	clearance.radius = 0.23
	_obstruction.shape = clearance
	_obstruction.collision_mask = WALL_LAYER
	_obstruction.margin = 0.02
	make_current()


func follow(feet: Vector3, yaw: float, pitch: float, delta: float, snap := false) -> void:
	var pivot := feet + Vector3.UP * PIVOT_HEIGHT
	if snap or pivot.distance_squared_to(_follow) > 4.0:
		_follow = pivot
		orbit_adjustment = 0.0
		boom_distance = 0.0
	else:
		var ease := 1.0 - exp(-delta * 18.0)
		_follow = _follow.lerp(pivot, ease)
		_follow = pivot + (_follow - pivot).limit_length(0.10)
	_paired = lerpf(_paired, combat_framing, 1.0-exp(-delta*5.3))
	# A side-on sightline lets the player see a nearby opponent's hands past their shoulder.
	var arm_length := lerpf(BOOM_LENGTH,3.38,_paired)
	var shoulder := lerpf(SHOULDER,2.42,_paired)
	var boom := Vector3(shoulder,sin(pitch)*BOOM_LENGTH,cos(pitch)*arm_length)
	var space := get_world_3d().direct_space_state
	var straight := _clearance(space, boom.rotated(Vector3.UP, yaw))
	var best_offset := 0.0
	if straight < BOOM_LENGTH * 0.7:
		var best_distance := straight + 0.20
		for adjustment in YAW_OFFSETS:
			var offset := float(adjustment)
			var candidate := _clearance(space, boom.rotated(Vector3.UP, yaw + offset))
			var score := candidate - absf(offset) * 0.45 - absf(offset - orbit_adjustment) * 0.30
			if score > best_distance:
				best_distance = score
				best_offset = offset
	if snap:
		orbit_adjustment = best_offset
	else:
		orbit_adjustment = move_toward(orbit_adjustment, best_offset, delta * 3.8)
	var resolved_yaw := yaw + orbit_adjustment
	var arm := boom.rotated(Vector3.UP, resolved_yaw)
	var available := straight if is_zero_approx(orbit_adjustment) else _clearance(space, arm)
	# Pull in immediately on contact and ease back out after the obstacle clears.
	boom_distance = available if snap else minf(available, lerpf(boom_distance, available, 1.0 - exp(-delta * 10.0)))
	var forward := Vector3.FORWARD.rotated(Vector3.UP, resolved_yaw)
	global_position = _follow + arm.normalized() * maxf(0.02, boom_distance)
	var room := smoothstep(0.90, 3.0, boom_distance)
	var target := _follow + forward * lerpf(0.35, 1.25, room)
	target += Vector3.RIGHT.rotated(Vector3.UP, resolved_yaw) * lerpf(0.38,0.23,_paired) * room
	# A compressed boom keeps its sightline on usable floor space.
	target.y -= lerpf(0.42, 0.0, room)
	# Only the sightline gives at contact, leaving the collision-tested lens in place.
	_impact_velocity -= (_impact_dip*180.0+_impact_velocity*19.0)*delta
	_impact_dip += _impact_velocity*delta
	target += global_basis.x*_impact_dip.x + Vector3.UP*_impact_dip.y
	look_at(target, Vector3.UP)


func impact_response(at: Vector3, strength: float) -> void:
	if not current or at.distance_squared_to(_follow) > 12.0: return
	var side := clampf((at-_follow).dot(global_basis.x),-1.0,1.0)
	_impact_velocity = Vector2(side*0.58,-0.67)*strength


func _clearance(space: PhysicsDirectSpaceState3D, offset: Vector3) -> float:
	_obstruction.transform = Transform3D(Basis.IDENTITY, _follow)
	_obstruction.motion = offset
	var contact := space.cast_motion(_obstruction)
	return maxf(0.02, offset.length() * contact[0] - 0.028)
