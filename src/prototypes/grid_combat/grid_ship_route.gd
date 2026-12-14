extends RefCounted

const ROUTE_WIDTH := 3
const ROUTE_DEPTH := 7
const MIN_DEPTH_EXTENSION := 2 - ROUTE_DEPTH
const SPEED_IN_CELLS := 2.0
const TURN_SPEED := PI * 2.0

var board: GridBoard
var ship: Barrier
var confirmed_patrol_cells: Dictionary
var path: Array[Vector2i] = []
var path_edges := PackedInt32Array()
var extension: Vector3i
var resize_directions: Array[Vector2i]
var resize_centers: Array[Vector3]
var leg: int = 0
var progress: float = 0.0
var yaw: float
var start_yaw: float
var leg_started: bool = false


func _init(
	grid: GridBoard, actor: Barrier, anchor: Vector2i, orientation: int,
	clockwise: bool, route_extension: Vector3i = Vector3i.ZERO
) -> void:
	board = grid
	ship = actor
	extension = route_extension
	var route_yaw := float(posmod(orientation, 4)) * PI * 0.5
	# Keep the hull centered on the near edge and extend the loop in front of it.
	var forward := Vector2i(-roundi(sin(route_yaw)), -roundi(cos(route_yaw)))
	var side := Vector2i(-forward.y, forward.x)
	var near_left := anchor - side * (1 + extension.x)
	var near_right := anchor + side * (ROUTE_WIDTH - 1 + extension.y)
	var depth := forward * (ROUTE_DEPTH + extension.z)
	var far_left := near_left + depth
	var far_right := near_right + depth
	resize_directions = [-side, side, forward]
	resize_centers = [
		board.cell_to_world(near_left).lerp(board.cell_to_world(far_left), 0.5),
		board.cell_to_world(near_right).lerp(board.cell_to_world(far_right), 0.5),
		board.cell_to_world(far_left).lerp(board.cell_to_world(far_right), 0.5),
	]
	var corners: Array[Vector2i] = [
		anchor, near_left, far_left, far_right, near_right, anchor,
	]
	# Match the resize handles, with the fixed side split around the starting cell.
	var corner_edges := [3, 0, 2, 1, 3]
	path.append(anchor)
	for index in range(corners.size() - 1):
		var target := corners[index + 1]
		var direction := (target - corners[index]).sign()
		while path[-1] != target:
			path.append(path[-1] + direction)
			path_edges.append(corner_edges[index])
	if not clockwise:
		path.reverse()
		# The opposite end of the hull is now the nose. Both directions keep the same ship center.
		path.pop_back()
		path.pop_front()
		path.append(anchor)
		path.append(path[0])
		path_edges.reverse()
		path_edges.append(path_edges[0])
		path_edges.remove_at(0)
	yaw = direction_yaw(path[1] - path[0])


func is_clear() -> bool:
	return first_blocked_cell() == null


func first_blocked_cell() -> Variant:
	for cell in path:
		if not _is_path_cell_available(cell):
			return cell
	return null


func first_patrol_conflict() -> Variant:
	for cell in path:
		if _has_other_patrol(cell):
			return cell
	return null


func _has_other_patrol(cell: Vector2i) -> bool:
	var owner: Barrier = confirmed_patrol_cells.get(cell)
	return is_instance_valid(owner) and owner != ship


func _is_path_cell_available(cell: Vector2i) -> bool:
	return board.is_cell_available(cell, ship) and not _has_other_patrol(cell)


func blocked_edges() -> Dictionary:
	var blockers := {}
	for index in range(path_edges.size()):
		var edge := path_edges[index]
		if blockers.has(edge):
			continue
		for cell in [path[index], path[index + 1]]:
			if not _is_path_cell_available(cell):
				blockers[edge] = cell
				break
	return blockers


func resize_blocker(edge: int, previous_cells: Array[Vector2i]) -> Variant:
	var blocker: Variant = blocked_edges().get(edge)
	if blocker != null:
		return blocker
	for cell in path:
		if not _is_path_cell_available(cell) and not previous_cells.has(cell):
			return cell
	return null


static func direction_yaw(direction: Vector2i) -> float:
	# The authored hull faces local -Z. The anchor is its front cell.
	return atan2(float(-direction.x), float(-direction.y))


func pose(anchor_world: Vector3, yaw: float) -> Vector3:
	return anchor_world + Vector3(sin(yaw), 0.0, cos(yaw)) * board.config.cell_size * 0.5


func advance(delta: float) -> bool:
	if path.size() < 2:
		return false
	var origin := path[leg]
	var target := path[leg + 1]
	var next_yaw := direction_yaw(target - origin)
	if not leg_started:
		if not board.occupy_cells([target, origin], ship):
			return false
		progress = 0.0
		start_yaw = yaw
		leg_started = true
	var turn_time := absf(angle_difference(start_yaw, next_yaw)) / TURN_SPEED
	var travel_time := 1.0 / SPEED_IN_CELLS
	progress = minf(progress + delta, turn_time + travel_time)
	var position_on_grid := board.cell_to_world(origin)
	if progress < turn_time:
		yaw = lerp_angle(start_yaw, next_yaw, progress / turn_time)
	else:
		yaw = next_yaw
		var fraction := (progress - turn_time) / travel_time
		position_on_grid = position_on_grid.lerp(board.cell_to_world(target), fraction)
	ship.set_deployment_world_transform(pose(position_on_grid, yaw), yaw)
	if progress < turn_time + travel_time:
		return true
	leg += 1
	leg_started = false
	if leg == path.size() - 1:
		leg = 0
	return true
