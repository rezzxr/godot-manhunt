class_name PatrolSystem
extends RefCounted

## Route holder for guards. Supports loop and ping-pong routes, per-point waits
## and nearest-point recovery after a chase so a guard never teleports home.

var points: Array[Vector3] = []
var waits: Array[float] = []
var loop: bool = true
var index: int = 0
var direction: int = 1


func configure(
	route_points: Array[Vector3], loop_route: bool = true, wait_times: Array[float] = []
) -> void:
	points = route_points.duplicate()
	waits = wait_times.duplicate()
	loop = loop_route
	index = 0
	direction = 1


func has_points() -> bool:
	return not points.is_empty()


func current_point() -> Vector3:
	if points.is_empty():
		return Vector3.ZERO
	return points[clampi(index, 0, points.size() - 1)]


func current_wait() -> float:
	if waits.is_empty():
		return 2.5
	return waits[clampi(index, 0, waits.size() - 1)]


func advance() -> void:
	if points.size() <= 1:
		index = 0
		return
	index += direction
	if index >= points.size():
		if loop:
			index = 0
		else:
			index = points.size() - 2
			direction = -1
	elif index < 0:
		direction = 1
		index = mini(1, points.size() - 1)


func nearest_index(position: Vector3) -> int:
	if points.is_empty():
		return 0
	var best: int = 0
	var best_distance: float = INF
	for point_index: int in points.size():
		var distance: float = position.distance_squared_to(points[point_index])
		if distance < best_distance:
			best_distance = distance
			best = point_index
	return best


func resume_nearest(position: Vector3) -> void:
	index = nearest_index(position)
