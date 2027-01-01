@tool
extends Barrier

func get_turret_aim_yaw() -> float:
	return world_yaw

func get_hover_mount_slot(world_position: Vector2) -> int:
	# The ring's empty center is not a weapon mount.
	return _find_mount_slot_index(world_position)

func _apply_config() -> void:
	super._apply_config()
	if collision_shape and barrier_config:
		var circle := CircleShape2D.new()
		circle.radius = get_avoidance_radius()
		collision_shape.shape = circle

func get_avoidance_radius() -> float:
	return barrier_config.size.x * 0.5 if barrier_config else 0.0

func _hull_contact(point: Vector2) -> Vector2:
	var radial := Vector2.RIGHT if point.is_zero_approx() else point.normalized()
	return radial * get_avoidance_radius()

func contains_world_point(world_point: Vector2, padding: float = 0.0) -> bool:
	var radius := get_avoidance_radius() + padding
	return global_position.distance_squared_to(world_point) <= radius * radius

func contains_collision(hit_position: Vector3, impact_radius: float = 0.0) -> bool:
	return active and contains_world_point(Vector2(hit_position.x, hit_position.z), impact_radius)

func sweep_circle_fraction(start: Vector2, end: Vector2, radius: float) -> float:
	if not active or not barrier_config:
		return 1.0
	if contains_world_point(start, radius):
		return 0.0
	var hit := Geometry2D.segment_intersects_circle(start, end, global_position, get_avoidance_radius() + radius)
	return hit if hit >= 0.0 else 1.0
