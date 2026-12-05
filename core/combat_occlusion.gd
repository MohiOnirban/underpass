extends Node3D
## Conservative occluders inside the passage's solid concrete. Never cover a doorway or either stair mouth.

func _ready() -> void:
	get_viewport().use_occlusion_culling = true
	_solid(Vector3(0,3.78,0),Vector3(9.54,0.50,35.7))
	_solid(Vector3(-5.0,1.71,0),Vector3(0.18,3.27,35.8))
	_solid(Vector3(5.0,1.71,6.58),Vector3(0.18,3.27,22.65))
	_solid(Vector3(5.0,1.71,-13.57),Vector3(0.18,3.27,8.60))
	_solid(Vector3(5.54,1.68,-7.06),Vector3(0.16,3.17,4.35))
	for side in [-1.0,1.0]:
		for exit in [-1.0,1.0]:
			_solid(Vector3(5.05*side,1.54,22.5*exit),Vector3(0.26,5.65,8.79))

func _solid(at: Vector3, dimensions: Vector3) -> void:
	var shape := BoxOccluder3D.new()
	shape.size = dimensions
	var instance := OccluderInstance3D.new()
	instance.position = at
	instance.occluder = shape
	add_child(instance)
