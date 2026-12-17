extends RefCounted

const DIAMETER_IN_UNITS := 7
const MIN_DIAMETER_EXTENSION := 2 - DIAMETER_IN_UNITS
const SPEED_IN_UNITS := 2.0
const TRACK_SEGMENTS := 96
const SWEEP_SEGMENTS := 64
const SHAPE_HANDLES := 4
const SECTOR_ANGLE := TAU / 8.0

var board: GridBoard
var ship: Barrier
var other_routes: Dictionary
var path: Array[Vector3] = []
var extension: Vector3i
var shape_factors := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var resize_directions: Array[Vector2]
var resize_centers: Array[Vector3] = []
var swept: Array[GridBoard.Footprint] = []
var orbit_center: Vector2
var half_length: float
var half_width: float
var forward: Vector2
var right: Vector2
var turn_sign: float
var phase := 0.0

func _init(grid: GridBoard, actor: Barrier, center: Vector2, angle: float,
		clockwise: bool, route_extension: Vector3i, routes: Dictionary,
		factors := PackedFloat32Array()) -> void:
	board = grid
	ship = actor
	extension = route_extension
	other_routes = routes
	turn_sign = 1.0 if clockwise else -1.0
	forward = Vector2.UP.rotated(-angle)
	right = Vector2.RIGHT.rotated(-angle)
	var half_unit := board.config.cell_size * 0.5
	half_length = maxi(2, DIAMETER_IN_UNITS + extension.z) * half_unit
	half_width = maxi(2, DIAMETER_IN_UNITS + extension.x) * half_unit
	var min_axis := minf(half_width, half_length)
	var min_factor := board.config.cell_size / min_axis
	var max_delta := 0.0
	var min_scale := 1.0
	var max_scale := 1.0
	if factors.size() == SHAPE_HANDLES:
		for index in range(SHAPE_HANDLES):
			shape_factors[index] = maxf(min_factor, factors[index])
			max_delta = maxf(max_delta, absf(shape_factors[index] - 1.0))
			min_scale = minf(min_scale, shape_factors[index])
			max_scale = maxf(max_scale, shape_factors[index])
	orbit_center = center + forward * half_length
	resize_directions = [forward, -right, right]
	for offset: Vector2 in [forward * half_length, -right * half_width, right * half_width]:
		var handle := orbit_center + offset
		resize_centers.append(Vector3(handle.x, 0, handle.y))
	for index in range(SHAPE_HANDLES):
		var angle_at_handle := (index * 2 + 1) * SECTOR_ANGLE
		resize_directions.append(_base_offset(angle_at_handle).normalized())
		resize_centers.append(_position_at(angle_at_handle * turn_sign))
	for index in range(TRACK_SEGMENTS):
		path.append(_position_at(index * TAU / TRACK_SEGMENTS))
	path.append(path[0])
	var size := ship.barrier_config.size
	var max_axis := maxf(half_width, half_length)
	var samples := SWEEP_SEGMENTS if is_zero_approx(max_delta) else SWEEP_SEGMENTS * 4
	var half_step := PI / samples
	# The cosine interpolation gives bounds for its first and second derivatives.
	var max_acceleration := max_axis * (max_scale + 16.0 * max_delta)
	var speed_change := max_acceleration * half_step
	var drift := speed_change * half_step * 0.5
	for index in range(samples):
		var sample := index * TAU / samples
		var speed := _tangent_at(sample).length()
		var min_speed := maxf(min_axis * min_scale, speed - speed_change)
		# Bound the tangent's rotation locally. At the sample, travel is along the hull's length.
		var turn := half_step * half_width * half_length / (min_speed * min_speed)
		if not is_zero_approx(max_delta):
			turn = minf(PI, half_step * max_acceleration / min_speed)
		var corner_shift := size.length() * 0.5 * turn
		var padding := Vector2(drift, drift + speed * half_step) + Vector2.ONE * corner_shift
		var point := _position_at(sample)
		swept.append(GridBoard.Footprint.new(Vector2(point.x, point.z),
			size + padding * 2.0, _yaw_at(sample)))

func _position_at(angle: float) -> Vector3:
	var point := orbit_center + _base_offset(angle * turn_sign) * _shape_at(angle * turn_sign).x
	return Vector3(point.x, 0, point.y)

func _base_offset(angle: float) -> Vector2:
	return -forward * (cos(angle) * half_length) - right * (sin(angle) * half_width)

func _shape_at(angle: float) -> Vector2:
	var sector := fposmod(angle / SECTOR_ANGLE, 8.0)
	var index := mini(floori(sector), 7)
	var t := sector - index
	var start_scale := shape_factors[index >> 1] if index % 2 == 1 else 1.0
	var end_scale := shape_factors[index >> 1] if index % 2 == 0 else 1.0
	return Vector2(lerpf(start_scale, end_scale, (1.0 - cos(PI * t)) * 0.5),
		(end_scale - start_scale) * 2.0 * sin(PI * t))

func _tangent_at(angle: float) -> Vector2:
	var parameter := angle * turn_sign
	var shape := _shape_at(parameter)
	var tangent := forward * (sin(parameter) * half_length) - right * (cos(parameter) * half_width)
	return (tangent * shape.x + _base_offset(parameter) * shape.y) * turn_sign

func _yaw_at(angle: float) -> float:
	var tangent := _tangent_at(angle)
	return atan2(-tangent.x, -tangent.y)

func conflict() -> String:
	for owner in other_routes:
		if owner == ship:
			continue
		for area in swept:
			for other in other_routes[owner]:
				if area.overlaps(other):
					return "Conflito com outra patrulha."
	return ""

func block_reason() -> String:
	for area in swept:
		var reason := board.block_reason(area, ship)
		if not reason.is_empty():
			return reason
	return conflict()

func is_clear() -> bool:
	return block_reason().is_empty()

func blocking_footprints() -> Array[GridBoard.Footprint]:
	var blockers: Array[GridBoard.Footprint] = []
	for owner in board.footprints:
		if owner == ship:
			continue
		var footprint: GridBoard.Footprint = board.footprints[owner]
		if _overlaps_route(footprint):
			blockers.append(footprint)
		elif other_routes.has(owner):
			for area in other_routes[owner]:
				if _overlaps_route(area):
					blockers.append(footprint)
					break
	for zone in board.reserved:
		if _overlaps_route(zone):
			blockers.append(zone)
	return blockers

func _overlaps_route(footprint: GridBoard.Footprint) -> bool:
	for area in swept:
		if area.overlaps(footprint):
			return true
	return false

func lap_duration() -> float:
	var length := 0.0
	for index in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	return length / (SPEED_IN_UNITS * board.config.cell_size)


func advance_phase(delta: float) -> void:
	var speed := SPEED_IN_UNITS * board.config.cell_size
	var midpoint := phase + speed * delta * 0.5 / _tangent_at(phase).length()
	phase = fposmod(phase + speed * delta / _tangent_at(midpoint).length(), TAU)


func current_position() -> Vector3:
	return _position_at(phase)


func current_yaw() -> float:
	return _yaw_at(phase)


func advance(delta: float) -> bool:
	advance_phase(delta)
	ship.set_deployment_world_transform(current_position(), current_yaw())
	return true
