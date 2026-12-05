extends "res://world/level.gd"
## A public crossing during evacuation. The original level's shell, collision and stair construction are shared.
const Seats = preload("res://world/transit_seats.gd")
const Crate = preload("res://world/environment_art/props/closed_case.glb")
const Luggage = preload("res://world/environment_art/props/suitcase.glb")
const Tools = preload("res://world/environment_art/props/toolbox.glb")
const Basket = preload("res://world/environment_art/props/basket.glb")
const Lantern = preload("res://world/environment_art/props/lantern.glb")
const Dressing := preload("res://world/combat_art/crossing_dressing.gd")
const CloudCover := preload("res://core/street_art/industrial_sunset_02_puresky/industrial_sunset_02_puresky.hdr")
const STRIPS := [
	Vector3(-0.71,3.27,-16.55), Vector3(0.67,3.28,-11.15), Vector3(-0.82,3.28,-5.42),
	Vector3(0.69,3.28,0.08), Vector3(-0.91,3.26,5.52), Vector3(0.67,3.28,11.16),
	Vector3(-0.59,3.27,16.27)
]
var gate := Node3D.new()
var gate_open := false
var gate_light: OmniLight3D
var exit_sign: Label3D
var _gate_height := 0.0
var _strip_index := 0
var _lights_with_shadows: Array[Light3D] = []
var _key_shadows: Array[Light3D] = []
var _dressing := Dressing.new()

func _ready() -> void:
	name = "Crossing"
	add_to_group("passage")
	_random.seed = 170418
	_region.name = "PassageGeometry"
	add_child(_region)
	_staging_group(_damage,"AirRaidDamage")
	for unused_room in [_home,_seal,_food_tins,_sorted_crates]:
		unused_room.free()
	_build_materials()
	_dressing.finishes(self)
	_surfaces.screed.set_shader_parameter("strip_marks",PackedVector3Array(STRIPS))
	_build_environment()
	_build_passage()
	_build_access(1)
	_build_access(-1)
	# The public route is continuous. A recessed service shutter closes the former maintenance doorway.
	_wall(Vector3(5.54,1.69,-7.06),Vector3(0.34,3.38,4.63),false)
	for i in 26:
		_box(_region,Vector3(5.28,0.11+i*0.103,-7.05),Vector3(0.15,0.11,4.54),"iron")
	for z in [-9.30,-4.80]:
		_box(_region,Vector3(5.02,1.35,z),Vector3(0.58,2.7,0.16),"chipped",true)
	_box(_region,Vector3(5.06,-0.18,-7.05),Vector3(0.75,0.36,4.6),"screed",true)
	_build_public_services()
	_public_furnishings()
	_dressing.inside(self,_region)
	_dressing.street_landings(self,_region)
	_exit_barrier()
	_build_navigation()
	preload("res://world/static_fixtures.gd").batch(_region,_corridor_glass)
	_light_daylight_entries()
	_update_crossing_quality()
	Run.changed.connect(_update_crossing_quality)

func _service_hatch() -> void:
	pass

func _north_gate() -> void:
	var panel := Vector3(-3.8,4.30,-29.70)
	_box(_region,panel - Vector3(0,0.65,0.04),Vector3(0.095,1.31,0.10),"iron")
	_box(_region,panel,Vector3(0.29,0.34,0.13),"iron")
	_box(_region,panel + Vector3(0,0.103,0.073),Vector3(0.25,0.095,0.019),"cream")
	_label(_region,"FERRY CALL",panel + Vector3(0,0.102,0.088),0.046,0,Color("3a3834"))
	var ring := _cylinder(_region,panel + Vector3(0,-0.05,0.074),0.052,0.052,0.042,"paint")
	ring.rotation.x = PI / 2.0
	var button := _cylinder(_region,panel + Vector3(0,-0.05,0.097),0.028,0.028,0.021,"warm")
	button.rotation.x = PI / 2.0

func _wayfinding_stencil() -> void:
	pass

func _build_surface(direction: int) -> void:
	if direction > 0:
		super._build_surface(direction)
		return
	# The street ends at the quay lip. The ramp and remaining frontage belong to the ferry berth.
	_box(_region,Vector3(0,2.75,-31.64),Vector3(18.0,0.50,9.28),"asphalt",true)
	_box(_region,Vector3(0,3.035,-29.54),Vector3(10.13,0.071,5.0),"screed")
	for side in [-1,1]:
		var x: float = side * 7.2
		_box(_region,Vector3(x,3.03,-22.47),Vector3(4.03,0.26,9.15),"concrete",true)
		_box(_region,Vector3(side * 9.25,3.89,-27.34),Vector3(0.46,1.78,18.25),"concrete",true)
		_box(_region,Vector3(x,3.21,-32.05),Vector3(3.84,0.37,0.34),"concrete",true)
		_box(_region,Vector3(side * 4.69,3.56,-29.65),Vector3(0.35,1.06,4.82),"iron",true)
		for index in range(1,5):
			var far_x: float = side * (11.0 + index * 3.72)
			var height := _random.randf_range(5.2,14.0)
			var far_z := -(16.8 + float(index % 3) * 5.3)
			_facade(Vector3(far_x,3.0 + height / 2.0,far_z),Vector3(3.45,height,5.65),-side)
		_build_street_lamp(Vector3(side * 6.5,3.12,-29.2),-side)
	for x in [-3.35,-2.33,-1.31,-0.29,0.73,1.75,2.77,3.79]:
		_box(_region,Vector3(x,3.008,-33.95),Vector3(0.48,0.014,1.68),"cream")

func _build_environment() -> void:
	super._build_environment()
	_sky.ambient_light_color = Color("ccd4dd")
	_sky.ambient_light_energy = 0.28
	_sky.fog_density = 0.0041
	_sky.fog_light_color = Color("666d76")
	_sky.fog_light_energy = 0.55
	_sky.fog_sky_affect = 0.20
	for child in get_children():
		if child is DirectionalLight3D:
			child.light_color = Color("e4e4de")
			child.light_energy = 1.15
			child.rotation_degrees = Vector3(-29, -51, 0)
			child.directional_shadow_max_distance = 62.0
	if DisplayServer.get_name() == "headless":
		return
	var clouds := PanoramaSkyMaterial.new()
	clouds.panorama = CloudCover
	clouds.energy_multiplier = 0.72
	var sky := Sky.new()
	sky.sky_material = clouds
	_sky.sky_rotation.y = 1.15
	_sky.sky = sky
	_sky.background_mode = Environment.BG_SKY
	_sky.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_sky.tonemap_mode = Environment.TONE_MAPPER_AGX
	_sky.tonemap_exposure = 1.12
	_sky.glow_intensity = 0.27
	_sky.glow_bloom = 0.014
	_sky.glow_hdr_threshold = 1.85
	_sky.ssao_radius = 0.32
	_sky.ssao_intensity = 1.75
	_sky.ssao_light_affect = 0.24
	if RenderingServer.get_current_rendering_method() in ["mobile", "forward_plus"]:
		for z in [-8.9,8.9]:
			var room := ReflectionProbe.new()
			room.position = Vector3(0,1.48,z)
			room.size = Vector3(10.22,4.16,19.0)
			room.box_projection = true
			room.interior = true
			room.intensity = 0.71
			room.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
			room.max_distance = 21.0
			add_child(room)

func _update_crossing_quality() -> void:
	var high := bool(Run.settings.quality)
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	_sky.ssao_enabled = high and forward
	_sky.glow_enabled = high
	for light in _lights_with_shadows:
		light.shadow_enabled = high or light in _key_shadows

func finish_streetscape(streetscape: Node3D) -> void:
	_dressing.grade_streetscape(streetscape)

func _build_public_services() -> void:
	_passage_art._rng.seed = 29148
	var scan := Dressing.BrokenConcrete
	_passage_art._wet = _passage_art._condition(scan, Color("6d6d63"), true)
	_passage_art._damp = _passage_art._condition(scan, Color("8a8275"), false)
	_passage_art._spall = _passage_art._condition(scan, Color("938778"), false)
	for direction in [-1,1]:
		_passage_art._stair_wear(self,_region,direction)
	_passage_art._landing_overhead(self,_region,_damage)
	for center: Vector3 in [Vector3(4.774, 2.29, -14.71), Vector3(-4.774, 1.536, 5.45),
			Vector3(4.774, 0.42, 13.68)]:
		_passage_art._spalled_panel(self, _damage, center, Vector2(1.16, 0.85), -signf(center.x))
		_dressing.wall_fragments(self, _damage, center)

func _spot(origin: Vector3, aim: Vector3, color: Color, energy: float,
		reach: float, aperture: float, cast_shadows: bool) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.position = origin
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.spot_range = reach
	lamp.spot_angle = aperture
	lamp.spot_angle_attenuation = 1.5
	lamp.spot_attenuation = 1.34
	lamp.light_specular = 0.50
	add_child(lamp)
	lamp.look_at(aim, Vector3.FORWARD if absf(origin.direction_to(aim).y) > 0.97 else Vector3.UP)
	if cast_shadows:
		lamp.shadow_blur = 1.30
		lamp.shadow_bias = 0.06
		lamp.shadow_normal_bias = 0.56
		_lights_with_shadows.append(lamp)
	return lamp

func _fluorescent(_center: Vector3, parent: Node3D, _dim: bool) -> void:
	var index := _strip_index
	_strip_index += 1
	var center: Vector3 = STRIPS[index]
	var dead := index == 1
	var weak := index == 3
	var glass := _passage_art.fluorescent(self,parent,center,dead)
	glass.material_override = _surfaces.out_tube if dead else _surfaces.wall_tube if weak else _surfaces.tube
	_corridor_glass.append(glass)
	if dead:
		return
	var tint := Color("f3ede2") if index % 3 != 2 else Color("cee3f3")
	var source := center - Vector3.UP * 0.28
	var lamp := _spot(source, Vector3(-center.x * 0.73,0,center.z + 0.23),
		tint, 3.10 if weak else 5.75, 7.4, 57.0, true)
	if index == 2 or index == 4:
		_key_shadows.append(lamp)
	var bounce := _light(source - Vector3(0,0.08,0), tint, 0.35 if weak else 0.55, 5.6)
	bounce.light_specular = 0.16

func _light_daylight_entries() -> void:
	for end in [-1,1]:
		var flood := _spot(Vector3(-2.88,7.35,end*25.40),Vector3(0.92,0.44,end*16.9),
			Color("bccfe3"), 8.0, 17.2, 31.0, true)
		flood.light_specular = 0.64
		var reflected_day := _light(Vector3(2.48,3.81,end*23.4),Color("c9d9e7"),1.51,10.0)
		reflected_day.light_specular = 0.23

func _public_furnishings() -> void:
	for side in [-1,1]:
		var zmarks := [-11.5,3.4,11.6] if side < 0 else [-13.4,1.7,10.2]
		for z: float in zmarks:
			var seat := Seats.new()
			seat.position = Vector3(side * 4.20,0,z)
			seat.rotation.y = -side * PI/2
			seat.finish = Color("738b9a") if side < 0 else Color("748480")
			_region.add_child(seat)
			_body(_region,Vector3(side*4.21,0.36,z),Vector3(0.77,0.72,2.25),1)
	for data in [[Crate,Vector3(3.78,0,-3.9),-0.12,0.95],[Crate,Vector3(4.0,0,-2.81),1.40,0.77],
			[Luggage,Vector3(-4.18,0.03,1.56),1.29,0.9],[Tools,Vector3(-4.11,0.02,-9.71),0.19,0.88],
			[Basket,Vector3(4.12,0.03,12.23),-0.40,1.1],[Crate,Vector3(-3.97,0,6.80),1.49,1.0]]:
		var prop: Node3D = data[0].instantiate()
		prop.position = data[1]
		prop.rotation.y = data[2]
		prop.scale = Vector3.ONE*float(data[3])
		_region.add_child(prop)
		_body(_region,prop.position+Vector3.UP*0.23,Vector3(0.65,0.46,0.68)*float(data[3]),1)
	var lamp: Node3D = Lantern.instantiate()
	lamp.position = Vector3(-4.0,0.53,6.86)
	_region.add_child(lamp)
	var warmth := _light(lamp.position+Vector3(0.16,0.28,0),Color("edb882"),1.6,5.1)
	warmth.light_specular = 0.25
	var count := 0
	for z in [-13.4,-5.1,4.3,13.7]:
		var side := -1 if count % 2 == 0 else 1
		_passage_art.sconce(_region,Vector3(side*4.68,2.03,z),-side*PI/2,0.92)
		var pool := _light(Vector3(side*4.21,2.18,z),Color("ead4b6") if side<0 else Color("d5e0df"),0.88,5.7)
		pool.light_specular = 0.5
		count += 1

func _exit_barrier() -> void:
	gate.name = "EvacuationGate"
	gate.position = Vector3(0,3.04,-30.6)
	add_child(gate)
	for x in [-4.35,4.35]:
		_box(_region,gate.position+Vector3(x,1.57,0),Vector3(0.14,3.25,0.24),"iron",true)
	for i in 24:
		_box(gate,Vector3(-4.20+i*0.365,1.09,0),Vector3(0.037,2.17,0.045),"iron")
	for y in [0.12,1.02,1.16,2.12]:
		_box(gate,Vector3(0,y,0),Vector3(8.65,0.055,0.085),"iron")
	_body(gate,Vector3(0,1.09,0),Vector3(8.67,2.18,0.12),1)
	_box(_region,Vector3(0,6.12,-30.56),Vector3(8.82,0.4,0.35),"iron")
	_sign(_region,"NORTH QUAY    /    FERRY",Vector3(0,6.10,-30.35),Vector2(3.7,0.37),0,"band")
	gate_light = _light(Vector3(-3.80,5.15,-30.12),Color("ff765a"),2.2,5.4)
	exit_sign = Label3D.new()
	exit_sign.position = Vector3(-3.40,5.20,-30.30)
	exit_sign.pixel_size = 0.0035
	exit_sign.font_size = 56
	exit_sign.outline_size = 0
	exit_sign.modulate = Color("ffb29b")
	add_child(exit_sign)
	set_escape(false)

func set_escape(open: bool) -> void:
	gate_open = open
	if exit_sign:
		exit_sign.text = "BOARDING" if open else "STAND BY"
		exit_sign.modulate = Color("b6e0c4") if open else Color("ffb29b")
		gate_light.light_color = exit_sign.modulate

func _process(delta: float) -> void:
	_gate_height = move_toward(_gate_height,2.64 if gate_open else 0.0,delta*1.55)
	gate.position.y = 3.04+_gate_height
