extends RigidBody3D

var kind := "knife"
var claimed := false

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	mass = 0.35 if kind == "knife" else 0.70
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.92
	physics_material_override.bounce = 0.07
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.095,0.07,0.35 if kind == "knife" else 0.58)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)
	var model: Node3D = preload("res://actors/combat_visual.gd").weapon_mesh(kind)
	model.rotation.x = PI * 0.5
	var bounds := AABB()
	var first := true
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = child
		var local := mesh.transform * mesh.get_aabb()
		if first:
			bounds = local
			first = false
		else:
			bounds = bounds.merge(local)
	model.position = -(model.basis * bounds.get_center())
	add_child(model)
	angular_velocity = Vector3(0.32,0.62,-0.4)
