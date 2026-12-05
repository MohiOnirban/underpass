extends RigidBody3D
## Free equipment uses its actual mesh bounds. The body origin is its centre of
## mass; the visible handle retains the hand's world transform at release.

var kind := "knife"
var claimed := false
var model: Node3D

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	mass = 0.35 if kind == "knife" else 0.70
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.82
	physics_material_override.bounce = 0.12
	model = preload("res://actors/combat_visual.gd").weapon_mesh(kind)
	add_child(model)
	var bounds := AABB()
	var first := true
	for piece: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var local := (model.global_transform.affine_inverse()*piece.global_transform) * piece.get_aabb()
		bounds = local if first else bounds.merge(local)
		first = false
	model.position = -bounds.get_center()
	var shape := BoxShape3D.new()
	shape.size = bounds.size.max(Vector3(0.02,0.025,0.02))
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

func release_from(grip: Transform3D, carrier_motion: Vector3, body_center: Vector3) -> void:
	var orientation := grip.basis.orthonormalized()
	var center := grip.origin - orientation * model.position
	# A hand can protrude beyond the character capsule beside a wall.
	var ray := PhysicsRayQueryParameters3D.create(body_center,center,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		center = hit.position + hit.normal * 0.22
	global_transform = Transform3D(orientation,center)
	linear_velocity = carrier_motion.limit_length(2.6) * 0.72 + Vector3.UP*0.12
	angular_velocity = orientation*Vector3(2.1,0.9,-1.3)

func handle_transform() -> Transform3D:
	return model.global_transform

func handle_position() -> Vector3:
	return model.global_position
