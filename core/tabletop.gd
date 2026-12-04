extends Node3D
## The washers stay on the shelter table when the player stands up.
const CENTER := Vector3(-3.14, 0.984, -0.37)
const CELL := 0.18
const WHITE_METAL := Color("#c5aea1")
const BLUE_ENAMEL := Color("#436d81")
var tokens: Array[MeshInstance3D] = []
var washer := TorusMesh.new()
var ring := TorusMesh.new()

func _ready() -> void:
	add_to_group("tabletop")
	for mesh: TorusMesh in [washer, ring]:
		mesh.rings = 32
		mesh.ring_segments = 8
		var metal := StandardMaterial3D.new()
		metal.albedo_color = WHITE_METAL if mesh == washer else BLUE_ENAMEL
		metal.metallic = 0.66 if mesh == washer else 0.35
		metal.roughness = 0.45
		mesh.material = metal
	washer.outer_radius = 0.057
	washer.inner_radius = 0.020
	ring.outer_radius = 0.06
	ring.inner_radius = 0.046
	for index in 9:
		var token := MeshInstance3D.new()
		token.scale.y = 0.28 if index % 2 == 0 else 0.32
		token.position = cell_center(index) + Vector3.UP * 0.007
		add_child(token)
		token.hide()
		tokens.append(token)
	Run.board_updated.connect(_refresh)
	Run.restored.connect(_clear)
	Run.chapter_changed.connect(func(_chapter: int) -> void: _clear())

func cell_center(index: int) -> Vector3:
	return CENTER + Vector3(floori(index / 3.0) - 1, 0, 1 - index % 3) * CELL

func seat_camera(camera: Camera3D) -> void:
	camera.fov = 44.0
	camera.global_position = CENTER + Vector3(0.71, 1.06, 0)
	camera.look_at(CENTER + Vector3(0.035,0,0))

func show_pile(left: int) -> void:
	for i in tokens.size():
		tokens[i].visible = i < left
		tokens[i].mesh = washer
		tokens[i].position = cell_center(i) + Vector3(sin(i*4.7)*0.035,0.007,cos(i*3.3)*0.045)

func _clear() -> void:
	for token in tokens: token.hide()

func _refresh() -> void:
	if Run.board.size() != 9: return
	for i in tokens.size():
		var mark: String = Run.board[i]
		var token := tokens[i]
		token.position = cell_center(i) + Vector3.UP * 0.007
		token.visible = not mark.is_empty()
		if token.visible: token.mesh = washer if mark == "X" else ring
