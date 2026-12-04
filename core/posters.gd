extends Node3D
## Paper follows a creased wall in relief, leaving a slight lift below the paste line.
func _ready() -> void:
	_paste(preload("res://core/printwork/north_ferry.webp"),Vector3(-4.75,2.05,-0.85),PI/2,0.74,0.015)
	_paste(preload("res://core/printwork/passage_map.webp"),Vector3(4.74,1.76,15.8),-PI/2,0.67,-0.008)

func _paste(printing: Texture2D, at: Vector3, yaw: float, width: float, tilt: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = printing
	ink.roughness = 0.88
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	surface.set_material(ink)
	for y in 14:
		for x in 10:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]:
				var uv := Vector2((x + corner.x)/10.0,(y + corner.y)/14.0)
				var loose := pow(uv.y,5.0)
				var fold := sin(uv.x*18.5 + uv.y*4.2) * 0.0018 + loose * (0.007 + 0.006*sin(uv.x*14.0))
				var hem := loose * sin(uv.x*23.7) * 0.006
				surface.set_uv(uv)
				surface.add_vertex(Vector3((uv.x-0.5)*width, (0.5-uv.y)*width*1.307+hem, fold))
	surface.generate_normals()
	surface.generate_tangents()
	surface.index()
	var page := MeshInstance3D.new()
	page.mesh = surface.commit()
	page.position = at
	page.rotation = Vector3(0,yaw,0)
	page.rotate_object_local(Vector3.BACK,tilt)
	page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(page)
