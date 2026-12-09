class_name EnemyPath
extends Path2D




@export var path_width: float = 56.0


func get_length() -> float:
	return curve.get_baked_length()



func sample(distance: float) -> Vector2:
	return to_global(curve.sample_baked(clampf(distance, 0.0, get_length()), true))


func distance_to_path(global_point: Vector2) -> float:
	var local_point: Vector2 = to_local(global_point)
	return local_point.distance_to(curve.get_closest_point(local_point))


func get_global_points() -> PackedVector2Array:
	var points: = PackedVector2Array()
	for i in range(curve.point_count):
		points.append(to_global(curve.get_point_position(i)))
	return points


func get_global_baked_points() -> PackedVector2Array:
	var points: PackedVector2Array = curve.get_baked_points()
	for i in range(points.size()):
		points[i] = to_global(points[i])
	return points



static func min_distance(paths: Array[EnemyPath], global_point: Vector2) -> float:
	var best: float = INF
	for path in paths:
		best = minf(best, path.distance_to_path(global_point))
	return best
