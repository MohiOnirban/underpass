extends Node3D
## Set dressing uses the level's coordinates. Station and movement colliders stay in Level.

const TEXTILES := preload("res://world/environment_art/textiles.gdshader")
const DENIM_COLOR := preload("res://world/environment_art/materials/denim_fabric_04/color.jpg")
const DENIM_NORMAL := preload("res://world/environment_art/materials/denim_fabric_04/normal.jpg")
const TABLE := preload("res://world/environment_art/props/shelter_table.glb")
const LANTERN := preload("res://world/environment_art/props/lantern.glb")
const STOOL := preload("res://world/environment_art/props/folding_stool.glb")
const BOWL := preload("res://world/environment_art/props/bowl.glb")
const CUP := preload("res://world/environment_art/props/cup.glb")
const TIN := preload("res://world/environment_art/props/rusted_tin.glb")
const PILLOW := preload("res://world/environment_art/props/pillow.glb")
const THERMOS := preload("res://world/environment_art/props/thermos.glb")
const BOOTS := preload("res://world/environment_art/props/boots.glb")
const CASE := preload("res://world/environment_art/props/closed_case.glb")
const SUITCASE := preload("res://world/environment_art/props/suitcase.glb")
const BASKET := preload("res://world/environment_art/props/basket.glb")
const SHELVES := preload("res://world/environment_art/props/shelves.glb")
const OPEN_CASE := preload("res://world/environment_art/props/open_case.glb")
const CASSETTE := preload("res://world/environment_art/props/cassette_player.glb")
const SAUCER := preload("res://world/environment_art/props/saucer.glb")
const BOARD_TOP := Vector3(-3.14, 0.984, -0.37)
const TABLE_SURFACE := 0.94

var _wood: Material
var _steel: Material
var _paper := StandardMaterial3D.new()
var _board_wood := StandardMaterial3D.new()
var _ink := StandardMaterial3D.new()
var _grid_ink := StandardMaterial3D.new()
var _metal := StandardMaterial3D.new()
var _glow := StandardMaterial3D.new()
var _runner_material: Material
var _rug_material: ShaderMaterial
var _rng := RandomNumberGenerator.new()


func assemble(level: Node3D, permanent: Node3D) -> void:
	_rng.seed = 11914
	_wood = level._surfaces["timber"]
	_steel = level._surfaces["iron"]
	_ink.albedo_color = Color("33241e")
	_ink.roughness = 0.94
	_grid_ink.albedo_color = Color("c7aa75")
	_grid_ink.roughness = 0.95
	_board_wood.albedo_color = Color("dcc098")
	_board_wood.albedo_texture = preload("res://world/environment_art/materials/weathered_planks/color.jpg")
	_board_wood.uv1_scale = Vector3(0.70, 0.73, 1.0)
	_board_wood.roughness = 0.71
	_paper.albedo_color = Color("bca77c")
	_paper.roughness = 0.98
	_metal.albedo_color = Color("938a73")
	_metal.roughness = 0.55
	_metal.metallic = 0.70
	_glow.albedo_color = Color("ffad42")
	_glow.emission_enabled = true
	_glow.emission = Color("ffc973")
	_glow.emission_energy_multiplier = 6.1
	_runner_material = _cloth_material(Color("7b493d"), Color("ad8c6a"), Vector2(4.0, 3.0), 1)
	_rug_material = _cloth_material(Color("e3d5cb"), Color("a0805a"), Vector2(16.0, 28.0), 2)
	_rug_material.set_shader_parameter("rug_photo", preload("res://world/environment_art/materials/kuba_rug/color.jpg"))
	_dress_table(permanent)
	_sleep_corner()
	_living_wall()
	_recovered_supplies(permanent)


func _dress_table(permanent: Node3D) -> void:
	_prop(permanent, TABLE, Vector3(-3.24, 0.0, 0.29), PI / 2.0, Vector3(1.46, 1.712, 1.90), true)
	_board(permanent)
	_prop(self, STOOL, Vector3(-3.24, 0.0, 2.09), 0.07, Vector3(0.90, 0.995, 0.90), true)
	_prop(self, STOOL, Vector3(-2.40, 0.0, -1.53), 0.52, Vector3(0.87, 0.995, 0.87), true)
	_cloth(self, "WovenRug", Vector3(-2.12, 0.012, 0.10), Vector2(2.48, 4.31), _rug_material, 0, -0.035)
	_fringe(self, Vector3(-2.12, 0.020, 0.10), Vector2(2.47, 4.27), false, -0.035)
	_cloth(self, "MealRunner", Vector3(-3.24, 0.952, 1.05), Vector2(1.78, 0.88), _runner_material, 1)
	_fringe(self, Vector3(-3.24, 0.682, 1.05), Vector2(1.33, 0.85), true)
	_lantern(Vector3(-3.54, TABLE_SURFACE, 0.52), 0.12, 0.84)
	_prop(self, BOWL, Vector3(-3.07, 0.956, 0.94), -0.45, Vector3.ONE, true)
	_prop(self, BOWL, Vector3(-3.52, 0.957, 1.31), 0.92, Vector3(0.76, 0.83, 0.76), true)
	_porridge(Vector3(-3.07, 1.025, 0.94))
	_prop(self, SAUCER, Vector3(-2.80, 0.944, 1.34), 0.24, Vector3(1.28, 1.01, 1.28))
	_prop(self, CUP, Vector3(-2.80, 0.962, 1.36), PI * 0.70, Vector3(1.16, 1.22, 1.16))
	_prop(self, CUP, Vector3(-2.93, 0.945, -0.84), -0.46, Vector3(1.07, 1.20, 1.07))
	_prop(self, TIN, Vector3(-3.65, 0.95, 0.79), 0.89, Vector3(0.75, 0.86, 0.75))
	_prop(self, THERMOS, Vector3(-3.68, 0.941, 0.02), -0.52, Vector3(0.75, 0.76, 0.75), true)
	_spoon(Vector3(-2.86, 0.971, 0.83), -0.44)
	_spoon(Vector3(-3.40, 0.971, 1.48), 0.93)
	_notebook(Vector3(-3.50, 0.952, -0.72), -0.22)
	_prop(self, TIN, Vector3(-3.78, 0.001, 1.52), -0.74, Vector3(0.89, 0.89, 0.89)).rotation.z = -PI / 2.0
	_prop(self, BASKET, Vector3(-4.34, 0.002, 0.49), 0.29, Vector3(1.15, 1.15, 1.15), true)


func _board(parent: Node3D) -> void:
	var board := Node3D.new()
	board.name = "Board_ThreeInARow"
	board.position = BOARD_TOP
	parent.add_child(board)
	_box(board, Vector3(0, -0.028, 0), Vector3(0.61, 0.046, 0.61), _wood, true)
	_box(board, Vector3(0, -0.003, 0), Vector3(0.552, 0.006, 0.552), _board_wood, true)
	for edge in [-0.288, 0.288]:
		_box(board, Vector3(edge, -0.003, 0), Vector3(0.035, 0.012, 0.608), _wood)
		_box(board, Vector3(0, -0.003, edge), Vector3(0.542, 0.012, 0.035), _wood)
		for end in [-0.288, 0.288]:
			_cylinder(board, Vector3(edge, 0.0037, end), 0.006, 0.002, _metal)
	for line in [-0.09, 0.09]:
		_box(board, Vector3(line, 0.0018, 0), Vector3(0.009, 0.0025, 0.536), _grid_ink)
		_box(board, Vector3(0, 0.0018, line), Vector3(0.536, 0.002, 0.009), _grid_ink)
	for line in [-0.269, 0.269]:
		_box(board, Vector3(line, 0.0018, 0), Vector3(0.004, 0.002, 0.54), _grid_ink)
		_box(board, Vector3(0, 0.0018, line), Vector3(0.54, 0.002, 0.004), _grid_ink)


func _sleep_corner() -> void:
	var canvas := _cloth_material(Color("777260"), Color("a99c79"), Vector2(9.0, 4.0), 3)
	var olive := _cloth_material(Color("5c604c"), Color("91907a"), Vector2(7.0, 4.0), 1)
	var red := _cloth_material(Color("714844"), Color("ae895e"), Vector2(6.0, 4.0), 1)
	var mattress := _cloth_material(Color("81745b"), Color("ad9b79"), Vector2(7.0, 4.0), 3)
	for index in range(2):
		var bed := Vector3(-3.73, 0.0, 3.62 + index * 1.27)
		_bed(bed, mattress, olive if index == 0 else red, -0.09 if index == 0 else 0.04)
	_cot_corner(mattress, olive, red)
	_cloth(self, "PatchedCurtain", Vector3(-4.67, 1.75, 4.45), Vector2(2.64, 1.65), canvas, 3)
	_rod(self, Vector3(-4.67, 2.59, 3.08), Vector3(-4.67, 2.57, 5.82), 0.009, _steel)
	for index in range(7):
		var z := 3.19 + index * 0.40
		_rod(self, Vector3(-4.66, 2.584, z), Vector3(-4.641, 2.532, z + 0.019), 0.009, _metal)
	_prop(self, BOOTS, Vector3(-3.03, 0.001, 5.51), 1.08, Vector3(0.89, 0.89, 0.89), true)
	_prop(self, BOOTS, Vector3(-3.02, 0.001, -4.71), -0.50, Vector3(0.75, 0.81, 0.75), true)
	_prop(self, SUITCASE, Vector3(-4.59, 0.005, 2.44), -PI / 2.0 + 0.18, Vector3(0.88, 0.88, 0.88), true)
	_prop(self, CASE, Vector3(-4.43, 0.007, -4.62), 1.51, Vector3(1.05, 1.24, 1.0), true)
	_cloth(self, "BenchThrow", Vector3(-4.15, 0.623, -2.08), Vector2(0.77, 0.72), red, 0, -0.12)


func _cot_corner(mattress: Material, olive: Material, red: Material) -> void:
	# This end of the shelter is visible from the meal and remains west of the aisle.
	var cot := Node3D.new()
	cot.name = "SalvagedCot"
	cot.position = Vector3(-3.23, 0.0, -4.78)
	add_child(cot)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.44
		_rod(cot, Vector3(x, 0.47, -1.03), Vector3(x, 0.47, 1.02), 0.027, _steel)
		for z in [-0.86, 0.86]:
			_rod(cot, Vector3(x, 0.03, z), Vector3(x, 0.52, z), 0.032, _steel)
			_box(cot, Vector3(x, 0.027, z), Vector3(0.12, 0.038, 0.10), _wood)
	for z in [-0.91, 0.90]:
		_rod(cot, Vector3(-0.44, 0.48, z), Vector3(0.44, 0.48, z), 0.026, _steel)
	for z in [-0.71, -0.36, 0.0, 0.36, 0.69]:
		_box(cot, Vector3(0, 0.456, z), Vector3(0.88, 0.029, 0.25), _wood)
	_cloth(cot, "CotTicking", Vector3(0, 0.569, 0), Vector2(0.95, 1.98), mattress, 2)
	_cloth(cot, "CotPatchwork", Vector3(0.01, 0.587, 0.18), Vector2(0.99, 1.61), red, 2, -0.04)
	var worn_wool := _cloth_material(Color("ac7f67"), Color("c0a590"), Vector2(5.0, 3.4), 1)
	_cloth(cot, "BlanketOverRail", Vector3(0.448, 0.37, 0.20), Vector2(1.22, 0.50), worn_wool, 3)
	_cloth(cot, "FoldedSpare", Vector3(-0.15, 0.622, 0.59), Vector2(0.53, 0.39), olive, 0, 0.16)
	_prop(cot, PILLOW, Vector3(-0.04, 0.577, -0.72), -0.22, Vector3(0.83, 0.45, 0.81), true)
	_prop(cot, CASE, Vector3(-0.08, 0.009, 0.48), PI / 2.0 + 0.17, Vector3(0.80, 0.90, 0.72), true)
	_prop(self, CASE, Vector3(-3.37, 0.009, -3.23), 1.47, Vector3(0.96, 1.04, 1.05), true)
	_prop(self, SUITCASE, Vector3(-3.46, 0.34, -3.24), 1.46, Vector3(0.78, 0.79, 0.81), true)
	_prop(self, OPEN_CASE, Vector3(-2.75, 0.007, -5.87), -0.37, Vector3(0.67, 0.83, 0.59), true)
	_prop(self, BASKET, Vector3(-3.79, 0.014, -3.91), -0.36, Vector3.ONE)
	_prop(self, BOOTS, Vector3(-2.84, 0.012, -3.77), -0.67, Vector3(0.79, 0.84, 0.79), true)

	var rail := Vector3(-3.98, 2.36, -6.29)
	var yaw := 0.97
	var direction := Vector3.BACK.rotated(Vector3.UP, yaw)
	_rod(self, rail - direction * 0.93, rail + direction * 0.93, 0.021, _steel)
	for offset in [-0.88, 0.86]:
		var attachment := rail + direction * float(offset)
		_rod(self, attachment, attachment + Vector3(-0.17, 1.05, 0.06), 0.014, _steel)
	for offset in [-0.78, -0.51, -0.20, 0.12, 0.54, 0.80]:
		var hanger := rail + direction * float(offset)
		_rod(self, hanger, hanger + Vector3(0.017, -0.06, 0), 0.009, _metal)
	var screen_canvas := _cloth_material(Color("9f9379"), Color("a89675"), Vector2(5.0, 6.0), 3)
	_cloth(self, "SleepingScreen", rail - Vector3.UP * 0.86 - direction * 0.22, Vector2(1.24, 1.63), screen_canvas, 3, yaw)
	var work_kit := _cloth_material(Color("424f50"), Color("77776a"), Vector2(3.0, 5.5), 3)
	_cloth(self, "DripDryWorkCoat", rail - Vector3.UP * 0.63 + direction * 0.55,
		Vector2(0.63, 1.24), work_kit, 4, yaw + 0.16)


func _bed(center: Vector3, mattress: Material, blanket: Material, yaw: float) -> void:
	var bed := Node3D.new()
	bed.name = "Bedroll"
	bed.position = center
	bed.rotation.y = yaw
	add_child(bed)
	_cloth(bed, "BottomCanvas", Vector3(0.0, 0.009, 0.0), Vector2(1.94, 1.06), mattress, 0, -0.03)
	_cloth(bed, "TickingMattress", Vector3(0.0, 0.146, 0), Vector2(1.79, 0.91), mattress, 2)
	_cloth(bed, "Quilt", Vector3(0.22, 0.166, 0.01), Vector2(1.47, 0.97), blanket, 2, 0.06)
	_prop(bed, PILLOW, Vector3(-0.63, 0.143, 0.05), 0.27, Vector3(0.77, 0.42, 0.85), true)


func _living_wall() -> void:
	_lantern(Vector3(-4.47, 1.61, 1.92), 1.18, 0.67)
	_box(self, Vector3(-4.64, 1.585, 1.92), Vector3(0.40, 0.041, 0.48), _wood, true)
	for side in [-0.15, 0.15]:
		_rod(self, Vector3(-4.78, 1.36, 1.92 + side), Vector3(-4.48, 1.58, 1.92 + side), 0.018, _steel)
	_wall_note("M + I", Vector3(-4.780, 2.06, 2.42), Color("b48269"), 0.059)
	_overlapping_notice(Vector3(-4.776, 1.74, 1.09))
	var bar := Vector3(-4.63, 2.37, 1.16)
	_rod(self, bar + Vector3(0, 0, -0.48), bar + Vector3(0, 0, 0.48), 0.014, _steel)
	for index in range(3):
		var hook := bar + Vector3(0.025, -0.027, -0.34 + index * 0.27)
		_rod(self, hook, hook + Vector3(0.018, -0.16, 0), 0.009, _metal)
		var utensil := Node3D.new()
		utensil.position = hook - Vector3(0, 0.174, 0)
		utensil.rotation = Vector3(0, PI / 2.0, 0.20 - index * 0.28)
		add_child(utensil)
		var pot := _cylinder(utensil, Vector3(0, -0.10, 0), 0.080 + index * 0.008, 0.047, _metal)
		pot.rotation.x = PI / 2.0
		_rod(utensil, Vector3(0, -0.065, 0), Vector3(0, 0.035, 0), 0.017, _steel)
	var rack := Vector3(-4.70, 2.29, -2.70)
	_rod(self, rack + Vector3(0, 0, -0.72), rack + Vector3(0, 0, 0.72), 0.013, _steel)
	for index in range(4):
		_rod(self, rack + Vector3(0.0, 0.0, -0.56 + index * 0.39), rack + Vector3(0.10, -0.07, -0.56 + index * 0.39), 0.009, _metal)
	_cloth(self, "WornCoat", Vector3(-4.65, 1.79, -2.95), Vector2(0.60, 0.90),
		_cloth_material(Color("3a4b4a"), Color("656c5d"), Vector2(3.1, 4.4), 3), 3)


func _overlapping_notice(at: Vector3) -> void:
	var faded := StandardMaterial3D.new()
	faded.albedo_color = Color("786c53")
	faded.roughness = 0.91
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color("927959")
	tape.roughness = 0.80
	var notice := Node3D.new()
	notice.position = at
	notice.rotation.y = PI / 2.0
	add_child(notice)
	_box(notice, Vector3(0.13, 0.02, 0), Vector3(0.34, 0.29, 0.003), faded).rotation.z = -0.10
	_box(notice, Vector3(0.01, -0.013, 0.006), Vector3(0.26, 0.21, 0.004), _paper).rotation.z = 0.08
	_box(notice, Vector3(-0.068, 0.084, 0.013), Vector3(0.075, 0.030, 0.003), tape).rotation.z = -0.29
	_box(notice, Vector3(0.110, 0.062, 0.013), Vector3(0.068, 0.031, 0.003), tape).rotation.z = 0.38
	_label(notice, "DAILY WATER", Vector3(0.009, 0.031, 0.012), Vector3.ZERO, 0.025, Color("55443a"))
	_label(notice, "BOIL FIRST", Vector3(0.009, -0.016, 0.012), Vector3.ZERO, 0.020, Color("62473f"))
	_label(notice, "SET TWO CUPS ASIDE", Vector3(0.009, -0.069, 0.012), Vector3.ZERO, 0.012, Color("594d43"))


func _recovered_supplies(permanent: Node3D) -> void:
	_prop(permanent, SHELVES, Vector3(-4.48, 0, -5.62), -PI / 2.0,
		Vector3(0.72, 0.78, 0.84), true)
	_prop(self, OPEN_CASE, Vector3(-4.51, 0.615, -5.39), PI / 2.0,
		Vector3(0.67, 0.65, 0.45), true)
	_prop(self, BASKET, Vector3(-4.48, 0.94, -5.72), PI / 2.0,
		Vector3(0.92, 0.97, 0.88), true)
	_prop(self, THERMOS, Vector3(-4.52, 1.27, -5.22), -0.82,
		Vector3(0.83, 0.81, 0.83), true)
	_prop(self, CASSETTE, Vector3(-4.41, 1.27, -5.45), PI * 0.40,
		Vector3(0.94, 0.97, 0.94), true)
	for index in range(4):
		_prop(self, TIN, Vector3(-4.48 + 0.07 * sin(index * 2.1), 1.269, -6.21 + index * 0.16),
			0.97 * index, Vector3(0.83, 0.93, 0.83))
	var fabric := _cloth_material(Color("575845"), Color("9b9273"), Vector2(3.0, 3.0), 1)
	for level in [0.965, 1.006, 1.047]:
		_cloth(self, "FoldedKit", Vector3(-4.47, level, -6.16), Vector2(0.40, 0.45), fabric, 0, level - 0.96)
	_prop(self, PILLOW, Vector3(-4.56, 1.60, -5.77), 0.17, Vector3(0.95, 0.42, 1.04), true)
	_prop(self, CASE, Vector3(-4.50, 1.60, -5.42), PI / 2.0, Vector3(0.59, 0.53, 0.75), true)


func _notebook(at: Vector3, yaw: float) -> void:
	var binding := StandardMaterial3D.new()
	binding.albedo_color = Color("734b3e")
	binding.roughness = 0.94
	var journal := Node3D.new()
	journal.name = "WasherScores"
	journal.position = at
	journal.rotation.y = yaw
	add_child(journal)
	_box(journal, Vector3(0, 0.006, 0), Vector3(0.184, 0.012, 0.255), binding)
	_box(journal, Vector3(0, 0.015, 0), Vector3(0.173, 0.006, 0.241), _paper)
	_box(journal, Vector3(-0.085, 0.015, 0), Vector3(0.018, 0.012, 0.257), binding)
	_label(journal, "LAST WASHER", Vector3(0.006, 0.020, -0.08), Vector3(-PI / 2.0, 0, 0), 0.018, Color("594439"))
	for index in range(5):
		_box(journal, Vector3(0.006, 0.0185, -0.045 + index * 0.024),
			Vector3(0.122 - index * 0.008, 0.001, 0.0017), _ink)


func _porridge(at: Vector3) -> void:
	var food := StandardMaterial3D.new()
	food.albedo_color = Color("96704a")
	food.roughness = 0.61
	_cylinder(self, at, 0.115, 0.012, food)
	var grain := StandardMaterial3D.new()
	grain.albedo_color = Color("c0a56d")
	grain.roughness = 0.80
	var mesh := SphereMesh.new()
	mesh.radius = 0.012
	mesh.height = 0.011
	mesh.radial_segments = 7
	mesh.rings = 3
	var kernels := MultiMesh.new()
	kernels.transform_format = MultiMesh.TRANSFORM_3D
	kernels.mesh = mesh
	kernels.instance_count = 33
	for i in range(kernels.instance_count):
		var offset := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 0.106
		var stretch := Vector3(_rng.randf_range(0.70, 1.28), 0.64, _rng.randf_range(0.61, 1.21))
		kernels.set_instance_transform(i, Transform3D(Basis.from_scale(stretch), at + Vector3(offset.x, 0.009, offset.y)))
	var cluster := MultiMeshInstance3D.new()
	cluster.multimesh = kernels
	cluster.material_override = grain
	cluster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cluster)


func _spoon(at: Vector3, yaw: float) -> void:
	var swivel := Node3D.new()
	swivel.position = at
	swivel.rotation.y = yaw
	add_child(swivel)
	_rod(swivel, Vector3(0, 0, -0.09), Vector3(0, 0.004, 0.063), 0.007, _metal)
	var bowl := SphereMesh.new()
	bowl.radius = 0.025
	bowl.height = 0.010
	bowl.radial_segments = 14
	bowl.rings = 6
	_shape(swivel, Vector3(0, 0.004, 0.084), bowl, _metal).scale.z = 1.44


func _lantern(at: Vector3, yaw: float, scale_factor: float) -> void:
	var lantern := _prop(self, LANTERN, at, yaw, Vector3.ONE * scale_factor)
	lantern.name = "HurricaneLantern"
	var mesh := SphereMesh.new()
	mesh.radius = 0.017
	mesh.height = 0.083
	mesh.radial_segments = 10
	mesh.rings = 7
	var flame := _shape(lantern, Vector3(0.0, 0.177, -0.008), mesh, _glow)
	flame.rotation.z = -0.16


func _cloth(parent: Node3D, title: String, at: Vector3, size: Vector2, material: Material,
		form: int, yaw := 0.0) -> void:
	const SUB_X := 27
	const SUB_Y := 21
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(SUB_Y + 1):
		for column in range(SUB_X + 1):
			var uv := Vector2(float(column) / SUB_X, float(row) / SUB_Y)
			surface.set_uv(uv)
			surface.add_vertex(_cloth_point(uv, size, form))
	for row in range(SUB_Y):
		for column in range(SUB_X):
			var index := row * (SUB_X + 1) + column
			for offset in [0, 1, SUB_X + 1, 1, SUB_X + 2, SUB_X + 1]:
				surface.add_index(index + offset)
	surface.generate_normals()
	surface.generate_tangents()
	var fabric := MeshInstance3D.new()
	fabric.name = title
	fabric.mesh = surface.commit()
	fabric.material_override = material
	fabric.position = at
	fabric.rotation.y = yaw
	if form == 0:
		fabric.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fabric)


func _cloth_point(uv: Vector2, size: Vector2, form: int) -> Vector3:
	var across := uv.x * 2.0 - 1.0
	var along := uv.y * 2.0 - 1.0
	var x := across * size.x * 0.5
	var z := along * size.y * 0.5
	var waves := sin(along * 15.0 + across * 7.3) * sin(along * 4.2 - across * 2.4)
	var ripple := waves * 0.004
	if form == 1:
		var drop := smoothstep(0.618, size.x * 0.5, absf(x))
		var loose := maxf(0.0, absf(x) - 0.609)
		x = signf(x) * (absf(x) - 0.75 * loose) + 0.03 * drop * sin(along * 14.1)
		return Vector3(x, ripple - 0.293 * drop + sin(along * 13.1) * 0.022 * drop, z)
	if form == 2:
		var border := maxf(pow(absf(across), 6.0), pow(absf(along), 6.0))
		var crease := sin(across * 22.0 + along * 6.0) * sin(along * 11.2 + across * 2.1)
		var loft := 0.036 * smoothstep(0.5, 0.98, sin(across * 6.7 - along * 2.4))
		return Vector3(x * (1.0 + 0.035 * waves), loft + crease * 0.016 - border * 0.111 + ripple, z + 0.016 * waves)
	if form == 3 or form == 4:
		var pleat := sin(across * 24.4 + uv.y * 1.9) * (0.031 + 0.040 * uv.y)
		var width := 1.0 if form == 3 else lerpf(0.58, 1.0, smoothstep(0.02, 0.28, uv.y))
		return Vector3(pleat + uv.y * 0.067, -z + 0.086 * uv.y * sin(across * 7.8), x * width)
	return Vector3(x + 0.012 * waves, ripple, z + 0.015 * waves)


func _fringe(parent: Node3D, center: Vector3, size: Vector2, table_edge: bool, yaw := 0.0) -> void:
	var thread := StandardMaterial3D.new()
	thread.albedo_color = Color("807155") if table_edge else Color("827158")
	thread.roughness = 0.92
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, thread)
	for side in [-1.0, 1.0]:
		for index in range(55 if table_edge else 100):
			var division := float(index) / (54.0 if table_edge else 99.0) - 0.5
			var width := _rng.randf_range(0.014, 0.034)
			var start: Vector3
			var tip: Vector3
			if table_edge:
				start = center + Vector3(side * size.x * 0.5, _rng.randf_range(-0.022, 0.022), division * size.y)
				tip = start + Vector3(side * width * 0.3, -width, _rng.randf_range(-0.014, 0.014))
			else:
				start = center + Vector3(division * size.x, 0, side * size.y * 0.5)
				tip = start + Vector3(_rng.randf_range(-0.012, 0.012), -0.006, side * width)
			mesh.surface_add_vertex(center + (start - center).rotated(Vector3.UP, yaw))
			mesh.surface_add_vertex(center + (tip - center).rotated(Vector3.UP, yaw))
	mesh.surface_end()
	_shape(parent, Vector3.ZERO, mesh, thread)


func _cloth_material(color: Color, thread: Color, repeat_count: Vector2, pattern: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TEXTILES
	material.set_shader_parameter("weave_color", DENIM_COLOR)
	material.set_shader_parameter("weave_normal", DENIM_NORMAL)
	material.set_shader_parameter("fabric", color)
	material.set_shader_parameter("thread", thread)
	material.set_shader_parameter("repeat_count", repeat_count)
	material.set_shader_parameter("pattern", pattern)
	return material


func _wall_note(words: String, at: Vector3, color: Color, height: float) -> void:
	_label(self, words, at, Vector3(0, PI / 2.0, 0), height, color)


func _label(parent: Node3D, words: String, at: Vector3, rotation: Vector3, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = words
	label.position = at
	label.rotation = rotation
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = height / 48.0
	label.modulate = color
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	parent.add_child(label)


func _prop(parent: Node3D, scene: PackedScene, at: Vector3, yaw: float, scale_factor: Vector3,
		shadows := false) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = at
	prop.scale = scale_factor
	prop.rotation.y = yaw
	if not shadows:
		for decoration in prop.find_children("*", "MeshInstance3D", true, false):
			decoration.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(prop)
	return prop


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, shadows := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _shape(parent, at, mesh, material, shadows)


func _cylinder(parent: Node3D, at: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return _shape(parent, at, mesh, material)


func _rod(parent: Node3D, start: Vector3, end: Vector3, radius: float, material: Material) -> void:
	var rod := _cylinder(parent, (start + end) * 0.5, radius, start.distance_to(end), material)
	rod.quaternion = Quaternion(Vector3.UP, start.direction_to(end))


func _shape(parent: Node3D, at: Vector3, mesh: Mesh, material: Material, shadows := false) -> MeshInstance3D:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = material
	shape.position = at
	if not shadows:
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shape)
	return shape
