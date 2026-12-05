extends Node3D
## Formed municipal steel seat shells, with folded edges, armrests and a welded rail under the seats.
const Enamel := preload("res://world/combat_art/enamel.gdshader")
const Paint := preload("res://world/environment_art/materials/rusty_painted_metal/color.jpg")
const Relief := preload("res://world/environment_art/materials/rusty_painted_metal/normal.jpg")
const Properties := preload("res://world/environment_art/materials/rusty_painted_metal/arm.jpg")
static var _meshes := {}

var finish := Color("7a8d96")

func _ready() -> void:
	if not _meshes.has(finish):
		_meshes[finish] = _make_seats()
	var chair := MeshInstance3D.new()
	chair.mesh = _meshes[finish]
	add_child(chair)

func _make_seats() -> ArrayMesh:
	var metal := ShaderMaterial.new()
	metal.shader = Enamel
	metal.set_shader_parameter("enamel", finish)
	metal.set_shader_parameter("paint_scan", Paint)
	metal.set_shader_parameter("paint_normal", Relief)
	metal.set_shader_parameter("paint_arm", Properties)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(metal)
	var profile := [Vector2(0.49,0.33),Vector2(0.51,0.37),Vector2(0.47,0.42),Vector2(0.27,0.435),
		Vector2(0.04,0.41),Vector2(-0.03,0.435),Vector2(-0.10,0.51),Vector2(-0.16,0.79),Vector2(-0.22,0.94),Vector2(-0.255,0.958),Vector2(-0.27,0.92)]
	var lengths := PackedFloat32Array([0.0])
	for j in range(1, profile.size()):
		lengths.append(lengths[j - 1] + profile[j].distance_to(profile[j - 1]))
	var height := lengths[lengths.size() - 1]
	for center in [-0.762,0.0,0.762]:
		for j in profile.size()-1:
			for i in 8:
				for c: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
					var u := (i+c.x)/8.0
					var p: Vector2 = profile[j+c.y]
					var curve := (1.0-pow(2.0*u-1.0,2))*0.048
					var x: float = center + (u - 0.5) * 0.68
					var along := lengths[j + c.y]
					st.set_color(Color(1.0, u, 1.0 - absf(along * 2.0 / height - 1.0), 1.0))
					st.set_uv(Vector2(x, along))
					st.add_vertex(Vector3(x, p.y - curve * 0.34, p.x - curve))
	for x in [-1.03,-0.37,0.37,1.03]:
		_tube(st,Vector3(x,0.39,0.30),Vector3(x,0.62,0.29),0.02)
		_tube(st,Vector3(x,0.62,0.29),Vector3(x,0.65,-0.10),0.021)
		_tube(st,Vector3(x,0.65,-0.10),Vector3(x,0.43,-0.07),0.021)
	for x in [-0.78,0.78]:
		_tube(st,Vector3(x,0.02,0.28),Vector3(x,0.34,0.025),0.040)
		_tube(st,Vector3(x,0.02,-0.18),Vector3(x,0.34,0.025),0.040)
	_tube(st,Vector3(-1.10,0.31,0.04),Vector3(1.10,0.31,0.04),0.064)
	st.generate_normals()
	st.generate_tangents()
	st.index()
	return st.commit()

func _tube(st: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.BACK if absf(axis.z)<0.8 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for i in 8:
		for c: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]:
			var t := TAU*(i+c.x)/8.0
			st.set_color(Color.BLACK)
			st.set_uv(Vector2(t * radius, a.distance_to(b) * c.y))
			st.add_vertex((a if c.y==0 else b)+radius*(cos(t)*u+sin(t)*v))
