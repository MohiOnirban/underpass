extends RefCounted
## Entrance furnishings, public safety equipment and street damage. All dimensions are metres.

const Conditions := preload("res://world/combat_art/water_field.tres")
const Limestone := preload("res://world/combat_art/paving.gdshader")
const Ceramic := preload("res://world/combat_art/weather.gdshader")
const Masonry := preload("res://world/combat_art/street_finish.gdshader")
const BrokenConcrete := preload("res://world/environment_art/materials/chipped_concrete/color.jpg")
const PropCase := preload("res://world/environment_art/props/closed_case.glb")
const PropCanteen := preload("res://world/environment_art/props/thermos.glb")
const PropTin := preload("res://world/environment_art/props/rusted_tin.glb")
const PropUtility := preload("res://world/environment_art/props/utility_box.glb")
const PropsFabric := preload("res://world/environment_art/materials/denim_fabric_04/normal.jpg")
const FiredoorTint := Color("753b37")
const ExitGreen := Color("315448")
const STREET_MAPS := "res://core/street_art/"


func finishes(level: Node3D) -> void:
	level._surfaces["screed"] = _paving(Color("c1beba"), true)
	level._surfaces["chipped"] = _paving(Color("aba8a1"), false)
	level._surfaces["tile"] = _ceramic(Color("cdcac3"))
	level._surfaces["band"] = _ceramic(Color("587d9c"))
	level._solid("evac_green", ExitGreen)
	level._solid("alarm_red", FiredoorTint)
	level._solid("charred_plaster", Color("3b3935"))
	level._solid("tube", Color("fff5e4"), 3.75)
	level._solid("wall_tube", Color("dce8e9"), 2.55)
	level._solid("out_tube", Color("e0dfda"), 0.06)
	var asphalt: ShaderMaterial = level._surfaces.asphalt
	asphalt.set_shader_parameter("neutralize", 0.68)
	asphalt.set_shader_parameter("moisture", 0.82)
	asphalt.set_shader_parameter("sheen", 0.36)
	asphalt.set_shader_parameter("roughness", 0.69)
	asphalt.set_shader_parameter("relief", 0.47)
	var structure: ShaderMaterial = level._surfaces.concrete
	structure.set_shader_parameter("neutralize", 0.61)
	structure.set_shader_parameter("relief", 0.46)
	var trim: ShaderMaterial = level._surfaces.iron
	trim.set_shader_parameter("neutralize", 0.88)
	var old_brick: ShaderMaterial = level._surfaces.brick
	old_brick.set_shader_parameter("neutralize", 0.80)
	old_brick.set_shader_parameter("base_color", Color("a7a29a"))


func grade_streetscape(street: Node3D) -> void:
	for child in street.get_children():
		if child is Node3D and child.position.is_equal_approx(Vector3(-12.0,2.70,-45.9)):
			child.position = Vector3(-18.2,3.02,-33.5)
	var apartment_scan := STREET_MAPS + "orrel_apartments_modular_urban_apartments_facade_plaster"
	var render := _street_finish(load(apartment_scan + "_diff_1k.jpg"),
		load(apartment_scan + "_nor_gl_1k.jpg"), Color("b2aba0"), 0.25)
	var depot := _street_finish(preload("res://world/environment_art/materials/red_brick/color.jpg"),
		preload("res://world/environment_art/materials/red_brick/normal.jpg"), Color("b8af9f"), 0.40)
	for node in street.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for slot in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(slot)
			if material == null:
				continue
			var surface := material.resource_name.to_lower()
			if "facade_plaster" in surface:
				part.set_surface_override_material(slot, render)
			elif surface == "brick":
				part.set_surface_override_material(slot, depot)


func _street_finish(color: Texture2D, normal: Texture2D, tint: Color, paint: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Masonry
	material.set_shader_parameter("masonry", color)
	material.set_shader_parameter("detail_normal", normal)
	material.set_shader_parameter("aggregate", tint)
	material.set_shader_parameter("remaining_paint", paint)
	material.set_shader_parameter("conditions", Conditions)
	return material


func _paving(tint: Color, tiled: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Limestone
	material.set_shader_parameter("conditions", Conditions)
	material.set_shader_parameter("stone_color", BrokenConcrete)
	material.set_shader_parameter("stone_normal", preload("res://world/environment_art/materials/chipped_concrete/normal.jpg"))
	material.set_shader_parameter("stone_arm", preload("res://world/environment_art/materials/chipped_concrete/arm.jpg"))
	material.set_shader_parameter("tile_color", preload("res://world/combat_art/materials/worn_tile_floor/color.jpg"))
	material.set_shader_parameter("tile_normal", preload("res://world/combat_art/materials/worn_tile_floor/normal.jpg"))
	material.set_shader_parameter("tile_arm", preload("res://world/combat_art/materials/worn_tile_floor/arm.jpg"))
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("laid_floor", tiled)
	return material


func _ceramic(tint: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Ceramic
	material.set_shader_parameter("conditions", Conditions)
	material.set_shader_parameter("albedo_map", preload("res://world/combat_art/materials/long_white_tiles/color.jpg"))
	material.set_shader_parameter("normal_map", preload("res://world/combat_art/materials/long_white_tiles/normal.jpg"))
	material.set_shader_parameter("arm_map", preload("res://world/combat_art/materials/long_white_tiles/arm.jpg"))
	material.set_shader_parameter("tint", tint)
	return material


func inside(level: Node3D, parent: Node3D) -> void:
	_cable_route(level, parent)
	for side in [-1, 1]:
		var x: float = side * 4.49
		for z in [-16.5, -9.45, -2.4, 6.2, 14.35]:
			_trench(level, parent, Vector3(x, 0.009, z + side * 0.17), 1.15)
		_exit_panel(level, parent, side, -11.0 if side == 1 else 8.55)
	_fire_cabinet(level, parent, Vector3(-4.67, 1.48, 3.45))
	_fire_cabinet(level, parent, Vector3(-4.67, 1.54, -10.08))
	_evacuation_stowage(level, parent, Vector3(4.00, 0, -3.94), -0.18)
	_evacuation_stowage(level, parent, Vector3(-4.10, 0, 6.92), 0.33)
	_dropcloth(level, parent, Vector3(-4.31, 0.52, 10.92), 0.10)
	_dropcloth(level, parent, Vector3(4.29, 0.50, -13.28), -0.48)
	_transit_caches(level, parent)


func wall_fragments(level: Node3D, parent: Node3D, scar: Vector3) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = int((scar.z + 18.0) * 973.0)
	var fragment := PrismMesh.new()
	fragment.material = level._surfaces.chipped
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = fragment
	instances.instance_count = 19
	for i in instances.instance_count:
		var reach := pow(random.randf(), 1.45)
		var span := random.randf_range(0.5, 1.6)
		var thickness := random.randf_range(0.014, 0.053)
		var rotation := Vector3(random.randf_range(-0.25, 0.34), random.randf_range(0.0, TAU), 0.0)
		var size := Vector3(span * 0.11, thickness, span * random.randf_range(0.046, 0.13))
		var position := Vector3(scar.x - signf(scar.x) * (0.13 + reach * 0.59), thickness * 0.44,
			scar.z + random.randf_range(-0.77, 0.77) * (0.36 + reach))
		instances.set_instance_transform(i, Transform3D(Basis.from_euler(rotation).scaled(size), position))
	var chips := MultiMeshInstance3D.new()
	chips.name = "LooseTileAndMortar"
	chips.multimesh = instances
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(chips)


func _transit_caches(level: Node3D, parent: Node3D) -> void:
	var post := Node3D.new()
	post.name = "StreetWardensSupplies"
	parent.add_child(post)
	for entry in [
		[PropUtility, Vector3(4.28, 0.055, -3.54), 1.55, 0.80],
		[PropCanteen, Vector3(-4.46, 0.01, 5.75), 0.48, 0.93],
		[PropTin, Vector3(-4.36, 0.015, 5.63), -0.36, 0.76],
		[PropTin, Vector3(4.44, 0.015, -2.49), 0.66, 0.62],
	]:
		var prop: Node3D = entry[0].instantiate()
		prop.position = entry[1]
		prop.rotation.y = entry[2]
		prop.scale = Vector3.ONE * float(entry[3])
		post.add_child(prop)
	var card := level._box(post, Vector3(4.72, 1.47, -3.02), Vector3(0.038, 0.43, 0.58), "iron") as MeshInstance3D
	card.rotation.x = -0.043
	level._box(card, Vector3(-0.026, 0.0, 0.0), Vector3(0.016, 0.38, 0.52), "cream")
	level._label(card, "WARDEN POST", Vector3(-0.036, 0.093, 0.0), 0.059, -PI / 2.0, Color("393b3e"))
	level._label(card, "RETURN LANTERNS\nAT NORTH QUAY", Vector3(-0.037, -0.052, 0.0),
		0.035, -PI / 2.0, Color("393b3e"))


func _trench(level: Node3D, parent: Node3D, at: Vector3, length: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(level._surfaces.iron)
	for index in 20:
		var z := -length * 0.47 + length * 0.94 * (float(index) / 19.0)
		for point: Vector2 in [Vector2(-0.099, z-0.013), Vector2(0.099, z-0.013), Vector2(-0.097, z+0.010),
			Vector2(-0.097, z+0.010), Vector2(0.099, z-0.013), Vector2(0.102, z+0.010)]:
			mesh.set_normal(Vector3.UP)
			mesh.add_vertex(Vector3(point.x, 0.006, point.y))
	var cover := MeshInstance3D.new()
	cover.mesh = mesh.commit()
	cover.position = at
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cover)
	level._box(parent, at - Vector3.UP * 0.003, Vector3(0.23, 0.012, length), "black")


func _cable_route(level: Node3D, parent: Node3D) -> void:
	for data in [[-1.5, -17.7, -6.1], [-1.5, -5.3, 10.7], [0.62, -11.9, -2.4], [0.62, 4.42, 17.62]]:
		var x: float = data[0]
		var z0: float = data[1]
		var z1: float = data[2]
		level._rod(parent, Vector3(x, 3.405, z0), Vector3(x, 3.405, z1), 0.020, "iron")
		for at in [z0, (z0 + z1) * 0.5, z1]:
			level._box(parent, Vector3(x, 3.411, at), Vector3(0.12, 0.06, 0.12), "iron")
	for data in [[-0.34, 7.97], [0.52, -3.06]]:
		var target := Vector3(data[0], 3.3, data[1])
		var direction := 1.0 if target.x > 0 else -1.0
		level._box(parent, target + Vector3(direction * 1.09, 0.12, 0), Vector3(0.17, 0.10, 0.14), "rust")
		for index in 10:
			var start := float(index) / 10.0
			var finish := float(index + 1) / 10.0
			var a := target + Vector3(direction * (0.12 + 0.96 * start), 0.10 - 0.19 * sin(start * PI), start * 0.20)
			var b := target + Vector3(direction * (0.12 + 0.96 * finish), 0.10 - 0.19 * sin(finish * PI), finish * 0.20)
			level._rod(parent, a, b, 0.014, "black")


func _exit_panel(level: Node3D, parent: Node3D, side: int, z: float) -> void:
	var sign := Node3D.new()
	sign.position = Vector3(side * 4.78, 2.48, z)
	sign.rotation.y = -side * PI / 2.0
	parent.add_child(sign)
	level._box(sign, Vector3.ZERO, Vector3(1.72, 0.39, 0.055), "iron")
	level._box(sign, Vector3(0, 0, 0.033), Vector3(1.64, 0.315, 0.014), "evac_green")
	level._label(sign, "QUAY EXIT  →" if side < 0 else "←  QUAY EXIT",
		Vector3(0, 0.006, 0.044), 0.143, 0, Color("e5e8cf"))


func _fire_cabinet(level: Node3D, parent: Node3D, at: Vector3) -> void:
	var cabinet := Node3D.new()
	cabinet.position = at
	cabinet.rotation.y = PI / 2.0
	parent.add_child(cabinet)
	level._box(cabinet, Vector3.ZERO, Vector3(0.49, 0.69, 0.17), "alarm_red")
	level._box(cabinet, Vector3(0, 0.06, 0.093), Vector3(0.33, 0.43, 0.014), "black")
	level._box(cabinet, Vector3(0, 0.065, 0.101), Vector3(0.032, 0.43, 0.010), "alarm_red")
	level._box(cabinet, Vector3(0.192, -0.11, 0.115), Vector3(0.026, 0.090, 0.028), "iron")
	level._label(cabinet, "FIRE HOSE", Vector3(0, -0.255, 0.102), 0.056, 0, Color("dac6a6"))
	level._box(cabinet, Vector3(0, 0.54, -0.058), Vector3(0.39, 0.22, 0.026), "alarm_red")
	level._label(cabinet, "FIRE", Vector3(0, 0.54, -0.04), 0.079, 0, Color("e4ded0"))


func _evacuation_stowage(level: Node3D, parent: Node3D, at: Vector3, angle: float) -> void:
	var kit := Node3D.new()
	kit.position = at
	kit.rotation.y = angle
	parent.add_child(kit)
	for pos in [Vector3(0.16, 0.0, 0.54), Vector3(-0.03, 0.34, 0.06)]:
		var case := PropCase.instantiate() as Node3D
		case.position = pos
		case.rotation.y = -0.28 + pos.y
		case.scale = Vector3.ONE * (0.75 if pos.y == 0 else 0.59)
		kit.add_child(case)
	var paper: MeshInstance3D = level._box(kit, Vector3(-0.21, 0.008, -0.47),
		Vector3(0.21, 0.011, 0.32), "cream")
	paper.rotation.y = -0.53


func _dropcloth(level: Node3D, parent: Node3D, at: Vector3, turn: float) -> void:
	var canvas := StandardMaterial3D.new()
	canvas.albedo_color = Color("77715c") if turn > 0 else Color("555c58")
	canvas.roughness = 0.98
	canvas.normal_enabled = true
	canvas.normal_texture = PropsFabric
	canvas.normal_scale = 0.39
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	sheet.set_material(canvas)
	for across in 15:
		for length in 20:
			for c: Vector2i in [Vector2i(0,0), Vector2i(0,1), Vector2i(1,0), Vector2i(1,0), Vector2i(0,1), Vector2i(1,1)]:
				var u := (across + c.x) / 15.0
				var v := (length + c.y) / 20.0
				var fold := sin(u * TAU * 3.9 + v * 2.4) * 0.028 + sin(u * 24.8 - v * 7.9) * 0.012
				var end := smoothstep(0.36, 0.72, v)
				var y := 0.01 - end * 0.39 + fold * (0.35 + end)
				var x := v * 0.43 + end * 0.13 + 0.018 * sin(u * 8.3) * v
				sheet.set_uv(Vector2(u, v) * Vector2(2.7, 3.2))
				sheet.add_vertex(Vector3(x, y, (u - 0.5) * 0.63 + fold * v * 0.46))
	sheet.generate_normals()
	sheet.generate_tangents()
	sheet.index()
	var fabric := MeshInstance3D.new()
	fabric.mesh = sheet.commit()
	fabric.position = at
	fabric.rotation.y = turn if at.x < 0 else PI + turn
	parent.add_child(fabric)


func street_landings(level: Node3D, parent: Node3D) -> void:
	_distant_fronts(level, parent)
	# The public route is solid in the parent level; these slabs continue the street beyond its parapets.
	for side in [-1,1]:
		level._box(parent, Vector3(side*19.0,2.79,4.40), Vector3(27.48,0.38,81.20), "asphalt")
	level._box(parent, Vector3(0,2.78,47.8), Vector3(26.0,0.36,13.5), "asphalt")
	var random := RandomNumberGenerator.new()
	random.seed = 184062
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var masonry := PrismMesh.new()
	masonry.size = Vector3.ONE
	masonry.material = level._surfaces.chipped
	multimesh.mesh = masonry
	multimesh.instance_count = 58
	var rubble := MultiMeshInstance3D.new()
	rubble.name = "StreetMasonry"
	rubble.multimesh = multimesh
	rubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in multimesh.instance_count:
		var end := -1.0 if i % 2 else 1.0
		var side := -1.0 if i % 4 < 2 else 1.0
		var z := random.randf_range(27.1, 32.1)
		var extent := Vector3(random.randf_range(0.09, 0.39),
			random.randf_range(0.06, 0.22), random.randf_range(0.10, 0.39))
		var turn := Basis.from_euler(Vector3(random.randf_range(-0.4, 0.4),
			random.randf_range(0.0, TAU), random.randf_range(-0.52, 0.38))).scaled(extent)
		multimesh.set_instance_transform(i, Transform3D(turn,
			Vector3(side * random.randf_range(5.16, 8.6), 3.035 + extent.y * 0.15, end * z)))
	parent.add_child(rubble)
	for end in [-1, 1]:
		var south: bool = end > 0
		var sign_yaw := 0.0 if south else PI
		var z: float = end * 18.55
		level._box(parent, Vector3(0, 4.06, z), Vector3(5.24, 0.68, 0.055), "iron")
		level._box(parent, Vector3(0, 4.06, z + end * 0.036), Vector3(4.94, 0.51, 0.023), "evac_green")
		level._label(parent, "14   PEDESTRIAN SUBWAY" if south else "14   NORTH QUAY",
			Vector3(0, 4.055, z + end * 0.056), 0.24, sign_yaw, Color("e5e0cc"))
		for side in [-1, 1]:
			var x: float = side * 4.40
			_trench(level, parent, Vector3(x, 3.077, end * 28.82), 1.55)
			level._box(parent, Vector3(side * 5.08, 4.695, end * 23.62), Vector3(0.38, 0.036, 6.63), "chipped")


func _distant_fronts(level: Node3D, parent: Node3D) -> void:
	var blocks: Array[MeshInstance3D] = []
	for node in parent.get_children():
		var facade := node as MeshInstance3D
		if facade != null and facade.mesh is BoxMesh and absf(facade.position.z) >= 42.5:
			blocks.append(facade)
	for index in blocks.size():
		var block := blocks[index]
		var position := block.position
		var extent: Vector3 = block.mesh.size
		var direction := signf(position.z)
		var front := position.z - extent.z * 0.5 * direction
		block.material_override = level._surfaces.brick if index % 3 == 0 else level._surfaces.concrete
		for storey in int(extent.y / 1.88):
			var y := 3.93 + float(storey) * 1.88
			for column in [-1,1]:
				var x: float = position.x + float(column) * 0.57
				var opening := Vector3(x,y,front - direction * 0.027)
				level._box(parent, opening, Vector3(0.61,1.10,0.06), "charred_plaster")
				level._box(parent, opening + Vector3(0,-0.56,-direction * 0.048),Vector3(0.72,0.12,0.13), "chipped")
				if (index + storey + column) % 4 != 0:
					level._box(parent, opening + Vector3(0,0,-direction * 0.038), Vector3(0.04,1.03,0.026), "iron")
		var roof := position + Vector3(0, extent.y * 0.5, 0)
		level._box(parent, roof, Vector3(extent.x + 0.06,0.12,extent.z + 0.09), "chipped")
		if index % 3 == 0:
			for offset in [-0.92,-0.36,0.74]:
				var cap := roof + Vector3(offset,0.2 + cos(offset + index) * 0.15,-direction * 1.31)
				level._box(parent, cap, Vector3(0.34,0.46,0.39), "brick")
