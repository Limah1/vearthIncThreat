@tool
extends RefCounted

enum Form { LIGHT, VOLATILE, HEAVY }
enum Tone { INK, DARK, MID, BASE, PALE, GLOW }
const AB := 1
const BC := 2
const CA := 4
const ALL := AB | BC | CA

var _surface := SurfaceTool.new()


func build(form: int, tails: int, segments: int = 14) -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# MultiMesh uses COLOR for HP and hit flashes. Keep edge data independent.
	_surface.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)
	var width: float = [0.89, 1.0, 1.18][form]
	var height: float = [0.33, 0.43, 0.52][form]
	var nose := Vector3(0, 0, 1.48)
	var ridge := Vector3(0, height, 0.68)
	var keel := Vector3(0, -height * 0.73, 0.62)
	var stern := Vector3(0, 0, -0.14)
	for side in [-1.0, 1.0]:
		var x: float = side * width
		var brow := Vector3(0.42 * x, 0, 0.85)
		var hip := Vector3(0.52 * x, 0, 0.23)
		var aft := Vector3(0.36 * x, 0, -0.04)
		var shade := Tone.BASE if x < 0 else Tone.MID
		_triangle(ridge, nose, brow, shade)
		_triangle(ridge, brow, hip, shade - 1)
		_triangle(ridge, hip, aft, shade)
		_triangle(ridge, aft, stern, shade - 1)
		_triangle(keel, nose, brow, Tone.DARK)
		_triangle(keel, brow, hip, Tone.MID)
		_triangle(keel, hip, aft, Tone.DARK)
		_triangle(keel, aft, stern, Tone.INK)
		_eye(nose, brow, ridge)
		_wing(x, form, shade)
	_shell([Vector3(0, height * 0.57, 1.08), Vector3(0.19 * width, height * 0.67, 0.63),
			Vector3(0, height * 0.51, 0.19), Vector3(-0.19 * width, height * 0.67, 0.63)],
			ridge + Vector3.UP * 0.14, ridge - Vector3.UP * 0.2, Tone.BASE)
	for i in range(tails):
		_filament(i - 0.5 * (tails - 1), width, segments)
	return _surface.commit()


func _eye(nose: Vector3, brow: Vector3, ridge: Vector3) -> void:
	# Inset the markings on the sloping front panel, following its proportions.
	var lift := Vector3.UP * 0.009
	var a := nose.lerp(ridge, 0.28) + lift
	var b := brow.lerp(ridge, 0.29) + lift
	var c := nose.lerp(brow, 0.51).lerp(ridge, 0.13) + lift
	_triangle(a, b, c, Tone.INK, 0)
	var center := (a + b + c) / 3.0 + lift
	_triangle(center.lerp(a, 0.58) + lift, center.lerp(b, 0.58) + lift,
			center.lerp(c, 0.58) + lift, Tone.GLOW, 0)


func _wing(x: float, form: int, shade: int) -> void:
	# Swept delta fins, with a different silhouette for each threat class.
	var tip := Vector3(x, 0.04, -0.29)
	var root := Vector3(0.27 * x, 0, 0.97)
	var joint := Vector3(0.64 * x, 0, 0.43)
	var back := Vector3(0.28 * x, 0, 0.03)
	var peak := Vector3(0.55 * x, 0.215, 0.36)
	if form == Form.LIGHT:
		tip.z = -0.48
		tip.y = 0.19
		_shell([root, joint, tip, back], peak, peak - Vector3.UP * 0.35, shade)
	elif form == Form.VOLATILE:
		_shell([root, joint, tip, back], peak, peak - Vector3.UP * 0.4, shade)
		# Raised, bright sacs over the wing joints.
		_shell([Vector3(0.51*x, 0.15, 0.68), Vector3(0.80*x, 0.14, 0.27),
				Vector3(0.60*x, 0.14, 0.03), Vector3(0.36*x, 0.14, 0.31)],
				Vector3(0.59*x, 0.51, 0.34), Vector3(0.58*x, -0.18, 0.32), Tone.PALE)
	else:
		var elbow := Vector3(0.97 * x, 0, 0.35)
		_shell([root, Vector3(0.68*x, 0, 0.83), elbow, tip, back],
				peak, peak - Vector3.UP * 0.52, Tone.DARK)
		for row in range(3):
			var z := 0.86 - row * 0.33
			var outer := (0.76 + row * 0.12) * x
			_shell([Vector3(0.28*x, 0.19, z), Vector3(outer, 0.12, z - 0.10),
					Vector3(outer, 0.12, z - 0.45), Vector3(0.32*x, 0.19, z - 0.31)],
					Vector3(0.56*x, 0.40, z - 0.16), Vector3(0.53*x, -0.16, z - 0.2),
					shade if row != 1 else Tone.MID)


func _shell(rim: Array[Vector3], top: Vector3, bottom: Vector3, tone: int) -> void:
	for i in range(rim.size()):
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		_triangle(top, a, b, tone + 1 if i == 0 else tone - i % 2, BC)
		_triangle(bottom, a, b, Tone.DARK if i % 2 else Tone.MID, BC)


func _filament(lane: float, width: float, segments: int) -> void:
	var previous: Array[Vector3] = []
	for step_index in range(segments + 1):
		var t := float(step_index) / segments
		var center := Vector3(lane * (0.19 * width + t * 0.38), -0.015, 0.17 - 1.79 * t)
		var radius := lerpf(0.093, 0.024, t)
		var ring: Array[Vector3] = [
			center + Vector3.UP * radius, center + Vector3.RIGHT * radius,
			center + Vector3.DOWN * radius, center + Vector3.LEFT * radius,
		]
		if step_index > 0:
			for i in range(4):
				var j := (i + 1) % 4
				var shade: int = [Tone.MID, Tone.DARK, Tone.DARK, Tone.BASE][i]
				var edge := CA if i == 1 or i == 3 else 0
				_triangle(previous[i], previous[j], ring[i], shade, edge, lane + 3.0)
				_triangle(ring[i], previous[j], ring[j], shade, 0, lane + 3.0)
		previous = ring
	_triangle(previous[0], previous[1], previous[2], Tone.PALE, 0, lane + 3.0)
	_triangle(previous[0], previous[2], previous[3], Tone.PALE, 0, lane + 3.0)


func _triangle(a: Vector3, b: Vector3, c: Vector3, tone: int, edges: int = ALL, lane: float = 0.0) -> void:
	# Barycentric coordinates allow outlining the rim without drawing the triangulation.
	var mask := Color(float((edges & BC) == 0), float((edges & CA) == 0), float((edges & AB) == 0))
	_surface.set_uv(Vector2(tone, lane))
	_surface.set_custom(0, Color(1, mask.g, mask.b))
	_surface.add_vertex(a)
	_surface.set_custom(0, Color(mask.r, 1, mask.b))
	_surface.add_vertex(b)
	_surface.set_custom(0, Color(mask.r, mask.g, 1))
	_surface.add_vertex(c)
