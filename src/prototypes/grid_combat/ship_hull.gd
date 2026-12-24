@tool
extends MeshInstance3D

const IVORY := Color("#e6d8bf")
const STEEL := Color("#494857")
const DARK := Color("#1c1a26")
const RED := Color("#b83628")
const GLASS := Color("#08415e")
const LIGHT := Color("#69faff")
const DECK := Color("#35313e")
const REFLECTION := Color("#409ab7")
const PAINT := preload("res://src/assets/3d/orbita/flight_armor.tres")

@export var corvette := false
static var hulls: Dictionary = {}

func _ready() -> void:
	if not hulls.has(corvette):
		hulls[corvette] = _build_hull()
	mesh = hulls[corvette]
	material_override = PAINT
	for side in [-1, 1]:
		var jet := MeshInstance3D.new()
		jet.name = "EnginePort" if side < 0 else "EngineStarboard"
		jet.mesh = preload("res://src/assets/3d/orbita/engine_plume.tres")
		jet.position = Vector3(16.0 * side, 4.0, 108.0) if corvette else Vector3(24.0 * side, 4.0, 27.0)
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(jet)

func _build_hull() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	if corvette:
		_cruiser(st)
	else:
		_fighter(st)
	# Each equipped weapon brings its own socket. Empty mounts are preparation markers only.
	st.generate_normals()
	return st.commit()

func _fighter(st: SurfaceTool) -> void:
	# Broad delta wing with a clipped nose and a shallow recess between the tips.
	var outline: Array[Vector2] = [
		Vector2(-3, -35), Vector2(3, -35), Vector2(45, 30), Vector2(36, 28),
		Vector2(11, 14), Vector2(-11, 14), Vector2(-36, 28), Vector2(-45, 30)
	]
	_extrude(st, outline, 0, -6, -5, 1, DARK, Vector2(0.94, 0.95))
	for i in outline.size():
		outline[i] *= Vector2(0.94, 0.95)
	_extrude(st, outline, 0, -6, 1, 3, IVORY, Vector2(0.95, 0.96))
	for side: float in [-1.0, 1.0]:
		_wing(st, side, [Vector2(10, -12), Vector2(23, -4),
			Vector2(28, 4), Vector2(10, -6)], 3, 3.6, RED)
		var x := 24.0 * side
		_panel(st, x, 8, 13, 14, 4, 1, 4, DARK)
		for z in [5, 8]:
			_panel(st, x, z, 9, 1.5, 0.5, 4, 4.6, STEEL)
		_panel(st, x, 13, 10, 2.5, 1, 4, 4.6, LIGHT)
	_panel(st, 0, -10, 19, 31, 8, 2, 4, DARK)
	_panel(st, 0, -12, 14, 22, 6, 4, 9, GLASS)
	_panel(st, -3, -15, 3, 7, 1, 9, 9.4, REFLECTION)

func _wing(st: SurfaceTool, side: float, points: Array[Vector2], bottom: float,
		top: float, color: Color) -> void:
	var center := Vector2.ZERO
	for i in points.size():
		points[i] = Vector2(points[i].x * side, points[i].y)
		center += points[i]
	center /= points.size()
	for i in points.size():
		points[i] -= center
	if side < 0:
		points.reverse()
	_extrude(st, points, center.x, center.y, bottom, top, color, Vector2(0.84, 0.94))

func _cruiser(st: SurfaceTool) -> void:
	_panel(st, 0, 5, 44, 178, 14, -5, 0, DARK)
	_panel(st, 0, 6, 38, 170, 12, 0, 1, DECK)
	# Narrow armored spine between the two banks of guns.
	_panel(st, 0, 1, 21, 115, 6, 1, 3, STEEL)
	for z in [-32, 0, 32]:
		_armor(st, 0, z, 17, 28, 4)
	for side: float in [-1.0, 1.0]:
		var x := 16.0 * side
		_armor(st, x, -61, 16, 24, 5)
		_armor(st, x, 62, 18, 27, 6)
		_panel(st, x, 0, 9, 19, 3, 1, 2, STEEL)
		_engine(st, x, 95.0)
	_panel(st, 0, 68, 12, 31, 4, 1, 3, DARK)
	for z in [59, 65, 71, 77]:
		_panel(st, 0, z, 9, 3, 1, 3, 4, STEEL)
	var bridge := -74.0
	_panel(st, 0, bridge, 36, 38, 10, -3, 3, DARK)
	_panel(st, 0, bridge-1, 33, 34, 9, 3, 6, IVORY)
	_panel(st, 0, bridge-15, 12, 6, 1, 6, 6.5, RED)
	_panel(st, 0, bridge+1, 26, 25, 8, 6, 7, DARK)
	_panel(st, 0, bridge+1, 22, 21, 7, 7, 12, GLASS)
	_panel(st, -5, bridge-3, 4, 6, 1, 12, 12.4, REFLECTION)

func _engine(st: SurfaceTool, x: float, stern: float) -> void:
	_panel(st, x, stern-15, 16, 22, 5, -4, 4, DARK)
	for j in 3:
		_panel(st, x, stern-21+j*4, 12, 2, 0.5, 4, 4.6, STEEL)
	_panel(st, x, stern-6, 17, 12, 3, -3, 4.2, STEEL)
	_panel(st, x, stern-4, 14, 7, 2, 4.2, 5, DARK)
	_panel(st, x, stern-2, 10, 3, 1, 5, 5.5, LIGHT)

func _armor(st: SurfaceTool, x: float, z: float, width: float, length: float, cut: float) -> void:
	_panel(st, x, z, width+2, length+3, cut, -4, 2, DARK)
	_panel(st, x, z-1, width, length, cut, 2, 5, IVORY)
	_panel(st, x, z-length*0.12, width-1, length*0.19, 1, 4.4, 5.4, RED)

# Extrude a chamfered outline with a beveled lip and flat-shaded faces.
func _panel(st: SurfaceTool, x: float, z: float, width: float, length: float,
		cut: float, bottom: float, top: float, color: Color) -> void:
	var w := width * 0.5
	var h := length * 0.5
	var outline: Array[Vector2] = [
		Vector2(-w + cut, -h), Vector2(w - cut, -h), Vector2(w, -h + cut),
		Vector2(w, h - cut), Vector2(w - cut, h), Vector2(-w + cut, h),
		Vector2(-w, h - cut), Vector2(-w, -h + cut)]
	var bevel := minf(2.5, (top - bottom) * 0.65)
	var inset := Vector2(1.0 - bevel / w, 1.0 - bevel / h)
	_extrude(st, outline, x, z, bottom, top, color, inset)

func _extrude(st: SurfaceTool, outline: Array[Vector2], x: float, z: float,
		bottom: float, top: float, color: Color, inset: Vector2) -> void:
	var center := Vector3(x, top, z)
	var bevel := minf(2.5, (top - bottom) * 0.65)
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

