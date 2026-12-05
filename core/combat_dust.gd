extends Node3D
## Brief, lit cloth dust at hard contacts and grit at a moving foot.

var _clouds: Array[CPUParticles3D] = []

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	var density := Gradient.new()
	density.colors = PackedColorArray([Color(0.70,0.66,0.57,0.62),Color(0.68,0.65,0.58,0.27),Color(0.65,0.64,0.60,0)])
	density.offsets = PackedFloat32Array([0,0.43,1])
	var edge := Gradient.new()
	edge.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var texture := GradientTexture2D.new()
	texture.gradient = edge
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5,0.5)
	texture.fill_to = Vector2(1,0.5)
	material.albedo_texture = texture
	var quad := QuadMesh.new()
	quad.material = material
	quad.size = Vector2(0.07,0.07)
	for i in 4:
		var cloud := CPUParticles3D.new()
		cloud.emitting = false
		cloud.one_shot = true
		cloud.amount = 8
		cloud.lifetime = 0.37
		cloud.explosiveness = 0.93
		cloud.local_coords = false
		cloud.spread = 34.0
		cloud.gravity = Vector3(0,-1.8,0)
		cloud.initial_velocity_min = 0.36
		cloud.initial_velocity_max = 1.05
		cloud.scale_amount_min = 0.35
		cloud.scale_amount_max = 0.9
		cloud.color_ramp = density
		cloud.mesh = quad
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cloud)
		_clouds.append(cloud)

func emit_at(point: Vector3, direction: Vector3) -> void:
	for cloud in _clouds:
		if cloud.emitting: continue
		cloud.global_position = point
		cloud.direction = (direction+Vector3.UP*0.56).normalized()
		cloud.restart()
		cloud.emitting = true
		return
