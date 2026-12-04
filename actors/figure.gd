extends Node3D
## A small articulated model built from original meshes. Local +Z is forward.

var _hips: Node3D
var _chest: Node3D
var _head: Node3D
var _upper: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _shade_marks: StandardMaterial3D
var _held_tool: Node3D
var _kind := ""
var _time := 0.0
var _recoil := 0.0


func build(kind: String) -> void:
	_kind = kind
	if kind == "shade":
		_build_shade()
		return
	var mara := kind == "mara"
	var ivo := kind == "ivo"
	var cloth := _material("b36b46" if mara else ("31786e" if ivo else "555d62"))
	var dark_cloth := _material("774e3b" if mara else ("234f4a" if ivo else "333a40"))
	var trim := _material("cfaa76" if mara else ("789184" if ivo else "7b817c"))
	var trousers := _material("49484a" if mara else ("55534e" if ivo else "383e41"))
	var dark := _material("2e3031")
	var sole := _material("191c1c")
	var skin := _material("ba8467" if mara else ("bd9374" if ivo else "a98570"))
	var skin_shade := _material("92634e" if mara else "946e59")
	var hair := _material("373039" if mara else "48362a")
	var copper := _material("ad503c")
	var steel := _material("89918c")
	var paper := _material("bcb59b")
	var height := 1.0 if mara else (1.012 if ivo else 1.06)
	var waist := 0.86 * height

	_hips = _pivot(self, Vector3(0, waist, 0))
	_chest = _pivot(_hips, Vector3(0, 0.09, 0))
	var width := 0.44 if mara else (0.39 if ivo else 0.48)
	_oval(_hips, Vector3(0, 0.02, 0), Vector3(width * 0.77, 0.28, 0.256), dark_cloth)
	_rings(_chest, [
		Vector3(width * 0.83, -0.18 if mara else -0.12, 0.27),
		Vector3(width * 0.86, 0.12, 0.28),
		Vector3(width, 0.34, 0.32),
		Vector3(width * 0.59, 0.49, 0.245),
	], cloth)
	_box(_chest, Vector3(0.005, 0.15, 0.156), Vector3(0.022, 0.53, 0.014), dark_cloth)
	for y in [-0.06, 0.09, 0.24]:
		_box(_chest, Vector3(0.006, y, 0.165), Vector3(0.020, 0.012, 0.011), trim)
	_oval(_chest, Vector3(0, 0.49, 0.0), Vector3(0.24, 0.13, 0.23), dark_cloth)
	_oval(_chest, Vector3(0, 0.53, 0.013), Vector3(0.121, 0.16, 0.134), skin_shade)
	_head = _pivot(_chest, Vector3(0, 0.598, 0.025))
	_build_head(mara, ivo, skin, skin_shade, hair, dark, copper, trim)

	for side in [-1.0, 1.0]:
		var shoulder := _pivot(_chest, Vector3(side * width * 0.49, 0.34, 0))
		_upper.append(shoulder)
		_rings(shoulder, [Vector3(0.11, -0.29, 0.125), Vector3(0.145, -0.15, 0.158), Vector3(0.173, 0.029, 0.18), Vector3(0.12, 0.096, 0.13)], cloth, true)
		var elbow := _pivot(shoulder, Vector3(0, -0.278, 0))
		_forearms.append(elbow)
		_rings(elbow, [Vector3(0.09, -0.235, 0.101), Vector3(0.123, -0.174, 0.126), Vector3(0.127, 0.025, 0.135)], cloth, true)
		_oval(elbow, Vector3(0, -0.222, 0.0), Vector3(0.10, 0.089, 0.111), dark_cloth)
		_oval(elbow, Vector3(0.004, -0.285, 0.008), Vector3(0.079, 0.126, 0.076), skin)
		_oval(elbow, Vector3(-side * 0.032, -0.28, 0.029), Vector3(0.034, 0.076, 0.037), skin)
		if mara:
			_rings(elbow, [Vector3(0.126, -0.194, 0.131), Vector3(0.129, -0.163, 0.133)], trim, true)
			if side < 0:
				_box(elbow, Vector3(0.009, -0.232, 0.057), Vector3(0.055, 0.072, 0.025), sole)
				_box(elbow, Vector3(0.009, -0.232, 0.075), Vector3(0.039, 0.039, 0.012), steel)
		var thigh := _pivot(_hips, Vector3(side * 0.102, -0.067, 0))
		_thighs.append(thigh)
		var leg := 0.39 * height
		_rings(thigh, [Vector3(0.117, -leg, 0.134), Vector3(0.176, -0.16, 0.184), Vector3(0.192, 0.032, 0.203)], trousers, true)
		var knee := _pivot(thigh, Vector3(0, -leg, 0))
		_shins.append(knee)
		var calf := waist - 0.067 - leg - 0.09
		_rings(knee, [Vector3(0.097, -calf, 0.12), Vector3(0.139, -0.135, 0.153), Vector3(0.121, 0.025, 0.139)], trousers, true)
		_oval(knee, Vector3(0, -calf + 0.034, 0.034), Vector3(0.134, 0.183, 0.195), dark)
		_oval(knee, Vector3(0, -calf - 0.042, 0.077), Vector3(0.15, 0.098, 0.285), dark)
		_box(knee, Vector3(0, -calf - 0.080, 0.067), Vector3(0.133, 0.022, 0.25), sole)
		for lace in [0.025, 0.05, 0.075]:
			_box(knee, Vector3(0.0, -calf + 0.008, lace + 0.038), Vector3(0.063, 0.017, 0.012), trim)
		if ivo and side > 0.0:
			_rings(knee, [Vector3(0.117, -calf + 0.042, 0.147), Vector3(0.116, -calf + 0.113, 0.15)], trim, true)
			_box(knee, Vector3(0.055, -calf + 0.088, 0.056), Vector3(0.024, 0.047, 0.023), steel)

	if mara:
		_box(_chest, Vector3(-0.111, 0.254, 0.157), Vector3(0.124, 0.106, 0.027), dark_cloth)
		_box(_chest, Vector3(-0.108, 0.281, 0.177), Vector3(0.091, 0.043, 0.013), paper)
		for x in [-0.14, -0.108, -0.076]:
			_box(_chest, Vector3(x, 0.282, 0.187), Vector3(0.009, 0.024, 0.006), cloth)
		for x in [-0.116, 0.121]:
			var pocket := _box(_chest, Vector3(x, -0.002, 0.133), Vector3(0.112, 0.093, 0.032), dark_cloth)
			pocket.rotation.z = -signf(x) * 0.12
		_held_tool = _pivot(_forearms[1], Vector3(0.003, -0.287, 0.041))
		_box(_held_tool, Vector3(0, -0.071, 0.009), Vector3(0.024, 0.23, 0.019), steel)
		_box(_held_tool, Vector3(0, -0.187, 0.009), Vector3(0.069, 0.042, 0.02), steel)
		for x in [-0.026, 0.026]:
			_box(_held_tool, Vector3(x, -0.215, 0.009), Vector3(0.018, 0.044, 0.02), steel)
	elif ivo:
		var strap := _box(_chest, Vector3(-0.015, 0.226, 0.163), Vector3(0.046, 0.48, 0.033), dark)
		strap.rotation.z = -0.59
		var bag := _pivot(_hips, Vector3(0.225, -0.041, -0.064))
		bag.rotation.z = 0.11
		_box(bag, Vector3.ZERO, Vector3(0.22, 0.327, 0.259), dark)
		_box(bag, Vector3(0.007, 0.064, 0.138), Vector3(0.230, 0.116, 0.021), dark_cloth)
		_box(bag, Vector3(0.001, 0.015, 0.149), Vector3(0.074, 0.038, 0.017), trim)
		_box(_chest, Vector3(0, 0.369, -0.176), Vector3(0.21, 0.036, 0.025), trim)
	else:
		for x in [-0.105, 0.105]:
			_box(_chest, Vector3(x, 0.247, 0.143), Vector3(0.106, 0.104, 0.077), dark_cloth)
		_held_tool = _pivot(_forearms[1], Vector3(-0.017, -0.274, 0.044))
		_box(_held_tool, Vector3(0.006, -0.012, 0.046), Vector3(0.064, 0.131, 0.087), dark)
		_box(_held_tool, Vector3(0.007, -0.073, 0.032), Vector3(0.045, 0.059, 0.064), steel)


func _build_head(
	mara: bool, ivo: bool, skin: StandardMaterial3D, skin_shade: StandardMaterial3D,
	hair: StandardMaterial3D, dark: StandardMaterial3D, copper: StandardMaterial3D,
	trim: StandardMaterial3D
) -> void:
	_oval(_head, Vector3(0, 0.102, 0), Vector3(0.228, 0.277, 0.213), skin)
	_oval(_head, Vector3(0, 0.027, 0.026), Vector3(0.181, 0.151, 0.174), skin)
	_oval(_head, Vector3(0, 0.099, 0.103), Vector3(0.046, 0.058, 0.058), skin)
	for x in [-0.112, 0.112]:
		_oval(_head, Vector3(x, 0.092, 0.0), Vector3(0.037, 0.067, 0.043), skin_shade)
	for x in [-0.049, 0.049]:
		_oval(_head, Vector3(x, 0.121, 0.096), Vector3(0.041, 0.018, 0.024), skin_shade)
		_oval(_head, Vector3(x, 0.122, 0.109), Vector3(0.020, 0.013, 0.012), dark)
		var brow := _box(_head, Vector3(x, 0.148, 0.102), Vector3(0.048, 0.012, 0.012), hair)
		brow.rotation.z = signf(x) * 0.12
	_oval(_head, Vector3(0, 0.044, 0.11), Vector3(0.063, 0.013, 0.018), skin_shade)
	if mara:
		_oval(_head, Vector3(0, 0.177, -0.018), Vector3(0.241, 0.165, 0.224), hair)
		_oval(_head, Vector3(-0.012, 0.048, -0.127), Vector3(0.115, 0.135, 0.109), hair)
		for x in [-0.097, 0.086]:
			_oval(_head, Vector3(x, 0.106, -0.03), Vector3(0.052, 0.193, 0.138), hair)
		_oval(_head, Vector3(-0.065, 0.207, 0.05), Vector3(0.098, 0.076, 0.116), skin_shade)
	elif ivo:
		_oval(_head, Vector3(0, 0.208, -0.017), Vector3(0.246, 0.224, 0.236), copper)
		_rings(_head, [Vector3(0.251, 0.161, 0.226), Vector3(0.258, 0.208, 0.236)], copper, true)
		for n in range(10):
			var angle := n * TAU / 10.0
			var rib := _box(_head, Vector3(cos(angle) * 0.125, 0.179, sin(angle) * 0.114), Vector3(0.012, 0.038, 0.009), skin_shade)
			rib.rotation.y = PI * 0.5 - angle
		_oval(_head, Vector3(0.04, 0.238, -0.032), Vector3(0.149, 0.154, 0.162), copper)
	else:
		_oval(_head, Vector3(0, 0.201, -0.022), Vector3(0.265, 0.134, 0.235), dark)
		_oval(_head, Vector3(0.008, 0.174, 0.132), Vector3(0.231, 0.033, 0.124), dark)
		_oval(_head, Vector3(-0.091, 0.087, -0.043), Vector3(0.08, 0.141, 0.103), dark)
		_box(_head, Vector3(-0.094, 0.165, 0.048), Vector3(0.036, 0.033, 0.041), trim)


func _build_shade() -> void:
	var membrane := _material("292534")
	var shadow := _material("171923")
	var shell := _material("4c414e")
	_shade_marks = _material("bcb2ce")
	_shade_marks.emission_enabled = true
	_shade_marks.emission = Color("c0b6e4")
	_shade_marks.emission_energy_multiplier = 0.12
	_hips = _pivot(self, Vector3(0, 0.91, 0))
	_chest = _pivot(_hips, Vector3(-0.04, 0.14, 0.08))
	_rings(_chest, [
		Vector3(0.17, -0.25, 0.19), Vector3(0.32, 0.18, 0.31),
		Vector3(0.67, 0.45, 0.34), Vector3(0.47, 0.73, 0.25),
		Vector3(0.14, 0.9, 0.14),
	], shadow)
	for n in range(5):
		var width := 0.46 - n * 0.039
		var rib := _oval(_chest, Vector3((n % 2) * 0.037, 0.57 - n * 0.095, 0.137), Vector3(width, 0.035, 0.11), shell)
		rib.rotation.z = -0.25 + n * 0.067
	_head = _pivot(_chest, Vector3(-0.11, 0.72, 0.105))
	_oval(_head, Vector3(-0.027, 0.151, -0.02), Vector3(0.290, 0.495, 0.276), membrane)
	_rings(_head, [
		Vector3(0.052, -0.083, 0.047), Vector3(0.15, 0.132, 0.132),
		Vector3(0.251, 0.324, 0.144), Vector3(0.14, 0.398, 0.084),
	], shadow)
	for n in range(3):
		var filament := _oval(_head, Vector3(-0.075 + n * 0.065, 0.196 + (n % 2) * 0.035, 0.121), Vector3(0.018, 0.16 - n * 0.029, 0.022), _shade_marks)
		filament.rotation.z = -0.25 + n * 0.18
	for side in [-1.0, 1.0]:
		var shoulder := _pivot(_chest, Vector3(side * 0.247, 0.54 + side * 0.124, 0))
		_upper.append(shoulder)
		_rings(shoulder, [Vector3(0.081, -0.57, 0.083), Vector3(0.103, -0.2, 0.12), Vector3(0.172, 0.04, 0.18)], membrane)
		var elbow := _pivot(shoulder, Vector3(0, -0.536, 0))
		_forearms.append(elbow)
		_rings(elbow, [Vector3(0.047, -0.625, 0.062), Vector3(0.09, -0.16, 0.10), Vector3(0.103, 0.055, 0.112)], shadow)
		for finger in range(3):
			var tip := _oval(elbow, Vector3((finger - 1) * 0.05, -0.657, 0.041 + 0.016 * finger), Vector3(0.027, 0.245 - 0.016 * finger, 0.028), membrane)
			tip.rotation.z = (finger - 1) * 0.21
		var thigh := _pivot(_hips, Vector3(side * 0.105, 0, 0))
		_thighs.append(thigh)
		_rings(thigh, [Vector3(0.085, -0.48, 0.098), Vector3(0.134, -0.1, 0.153), Vector3(0.165, 0.06, 0.159)], shadow)
		var ankle := _pivot(thigh, Vector3(0, -0.46, 0))
		_shins.append(ankle)
		_rings(ankle, [Vector3(0.071, -0.40, 0.113), Vector3(0.085, 0.07, 0.104)], membrane)
		_oval(ankle, Vector3(0, -0.405, 0.03), Vector3(0.094, 0.087, 0.27), shadow)


func animate(delta: float, pace: float, action: String, blend := 0.0, snap := false) -> void:
	_time += delta
	var step := sin(_time * (5.8 + pace * 2.2))
	var breath := sin(_time * 2.7)
	var amount := 1.0 if snap else 1.0 - exp(-delta * 13.0)
	_recoil = move_toward(_recoil, 0.0, delta * 3.6)
	var crouch := action in ["hide", "flinch"]
	var braced := action == "brace"
	var work := action == "work" or braced
	var is_shade := _kind == "shade"
	_hips.position.y = lerpf(_hips.position.y, _pelvis_height(crouch, pace, step, breath), amount)
	_chest.rotation.x = lerpf(_chest.rotation.x, 0.42 if crouch else (0.21 if work else (0.24 if is_shade else pace * 0.11)), amount)
	_chest.rotation.z = lerpf(_chest.rotation.z, 0.17 * sin(_time * 3.1) if is_shade else (0.072 if _kind == "ivo" else 0.015) * (1.0 - pace), amount)
	_head.rotation.x = lerpf(_head.rotation.x, -0.29 if crouch else (-0.19 if is_shade else (0.20 if work else 0.02 * breath)), amount)
	_head.rotation.z = lerpf(_head.rotation.z, (0.32 + breath * 0.10) if is_shade else breath * 0.025, amount)
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var gait := step * pace * side
		var arm := -gait * 0.61
		var elbow := -0.18 - maxf(0.0, gait * 0.22)
		var leg := gait * 0.51
		var knee := maxf(0.02, -gait * 0.66)
		if crouch:
			arm = -0.65
			elbow = -0.79
			leg = -1.25 + gait * 0.23
			knee = 1.94 + maxf(0.0, -gait * 0.18)
		elif braced:
			arm = -0.72 + 0.13 * side + breath * 0.027
			elbow = -0.82 - 0.14 * side
			leg = -0.12 if i == 0 else 0.19
			knee = 0.20 if i == 0 else 0.36
		elif work:
			arm = -0.80 + 0.14 * breath * side
			elbow = -0.86
		elif action == "alert":
			arm = -0.51 if i == 0 else -1.16 - _recoil * 0.27
			elbow = -0.94 if i == 0 else -0.39
		elif action == "talk" and i == 1:
			arm = -0.37 + sin(_time * 5.5) * 0.10
			elbow = -0.72 + breath * 0.23
		elif action == "kick" and i == 0:
			leg = -sin(blend * PI) * 1.28
			knee = 0.37
			arm += 0.5
		elif _kind == "ivo" and i == 1:
			leg -= 0.075 * (1.0 - pace)
			knee += 0.14 * (1.0 - pace)
		if is_shade:
			arm += -0.25 + side * 0.34 - blend * 0.87
			elbow -= 0.32 + blend * 0.75
		_upper[i].rotation.x = lerpf(_upper[i].rotation.x, arm, amount)
		_upper[i].rotation.z = lerpf(_upper[i].rotation.z, side * (0.16 + (0.28 + blend * 0.46 if is_shade else 0.0)), amount)
		_forearms[i].rotation.x = lerpf(_forearms[i].rotation.x, elbow, amount)
		_thighs[i].rotation.x = lerpf(_thighs[i].rotation.x, leg, amount)
		_shins[i].rotation.x = lerpf(_shins[i].rotation.x, knee, amount)
	if is_shade:
		_shade_marks.emission_energy_multiplier = 0.12 + blend * (0.95 + 0.20 * breath)
		scale = Vector3(1.0 + blend * 0.10, 1.0 - blend * 0.47, 1.0 + blend * 0.07)


func _pelvis_height(crouch: bool, pace: float, step: float, breath: float) -> float:
	var base := 0.91 if _kind == "shade" else (0.913 if _kind == "human" else 0.86)
	return base - (0.35 if crouch else 0.0) + 0.018 * absf(step) * pace + 0.005 * breath


func show_tool(amount: bool) -> void:
	if _held_tool != null:
		_held_tool.visible = amount


func recoil() -> void:
	_recoil = 1.0


func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func _material(rgb: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(rgb)
	material.roughness = 0.92
	return material


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _mesh(parent, at, mesh, material)


func _oval(parent: Node3D, at: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 7
	var instance := _mesh(parent, at, mesh, material)
	instance.scale = dimensions
	return instance


func _rings(parent: Node3D, sections: Array, material: StandardMaterial3D, short_axis := false) -> void:
	var count := 8 if short_axis else 10
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in range(sections.size() - 1):
		for i in range(count):
			var a := _ring_point(sections[segment], i, count)
			var b := _ring_point(sections[segment], i + 1, count)
			var c := _ring_point(sections[segment + 1], i, count)
			var d := _ring_point(sections[segment + 1], i + 1, count)
			for point in [a, b, c, c, b, d]:
				surface.add_vertex(point)
	for i in range(count):
		var bottom := Vector3(sections.front())
		var top := Vector3(sections.back())
		for point in [Vector3(0, bottom.y, 0), _ring_point(bottom, i + 1, count), _ring_point(bottom, i, count),
			Vector3(0, top.y, 0), _ring_point(top, i, count), _ring_point(top, i + 1, count)]:
			surface.add_vertex(point)
	surface.generate_normals()
	_mesh(parent, Vector3.ZERO, surface.commit(), material)


func _ring_point(section: Vector3, index: int, count: int) -> Vector3:
	var angle := TAU * float(index) / count
	return Vector3(cos(angle) * section.x * 0.5, section.y, sin(angle) * section.z * 0.5)


func _mesh(parent: Node3D, at: Vector3, mesh: Mesh, material: StandardMaterial3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.position = at
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance
