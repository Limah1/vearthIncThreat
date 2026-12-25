extends "res://src/prototypes/grid_combat/retro_hull.gd"

const MATERIAL := preload("res://src/prototypes/grid_combat/retro_hardware.tres")


func fighter() -> ArrayMesh:
	# At the starting zoom the entire delta spans 12–14 pixels.
	for side: float in [-1.0, 1.0]:
		_deck([Vector2(0, -5), Vector2(7 * side, 2), Vector2(7 * side, 4.3),
				Vector2(0, 2)], -0.5, 0.3, BLUE, COBALT, 1.0, 0.0)
	_deck([Vector2(-0.55, -7.1), Vector2(0.55, -7.1), Vector2(2, 1),
			Vector2(1.5, 3), Vector2(-1.5, 3), Vector2(-2, 1)],
			-0.8, 1.1, ICE, SLATE, 0.96, 0.0)
	_deck([Vector2(0, -4), Vector2(1.25, 0), Vector2(-1.25, 0)],
			1.0, 1.5, NAVY, TEAL, 1.0, 0.0)
	_deck([Vector2(-1.3, 2.8), Vector2(1.3, 2.8), Vector2(1.3, 4.6),
			Vector2(-1.3, 4.6)], -0.4, 0.9, GOLD, RUST, 1.0, 0.0)
	return _surface.commit()


func double_blaster() -> ArrayMesh:
	# Leave a visible gap between the barrels, even from directly overhead.
	_block(0, -0.8, 7.4, 5.8, 0, 3.5, RED, WINE, 1.5, 0.0)
	for side: float in [-1.0, 1.0]:
		var x := side * 2.25
		_deck([Vector2(x - 1.1, 0.5), Vector2(x + 1.1, 0.5),
				Vector2(x + 1.1, 5.9), Vector2(x - 1.1, 5.9)],
				1.5, 3.0, ICE, SLATE, 1.0, 0.0)
	return _surface.commit()
