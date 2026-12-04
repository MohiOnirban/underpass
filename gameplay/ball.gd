extends RigidBody3D

const RADIUS := 0.22
const COMPANION_REACH := 1.05
const KICK_SPEED := 5.4
const RETURN_SPEED := 4.35

enum Pass { IDLE, OUTBOUND, RETURNING }

var _pass := Pass.IDLE
var _spawn_position := Vector3.ZERO
var _kick_origin := Vector3.ZERO
var _return_origin := Vector3.ZERO
var _return_direction := Vector3.ZERO
var _saved_velocity := Vector3.ZERO
var _saved_spin := Vector3.ZERO
var _kicker: Node3D
var _pass_time := 0.0


func _ready() -> void:
	add_to_group("football")
	set_meta("action_id", "ball")
	mass = 0.39
	collision_mask = 1
	gravity_scale = 1.0
	linear_damp = 0.65
	angular_damp = 1.4
	continuous_cd = true
	var surface := PhysicsMaterial.new()
	surface.friction = 0.72
	surface.bounce = 0.16
	physics_material_override = surface

	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	var collision := CollisionShape3D.new()
	collision.shape = sphere
	add_child(collision)
	_make_cover()
	_spawn_position = global_position
	Run.mode_changed.connect(_update_availability)
	Run.chapter_changed.connect(_on_chapter_changed)
	_update_availability()


func reset_ball(at: Vector3) -> void:
	_spawn_position = at
	global_position = at
	global_rotation = Vector3.ZERO
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_saved_velocity = Vector3.ZERO
	_saved_spin = Vector3.ZERO
	_pass = Pass.IDLE
	_kicker = null
	sleeping = false
	reset_physics_interpolation()


func kick(player: Node3D) -> void:
	if freeze or Run.mode != "play" or Run.chapter < 3:
		return
	var to_ball := _horizontal(global_position - player.global_position)
	var direction := _horizontal(-player.global_basis.z).normalized()
	var companion := get_tree().get_first_node_in_group("ivo") as Node3D
	if is_instance_valid(companion) and Run.chapter == 3:
		var to_companion := _horizontal(companion.global_position - global_position)
		if to_companion.length() > 0.15 and _clear_to_companion(companion):
			direction = to_companion.normalized()
	elif direction.dot(to_ball.normalized()) < 0.3:
		direction = to_ball.normalized()
	_kicker = player
	_kick_origin = global_position
	_pass = Pass.OUTBOUND
	_pass_time = 0.0
	_launch(direction, KICK_SPEED, 0.85)
	Run.sfx("kick", global_position)


func _physics_process(delta: float) -> void:
	if freeze or Run.mode != "play":
		return
	if global_position.y < _spawn_position.y - 6.0:
		reset_ball(_spawn_position)
		return
	if _pass == Pass.IDLE:
		return
	_pass_time += delta
	if _pass == Pass.OUTBOUND:
		_check_companion_return()
		if _pass == Pass.OUTBOUND and _pass_time > 5.0:
			_pass = Pass.IDLE
	elif _pass == Pass.RETURNING:
		_check_return_progress()


func _check_companion_return() -> void:
	if _pass_time < 0.12 or _horizontal(global_position - _kick_origin).length() < 0.24:
		return
	var companion := get_tree().get_first_node_in_group("ivo") as Node3D
	if not is_instance_valid(companion) or not companion.is_visible_in_tree():
		return
	var feet := companion.global_position
	if _horizontal(feet - global_position).length() > COMPANION_REACH:
		return
	if absf(feet.y - global_position.y) > 0.63 or not _clear_to_companion(companion):
		return
	if companion.has_method("football_kick"):
		companion.call("football_kick")
	var receiver := _kicker.global_position if is_instance_valid(_kicker) else _kick_origin
	_return_direction = _horizontal(receiver - global_position).normalized()
	if _return_direction.length_squared() < 0.5:
		_return_direction = _horizontal(_kick_origin - global_position).normalized()
	_return_origin = global_position
	_pass_time = 0.0
	_pass = Pass.RETURNING
	_launch(_return_direction, RETURN_SPEED, 0.70)
	Run.sfx("return", global_position)


func _check_return_progress() -> void:
	var travel := _horizontal(global_position - _return_origin)
	if travel.dot(_return_direction) >= 0.55:
		_pass = Pass.IDLE
		if Run.chapter == 3:
			Run.act("pass_return")
	elif _pass_time > 2.0:
		_pass = Pass.IDLE


func _clear_to_companion(companion: Node3D) -> bool:
	var target := companion.global_position + Vector3.UP * RADIUS
	var query := PhysicsRayQueryParameters3D.create(global_position, target, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _horizontal(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _launch(direction: Vector3, speed: float, lift: float) -> void:
	sleeping = false
	linear_velocity = direction * speed + Vector3.UP * lift
	angular_velocity = Vector3.UP.cross(direction) * 12.0


func _on_chapter_changed(_chapter: int) -> void:
	_update_availability()


func _update_availability() -> void:
	var present: bool = Run.chapter >= 3
	var should_freeze: bool = not present or Run.mode != "play"
	visible = present
	collision_layer = 2 if present else 0
	if freeze == should_freeze:
		return
	if should_freeze:
		_saved_velocity = linear_velocity
		_saved_spin = angular_velocity
	freeze = should_freeze
	if not freeze:
		linear_velocity = _saved_velocity
		angular_velocity = _saved_spin


func _make_cover() -> void:
	var cover := Node3D.new()
	cover.scale = Vector3(1.0, 0.91, 1.0)
	cover.rotation_degrees = Vector3(12, 8, -17)
	add_child(cover)

	var shell := SphereMesh.new()
	shell.radius = RADIUS
	shell.height = RADIUS * 2.0
	shell.radial_segments = 32
	shell.rings = 16
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.64, 0.59, 0.44)
	leather.roughness = 0.86
	var body := MeshInstance3D.new()
	body.mesh = shell
	body.material_override = leather
	cover.add_child(body)

	var gold := (1.0 + sqrt(5.0)) * 0.5
	var panels := SurfaceTool.new()
	panels.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sign_a in [-1.0, 1.0]:
		for sign_b in [-1.0, 1.0]:
			_add_panel(panels, Vector3(0.0, sign_a, sign_b * gold).normalized())
			_add_panel(panels, Vector3(sign_b * gold, 0.0, sign_a).normalized())
			_add_panel(panels, Vector3(sign_a, sign_b * gold, 0.0).normalized())
	var charcoal := StandardMaterial3D.new()
	charcoal.albedo_color = Color(0.16, 0.18, 0.16)
	charcoal.roughness = 0.96
	charcoal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var patches := MeshInstance3D.new()
	patches.mesh = panels.commit()
	patches.material_override = charcoal
	cover.add_child(patches)


func _add_panel(surface: SurfaceTool, center: Vector3) -> void:
	var tangent := center.cross(Vector3.UP).normalized()
	var side := center.cross(tangent)
	var last_corner := center + tangent * 0.29
	for edge in range(1, 6):
		var angle := TAU * float(edge) / 5.0
		var corner := center + (tangent * cos(angle) + side * sin(angle)) * 0.29
		var inner_a := center.lerp(last_corner, 0.5)
		var inner_b := center.lerp(corner, 0.5)
		var outer_mid := last_corner.lerp(corner, 0.5)
		_panel_triangle(surface, center, inner_a, inner_b)
		_panel_triangle(surface, inner_a, last_corner, outer_mid)
		_panel_triangle(surface, inner_a, outer_mid, inner_b)
		_panel_triangle(surface, inner_b, outer_mid, corner)
		last_corner = corner


func _panel_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for vertex: Vector3 in [a, b, c]:
		var normal := vertex.normalized()
		surface.set_normal(normal)
		surface.add_vertex(normal * (RADIUS + 0.0026))
