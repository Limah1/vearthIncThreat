@tool
extends MeshInstance3D

const IVORY := Color("#f1dfbe")
const STEEL := Color("#344755")
const DARK := Color("#12232e")
const ORANGE := Color("#f07721")
const GLASS := Color("#126376")
const LIGHT := Color("#5af6ff")

# One vertex-painted mesh shared by all instances, including placement previews.
static var hull: ArrayMesh

func _ready() -> void:
	if not hull:
		hull = _build_hull()
	mesh = hull

func _build_hull() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	# Forward is -Z. The deck sits just below the interactive socket.
	_panel(st, 0, 10, 72, 53, 10, -4, -1, DARK)
	_panel(st, 0, 0, 48, 110, 14, -4, 1, STEEL)
	_panel(st, 0, -28, 45, 53, 14, 0, 3, IVORY)
	_panel(st, 0, -44, 11, 20, 2, 3, 3.3, ORANGE)
	_panel(st, 0, -30, 32, 33, 9, 3, 5, DARK)
	_panel(st, 0, -30, 27, 29, 8, 5, 8, GLASS)
	_panel(st, -6, -33, 3, 15, 1, 8, 8.2, LIGHT)
	_panel(st, 0, 23, 46, 61, 7, 0, 3, IVORY)
	_panel(st, 0, 18, 11, 49, 2, 3, 3.2, ORANGE)
	_panel(st, 0, 45, 25, 14, 3, 3, 3.5, DARK)
	for x in [-8, -4, 0, 4, 8]:
		_panel(st, x, 45, 2, 9, 0.5, 3.5, 3.7, STEEL)
	_panel(st, 0, 6, 40, 40, 12, 3.2, 3.5, DARK)
	_panel(st, 0, 6, 36, 36, 11, 3.5, 3.7, ORANGE)
	_panel(st, 0, 6, 32, 32, 10, 3.7, 4, DARK)
	for side in [-1, 1]:
		var x: float = side * 34.0
		_panel(st, x, 20, 22, 68, 6, -4, 1, DARK)
		_panel(st, x, 11, 21, 48, 5, 1, 4, IVORY)
		_panel(st, x + side * 5, 11, 5, 31, 1, 4, 4.3, ORANGE)
		_panel(st, x, 41, 19, 16, 4, 1, 3, STEEL)
		_panel(st, x, 49, 17, 10, 3, 2, 4, DARK)
		_panel(st, x, 51, 13, 5, 1, 4, 4.3, LIGHT)
	st.generate_normals()
	return st.commit()

# Extrude a chamfered outline with a beveled lip and flat-shaded faces.
func _panel(st: SurfaceTool, x: float, z: float, width: float, length: float,
		cut: float, bottom: float, top: float, color: Color) -> void:
	var w := width * 0.5
	var h := length * 0.5
	var outline := [
		Vector2(-w + cut, -h), Vector2(w - cut, -h), Vector2(w, -h + cut),
		Vector2(w, h - cut), Vector2(w - cut, h), Vector2(-w + cut, h),
		Vector2(-w, h - cut), Vector2(-w, -h + cut)]
	var center := Vector3(x, top, z)
	var bevel := minf(2.5, (top - bottom) * 0.65)
	var inset := Vector2(1.0 - bevel / w, 1.0 - bevel / h)
	for i in range(outline.size()):
		var p: Vector2 = outline[i - 1]
		var q: Vector2 = outline[i]
		var a := center + Vector3(p.x * inset.x, 0, p.y * inset.y)
		var b := center + Vector3(q.x * inset.x, 0, q.y * inset.y)
		var c := Vector3(x + p.x, top - bevel, z + p.y)
		var d := Vector3(x + q.x, top - bevel, z + q.y)
		var e := Vector3(c.x, bottom, c.z)
		var f := Vector3(d.x, bottom, d.z)
		st.set_color(color)
		for point in [center, a, b, a, c, d, a, d, b, c, e, f, c, f, d]:
			st.add_vertex(point)

