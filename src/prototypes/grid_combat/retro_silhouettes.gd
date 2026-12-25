@tool
extends "res://src/prototypes/grid_combat/retro_hull.gd"

enum Part { FULL, SOCKET, BODY, BARREL, DRUM }
const MATERIAL := preload("res://src/prototypes/grid_combat/retro_hardware.tres")


func fighter() -> ArrayMesh:
	# One clipped delta, scarlet tips and one central exhaust.
	for side in [-1.0, 1.0]:
		var s: float = side
		_deck([Vector2(0, -5), Vector2(5.25*s, 1.54), Vector2(5.25*s, 3.43),
				Vector2(0, 1.96)], -0.53, 0.31, BLUE, COBALT, 0.96)
		_deck([Vector2(5.16*s, 1.43), Vector2(6.94*s, 3.62), Vector2(6.94*s, 4.28),
				Vector2(5.16*s, 3.51)], -0.55, 0.47, RED, WINE, 0.93, 0.0)
	_deck([Vector2(-0.34, -7.1), Vector2(0.34, -7.1), Vector2(1.63, 1.1),
			Vector2(1.19, 3.48), Vector2(-1.19, 3.48), Vector2(-1.63, 1.1)],
			-0.89, 0.91, ICE, SLATE, 0.86)
	_deck([Vector2(-0.35, -3.91), Vector2(0.35, -3.91), Vector2(1, -0.58),
			Vector2(0.7, 0.56), Vector2(-0.7, 0.56), Vector2(-1, -0.58)],
			0.85, 1.74, CYAN, TEAL, 0.7, 0.52)
	_tube(Vector3(0, 0, 2.8), Vector3(0, 0, 4.03), 1.02, INK, NAVY)
	_tube(Vector3(0, 0, 4), Vector3(0, 0, 4.55), 0.71, LEMON, GOLD, 0.0)
	return _surface.commit()


func double_blaster(part: Part = Part.FULL) -> ArrayMesh:
	if part == Part.FULL or part == Part.SOCKET:
		_mount(RED)
	if part == Part.FULL or part == Part.BODY:
		_block(0, -0.93, 6.35, 4.28, 1.68, 4.18, DECK, NAVY, 0.84)
		for s: float in [-1.0, 1.0]:
			_block(s*1.69, -0.85, 2.6, 4.2, 4.15, 4.7, RED, WINE, 0.55)
			_block(s*1.69, -1.85, 2.3, 0.85, 4.7, 4.8, SHELL, HULL_STEEL, 0.2, 0)
	if part == Part.FULL:
		_barrel(-1.69, 3.11)
		_barrel(1.69, 3.11)
	elif part == Part.BARREL:
		_barrel(0.0, 0.0)
	return _surface.commit()


func _barrel(x: float, y: float) -> void:
	_tube(Vector3(x, y, 0.33), Vector3(x, y, 5.24), 0.86, INK, SHELL, 0.3)
	_tube(Vector3(x, y, 4.43), Vector3(x, y, 5.84), 1.12, INK, DECK)
	_tube(Vector3(x, y, 5.12), Vector3(x, y, 5.75), 1.16, GOLD, GOLD, 0.0)
	_tube(Vector3(x, y, 5.82), Vector3(x, y, 5.93), 0.69, GOLD, RUST, 0.0)


func laser_tower(part: Part = Part.FULL) -> ArrayMesh:
	if part == Part.FULL or part == Part.SOCKET:
		_mount(VIOLET)
	if part == Part.SOCKET:
		return _surface.commit()
	_block(0, -1.04, 5.42, 3.88, 1.64, 3.78, DECK, PLUM, 0.95)
	_block(0, -1.35, 2.8, 2.8, 3.78, 4.6, CYAN, TEAL, 0.8, 0)
	for side in [-1.0, 1.0]:
		var s: float = side
		_deck([Vector2(1.03*s, -1.6), Vector2(2.51*s, -1.25), Vector2(3.12*s, 1.66),
				Vector2(1.67*s, 5.58), Vector2(1.54*s, 1.6)],
				2.10, 4.48, VIOLET, PLUM, 0.96, 0.35)
		_block(s*2.13, 0.36, 1.14, 2.4, 4.48, 4.7, SHELL, HULL_STEEL, 0.3, 0)
	# A floating bipyramid, separated from the fork by negative space.
	var ring := [Vector3(-1.02, 3.42, 2.7), Vector3(0, 4.93, 2.7),
			Vector3(1.02, 3.42, 2.7), Vector3(0, 1.91, 2.7)]
	for i in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		_tri(Vector3(0, 3.42, 6.45), a, b, CYAN if i == 0 else TEAL, 0.0)
		_tri(Vector3(0, 3.42, 0.06), a, b, TEAL if i == 0 else COBALT, 0.0)
	return _surface.commit()


func mine_launcher(part: Part = Part.FULL) -> ArrayMesh:
	if part == Part.FULL or part == Part.SOCKET:
		_mount(GOLD)
	if part == Part.FULL or part == Part.BODY:
		_block(0, -0.27, 6.35, 4.41, 1.6, 2.66, DECK, NAVY, 0.73)
		for side in [-1.0, 1.0]:
			_block(2.82*side, -0.16, 1.13, 3.8, 1.67, 4.36, GOLD, RUST, 0.37)
	if part == Part.FULL or part == Part.DRUM:
		_drum()
	return _surface.commit()


func _drum() -> void:
	# Tilt the drum so the three ports read in both overhead and oblique views.
	var axis := Vector3(0, 0.82, 0.57).normalized()
	var up := axis.cross(Vector3.RIGHT)
	var center := Vector3(0, 4.75, 1.32)
	_tube(center - axis*4.1, center, 2.98, GOLD, DECK)
	for i in range(3):
		var angle := TAU * i / 3.0
		var mouth := center + 1.47 * (up * cos(angle) + Vector3.RIGHT * sin(angle))
		_tube(mouth - axis*0.06, mouth + axis*0.12, 1.08, INK, RUST, 0.0)
		_tube(mouth + axis*0.10, mouth + axis*0.16, 0.51, RED, WINE, 0.0)


func _mount(accent: Color) -> void:
	_block(0, 0, 7.38, 7.38, 0, 1.22, HULL_STEEL, DECK, 2.16)
	_block(0, 0, 5.03, 5.03, 1.18, 1.92, INK, accent, 1.47, 0.0)


func _tube(start: Vector3, end: Vector3, radius: float, face: Color, wall: Color, stroke := 0.8) -> void:
	var up := (end - start).normalized().cross(Vector3.RIGHT)
	var rear := PackedVector3Array()
	var front := PackedVector3Array()
	for i in range(8):
		var angle := (i + 0.5) * TAU / 8.0
		var offset := radius * (Vector3.RIGHT * cos(angle) + up * sin(angle))
		rear.append(start + offset)
		front.append(end + offset)
	_solid(rear, front, face, wall, stroke)
