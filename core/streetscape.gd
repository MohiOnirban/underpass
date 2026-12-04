extends Node3D
## The upper streets are visible from both stair wells. Their geometry is outside the accessible route.
const Apartments := preload("res://core/street_art/orrel_apartments.glb")
const Depot := preload("res://core/street_art/quayside_depot.glb")
const Barrier := preload("res://core/street_art/concrete_road_barrier/concrete_road_barrier.gltf")
const Searchlight := preload("res://core/street_art/portable_searchlight/portable_searchlight.gltf")
const MAP_ROOT := "res://world/environment_art/materials/"
var cable_material := StandardMaterial3D.new()
var materials := {}
var smoke_material: StandardMaterial3D

func _ready() -> void:
	cable_material.albedo_color = Color("#231f1c")
	cable_material.roughness = 0.86
	materials.Brick = _surface("red_brick",Color("#bba99b"))
	materials.Stone = _surface("chipped_concrete",Color("#c5bcaa"))
	materials.Metal = _surface("rusty_painted_metal",Color("#b0a99c"))
	materials.Timber = _surface("weathered_planks",Color("#6c594c"))
	materials.Dark = _surface("concrete_wall_004",Color("#493f39"))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#48565b")
	glass.metallic = 0.65
	glass.roughness = 0.22
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials.Glass = glass
	_place(Apartments,Vector3(14.4,3.04,12.1),-0.87,0.92)
	_place(Apartments,Vector3(-14.7,3.04,13.3),1.16,0.86)
	_place(Apartments,Vector3(14.1,3.04,-13.4),-2.11,0.96)
	_place(Apartments,Vector3(-15.4,3.04,-14.0),2.37,0.84)
	_depot(Vector3(-7.45,4.02,8.0),0.08,1.07)
	_depot(Vector3(12.2,4.13,-5.6),PI-0.12,0.84)
	_depot(Vector3(-12,2.7,-45.9),0.28,1.12)
	for side in [-1,1]:
		for i in range(3):
			var roadside := Vector3(side*(3.3 + 1.66*i),3.02,side*33.3+sin(i+side)*0.42)
			_place(Barrier,roadside,0.16*sin(i*2.3+side),1.1)
		var p1 := Vector3(-9.2,10.7, side*18.5)
		var p2 := Vector3(10.0,11.9,side*22.8)
		for j in range(3):
			_wire(p1+Vector3(0.18*j,0.12*j,0.15*j),p2+Vector3(0.11*j,0.05*j,-0.45*j),1.56+0.16*j)
		_wire(Vector3(11.5,12.5,side*8.4),p1-Vector3.UP*0.6,2.0)
	_place(Barrier,Vector3(-3.4,3.06,30.25),0.15,1.12)
	_place(Searchlight,Vector3(-3.37,3.99,30.25),0.64,1.15)
	if DisplayServer.get_name() != "headless":
		smoke_material = _smoke_card()
		_smoke(Vector3(-7.5,10.3,7.8),8.5,25)
		_smoke(Vector3(13.8,11.2,-11.4),5.5,14)

func _surface(folder: String, tint: Color) -> ORMMaterial3D:
	var mat := ORMMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(MAP_ROOT + folder + "/color.jpg")
	mat.orm_texture = load(MAP_ROOT + folder + "/arm.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load(MAP_ROOT + folder + "/normal.jpg")
	mat.normal_scale = 0.55
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func _place(scene: PackedScene, at: Vector3, yaw: float, amount: float) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = at
	prop.rotation.y = yaw
	prop.scale = Vector3.ONE*amount
	add_child(prop)
	return prop

func _depot(at: Vector3, yaw: float, amount: float) -> void:
	var shell := _place(Depot,at,yaw,amount)
	for part: MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(i)
			if original != null and materials.has(original.resource_name):
				part.set_surface_override_material(i,materials[original.resource_name])

func _wire(a: Vector3, b: Vector3, sag: float) -> void:
	var tube := SurfaceTool.new()
	tube.begin(Mesh.PRIMITIVE_TRIANGLES)
	tube.set_material(cable_material)
	for index in 16:
		for side in 5:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]:
				var t := (index+corner.x)/16.0
				var angle := (side+corner.y)*TAU/5
				var center := a.lerp(b,t) - Vector3.UP * (4*t*(1-t)*sag)
				var normal := Vector3.UP * sin(angle) + a.direction_to(b).cross(Vector3.UP).normalized()*cos(angle)
				tube.set_normal(normal)
				tube.add_vertex(center + normal*0.018)
	tube.index()
	var mesh := MeshInstance3D.new()
	mesh.mesh = tube.commit()
	add_child(mesh)

func _smoke_card() -> StandardMaterial3D:
	var texture := Image.create_empty(96,96,false,Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 204
	noise.frequency = 0.061
	noise.fractal_octaves = 4
	for y in 96:
		for x in 96:
			var radius := Vector2(x-47.5,y-47.5).length()/47.5
			var billow := noise.get_noise_2d(x,y)
			var alpha := smoothstep(1.0,0.22,radius + billow*0.37) * (0.52+0.46*billow)
			texture.set_pixel(x,y,Color(0.43+billow*0.15,0.41+billow*0.13,0.39+billow*0.12,alpha))
	var smoke := StandardMaterial3D.new()
	smoke.albedo_texture = ImageTexture.create_from_image(texture)
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke.vertex_color_use_as_albedo = true
	return smoke

func _smoke(origin: Vector3, duration: float, count: int) -> void:
	var plume := CPUParticles3D.new()
	plume.position = origin
	plume.amount = count
	plume.lifetime = duration
	plume.preprocess = duration
	plume.direction = Vector3(0.2,1.0,0)
	plume.spread = 14.0
	plume.initial_velocity_min = 0.7
	plume.initial_velocity_max = 1.15
	plume.gravity = Vector3(0.13,0.06,0)
	plume.angle_min = -150
	plume.angle_max = 150
	plume.scale_amount_min = 1.0
	plume.scale_amount_max = 1.9
	var growth := Curve.new()
	growth.max_value = 4.0
	growth.add_point(Vector2(0,0.52))
	growth.add_point(Vector2(1,3.8))
	plume.scale_amount_curve = growth
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0,0.12,0.52,1.0])
	fade.colors = PackedColorArray([Color(0.52,0.52,0.52,0),Color(0.67,0.64,0.60,0.67),Color(0.8,0.78,0.74,0.40),Color(0.9,0.88,0.86,0)])
	plume.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9,1.9)
	quad.material = smoke_material
	plume.mesh = quad
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plume)
