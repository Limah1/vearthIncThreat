extends RefCounted

const PATINA := preload("res://src/ui/terminal/patina.gdshader")

static func paint(color: Color, metal := 0.2, wear := 0.45) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PATINA
	material.set_shader_parameter("enamel", color)
	material.set_shader_parameter("metal", metal)
	material.set_shader_parameter("wear", wear)
	return material

static func finish(color: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.74
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material

static func box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	body.mesh = mesh
	body.material_override = material
	body.position = at
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(body)
	return body
