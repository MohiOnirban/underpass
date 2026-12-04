extends Node3D
## Formed municipal steel seat shells, with folded edges, armrests and a welded rail under the seats.
var finish := Color("7a8d96")

func _ready() -> void:
	var metal := ORMMaterial3D.new()
	metal.albedo_texture = preload("res://world/environment_art/materials/rusty_painted_metal/color.jpg")
	metal.orm_texture = preload("res://world/environment_art/materials/rusty_painted_metal/arm.jpg")
	metal.normal_enabled = true
	metal.normal_texture = preload("res://world/environment_art/materials/rusty_painted_metal/normal.jpg")
	metal.albedo_color = finish
	metal.normal_scale = 0.28
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(metal)
	var profile := [Vector2(0.49,0.33),Vector2(0.51,0.37),Vector2(0.47,0.42),Vector2(0.27,0.435),
		Vector2(0.04,0.41),Vector2(-0.03,0.435),Vector2(-0.10,0.51),Vector2(-0.16,0.79),Vector2(-0.22,0.94),Vector2(-0.255,0.958),Vector2(-0.27,0.92)]
	for center in [-0.762,0.0,0.762]:
		for j in profile.size()-1:
			for i in 8:
				for c: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
					var u := (i+c.x)/8.0
					var p: Vector2 = profile[j+c.y]
					var curve := (1.0-pow(2.0*u-1.0,2))*0.048
					st.set_uv(Vector2(u+center*0.27,(j+c.y)*0.15))
					st.add_vertex(Vector3(center+(u-0.5)*0.68,p.y-curve*0.34,p.x-curve))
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
	var chair := MeshInstance3D.new()
	chair.mesh = st.commit()
	add_child(chair)

func _tube(st: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.BACK if absf(axis.z)<0.8 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for i in 8:
		for c: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]:
			var t := TAU*(i+c.x)/8.0
			st.set_uv(Vector2(float(i+c.x)/8.0,c.y))
			st.add_vertex((a if c.y==0 else b)+radius*(cos(t)*u+sin(t)*v))
