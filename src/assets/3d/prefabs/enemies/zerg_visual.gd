@tool
extends MeshInstance3D

const Builder := preload("res://src/assets/3d/prefabs/enemies/retro_zerg.gd")
static var _meshes: Dictionary[int, ArrayMesh] = {}


func _init() -> void:
	# The MultiMesh renderer reads its prototype before it enters the tree.
	mesh = _mesh_for(Builder.Form.LIGHT, 4)


func configure(form: int, pattern: int) -> void:
	var tails := 1 + pattern % 4
	mesh = _mesh_for(form, tails)
	set_instance_shader_parameter(&"swarm_variant", float(form))
	set_instance_shader_parameter(&"tail_seed", float(pattern))


static func _mesh_for(form: int, tails: int) -> ArrayMesh:
	# At most twelve shared meshes. No per-frame rebuilding of swimming tails.
	var key := form * 4 + tails - 1
	if not _meshes.has(key):
		_meshes[key] = Builder.new().build(form, tails, 8)
	return _meshes[key]
