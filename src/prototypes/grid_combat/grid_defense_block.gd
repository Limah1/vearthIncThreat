@tool
extends Barrier
class_name GridDefenseBlock

func _find_mount_slot_index(world_position: Vector2, ignored_turret: Node3D = null) -> int:
	if _is_mount_slot_occupied(0, ignored_turret):
		return -1
	var point := (world_position - global_position).rotated(world_yaw)
	var half_cell := barrier_config.size.x * 0.5
	return 0 if absf(point.x) <= half_cell and absf(point.y) <= half_cell else -1
