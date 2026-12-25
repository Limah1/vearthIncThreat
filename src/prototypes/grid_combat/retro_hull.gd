@tool
extends RefCounted

# +Y is up. Ships point down -Z and turret muzzles point down +Z, as in the lab.
const INK := Color("090e29")
const NAVY := Color("212956")
const SLATE := Color("49558d")
const ICE := Color("c0d7ff")
const BLUE := Color("4856ec")
const COBALT := Color("182990")
const RED := Color("ff474d")
const WINE := Color("9c1944")
const VIOLET := Color("ad58ff")
const PLUM := Color("4a2295")
const CYAN := Color("55ffff")
const TEAL := Color("047ca9")
const GOLD := Color("ffac23")
const RUST := Color("b34218")
const LEMON := Color("ffff77")

var _surface := SurfaceTool.new()


func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


# The gameplay actor scales this reference space to two by three grid units.
const REFERENCE_SIZE := Vector2(120, 180)
const ENGINE_X := 12.0
const EXHAUST_Z := 104.0
const HULL_STEEL := Color("97a9c2")
const DECK := Color("384963")
const SHELL := Color("e2e8f3")
const MOUNTS := [Vector2(-28, -30), Vector2(28, 30), Vector2(28, -30), Vector2(-28, 30)]


func corvette() -> ArrayMesh:
	# Retain the placement footprint and save-slot order around a narrower keel.
	_deck([Vector2(0,-90), Vector2(24,-36), Vector2(24,59), Vector2(18,83),
			Vector2(-18,83), Vector2(-24,59), Vector2(-24,-36)],
			-6, 0, HULL_STEEL, DECK, 0.97)
	_deck([Vector2(0,-80), Vector2(20,-34), Vector2(20,57), Vector2(15,80),
			Vector2(-15,80), Vector2(-20,57), Vector2(-20,-34)],
			-0.2, 0.6, DECK, NAVY, 0.99, 0.0)
	for s: float in [-1.0, 1.0]:
		for z: float in [-62.0, -56.0]:
			var x := (90.0 + z) * 0.43
			_deck([Vector2(s*(x-5),z), Vector2(s*x,z), Vector2(s*(x+1),z+3),
					Vector2(s*(x-4),z+3)], 0, 1, RED, WINE, 1.0, 0.0)
		_block(s*22, 0, 3, 9, 0, 1, CYAN, TEAL, 1, 0)
		_block(s*ENGINE_X, 73, 16, 30, -4, 3, HULL_STEEL, DECK, 4)
		_block(s*ENGINE_X, 84, 15, 12, -3, 4, INK, NAVY, 2)
		_block(s*ENGINE_X, 87, 11, 4, 4, 5, CYAN, TEAL, 1, 0)
	# Recesses stay visible when the interactive mount markers are hidden.
	for p: Vector2 in MOUNTS:
		_block(p.x, p.y, 25, 30, -4, 2, SHELL, HULL_STEEL, 8)
		_block(p.x, p.y, 19, 19, 2, 3, INK, DECK, 5.5, 0)
		for s: float in [-1.0, 1.0]:
			_block(p.x+s*9, p.y, 2, 6, 3, 3.5, GOLD, RUST, 0.4, 0)
	# Tiered bridge, forward wraparound glass, radar and aft cooling louvers.
	_block(0, 8, 21, 88, 0.5, 4, HULL_STEEL, DECK, 9)
	_block(0, -10, 25, 42, 4, 7, CYAN, TEAL, 9)
	_block(0, -7, 24, 40, 7, 11, SHELL, HULL_STEEL, 8)
	_block(0, 2, 14, 9, 11, 14, DECK, NAVY, 2)
	_block(0, 2, 18, 4, 14, 17, ICE, SLATE, 1, 0)
	_block(0, 32, 14, 27, 4, 5, INK, NAVY, 2)
	for z in [23, 29, 35, 41]:
		_block(0, z, 12, 2, 5, 6, HULL_STEEL, SLATE, 0.5, 0)
	return _surface.commit()


func _block(x: float, z: float, w: float, d: float, low: float, high: float,
		top: Color, wall: Color, cut: float, stroke := 0.8) -> void:
	var l := x - w * 0.5
	var r := x + w * 0.5
	var f := z - d * 0.5
	var b := z + d * 0.5
	_deck([Vector2(l+cut, f), Vector2(r-cut, f), Vector2(r, f+cut), Vector2(r, b-cut),
			Vector2(r-cut, b), Vector2(l+cut, b), Vector2(l, b-cut), Vector2(l, f+cut)],
			low, high, top, wall, 0.91, stroke)


func _deck(points: Array[Vector2], low: float, high: float, paint: Color, wall: Color,
		inset := 0.9, stroke := 0.8) -> void:
	var center := Vector2.ZERO
	for point in points:
		center += point
	center /= points.size()
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for p in points:
		var q := center.lerp(p, inset)
		bottom.append(Vector3(p.x, low, p.y))
		top.append(Vector3(q.x, high, q.y))
	_solid(bottom, top, paint, wall, stroke)


func _solid(back: PackedVector3Array, front: PackedVector3Array, face: Color, wall: Color, stroke: float) -> void:
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	for i in range(front.size()):
		a += back[i]
		b += front[i]
	a /= front.size()
	b /= front.size()
	for i in range(front.size()):
		var j := (i + 1) % front.size()
		var direction := ((front[i] + front[j]) * 0.5 - b).normalized()
		var lit := direction.dot(Vector3(-0.66, 0.72, 0.21))
		var side := wall.darkened(0.0 if lit > 0.2 else 0.27 if lit > -0.35 else 0.48)
		_tri(b, front[i], front[j], face, stroke)
		_tri(a, back[j], back[i], wall.darkened(0.5), stroke * 0.6)
		_tri(back[i], front[j], front[i], side, stroke)
		_tri(front[j], back[i], back[j], side, stroke * 0.6)


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color, stroke: float) -> void:
	# The existing hardware shader reads barycentric coordinates from UV/UV2.
	# Only BC receives ink, leaving cap fans and wall diagonals invisible.
	_surface.set_normal((c - a).cross(b - a).normalized())
	_surface.set_color(color)
	_surface.set_uv2(Vector2(1, stroke))
	_surface.set_uv(Vector2.ONE)
	_surface.add_vertex(a)
	_surface.set_uv(Vector2(0, 1))
	_surface.add_vertex(b)
	_surface.add_vertex(c)
