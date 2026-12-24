extends RefCounted

const PATINA := preload("res://src/ui/terminal/patina.gdshader")


static func _finish(color: Color, metal: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = PATINA
	paint.set_shader_parameter("enamel", color)
	paint.set_shader_parameter("metal", metal)
	return paint


static func _part(parent: Node, pos: Vector3, dimensions: Vector3, paint: Material) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = dimensions
	var part := MeshInstance3D.new()
	part.mesh = block
	part.material_override = paint
	part.position = pos
	parent.add_child(part)
	return part


static func build(host: Control) -> ViewportTexture:
	# Cache the rigid assembly. Only the illuminated face changes during play.
	var view := SubViewport.new()
	view.size = Vector2i(880, 200)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 4.4
	camera.position = Vector3(0, 0.65, 6)
	view.add_child(camera)
	camera.look_at(Vector3.ZERO)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -28, 0)
	key.light_energy = 1.45
	view.add_child(key)
	var ivory := _finish(Color("c1bbA9"), 0.18)
	var graphite := _finish(Color("343839"), 0.32)
	var rubber := _finish(Color("121518"), 0.0)
	var rim := _finish(Color("807e73"), 0.48)
	var steel := _finish(Color("90918f"), 0.55)
	_part(view, Vector3(0, 0, -0.10), Vector3(4.34, 0.88, 0.39), graphite)
	_part(view, Vector3.ZERO, Vector3(4.30, 0.90, 0.23), ivory)
	_part(view, Vector3(0, 0.025, 0.12), Vector3(3.76, 0.78, 0.05), rim)
	_part(view, Vector3(0, 0.025, 0.15), Vector3(3.70, 0.74, 0.05), rubber)
	_part(view, Vector3(0, 0.025, 0.18), Vector3(3.62, 0.68, 0.02), graphite)
	for side in [-1.0, 1.0]:
		var x: float = side * 2.015
		for i in range(5):
			_part(view, Vector3(x, 0.16 - i * 0.07, 0.119), Vector3(0.16, 0.035, 0.018), rubber)
		for y in [-0.30, 0.33]:
			var screw := MeshInstance3D.new()
			var cap := CylinderMesh.new()
			cap.top_radius = 0.044
			cap.bottom_radius = 0.056
			cap.height = 0.032
			cap.radial_segments = 8
			screw.mesh = cap
			screw.material_override = steel
			screw.rotation.x = PI / 2
			screw.position = Vector3(x, y, 0.124)
			view.add_child(screw)
			_part(view, Vector3(x, y, 0.141), Vector3(0.068, 0.013, 0.004), rubber).rotation.z = side * 0.6
	return view.get_texture()
