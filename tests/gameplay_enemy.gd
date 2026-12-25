extends "res://src/assets/3d/prefabs/enemies/retro_zerg.gd"


func compact(form: int) -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)
	var nose := Vector3(0, 0, 1.48)
	var ridge := Vector3(0, 0.45, 0.52)
	var stern := Vector3(0, 0, -0.08)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.45 * side, 0, 0.52)
		var tip := Vector3(0.9 * side, 0, -0.48)
		match form:
			Form.VOLATILE:
				shoulder = Vector3(side, 0, 0.45)
				tip = Vector3(0.52 * side, 0, -0.25)
			Form.HEAVY:
				shoulder = Vector3(0.94 * side, 0, 0.94)
				tip = Vector3(1.18 * side, 0, -0.35)
		var shade := Tone.BASE if side < 0 else Tone.MID
		_triangle(ridge, nose, shoulder, shade + 1, 0)
		_triangle(ridge, shoulder, tip, shade, 0)
		_triangle(ridge, tip, stern, shade, 0)
		_triangle(nose, shoulder, tip, Tone.DARK, 0)
		_triangle(nose, tip, stern, Tone.DARK, 0)
	if form == Form.HEAVY:
		_ribbon(-1.0)
		_ribbon(1.0)
	else:
		_ribbon(0.0)
	return _surface.commit()


func _ribbon(side: float) -> void:
	# Keep the shader's animated lanes, but use broad strips instead of thin tubes.
	var lane := 3.0 + side
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	for i in range(6):
		var t := float(i) / 5.0
		var center := Vector3(side * lerpf(0.27, 0.59, t), 0.02, lerpf(0.32, -1.62, t))
		var radius := Vector3.RIGHT * lerpf(0.21, 0.11, t)
		if i > 0:
			_triangle(left, right, center - radius, Tone.BASE, 0, lane)
			_triangle(right, center + radius, center - radius, Tone.BASE, 0, lane)
		left = center - radius
		right = center + radius
