extends Node3D

const Papers = preload("res://story/records.gd")
const SURFACE_SHADER := preload("res://world/surfaces.gdshader")
const ShelterArt = preload("res://world/environment_art/shelter_art.gd")
const PassageArt = preload("res://world/environment_art/passage_art.gd")

const ANCHORS := {
	"start": Vector3(0, 3.1, 28),
	"hatch": Vector3(0, 0, 16.4),
	"radio": Vector3(-3.1, 0, 8.5),
	"pantry": Vector3(3.1, 0, 5.4),
	"table": Vector3(-2.1, 0, 0.8),
	"crates": Vector3(3.1, 0, 1.25),
	"bench": Vector3(-3.1, 0, -2.5),
	"board": Vector3(-2.1, 0, -0.7),
	"switch": Vector3(4, 0, -5.6),
	"fuse": Vector3(11.7, 0, -8.8),
	"register": Vector3(12.86, 0, -8.60),
	"order": Vector3(3.45, 0, -14.65),
	"locker": Vector3(3.1, 0, -11),
	"cover": Vector3(-3.15, 0, -12.8),
	"brace": Vector3(9, 0, -7.1),
	"winch": Vector3(2.2, 0, -16.2),
	"exit": Vector3(0, 3, -28.8),
	"mara": Vector3(-1.6, 0, 4.0),
	"ivo": Vector3(0, 0, -2.4),
	"ball": Vector3(0.45, 0, 0.2),
	"human": Vector3(0, 0, -14.1),
	"shade": Vector3(12, 0, -7),
	"rendezvous": Vector3(0, 0, -16.35),
}

var _region := NavigationRegion3D.new()
var _home := Node3D.new()
var _damage := Node3D.new()
var _seal := Node3D.new()
var _seal_body: StaticBody3D
var _south_seal_body: StaticBody3D
var _food_tins := Node3D.new()
var _sorted_crates := Node3D.new()
var _stations := {}
var _surfaces := {}
var _corridor_lights: Array[OmniLight3D] = []
var _corridor_glass: Array[MeshInstance3D] = []
var _home_light: OmniLight3D
var _wall_lantern_light: OmniLight3D
var _seat_lamp: OmniLight3D
var _passage_art := PassageArt.new()
var _service_light: OmniLight3D
var _emergency_light: OmniLight3D
var _gate_beacon: OmniLight3D
var _sky: Environment
var _chapter := 0
var _show_title := false
var _time := 0.0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("passage")
	_random.seed = 170418
	_region.name = "PedestrianPassage"
	add_child(_region)
	_staging_group(_home, "OccupiedShelter")
	_staging_group(_damage, "CrisisDamage")
	_staging_group(_seal, "FreshBarricade")
	_staging_group(_food_tins, "SalvagedFoodTins")
	_staging_group(_sorted_crates, "SortedSupplies")
	_build_materials()
	_build_environment()
	_build_passage()
	_build_access(-1)
	_build_access(1)
	_build_service()
	_build_shelter()
	_build_crisis()
	_passage_art.assemble(self, _region, _damage)
	_build_navigation()
	preload("res://world/static_fixtures.gd").batch(_region, _corridor_glass)
	Run.chapter_changed.connect(_apply_chapter)
	Run.mode_changed.connect(_refresh_mode)
	Run.changed.connect(_refresh_story_props)
	_apply_chapter(Run.chapter)


func _process(delta: float) -> void:
	if Run.mode != "play" or _chapter < 4:
		return
	_time += delta
	var flicker := 0.76 + 0.18 * sin(_time * 8.2) + 0.06 * sin(_time * 31.0)
	_service_light.light_energy = 1.8 if Run.flags.get("stabilize", false) else (flicker if _chapter == 4 else 0.38)
	_emergency_light.light_energy = (0.77 + 0.35 * sin(_time * 6.0)) if _chapter >= 5 else 0.0


func anchor(id: String) -> Vector3:
	return ANCHORS.get(id, ANCHORS["start"])


func station_target(id: String) -> Vector3:
	return _stations.get(id, anchor(id) + Vector3.UP * 0.75)


func _staging_group(node: Node3D, title: String) -> void:
	node.name = title
	_region.add_child(node)


func _build_materials() -> void:
	_scanned("concrete", "concrete_wall_004", Color("cec8c2"), Vector2(0.42, 0.47), 0.49, 0.98, 0.62, 0.12, 0.35)
	_scanned("chipped", "chipped_concrete", Color("c8c6bf"), Vector2(0.67, 0.67), 0.53, 0.89, 0.87, 0.38, 0.44)
	_scanned("screed", "worn_tile_floor", Color("f0e6dc"), Vector2(0.54, 0.54), 0.34, 1.0, 0.53, 0.23)
	_scanned("tile", "long_white_tiles", Color("bdb6a6"), Vector2(0.274, 0.74), 0.97, 0.81, 0.67, 0.25, 0.97)
	_scanned("band", "long_white_tiles", Color("426282"), Vector2(0.274, 0.74), 0.72, 0.65, 0.87, 0.42, 0.68)
	_scanned("asphalt", "asphalt_05", Color("b5bbb9"), Vector2(0.60, 0.60), 0.36, 0.89, 0.63, 0.88)
	_scanned("timber", "weathered_planks", Color("e0d0bc"), Vector2(0.68, 0.64), 0.25, 0.88, 0.54, 0.0, 0.0, 0.0, true)
	_scanned("rust", "rusty_painted_metal", Color("d5c8ba"), Vector2(0.79, 0.74), 0.55, 0.95, 0.50, 0.12, 0.0, 0.32, true)
	_scanned("iron", "rusty_painted_metal", Color("abb0ae"), Vector2(0.79, 0.74), 0.43, 0.82, 0.35, 0.10, 0.0, 0.52, true)
	_scanned("brick", "red_brick", Color("8f7370"), Vector2(0.73, 0.73), 0.61, 0.94, 0.67, 0.29, 0.59)
	_solid("paint", Color("8d7950"))
	_solid("cream", Color("b0a68b"))
	_solid("fabric", Color("646858"))
	_solid("red", Color("824b40"))
	_solid("blue", Color("425f6b"))
	_solid("black", Color("242c2d"))
	_solid("step_nosing", Color("494b49"))
	_solid("light", Color("b6dae4"), 2.65)
	_solid("nightlight", Color("8caab3"), 0.45)
	_solid("warm", Color("ffc477"), 2.1)
	_solid("redlight", Color("ff6a46"), 1.6)
	_solid("window", Color("7d9197"), 0.35)


func _scanned(id: String, asset: String, tint: Color, mapping: Vector2, wear: float, roughness: float,
		relief: float, damp := 0.0, stains := 0.0, metal := 0.0, local := false) -> void:
	var material := ShaderMaterial.new()
	var path := "res://world/environment_art/materials/" + asset
	material.shader = SURFACE_SHADER
	material.set_shader_parameter("base_color", tint)
	material.set_shader_parameter("scanned", true)
	material.set_shader_parameter("albedo_map", load(path + "/color.jpg"))
	material.set_shader_parameter("normal_map", load(path + "/normal.jpg"))
	material.set_shader_parameter("arm_map", load(path + "/arm.jpg"))
	material.set_shader_parameter("map_scale", mapping)
	material.set_shader_parameter("wear", wear)
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("relief", relief)
	material.set_shader_parameter("moisture", damp)
	material.set_shader_parameter("streaks", stains)
	material.set_shader_parameter("metalness", metal)
	material.set_shader_parameter("local_mapping", local)
	if id == "screed":
		material.set_shader_parameter("sheen", 0.05)
	if id == "iron":
		material.set_shader_parameter("neutralize", 0.67)
	_surfaces[id] = material


func _solid(id: String, color: Color, energy := 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	if energy > 0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = energy
	_surfaces[id] = material


func _build_environment() -> void:
	_sky = Environment.new()
	_sky.background_mode = Environment.BG_COLOR
	_sky.background_color = Color("58666d")
	_sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_sky.ambient_light_color = Color("a6afb7")
	_sky.ambient_light_energy = 0.20
	_sky.fog_enabled = true
	_sky.fog_light_color = Color("35444c")
	_sky.fog_light_energy = 0.46
	_sky.fog_density = 0.012
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = _sky
	add_child(atmosphere)
	var dusk := DirectionalLight3D.new()
	dusk.light_color = Color("d5c7b8")
	dusk.light_energy = 0.61
	dusk.rotation_degrees = Vector3(-36, -30, 0)
	dusk.shadow_enabled = true
	add_child(dusk)


func _build_passage() -> void:
	_box(_region, Vector3(0, -0.21, 0), Vector3(10.22, 0.42, 36), "screed", true)
	_box(_region, Vector3(0, 3.76, 0), Vector3(10.52, 0.68, 36.3), "chipped", true)
	_wall(Vector3(-4.99, 1.72, 0), Vector3(0.38, 3.45, 36), true)
	_wall(Vector3(4.99, 1.72, 6.58), Vector3(0.38, 3.45, 22.84), true)
	_wall(Vector3(4.99, 1.72, -13.57), Vector3(0.38, 3.45, 8.86), true)
	for z in [-15.0, -10.0, -5.0, 0.0, 5.0, 10.0, 15.0]:
		_box(_region, Vector3(0, 3.34, z), Vector3(9.64, 0.19, 0.35), "chipped")
	for x in [-4.43, 4.43]:
		_rod(_region, Vector3(x, 3.13, -17.9), Vector3(x, 3.13, 17.9), 0.042, "iron")
		_rod(_region, Vector3(x * 0.974, 3.06, -17.9), Vector3(x * 0.974, 3.06, 17.9), 0.025, "rust")
		for z in [-16.0, -12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0, 16.0]:
			_box(_region, Vector3(x - signf(x) * 0.05, 3.20, z), Vector3(0.30, 0.22, 0.08), "iron")
	for z in [-16.6, -11.2, -5.4, 0.0, 5.5, 11.1, 16.3]:
		_fluorescent(Vector3(-0.14, 3.26, z), _region, false)
	for z in [-14.1, -8.8, 8.8, 13.7]:
		for x in [-3.6, 3.6]:
			_drain(Vector3(x, 0.012, z))
	for i in range(42):
		var x := _random.randf_range(3.55, 4.65) * (-1.0 if i % 2 == 0 else 1.0)
		var p := Vector3(x, 0.016, _random.randf_range(-17.5, 17.5))
		var litter := _box(_region, p, Vector3(_random.randf_range(0.06, 0.22), 0.014, _random.randf_range(0.08, 0.23)),
				["cream", "asphalt", "iron", "rust"][i % 4])
		litter.rotation.y = _random.randf_range(0, TAU)
	_sign(_region, "01   SOUTH STAIR", Vector3(-4.78, 2.63, 13.46), Vector2(2.38, 0.42), PI / 2.0, "blue")
	_sign(_region, "NORTH STAIR   02", Vector3(4.78, 2.63, -13.90), Vector2(2.38, 0.42), -PI / 2.0, "blue")
	_sign(_region, "PEDESTRIAN PASSAGE", Vector3(-4.78, 2.44, -4.5), Vector2(2.68, 0.40), PI / 2.0, "blue")
	_noticeboard()
	_wayfinding_stencil()


func _wall(center: Vector3, size: Vector3, tiled: bool) -> void:
	_box(_region, center, size, "concrete", true)
	if not tiled:
		return
	var lower := Vector3(center.x, 0.93, center.z)
	var stripe := Vector3(center.x, 1.91, center.z)
	var upper := Vector3(center.x, 2.67, center.z)
	var cap := Vector3(center.x, 0.08, center.z)
	var length := size.z - 0.02
	_box(_region, lower, Vector3(size.x + 0.025, 1.64, length), "tile")
	_box(_region, stripe, Vector3(size.x + 0.029, 0.32, length), "band")
	_box(_region, upper, Vector3(size.x + 0.025, 1.20, length), "tile")
	_box(_region, cap, Vector3(size.x + 0.040, 0.16, length), "chipped")


func _build_access(direction: int) -> void:
	var stair_z := direction * 22.5
	var ramp := _body(_region, Vector3(0, 1.28, stair_z), Vector3(9.62, 0.41, sqrt(90.0)), 1)
	ramp.rotation.x = -direction * atan(1.0 / 3.0)
	for step in range(18):
		var height := (step + 1) / 6.0
		var z := direction * (18.0 + (step + 0.5) * 0.5)
		_box(_region, Vector3(0, height - 0.16, z), Vector3(9.61, 0.32, 0.50), "chipped")
		_box(_region, Vector3(0, height + 0.008, z - direction * 0.218), Vector3(9.60, 0.016, 0.043), "step_nosing")
	for side in [-1, 1]:
		var x: float = side * 5.05
		_box(_region, Vector3(x, 1.53, stair_z), Vector3(0.45, 5.94, 9.10), "concrete", true)
		for section in range(9):
			var base := float(section) / 3.0
			var z := direction * (18.5 + section)
			_box(_region, Vector3(x - side * 0.237, 0.88 + base, z), Vector3(0.027, 1.62, 1.0), "tile")
			_box(_region, Vector3(x - side * 0.241, 1.73 + base, z), Vector3(0.029, 0.14, 1.0), "band")
		var rail_x: float = side * 4.58
		_rod(_region, Vector3(rail_x, 1.02, direction * 17.75), Vector3(rail_x, 4.02, direction * 26.75), 0.043, "iron")
		for step in [0, 4, 8, 12, 16]:
			var z: float = direction * (18.05 + step * 0.5)
			var y: float = step / 6.0
			_rod(_region, Vector3(rail_x, y + 0.68, z), Vector3(x - side * 0.17, y + 0.69, z), 0.027, "iron")
			_rod(_region, Vector3(rail_x, y + 0.69, z), Vector3(rail_x, y + 1.04, z), 0.027, "iron")
		_box(_region, Vector3(x, 4.59, stair_z), Vector3(0.57, 0.20, 9.20), "iron")
		for zz in [19.0, 22.7, 25.45]:
			_box(_region, Vector3(x - side * 0.253, 3.27, direction * zz), Vector3(0.16, 0.19, 0.48), "iron")
			_box(_region, Vector3(x - side * 0.344, 3.26, direction * zz), Vector3(0.032, 0.10, 0.34), "nightlight")
			_light(Vector3(x - side * 0.52, 3.17, direction * zz), Color("92b9cb"), 1.25, 5.0)
	_box(_region, Vector3(0, 4.03, direction * 18.07), Vector3(10.42, 1.18, 0.78), "concrete", true)
	var entry_yaw := 0.0 if direction > 0 else PI
	var text := "14    UNDERPASS" if direction > 0 else "14    NORTH STAIR"
	_sign(_region, text, Vector3(0, 4.06, direction * 18.48), Vector2(5.1, 0.60), entry_yaw, "blue")
	for x in [-4.38, 4.38]:
		for index in range(5):
			_box(_region, Vector3(x, 3.55 + index * 0.115, direction * 18.476), Vector3(0.55, 0.056, 0.026), "paint")
	_build_surface(direction)
	if direction > 0:
		_service_hatch()
	else:
		_north_gate()


func _build_surface(direction: int) -> void:
	_box(_region, Vector3(0, 2.75, direction * 34.50), Vector3(18.0, 0.5, 15.04), "asphalt", true)
	_box(_region, Vector3(0, 3.035, direction * 29.54), Vector3(10.13, 0.071, 5.0), "screed")
	for side in [-1, 1]:
		var x: float = side * 7.2
		_box(_region, Vector3(x, 3.03, direction * 22.47), Vector3(4.03, 0.26, 9.15), "concrete", true)
		_box(_region, Vector3(side * 9.25, 3.89, direction * 30.08), Vector3(0.46, 1.78, 23.6), "concrete", true)
		_box(_region, Vector3(x, 3.21, direction * 32.05), Vector3(3.84, 0.37, 0.34), "concrete", true)
		_box(_region, Vector3(side * 4.69, 3.56, direction * 29.65), Vector3(0.35, 1.06, 4.82), "iron", true)
		for index in range(1, 5):
			var far_x: float = side * (11.0 + index * 3.72)
			var height := _random.randf_range(5.2, 14.0)
			var far_z := direction * (16.8 + float(index % 3) * 5.3)
			_facade(Vector3(far_x, 3.0 + height / 2.0, far_z), Vector3(3.45, height, 5.65), -side)
		_build_street_lamp(Vector3(side * 6.5, 3.12, direction * 29.2), -side)
	for x in [-3.35, -2.33, -1.31, -0.29, 0.73, 1.75, 2.77, 3.79]:
		_box(_region, Vector3(x, 3.008, direction * 34.3), Vector3(0.52, 0.014, 2.7), "cream")
	_box(_region, Vector3(0, 4.08, direction * 40.8), Vector3(18.1, 2.14, 0.69), "concrete", true)
	for index in range(10):
		var x := -14.0 + 3.1 * index
		var height := _random.randf_range(3.0, 8.6)
		_box(_region, Vector3(x, 3.0 + height * 0.5, direction * (42.6 + index % 3 * 3.1)),
				Vector3(2.7, height, 3.5), "concrete")


func _facade(center: Vector3, size: Vector3, side: int) -> void:
	_box(_region, center, size, "brick")
	_box(_region, center + Vector3(0, size.y * 0.5, 0), Vector3(size.x + 0.13, 0.25, size.z + 0.18), "iron")
	var floor_count := int(size.y / 2.2)
	for row in range(floor_count):
		for column in [-1, 0, 1]:
			var p := center + Vector3(side * (size.x * 0.5 + 0.028), -size.y / 2.0 + 1.28 + row * 2.16, column * 1.53)
			_box(_region, p, Vector3(0.12, 1.30, 0.87), "black")
			if _random.randf() > 0.85:
				_box(_region, p + Vector3(side * 0.074, 0, 0), Vector3(0.018, 1.15, 0.71), "window")


func _build_street_lamp(base: Vector3, arm_direction: int) -> void:
	var top := base + Vector3(0, 5.0, 0)
	var arm := top + Vector3(arm_direction * 1.20, 0, 0)
	_rod(_region, base, top, 0.082, "iron")
	_rod(_region, top, arm, 0.045, "iron")
	_box(_region, arm, Vector3(0.63, 0.12, 0.29), "iron")
	_box(_region, arm - Vector3.UP * 0.065, Vector3(0.47, 0.035, 0.19), "warm")
	_light(arm - Vector3.UP * 0.19, Color("e1aa69"), 2.2, 10.2)


func _service_hatch() -> void:
	# The bent frame genuinely requires crouching. The handle is on the inside face.
	_box(_region, Vector3(0, 1.56, 17.57), Vector3(9.64, 0.35, 0.32), "iron", true)
	for x in [-4.55, -2.22, 2.22, 4.55]:
		_box(_region, Vector3(x, 0.75, 17.57), Vector3(0.12, 1.55, 0.25), "iron")
	for index in range(17):
		var x := -4.57 + index * 0.565
		_box(_region, Vector3(x, 1.41, 17.37), Vector3(0.30, 0.065, 0.035), "paint")
		_box(_region, Vector3(x, 1.41, 17.77), Vector3(0.30, 0.065, 0.035), "paint")
	var latch := Vector3(0.95, 0.96, 17.24)
	_box(_region, Vector3(0.95, 0.78, 17.44), Vector3(1.00, 1.31, 0.25), "rust", true)
	var cloth := _box(_region, Vector3(1.39, 0.16, 17.23), Vector3(0.24, 0.21, 0.065), "fabric")
	cloth.rotation.z = -0.37
	_box(_region, latch, Vector3(0.48, 0.37, 0.22), "rust")
	_rod(_region, latch - Vector3(0.14, 0.11, 0.15), latch + Vector3(0.14, 0.11, -0.15), 0.042, "paint")
	_sign(_region, "STREET HATCH", Vector3(0.95, 1.16, 17.35), Vector2(0.9, 0.23), PI, "iron")
	_station("hatch", latch - Vector3(0.0, 0.0, 0.12), Vector3(0.58, 0.50, 0.18))


func _north_gate() -> void:
	for x in [-4.0, 4.0]:
		_box(_region, Vector3(x, 1.71, -17.5), Vector3(0.20, 3.42, 0.55), "iron")
	_box(_region, Vector3(0, 3.16, -17.5), Vector3(8.1, 0.39, 1.06), "iron")
	for side in [-1, 1]:
		_box(_region, Vector3(side * 4.42, 0.64, -17.54), Vector3(0.58, 1.28, 0.61), "concrete", true)
	var winch := Vector3(2.82, 1.03, -17.28)
	_box(_region, winch - Vector3.UP * 0.62, Vector3(0.48, 0.80, 0.52), "iron", true)
	_cylinder(_region, winch, 0.28, 0.29, 0.32, "rust").rotation.x = PI / 2.0
	for index in range(4):
		var angle := TAU * index / 4.0
		_rod(_region, winch + Vector3(0.0, 0.0, 0.19), winch + Vector3(cos(angle), sin(angle), 0.19) * Vector3(0.36, 0.36, 1.0),
				0.032, "iron")
	_box(_region, winch + Vector3(0.25, 0.25, 0.22), Vector3(0.16, 0.085, 0.10), "paint")
	_sign(_region, "MANUAL LIFT", Vector3(3.16, 1.59, -17.48), Vector2(1.42, 0.29), 0.0, "iron")
	_station("winch", winch + Vector3(0, 0.03, 0.24), Vector3(0.76, 0.72, 0.17))
	# A battery-backed lamp at the lift puts a raking light on the shutter during the alarm.
	var beacon_at := Vector3(3.91, 2.46, -17.17)
	_passage_art.sconce(_damage, beacon_at, 0.0, 0.78)
	_cylinder(_damage, beacon_at + Vector3(0, 0.12, 0.12), 0.057, 0.066, 0.18, "redlight")
	_gate_beacon = _light(beacon_at + Vector3(-0.15, 0.10, 0.38), Color("ff703c"), 1.6, 7.4, true)
	_gate_beacon.omni_attenuation = 1.05
	_gate_beacon.light_volumetric_fog_energy = 1.36
	var exit_post := Vector3(1.45, 3.98, -29.45)
	_box(_region, exit_post - Vector3.UP * 0.42, Vector3(0.13, 1.22, 0.14), "iron", true)
	_sign(_region, "NORTH FERRY   ↑", exit_post, Vector2(1.34, 0.42), 0.0, "band")
	_station("exit", exit_post + Vector3(0, 0.08, 0.10), Vector3(1.43, 0.60, 0.15))
	_light(exit_post + Vector3(-0.6, 1.06, 0.34), Color("b8d0d3"), 1.85, 4.2)


func _build_service() -> void:
	_box(_region, Vector3(9.39, -0.21, -7), Vector3(9.18, 0.42, 6.34), "screed", true)
	_box(_region, Vector3(9.39, 3.21, -7), Vector3(9.18, 0.46, 6.38), "chipped", true)
	for z in [-10.18, -3.82]:
		_box(_region, Vector3(9.42, 1.50, z), Vector3(9.20, 3.0, 0.32), "concrete", true)
		_rod(_region, Vector3(5.05, 2.61, z - signf(z + 7.0) * 0.26),
				Vector3(13.56, 2.61, z - signf(z + 7.0) * 0.26), 0.083, "rust")
	_box(_region, Vector3(13.95, 1.52, -7), Vector3(0.37, 3.04, 6.52), "concrete", true)
	for z in [-9.64, -4.36]:
		_box(_region, Vector3(4.99, 1.49, z), Vector3(0.40, 3.02, 0.69), "concrete", true)
	for z in [-8.95, -5.07]:
		_box(_region, Vector3(4.95, 1.45, z), Vector3(0.27, 2.90, 0.19), "iron")
	_box(_region, Vector3(4.94, 2.71, -7.01), Vector3(0.33, 0.38, 4.00), "iron")
	_sign(_region, "AUTHORIZED SERVICE  /  B2", Vector3(4.735, 2.71, -7.02), Vector2(3.88, 0.36), -PI / 2.0, "paint")
	var switch := Vector3(4.63, 1.16, -4.89)
	_box(_region, switch, Vector3(0.14, 0.34, 0.32), "iron")
	_box(_region, switch + Vector3(-0.088, 0, 0), Vector3(0.06, 0.125, 0.16), "paint")
	_box(_region, switch + Vector3(-0.12, 0.05, 0), Vector3(0.032, 0.04, 0.09), "warm")
	_station("switch", switch + Vector3(-0.15, 0.04, -0.03), Vector3(0.18, 0.50, 0.54))
	var fuse := Vector3(11.67, 1.29, -9.88)
	_box(_region, fuse, Vector3(0.91, 0.93, 0.25), "iron", true)
	_box(_region, fuse + Vector3(0, -0.10, 0.16), Vector3(0.73, 0.42, 0.043), "black")
	for i in range(5):
		var slot := fuse + Vector3(-0.248 + i * 0.124, -0.10, 0.20)
		_box(_region, slot, Vector3(0.074, 0.24, 0.063), "cream")
		_box(_region, slot + Vector3(0, 0.031, 0.044), Vector3(0.065, 0.044, 0.043), "red")
	_sign(_region, "B2  /  WORK LIGHTS", fuse + Vector3(0, 0.31, 0.145), Vector2(0.81, 0.18), 0.0, "paint")
	_station("fuse", fuse + Vector3(0, -0.02, 0.30), Vector3(1.05, 0.93, 0.15))
	_paper(_region, "register", Vector3(12.86, 1.49, -9.96), 0.0)
	var brace := Vector3(9.0, 0.98, -8.40)
	_box(_region, brace - Vector3.UP * 0.48, Vector3(1.44, 0.96, 0.86), "iron", true)
	_box(_region, brace + Vector3(0, 0.06, 0.05), Vector3(1.61, 0.14, 0.92), "rust")
	_rod(_region, brace + Vector3(-0.56, 0.13, 0.43), brace + Vector3(0.22, 1.52, -0.13), 0.09, "timber")
	_rod(_region, brace + Vector3(0.69, 0.16, -0.11), brace + Vector3(0.69, 1.65, -0.11), 0.125, "iron")
	_sign(_region, "LIFT GEAR", brace + Vector3(0.22, -0.32, 0.449), Vector2(0.72, 0.19), 0.0, "paint")
	_station("brace", brace + Vector3(0, 0.08, 0.47), Vector3(1.45, 0.62, 0.17))
	var machinery := Vector3(12.55, 0.46, -4.58)
	_box(_region, machinery, Vector3(1.82, 0.92, 1.01), "iron", true)
	_box(_region, machinery + Vector3(0.0, 0.35, 0.0), Vector3(1.90, 0.15, 1.08), "rust")
	for x in [11.95, 12.6, 13.15]:
		_rod(_region, Vector3(x, 0.91, -4.5), Vector3(x, 2.6, -4.5), 0.12, "iron")
		_cylinder(_region, Vector3(x, 1.43, -4.5), 0.17, 0.17, 0.11, "rust")
	for x in [6.2, 9.5, 12.2]:
		_drain(Vector3(x, 0.012, -6.74))
	_fluorescent(Vector3(6.12, 2.83, -6.94), _region, true)
	_service_light = _light(Vector3(11.66, 2.55, -7.63), Color("809cbf"), 0.56, 6.1)
	_box(_region, Vector3(11.66, 2.85, -7.63), Vector3(0.54, 0.12, 0.25), "iron")
	_box(_region, Vector3(11.66, 2.76, -7.63), Vector3(0.44, 0.09, 0.17), "nightlight")
	_emergency_light = _light(Vector3(6.12, 2.41, -5.61), Color("fa5642"), 0.0, 6.2)
	_box(_region, Vector3(6.12, 2.73, -5.61), Vector3(0.25, 0.13, 0.31), "iron")
	_box(_damage, Vector3(6.12, 2.61, -5.61), Vector3(0.14, 0.16, 0.21), "redlight")


func _build_shelter() -> void:
	_radio()
	_pantry()
	var shelter_art := ShelterArt.new()
	shelter_art.name = "ShelterFurnishings"
	_home.add_child(shelter_art)
	shelter_art.assemble(self, _region)
	_shelter_table()
	_bench()
	_locker()
	_supply_crates()
	var cover := Vector3(-4.15, 0.43, -12.77)
	_crate(_region, cover, Vector3(1.18, 0.86, 2.29), true)
	_crate(_region, cover + Vector3(-0.32, 0.38, 0.62), Vector3(0.42, 0.55, 0.75), false)
	_box(_region, cover + Vector3(0.635, 0.13, 0), Vector3(0.041, 0.36, 0.65), "cream")
	_label(_region, "CIVIL DEFENCE", cover + Vector3(0.662, 0.15, 0), 0.055, PI / 2.0, Color("3c4842"))
	_station("cover", cover + Vector3(0.72, 0.12, 0), Vector3(0.21, 0.65, 1.15))


func _radio() -> void:
	var counter := Vector3(-4.29, 0.91, 8.43)
	_box(_region, counter, Vector3(0.98, 0.14, 1.72), "timber", true)
	for z in [-0.66, 0.66]:
		_box(_region, counter + Vector3(0.26, -0.45, z), Vector3(0.095, 0.90, 0.10), "iron", true)
	var radio := counter + Vector3(0.02, 0.28, 0.04)
	_box(_region, radio, Vector3(0.50, 0.41, 0.91), "iron", true)
	_box(_region, radio + Vector3(0.26, 0.04, -0.22), Vector3(0.038, 0.12, 0.35), "black")
	_box(_region, radio + Vector3(0.283, 0.045, -0.22), Vector3(0.023, 0.047, 0.27), "nightlight")
	for i in range(6):
		_box(_region, radio + Vector3(0.266, -0.10 + i * 0.029, 0.16), Vector3(0.03, 0.009, 0.29), "black")
	_rod(_region, radio + Vector3(-0.15, 0.20, -0.37), radio + Vector3(-0.18, 0.77, -0.23), 0.017, "iron")
	_cylinder(_region, radio + Vector3(0.27, -0.090, -0.23), 0.065, 0.065, 0.081, "rust").rotation.z = PI / 2.0
	_sign(_region, "ORREL  /  MUNICIPAL TRANSIT", Vector3(-4.77, 1.88, 8.43), Vector2(2.43, 0.33), PI / 2.0, "blue")
	_station("radio", radio + Vector3(0.34, 0, 0), Vector3(0.16, 0.49, 1.02))
	_light(Vector3(-3.93, 2.28, 8.24), Color("b9c6ad"), 0.8, 3.3)


func _pantry() -> void:
	var position := Vector3(4.16, 0, 5.35)
	for y in [0.17, 0.78, 1.42, 1.94]:
		_box(_region, position + Vector3.UP * y, Vector3(0.95, 0.078, 2.10), "iron", y == 0.78)
	for xx in [-0.40, 0.40]:
		for zz in [-0.96, 0.96]:
			_box(_region, position + Vector3(xx, 0.98, zz), Vector3(0.077, 1.95, 0.077), "iron", true)
	for z in [-0.53, -0.26, 0.03, 0.29]:
		var tin := position + Vector3(-0.12, 0.93, z)
		var parent := _food_tins if z < 0.0 else _region
		_tin(parent, tin, "cream" if z < 0.0 else "paint")
		if z < 0.0:
			_label(parent, "PEARS", tin + Vector3(-0.078, 0.006, 0), 0.021, -PI / 2.0, Color("545f47"))
	_box(_region, position + Vector3(0.12, 0.30, -0.42), Vector3(0.55, 0.17, 0.73), "timber")
	_box(_region, position + Vector3(0.07, 1.58, 0.65), Vector3(0.47, 0.20, 0.59), "fabric")
	_sign(_region, "SUPPLIES", position + Vector3(-0.51, 1.95, 0), Vector2(1.29, 0.24), -PI / 2.0, "iron")
	_station("pantry", position + Vector3(-0.52, 0.97, -0.08), Vector3(0.17, 0.43, 1.57))


func _shelter_table() -> void:
	var top := Vector3(-3.24, 0.88, 0.29)
	_body(_region, top, Vector3(1.25, 0.12, 2.65), 1)
	for x in [-0.52, 0.52]:
		for z in [-1.11, 1.11]:
			_body(_region, top + Vector3(x, -0.45, z), Vector3(0.12, 0.86, 0.13), 1)
	_station("table", top + Vector3(0.24, 0.207, 0.72), Vector3(0.69, 0.19, 0.71))
	_station("board", Vector3(-3.07, 1.028, -0.37), Vector3(0.77, 0.19, 0.74))
	_home_light = _light(Vector3(-3.53, 1.19, 0.53), Color("ffc189"), 0.32, 6.2, true)
	_home_light.omni_attenuation = 1.77
	_home_light.shadow_bias = 0.035
	_home_light.shadow_normal_bias = 1.3
	_home_light.shadow_blur = 1.6
	_home_light.light_size = 0.11
	_home_light.light_specular = 0.12
	_wall_lantern_light = _light(Vector3(-4.22, 1.82, 1.92), Color("ffb16a"), 0.0, 3.45)
	_wall_lantern_light.omni_attenuation = 1.65
	_passage_art.sconce(_home, Vector3(-4.70, 2.51, -2.08), PI / 2.0, 0.8)
	_seat_lamp = _light(Vector3(-3.87, 2.66, -2.06), Color("eabd95"), 0.0, 4.31)
	_seat_lamp.omni_attenuation = 1.48


func _bench() -> void:
	var seat := Vector3(-4.23, 0.54, -2.62)
	_box(_region, seat, Vector3(0.91, 0.15, 2.26), "timber", true)
	for z in [-0.89, 0.89]:
		_box(_region, seat + Vector3(0, -0.31, z), Vector3(0.59, 0.49, 0.17), "iron", true)
	for height in [0.37, 0.62]:
		_box(_region, seat + Vector3(-0.41, height, 0), Vector3(0.13, 0.18, 2.26), "timber", true)
	_station("bench", seat + Vector3(0.52, 0.23, 0), Vector3(0.16, 0.66, 2.17))


func _locker() -> void:
	var locker := Vector3(4.35, 0.99, -11.0)
	_box(_region, locker, Vector3(0.82, 1.98, 1.30), "iron", true)
	_box(_region, locker + Vector3(-0.43, 0.0, 0), Vector3(0.073, 1.90, 1.17), "blue")
	for i in range(5):
		_box(_region, locker + Vector3(-0.477, 0.55 - i * 0.047, 0), Vector3(0.024, 0.013, 0.54), "black")
	_box(_region, locker + Vector3(-0.485, 0, 0.42), Vector3(0.052, 0.19, 0.069), "rust")
	_sign(_region, "EQUIPMENT", locker + Vector3(-0.479, 0.20, 0), Vector2(0.87, 0.23), -PI / 2.0, "paint")
	_station("locker", locker + Vector3(-0.56, 0.04, 0), Vector3(0.17, 1.44, 1.11))


func _supply_crates() -> void:
	var crate := Vector3(4.02, 0.34, 1.3)
	_crate(_region, crate, Vector3(0.96, 0.68, 1.52), true)
	_crate(_sorted_crates, crate + Vector3(0.16, 0.54, -0.35), Vector3(0.68, 0.40, 0.71), false)
	_crate(_sorted_crates, crate + Vector3(0.15, 0.47, 0.42), Vector3(0.71, 0.26, 0.52), false)
	_station("crates", crate + Vector3(-0.56, 0.26, 0), Vector3(0.18, 0.74, 1.42))


func _noticeboard() -> void:
	var p := Vector3(4.77, 1.78, 12.4)
	_box(_region, p, Vector3(0.09, 1.15, 2.3), "timber")
	_sign(_region, "ORREL MUNICIPAL TRANSIT", p + Vector3(-0.07, 0.46, 0), Vector2(2.16, 0.19), -PI / 2.0, "blue")
	for i in range(6):
		var notice := _box(_region, p + Vector3(-0.06, 0.03 - i % 2 * 0.18, -0.85 + i * 0.32),
				Vector3(0.018, 0.38, 0.25), "cream")
		notice.rotation.x = _random.randf_range(-0.15, 0.15)
		for row in range(4):
			_box(_region, notice.position + Vector3(-0.015, 0.12 - row * 0.062, 0), Vector3(0.025, 0.014, 0.17), "iron")
	_sign(_region, "←  NORTH FERRY", p + Vector3(-0.11, -0.41, 0), Vector2(1.93, 0.22), -PI / 2.0, "iron")


func _wayfinding_stencil() -> void:
	var center := Vector3(-4.775, 1.44, 11.55)
	var head := _cylinder(_region, center + Vector3(0, 0.33, -0.10), 0.079, 0.079, 0.015, "cream")
	head.rotation.z = PI / 2.0
	for stroke in [
		[Vector2(0.23, 0.16), Vector2(0.04, 0.05)],
		[Vector2(0.04, 0.05), Vector2(0.16, -0.16)],
		[Vector2(0.16, -0.16), Vector2(0.12, -0.36)],
		[Vector2(0.04, 0.05), Vector2(-0.16, -0.12)],
		[Vector2(-0.16, -0.12), Vector2(-0.37, -0.13)],
		[Vector2(0.0, 0.21), Vector2(-0.22, 0.13)],
		[Vector2(-0.22, 0.13), Vector2(-0.32, 0.25)],
		[Vector2(0.0, 0.21), Vector2(0.04, 0.05)],
	]:
		_rod(_region, center + Vector3(0, stroke[0].y, stroke[0].x),
				center + Vector3(0, stroke[1].y, stroke[1].x), 0.024, "cream")
	for index in range(8):
		var angle := PI * index / 8.0
		var next_angle := PI * (index + 1) / 8.0
		_rod(_region, center + Vector3(0, 0.45 + sin(angle) * 0.22, -0.10 + cos(angle) * 0.26),
				center + Vector3(0, 0.45 + sin(next_angle) * 0.22, -0.10 + cos(next_angle) * 0.26), 0.011, "red")
	_rod(_region, center + Vector3(0, 0.42, -0.34), center + Vector3(0, 0.42, 0.15), 0.011, "red")
	_label(_region, "NORTH  ←", center + Vector3(0.013, 0.07, -0.96), 0.17, PI / 2.0, Color("ddd6bb"))


func _build_crisis() -> void:
	_paper(_damage, "order", Vector3(4.74, 1.52, -14.65), -PI / 2.0)
	# Street access is sealed from above when the shelter is found.
	_south_seal_body = _body(self, Vector3(0, 0.79, 17.86), Vector3(9.65, 1.58, 0.21), 0)
	_box(_damage, Vector3(0, 0.64, 17.86), Vector3(9.61, 1.28, 0.19), "iron")
	for index in range(8):
		var x := -4.28 + index * 1.22
		_box(_damage, Vector3(x, 0.66, 17.744), Vector3(0.13, 1.32, 0.065), "rust")
	_sign(_damage, "SOUTH ACCESS SEALED", Vector3(0, 0.79, 17.726), Vector2(2.54, 0.32), PI, "red")
	for z in [-2.05, 5.96, -10.8, -14.7]:
		for i in range(10):
			var center := Vector3(_random.randf_range(2.4, 4.6) * signf(z), _random.randf_range(0.015, 0.045), z + _random.randf_range(-1.0, 1.0))
			var piece := _box(_damage, center, Vector3(_random.randf_range(0.08, 0.28), 0.047, _random.randf_range(0.07, 0.26)),
					"tile" if i % 3 == 0 else "concrete")
			piece.rotation = Vector3(_random.randf_range(-0.2, 0.2), _random.randf_range(0, TAU), _random.randf_range(-0.18, 0.18))
	var fallen := _box(_damage, Vector3(2.8, 0.15, -10.64), Vector3(0.21, 0.13, 2.16), "iron")
	fallen.rotation.y = -0.48
	_box(_damage, Vector3(2.84, 0.21, -10.53), Vector3(0.092, 0.055, 1.22), "nightlight").rotation.y = -0.48
	var splinter := _box(_damage, Vector3(3.59, 0.11, 1.75), Vector3(0.21, 0.22, 1.14), "timber")
	splinter.rotation.y = 0.92
	for index in range(17):
		var height := 2.78 - index * 0.13
		var z := -15.4 + 0.24 * sin(index * 0.57)
		_rod(_damage, Vector3(4.765, height, z), Vector3(4.765, height - 0.14, z + 0.08 * cos(index * 0.61)),
				0.012 + 0.008 * sin(index), "black")
		if index % 4 == 0:
			_rod(_damage, Vector3(4.763, height, z), Vector3(4.763, height - 0.07, z + 0.28), 0.014, "black")
	_passage_art.damaged_shutter(self, _seal)
	for x in [-3.85, 3.85]:
		_box(_seal, Vector3(x, 1.42, -17.43), Vector3(0.30, 2.78, 0.23), "concrete")
	for i in range(16):
		var x := -3.92 + i * 0.49
		var y := _random.randf_range(0.22, 0.46)
		_box(_seal, Vector3(x, y * 0.5, -17.45), Vector3(0.56, y, 0.34), "concrete").rotation.y = _random.randf_range(-0.13, 0.13)
	_sign(_seal, "ACCESS SEALED", Vector3(0, 1.76, -17.23), Vector2(2.36, 0.42), 0.0, "red")
	# Keep the temporary gate outside the bake hierarchy. The path is needed after it rises.
	_seal_body = _body(self, Vector3(0, 1.52, -17.62), Vector3(9.65, 3.03, 0.22), 0)


func _build_navigation() -> void:
	var navigation := NavigationMesh.new()
	navigation.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	navigation.geometry_collision_mask = 1
	navigation.cell_size = 0.25
	navigation.cell_height = 0.25
	navigation.agent_height = 1.75
	navigation.agent_radius = 0.50
	navigation.agent_max_climb = 0.25
	navigation.agent_max_slope = 38.0
	navigation.region_min_size = 2.0
	_region.navigation_mesh = navigation
	_region.bake_navigation_mesh(false)


func _refresh_mode() -> void:
	if _show_title != _title_scene():
		_apply_chapter(Run.chapter)


func _title_scene() -> bool:
	return Run.mode in ["menu", "credits"] or (Run.mode == "settings" and Run.settings_return == "menu")


func _apply_chapter(chapter: int) -> void:
	_chapter = chapter
	_show_title = _title_scene()
	var crisis := chapter >= 5 and not _show_title
	_damage.visible = crisis
	_gate_beacon.visible = crisis
	_seal.visible = chapter == 6 and not _show_title
	_seal_body.set_deferred("collision_layer", 1 if chapter == 6 else 0)
	_south_seal_body.set_deferred("collision_layer", 1 if chapter >= 5 else 0)
	_sky.fog_density = 0.018 if crisis else 0.010
	for index in range(_corridor_lights.size()):
		var failed := crisis and [0, 1, 3].has(index)
		var habitation := index == 3 or index == 4
		_corridor_lights[index].light_energy = 0.025 if failed else (0.19 if habitation else 1.36)
		_corridor_glass[index].material_override = _surfaces["nightlight"] if failed else _surfaces["light"]
	_emergency_light.light_energy = 0.87 if crisis else 0.0
	_refresh_story_props()


func _refresh_story_props() -> void:
	var occupied: bool = _show_title or _chapter >= 3 or (_chapter == 2 and Run.flags.get("share", false))
	_home.visible = occupied
	_food_tins.visible = _show_title or not Run.flags.get("food", false)
	_sorted_crates.visible = _show_title or Run.flags.get("prepare", false)
	_home_light.light_energy = 1.84 if occupied else 0.22
	_wall_lantern_light.light_energy = 1.04 if occupied else 0.0
	_seat_lamp.light_energy = 0.84 if occupied else 0.0
	if _chapter >= 5 and not _show_title:
		_home_light.light_energy = 1.02
		_wall_lantern_light.light_energy = 0.44
		_seat_lamp.light_energy = 0.10
	var powered: bool = Run.flags.get("stabilize", false)
	_service_light.light_energy = 1.8 if powered else 0.64
	_service_light.light_color = Color("afcaca") if powered else Color("809cbf")


func _fluorescent(center: Vector3, parent: Node3D, dim: bool) -> void:
	var glass := _passage_art.fluorescent(self, parent, center, dim)
	var fixture := _light(center - Vector3(0.0, 0.27, 0), Color("d1dbd9") if not dim else Color("a4b5bb"),
			0.73 if dim else 1.6, 7.1 if not dim else 6.0)
	if not dim:
		_corridor_lights.append(fixture)
		_corridor_glass.append(glass)


func _drain(point: Vector3) -> void:
	_box(_region, point, Vector3(0.38, 0.026, 0.55), "black")
	for index in range(8):
		_box(_region, point + Vector3(0, 0.012, -0.22 + index * 0.062), Vector3(0.34, 0.012, 0.024), "iron")


func _crate(parent: Node3D, center: Vector3, size: Vector3, solid: bool) -> void:
	_box(parent, center, size, "timber", solid)
	for xx in [-1, 1]:
		for zz in [-1, 1]:
			_box(parent, center + Vector3(xx * (size.x * 0.5 - 0.028), 0, zz * (size.z * 0.5 - 0.057)),
					Vector3(0.079, size.y + 0.041, 0.14), "rust")
	for zz in [-1, 1]:
		_box(parent, center + Vector3(0, size.y * 0.26, zz * (size.z * 0.5 + 0.007)), Vector3(size.x, 0.027, 0.021), "iron")
		_box(parent, center + Vector3(0, -size.y * 0.16, zz * (size.z * 0.5 + 0.007)), Vector3(size.x, 0.027, 0.021), "iron")


func _tin(parent: Node3D, center: Vector3, color: String) -> void:
	_cylinder(parent, center, 0.075, 0.075, 0.15, "iron")
	_cylinder(parent, center, 0.077, 0.077, 0.091, color)
	_cylinder(parent, center + Vector3.UP * 0.072, 0.081, 0.081, 0.011, "cream")


func _station(id: String, center: Vector3, size: Vector3) -> void:
	var collider := _body(_region, center, size, 2)
	collider.name = id.capitalize()
	collider.set_meta("action_id", id)
	_stations[id] = center


func _body(parent: Node3D, center: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var collider := StaticBody3D.new()
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hitbox.shape = shape
	collider.position = center
	collider.collision_layer = layer
	collider.collision_mask = 0
	collider.add_child(hitbox)
	parent.add_child(collider)
	return collider


func _box(parent: Node3D, center: Vector3, size: Vector3, material: String, solid := false) -> MeshInstance3D:
	var primitive := BoxMesh.new()
	primitive.size = size
	if solid:
		_body(parent, center, size, 1)
	return _mesh(parent, center, primitive, material, size.x * size.y * size.z >= 0.026)


func _cylinder(parent: Node3D, center: Vector3, top: float, bottom: float, length: float, material: String) -> MeshInstance3D:
	var primitive := CylinderMesh.new()
	primitive.top_radius = top
	primitive.bottom_radius = bottom
	primitive.height = length
	primitive.radial_segments = 10
	primitive.rings = 1
	return _mesh(parent, center, primitive, material, false)


func _rod(parent: Node3D, start: Vector3, finish: Vector3, radius: float, material: String) -> void:
	var segment := _cylinder(parent, (start + finish) * 0.5, radius, radius, start.distance_to(finish), material)
	segment.quaternion = Quaternion(Vector3.UP, start.direction_to(finish))


func _mesh(parent: Node3D, center: Vector3, primitive: PrimitiveMesh, material: String, cast_shadow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = primitive
	node.position = center
	node.material_override = _surfaces[material]
	if not cast_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _sign(parent: Node3D, words: String, position: Vector3, size: Vector2, yaw: float, material: String) -> void:
	var backing := _box(parent, position, Vector3(size.x, size.y, 0.046), material)
	backing.rotation.y = yaw
	var label_point := position + Vector3(0, 0, 0.029).rotated(Vector3.UP, yaw)
	_label(parent, words, label_point, size.y * 0.40, yaw, Color("e2dfc9"))


func _paper(parent: Node3D, id: String, at: Vector3, yaw: float) -> void:
	var copy: Dictionary = Papers.PAPERS[id]
	var clip := Node3D.new()
	clip.name = "CollectionRegister" if id == "register" else "NorthClosureOrder"
	clip.position = at
	clip.rotation.y = yaw
	parent.add_child(clip)
	_box(clip, Vector3.ZERO, Vector3(1.07, 1.18, 0.045), "timber")
	_box(clip, Vector3(0,-0.018,0.029), Vector3(1.01, 1.095, 0.012), "cream")
	_box(clip, Vector3(0,0.535,0.052), Vector3(0.34,0.063,0.024), "iron")
	var ink := Color("#19262b")
	_label(clip, copy.office, Vector3(0,0.41,0.038), 0.047, 0, ink)
	_label(clip, copy.title, Vector3(0,0.302,0.038), 0.073, 0, ink)
	_box(clip, Vector3(0,0.232,0.037), Vector3(0.87,0.008,0.004), "blue")
	for i in range(copy.lines.size()):
		_label(clip, copy.lines[i], Vector3(0,0.162-i*0.076,0.039), 0.039, 0, ink)
	_label(clip, copy.stamp, Vector3(0,-0.423,0.039), 0.052, 0, Color("#782c27"))
	var forward := Vector3.BACK.rotated(Vector3.UP,yaw)
	var extent := Vector3(1.02,1.04,0.07) if is_zero_approx(yaw) else Vector3(0.07,1.04,1.02)
	_station(id, at + forward * 0.085, extent)


func _label(parent: Node3D, words: String, position: Vector3, font_height: float, yaw: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 42
	label.outline_size = 0
	label.pixel_size = font_height / 42.0
	label.modulate = tint
	label.position = position
	label.rotation.y = yaw
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.shaded = true
	parent.add_child(label)


func _light(position: Vector3, tint: Color, energy: float, reach: float, shadows := false) -> OmniLight3D:
	var fixture := OmniLight3D.new()
	fixture.position = position
	fixture.light_color = tint
	fixture.light_energy = energy
	fixture.omni_range = reach
	fixture.omni_attenuation = 1.5
	fixture.shadow_enabled = shadows
	add_child(fixture)
	return fixture
