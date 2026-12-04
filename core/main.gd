extends Node3D

const LevelScript = preload("res://world/level.gd")
const PlayerScript = preload("res://gameplay/player.gd")
const BallScript = preload("res://gameplay/ball.gd")
const CastScript = preload("res://actors/cast.gd")
const UIScript = preload("res://ui/interface.gd")
const Benchwork = preload("res://core/benchwork.gd")

var level
var tabletop := preload("res://core/tabletop.gd").new()
var player
var cast
var ball
var interface
var marker: Label3D
var alternate: Label3D
var vista: Camera3D
var _seconds := 0.0
var _seated := false
var _washer_view := false

func _ready() -> void:
	level = LevelScript.new()
	level.name = "Level"
	add_child(level)
	add_child(preload("res://core/passage_lighting.gd").new())
	add_child(preload("res://core/posters.gd").new())
	add_child(preload("res://core/streetscape.gd").new())
	add_child(tabletop)
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.position = level.anchor("start") + Vector3.UP * 0.12
	cast = CastScript.new()
	cast.name = "Cast"
	cast.level = level
	add_child(cast)
	ball = BallScript.new()
	ball.name = "Football"
	ball.position = level.anchor("ball") + Vector3.UP * 0.25
	add_child(ball)
	marker = _waypoint(Color("#f4da9d"))
	alternate = _waypoint(Color("#a3e1cc"))
	vista = Camera3D.new()
	vista.name = "PassageView"
	vista.fov = 70
	add_child(vista)
	interface = UIScript.new()
	interface.name = "Interface"
	add_child(interface)
	var bench := Benchwork.new()
	add_child(bench)
	bench.table_view.connect(_table_view)
	get_viewport().size_changed.connect(_resize_activity)
	add_child(preload("res://core/street_light.gd").new())
	Run.line.connect(_dialogue_camera)
	Run.restored.connect(_restore)
	Run.mode_changed.connect(_mode)
	Run.stage_changed.connect(_stage)
	Run.interaction.connect(_interact)
	_mode()

func _waypoint(tint: Color) -> Label3D:
	var node := Label3D.new()
	node.text = "◇"
	node.font_size = 48
	node.outline_size = 7
	node.modulate = tint
	node.pixel_size = 0.006
	node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	node.no_depth_test = true
	node.render_priority = 8
	add_child(node)
	return node

func _restore() -> void:
	var at := Vector3(level.anchor(Run.spawn_anchor())) + Vector3.UP * 0.12
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_view(0.0 if Run.chapter != 7 else PI)
	_seated = false
	ball.reset_ball(level.anchor("ball") + Vector3.UP * 0.25)
	_mode()

func _mode() -> void:
	if Run.mode != "panel": _washer_view = false
	var title := Run.mode == "menu" or (Run.mode == "settings" and Run.settings_return == "menu") or Run.mode == "credits"
	vista.fov = 65.0
	vista.h_offset = 0.0
	if Run.mode == "board":
		tabletop.seat_camera(vista)
		vista.current = true
	elif Run.mode == "panel" and Run.panel_id in ["mara","ivo"]:
		_portrait()
	elif title:
		vista.fov = 54.0
		vista.position = Vector3(-0.01, 1.41, 3.28)
		vista.look_at(Vector3(-4.25, 1.11, 0.60))
		vista.h_offset = -0.58
		vista.current = true
	elif Run.mode == "ending" or (not Run.ending.is_empty() and Run.mode == "dialogue"):
		vista.position = Vector3(2.8, 5.25, -29.6)
		vista.look_at(Vector3(0, 3.1, -25.7))
		vista.current = true
	elif _seated and Run.mode == "dialogue":
		vista.position = Vector3(level.anchor("bench")) + Vector3(0,1.04,0)
		vista.look_at(Vector3(level.anchor("table")) + Vector3(0,0.8,0))
		vista.current = true
	else:
		if Run.mode == "play": _seated = false
		player.camera.current = true
	marker.visible = Run.mode == "play"
	alternate.hide()

func _portrait() -> void:
	var person: Node3D = cast.target_actor(Run.panel_id)
	if person == null: return
	var face := person.global_position + Vector3.UP * 1.14
	var toward := person.global_basis.z.normalized()
	vista.fov = 53.0
	vista.global_position = face + toward * 1.72 + person.global_basis.x * 0.42 + Vector3.UP * 0.29
	vista.look_at(face)
	vista.look_at(face + vista.global_basis.x * 0.64)
	vista.current = true

func _dialogue_camera(who: String, _words: String) -> void:
	if Run.mode != "dialogue" or not Run.ending.is_empty() or Run.chapter not in [2,3]: return
	var person: Node3D = cast.target_actor(who.to_lower())
	if person == null or not person.visible or _seated: return
	var from: Vector3 = player.camera.global_position
	var head := person.global_position + Vector3.UP * (1.14 if Run.chapter == 3 else 1.53)
	var distance := from.distance_to(head)
	if distance < 0.7 or distance > 3.5: return
	vista.global_position = from
	vista.fov = 59.0
	vista.look_at(head - Vector3.UP * 0.14)
	vista.current = true

func _resize_activity() -> void:
	if _washer_view: _table_view(true)

func _table_view(active: bool) -> void:
	_washer_view = active
	if active:
		tabletop.seat_camera(vista)
		var viewport_size := get_viewport().get_visible_rect().size
		var aspect := viewport_size.aspect()
		# Reserve a clear left-hand rectangle for the loose pieces, including square windows.
		var distance := vista.global_position.distance_to(tabletop.CENTER)
		var width_at_board := maxf(1.67, 2.0 * distance * tan(deg_to_rad(vista.fov * 0.5)) * aspect)
		vista.fov = rad_to_deg(2.0 * atan(width_at_board/(2.0 * distance * aspect)))
		vista.h_offset = width_at_board * 0.235
		vista.current = true
	else:
		vista.h_offset = 0.0
		if Run.mode == "panel" and Run.panel_id in ["mara","ivo"]: _portrait()

func _interact(id: String) -> void:
	if id == "bench" and Run.chapter == 3: _seated = true

func _stage() -> void:
	if Run.target() == "pass_return":
		ball.reset_ball(level.anchor("ball") + Vector3.UP * 0.25)

func _point(id: String) -> Vector3:
	if id in ["mara","ivo","shade","human"]:
		var npc := get_tree().get_first_node_in_group(id) as Node3D
		if npc != null and npc.is_visible_in_tree():
			return npc.global_position + Vector3.UP * 2.0
	if id == "ball": return ball.global_position + Vector3.UP * 0.48
	if level.has_method("station_target") and id not in ["mara","ivo","shade","human"]:
		return Vector3(level.station_target(id)) + Vector3.UP * 0.3
	return Vector3(level.anchor(id)) + Vector3.UP * 1.65

func _process(delta: float) -> void:
	if Run.mode != "play": return
	_seconds += delta
	var id := Run.target()
	marker.visible = id not in ["lamp_on","home"]
	if id == "home":
		alternate.hide()
		return
	var station := str({"repel":"shade", "defend":"human", "board_done":"board", "pass_return":"ball"}.get(id,id))
	marker.position = _point(station) + Vector3.UP * (sin(_seconds * 2.5) * 0.035)
	var distance: float = player.global_position.distance_to(marker.position)
	if id in ["defend","repel"] and distance < 11.0 and not Input.is_physical_key_pressed(KEY_TAB):
		marker.hide()
	marker.text = ("◇   %d m" % roundi(distance)) if distance > 4.5 else "◇"
	marker.pixel_size = clampf(distance * 0.00083, 0.0035, 0.022)
	alternate.visible = Run.chapter == 7 and id == "exit" and not Run.flags.get("rescue",false)
	if alternate.visible:
		alternate.position = _point("brace")
		alternate.text = "◇  IVO"
		alternate.pixel_size = clampf(player.global_position.distance_to(alternate.position) * 0.0008, 0.0035, 0.018)
