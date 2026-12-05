extends Node3D
## Quay geometry stays fixed in world space; only the launch and its landing ramp move.

const Conditions := preload("res://world/combat_art/water_field.tres")
const Enamel := preload("res://world/combat_art/ferry_paint.gdshader")
const Harbor := preload("res://world/combat_art/harbor_water.gdshader")
const Oxide := preload("res://world/environment_art/materials/rusty_painted_metal/color.jpg")
const OxideORM := preload("res://world/environment_art/materials/rusty_painted_metal/arm.jpg")
const Concrete := preload("res://world/environment_art/materials/chipped_concrete/color.jpg")
const ConcreteNormal := preload("res://world/environment_art/materials/chipped_concrete/normal.jpg")
const ConcreteORM := preload("res://world/environment_art/materials/chipped_concrete/arm.jpg")
const Batching := preload("res://world/static_fixtures.gd")

const APRON_EDGE := -36.21
const MOORING := Vector3(0.0, 0.84, -42.92)
const APPROACH := Vector3(-37.0, 0.84, -66.0)
const BEAM := 2.88
const DECK := 2.15
const GANGWAY_WIDTH := 2.18
const GANGWAY_LENGTH := 3.92

var _vessel := Node3D.new()
var _gangway := Node3D.new()
var _landing_barrier: CollisionShape3D
var _boarding_surface: CollisionShape3D
var _water: ShaderMaterial
var _approach_fraction := 0.0
var _boarding := false
var _coats := {}


func _ready() -> void:
	name = "NorthQuayFerry"
	_coats.hull = _paint(Color("334b56"), 0.62)
	_coats.boot = _paint(Color("282b2c"), 0.77)
	_coats.band = _paint(Color("baaf94"), 0.46)
	_coats.house = _paint(Color("bdbbac"), 0.61)
	_coats.sill = _paint(Color("a9a99b"), 0.46)
	_coats.board = _paint(Color("66685a"), 0.56)
	_coats.deck = _paint(Color("656c64"), 0.66)
	_coats.frame = _paint(Color("3d4748"), 0.32)
	_coats.warning = _paint(Color("9b8050"), 0.48)
	_coats.safety = _paint(Color("a45740"), 0.31)
	_coats.rubber = _solid(Color("232526"), 0.91)
	_coats.window = _solid(Color("4d4133"), 0.43, Color("cc9b5b"), 0.56)
	_coats.glass = _glass(Color(0.31,0.41,0.43,0.24))
	_coats.smoked_glass = _glass(Color(0.55,0.43,0.32,0.37))
	_coats.upholstery = _solid(Color("314547"), 0.84)
	_coats.curtain = _solid(Color("686048"), 0.93)
	_coats.curtain.cull_mode = BaseMaterial3D.CULL_DISABLED
	_coats.roof = _paint(Color("9c9989"), 0.51)
	_coats.white_lamp = _solid(Color("f1e7c7"), 0.45, Color("f2e4c0"), 2.75)
	_coats.red_lamp = _solid(Color("b04b34"), 0.50, Color("f47553"), 2.1)
	_coats.green_lamp = _solid(Color("496959"), 0.50, Color("7bcfb0"), 2.35)
	_coats.concrete = _concrete()
	_build_berth()
	_build_gangway()
	add_child(_vessel)
	_vessel.name = "MVOrrel"
	_build_hull()
	_build_topsides()
	for group in [self,_vessel,_gangway]:
		Batching.batch(group,[])
	_sync_approach()


func set_approach(fraction: float) -> void:
	var next := clampf(fraction, 0.0, 1.0)
	if next == _approach_fraction:
		return
	_approach_fraction = next
	if is_node_ready():
		_sync_approach()


func _sync_approach() -> void:
	var traveled := smoothstep(0.0, 1.0, _approach_fraction)
	_vessel.position = APPROACH.lerp(MOORING, traveled)
	_vessel.rotation.y = -0.23 * (1.0 - traveled)
	_water.set_shader_parameter("ferry_position", _vessel.position)
	var lowered := smoothstep(0.89, 1.0, _approach_fraction)
	_gangway.rotation.x = lerpf(0.57, -0.014, lowered)
	var docked := _approach_fraction >= 1.0
	if docked != _boarding:
		_boarding = docked
		_landing_barrier.set_deferred("disabled", docked)
		_boarding_surface.set_deferred("disabled", not docked)
		_gangway.get_node("OuterBuffers").set_deferred("process_mode",
			Node.PROCESS_MODE_INHERIT if docked else Node.PROCESS_MODE_DISABLED)


func _build_berth() -> void:
	_water = ShaderMaterial.new()
	_water.shader = Harbor
	var sea := PlaneMesh.new()
	sea.size = Vector2(156, 105)
	_mesh(self, sea, Vector3(0, 1.67, -87.0), _water).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for half in [-1, 1]:
		var x: float = half * 5.08
		var near_bank := Vector3(x, 2.26, APRON_EDGE + 0.06)
		_box(self, near_bank, Vector3(7.99, 1.54, 0.70), _coats.concrete)
		_box(self, Vector3(half * 20.80, 2.24, APRON_EDGE + 0.06),
			Vector3(23.60, 1.50, 0.65), _coats.concrete)
		_box(self, Vector3(x, 3.015, APRON_EDGE + 0.18), Vector3(7.92, 0.11, 0.46), _coats.warning)
		var near_guard := Vector3(x, 3.58, APRON_EDGE + 0.04)
		_collider(self, near_guard, Vector3(7.98, 1.18, 0.16))
		for i in 5:
			var foot := Vector3(half * (1.22 + i * 1.92), 3.03, APRON_EDGE + 0.09)
			_box(self, foot + Vector3.UP * 0.48, Vector3(0.08, 0.96, 0.08), _coats.frame)
		for height in [0.36, 0.91]:
			_box(self, near_guard + Vector3.UP * (height - 0.55), Vector3(7.85, 0.075, 0.085), _coats.frame)
		for off in [2.38, 7.55]:
			_cylinder(self, Vector3(half * off, 3.20, APRON_EDGE + 0.43), 0.112, 0.092, 0.35, _coats.frame)
			_cylinder(self, Vector3(half * off, 3.39, APRON_EDGE + 0.43), 0.15, 0.11, 0.05, _coats.frame)
			_box(self, Vector3(half * off, 2.57, APRON_EDGE - 0.39), Vector3(0.18, 2.12, 0.24), _coats.rubber)
		var mast := Vector3(half * 3.36, 3.05, APRON_EDGE + 0.16)
		_cylinder(self, mast + Vector3.UP * 1.34, 0.075, 0.09, 2.67, _coats.frame)
		_box(self, mast + Vector3.UP * 2.63, Vector3(0.14, 0.095, 0.31), _coats.frame)
		_box(self, mast + Vector3.UP * 2.57, Vector3(0.10, 0.065, 0.23), _coats.white_lamp)
		_lamp(self, mast + Vector3(0, 2.46, 0.13), Color("f4d9a6"), 1.7, 5.3)
	_box(self, Vector3(0, 3.01, APRON_EDGE - 0.039), Vector3(2.30, 0.14, 0.39), _coats.warning)
	_box(self, Vector3(-3.36, 4.31, APRON_EDGE + 0.22), Vector3(1.59, 0.44, 0.06), _coats.frame)
	_label(self, "NORTH QUAY", Vector3(-3.36, 4.36, APRON_EDGE + 0.259), 0.128, Color("f1e6cf"))
	_label(self, "BERTH 02", Vector3(-3.36, 4.20, APRON_EDGE + 0.259), 0.076, Color("d1b784"))
	_landing_barrier = _collider(self, Vector3(0, 3.56, APRON_EDGE + 0.055),
		Vector3(GANGWAY_WIDTH + 0.08, 1.10, 0.13))
	_box(self, Vector3(-8, 1.64, -86.0), Vector3(111.0, 1.31, 12.28), _coats.concrete)
	for x in [-38.0,-24.0,16.0,30.0]:
		var structure_height := 1.50 + 0.73 * sin(x * 0.64)
		_box(self,Vector3(x,2.31+structure_height*0.5,-84.0),
			Vector3(10.4,structure_height,6.8),_coats.frame)


func _build_gangway() -> void:
	_gangway.name = "BoardingRamp"
	_gangway.position = Vector3(0, 3.035, APRON_EDGE + 0.06)
	add_child(_gangway)
	var middle := -GANGWAY_LENGTH * 0.5
	_box(_gangway, Vector3(0, -0.055, middle), Vector3(GANGWAY_WIDTH, 0.11, GANGWAY_LENGTH), _coats.deck)
	for z in range(1, 13):
		var mark := -float(z) * 0.29
		var bar := _box(_gangway, Vector3(0, 0.012, mark), Vector3(2.04, 0.023, 0.029), _coats.frame)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1, 1]:
		var x: float = side * 1.09
		_box(_gangway, Vector3(x, 0.11, middle), Vector3(0.08, 0.19, GANGWAY_LENGTH), _coats.warning)
		for z in [-0.10, -1.35, -2.56, -3.79]:
			_box(_gangway, Vector3(x, 0.44, z), Vector3(0.075, 0.88, 0.073), _coats.frame)
		for y in [0.46, 0.87]:
			_box(_gangway, Vector3(x, y, middle), Vector3(0.068, 0.061, GANGWAY_LENGTH), _coats.frame)
		_box(_gangway, Vector3(x * 0.87, 0.022, -0.27), Vector3(0.13, 0.015, 0.49), _coats.warning)
	_boarding_surface = _collider(self, Vector3(0, 2.957, APRON_EDGE - 1.89),
		Vector3(GANGWAY_WIDTH, 0.14, GANGWAY_LENGTH))
	_boarding_surface.disabled = true
	var buffers := Node3D.new()
	buffers.name = "OuterBuffers"
	buffers.process_mode = Node.PROCESS_MODE_DISABLED
	_gangway.add_child(buffers)
	for side in [-1, 1]:
		_collider(buffers, Vector3(side * 1.115, 0.51, middle), Vector3(0.095, 1.02, GANGWAY_LENGTH))
	# A short fenced landing keeps the edge of the launch closed beyond the boarding point.
	_collider(buffers, Vector3(0, 0.47, -3.94), Vector3(GANGWAY_WIDTH, 0.94, 0.14))


func _build_hull() -> void:
	var profile: Array[Vector2] = [
		Vector2(-10.65, 0.04), Vector2(-10.51, 0.96), Vector2(-9.84, 1.83),
		Vector2(-8.48, 2.52), Vector2(-6.33, 2.82), Vector2(-3.10, BEAM),
		Vector2(2.95, BEAM), Vector2(5.40, 2.76), Vector2(7.58, 2.34),
		Vector2(9.46, 1.48), Vector2(10.86, 0.45), Vector2(11.21, 0.034)
	]
	var heights := [0.03, 0.38, 0.80, 1.37, 1.81, 1.91, DECK]
	var widths := [0.34, 0.52, 0.79, 0.93, 0.98, 0.985, 1.0]
	var keel_bias := [0.54, 0.42, 0.25, 0.09, 0.02, 0.01, 0.0]
	var section_coats: Array[Material] = [
		_coats.boot, _coats.boot, _coats.hull, _coats.hull, _coats.band, _coats.hull
	]
	for tier in heights.size() - 1:
		var strip := SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1, 1]:
			for station in profile.size() - 1:
				var a := profile[station]
				var b := profile[station + 1]
				var corners: Array[Vector3] = [
					Vector3(a.x, heights[tier] + keel_bias[tier] * pow(absf(a.x) / 11.21, 3.8), side * a.y * widths[tier]),
					Vector3(b.x, heights[tier] + keel_bias[tier] * pow(absf(b.x) / 11.21, 3.8), side * b.y * widths[tier]),
					Vector3(a.x, heights[tier + 1] + keel_bias[tier + 1] * pow(absf(a.x) / 11.21, 3.8), side * a.y * widths[tier + 1]),
					Vector3(b.x, heights[tier + 1] + keel_bias[tier + 1] * pow(absf(b.x) / 11.21, 3.8), side * b.y * widths[tier + 1])
				]
				var indices := [0, 2, 1, 1, 2, 3] if side > 0 else [2, 0, 1, 2, 1, 3]
				for index in indices: strip.add_vertex(corners[index])
		strip.generate_normals()
		strip.index()
		_mesh(_vessel, strip.commit(), Vector3.ZERO, section_coats[tier])
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	for station in profile.size() - 1:
		var a := profile[station]
		var b := profile[station + 1]
		for point in [Vector2(a.x,-a.y), Vector2(b.x,-b.y), Vector2(a.x,a.y),
			Vector2(a.x,a.y), Vector2(b.x,-b.y), Vector2(b.x,b.y)]:
			deck.set_normal(Vector3.UP)
			deck.add_vertex(Vector3(point.x, DECK, point.y))
	_mesh(_vessel, deck.commit(), Vector3.ZERO, _coats.deck)
	for side in [-1, 1]:
		for station in profile.size() - 1:
			var a := profile[station]
			var b := profile[station + 1]
			_rod(_vessel, Vector3(a.x, DECK, a.y * side), Vector3(b.x, DECK, b.y * side), 0.075, _coats.frame)
			if side > 0 and a.x < 0 and b.x > 0:
				_rod(_vessel, Vector3(a.x, DECK+0.91, a.y), Vector3(-1.17, DECK+0.91, BEAM), 0.027, _coats.house)
				_rod(_vessel, Vector3(1.17, DECK+0.91, BEAM), Vector3(b.x, DECK+0.91, b.y), 0.027, _coats.house)
			else:
				_rod(_vessel, Vector3(a.x, DECK+0.91, a.y * side), Vector3(b.x, DECK+0.91, b.y * side), 0.027, _coats.house)
			if station > 1:
				_rod(_vessel, Vector3(a.x, DECK, a.y * side), Vector3(a.x, DECK+0.91, a.y * side), 0.026, _coats.frame)
		var fenders := [-7.88, -4.97, -2.26, 2.13, 5.04, 7.71]
		for index in fenders.size():
			var x: float = fenders[index]
			var beam := _beam_at(profile, x) * 0.982
			var y := 1.68 + 0.13 * sin(index * 2.26)
			var radius := 0.24 + 0.11 * absf(sin(0.41 + index * 1.09))
			var center := Vector3(x,y,side * (beam + 0.08))
			var tire := TorusMesh.new()
			tire.inner_radius = radius * (0.56 if index % 3 != 1 else 0.42)
			tire.outer_radius = radius
			tire.rings = 15
			tire.ring_segments = 8
			var fender := _mesh(_vessel,tire,center,_coats.rubber)
			fender.rotation.x = PI / 2.0
			fender.scale.y = 0.72
			fender.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_rod(_vessel,center+Vector3.UP*radius,Vector3(x-0.04,DECK+0.12,side*beam),0.016,_coats.frame)
	for x in [-8.80, -6.25, -3.25, 3.58, 6.21]:
		var beam := _beam_at(profile, x) * 0.941
		var rim := _cylinder(_vessel, Vector3(x, 1.46, beam + 0.022), 0.133, 0.133, 0.041, _coats.frame)
		rim.rotation.x = PI / 2.0
		var glass := _cylinder(_vessel, rim.position + Vector3.BACK * 0.027, 0.091, 0.091, 0.025, _coats.window)
		glass.rotation.x = PI / 2.0


func _beam_at(profile: Array[Vector2], x: float) -> float:
	for index in profile.size() - 1:
		var a := profile[index]
		var b := profile[index + 1]
		if x <= b.x:
			return lerpf(a.y, b.y, inverse_lerp(a.x, b.x, x))
	return profile[-1].y


func _build_topsides() -> void:
	var cabin_base := DECK + 0.16
	_box(_vessel, Vector3(-2.82, cabin_base, -0.29), Vector3(11.25, 0.30, 3.34), _coats.house)
	for edge in [-1, 1]:
		var z: float = -0.29 + edge * 1.58
		if edge > 0:
			_box(_vessel, Vector3(-4.43,cabin_base+0.59,z),Vector3(7.66,0.85,0.14),_coats.house)
			_box(_vessel, Vector3(1.70,cabin_base+0.59,z),Vector3(1.92,0.85,0.14),_coats.sill)
			_cabin_door(Vector3(0.02,cabin_base+0.01,z))
		else:
			_box(_vessel, Vector3(-2.81,cabin_base+0.59,z),Vector3(10.85,0.85,0.14),_coats.house)
		_box(_vessel, Vector3(-2.81, cabin_base+1.81,z),Vector3(10.86,0.25,0.14),_coats.house)
		for i in 6:
			var x := -7.22 + i * 1.74
			if edge > 0 and i == 4:
				continue
			if i >= 1 and i <= 3:
				_box(_vessel,Vector3(x-0.86,cabin_base+1.37,z),
					Vector3(0.31,0.76,0.137),_coats.sill)
			var tint: Material = _coats.smoked_glass if (i == 0 or i == 3) else _coats.glass
			_window(Vector3(x,cabin_base+1.325,z), Vector2(1.34,0.65), edge,
				null if edge > 0 and i in [1,2] else tint)
	for x in [-8.24, 2.59]:
		_box(_vessel,Vector3(x,cabin_base+0.93,-0.29),Vector3(0.17,1.92,3.28),_coats.house)
	_build_cabin_interior(cabin_base)
	_box(_vessel,Vector3(-2.83,cabin_base+2.00,-0.29),Vector3(11.29,0.17,3.56),_coats.roof)
	_box(_vessel,Vector3(4.32,cabin_base+1.10,-0.36),Vector3(3.03,2.19,3.14),_coats.house)
	_box(_vessel,Vector3(4.58,cabin_base+2.03,-0.36),Vector3(3.64,0.22,3.29),_coats.frame)
	_box(_vessel,Vector3(4.66,cabin_base+2.28,-0.38),Vector3(3.21,0.37,2.92),_coats.house)
	var wheel_y := cabin_base+2.87
	_box(_vessel,Vector3(4.48,wheel_y-0.18,-0.49),Vector3(2.56,0.58,1.30),_coats.board)
	for z in [-1.71,0.95]:
		var sign_z := 1 if z > 0.0 else -1
		for i in 3:
			_window(Vector3(3.63+i*0.99,wheel_y,z+0.08*sign_z),Vector2(0.76,0.53),sign_z,
				_coats.smoked_glass if i == 2 else _coats.glass)
	var windshield_z := -0.39
	_box(_vessel,Vector3(6.252,wheel_y,windshield_z),Vector3(0.14,0.66,2.66),_coats.frame)
	for column in [-1, 0, 1]:
		_box(_vessel,Vector3(6.334,wheel_y,windshield_z+column*0.81),Vector3(0.04,0.47,0.69),_coats.smoked_glass)
	_box(_vessel,Vector3(4.64,cabin_base+3.26,-0.38),Vector3(3.49,0.18,3.07),_coats.roof)
	var mast := Vector3(4.19,cabin_base+3.35,-0.54)
	_rod(_vessel,mast,mast+Vector3.UP*1.19,0.056,_coats.frame)
	_rod(_vessel,mast+Vector3(-0.48,0.72,0),mast+Vector3(0.48,0.72,0),0.036,_coats.frame)
	_rod(_vessel,mast+Vector3.UP*1.14,mast+Vector3(0.13,1.67,0.06),0.015,_coats.frame)
	_cylinder(_vessel,mast+Vector3.UP*1.12,0.054,0.062,0.19,_coats.white_lamp)
	_cylinder(_vessel,Vector3(-0.86,cabin_base+2.24,-1.08),0.126,0.141,0.48,_coats.frame)
	_cylinder(_vessel,Vector3(-0.86,cabin_base+2.47,-1.08),0.17,0.15,0.058,_coats.boot)
	_label(_vessel,"ORREL",Vector3(4.11,cabin_base+1.32,1.234),0.28,Color("394f55"))
	_label(_vessel,"NORTH QUAY  /  02",Vector3(4.23,cabin_base+0.89,1.236),0.095,Color("515b59"))
	_label(_vessel,"ORREL",Vector3(-5.42,1.59,2.842),0.150,Color("e6dac1"))
	for x in [-6.94,2.18]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.140
		ring.outer_radius = 0.215
		ring.rings = 16
		ring.ring_segments = 8
		_mesh(_vessel,ring,Vector3(x,3.05,1.42),_coats.safety).rotation.x = PI / 2.0
	_box(_vessel,Vector3(2.97,4.52,1.39),Vector3(0.19,0.17,0.14),_coats.green_lamp)
	_box(_vessel,Vector3(2.97,4.52,-2.02),Vector3(0.19,0.17,0.14),_coats.red_lamp)
	_lamp(_vessel,Vector3(0.0,3.05,2.90),Color("ecd9b4"),1.7,5.4)


func _window(at: Vector3, extent: Vector2, side: int, pane: Material) -> void:
	for edge in [-1,1]:
		_box(_vessel,at+Vector3(float(edge)*extent.x*0.5,0,0),
			Vector3(0.077,extent.y+0.08,0.13),_coats.frame)
		_box(_vessel,at+Vector3(0,float(edge)*extent.y*0.5,0),
			Vector3(extent.x,0.062,0.13),_coats.frame)
	if pane != null:
		var glass := _box(_vessel,at-Vector3.BACK*float(side)*0.016,
			Vector3(extent.x-0.045,extent.y-0.035,0.013),pane)
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box(_vessel,at+Vector3.BACK*float(side)*0.042,Vector3(0.034,extent.y,0.052),_coats.frame)
	_box(_vessel,at+Vector3(0,-extent.y*0.50,float(side)*0.10),Vector3(extent.x+0.10,0.052,0.073),_coats.house)


func _cabin_door(at: Vector3) -> void:
	for edge in [-1,1]:
		_box(_vessel,at+Vector3(edge*0.66,0.91,0),Vector3(0.11,1.83,0.18),_coats.frame)
	_box(_vessel,at+Vector3(0,1.79,0),Vector3(1.33,0.12,0.17),_coats.frame)
	_box(_vessel,at+Vector3(0,0.035,-0.12),Vector3(1.25,0.07,0.38),_coats.sill)
	_box(_vessel,at+Vector3(0.93,0.92,-0.13),Vector3(0.63,1.76,0.08),_coats.board)
	_box(_vessel,at+Vector3(0.73,0.95,-0.063),Vector3(0.056,0.15,0.039),_coats.frame)


func _build_cabin_interior(cabin_base: float) -> void:
	_box(_vessel,Vector3(-2.80,cabin_base+0.93,-1.42),Vector3(10.45,1.83,0.10),_coats.board)
	for x in [-6.75,-4.87,-2.74,-0.68,1.23]:
		_box(_vessel,Vector3(x,cabin_base+0.31,-1.10),Vector3(1.40,0.15,0.51),_coats.upholstery)
		_box(_vessel,Vector3(x,cabin_base+0.61,-1.37),Vector3(1.40,0.54,0.11),_coats.upholstery)
		_box(_vessel,Vector3(x,cabin_base+0.76,-0.83),Vector3(1.32,0.067,0.073),_coats.sill)
	for x in [-6.3,-2.75,1.12]:
		var light_at := Vector3(x,cabin_base+1.885,-0.59)
		_box(_vessel,light_at,Vector3(1.07,0.055,0.142),_coats.white_lamp)
		_lamp(_vessel,light_at+Vector3.DOWN*0.12,Color("f1d1a2"),1.62,3.75)
	for x in [-7.73,-4.03,0.49]:
		var fabric := SurfaceTool.new()
		fabric.begin(Mesh.PRIMITIVE_TRIANGLES)
		for stripe in 11:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),
					Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var u := float(stripe+corner.x)/11.0
				var v := float(corner.y)
				var pleat := sin(u*TAU*3.7)*0.026
				fabric.add_vertex(Vector3(x+u*(0.31-v*0.07),cabin_base+1.70-v*1.00+pleat*v,1.05+pleat))
		fabric.generate_normals()
		_mesh(_vessel,fabric.commit(),Vector3.ZERO,_coats.curtain)


func _glass(color: Color) -> StandardMaterial3D:
	var material := _solid(color,0.23)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return material


func _paint(color: Color, severity: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Enamel
	material.set_shader_parameter("enamel", color)
	material.set_shader_parameter("oxide", Oxide)
	material.set_shader_parameter("orm", OxideORM)
	material.set_shader_parameter("conditions", Conditions)
	material.set_shader_parameter("abrasion", severity)
	return material


func _concrete() -> ORMMaterial3D:
	var material := ORMMaterial3D.new()
	material.albedo_color = Color("8f887c")
	material.albedo_texture = Concrete
	material.normal_enabled = true
	material.normal_texture = ConcreteNormal
	material.normal_scale = 0.48
	material.orm_texture = ConcreteORM
	return material


func _solid(color: Color, rough: float, glow := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.emission_enabled = energy > 0.0
	material.emission = glow
	material.emission_energy_multiplier = energy
	return material


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,at,material)


func _cylinder(parent: Node3D, at: Vector3, top: float, base: float,
		length: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = base
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 1
	return _mesh(parent,mesh,at,material)


func _rod(parent: Node3D, start: Vector3, finish: Vector3, radius: float, material: Material) -> void:
	var rod := _cylinder(parent,(start+finish)*0.5,radius,radius,start.distance_to(finish),material)
	rod.quaternion = Quaternion(Vector3.UP,start.direction_to(finish))


func _mesh(parent: Node3D, model: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = model
	node.position = at
	node.material_override = material
	if (model is BoxMesh and model.size.x * model.size.y * model.size.z < 0.048
			or model is CylinderMesh):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _collider(parent: Node3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	parent.add_child(body)
	return hit


func _lamp(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.8
	parent.add_child(lamp)


func _label(parent: Node3D, caption: String, at: Vector3, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = at
	label.font_size = 48
	label.pixel_size = height / 48.0
	label.modulate = color
	label.outline_size = 0
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.shaded = true
	parent.add_child(label)
