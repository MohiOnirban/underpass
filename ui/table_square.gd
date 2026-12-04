extends Button
## A keyboard-focusable button sharing the projected shape of one actual table square.
var polygon := PackedVector2Array()

func project(cell: Vector3, half: float, camera: Camera3D) -> void:
	var points := PackedVector2Array()
	for offset: Vector3 in [Vector3(-1,0,1),Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1)]:
		points.append(camera.unproject_position(cell + offset * half))
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points: bounds = bounds.expand(point)
	position = bounds.position
	size = bounds.size
	for i in points.size(): points[i] -= bounds.position
	polygon = points
	queue_redraw()

func _has_point(point: Vector2) -> bool:
	return polygon.size() == 4 and Geometry2D.is_point_in_polygon(point, polygon)

func _draw() -> void:
	if disabled or polygon.size() != 4: return
	if is_hovered() or has_focus():
		draw_colored_polygon(polygon, Color(0.9,0.76,0.54,0.10))
		var line := polygon.duplicate()
		line.append(polygon[0])
		draw_polyline(line, Color(0.94,0.83,0.65,0.62),1.5,true)
