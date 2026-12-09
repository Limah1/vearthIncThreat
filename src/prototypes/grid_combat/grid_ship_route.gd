extends RefCounted

const HALF_SIDE := 3
const SPEED_IN_CELLS := 2.0
const TURN_SPEED := PI * 2.0

var board: GridBoard
var ship: Barrier
var relative_sweeps: Dictionary = {}
var path: Array[Vector2i] = []
var leg: int = 0
var progress: float = 0.0
var yaw: float
var start_yaw: float
var leg_started: bool = false


func _init(grid: GridBoard, actor: Barrier, anchor: Vector2i, orientation: int, clockwise: bool) -> void:
	board = grid
	ship = actor
	var route_yaw := float(posmod(orientation, 4)) * PI * 0.5
	# Keep the placement cell at the midpoint of the near edge, with the loop in front of the hull.
	var forward := Vector2i(-roundi(sin(route_yaw)), -roundi(cos(route_yaw)))
	var side := Vector2i(-forward.y, forward.x) * HALF_SIDE
	var depth := forward * (2 * HALF_SIDE)
	var corners: Array[Vector2i] = [
		anchor, anchor - side, anchor - side + depth, anchor + side + depth, anchor + side, anchor,
	]
	path.append(anchor)
	for index in range(corners.size() - 1):
		var target := corners[index + 1]
		var direction := (target - corners[index]).sign()
		while path[-1] != target:
			path.append(path[-1] + direction)
	if not clockwise:
		path.reverse()
		# The opposite end of the hull is now the nose. Both directions keep the same ship center.
		path.pop_back()
		path.pop_front()
		path.append(anchor)
		path.append(path[0])
	yaw = direction_yaw(path[1] - path[0])


func is_clear() -> bool:
	return first_blocked_cell() == null


func first_blocked_cell() -> Variant:
	var previous_yaw := yaw
	for index in range(path.size() - 1):
		var next_yaw := direction_yaw(path[index + 1] - path[index])
		for cell in swept_cells(path[index], path[index + 1], previous_yaw, next_yaw):
			if not board.is_cell_available(cell, ship):
				return cell
		previous_yaw = next_yaw
	var first_yaw := direction_yaw(path[1] - path[0])
	for cell in swept_cells(path[0], path[0], previous_yaw, first_yaw):
		if not board.is_cell_available(cell, ship):
			return cell
	return null


static func direction_yaw(direction: Vector2i) -> float:
	# The authored hull faces local -Z. The anchor is its front cell.
	return atan2(float(-direction.x), float(-direction.y))


func pose(anchor_world: Vector3, yaw: float) -> Vector3:
	return anchor_world + Vector3(sin(yaw), 0.0, cos(yaw)) * board.config.cell_size * 0.5


func swept_cells(origin: Vector2i, target: Vector2i, from_yaw: float, to_yaw: float) -> Array[Vector2i]:
	var offset := target - origin
	var angle := angle_difference(from_yaw, to_yaw)
	var key := Vector4i(
		offset.x, offset.y,
		posmod(roundi(from_yaw / (PI * 0.5)), 4),
		roundi(angle / (PI * 0.5))
	)
	if not relative_sweeps.has(key):
		var relative: Array[Vector2i] = []
		var steps := maxi(1, ceili(absf(angle) / deg_to_rad(5.0)))
		for step in range(steps + 1):
			var sample_yaw := from_yaw + angle * float(step) / float(steps)
			_add_pose_cells(relative, Vector2i.ZERO, sample_yaw)
		_add_pose_cells(relative, offset, to_yaw)
		relative_sweeps[key] = relative

	var cells: Array[Vector2i] = []
	for cell: Vector2i in relative_sweeps[key]:
		cells.append(origin + cell)
	return cells



func _add_pose_cells(cells: Array[Vector2i], anchor: Vector2i, yaw: float) -> void:
	var forward := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(forward.y, -forward.x)
	var center := forward * 0.5
	# Expand by the maximum sweep between samples, keeping straight poses within their cells.
	var turning := not is_zero_approx(forward.x) and not is_zero_approx(forward.y)
	var margin := 0.05 if turning else 0.0
	var half_width := 0.45 + margin
	var half_length := 0.95 + margin
	for y in range(-2, 3):
		for x in range(-2, 3):
			var offset := Vector2(x, y)
			var separation := (offset - center).abs()
			if separation.x >= absf(side.x) * half_width + absf(forward.x) * half_length + 0.5:
				continue
			if separation.y >= absf(side.y) * half_width + absf(forward.y) * half_length + 0.5:
				continue
			var local := offset - center
			var projection := (absf(forward.x) + absf(forward.y)) * 0.5
			if absf(local.dot(forward)) >= half_length + projection or absf(local.dot(side)) >= half_width + projection:
				continue
			var cell := anchor + Vector2i(x, y)
			if not cells.has(cell):
				cells.append(cell)


func advance(delta: float) -> bool:
	if path.size() < 2:
		return false
	var origin := path[leg]
	var target := path[leg + 1]
	var next_yaw := direction_yaw(target - origin)
	if not leg_started:
		if not board.occupy_cells(swept_cells(origin, target, yaw, next_yaw), ship):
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
	var footprint: Array[Vector2i] = [target, origin]
	board.occupy_cells(footprint, ship)
	leg += 1
	leg_started = false
	if leg == path.size() - 1:
		leg = 0
	return true
