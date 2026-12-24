@tool
extends MeshInstance3D

const IRON := Color("#201f2d")
const STEEL := Color("#625e69")
const IVORY := Color("#efdbc0")
const RED := Color("#ce3929")
const GLASS := Color("#075479")
const CYAN := Color("#69faff")

static var generator_mesh: ArrayMesh
var _surface: SurfaceTool

func _ready() -> void:
	if not generator_mesh:
		_surface = SurfaceTool.new()
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface.set_smooth_group(-1)
		_build_generator()
		_surface.generate_normals()
		generator_mesh = _surface.commit()
		_surface = null
	mesh = generator_mesh

func _build_generator() -> void:
	# The long axis is local Z. Both rails stop short of the field tips.
	for side in [-1.0, 1.0]:
		var s := float(side)
		_beam(Vector2(-32, 0), Vector2(-39, 103*s), 24, 11, -4, 1, IRON)
		_beam(Vector2(-32, 16*s), Vector2(-38, 99*s), 18, 8, 1, 2, STEEL)
		_beam(Vector2(-31, 25*s), Vector2(-34, 66*s), 16, 13, 2, 4, IVORY)
		_beam(Vector2(-34, 65*s), Vector2(-38, 89*s), 13, 10, 2, 4, RED)
		_beam(Vector2(-29, 45*s), Vector2(-34, 99*s), 7, 5, 4, 4.5, IRON)
		_beam(Vector2(-29, 48*s), Vector2(-34, 96*s), 4, 3, 4.5, 5, CYAN)

		# Split prongs project the fan from either side of the lens.
		_beam(Vector2(-31, 8*s), Vector2(6, 53*s), 19, 6, -2, 4, IRON)
		_beam(Vector2(-26, 14*s), Vector2(5, 52*s), 13, 4, 4, 5, STEEL)
		_beam(Vector2(-20, 21*s), Vector2(-4, 40*s), 11, 8, 5, 6, IVORY)
		_beam(Vector2(-5, 39*s), Vector2(2, 47*s), 8, 6, 5, 6, RED)
		_beam(Vector2(1, 46*s), Vector2(6, 53*s), 5, 3, 5, 6, CYAN)

	_beam(Vector2(-45, 0), Vector2(16, 0), 39, 10, -4, 5, IRON)
	_beam(Vector2(-43, 0), Vector2(13, 0), 33, 7, 5, 6, IVORY)
	_beam(Vector2(-43, 0), Vector2(-33, 0), 31, 29, 6, 7, RED)
	_beam(Vector2(-40, 0), Vector2(14, 0), 20, 5, 6, 8, IRON)
	_beam(Vector2(-31, 0), Vector2(11, 0), 15, 3, 8, 9, GLASS)
	_beam(Vector2(-28, 0), Vector2(-10, 0), 10, 6, 9, 10, CYAN)
	_beam(Vector2(-7, 0), Vector2(13, 0), 4, 2, 9, 10, CYAN)

# Tapered armor with clipped corners and a flat-shaded bevel.
func _beam(a: Vector2, b: Vector2, start_width: float, end_width: float,
		bottom: float, top: float, paint: Color) -> void:
	var axis := a.direction_to(b)
	var across := Vector2(-axis.y, axis.x)
	var left := across * start_width * 0.5
	var right := across * end_width * 0.5
	var cut := axis * minf(3.0, a.distance_to(b) * 0.2)
	var outline := PackedVector2Array([
		a - left * 0.6, a + cut - left, b - cut - right, b - right * 0.6,
		b + right * 0.6, b - cut + right, a + cut + left, a + left * 0.6
	])
	var center := Vector3((a.x + b.x) * 0.5, top, (a.y + b.y) * 0.5)
	var shoulder := top - minf(1.5, (top - bottom) * 0.65)
	_surface.set_color(paint)
	for i in outline.size():
		var p := outline[i - 1]
		var q := outline[i]
		var u := Vector3(p.x, shoulder, p.y)
		var v := Vector3(q.x, shoulder, q.y)
		var lip_u := Vector3(p.x, top, p.y).lerp(center, 0.14)
		var lip_v := Vector3(q.x, top, q.y).lerp(center, 0.14)
		var base_u := Vector3(p.x, bottom, p.y)
		var base_v := Vector3(q.x, bottom, q.y)
		for vertex in [center, lip_u, lip_v, lip_u, u, v, lip_u, v, lip_v,
				u, base_u, base_v, u, base_v, v]:
			_surface.add_vertex(vertex)
