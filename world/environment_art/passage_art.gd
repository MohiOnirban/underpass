extends RefCounted
## Surface deterioration and fixtures. These additions use visual meshes only.

const DAMP := preload("res://world/environment_art/damp.gdshader")
const SERVICE_TOOLBOX := preload("res://world/environment_art/props/toolbox.glb")
const UTILITY_BOX := preload("res://world/environment_art/props/utility_box.glb")
const MILITARY_CASE := preload("res://world/environment_art/props/closed_case.glb")
const LADDER := preload("res://world/environment_art/props/ladder.glb")
const CAGED_LIGHT := preload("res://world/environment_art/props/caged_sconce.glb")
const FLUORESCENT := preload("res://world/environment_art/props/fluorescent.glb")

var _rng := RandomNumberGenerator.new()
var _wet: ShaderMaterial
var _damp: ShaderMaterial
var _spall: ShaderMaterial


func assemble(level: Node3D, passage: Node3D, damage: Node3D) -> void:
	_rng.seed = 29148
	var aggregate: Texture2D = preload("res://world/environment_art/materials/chipped_concrete/color.jpg")
	_wet = _condition(aggregate, Color("534b42"), true)
	_damp = _condition(aggregate, Color("4d4233"), false)
	_spall = _condition(aggregate, Color("827564"), false)
	_passage_wear(level, passage)
	_service(level, passage)
	_service_overhead(level, passage)
	_stair_wear(level, passage, -1)
	_stair_wear(level, passage, 1)
	_shock_damage(level, damage)
	_landing_overhead(level, passage, damage)


func fluorescent(level: Node3D, parent: Node3D, center: Vector3, emergency: bool) -> MeshInstance3D:
	var unit := _prop(parent, FLUORESCENT, center - Vector3.UP * 0.064, PI / 2.0,
		Vector3(1.58, 1.65, 1.85))
	# One translucent diffuser is set into its metal tray. The ceiling attaches to the folded rear bracket.
	level._box(parent, center + Vector3.UP * 0.058, Vector3(0.22, 0.087, 1.05), "iron")
	for z in [-0.56, 0.56]:
		level._box(parent, center + Vector3(0, 0.011, z), Vector3(0.17, 0.064, 0.095), "iron")
	unit.name = "StripFixture"
	return level._box(parent, center - Vector3.UP * 0.069, Vector3(0.048, 0.016, 1.38),
		"nightlight" if emergency else "light")


func sconce(parent: Node3D, pos: Vector3, yaw: float, scale_factor := 1.0) -> void:
	var fixture := _prop(parent, CAGED_LIGHT, pos, yaw, Vector3.ONE * scale_factor)
	fixture.name = "WeatheredConduitSconce"


func damaged_shutter(level: Node3D, parent: Node3D) -> void:
	const X_RES := 34
	const Y_RES := 144
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(Y_RES + 1):
		for column in range(X_RES + 1):
			var uv := Vector2(float(column) / X_RES, float(row) / Y_RES)
			var x := lerpf(-4.02, 4.02, uv.x)
			var y := lerpf(0.055, 3.02, uv.y)
			var slat := cos(uv.y * TAU * 15.0)
			var impact := 1.0 - smoothstep(0.0, 1.0, Vector2((x + 0.88) * 0.42, (y - 1.17) * 1.2).length())
			var rip := 1.0 - smoothstep(0.0, 1.0, Vector2((x - 2.08) * 0.75, (y - 0.42) * 1.7).length())
			var z := -17.54 + 0.043 * slat + impact * (0.15 + 0.045 * sin(y * 14.0)) - rip * 0.23
			surface.set_uv(uv)
			surface.add_vertex(Vector3(x, y + rip * 0.12 * sin(x * 5.7), z))
	for row in range(Y_RES):
		for column in range(X_RES):
			var index := row * (X_RES + 1) + column
			for offset in [0, X_RES + 1, 1, 1, X_RES + 1, X_RES + 2]:
				surface.add_index(index + offset)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.name = "BuckledRollingShutter"
	mesh.mesh = surface.commit()
	mesh.material_override = level._surfaces["iron"]
	parent.add_child(mesh)
	# The scored lower section hangs behind the ridged incident side.
	level._box(parent, Vector3(0, 1.49, -17.68), Vector3(8.04, 2.99, 0.035), "iron")
	for y in [0.26, 0.48, 1.73, 2.77]:
		level._box(parent, Vector3(0, y, -17.47), Vector3(7.92, 0.034, 0.066), "rust")


func _passage_wear(level: Node3D, parent: Node3D) -> void:
	for data in [
		[Vector3(-3.69, 0.0028, 8.47), Vector2(1.70, 1.03), 0.88],
		[Vector3(3.45, 0.003, 9.07), Vector2(1.92, 1.42), -0.4],
		[Vector3(-2.45, 0.0026, 5.77), Vector2(1.30, 0.57), 0.70],
		[Vector3(2.70, 0.0029, 3.2), Vector2(1.73, 0.65), 0.31],
		[Vector3(3.63, 0.0029, -8.73), Vector2(2.11, 0.98), 0.21],
		[Vector3(-3.48, 0.0029, -8.81), Vector2(1.62, 0.84), 0.55],
		[Vector3(2.55, 0.0029, -13.38), Vector2(1.29, 0.75), -0.7],
		[Vector3(-3.54, 0.0030, -14.04), Vector2(2.23, 1.11), -0.15],
		[Vector3(2.08, 0.0027, -16.71), Vector2(1.85, 0.94), -0.12],
		[Vector3(-0.79, 0.0027, -15.55), Vector2(1.23, 1.01), 0.27],
	]:
		_overlay(parent, data[0], data[1], Vector3(-PI / 2.0, data[2], 0), _wet)
	for data in [
		[Vector3(-4.781, 0.34, 1.22), Vector2(2.91, 0.83)],
		[Vector3(-4.780, 2.46, 0.23), Vector2(1.57, 1.22)],
		[Vector3(-4.778, 2.67, -1.41), Vector2(2.62, 1.2)],
		[Vector3(-4.781, 0.64, -4.55), Vector2(3.53, 1.34)],
		[Vector3(-4.778, 1.19, 6.3), Vector2(2.51, 2.26)],
		[Vector3(-4.778, 2.81, 10.98), Vector2(3.2, 1.2)],
		[Vector3(-4.781, 0.65, -10.04), Vector2(3.8, 1.61)],
	]:
		_overlay(parent, data[0], data[1], Vector3(0, PI / 2.0, 0), _damp)
	for data in [
		[Vector3(4.780, 0.66, 2.30), Vector2(3.72, 2.31)],
		[Vector3(4.780, 1.70, 7.67), Vector2(2.41, 1.13)],
		[Vector3(4.780, 2.39, -15.37), Vector2(2.36, 1.64)],
	]:
		_overlay(parent, data[0], data[1], Vector3(0, -PI / 2.0, 0), _damp)
	for item in [
		[Vector3(-4.78, 0.49, 1.70), Vector2(0.33, 0.53), 1.0],
		[Vector3(-4.78, 2.45, -1.50), Vector2(0.59, 0.30), 1.0],
		[Vector3(-4.78, 0.26, -4.03), Vector2(0.68, 0.34), 1.0],
		[Vector3(4.78, 0.51, 6.18), Vector2(0.63, 0.46), -1.0],
		[Vector3(4.78, 2.22, -15.62), Vector2(0.83, 0.48), -1.0],
	]:
		_spalled_panel(level, parent, item[0], item[1], item[2])
	for side in [-1.0, 1.0]:
		for z in [-16.32, -10.21, 7.82, 15.11]:
			var bolt: Vector3 = Vector3(side * 4.665, 2.83, z)
			level._box(parent, bolt, Vector3(0.27, 0.31, 0.063), "iron")
			level._rod(parent, bolt - Vector3(0, 0.16, 0), bolt + Vector3(0, 0.25, side * 0.11), 0.031, "iron")
			level._rod(parent, bolt + Vector3(0, 0.25, side * 0.11),
				bolt + Vector3(-side * 0.16, 0.39, side * 0.11), 0.031, "iron")
	var recessed := Vector3(-4.74, 2.43, 8.61)
	sconce(parent, recessed + Vector3(0.12, -0.12, 0), PI / 2.0, 0.82)
	level._light(recessed + Vector3(0.27, 0.04, 0), Color("e8bb82"), 0.56, 2.95)


func _service(level: Node3D, parent: Node3D) -> void:
	_prop(parent, UTILITY_BOX, Vector3(13.51, 0.24, -5.22), -PI / 2.0, Vector3(1.11, 1.06, 0.91))
	_prop(parent, SERVICE_TOOLBOX, Vector3(8.78, 1.064, -8.46), 0.25, Vector3(0.96, 0.83, 0.80))
	_prop(parent, MILITARY_CASE, Vector3(6.68, 0.005, -9.68), 0.10, Vector3(0.87, 0.90, 0.88))
	_prop(parent, LADDER, Vector3(13.53, 0.13, -8.84), -PI / 2.0, Vector3(0.78, 1.57, 0.74)).rotation.z = -0.132
	level._rod(parent, Vector3(11.48, 1.74, -9.96), Vector3(11.48, 2.88, -9.96), 0.026, "iron")
	level._rod(parent, Vector3(11.70, 1.74, -9.96), Vector3(11.70, 2.88, -9.96), 0.018, "rust")
	level._rod(parent, Vector3(11.48, 2.88, -9.96), Vector3(6.54, 2.88, -9.96), 0.026, "iron")
	level._rod(parent, Vector3(11.70, 2.88, -9.94), Vector3(13.57, 2.88, -9.94), 0.018, "rust")
	for x in [6.65, 7.52, 10.04, 11.40, 12.44, 13.23]:
		level._box(parent, Vector3(x, 2.88, -9.976), Vector3(0.09, 0.13, 0.051), "iron")
	_screw_plate(level, parent, Vector3(11.67, 1.29, -9.72), Vector2(0.91, 0.87))
	for x in [11.94, 12.59, 13.15]:
		for y in [1.07, 1.94, 2.28]:
			level._cylinder(parent, Vector3(x, y, -4.5), 0.145, 0.145, 0.102, "iron")
		level._rod(parent, Vector3(x, 2.67, -4.5), Vector3(x, 2.67, -4.06), 0.11, "iron")
		level._box(parent, Vector3(x, 2.67, -4.02), Vector3(0.28, 0.27, 0.067), "rust")
	_valve(level, parent, Vector3(11.95, 1.64, -4.18))
	for data in [
		[Vector3(7.39, 0.003, -7.36), Vector2(2.23, 1.42), 0.72],
		[Vector3(12.61, 0.003, -5.50), Vector2(1.72, 1.52), -0.37],
	]:
		_overlay(parent, data[0], data[1], Vector3(-PI / 2.0, data[2], 0), _wet)
	_overlay(parent, Vector3(8.58, 1.36, -10.011), Vector2(2.74, 2.46), Vector3.ZERO, _damp)
	_overlay(parent, Vector3(13.754, 1.39, -6.97), Vector2(3.12, 2.51), Vector3(0, -PI / 2.0, 0), _damp)
	for index in range(3):
		var at := Vector3(8.31 + index * 0.11, 0.015, -8.95 + sin(index * 2.81) * 0.16)
		level._rod(parent, at, at + Vector3(0.23, 0.006, 0.15 * cos(index)), 0.011, "rust")


func _service_overhead(level: Node3D, parent: Node3D) -> void:
	var overhead := Node3D.new()
	overhead.name = "MaintenanceCeilingServices"
	parent.add_child(overhead)
	_hanging_tray(level, overhead, Vector3(7.07, 2.82, -8.79), Vector3(12.99, 2.84, -8.79), 0.43, 0.29, 3.0)
	# The far wall carries the older drain stack and its bypass above the valve line.
	for z in [-6.04, -8.35]:
		var pipe_z: float = z
		var drain := PackedVector3Array([
			Vector3(13.51, 0.02, pipe_z), Vector3(13.51, 2.14, pipe_z),
			Vector3(13.46, 2.32, pipe_z), Vector3(13.34, 2.47, pipe_z),
			Vector3(13.16, 2.58, pipe_z), Vector3(12.94, 2.59, pipe_z),
			Vector3(10.93, 2.59, pipe_z),
		])
		_tube(level, overhead, drain, 0.107, "iron")
		level._cylinder(overhead, Vector3(13.51, 0.054, pipe_z), 0.142, 0.166, 0.108, "rust")
		for y in [0.44, 1.31, 2.09]:
			var collar: Vector3 = Vector3(13.51, y, pipe_z)
			level._cylinder(overhead, collar, 0.145, 0.145, 0.112, "rust")
			level._box(overhead, collar + Vector3(0.17, 0.04, 0), Vector3(0.15, 0.28, 0.21), "iron")
		for x in [11.34, 12.32]:
			var attachment: Vector3 = Vector3(x, 2.59, pipe_z)
			var flange: MeshInstance3D = level._cylinder(overhead, attachment, 0.142, 0.142, 0.074, "iron")
			flange.rotation.z = PI / 2.0
			level._rod(overhead, attachment + Vector3.UP * 0.13, attachment + Vector3.UP * 0.40, 0.024, "rust")
			level._box(overhead, attachment + Vector3.UP * 0.34, Vector3(0.20, 0.075, 0.16), "iron")
	_spalled_soffit(level, overhead, Vector3(10.26, 2.979, -6.00), Vector2(2.06, 0.91), 0.24)
	var loose := PackedVector3Array([
		Vector3(9.90, 2.91, -6.33), Vector3(10.33, 2.72, -6.49),
		Vector3(10.74, 2.54, -6.55), Vector3(11.03, 2.47, -6.47),
		Vector3(11.35, 2.52, -6.39), Vector3(11.63, 2.65, -6.40),
	])
	_tube(level, overhead, loose, 0.019, "black", 7)


func _landing_overhead(level: Node3D, parent: Node3D, damage: Node3D) -> void:
	var overhead := Node3D.new()
	overhead.name = "LandingPipework"
	parent.add_child(overhead)
	for side in [-1.0, 1.0]:
		var x: float = side * 3.66
		var pipe := PackedVector3Array([
			Vector3(x, 3.08, -11.8), Vector3(x, 3.08, -15.16),
			Vector3(x, 3.04, -15.39), Vector3(x, 2.90, -15.55),
			Vector3(x, 2.70, -15.64), Vector3(x, 2.51, -15.64),
			Vector3(side * 3.73, 2.39, -15.64), Vector3(side * 3.91, 2.33, -15.64),
			Vector3(side * 4.80, 2.33, -15.64),
		])
		_tube(level, overhead, pipe, 0.092 if side < 0.0 else 0.073, "iron")
		for z in [-12.45, -14.20]:
			var flange: MeshInstance3D = level._cylinder(overhead, Vector3(x, 3.08, z),
				0.12, 0.12, 0.085, "rust")
			flange.rotation.x = PI / 2.0
			level._rod(overhead, Vector3(x, 3.18, z), Vector3(x, 3.42, z), 0.024, "rust")
			level._box(overhead, Vector3(x, 3.38, z), Vector3(0.20, 0.075, 0.21), "iron")
	_hanging_tray(level, overhead, Vector3(-4.69, 3.19, -14.14), Vector3(4.64, 3.13, -15.16), 0.46, 0.15, 3.42)
	_spalled_soffit(level, damage, Vector3(-2.54, 3.407, -14.83), Vector2(2.81, 1.28), 0.45)
	_spalled_soffit(level, damage, Vector3(2.09, 3.402, -16.25), Vector2(2.14, 0.87), 0.31)
	var pulled_cable := PackedVector3Array([
		Vector3(-4.02, 3.24, -15.30), Vector3(-3.34, 2.87, -15.42),
		Vector3(-2.66, 2.56, -15.51), Vector3(-2.20, 2.45, -15.56),
		Vector3(-1.83, 2.49, -15.48), Vector3(-1.44, 2.70, -15.31),
		Vector3(-1.10, 2.93, -15.19), Vector3(-0.86, 3.18, -15.03),
	])
	_tube(level, damage, pulled_cable, 0.023, "black", 8)
	var bracket: MeshInstance3D = level._box(damage, Vector3(-2.02, 2.73, -15.20),
		Vector3(0.078, 0.57, 0.057), "iron")
	bracket.rotation.z = -0.34
	for index in range(6):
		var x := -3.84 + float(index) * 0.23
		_rubble(level, damage, Vector3(x, 0.06, -15.97 + sin(float(index) * 2.1) * 0.27), index % 3 == 0)


func _hanging_tray(level: Node3D, parent: Node3D, start: Vector3, finish: Vector3, width: float, sag: float, ceiling: float) -> void:
	var across := (finish - start).cross(Vector3.UP).normalized() * width * 0.5
	var rail_a := PackedVector3Array()
	var rail_b := PackedVector3Array()
	var cable := PackedVector3Array()
	for i in range(13):
		var fraction := float(i) / 12.0
		var midpoint := start.lerp(finish, fraction) - Vector3.UP * sin(fraction * PI) * sag
		rail_a.append(midpoint - across)
		rail_b.append(midpoint + across)
		cable.append(midpoint + across * 0.21 + Vector3.UP * 0.018)
		if i % 2 == 0:
			level._rod(parent, midpoint - across, midpoint + across, 0.028, "iron")
		if i == 2 or i == 10:
			for edge in [-1.0, 1.0]:
				var foot := midpoint + across * float(edge)
				var attachment := Vector3(foot.x, ceiling, foot.z)
				level._rod(parent, foot, attachment, 0.023, "rust")
				level._box(parent, attachment - Vector3.UP * 0.055, Vector3(0.19, 0.075, 0.14), "iron")
	_tube(level, parent, rail_a, 0.036, "iron", 8)
	_tube(level, parent, rail_b, 0.036, "iron", 8)
	_tube(level, parent, cable, 0.030, "black", 8)


func _spalled_soffit(level: Node3D, parent: Node3D, center: Vector3, span: Vector2, drop: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = []
	var fragments: Array[Vector3] = []
	for index in range(11):
		var angle := TAU * float(index) / 11.0
		var spread := _rng.randf_range(0.66, 1.0)
		var edge := Vector3(cos(angle) * span.x * 0.50, 0.02, sin(angle) * span.y * 0.50) * spread
		rim.append(center + edge)
		fragments.append(center + Vector3(edge.x * 0.78, -drop * _rng.randf_range(0.48, 0.92), edge.z * 0.82))
	var low := center + Vector3(span.x * 0.075, -drop, -span.y * 0.06)
	for index in range(rim.size()):
		var next := (index + 1) % rim.size()
		for point in [low, fragments[next], fragments[index], fragments[index], fragments[next], rim[index],
			rim[index], fragments[next], rim[next]]:
			mesh.add_vertex(point)
	mesh.generate_normals()
	var shell := MeshInstance3D.new()
	shell.name = "FracturedSoffit"
	shell.mesh = mesh.commit()
	shell.material_override = level._surfaces["chipped"]
	parent.add_child(shell)
	for index in [0, 3, 6, 8]:
		var exposed := fragments[index]
		var hanging := exposed + Vector3(sin(float(index)) * 0.22, -0.11 - float(index % 3) * 0.05, 0.21)
		_tube(level, parent, PackedVector3Array([rim[index], exposed, hanging]), 0.017, "rust", 7)


func _tube(level: Node3D, parent: Node3D, points: PackedVector3Array, radius: float, material: String,
		sides := 12) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tangent := points[0].direction_to(points[1])
	var axis := Vector3.RIGHT if absf(tangent.z) > 0.9 else Vector3.BACK
	var normal := tangent.cross(axis).normalized()
	for i in range(points.size()):
		tangent = points[maxi(0, i - 1)].direction_to(points[mini(i + 1, points.size() - 1)])
		normal = (normal - tangent * normal.dot(tangent)).normalized()
		var binormal := tangent.cross(normal)
		for side in range(sides):
			var angle := TAU * float(side) / float(sides)
			surface.add_vertex(points[i] + radius * (cos(angle) * normal + sin(angle) * binormal))
	for i in range(points.size() - 1):
		for side in range(sides):
			var near := i * sides + side
			var next := i * sides + (side + 1) % sides
			for vertex in [near, near + sides, next, next, near + sides, next + sides]:
				surface.add_index(vertex)
	surface.generate_normals()
	var tube := MeshInstance3D.new()
	tube.mesh = surface.commit()
	tube.material_override = level._surfaces[material]
	parent.add_child(tube)


func _stair_wear(level: Node3D, parent: Node3D, end: int) -> void:
	for side in [-1.0, 1.0]:
		for index in [1, 6, 11, 16]:
			var z: float = end * (18.25 + index * 0.50)
			var step_y := (float(index) + 1.0) / 6.0
			var center := Vector3(side * 4.10, step_y + 0.016, z)
			_overlay(parent, center, Vector2(0.86, 0.39), Vector3(-PI / 2.0, 0, 0), _wet)
			var bracket := center + Vector3(side * 0.62, 0.70, 0.011)
			level._box(parent, bracket, Vector3(0.08, 0.19, 0.18), "iron")
			for dy in [-0.055, 0.055]:
				var rivet: MeshInstance3D = level._cylinder(parent, bracket + Vector3(-side * 0.048, dy, 0), 0.018, 0.018, 0.016, "rust")
				rivet.rotation.z = PI / 2.0
		for index in [2, 7, 12, 16]:
			var pos := Vector3(side * 4.805, 0.49 + float(index) * 0.176, end * (18.24 + index * 0.5))
			_overlay(parent, pos, Vector2(1.09, 1.24), Vector3(0, -side * PI / 2.0, 0), _damp)
		var light_pos := Vector3(side * 4.72, 3.20, end * 23.08)
		sconce(parent, light_pos, -side * PI / 2.0, 0.90)
		level._light(light_pos + Vector3(-side * 0.19, 0.15, 0), Color("cbd6d6"), 0.42, 3.56)
		# A run of drainage below the handrail ends at a separate cleanout on the landing.
		level._rod(parent, Vector3(side * 4.75, 0.32, end * 17.98),
			Vector3(side * 4.75, 3.36, end * 26.76), 0.031, "rust")
		level._cylinder(parent, Vector3(side * 4.63, 3.051, end * 28.28), 0.158, 0.151, 0.022, "iron")


func _shock_damage(level: Node3D, damage: Node3D) -> void:
	_spalled_panel(level, damage, Vector3(4.775, 2.16, -15.34), Vector2(1.39, 1.52), -1.0)
	_spalled_panel(level, damage, Vector3(-4.78, 0.56, -10.41), Vector2(1.34, 0.83), 1.0)
	_spalled_panel(level, damage, Vector3(4.775, 2.72, 1.85), Vector2(0.84, 0.68), -1.0)
	for center in [Vector3(3.85, 0, -15.12), Vector3(-3.86, 0, -10.41), Vector3(4.12, 0, 1.85)]:
		for index in range(15):
			var position: Vector3 = center + Vector3(_rng.randf_range(-0.66, 0.58),
				_rng.randf_range(0.020, 0.055), _rng.randf_range(-0.72, 0.73))
			_rubble(level, damage, position, index % 4 == 0)
	for index in range(5):
		var x := 3.63 + index * 0.18
		level._rod(damage, Vector3(x, 3.35, -15.76), Vector3(x + (index - 2) * 0.038, 3.03,
			-15.36 + cos(index * 2.11) * 0.15), 0.014, "rust")
	for index in range(3):
		var z := -15.45 + index * 0.26
		level._rod(damage, Vector3(4.72, 2.95 - 0.21 * index, z),
			Vector3(4.48, 2.42 - 0.16 * index, z + 0.16), 0.018, "rust")
	var steel: MeshInstance3D = level._box(damage, Vector3(4.39, 0.085, -14.02), Vector3(0.08, 0.08, 1.27), "rust")
	steel.rotation.y = -0.52
	var dead := _prop(damage, FLUORESCENT, Vector3(3.96, 0.06, -15.89), 0.71, Vector3.ONE)
	dead.rotation.x = PI


func _rubble(level: Node3D, parent: Node3D, at: Vector3, tile: bool) -> void:
	var radius := _rng.randf_range(0.046, 0.135)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector3] = []
	for index in range(7):
		var angle := TAU * index / 7.0
		var spread := _rng.randf_range(0.59, 1.21) * radius
		ring.append(Vector3(cos(angle) * spread, _rng.randf_range(-0.026, 0.010), sin(angle) * spread))
	var apex := Vector3(radius * -0.27, radius * (0.28 if tile else 0.78), radius * 0.22)
	for index in range(ring.size()):
		surface.add_vertex(apex)
		surface.add_vertex(ring[index])
		surface.add_vertex(ring[(index + 1) % ring.size()])
	surface.generate_normals()
	var rock := MeshInstance3D.new()
	rock.mesh = surface.commit()
	rock.position = at
	rock.rotation.y = _rng.randf_range(0, TAU)
	rock.material_override = level._surfaces["tile" if tile else "chipped"]
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rock)


func _spalled_panel(level: Node3D, parent: Node3D, at: Vector3, extent: Vector2, side: float) -> void:
	_overlay(parent, at + Vector3(side * 0.004, 0, 0), extent * 1.34,
		Vector3(0, side * PI / 2.0, 0), _spall)
	var patch := SurfaceTool.new()
	patch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector3] = []
	var depth := at.x + side * 0.007
	for index in range(13):
		var angle := TAU * index / 13.0
		var serration := _rng.randf_range(0.54, 1.01)
		ring.append(Vector3(depth, at.y + cos(angle) * extent.y * 0.50 * serration,
			at.z + sin(angle) * extent.x * 0.50 * serration))
	for index in range(ring.size()):
		patch.add_vertex(Vector3(depth, at.y, at.z))
		var next := ring[(index + 1) % ring.size()]
		patch.add_vertex(next if side > 0.0 else ring[index])
		patch.add_vertex(ring[index] if side > 0.0 else next)
	patch.generate_normals()
	var exposed := MeshInstance3D.new()
	exposed.mesh = patch.commit()
	exposed.material_override = level._surfaces["chipped"]
	exposed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(exposed)
	for index in range(0, ring.size(), 3):
		level._rod(parent, ring[index], ring[(index + 1) % ring.size()], 0.007, "chipped")


func _screw_plate(level: Node3D, parent: Node3D, center: Vector3, extent: Vector2) -> void:
	for dx in [-0.44, 0.44]:
		for dy in [-0.44, 0.44]:
			var at := center + Vector3(extent.x * dx, extent.y * dy, 0)
			var head: MeshInstance3D = level._cylinder(parent, at, 0.022, 0.025, 0.011, "rust")
			head.rotation.x = PI / 2.0


func _valve(level: Node3D, parent: Node3D, at: Vector3) -> void:
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.185
	wheel.outer_radius = 0.229
	wheel.rings = 30
	wheel.ring_segments = 9
	var rim: MeshInstance3D = level._mesh(parent, at, wheel, "rust", false)
	rim.rotation.x = PI / 2.0
	for index in range(4):
		var angle := TAU * index / 4.0 + 0.42
		level._rod(parent, at, at + Vector3(cos(angle), sin(angle), 0) * 0.193, 0.020, "rust")
	var hub: MeshInstance3D = level._cylinder(parent, at + Vector3(0, 0, 0.008), 0.071, 0.079, 0.047, "iron")
	hub.rotation.x = PI / 2.0


func _condition(aggregate: Texture2D, tint: Color, wet: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = DAMP
	material.set_shader_parameter("aggregate", aggregate)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("on_floor", wet)
	return material


func _overlay(parent: Node3D, at: Vector3, size: Vector2, turn: Vector3, material: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.material_override = material
	mesh.position = at
	mesh.rotation = turn
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)


func _prop(parent: Node3D, scene: PackedScene, at: Vector3, yaw: float, factor: Vector3) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = at
	prop.rotation.y = yaw
	prop.scale = factor
	for node in prop.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(prop)
	return prop
