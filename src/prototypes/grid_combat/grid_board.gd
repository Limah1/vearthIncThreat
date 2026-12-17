extends Node3D
class_name GridBoard

@export var config: GridPrototypeConfig
@export var grid_color := Color(0.25, 0.85, 0.95, 0.75)
@export var blocked_color := Color(1.0, 0.38, 0.31, 0.65)

var placement_area_bonus: float = 0.0

# Coordinates use the X/Z plane. Only legacy saves need cell conversion.
class Footprint:
	var center: Vector2
	var size: Vector2
	var yaw: float
	var round_shape: bool
	var bounding_radius: float
	var shape: Shape2D
	var transform: Transform2D

	func _init(point: Vector2, dimensions: Vector2, angle: float, disk := false) -> void:
		center = point
		size = dimensions
		yaw = angle
		round_shape = disk
		bounding_radius = dimensions.x * 0.5 if disk else dimensions.length() * 0.5
		transform = Transform2D(-angle, point)
		if disk:
			var circle := CircleShape2D.new()
			circle.radius = dimensions.x * 0.5
			shape = circle
		else:
			var box := RectangleShape2D.new()
			box.size = dimensions
			shape = box

	func overlaps(other: Footprint) -> bool:
		var reach := bounding_radius + other.bounding_radius
		if center.distance_squared_to(other.center) > reach * reach:
			return false
		return shape.collide(transform, other.shape, other.transform)

	func contains(point: Vector2) -> bool:
		if round_shape:
			return point.distance_to(center) <= size.x * 0.5
		var local := (point - center).rotated(yaw).abs()
		return local.x <= size.x * 0.5 and local.y <= size.y * 0.5

	func outer_distance(origin: Vector2) -> float:
		if round_shape:
			return center.distance_to(origin) + size.x * 0.5
		return ((center - origin).rotated(yaw).abs() + size * 0.5).length()

var footprints: Dictionary = {}
var reserved: Array[Footprint] = []
var _guides := MeshInstance3D.new()
var _highlight := MeshInstance3D.new()
var _tint := StandardMaterial3D.new()
var radius: float:
	get:
		var base_radius := minf(config.columns, config.rows) * config.cell_size * 0.5
		return base_radius * sqrt(1.0 + placement_area_bonus)

func _ready() -> void:
	if not config:
		return
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	_draw_circle(mesh, config.world_origin, radius, grid_color)
	for i in 36:
		var axis := Vector2.from_angle(i * TAU / 36.0)
		var tick := config.cell_size * (0.18 if i % 9 == 0 else 0.07)
		_line(mesh, config.world_origin + axis * (radius - tick), config.world_origin + axis * radius)
	# Even-sized legacy boards represented the same planet with four cells.
	for cell in config.blocked_cells:
		var point := legacy_center(cell)
		if point.distance_to(config.world_origin) < config.cell_size * 0.75:
			point = config.world_origin
			if not reserved.is_empty() and reserved[0].center == point:
				continue
		reserved.append(Footprint.new(point, Vector2.ONE * config.cell_size, 0.0, true))
		_draw_circle(mesh, point, config.cell_size * 0.5, blocked_color)
	mesh.surface_end()
	_guides.mesh = mesh
	_guides.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_guides)
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_highlight.material_override = _tint
	_highlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_highlight)
	clear_highlight()

func _draw_circle(mesh: ImmediateMesh, center: Vector2, r: float, color: Color) -> void:
	mesh.surface_set_color(color)
	for i in 180:
		_line(mesh, center + Vector2.from_angle(i * TAU / 180.0) * r,
			center + Vector2.from_angle((i + 1) * TAU / 180.0) * r)

func _line(mesh: ImmediateMesh, a: Vector2, b: Vector2) -> void:
	mesh.surface_add_vertex(Vector3(a.x, 0.2, a.y))
	mesh.surface_add_vertex(Vector3(b.x, 0.2, b.y))

func legacy_center(cell: Vector2i) -> Vector2:
	return config.world_origin + (Vector2(cell) + Vector2.ONE * 0.5 - Vector2(config.columns, config.rows) * 0.5) * config.cell_size

func block_reason(area: Footprint, ignore: Node = null) -> String:
	if area.outer_distance(config.world_origin) > radius:
		return "Fora da área circular."
	for zone in reserved:
		if area.overlaps(zone):
			return "Área reservada ao planeta."
	if overlapping_structure(area, ignore) != null:
		return "Espaço ocupado por outra estrutura."
	return ""

func overlapping_structure(area: Footprint, ignore: Node = null) -> Footprint:
	for actor in footprints:
		if actor != ignore and area.overlaps(footprints[actor]):
			return footprints[actor]
	return null

func pick(point: Vector2) -> Node:
	for actor in footprints:
		if footprints[actor].contains(point):
			return actor
	return null

func show_area(area: Footprint, valid: bool, snapped: bool) -> void:
	if area.round_shape:
		if not _highlight.mesh is CylinderMesh:
			var disk := CylinderMesh.new()
			disk.height = 0.1
			disk.top_radius = 0.5
			disk.bottom_radius = 0.5
			_highlight.mesh = disk
	elif not _highlight.mesh is PlaneMesh:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		_highlight.mesh = plane
	_highlight.scale = Vector3(area.size.x, 1.0, area.size.y)
	_highlight.rotation.y = area.yaw
	_highlight.position = Vector3(area.center.x, 0.35, area.center.y)
	_tint.albedo_color = Color(1, 0.2, 0.28, 0.54) if not valid else (
		Color(1, 0.72, 0.18, 0.52) if snapped else Color(0.04, 0.94, 0.95, 0.4))
	_highlight.show()

func clear_highlight() -> void:
	_highlight.hide()

func hide_placement_guides() -> void:
	_guides.hide()
	clear_highlight()
