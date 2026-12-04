extends Node3D
## Indirect reflections are captured inside each room. The street sky lights only the exterior.
var atmosphere: Environment
var shelter_probe: ReflectionProbe
var dust: CPUParticles3D
var high_detail := true

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	atmosphere = get_viewport().world_3d.environment
	if atmosphere == null: return
	var sky := Sky.new()
	var clouds := PanoramaSkyMaterial.new()
	clouds.panorama = preload("res://core/street_art/industrial_sunset_02_puresky/industrial_sunset_02_puresky.hdr")
	clouds.energy_multiplier = 0.65
	atmosphere.sky_rotation.y = 1.15
	atmosphere.fog_sky_affect = 0.22
	sky.sky_material = clouds
	atmosphere.sky = sky
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_AGX
	atmosphere.tonemap_exposure = 1.12
	atmosphere.glow_intensity = 0.37
	atmosphere.glow_bloom = 0.025
	atmosphere.glow_hdr_threshold = 1.5
	atmosphere.volumetric_fog_density = 0.003
	atmosphere.volumetric_fog_length = 33.0
	atmosphere.volumetric_fog_albedo = Color("#b1b7b6")
	atmosphere.volumetric_fog_sky_affect = 0.05
	atmosphere.volumetric_fog_ambient_inject = 0.22
	atmosphere.ssao_radius = 0.53
	atmosphere.ssao_intensity = 1.35
	if RenderingServer.get_current_rendering_method() in ["mobile","forward_plus"]:
		shelter_probe = _probe(Vector3(-1.2,1.6,0.1),Vector3(7.4,3.7,14.0))
		_probe(Vector3(9.0,1.4,-7.1),Vector3(10.0,3.4,4.6))
		_probe(Vector3(0.0,1.55,-12.4),Vector3(9.7,3.5,10.4))
	_build_dust()
	_quality()
	Run.changed.connect(_on_change)
	Run.chapter_changed.connect(_chapter)
	_chapter(Run.chapter)

func _probe(at: Vector3, bounds: Vector3) -> ReflectionProbe:
	var probe := ReflectionProbe.new()
	probe.position = at
	probe.size = bounds
	probe.box_projection = true
	probe.interior = true
	probe.intensity = 0.68
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.max_distance = bounds.length()
	add_child(probe)
	return probe

func _quality() -> void:
	high_detail = Run.settings.quality
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	atmosphere.ssao_enabled = forward and high_detail
	atmosphere.volumetric_fog_enabled = forward and high_detail
	atmosphere.glow_enabled = high_detail
	dust.visible = high_detail

func _on_change() -> void:
	if high_detail != bool(Run.settings.quality): _quality()

func _chapter(chapter: int) -> void:
	dust.emitting = chapter >= 2
	if shelter_probe != null:
		# Repositioning a one-shot probe invalidates its prior capture after the room changes.
		shelter_probe.position.x = -1.2 + (chapter % 2) * 0.005

func _build_dust() -> void:
	dust = CPUParticles3D.new()
	var stops := Gradient.new()
	stops.offsets = PackedFloat32Array([0.0,0.32,1.0])
	stops.colors = PackedColorArray([Color(1,1,1,0.65),Color(1,1,1,0.28),Color(1,1,1,0.0)])
	var sprite := GradientTexture2D.new()
	sprite.width = 32
	sprite.height = 32
	sprite.fill = GradientTexture2D.FILL_RADIAL
	sprite.fill_from = Vector2(0.5,0.5)
	sprite.fill_to = Vector2(1.0,0.5)
	sprite.gradient = stops
	var cloth := StandardMaterial3D.new()
	cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cloth.albedo_texture = sprite
	cloth.albedo_color = Color(0.89,0.73,0.50,0.38)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.008,0.008)
	quad.material = cloth
	var current := dust
	current.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	current.emission_box_extents = Vector3(1.35,0.7,1.8)
	current.direction = Vector3(0.13,-0.1,0.04)
	current.spread = 70.0
	current.initial_velocity_min = 0.03
	current.initial_velocity_max = 0.10
	current.gravity = Vector3(0.002,-0.006,0)
	current.scale_amount_min = 0.45
	current.scale_amount_max = 1.35
	dust.position = Vector3(-2.75,1.75,0.35)
	dust.amount = 48
	dust.lifetime = 6
	dust.preprocess = 4
	dust.mesh = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
